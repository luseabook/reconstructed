-- sim.lua 还原试点（由 LuaJIT 字节码反编译 + 对照反汇编手工修正）
-- 原文件: Slotbound-iOS/src/game/sim.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 老虎机概率模拟器。反复随机生成 3x3 盘面, 统计中线概率,
--           并反推要达到目标胜率所需的 forceWinProb。

if jit then
	jit.off(true, true)
end

local constants = require("src.data.constants")

local function rng()
	if love and love.math and love.math.random then
		return love.math.random()
	end

	return math.random()
end

-- 按 constants.slot.symbolWeights 的权重随机抽一个符号
local function pickSymbol()
	local weights = constants and constants.slot and constants.slot.symbolWeights or {}
	local list = {}
	local total = 0

	for key, value in pairs(weights) do
		local w = tonumber(value or 0) or 0

		if w > 0 then
			list[#list + 1] = { key = key, w = w }
			total = total + w
		end
	end

	-- 权重全无效时的兜底: 在 6 个基础符号里等概率抽一个
	if total <= 1e-12 or #list == 0 then
		local fallback = { "W", "A", "S", "M", "H", "D" }

		return fallback[math.max(1, math.min(#fallback, math.floor(rng() * #fallback) + 1))]
	end

	local r = rng() * total

	for i = 1, #list do
		local entry = list[i]

		if r < entry.w then
			return entry.key
		end

		r = r - entry.w
	end

	return list[#list].key
end

-- 生成一个 3x3 盘面
local function makeGrid()
	local grid = { {}, {}, {} }

	for i = 1, 3 do
		for j = 1, 3 do
			grid[i][j] = pickSymbol()
		end
	end

	return grid
end

-- 8 条赔付线: 3 横 + 2 对角 + 3 竖, 每条 3 个坐标 {行, 列}
local LINES = {
	{ { 1, 1 }, { 1, 2 }, { 1, 3 } },
	{ { 2, 1 }, { 2, 2 }, { 2, 3 } },
	{ { 3, 1 }, { 3, 2 }, { 3, 3 } },
	{ { 1, 1 }, { 2, 2 }, { 3, 3 } },
	{ { 1, 3 }, { 2, 2 }, { 3, 1 } },
	{ { 1, 1 }, { 2, 1 }, { 3, 1 } },
	{ { 1, 2 }, { 2, 2 }, { 3, 2 } },
	{ { 1, 3 }, { 2, 3 }, { 3, 3 } },
}

-- 数一个盘面中了几条线 (三格同符号且非空)
local function countLines(grid)
	local count = 0

	for _, line in ipairs(LINES) do
		local a = grid[line[1][1]][line[1][2]]
		local b = grid[line[2][1]][line[2][2]]
		local c = grid[line[3][1]][line[3][2]]

		if a and a == b and b == c then
			count = count + 1
		end
	end

	return count
end

local M = {}

-- 在 forceWinProb = 0 (纯自然概率) 下模拟 trials 次
function M.simulate(trials)
	trials = math.max(1, math.floor(tonumber(trials or 100000) or 100000))

	local saved = constants and constants.slot and constants.slot.forceWinProb or 0

	if constants and constants.slot then
		constants.slot.forceWinProb = 0
	end

	local wins = 0
	local totalLines = 0

	for _ = 1, trials do
		local lines = countLines(makeGrid())

		totalLines = totalLines + lines

		if lines > 0 then
			wins = wins + 1
		end
	end

	if constants and constants.slot then
		constants.slot.forceWinProb = saved
	end

	return {
		trials = trials,
		naturalAtLeastOne = wins / trials,
		expectedLinesPerSpin = totalLines / trials,
	}
end

-- 注: 字节码显示本函数第二个参数进函数即被清零,
-- winSuppressProb 在这个版本里恒为 0, effective 与 natural 永远相等,
-- 推测作者在本版本关掉了压制逻辑 (按字节码原样保留此行为)。
function M.simulateEffective(trials, winSuppressProb)
	trials = math.max(1, math.floor(tonumber(trials or 100000) or 100000))
	winSuppressProb = 0

	local saved = constants and constants.slot and constants.slot.forceWinProb or 0

	if constants and constants.slot then
		constants.slot.forceWinProb = 0
	end

	local naturalWins = 0
	local effectiveWins = 0
	local totalLines = 0

	for _ = 1, trials do
		local lines = countLines(makeGrid())

		if lines > 0 then
			naturalWins = naturalWins + 1
		end

		if lines > 0 then
			effectiveWins = effectiveWins + 1
		end

		totalLines = totalLines + lines
	end

	if constants and constants.slot then
		constants.slot.forceWinProb = saved
	end

	return {
		trials = trials,
		winSuppressProb = winSuppressProb,
		naturalAtLeastOne = naturalWins / trials,
		effectiveAtLeastOne = effectiveWins / trials,
		expectedLinesPerSpin = totalLines / trials,
	}
end

-- 反推: 想让至少中一条线的概率达到 target, forceWinProb 该设多少
function M.suggestForceProb(target, trials)
	local result = M.simulate(trials)
	local natural = result.naturalAtLeastOne or 0
	local inputTarget = math.max(0, math.min(1, tonumber(target or 0.25) or 0.25))
	local denom = 1 - natural

	if denom <= 1e-09 then
		return {
			suggested = 0,
			note = "Natural win is ~100%; forcing not needed",
			natural = natural,
		}
	end

	return {
		suggested = math.max(0, math.min(1, (inputTarget - natural) / denom)),
		natural = natural,
		inputTarget = inputTarget,
		trials = result.trials,
	}
end

return M
