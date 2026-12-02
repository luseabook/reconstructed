-- luck.lua (由 LuaJIT 字节码反编译 + 对照反汇编手工修正)
-- 原文件: Slotbound-iOS/src/game/luck.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 隐藏运气系统。包含三部分:
--   hidden — 基于波次/连败/债务的纠偏概率 (部分规则走原生 SbLuckChance/SbLuckChoose);
--   pity   — 原生 SbPity* 保底状态机的 Lua 包装;
--   grade  — 稀有/传说单位出现率随未出现次数递增的研究加成。
-- 原生函数通过 ffi 调用游戏自带的 C 库; 库不可用时模块加载即报错。

if jit then
	jit.off(true, true)
end

-- 原生库句柄表: 成功加载后填入 .ffi / .api, 并挂上 flag/number/result 三个校验助手
local NATIVE = {}
-- 字节码中为常量 true 的本地开关 (疑似构建期标志): 为真时原生库缺失直接报错,
-- 否则仅在 fused (打包) 模式下报错
local nativeRequired = true

local ffiOk, ffiModule = pcall(require, "ffi")

if ffiOk then
	if not pcall(ffiModule.typeof, "SbPityState") then
		ffiModule.cdef([[
      typedef struct {
        double missedWaves; double currentWave;
        int currentWavePresent; int currentWaveHadSpin;
        int currentWaveWon; int guaranteePending;
      } SbPityState;
      unsigned int SbLuckAbi(unsigned int pitySize);
      double SbLuckChance(double wave, double streak, int used, double earned,
        double maxPermanent, const double *chances, unsigned int count);
      unsigned int SbLuckChoose(const double *weights, unsigned int weightCount,
        const double *candidateWeights, unsigned int count, double roll);
      void SbPityReset(SbPityState *state);
      int SbPityImport(SbPityState *state, double missed, int pending, double current,
        int present, int hadSpin, int won);
      int SbPityNote(SbPityState *state, double wave, int won, int excluded);
      int SbPityFinish(SbPityState *state, double wave);
      int SbPityEligible(const SbPityState *state, double wave, int excluded, int alreadyForced);
      int SbPityForce(SbPityState *state, double futureSpins, double roll);
    ]])
	end

	local apiOk, api = pcall(function ()
		if ffiModule.C.SbLuckAbi(ffiModule.sizeof("SbPityState")) ~= 1 then
			error("SB_NATIVE_LUCK_ABI")
		end

		local api = {}

		for _, name in ipairs({
			"SbLuckChance",
			"SbLuckChoose",
			"SbPityReset",
			"SbPityImport",
			"SbPityNote",
			"SbPityFinish",
			"SbPityEligible",
			"SbPityForce",
		}) do
			api[name] = ffiModule.C[name]
		end

		return api
	end)

	if apiOk then
		NATIVE.ffi = ffiModule
		NATIVE.api = api
	end
end

if not NATIVE.api and (nativeRequired or love and love.filesystem and love.filesystem.isFused()) then
	error("SB_NATIVE_LUCK_UNAVAILABLE", 0)
end

-- 布尔转 C 风格 0/1 (仅严格 true 算 1)
function NATIVE.flag(value)
	return value == true and 1 or 0
end

-- 转有限数字: 非数字/NaN/正负无穷时返回 fallback (默认 0)
function NATIVE.number(value, fallback)
	local n = tonumber(value)

	if not n or n ~= n or n == math.huge or n == -math.huge then
		return fallback or 0
	end

	return n
end

-- 校验原生返回值: 必须是 >= 0 的数字, 否则视为输入错误
function NATIVE.result(value)
	local n = tonumber(value)

	if not n or n < 0 then
		error("SB_NATIVE_LUCK_INPUT", 0)
	end

	return n
end

local native = NATIVE

--=====================================================================
-- hidden: 隐藏纠偏 (按波次规则/连败/轮次概率决定是否把一格改成中奖)
--=====================================================================

local hidden = {}
local constants = require("src.data.constants")
local BASE_SYMBOLS = { "W", "A", "S", "M", "H", "D" }
-- 视为"受保护"的符号: 含它们的线不做单格纠偏
local JOKER_SYMBOLS = { Joker = true, J = true }
local hiddenState = nil

