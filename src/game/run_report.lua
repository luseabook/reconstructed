-- run_report.lua 还原（由 LuaJIT 字节码反编译 + 对照反汇编手工修正）
-- 原文件: Slotbound-iOS/src/game/run_report.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 对局报告/回放日志系统。记录一局游戏的种子、波次、输入流水、
--           赔率快照与统计, 支持导出/导入续局、无尽与战役两种模式的存档
--           读写, 以及战役模式下用后台线程异步落盘的 ledger 存档。

if jit then
	jit.off(true, true)
end

local M = {
	FORMAT = 1,
	EVIDENCE = 2,
	DIR = "endless_reports",
	CAMPAIGN_DIR = "campaign_reports",
	MAX_WAVES = 3000,
	MAX_INPUTS = 90000,
}

-- 品质顺序与单字母编码 (赔付/报告里用)
local GRADE_ORDER = {
	"normal",
	"advanced",
	"rare",
	"legendary",
	"prism",
	"special"
}
local GRADE_CODE = {
	normal = "n",
	advanced = "a",
	rare = "r",
	legendary = "l",
	prism = "p",
	special = "s"
}

-- report -> 上次 touchPlayed 的时刻 (弱键, report 回收后自动清)
local playedCache = setmetatable({}, {
	__mode = "k"
})

-- 当前时间 (秒): 优先 love.timer, 否则 os.clock
local function now()
	if love and love.timer and love.timer.getTime then
		return love.timer.getTime()
	end

	return os.clock()
end

-- 转成有限整数: 非数字/NaN/无穷一律 0, 否则向下取整
local function floorNum(value)
	local n = tonumber(value)

	if not n or n ~= n or n == math.huge or n == -math.huge then
		return 0
	end

	return math.floor(n)
end

-- 同上, 但保留一位小数 (四舍五入)
local function round1(value)
	local n = tonumber(value)

	if not n or n ~= n or n == math.huge or n == -math.huge then
		return 0
	end

	return math.floor(n * 10 + 0.5) / 10
end

-- 清洗字段: 分隔符 | ; : 和换行都换成下划线 (用于多字段拼接的短串)
local function cleanField(value)
	if value == nil then
		return ""
	end

	local cleaned = tostring(value):gsub("[|;:\r\n]", "_")

	return cleaned
end

-- 清洗日志参数: 只处理 | 和换行, 保留 : ; (参数本身可能含冒号分隔的子字段)
local function cleanLine(value)
	if value == nil then
		return ""
	end

	local cleaned = tostring(value):gsub("[|\r\n]", "_")

	return cleaned
end

-- 累计 report.played: 把自上次调用以来流逝的时间加上去, 返回累计值
local function touchPlayed(report)
	local t = now()
	local last = playedCache[report]

	if last and t >= last then
		report.played = (tonumber(report.played) or 0) + (t - last)
	end

	playedCache[report] = t

	return tonumber(report.played) or 0
end

-- 全局金币/精华的当前值 (游戏主状态挂在 _G 上)
local function goldNow()
	return floorNum(rawget(_G, "coins"))
end

local function essenceNow()
	return floorNum(rawget(_G, "jungsu"))
end

-- 判断一个单位是否属于玩家阵容 (能查到战斗模块时以它的判定为准)
local function isRosterUnit(unit)
	if type(unit) ~= "table" or unit.sym == nil then
		return false
	end

	local ok, combat = pcall(require, "src.game.combat")
	local fn = ok and combat and combat.battle_results and combat.battle_results.isRosterUnit

	if not fn then
		return true
	end

	return fn(unit) == true
end