local function newTelemetry()
	return {
		probabilityMiss = 0,
		noCandidate = 0,
		longTermCorrections = 0,
		wave3Corrections = 0,
		wave2Corrections = 0,
		correctionWins = 0,
		nudgeWins = 0,
		automaticCoreWins = 0,
		naturalWins = 0,
		totalEligibleSpins = 0,
		totalPaidSpins = 0,
	}
end

function hidden.reset()
	hiddenState = {
		wonThisWave = false,
		totalCorrections = 0,
		permanentUnitsEarnedThisRun = 0,
		totalEligibleSpins = 0,
		paidSpinsThisWave = 0,
		earlyCorrectionUsedThisWave = false,
		luckDebt = 0,
		paidLossStreak = 0,
		telemetry = newTelemetry(),
	}

	return hiddenState
end

hidden.reset()

local function hiddenConfig()
	return constants and constants.hiddenLuck or {}
end

local function clamp(value, minValue, maxValue)
	return math.max(minValue, math.min(maxValue, value))
end

local function copyGrid(grid)
	local out = {}

	for i = 1, #grid do
		out[i] = {}

		local row = grid[i] or {}

		for j = 1, #row do
			out[i][j] = grid[i][j]
		end
	end

	return out
end

-- 盘面指纹: 所有格子 tostring 后用 \031 拼接 (去重用)
local function gridKey(grid)
	local parts = {}

	for i = 1, #grid do
		local row = grid[i] or {}

		for j = 1, #row do
			parts[#parts + 1] = tostring(grid[i][j])
		end
	end

	return table.concat(parts, "\031")
end

-- 盘面可读字符串: 行内逗号分隔, 行间斜杠分隔 (日志用)
local function gridString(grid)
	local rows = {}

	for i = 1, #grid do
		rows[i] = table.concat(grid[i], ",")
	end

	return table.concat(rows, "/")
end

local function lineKind(lineId)
	if lineId <= 3 then
		return "horizontal"
	end

	if lineId <= 5 then
		return "diagonal"
	end

	return "vertical"
end

function hidden.getState()
	return hiddenState
end

function hidden.importState(data)
	hidden.reset()

	if type(data) ~= "table" then
		return false
	end

	for key, value in pairs(data) do
		if type(value) ~= "function" and type(value) ~= "userdata" and type(value) ~= "thread" then
			hiddenState[key] = value
		end
	end

	hiddenState.telemetry = type(hiddenState.telemetry) == "table" and hiddenState.telemetry or newTelemetry()

	return true
end

function hidden.onWaveStart()
	hiddenState.earlyCorrectionUsedThisWave = false
	hiddenState.paidSpinsThisWave = 0
	hiddenState.wonThisWave = false
end

function hidden.resetDebtAfterWave1Guarantee()
	hiddenState.paidLossStreak = 0
	hiddenState.luckDebt = 0
end

function hidden.recordPermanentUnits(units)
	hiddenState.permanentUnitsEarnedThisRun = hiddenState.permanentUnitsEarnedThisRun + math.max(0, math.floor(tonumber(units or 0) or 0))
end

-- 开始一次付费旋转: 返回本次旋转的上下文 (后续 getXxxChance/finalize 都吃它)
function hidden.beginPaidSpin(eligible, waveId, endless)
	hiddenState.telemetry.totalPaidSpins = hiddenState.telemetry.totalPaidSpins + 1

	local ctx = {
		finalized = false,
		eligible = eligible == true,
		endless = endless == true,
		waveId = math.max(1, math.floor(tonumber(waveId or 1) or 1)),
		prospectiveLossStreak = hiddenState.paidLossStreak + 1,
		prospectiveLuckDebt = hiddenState.luckDebt + (tonumber(hiddenConfig().naturalWinProbability) or 0.2274),
	}

	if ctx.eligible then
		hiddenState.totalEligibleSpins = hiddenState.totalEligibleSpins + 1
		hiddenState.telemetry.totalEligibleSpins = hiddenState.telemetry.totalEligibleSpins + 1
		hiddenState.paidSpinsThisWave = (tonumber(hiddenState.paidSpinsThisWave) or 0) + 1
		ctx.waveSpinIndex = hiddenState.paidSpinsThisWave
	end

	return ctx
end

-- "轮次"规则概率: 按 waveId 查表; endless 模式下高波次改用 roundEndless
function hidden.getRoundChance(ctx)
	local round = hiddenConfig().round

	if type(round) ~= "table" or not ctx or not ctx.eligible then
		return nil
	end

	local waveId = tonumber(ctx.waveId) or 0
	local chance = tonumber(round.chances and round.chances[waveId])

	if chance == nil and ctx.endless == true then
		local roundEndless = hiddenConfig().roundEndless

		if type(roundEndless) == "table" and waveId >= (tonumber(roundEndless.fromWave) or 8) then
			chance = tonumber(roundEndless.chance)
		end
	end

	if not chance then
		return nil
	end

	if hiddenState.wonThisWave then
		return 0
	end

	if math.floor(tonumber(ctx.waveSpinIndex) or 0) < (tonumber(round.fromSpin) or 3) then
		return 0
	end

	return clamp(chance, 0, 1)
end

-- 连败规则概率: 波次不够或本波已用过早期纠偏时不适用
function hidden.getStreakChance(ctx)
	local streak = hiddenConfig().streak

	if type(streak) ~= "table" or not ctx then
		return nil
	end

	local waveId = tonumber(ctx.waveId) or 0

	if waveId < (tonumber(streak.minWave) or 4) or hiddenConfig().early and hiddenConfig().early[waveId] then
		return nil
	end

	local streakNow = math.floor(tonumber(ctx.prospectiveLossStreak) or 0)

	if (tonumber(streak.certainAt) or math.huge) <= streakNow then
		return 1
	end

	return math.max(0, math.min(1, tonumber(streak.chances and streak.chances[streakNow]) or 0))
end

function hidden.noteWin()
	hiddenState.paidLossStreak = 0
	hiddenState.wonThisWave = true
end

-- 综合概率: 波次/连败规则与轮次规则取较高者 (轮次胜出时标记 "round")
function hidden.getCorrectionChance(ctx)
	local chance, kind = hidden.getWaveRuleChance(ctx)
	local roundChance = hidden.getRoundChance(ctx)

	if roundChance and roundChance > (tonumber(chance) or 0) then
		return roundChance, "round"
	end

	return chance, kind
end

function hidden.getWaveRuleChance(ctx)
	if ctx and ctx.eligible then
		local streakChance = hidden.getStreakChance(ctx)

		if streakChance ~= nil then
			return streakChance, streakChance > 0 and "streak" or nil
		end
	end

	if native.api then
		if not ctx or not ctx.eligible then
			return 0, nil
		end

		local waveId = ctx.waveId

		if not (hiddenConfig().early and hiddenConfig().early[waveId]) then
			return 0, nil
		end

		local rule = hiddenConfig().early[waveId]
		local chances = native.ffi.new("double[6]")

		for i = 1, 6 do
			chances[i - 1] = native.number(rule.chances and rule.chances[i])
		end

		local value = tonumber(native.api.SbLuckChance(waveId, ctx.prospectiveLossStreak, native.flag(hiddenState.earlyCorrectionUsedThisWave), hiddenState.permanentUnitsEarnedThisRun, native.number(rule.maxPermanentUnits, -1), chances, 6))

		if value == -2 then
			return 0, nil
		end

		return native.result(value), "wave" .. tostring(waveId)
	end
end

-- 枚举所有"只改一格就能恰好凑成一条线"的候选 (跳过含 Joker 的线与受保护格)
function hidden.collectSingleCellCorrectionCandidates(grid, lines, evaluate, protectedCells)
	local candidates = {}
	local seen = {}

	if not grid or not lines or not evaluate then
		return candidates
	end

	local existing = evaluate(grid)

	if existing and #existing > 0 then
		return candidates
	end

	for _, line in ipairs(lines) do
		local counts = {}
		local hasProtected = false

		for _, cell in ipairs(line) do
			local symbol = grid[cell[1]] and grid[cell[1]][cell[2]]

			if JOKER_SYMBOLS[symbol] then
				hasProtected = true
			end

			counts[symbol] = (counts[symbol] or 0) + 1
		end

		if not hasProtected then
			for symbol, count in pairs(counts) do
				if count == 2 and not JOKER_SYMBOLS[symbol] and symbol ~= "Blank" then
					for _, cell in ipairs(line) do
						local row = cell[1]
						local col = cell[2]
						local current = grid[row] and grid[row][col]
						local protected = protectedCells and protectedCells[tostring(row) .. ":" .. tostring(col)]

						if current ~= symbol and current ~= "Blank" and not JOKER_SYMBOLS[current] and not protected then
							local newGrid = copyGrid(grid)

							newGrid[row][col] = symbol

							local winLines, winSymbol = evaluate(newGrid)

							if winLines and #winLines == 1 then
								local key = gridKey(newGrid)

								if not seen[key] then
									seen[key] = true
									candidates[#candidates + 1] = {
										row = row,
										col = col,
										from = current,
										symbol = symbol,
										lineId = winLines[1],
										lineKind = lineKind(winLines[1]),
										grid = newGrid,
										winSymbol = winSymbol or symbol,
									}
								end
							end
						end
					end
				end
			end
		end
	end

	return candidates
end

-- 按符号权重 (constants.slot.symbolWeights) 用原生 SbLuckChoose 抽一个候选
function hidden.chooseWeightedCorrectionCandidate(candidates, rng)
	if native.api then
		if not candidates or #candidates == 0 then
			return nil
		end

		rng = rng or math.random

		local weights = constants and constants.slot and constants.slot.symbolWeights or {}
		local symbolWeights = native.ffi.new("double[6]")
		local candidateWeights = native.ffi.new("double[?]", #candidates)

		for i, symbol in ipairs(BASE_SYMBOLS) do
			symbolWeights[i - 1] = math.max(0, native.number(weights[symbol]))
		end

		for i, candidate in ipairs(candidates) do
			candidateWeights[i - 1] = math.max(0, native.number(weights[candidate.symbol]))
		end

		local index = native.result(native.api.SbLuckChoose(symbolWeights, 6, candidateWeights, #candidates, rng()))

		if index == 0 then
			error("SB_NATIVE_LUCK_INPUT", 0)
		end

		return candidates[index]
	end
end

-- 尝试纠偏: 掷概率 → 选候选 → 把候选盘面写回 arg.grid, 并记遥测
function hidden.tryCorrection(arg)
	local ctx = arg and arg.context
	local chance, kind = hidden.getCorrectionChance(ctx)

	if chance <= 0 then
		return nil
	end

	local roll = arg and arg.random or math.random

	if chance <= roll() then
		hiddenState.telemetry.probabilityMiss = hiddenState.telemetry.probabilityMiss + 1

		return nil
	end

	local beforeGrid = copyGrid(arg.grid)
	local chosen = hidden.chooseWeightedCorrectionCandidate(hidden.collectSingleCellCorrectionCandidates(arg.grid, arg.lines, arg.evaluate, arg.protectedCells), roll)

	if not chosen then
		hiddenState.telemetry.noCandidate = hiddenState.telemetry.noCandidate + 1

		return nil
	end

	for i = 1, #chosen.grid do
		for j = 1, #chosen.grid[i] do
			arg.grid[i][j] = chosen.grid[i][j]
		end
	end

	if kind == "wave2" or kind == "wave3" then
		hiddenState.earlyCorrectionUsedThisWave = true
	end

	hiddenState.totalCorrections = hiddenState.totalCorrections + 1
	hiddenState.telemetry.correctionWins = hiddenState.telemetry.correctionWins + 1

	if kind == "wave2" then
		hiddenState.telemetry.wave2Corrections = hiddenState.telemetry.wave2Corrections + 1
	elseif kind == "wave3" then
		hiddenState.telemetry.wave3Corrections = hiddenState.telemetry.wave3Corrections + 1
	elseif kind == "round" then
		hiddenState.telemetry.roundCorrections = (hiddenState.telemetry.roundCorrections or 0) + 1
	else
		hiddenState.telemetry.longTermCorrections = hiddenState.telemetry.longTermCorrections + 1
	end

	hiddenState.telemetry.lastCorrection = {
		lossStreak = ctx.prospectiveLossStreak,
		luckDebt = ctx.prospectiveLuckDebt,
		symbol = chosen.symbol,
		lineId = chosen.lineId,
		lineKind = chosen.lineKind,
		beforeGrid = gridString(beforeGrid),
		afterGrid = gridString(chosen.grid),
		correctionType = kind,
	}

	if hiddenConfig().debugLogs then
		print(("[hidden-luck] %s streak=%d debt=%.4f symbol=%s line=%d before=%s after=%s"):format(kind, ctx.prospectiveLossStreak, ctx.prospectiveLuckDebt, chosen.symbol, chosen.lineId, hiddenState.telemetry.lastCorrection.beforeGrid, hiddenState.telemetry.lastCorrection.afterGrid))
	end

	return chosen
end

-- 结算一次付费旋转: 更新连败与运气债务 (债务钳制在 [debtMin, debtMax])
function hidden.finalizePaidSpinOutcome(ctx, won, kind)
	if not ctx or ctx.finalized then
		return false
	end

	ctx.finalized = true

	if ctx.eligible then
		local cfg = hiddenConfig()
		local natural = tonumber(cfg.naturalWinProbability) or 0.2274
		local debtMin = tonumber(cfg.debtMin) or -3
		local debtMax = tonumber(cfg.debtMax) or 3

		if not won then
			hiddenState.paidLossStreak = hiddenState.paidLossStreak + 1
			hiddenState.luckDebt = clamp(hiddenState.luckDebt + natural, debtMin, debtMax)
		else
			hiddenState.paidLossStreak = 0
			hiddenState.luckDebt = clamp(hiddenState.luckDebt - (1 - natural), debtMin, debtMax)
		end
	elseif won then
		hiddenState.paidLossStreak = 0
	end

	if won then
		hiddenState.wonThisWave = true

		if kind == "nudge" then
			hiddenState.telemetry.nudgeWins = hiddenState.telemetry.nudgeWins + 1
		elseif kind == "core" then
			hiddenState.telemetry.automaticCoreWins = hiddenState.telemetry.automaticCoreWins + 1
		elseif kind == "natural" then
			hiddenState.telemetry.naturalWins = hiddenState.telemetry.naturalWins + 1
		end
	end

	return true
end

--=====================================================================
-- pity: 原生保底状态机包装 (连续若干波次无旋转/未赢后强制出奖)
--=====================================================================

local pity = {}

if native.api then
	local api = native.api
	local pityState = native.ffi.new("SbPityState[1]")

	function pity.reset()
		api.SbPityReset(pityState)
	end

	function pity.noteSpinResult(wave, won, opts)
		return native.result(api.SbPityNote(pityState, native.number(wave), native.flag(won), native.flag(opts and opts.exclude))) == 1
	end

	function pity.finishWave(wave)
		local current = pityState[0].currentWavePresent ~= 0 and tonumber(pityState[0].currentWave) or 0

		return native.result(api.SbPityFinish(pityState, native.number(wave or current))) == 1
	end

	function pity.shouldForceSpin(opts)
		opts = opts or {}

		if native.result(api.SbPityEligible(pityState, native.number(opts.waveId), native.flag(opts.excluded), native.flag(opts.alreadyForced))) ~= 1 then
			return false
		end

		local futureSpins = math.max(0, math.floor(native.number(opts.futureSpins)))
		local roll = 0

		if futureSpins > 0 then
			roll = (opts.random or love and love.math and love.math.random or math.random)()
		end

		return native.result(api.SbPityForce(pityState, futureSpins, roll)) == 1
	end

	function pity.getState()
		local current = pityState[0]

		return {
			minWave = 4,
			missedWavesRequired = 3,
			missedWaves = tonumber(current.missedWaves),
			guaranteePending = current.guaranteePending ~= 0,
			currentWave = current.currentWavePresent ~= 0 and tonumber(current.currentWave) or nil,
			currentWaveHadSpin = current.currentWaveHadSpin ~= 0,
			currentWaveWon = current.currentWaveWon ~= 0,
		}
	end

	function pity.importState(data)
		pity.reset()

		if type(data) ~= "table" then
			return false
		end

		local currentWave = tonumber(data.currentWave)

		native.result(api.SbPityImport(pityState, native.number(data.missedWaves), native.flag(data.guaranteePending), native.number(currentWave), currentWave and 1 or 0, native.flag(data.currentWaveHadSpin), native.flag(data.currentWaveWon)))

		return true
	end

	pity.reset()
elseif not pity.reset then
	error("SB_NATIVE_LUCK_UNAVAILABLE", 0)
end

--=====================================================================
-- grade: 研究加成 — 距上次稀有/传说单位越久, 出现率越高
--=====================================================================

local grade = {}
local gradeConstants = require("src.data.constants")
local gradeState = nil
local research = {
	legendaryTier = 0,
	rare = false,
	full = false,
}

local function gradeConfig()
	local cfg = gradeConstants.hiddenLuck

	if type(cfg) == "table" and type(cfg.grade) == "table" then
		return cfg.grade
	end

	return {}
end

local function toNonnegInt(value)
	return math.max(0, math.floor(tonumber(value) or 0))
end

function grade.reset()
	gradeState = {
		unitsSinceRare = 0,
		unitsSinceLegendary = 0,
	}
end

grade.reset()

function grade.getState()
	return gradeState
end

function grade.importState(data)
	grade.reset()

	if type(data) ~= "table" then
		return false
	end

	gradeState.unitsSinceRare = toNonnegInt(data.unitsSinceRare)
	gradeState.unitsSinceLegendary = toNonnegInt(data.unitsSinceLegendary)

	return true
end

function grade.setResearch(data)
	data = type(data) == "table" and data or {}

	research.full = data.full == true
	research.rare = data.rare == true
	research.legendaryTier = math.max(0, math.min(3, math.floor(tonumber(data.legendaryTier) or 0)))
end

function grade.getResearch()
	return research
end

-- 传说加成生效的起始计数 (start 可为数值或按 tier 索引的数组)
function grade.legendaryStart()
	local legendary = gradeConfig().legendary

	if not research.full or research.legendaryTier <= 0 or type(legendary) ~= "table" then
		return nil
	end

	local start = legendary.start

	if type(start) ~= "table" then
		return tonumber(start)
	end

	return tonumber(start[math.min(#start, research.legendaryTier)] or start[#start])
end

function grade.rareStart()
	local rare = gradeConfig().rare

	if not research.full or not research.rare or type(rare) ~= "table" then
		return nil
	end

	return tonumber(rare.start)
end

-- 把 normal/advanced 的概率按比例挪给 legendary/rare; 无加成时返回 nil
function grade.boostedProbs(probs)
	if type(probs) ~= "table" or not research.full then
		return nil
	end

	local legendaryBoost = 0
	local rareBoost = 0
	local legendaryStart = grade.legendaryStart()

	if legendaryStart and gradeState.unitsSinceLegendary >= legendaryStart then
		legendaryBoost = (tonumber(gradeConfig().legendary.step) or 0) * (gradeState.unitsSinceLegendary - legendaryStart + 1)
	end

	local rareStart = grade.rareStart()

	if rareStart and gradeState.unitsSinceRare >= rareStart then
		local rareCfg = gradeConfig().rare

		rareBoost = math.min(math.max(0, (tonumber(rareCfg.cap) or 1) - (tonumber(probs.rare) or 0)), (tonumber(rareCfg.step) or 0) * (gradeState.unitsSinceRare - rareStart + 1))
	end

	if legendaryBoost <= 0 and rareBoost <= 0 then
		return nil
	end

	local out = {}

	for key, value in pairs(probs) do
		out[key] = value
	end

	local normal = tonumber(out.normal) or 0
	local advanced = tonumber(out.advanced) or 0
	local total = normal + advanced
	local boostTotal = legendaryBoost + rareBoost
	local capped = math.min(boostTotal, total)

	if capped <= 0 then
		return nil
	end

	local scale = capped / boostTotal

	legendaryBoost = legendaryBoost * scale
	rareBoost = rareBoost * scale

	local fromNormal = math.min(normal, capped)

	out.normal = math.max(0, normal - fromNormal)
	out.advanced = math.max(0, advanced - (capped - fromNormal))
	out.legendary = (tonumber(out.legendary) or 0) + legendaryBoost
	out.rare = (tonumber(out.rare) or 0) + rareBoost

	return out, {
		legendary = legendaryBoost > 0,
		rare = rareBoost > 0,
	}
end

function grade.noteSpawn(kind)
	if kind == "legendary" or kind == "prism" then
		gradeState.unitsSinceLegendary = 0
		gradeState.unitsSinceRare = 0
	elseif kind == "rare" then
		gradeState.unitsSinceRare = 0
		gradeState.unitsSinceLegendary = gradeState.unitsSinceLegendary + 1
	else
		gradeState.unitsSinceRare = gradeState.unitsSinceRare + 1
		gradeState.unitsSinceLegendary = gradeState.unitsSinceLegendary + 1
	end
end

return {
	hidden = hidden,
	pity = pity,
	grade = grade,
}