-- 拼出当前阵容单位列表: 优先按 rosterSymbols 对齐 rosterUnits,
-- 没有符号表时直接过滤 rosterUnits
local function rosterList(state)
	local out = {}
	local symbols = type(state.rosterSymbols) == "table" and state.rosterSymbols or {}
	local units = type(state.rosterUnits) == "table" and state.rosterUnits or {}
	local meta = type(state.rosterSpawnMeta) == "table" and state.rosterSpawnMeta or {}

	if #symbols == 0 then
		for _, unit in ipairs(units) do
			if isRosterUnit(unit) then
				out[#out + 1] = unit
			end
		end

		return out
	end

	local sameCount = #units == #symbols

	for i, sym in ipairs(symbols) do
		local unit = sameCount and units[i] or nil

		if not unit or isRosterUnit(unit) then
			local spawnMeta = type(meta[i]) == "table" and meta[i] or {}
			local entry = {
				sym = sym,
				rank = unit and unit.rank or spawnMeta.rankOverride or 1,
				grade = unit and unit.grade or spawnMeta.grade,
				subclass = unit and unit.subclass or spawnMeta.subclass,
				x = unit and unit.x,
				y = unit and unit.y
			}

			out[#out + 1] = entry
		end
	end

	return out
end

-- 各品质单位计数串, 形如 "n3a1r0l0p0s0"
local function gradeCountLine(units)
	local counts = {}

	for _, unit in ipairs(units) do
		local grade = GRADE_CODE[unit.grade] and unit.grade or "normal"

		counts[grade] = (counts[grade] or 0) + 1
	end

	local parts = {}

	for _, grade in ipairs(GRADE_ORDER) do
		parts[#parts + 1] = GRADE_CODE[grade] .. tostring(counts[grade] or 0)
	end

	return table.concat(parts)
end

-- 阵容明细串: 每单位 "sym:rank:品质码:subclass:x:y", 单位间以 ; 分隔
local function unitListLine(units)
	local lines = {}

	for _, unit in ipairs(units) do
		lines[#lines + 1] = table.concat({
			cleanField(unit.sym),
			floorNum(unit.rank),
			GRADE_CODE[unit.grade] or "n",
			cleanField(unit.subclass),
			unit.x and floorNum(unit.x) or "",
			unit.y and floorNum(unit.y) or ""
		}, ":")
	end

	return table.concat(lines, ";")
end

-- 已激活核心的 key 列表 (cores 模块未加载时为空)
local function coresList()
	local cores = package.loaded["src.game.cores"]
	local out = {}

	if cores and cores.getActive then
		for _, entry in ipairs(cores.getActive() or {}) do
			if type(entry) == "table" and entry.key then
				out[#out + 1] = cleanField(entry.key)
			end
		end
	end

	return out
end

-- 已购道具列表, 每项 "id:等级"
local function itemsList()
	local ui = rawget(_G, "ui")
	local out = {}
	local purchased = type(ui) == "table" and type(ui._itemPurchased) == "table" and ui._itemPurchased or {}

	for _, entry in ipairs(purchased) do
		if type(entry) == "table" then
			out[#out + 1] = cleanField(entry.id or entry.key) .. ":" .. floorNum(entry.level)
		end
	end

	return out
end

-- 已解锁升级的 id 列表 (排序; 跳过 "__" 前缀的内部项)
local function upgradesList()
	local upgrade = package.loaded["src.ui.upgrade"]
	local out = {}

	if upgrade and upgrade.getUpgradeState then
		local ok, state = pcall(upgrade.getUpgradeState)

		if ok and type(state) == "table" then
			for key, value in pairs(state) do
				if value == true and type(key) == "string" and key:sub(1, 2) ~= "__" then
					out[#out + 1] = key
				end
			end
		end
	end

	table.sort(out)

	return out
end

local function gameVersion()
	return require("src.data.constants").VERSION
end

-- 生成 32 位十六进制 runId: 种子混了墙钟时间与帧时钟的分数部分
local function newRunId()
	local t = now()
	local seed = floorNum(os.time()) % 2147483647 + floorNum(t % 1 * 1000000) + floorNum(os.clock() * 1000000)
	local rng = love and love.math and love.math.newRandomGenerator and love.math.newRandomGenerator(seed, floorNum(t * 1000) % 2147483647)
	local parts = {}

	for i = 1, 32 do
		parts[i] = ("%x"):format(rng and rng:random(0, 15) or math.random(0, 15))
	end

	return table.concat(parts)
end

-- 当前老虎机名称 (machines 模块未加载时为 nil)
local function machineName()
	local machines = package.loaded["src.game.machines"]

	if machines and machines.get then
		return cleanField(machines.get())
	end

	return nil
end

-- 从游戏状态里取出当前对局的 report (无尽看 endless, 战役看 campaignRun);
-- 沙盒模式或已出结果的对局返回 nil
local function reportOf(state)
	if type(state) ~= "table" or state.sandboxMode then
		return nil
	end

	local holder = type(state.endless) == "table" and state.endless or type(state.campaignRun) == "table" and state.campaignRun
	local report = holder and holder.report

	if type(report) ~= "table" or report.result then
		return nil
	end

	return report
end

M.reportOf = reportOf

-- 往 report.inputs 里追加一条流水: "序号|已玩秒数|类型|参数...",
-- 参数经 cleanLine 清洗; 战役 ledger 模式下顺带通知 ledger 脏了
local function inputLog(report, kind, ...)
	if M.MAX_INPUTS <= #report.inputs then
		report.truncated = true

		return
	end

	local parts = {
		floorNum(report.next or 1),
		round1(touchPlayed(report)),
		kind
	}

	for i = 1, select("#", ...) do
		parts[#parts + 1] = cleanLine(select(i, ...))
	end

	report.inputs[#report.inputs + 1] = table.concat(parts, "|")

	if report.ledger == 1 and M._ledgerNote then
		M._ledgerNote(report, kind)
	end
end

-- 数字转字符串 (%.14g); 非有限数一律 "0"
local function numFmt(value)
	local n = tonumber(value)

	if not n or n ~= n or n == math.huge or n == -math.huge then
		return "0"
	end

	return ("%.14g"):format(n)
end

-- 四项属性拼成 "hp:atk:aspd:distance" (经 numFmt 格式化, 保留小数)
function M.statLine(a, b, c, d)
	return table.concat({
		numFmt(a),
		numFmt(b),
		numFmt(c),
		numFmt(d)
	}, ":")
end

-- 五档品质概率串 (顺序同 GRADE_ORDER 的前五档)
function M.gradeOddsLine()
	local constants = require("src.data.constants")
	local probabilities = type(constants.unitGrades) == "table" and type(constants.unitGrades.probabilities) == "table" and constants.unitGrades.probabilities or {}
	local parts = {}

	for i = 1, 5 do
		parts[i] = numFmt(probabilities[GRADE_ORDER[i]])
	end

	return table.concat(parts, ":")
end

local SYMBOL_ORDER = {
	"W",
	"A",
	"S",
	"M",
	"H",
	"D",
	"Joker"
}

-- 七种符号的权重串; 优先用 cores 模块的基准权重, 否则用 constants 里的
function M.symbolOddsLine()
	local constants = require("src.data.constants")
	local cores = package.loaded["src.game.cores"]
	local weights

	if type(cores) == "table" and type(cores.baseSymbolWeights) == "function" then
		weights = cores.baseSymbolWeights()
	end

	if type(weights) ~= "table" then
		weights = type(constants.slot) == "table" and constants.slot.symbolWeights or {}
	end

	local parts = {}

	for i, sym in ipairs(SYMBOL_ORDER) do
		parts[i] = numFmt(weights[sym])
	end

	return table.concat(parts, ":")
end

-- 赔率快照 { grade = ..., sym = ... } (任一失败则缺该项)
local function oddsSnapshot()
	local snapshot = {}
	local okGrade, grade = pcall(M.gradeOddsLine)

	if okGrade then
		snapshot.grade = grade
	end

	local okSym, sym = pcall(M.symbolOddsLine)

	if okSym then
		snapshot.sym = sym
	end

	return snapshot
end

-- 取一个单位的预设属性行: 有 subclass 时按 promotion_stats 的基准属性,
-- 并反查出字典序最小的 subclass 名; 否则走状态自带的 reportPreset
local function unitPreset(state, unit)
	local subclass = unit.subclass

	if subclass ~= nil and subclass ~= "" then
		local promotion = require("src.game.promotion_stats")
		local stats = promotion.getSubclassBaseStats({
			id = subclass,
			name = subclass,
			sym = unit.sym
		})

		if type(stats) ~= "table" then
			return nil
		end

		local best = nil

		for key, value in pairs(type(promotion.subclassStats) == "table" and promotion.subclassStats or {}) do
			if value == stats and (best == nil or tostring(key) < best) then
				best = tostring(key)
			end
		end

		return cleanField(best or subclass), M.statLine(stats.hp, stats.atk, stats.aspd, stats.distance)
	end

	if type(state.reportPreset) ~= "function" then
		return nil
	end

	local hp, atk, aspd, distance = state.reportPreset(state, unit.sym)

	if not hp then
		return nil
	end

	return cleanField(unit.sym), M.statLine(hp, atk, aspd, distance)
end

local MAX_STATS = 300

-- 把阵容各单位的属性行收进 report.stats (上限 MAX_STATS 个键,
-- 同名冲突时第二个存到 "键~" 下)
local function collectStats(report, state, units)
	if type(report.stats) ~= "table" then
		report.stats = {}
	end

	local count = 0

	for _ in pairs(report.stats) do
		count = count + 1
	end

	for _, unit in ipairs(units) do
		local ok, name, line = pcall(unitPreset, state, unit)

		if ok and name and line then
			if report.stats[name] == nil then
				if count < MAX_STATS then
					report.stats[name] = line
					count = count + 1
				end
			elseif report.stats[name] ~= line and report.stats[name .. "~"] == nil and count < MAX_STATS then
				report.stats[name .. "~"] = line
				count = count + 1
			end
		end
	end
end

local MAX_GOT = 200

-- 生成掉落记录的键: 品质码 + 来源标记 + 可选的 "@概率" 后缀。
-- 标记: r 普通, k Joker, x 沙盒强制品质, j 特殊大奖第五抽, g 金杠杆升级,
--       b 品质保底, f 环境指定品质, q Joker 咧嘴 roll, t 石头激活
local function gradeTag(sym, unit, opts)
	local code = GRADE_CODE[unit.grade] or "n"
	local chance = tonumber(unit.gradeChance)
	local env = type(opts) == "table" and opts or {}
	local tag = "r"

	if sym == "Joker" then
		chance = nil
		tag = "k"
	elseif unit.sandboxForcedGrade == true then
		tag = "x"
	elseif env.specialJackpot5th == true then
		chance = nil
		tag = "j"
	elseif unit.goldenLeverUpgrade == true and chance == nil then
		tag = "g"
	elseif unit.gradeFloor == true then
		tag = "b"
	elseif type(env.grade) == "string" then
		tag = "f"
	elseif unit.jokerGrinRolls ~= nil then
		tag = "q"
	else
		local ui = rawget(_G, "ui")
		local stone = type(ui) == "table" and ui._stoneActivated

		if type(stone) == "table" and stone.active then
			tag = "t"
		end
	end

	if chance and (chance ~= chance or chance < 0 or chance > 1) then
		chance = nil
	end

	return code .. tag .. (chance and "@" .. ("%.6g"):format(chance) or "")
end

-- 记录一次生成/掉落: 以 gradeTag 为键计数进 report.got (上限 MAX_GOT 个键)
function M.noteSpawn(state, sym, unit, opts)
	local report = reportOf(state)

	if not report then
		return
	end

	if not report.ev then
		return
	end

	if type(unit) ~= "table" then
		return
	end

	local ok, key = pcall(gradeTag, sym, unit, opts)

	if not ok or type(key) ~= "string" then
		return
	end

	if type(report.got) ~= "table" then
		report.got = {}
	end

	if report.got[key] == nil then
		local count = 0

		for _ in pairs(report.got) do
			count = count + 1
		end

		if MAX_GOT <= count then
			return
		end
	end

	report.got[key] = (tonumber(report.got[key]) or 0) + 1
end

-- 掉落计数表转 "键=数;键=数" 串 (键排序, 只收正数)
local function gotLine(got)
	if type(got) ~= "table" then
		return nil
	end

	local keys = {}

	for key, value in pairs(got) do
		if type(key) == "string" and (tonumber(value) or 0) > 0 then
			keys[#keys + 1] = key
		end
	end

	if #keys == 0 then
		return nil
	end

	table.sort(keys)

	for i, key in ipairs(keys) do
		keys[i] = key .. "=" .. floorNum(got[key])
	end

	return table.concat(keys, ";")
end

-- 军队汇总串: "人数:总血量:总伤害:总DPS:最大距离" (后四项四舍五入取整)
local function armyLine(battle)
	local count = 0
	local hpSum = 0
	local dmgSum = 0
	local dpsSum = 0
	local maxDistance = 0

	for _, unit in ipairs(type(battle.allies) == "table" and battle.allies or {}) do
		if type(unit) == "table" and unit.side == "ally" and isRosterUnit(unit) then
			local period = tonumber(unit.atkPeriod) or 0
			local dmg = tonumber(unit.dmg) or 0

			count = count + 1
			hpSum = hpSum + (tonumber(unit.maxhp) or 0)
			dmgSum = dmgSum + dmg

			if period > 0 then
				dpsSum = dpsSum + dmg / period
			end

			maxDistance = math.max(maxDistance, tonumber(unit.distance) or 0)
		end
	end

	if count == 0 then
		return nil
	end

	return table.concat({
		count,
		floorNum(math.floor(hpSum + 0.5)),
		floorNum(math.floor(dmgSum + 0.5)),
		floorNum(math.floor(dpsSum + 0.5)),
		floorNum(math.floor(maxDistance + 0.5))
	}, ":")
end

-- 新建一份 report: 快照当前版本/赔率/升级/资源, 生成 runId
local function newReport(state, seed, mode)
	local report = {
		played = 0,
		next = 1,
		resumes = 0
	}

	report.format = M.FORMAT
	report.ev = M.EVIDENCE
	report.build = floorNum(require("src.data.constants").HOTFIX)
	report.odds = oddsSnapshot()
	report.stats = {}
	report.runId = newRunId()
	report.game = gameVersion()
	report.edition = cleanField(rawget(_G, "GameEditionMode"))
	report.stage = floorNum(type(state) == "table" and (state.stage or state.currentStage) or 1)
	report.seed = floorNum(seed)
	report.machine = machineName()
	report.started = floorNum(os.time())
	report.upgrades = upgradesList()
	report.startGold = goldNow()
	report.startEssence = essenceNow()
	report.waves = {}
	report.inputs = {}

	if mode == "campaign" then
		report.mode = "campaign"
		report.difficulty = math.max(1, math.min(3, floorNum(type(state) == "table" and state.difficulty or 1)))
		report.clock = 0
		report.ledger = 1
	end

	touchPlayed(report)

	return report
end

M.new = newReport

-- 导出: report 本身即导出格式, 非 table 直接 nil
local function exportReport(report)
	if type(report) ~= "table" then
		return nil
	end

	return report
end

M.export = exportReport

-- 波次记录保留的字段 (导入时按这个白名单清洗)
local WAVE_KEYS = {
	"wave",
	"battle",
	"real",
	"prep",
	"gold0",
	"gold1",
	"ess0",
	"ess1",
	"base0",
	"base1",
	"deaths",
	"units",
	"cores",
	"items",
	"at",
	"rush"
}

-- 清洗一条波次记录: 时间类字段保留一位小数, 计数类取整,
-- got/army 字符串有长度上限
local function cleanWave(wave)
	if type(wave) ~= "table" then
		return nil
	end

	local out = {}

	for _, key in ipairs(WAVE_KEYS) do
		if wave[key] ~= nil then
			if key == "battle" or key == "real" or key == "prep" or key == "at" or key == "rush" then
				out[key] = round1(wave[key])
			else
				out[key] = floorNum(wave[key])
			end
		end
	end

	if wave.won ~= nil then
		out.won = wave.won == true
	end

	if type(wave.grades) == "string" then
		out.grades = wave.grades
	end

	if type(wave.got) == "string" and #wave.got <= 4000 then
		out.got = wave.got
	end

	if type(wave.army) == "string" and #wave.army <= 200 then
		out.army = wave.army
	end

	return out
end

-- 受限拷贝字符串键表: 键长 <= 120; numeric 时值须可转数字并以数字本身存储,
-- 否则值须是长度 <= 200 的字符串
local function copyLimited(source, limit, numeric)
	local out = {}
	local count = 0

	for key, value in pairs(type(source) == "table" and source or {}) do
		if count >= limit then
			break
		end

		if type(key) == "string" and #key <= 120 then
			if numeric then
				if tonumber(value) then
					out[key] = tonumber(value)
					count = count + 1
				end
			elseif type(value) == "string" and #value <= 200 then
				out[key] = value
				count = count + 1
			end
		end
	end

	return out
end

-- 受限拷贝字符串数组: 遇到非字符串即停
local function copyStringList(source, limit)
	local out = {}

	for _, value in ipairs(type(source) == "table" and source or {}) do
		if type(value) ~= "string" then
			break
		end

		if limit <= #out then
			break
		end

		out[#out + 1] = value
	end

	return out
end

-- 导入一份已保存的 report 数据: 校验格式与未结束, 逐字段清洗,
-- resumes + 1 并记一条 "resume" 流水; runId 不合法 (非 32 位十六进制) 时重新生成
local function importReport(data)
	if type(data) ~= "table" or data.format ~= M.FORMAT or data.result ~= nil then
		return nil
	end

	local report = {}

	report.format = M.FORMAT
	report.runId = type(data.runId) == "string" and data.runId:match("^%x+$") and #data.runId == 32 and data.runId or newRunId()
	report.game = type(data.game) == "string" and data.game or nil
	report.edition = type(data.edition) == "string" and data.edition or nil
	report.stage = floorNum(data.stage)
	report.seed = floorNum(data.seed)
	report.machine = type(data.machine) == "string" and data.machine or nil
	report.started = floorNum(data.started)
	report.upgrades = copyStringList(data.upgrades, 1000)
	report.startGold = data.startGold ~= nil and floorNum(data.startGold) or nil
	report.startEssence = data.startEssence ~= nil and floorNum(data.startEssence) or nil
	report.played = round1(data.played)
	report.resumes = floorNum(data.resumes) + 1
	report.next = math.max(1, floorNum(data.next))
	report.lastEnd = data.lastEnd ~= nil and round1(data.lastEnd) or nil
	report.form = type(data.form) == "string" and data.form or nil
	report.partial = data.partial == true or nil
	report.truncated = data.truncated == true or nil
	report.waves = {}
	report.inputs = copyStringList(data.inputs, M.MAX_INPUTS)

	if data.ev ~= nil then
		report.ev = floorNum(data.ev)
		report.build = data.build ~= nil and floorNum(data.build) or nil
		report.mixed = data.mixed == true or report.build ~= floorNum(require("src.data.constants").HOTFIX) or nil
		report.odds = copyLimited(data.odds, 8)
		report.stats = copyLimited(data.stats, MAX_STATS)
		report.got = copyLimited(data.got, MAX_GOT, true)
	end

	if data.mode == "campaign" then
		report.mode = "campaign"
		report.difficulty = math.max(1, math.min(3, floorNum(data.difficulty)))
		report.clock = math.max(0, tonumber(data.clock) or 0)
		report.ledger = data.ledger == 1 and 1 or nil
		report.rewound = data.rewound == true or nil
	end

	for _, wave in ipairs(type(data.waves) == "table" and data.waves or {}) do
		local cleaned = cleanWave(wave)

		if not cleaned or M.MAX_WAVES <= #report.waves then
			break
		end

		report.waves[#report.waves + 1] = cleaned
	end

	report.cur = cleanWave(data.cur)
	touchPlayed(report)
	inputLog(report, "resume", gameVersion())

	return report
end

M.import = importReport

-- 残缺 report: 数据不可用时的占位 (标记 partial, 战役导入失败时用)
local function partialReport(state, seed, mode)
	local report = M.new(state, seed, mode)

	report.partial = true

	return report
end

M.partial = partialReport

-- 波次开始: 开一条 cur 记录 (起始时刻/备战时长/资源快照),
-- 并把阵容串记成 "battle" 流水 (与上波相同则只记 "=")
local function waveStart(state)
	local report = reportOf(state)

	if not report then
		return
	end

	local t = touchPlayed(report)
	local waveId = floorNum(state.wave and state.wave.id)

	report.next = waveId
	report.machine = report.machine or machineName()

	local cur = {
		wave = waveId,
		at = round1(t),
		prep = round1(t - (tonumber(report.lastEnd) or 0)),
		gold0 = goldNow(),
		ess0 = essenceNow(),
		base0 = floorNum(state.baseHP)
	}

	report.cur = cur

	local roster = rosterList(state)
	local form = unitListLine(roster)

	inputLog(report, "battle", form == report.form and "=" or form)

	report.form = form

	if report.ev then
		cur.got = gotLine(report.got)
		report.got = nil
		pcall(collectStats, report, state, roster)
	end
end

M.waveStart = waveStart

-- 波次结算: 补全 cur 的实耗时长/胜负/死亡/资源与阵容统计后归档进 waves
local function finalizeWave(report, state, result)
	local cur = report.cur

	if type(cur) ~= "table" then
		return
	end

	local t = touchPlayed(report)
	local roster = rosterList(state)

	cur.real = round1(t - (tonumber(cur.at) or t))
	cur.at = nil
	cur.battle = round1(result.duration)

	if cur.rush then
		cur.rush = round1(cur.rush)
	end

	cur.won = result.victory == true
	cur.deaths = floorNum(result.allyDeaths)

	local gold1 = goldNow()
	local essence1 = essenceNow()

	cur.base1 = floorNum(state.baseHP)
	cur.ess1 = essence1
	cur.gold1 = gold1
	cur.grades = gradeCountLine(roster)
	cur.units = #roster

	local cores = coresList()
	local items = itemsList()

	cur.items = #items
	cur.cores = #cores

	if #report.waves < M.MAX_WAVES then
		report.waves[#report.waves + 1] = cur
	else
		report.truncated = true
	end

	report.cur = nil
	report.lastEnd = round1(t)
	report.next = floorNum(cur.wave) + 1
end

-- 波次结束 (外部入口): result 须为 table
function M.waveEnd(state, result)
	local report = reportOf(state)

	if not report then
		return
	end

	if type(result) ~= "table" then
		return
	end

	finalizeWave(report, state, result)
end

-- 无尽模式结算: 补结算当前波, 写 result, 存 last (flag 时另存 best),
-- 通知成就系统
function M.finish(state, summary, flag, score)
	local report = reportOf(state)

	if not report then
		return nil
	end

	if type(summary) ~= "table" then
		return nil
	end

	finalizeWave(report, state, {
		victory = false,
		duration = state._waveTimeAcc,
		allyDeaths = state._allyDeathsWave
	})

	report.result = {
		wave = floorNum(summary.wave),
		pct = floorNum(summary.pct),
		score = floorNum(score),
		ended = floorNum(os.time()),
		played = round1(report.played),
		cores = coresList(),
		items = itemsList()
	}
	report.played = round1(report.played)
	M.store(report, flag == true)
	require("src.game.achievements").onRunEnd(state, false)

	return report
end

-- 开始战役对局: 在 state.campaignRun 上挂 report 与成就状态
function M.beginCampaign(state, seed)
	if type(state) ~= "table" or type(state.endless) == "table" then
		return nil
	end

	state.campaignRun = {
		report = M.new(state, seed, "campaign"),
		ach = require("src.game.achievements").newRun()
	}

	return state.campaignRun
end

-- 导出战役对局 (report + 成就)
function M.exportCampaign(state)
	if type(state) ~= "table" or type(state.endless) == "table" or type(state.campaignRun) ~= "table" then
		return nil
	end

	return {
		report = M.export(state.campaignRun.report),
		ach = require("src.game.achievements").exportRun(state.campaignRun.ach)
	}
end

-- 导入战役对局: report 合法且为战役模式时走 settleResume 对账,
-- 否则用一份 partial report 占位
function M.importCampaign(state, data)
	if type(state) ~= "table" or type(state.endless) == "table" then
		return nil
	end

	local report = type(data) == "table" and M.import(data.report) or nil

	if report and report.mode == "campaign" then
		M.settleResume(report)
	else
		report = M.partial(state, 0, "campaign")
	end

	state.campaignRun = {
		report = report,
		ach = require("src.game.achievements").importRun(type(data) == "table" and data.ach or nil)
	}

	return state.campaignRun
end

-- 每帧调用: 先排空 ledger 完成消息; 战斗中给 cur 补军队汇总;
-- 战役模式累计 clock 并驱动 ledger 落盘节拍
function M.frame(dt)
	M._drainLedger()

	local state = rawget(_G, "battlefield")
	local report = reportOf(state)

	if not report then
		return
	end

	local cur = report.cur

	if report.ev and type(cur) == "table" and cur.army == nil and state.mode == "battle" then
		local ok, army = pcall(armyLine, state)

		if ok and army then
			cur.army = army
		end
	end

	if report.mode ~= "campaign" then
		return
	end

	dt = tonumber(dt) or 0

	if dt > 0 and dt < 3600 then
		report.clock = (tonumber(report.clock) or 0) + dt
	end

	if report.ledger == 1 then
		M._ledgerTick(report)
	end
end

-- 快进倍率: 游戏内时间流速快于真实时间的比例 (rush 补偿 played 用)
M.RUSH_REAL = 0.5263157894736842

-- 快进补偿: 游戏时间比真实时间多走的部分补进 played (战役另补 clock),
-- 当前波的加速时长累计到 cur.rush
function M.rush(state, gameDt, realDt)
	local report = reportOf(state)

	gameDt = tonumber(gameDt) or 0
	realDt = math.max(0, tonumber(realDt) or 0)

	if not report or gameDt <= 0 or gameDt >= 60 then
		return
	end

	if type(report.cur) == "table" then
		report.cur.rush = (tonumber(report.cur.rush) or 0) + gameDt
	end

	local extra = gameDt * M.RUSH_REAL - realDt

	if extra <= 0 then
		return
	end

	report.played = (tonumber(report.played) or 0) + extra

	if report.mode == "campaign" then
		report.clock = (tonumber(report.clock) or 0) + extra
	end
end

-- 结算资格标记: 有任一标记则成绩不计入排行榜
local function flagsOf(report)
	local flags = {}

	if (tonumber(report.resumes) or 0) > 0 then
		if report.rewound then
			flags[#flags + 1] = "rewound"
		elseif report.ledger ~= 1 then
			flags[#flags + 1] = "resumed"
		end
	end

	if report.partial then
		flags[#flags + 1] = "partial"
	end

	if report.truncated then
		flags[#flags + 1] = "truncated"
	end

	local tutorial = rawget(_G, "Tutorial")

	if type(tutorial) == "table" and tutorial.isRunning and tutorial.isRunning() then
		flags[#flags + 1] = "tutorial"
	end

	return flags
end

-- 战役结算: 未通关时先补结算当前波; 写 result (含资格判定),
-- 存档, 合格且通关时提交排行榜, 通知成就系统
function M.finishCampaign(state, cleared)
	local report = reportOf(state)

	if not report or report.mode ~= "campaign" then
		return nil
	end

	if not cleared then
		finalizeWave(report, state, {
			victory = false,
			duration = state._waveTimeAcc,
			allyDeaths = state._allyDeathsWave
		})
	end

	touchPlayed(report)

	local flags = flagsOf(report)
	local clockMs = math.floor((tonumber(report.clock) or 0) * 1000 + 0.5)
	local lastWave = report.waves[#report.waves]

	report.result = {
		cleared = cleared == true,
		wave = floorNum(cleared and (state.clearWaveTarget or (lastWave and lastWave.wave)) or (state.wave and state.wave.id)),
		time = cleared and clockMs or nil,
		clock = clockMs,
		played = round1(report.played),
		ended = floorNum(os.time()),
		cores = coresList(),
		items = itemsList(),
		eligible = cleared == true and #flags == 0,
		why = flags
	}
	report.played = round1(report.played)
	M.storeCampaign(report)

	if report.result.eligible then
		require("src.leaderboard").submit(report)
	end

	require("src.game.achievements").onRunEnd(state, cleared == true)

	return report
end

-- 记一条流水到当前对局 (对局取自全局 battlefield)
function M.note(kind, ...)
	local report = reportOf(rawget(_G, "battlefield"))

	if report then
		inputLog(report, kind, ...)
	end
end

-- 记一条流水到指定状态的对局
function M.noteOn(state, kind, ...)
	local report = reportOf(state)

	if report then
		inputLog(report, kind, ...)
	end
end

-- 资源标记: 供 noteAbsorb 计算吞噬前后的资源差
function M.mark()
	return {
		gold = goldNow(),
		essence = essenceNow()
	}
end

-- 单位标签 "sym:rank:品质码" (非 table 单位为空串)
local function unitTag(unit)
	if type(unit) ~= "table" then
		return ""
	end

	return table.concat({
		cleanField(unit.sym),
		floorNum(unit.rank),
		GRADE_CODE[unit.grade] or "n"
	}, ":")
end

-- 记一条 "absorb" 流水: 双方标签、新 rank、以及相对 mark 的金币/精华差
function M.noteAbsorb(state, unitA, unitB, rankOverride, baseMark)
	local report = reportOf(state)

	if not report then
		return
	end

	baseMark = type(baseMark) == "table" and baseMark or M.mark()
	inputLog(report, "absorb", unitTag(unitA), unitTag(unitB), floorNum(rankOverride or unitB and unitB.rank), goldNow() - floorNum(baseMark.gold), essenceNow() - floorNum(baseMark.essence))
end

-- JSON 字符串转义回调: 引号/反斜杠/常用控制符走短转义, 其余控制符走 \uXXXX
local function jsonEscape(text)
	return "\"" .. text:gsub("[%c\"\\]", function(char)
		if char == "\"" then
			return "\\\""
		end

		if char == "\\" then
			return "\\\\"
		end

		if char == "\n" then
			return "\\n"
		end

		if char == "\r" then
			return "\\r"
		end

		if char == "\t" then
			return "\\t"
		end

		return ("\\u%04x"):format(char:byte())
	end) .. "\""
end

-- JSON 编码 (递归, 深度上限 32): 整数走 %d, 其余数字 %.14g,
-- 非有限数与不支持的类型一律 null; table 按 # 与键数是否相等区分数组/对象
local function jsonEncode(value, out, depth)
	local kind = type(value)

	if kind == "string" then
		out[#out + 1] = jsonEscape(value)
	elseif kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			out[#out + 1] = "null"
		elseif value == math.floor(value) and math.abs(value) < 9007199254740992 then
			out[#out + 1] = ("%d"):format(value)
		else
			out[#out + 1] = ("%.14g"):format(value)
		end
	elseif kind == "boolean" then
		out[#out + 1] = value and "true" or "false"
	elseif kind == "table" and depth < 32 then
		local length = #value
		local count = 0

		for _ in pairs(value) do
			count = count + 1
		end

		if count == length then
			out[#out + 1] = "["

			for i = 1, length do
				if i > 1 then
					out[#out + 1] = ","
				end

				jsonEncode(value[i], out, depth + 1)
			end

			out[#out + 1] = "]"
		else
			local keys = {}

			for key in pairs(value) do
				keys[#keys + 1] = tostring(key)
			end

			table.sort(keys)
			out[#out + 1] = "{"

			for i, key in ipairs(keys) do
				if i > 1 then
					out[#out + 1] = ","
				end

				out[#out + 1] = jsonEscape(key) .. ":"

				local item = value[key]

				if item == nil then
					item = value[tonumber(key)]
				end

				jsonEncode(item, out, depth + 1)
			end

			out[#out + 1] = "}"
		end
	else
		out[#out + 1] = "null"
	end
end

function M.json(value)
	local out = {}

	jsonEncode(value, out, 0)

	return table.concat(out)
end

-- 无尽存档文件名: "endless_reports/stage<关卡>_<名>.txt"
function M.fileName(stage, name)
	return ("%s/stage%d_%s.txt"):format(M.DIR, floorNum(stage), name)
end

-- 写文件: 有 M._write 注入时走注入, 否则走 love.filesystem
-- (写前确保目录存在); 返回是否成功
local function writeFile(name, content, dir)
	if M._write then
		return M._write(name, content)
	end

	local fs = love and love.filesystem

	if not fs or not fs.write then
		return false
	end

	if fs.createDirectory then
		pcall(fs.createDirectory, dir or M.DIR)
	end

	local ok, result = pcall(fs.write, name, content)

	return ok and result == true
end

-- 读文件: 有 M._read 注入时走注入, 否则走 love.filesystem
-- (须先 getInfo 确认是文件); 读不到返回 nil
local function readFile(name)
	if M._read then
		return M._read(name)
	end

	local fs = love and love.filesystem

	if not fs or not fs.read or not fs.getInfo or not fs.getInfo(name, "file") then
		return nil
	end

	local ok, data = pcall(fs.read, name)

	return ok and type(data) == "string" and data or nil
end

-- ledger 节拍: 每 LEDGER_EVERY 秒至少落盘一次, 脏了则 LEDGER_SOON 秒后落盘
M.LEDGER_EVERY = 5
M.LEDGER_SOON = 1

-- 不触发 ledger 落盘的流水类型 (纯标记类)
local NOTE_KINDS = {
	speed = true,
	resume = true
}
-- 立即触发 ledger 落盘的流水类型 (关键节点)
local FLUSH_KINDS = {
	pay = true,
	spin = true,
	battle = true
}
-- report -> ledger 状态 { dirty = bool, at = 上次落盘时的 clock } (弱键)
local ledgerState = setmetatable({}, {
	__mode = "k"
})

-- 统计流水里非"标记类"的条数 (ledger 对账用: 校验本地流水没被回滚/篡改)
local function countNonNoteInputs(inputs)
	local count = 0

	for _, line in ipairs(type(inputs) == "table" and inputs or {}) do
		local kind = type(line) == "string" and line:match("^[^|]*|[^|]*|([^|]*)")

		if kind and not NOTE_KINDS[kind] then
			count = count + 1
		end
	end

	return count
end

-- ledger 文件名: "campaign_reports/ledger_stage<关卡>.txt"
function M.ledgerFileName(stage)
	return ("%s/ledger_stage%d.txt"):format(M.CAMPAIGN_DIR, floorNum(stage))
end

local ledgerThread = nil
local ledgerIn = nil
local ledgerOut = nil
local ledgerSeq = 0
local ledgerPending = {}

-- ledger 后台写线程: 从输入通道批量取任务 (同名只保留最新一份),
-- 逐个写文件并把 { name, seq, ok, seconds } 回报到输出通道;
-- 收到非 table 消息即在处理完当前批次后退出
local function ledgerWorker(inputChannel, outputChannel)
	if jit then
		jit.off()
	end

	require("love.thread")
	require("love.filesystem")
	require("love.timer")

	while true do
		local batch = {}
		local order = {}
		local first = inputChannel:demand()
		local stop = type(first) ~= "table"

		if not stop then
			order[1] = first.name
			batch[first.name] = first
		end

		while not stop do
			local message = inputChannel:pop()

			if message == nil then
				break
			end

			if type(message) ~= "table" then
				stop = true
				break
			end

			if not batch[message.name] then
				order[#order + 1] = message.name
			end

			batch[message.name] = message
		end

		for _, name in ipairs(order) do
			local job = batch[name]
			local started = love.timer.getTime()

			if job.dir then
				pcall(love.filesystem.createDirectory, job.dir)
			end

			local ok, result = pcall(love.filesystem.write, job.name, job.content)

			outputChannel:push({
				name = job.name,
				seq = job.seq,
				ok = ok and result == true,
				seconds = love.timer.getTime() - started
			})
		end

		if stop then
			break
		end
	end
end

-- 是否具备原生写文件能力 (love.filesystem.write 是 C 函数且未被注入覆盖)
local function hasNativeWrite()
	if not love or not love.filesystem or not love.filesystem.write or M._write then
		return false
	end

	local ok, info = pcall(debug.getinfo, love.filesystem.write, "S")

	return ok and type(info) == "table" and info.what == "C"
end

-- 确保 ledger 写线程已启动 (线程函数以 string.dump 形式打包传给新线程);
-- 不具备条件时返回 false, 调用方回退到同步写
local function ensureLedgerThread()
	if ledgerThread ~= nil then
		return ledgerThread ~= false and ledgerThread:isRunning()
	end

	if not hasNativeWrite() or not love.thread or not love.thread.newThread or not love.filesystem.newFileData then
		return false
	end

	local ok, thread = pcall(function()
		return love.thread.newThread(love.filesystem.newFileData(string.dump(ledgerWorker), "ledger_writer.lua"))
	end)

	if not ok or not thread then
		ledgerThread = false

		return false
	end

	ledgerIn = love.thread.newChannel()
	ledgerOut = love.thread.newChannel()
	thread:start(ledgerIn, ledgerOut)
	ledgerThread = thread

	return true
end

-- 排空 ledger 完成消息: 序号对上的 pending 视为落盘成功并清除;
-- 单次写超过 0.25 秒时上报诊断
local function drainLedger()
	if not ledgerOut then
		return
	end

	while true do
		local message = ledgerOut:pop()

		if type(message) ~= "table" then
			break
		end

		local pending = ledgerPending[message.name]

		if pending and pending.seq == message.seq and message.ok then
			ledgerPending[message.name] = nil
		end

		local seconds = tonumber(message.seconds) or 0
		local diagnostics = package.loaded["src.runtime_diagnostics"]

		if seconds >= 0.25 and type(diagnostics) == "table" and diagnostics.recordOperation then
			pcall(diagnostics.recordOperation, "ledger write on its worker", seconds, tostring(message.name))
		end
	end
end

M._drainLedger = drainLedger

-- ledger 写线程是否正在运行
function M.ledgerOnWorker()
	return ledgerThread ~= nil and ledgerThread ~= false and ledgerThread:isRunning()
end

-- 是否所有 ledger 写入都已确认落盘
function M.ledgerSettled()
	drainLedger()

	return next(ledgerPending) == nil
end

-- 关闭 ledger 写线程 (发停止信号并等待退出)
function M.closeLedger()
	if ledgerThread and ledgerThread:isRunning() then
		ledgerIn:push("stop")
		ledgerThread:wait()
	end

	drainLedger()

	ledgerThread = false
end

-- 落盘一份 ledger 快照: 只存 runId/有效流水数/clock/played,
-- 优先走后台线程, 否则同步写文件
local function pushLedger(report)
	local state = ledgerState[report] or {}

	ledgerState[report] = state
	state.dirty = false
	state.at = tonumber(report.clock) or 0

	local content = "return " .. require("src.save").serialize({
		runId = report.runId,
		n = countNonNoteInputs(report.inputs),
		clock = tonumber(report.clock) or 0,
		played = tonumber(report.played) or 0
	})
	local name = M.ledgerFileName(report.stage)

	if ensureLedgerThread() then
		ledgerSeq = ledgerSeq + 1
		ledgerPending[name] = {
			seq = ledgerSeq,
			content = content
		}
		ledgerIn:push({
			seq = ledgerSeq,
			name = name,
			dir = M.CAMPAIGN_DIR,
			content = content
		})

		return true
	end

	return writeFile(name, content, M.CAMPAIGN_DIR)
end

-- 读 ledger 快照: 有未确认的 pending 时直接用 pending 的内容
function M.readLedger(stage)
	local name = M.ledgerFileName(stage)

	drainLedger()

	local pending = ledgerPending[name]
	local content = pending and pending.content or readFile(name)

	if not content then
		return nil
	end

	local decoded = require("src.data.safe_lua_table").decode(content)

	return type(decoded) == "table" and decoded or nil
end

-- 流水记账钩子: 标记类忽略, 关键类立即落盘, 其余只标脏
function M._ledgerNote(report, kind)
	if NOTE_KINDS[kind] then
		return
	end

	if FLUSH_KINDS[kind] then
		pushLedger(report)

		return
	end

	local state = ledgerState[report] or {}

	ledgerState[report] = state
	state.dirty = true
end

-- ledger 节拍: 到期 (或 clock 回退) 或脏且过了短间隔时落盘;
-- 从未落过盘则立即落
function M._ledgerTick(report)
	local state = ledgerState[report]

	if not state or state.at == nil then
		pushLedger(report)

		return
	end

	local elapsed = (tonumber(report.clock) or 0) - state.at

	if M.LEDGER_EVERY <= elapsed or elapsed < 0 or (state.dirty and M.LEDGER_SOON <= elapsed) then
		pushLedger(report)
	end
end

-- 续局对账: 把末尾的 "resume" 流水摘掉后与 ledger 快照比对,
-- 流水变少或 runId 对不上则标记 rewound (成绩作废);
-- ledger 的 clock/played 更大时取 ledger 的值; 最后重新落盘
function M.settleResume(report)
	if type(report) ~= "table" or report.ledger ~= 1 then
		return report
	end

	local inputs = {}

	for i, line in ipairs(report.inputs or {}) do
		inputs[i] = line
	end

	if #inputs > 0 and tostring(inputs[#inputs]):match("^[^|]*|[^|]*|resume") then
		inputs[#inputs] = nil
	end

	local ledger = M.readLedger(report.stage)
	local ledgerOk = type(ledger) == "table" and ledger.runId == report.runId

	-- [?] ledger.n 的取整函数: 字节码里只确认是某个数值清洗辅助函数,
	-- n 恒为非负整数计数, floorNum 与 round1 结果相同, 此处取 floorNum
	if not ledgerOk or countNonNoteInputs(inputs) < floorNum(ledger.n) then
		report.rewound = true
	end

	if ledgerOk then
		for _, field in ipairs({
			"clock",
			"played"
		}) do
			local value = tonumber(ledger[field])

			if value and value == value and value < 10000000 and value > (tonumber(report[field]) or 0) then
				report[field] = value
			end
		end
	end

	pushLedger(report)

	return report
end

-- 保存无尽 report: 写 "last", asBest 时另写 "best"
function M.store(report, asBest)
	local content = "return " .. require("src.save").serialize(report)
	local ok = writeFile(M.fileName(report.stage, "last"), content)

	if asBest then
		ok = writeFile(M.fileName(report.stage, "best"), content) and ok
	end

	return ok
end

-- 读取无尽 report 并校验 format
function M.read(stage, name)
	local content = readFile(M.fileName(stage, name))

	if not content then
		return nil
	end

	local decoded = require("src.data.safe_lua_table").decode(content)

	return type(decoded) == "table" and decoded.format == M.FORMAT and decoded or nil
end

-- 战役存档文件名: "campaign_reports/stage<关卡>_d<难度>_<名>.txt"
function M.campaignFileName(stage, difficulty, name)
	return ("%s/stage%d_d%d_%s.txt"):format(M.CAMPAIGN_DIR, floorNum(stage), floorNum(difficulty), name)
end

-- 读取战役 report 并校验 format 与 mode
function M.readCampaign(stage, difficulty, name)
	local content = readFile(M.campaignFileName(stage, difficulty, name))

	if not content then
		return nil
	end

	local decoded = require("src.data.safe_lua_table").decode(content)

	return type(decoded) == "table" and decoded.format == M.FORMAT and decoded.mode == "campaign" and decoded or nil
end

-- 战役最佳成绩缓存 (键 "关卡:难度"; false 表示查过且无成绩)
local campaignBestCache = {}

function M.campaignBest(stage, difficulty)
	local key = floorNum(stage) .. ":" .. floorNum(difficulty)

	if campaignBestCache[key] == nil then
		local best = M.readCampaign(stage, difficulty, "best")

		campaignBestCache[key] = best and best.result and tonumber(best.result.time) or false
	end

	return campaignBestCache[key] or nil
end

-- 保存战役 report: 计算是否新纪录 (仅合格成绩), 写 "last",
-- 新纪录时另写 "best" 并更新缓存
function M.storeCampaign(report)
	local result = report.result or {}
	local key = floorNum(report.stage) .. ":" .. floorNum(report.difficulty)
	local best = M.campaignBest(report.stage, report.difficulty)

	result.newBest = result.eligible == true and (not best or result.time < best) or nil
	result.bestTime = result.newBest and result.time or best

	local content = "return " .. require("src.save").serialize(report)
	local ok = writeFile(M.campaignFileName(report.stage, report.difficulty, "last"), content, M.CAMPAIGN_DIR)

	if result.newBest then
		ok = writeFile(M.campaignFileName(report.stage, report.difficulty, "best"), content, M.CAMPAIGN_DIR) and ok
		campaignBestCache[key] = result.time
	end

	return ok
end

-- 取已结算完成的战役 report (有 result 才算), 否则 nil
function M.finishedCampaign(state)
	local run = type(state) == "table" and state.campaignRun

	if type(run) == "table" and type(run.report) == "table" and run.report.mode == "campaign" and type(run.report.result) == "table" then
		return run.report
	end

	return nil
end

-- 清空最佳成绩缓存 (测试/切换存档用)
function M._resetCampaignBest()
	campaignBestCache = {}
end

return M
