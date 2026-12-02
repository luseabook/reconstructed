-- achievements.lua 还原（由 LuaJIT 字节码反编译 + 对照反汇编手工修正）
-- 原文件: Slotbound-iOS/src/game/achievements.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 成就系统。维护解锁状态/无尽到达层数/任务与阵营计数等持久进度,
--           响应战斗事件 (波次结束、盟友死亡、老虎机获胜、吸收、协同等) 解锁成就,
--           并通过 update() 节流地把已解锁成就推送到 Steam。

if jit then
	jit.off(true, true)
end

local M = {
	STAGES = 6,
	DIFFICULTIES = 3,
	NORMAL = 2,
	HARD = 3,
	START_DELAY = 2,
	RETRY_WAIT = 60,
	STATS_RETRY = 1,
	HOUR = 3600,
	SPIN_LINES = 4,
	BLAST_SYMBOLS = 6,
	NUDGE_LINES = 3,
	BLAST_LINES = 4,
	SPIN_UNITS = 8,
	FIVE_RANK3 = 5,
	SOLO_WAVE = 5,
	FEW_UNITS = 3,
	FREE_SLOT_OPTION = "14",
	ABSORB_LV = 100,
	GOLD = 10000,
	JUDGEMENT_WAVE = 5,
	ABSORB_LINES = {
		"W",
		"A",
		"S",
		"M",
		"H",
		"D"
	}
}

M.LIST = {
	{
		kind = "win",
		id = "ACH_FIRST_WIN"
	},
	{
		kind = "clearAny",
		id = "ACH_FIRST_CLEAR"
	},
	{
		kind = "clear",
		stage = 1,
		id = "ACH_HARD_S1",
		difficulty = M.HARD
	},
	{
		kind = "clear",
		stage = 2,
		id = "ACH_HARD_S2",
		difficulty = M.HARD
	},
	{
		kind = "clear",
		stage = 3,
		id = "ACH_HARD_S3",
		difficulty = M.HARD
	},
	{
		kind = "clear",
		stage = 4,
		id = "ACH_HARD_S4",
		difficulty = M.HARD
	},
	{
		kind = "clear",
		stage = 5,
		id = "ACH_HARD_S5",
		difficulty = M.HARD
	},
	{
		kind = "clear",
		stage = 6,
		id = "ACH_HARD_S6",
		difficulty = M.HARD
	},
	{
		kind = "clearAll",
		id = "ACH_ALL_CLEARS"
	},
	{
		wave = 11,
		kind = "reach",
		id = "ACH_ENDLESS_10"
	},
	{
		kind = "reach",
		medal = "bronze",
		id = "ACH_ENDLESS_50"
	},
	{
		kind = "reach",
		medal = "silver",
		id = "ACH_ENDLESS_70"
	},
	{
		kind = "reach",
		medal = "gold",
		id = "ACH_ENDLESS_90"
	},
	{
		kind = "reach",
		medal = "abyss",
		id = "ACH_ENDLESS_110"
	},
	{
		wave = 130,
		kind = "reach",
		id = "ACH_ENDLESS_130"
	},
	{
		kind = "reachAll",
		medal = "abyss",
		id = "ACH_ENDLESS_ALL_ABYSS"
	},
	{
		kind = "event",
		id = "ACH_RANKED"
	},
	{
		kind = "event",
		id = "ACH_SPEEDRUN"
	},
	{
		kind = "event",
		id = "ACH_JACKPOT"
	},
	{
		kind = "event",
		hidden = true,
		id = "ACH_FIRST_JUDGEMENT_LOSS"
	},
	{
		kind = "event",
		id = "ACH_FOUR_LINES"
	},
	{
		kind = "event",
		id = "ACH_STONE"
	},
	{
		kind = "event",
		id = "ACH_BLAST_6"
	},
	{
		count = "quests",
		kind = "count",
		need = 30,
		id = "ACH_QUEST_30"
	},
	{
		kind = "event",
		id = "ACH_ABSORB"
	},
	{
		kind = "event",
		id = "ACH_RANK3"
	},
	{
		kind = "event",
		id = "ACH_LEGENDARY"
	},
	{
		kind = "event",
		id = "ACH_PRISM"
	},
	{
		kind = "event",
		id = "ACH_IMPRINT"
	},
	{
		kind = "event",
		id = "ACH_SYNERGY_MAX"
	},
	{
		count = "factions",
		kind = "count",
		id = "ACH_SYNERGY_ALL"
	},
	{
		kind = "event",
		id = "ACH_FIVE_RANK3"
	},
	{
		kind = "event",
		id = "ACH_ABSORB_SIX"
	},
	{
		kind = "event",
		id = "ACH_ABSORB_LV100"
	},
	{
		kind = "event",
		hidden = true,
		id = "ACH_JOKERS_2"
	},
	{
		kind = "event",
		id = "ACH_NO_BASE_DAMAGE"
	},
	{
		kind = "event",
		id = "ACH_NO_DEATHS"
	},
	{
		kind = "event",
		id = "ACH_NORMAL_ONLY_BOSS"
	},
	{
		kind = "event",
		id = "ACH_SOLO_WIN"
	},
	{
		kind = "event",
		id = "ACH_CLOSE_CALL"
	},
	{
		kind = "event",
		id = "ACH_NO_SHOP"
	},
	{
		kind = "event",
		id = "ACH_JUDGE_CLEAN"
	},
	{
		kind = "event",
		id = "ACH_GOLD_10000"
	},
	{
		kind = "event",
		hidden = true,
		id = "ACH_LAST_HEART"
	},
	{
		kind = "event",
		id = "ACH_DAVID"
	},
	{
		kind = "event",
		id = "ACH_THREE_UNITS"
	},
	{
		kind = "event",
		id = "ACH_BABYLON"
	},
	{
		kind = "event",
		id = "ACH_NO_RANK2"
	},
	{
		kind = "event",
		id = "ACH_LOYAL"
	},
	{
		kind = "event",
		id = "ACH_NO_ASSIST"
	},
	{
		kind = "event",
		id = "ACH_NUDGE_3LINES"
	},
	{
		kind = "event",
		id = "ACH_BLAST_4LINES"
	},
	{
		kind = "event",
		id = "ACH_PURE_FACTION"
	},
	{
		kind = "event",
		id = "ACH_EIGHT_SUMMONS"
	},
	{
		count = "codex",
		kind = "count",
		set = "units",
		id = "ACH_CODEX_UNITS"
	},
	{
		count = "codex",
		kind = "count",
		set = "enemies",
		id = "ACH_CODEX_ENEMIES"
	},
	{
		count = "codex",
		kind = "count",
		set = "cores",
		id = "ACH_CODEX_CORES"
	},
	{
		count = "codex",
		kind = "count",
		set = "items",
		id = "ACH_CODEX_ITEMS"
	},
	{
		count = "upgrades",
		kind = "count",
		need = 30,
		id = "ACH_UPGRADE_30"
	},
	{
		count = "upgrades",
		kind = "count",
		id = "ACH_UPGRADE_ALL"
	},
	{
		count = "hours",
		kind = "count",
		need = 50,
		id = "ACH_PLAY_50H"
	},
	{
		count = "runs",
		kind = "count",
		need = 100,
		id = "ACH_RUNS_100"
	},
	{
		count = "bosses",
		kind = "count",
		need = 100,
		id = "ACH_BOSS_100"
	},
	{
		count = "all",
		kind = "count",
		id = "ACH_ALL"
	}
}

local BY_ID = {}

for _, entry in ipairs(M.LIST) do
	BY_ID[entry.id] = entry
end

local function newState()
	return {
		played = 0,
		runs = 0,
		bosses = 0,
		won = false,
		unlocked = {},
		reach = {},
		quests = {},
		factions = {}
	}
end

local state = newState()
local pushedSet = {}
local elapsed = 0
local nextPushAt = 0
local started = false
-- [?] 原版中存在的一个状态变量: 初始为 nil, load 时也被重置为 nil,
-- 但在本模块内未见任何读取点 (可能是作者预留/已废弃的缓存槽)。
local reservedNil = nil
local codexCache = {}
local spawnTrack = {
	units = 0
}

local function getSteam()
	return M._steam or require("src.steam_client")
end

local function getFs()
	return M._fs or love and love.filesystem
end

local function getEndless()
	return M._endless or require("src.game.endless")
end

-- 把 value 转成 [lo, hi] 内的整数; 非有限数/越界返回 nil
local function clampInt(value, lo, hi)
	local n = tonumber(value)

	if not n or n ~= n or n == math.huge or n == -math.huge then
		return nil
	end

	n = math.floor(n)

	if lo and n < lo or hi and hi < n then
		return nil
	end

	return n
end

local function countKeys(t)
	local count = 0

	for _ in pairs(t) do
		count = count + 1
	end

	return count
end

-- 是否允许向 Steam 推送成就: 正式版 (release.flag 内容为 "full") 才推;
-- 存在 build_release.flag 时不推; 否则看环境变量 SLOTBOUND_ACH_DEV=1
local function pushesEnabled()
	if M._pushes ~= nil then
		return M._pushes
	end

	local fs = getFs()

	if not fs or not fs.getInfo then
		return false
	end

	if fs.getInfo("release.flag", "file") then
		local ok, content = pcall(fs.read, "release.flag")

		return ok and type(content) == "string" and content:lower():match("^%s*(.-)%s*$") == "full"
	end

	if fs.getInfo("build_release.flag", "file") then
		return false
	end

	return os and os.getenv and os.getenv("SLOTBOUND_ACH_DEV") == "1" or false
end

-- 真实对局 (非沙盒) 才计成就
local function isRealRun(bf)
	return type(bf) == "table" and not bf.sandboxMode
end

local function getBattlefield()
	return rawget(_G, "battlefield")
end

local function tutorialActive()
	local tutorial = rawget(_G, "Tutorial")

	return type(tutorial) == "table" and type(tutorial.isRunning) == "function" and tutorial.isRunning() == true
end

-- reach 类成就的目标波次: 条目自带 wave, 或按奖牌查无尽模式的 MEDALS 表
local function reachTarget(entry)
	if entry.wave then
		return entry.wave
	end

	for _, medal in ipairs(getEndless().MEDALS or {}) do
		if medal.id == entry.medal then
			return medal.wave
		end
	end

	return nil
end

-- progress[stage][difficulty] 是否已通关 (键可能是数字或字符串)
local function clearedAt(progress, stage, difficulty)
	if type(progress) ~= "table" then
		return false
	end

	local sub = progress[stage] or progress[tostring(stage)]

	return type(sub) == "table" and (sub[difficulty] == true or sub[tostring(difficulty)] == true)
end

local function anyCleared(progress)
	for stage = 1, M.STAGES do
		for difficulty = 1, M.DIFFICULTIES do
			if clearedAt(progress, stage, difficulty) then
				return true
			end
		end
	end

	return false
end

local function maxReach()
	local best = 0

	for stage = 1, M.STAGES do
		best = math.max(best, state.reach[stage] or 0)
	end

	return best
end

local function factionCount()
	local ok, faction = pcall(require, "src.data.faction")

	return ok and type(faction) == "table" and type(faction.ids) == "table" and #faction.ids or 10
end

-- 升级购买进度: 返回 (已购数, 总数), 拿不到返回 nil
local function upgradeCount()
	local upgrade = M._upgrade or package.loaded["src.ui.upgrade"]

	if type(upgrade) ~= "table" or type(upgrade.boughtCount) ~= "function" then
		return nil
	end

	local ok, bought, total = pcall(upgrade.boughtCount)

	if not ok or not tonumber(total) or total <= 0 then
		return nil
	end

	return tonumber(bought) or 0, total
end

-- 图鉴进度: 返回 (已收集, 总数); 结果按集合规模缓存
local function codexProgress(setName, forUnlock)
	local discovery = M._discovery or package.loaded["src.game.discovery"]

	if type(discovery) ~= "table" or type(discovery.size) ~= "function" then
		return nil
	end

	local size = discovery.size(setName) or 0
	local cached = codexCache[setName]

	if cached and cached.size == size then
		return cached.have, cached.need
	end

	if forUnlock and size <= 0 then
		return nil
	end

	local collection = M._collection

	if not collection then
		local ok, loaded = pcall(require, "src.ui.collection")

		collection = ok and loaded or nil
	end

	if type(collection) ~= "table" or type(collection.completion) ~= "function" then
		return nil
	end

	local ok, have, need = pcall(collection.completion, setName)

	if not ok or not tonumber(need) or need <= 0 then
		return nil
	end

	codexCache[setName] = {
		size = size,
		have = tonumber(have) or 0,
		need = need
	}

	return codexCache[setName].have, need
end

-- count 类成就的当前进度: 返回 (当前值, 目标值), 无法确定返回 nil
local function countProgress(entry, forUnlock)
	if entry.count == "quests" then
		return countKeys(state.quests), entry.need
	elseif entry.count == "factions" then
		return countKeys(state.factions), factionCount()
	elseif entry.count == "hours" then
		return math.floor(state.played / M.HOUR), entry.need
	elseif entry.count == "runs" then
		return state.runs, entry.need
	elseif entry.count == "bosses" then
		return state.bosses, entry.need
	elseif entry.count == "upgrades" then
		local bought, total = upgradeCount()

		if not bought then
			return nil
		end

		return math.min(bought, entry.need or total), entry.need or total
	elseif entry.count == "codex" then
		return codexProgress(entry.set, forUnlock)
	elseif entry.count == "all" then
		local count = 0

		for id in pairs(state.unlocked) do
			if id ~= entry.id then
				count = count + 1
			end
		end

		return count, #M.LIST - 1
	end

	return nil
end

-- 某个成就的达成条件当前是否满足 (event 类永远 false, 靠事件直接解锁)
local function isSatisfied(entry, progress)
	if entry.kind == "win" then
		return state.won
	elseif entry.kind == "clearAny" then
		return anyCleared(progress)
	elseif entry.kind == "clear" then
		return clearedAt(progress, entry.stage, entry.difficulty)
	elseif entry.kind == "clearAll" then
		for stage = 1, M.STAGES do
			for difficulty = 1, M.DIFFICULTIES do
				if not clearedAt(progress, stage, difficulty) then
					return false
				end
			end
		end

		return true
	elseif entry.kind == "reach" then
		local target = reachTarget(entry)

		return target ~= nil and target <= maxReach()
	elseif entry.kind == "reachAll" then
		local target = reachTarget(entry)

		if not target then
			return false
		end

		for stage = 1, M.STAGES do
			if target > (state.reach[stage] or 0) then
				return false
			end
		end

		return true
	elseif entry.kind == "count" then
		local have, need = countProgress(entry, true)

		return have ~= nil and need ~= nil and need > 0 and have >= need
	end

	return false
end

local ACH_ALL = BY_ID.ACH_ALL

function M.unlock(id)
	if not BY_ID[id] or state.unlocked[id] then
		return false
	end

	state.unlocked[id] = os and os.time and os.time() or 0
	nextPushAt = 0

	if id ~= ACH_ALL.id and not state.unlocked[ACH_ALL.id] and isSatisfied(ACH_ALL) then
		M.unlock(ACH_ALL.id)
	end

	return true
end

local unlock = M.unlock

local savedProgress = nil

-- 扫描全部成就条目, 解锁新满足条件的; 返回本次新解锁数
local function evaluate(progress)
	if type(progress) == "table" then
		savedProgress = progress
	end

	if isRealRun(progress) or maxReach() >= 2 then
		state.won = true
	end

	local count = 0

	for _, entry in ipairs(M.LIST) do
		if not state.unlocked[entry.id] and isSatisfied(entry, progress) and M.unlock(entry.id) then
			count = count + 1
		end
	end

	return count
end

local function recordReach(stage, wave)
	local stageIndex = clampInt(stage, 1, M.STAGES)
	local waveCount = clampInt(wave, 0)

	if stageIndex and waveCount and waveCount > (state.reach[stageIndex] or 0) then
		state.reach[stageIndex] = waveCount
	end
end

-- 从无尽模式的各关卡最佳成绩同步 reach
local function syncReachFromEndless()
	local endless = getEndless()

	if type(endless.best) ~= "function" then
		return
	end

	for stage = 1, M.STAGES do
		local best = endless.best(stage)

		if type(best) == "table" then
			recordReach(stage, best.wave)
		end
	end
end

-- 清洗存档里的 id 集合: 只留 true 值、合法短字符串键, 最多 limit 个
local function cleanIdSet(t, limit)
	local out = {}
	local count = 0

	for key, value in pairs(type(t) == "table" and t or {}) do
		if value == true and type(key) == "string" and #key <= 40 and key:match("^[%w_]+$") and count < limit then
			out[key] = true
			count = count + 1
		end
	end

	return out
end

function M.load(data, progress)
	state = newState()
	started = false
	reservedNil = nil
	nextPushAt = 0
	pushedSet = {}
	spawnTrack = {
		units = 0
	}
	codexCache = {}

	if type(data) == "table" then
		for id, unlockedAt in pairs(type(data.unlocked) == "table" and data.unlocked or {}) do
			if BY_ID[id] then
				state.unlocked[id] = tonumber(unlockedAt) or 0
			end
		end

		for stage, wave in pairs(type(data.reach) == "table" and data.reach or {}) do
			recordReach(stage, wave)
		end

		state.won = data.won == true
		state.quests = cleanIdSet(data.quests, 200)
		state.factions = cleanIdSet(data.factions, 40)
		state.played = math.max(0, tonumber(data.played) or 0)
		state.runs = clampInt(data.runs, 0) or 0
		state.bosses = clampInt(data.bosses, 0) or 0
	end

	syncReachFromEndless()
	evaluate(progress)
end

function M.serialize()
	local unlocked = {}
	local reach = {}
	local quests = {}
	local factions = {}

	for id, unlockedAt in pairs(state.unlocked) do
		unlocked[id] = unlockedAt
	end

	for stage, wave in pairs(state.reach) do
		reach[stage] = wave
	end

	for id in pairs(state.quests) do
		quests[id] = true
	end

	for id in pairs(state.factions) do
		factions[id] = true
	end

	return {
		version = 2,
		unlocked = unlocked,
		reach = reach,
		won = state.won,
		quests = quests,
		factions = factions,
		played = math.floor(state.played),
		runs = state.runs,
		bosses = state.bosses
	}
end

function M.fromProgress(progress)
	syncReachFromEndless()
	evaluate(type(progress) == "table" and progress.clearedDifficulties or nil)

	return M.serialize()
end

function M.newRun()
	return {
		most = 0,
		assist = false,
		bought = false,
		judge = 0,
		deaths = 0,
		hit = false,
		star2 = false
	}
end

-- 把一局的原始追踪表清洗成可存档的运行记录
function M.exportRun(run)
	if type(run) ~= "table" then
		return nil
	end

	return {
		hit = run.hit == true,
		deaths = clampInt(run.deaths, 0) or 0,
		judge = clampInt(run.judge, 0) or 0,
		bought = run.bought == true,
		assist = run.assist == true,
		most = clampInt(run.most, 0) or 0,
		star2 = run.star2 == true,
		left = clampInt(run.left, 0),
		partial = run.partial == true or nil
	}
end

function M.importRun(run)
	if type(run) ~= "table" then
		local fresh = M.newRun()

		fresh.partial = true

		return fresh
	end

	return M.exportRun(run)
end

-- 取当前战局的成就追踪记录 (没有就懒创建); 非战役/无尽/沙盒返回 nil
function M.runOf(bf)
	if not isRealRun(bf) or type(bf.endless) == "table" or type(bf.campaignRun) ~= "table" then
		return nil
	end

	if type(bf.campaignRun.ach) ~= "table" then
		bf.campaignRun.ach = M.importRun(nil)
	end

	return bf.campaignRun.ach
end

-- 召唤物/克隆/傀儡等标记: 带任一标记的单位不算"真实单位"
local SUMMON_FLAGS = {
	"isSummon",
	"isShadowMinion",
	"isGuardianGolem",
	"isDecoyDummy",
	"isClone",
	"isFireSpirit",
	"isUndyingSoul",
	"isHusk"
}

local function isBaseUnit(unit)
	if type(unit) ~= "table" then
		return false
	end

	for _, flag in ipairs(SUMMON_FLAGS) do
		if unit[flag] then
			return false
		end
	end

	return true
end

-- 本局参战的真实单位列表: 优先用 rosterSymbols+生成元数据重建, 否则过滤 rosterUnits
local function rosterUnitsOf(bf)
	local out = {}
	local units = type(bf.rosterUnits) == "table" and bf.rosterUnits or {}
	local spawnMeta = type(bf.rosterSpawnMeta) == "table" and bf.rosterSpawnMeta or {}
	local symbols = type(bf.rosterSymbols) == "table" and bf.rosterSymbols or {}

	if #symbols == 0 then
		for _, unit in ipairs(units) do
			if isBaseUnit(unit) and unit.sym ~= nil then
				out[#out + 1] = unit
			end
		end

		return out
	end

	for index, sym in ipairs(symbols) do
		local unit = units[index]

		if type(unit) ~= "table" then
			local meta = type(spawnMeta[index]) == "table" and spawnMeta[index] or {}

			unit = {
				sym = sym,
				rank = meta.rankOverride or 1,
				grade = meta.grade
			}
		end

		if isBaseUnit(unit) then
			out[#out + 1] = unit
		end
	end

	return out
end

-- 上一战实际出战的单位 (有 DPS 行记录时以记录为准)
local function battleUnitsOf(bf)
	if type(bf._lastBattleDpsRows) ~= "table" then
		return rosterUnitsOf(bf)
	end

	local out = {}

	for _, row in ipairs(bf._lastBattleDpsRows) do
		if type(row) == "table" and row.kind == "roster" and isBaseUnit(row.unit) then
			out[#out + 1] = row.unit
		end
	end

	return out
end

-- 没占用免费槽位选项的单位数 (全免费时至少算 1)
local function countPaidUnits(units)
	local count = 0

	for _, unit in ipairs(units) do
		local hasFree = false
		local options = unit.randomOptions or unit.randomOption and {
			unit.randomOption
		} or {}

		for _, option in ipairs(options) do
			if type(option) == "table" and tostring(option.id) == M.FREE_SLOT_OPTION then
				hasFree = true

				break
			end
		end

		if not hasFree then
			count = count + 1
		end
	end

	if #units > 0 and count < 1 then
		count = 1
	end

	return count
end

local function unitRank(unit)
	return tonumber(unit.rank or unit.star) or 1
end

local function unitGrade(unit)
	return unit.grade or "normal"
end

-- 一组单位各自的阵营 id; 有任一单位查不到阵营返回 nil
local function factionIdsOf(units)
	local ok, faction = pcall(require, "src.data.faction")

	if not ok or type(faction) ~= "table" or type(faction.getForUnit) ~= "function" then
		return nil
	end

	local ids = {}

	for _, unit in ipairs(units) do
		local factionId = faction.getForUnit(unit)

		if not factionId then
			return nil
		end

		ids[#ids + 1] = factionId
	end

	return ids
end

-- 波次结算时把本波信息并入运行记录
local function applyWaveToRun(run, bf, waveInfo, waveIndex)
	local baseStart = tonumber(waveInfo.baseStart)
	local baseLeft = tonumber(waveInfo.baseLeft)

	if baseStart and baseLeft and baseLeft < baseStart then
		run.hit = true
	end

	if baseLeft then
		run.left = math.floor(baseLeft)
	end

	local units = rosterUnitsOf(bf)

	run.most = math.max(clampInt(run.most, 0) or 0, countPaidUnits(units))

	for _, unit in ipairs(units) do
		if unitRank(unit) >= 2 then
			run.star2 = true
		end

		if waveIndex == 1 then
			unit.achFirst = true
		end
	end
end

-- 胜利波次的即时成就判定 (五名 rank3、单人通关、全普通打 Boss、残血等)
local function waveVictoryChecks(bf, waveInfo, wave)
	local isBossWave = wave > 0 and wave % 10 == 0

	if isBossWave then
		state.bosses = state.bosses + 1
	end

	local units = battleUnitsOf(bf)
	local rank3Count = 0
	local normalCount = 0

	for _, unit in ipairs(units) do
		if unitRank(unit) >= 3 then
			rank3Count = rank3Count + 1
		end

		if unitGrade(unit) == "normal" then
			normalCount = normalCount + 1
		end
	end

	if M.FIVE_RANK3 <= rank3Count then
		unlock("ACH_FIVE_RANK3")
	end

	if #units == 1 and M.SOLO_WAVE <= wave then
		unlock("ACH_SOLO_WIN")
	end

	if isBossWave and #units > 0 and normalCount == #units then
		unlock("ACH_NORMAL_ONLY_BOSS")
	end

	if isBossWave and #units == 1 and normalCount == 1 and #rosterUnitsOf(bf) == 1 then
		unlock("ACH_DAVID")
	end

	local left = tonumber(waveInfo.baseLeft) or tonumber(waveInfo.basehp)

	if left and math.floor(left) == 1 then
		unlock("ACH_CLOSE_CALL")
	end
end

function M.onWaveEnd(bf, waveInfo)
	if not isRealRun(bf) or type(waveInfo) ~= "table" then
		return
	end

	local wave = clampInt(waveInfo.waveId, 0) or 0
	local run = M.runOf(bf)

	if run then
		applyWaveToRun(run, bf, waveInfo, wave)
	end

	if not waveInfo.victory then
		if wave == M.JUDGEMENT_WAVE and not tutorialActive() then
			unlock("ACH_FIRST_JUDGEMENT_LOSS")
		end

		return
	end

	state.won = true

	local endless = getEndless()

	if endless.isActive and endless.isActive(bf) then
		recordReach(bf.stage or bf.currentStage, wave + 1)
	end

	waveVictoryChecks(bf, waveInfo, wave)
	evaluate(nil)
end

function M.onAllyDeath(bf, unit)
	local run = M.runOf(bf)

	if not run or not isBaseUnit(unit) or unit.rosterIndex == nil then
		return
	end

	run.deaths = (clampInt(run.deaths, 0) or 0) + 1

	if bf.isJudgementWave then
		run.judge = (clampInt(run.judge, 0) or 0) + 1
	end
end

function M.onRunEnd(bf, victory)
	if not isRealRun(bf) or tutorialActive() then
		return
	end

	state.runs = state.runs + 1

	if victory and type(bf.endless) ~= "table" then
		local difficulty = clampInt(bf.difficulty, 1, M.DIFFICULTIES) or 1
		local run = M.runOf(bf)
		local units = rosterUnitsOf(bf)

		if run and run.left == 1 then
			unlock("ACH_LAST_HEART")
		end

		if run and not run.partial then
			local hasRank2 = run.star2

			for _, unit in ipairs(units) do
				if unitRank(unit) >= 2 then
					hasRank2 = true
				end
			end

			if difficulty >= M.NORMAL then
				if not run.hit then
					unlock("ACH_NO_BASE_DAMAGE")
				end

				if (run.deaths or 0) == 0 then
					unlock("ACH_NO_DEATHS")
				end

				if not run.bought then
					unlock("ACH_NO_SHOP")
				end

				if (run.judge or 0) == 0 then
					unlock("ACH_JUDGE_CLEAN")
				end

				if not hasRank2 then
					unlock("ACH_NO_RANK2")
				end

				if not run.assist then
					unlock("ACH_NO_ASSIST")
				end
			end

			if difficulty >= M.HARD and (run.most or 0) > 0 and (run.most or 0) <= M.FEW_UNITS then
				unlock("ACH_THREE_UNITS")
			end
		end

		for _, unit in ipairs(units) do
			if unit.achFirst then
				unlock("ACH_LOYAL")

				break
			end
		end

		if difficulty >= M.HARD and #units >= 2 then
			local factionIds = factionIdsOf(units)

			if factionIds then
				local seen = {}
				local distinct = 0

				for _, factionId in ipairs(factionIds) do
					if not seen[factionId] then
						seen[factionId] = true
						distinct = distinct + 1
					end
				end

				if distinct == #factionIds then
					unlock("ACH_BABYLON")
				end

				if distinct == 1 then
					unlock("ACH_PURE_FACTION")
				end
			end
		end
	end

	evaluate(nil)
end

local WIN_LINE_FIELDS = {
	"allWinningLinesAfterNudge",
	"allWinningLinesAfterCascade",
	"allWinningLinesAfterTorch",
	"allWinningLinesAfterCube",
	"winningLines"
}

function M.onSlotWin(result)
	if not isRealRun(getBattlefield()) or type(result) ~= "table" or result._burstberry then
		return
	end

	local slotGlobal = rawget(_G, "slot")
	local grid = type(slotGlobal) == "table" and slotGlobal.grid or result.grid
	local ok, slotModule = pcall(require, "src.game.slot")

	if ok and slotModule.isJackpotGrid and slotModule.isJackpotGrid(grid) then
		unlock("ACH_JACKPOT")
	end

	local lines = nil

	for _, field in ipairs(WIN_LINE_FIELDS) do
		if type(result[field]) == "table" then
			lines = result[field]

			break
		end
	end

	local count = 0

	for _, line in ipairs(lines or {}) do
		if tonumber(line) and line >= 1 and line <= 8 then
			count = count + 1
		end
	end

	if M.SPIN_LINES <= count then
		unlock("ACH_FOUR_LINES")
	end
end

function M.onAssist()
	local run = M.runOf(getBattlefield())

	if run then
		run.assist = true
	end
end

function M.onNudge(lineCount)
	if not M.runOf(getBattlefield()) then
		return
	end

	if M.NUDGE_LINES <= (tonumber(lineCount) or 0) then
		unlock("ACH_NUDGE_3LINES")
	end
end

function M.onBlast(symbolCount, lineCount)
	if not M.runOf(getBattlefield()) then
		return
	end

	if M.BLAST_SYMBOLS <= (tonumber(symbolCount) or 0) then
		unlock("ACH_BLAST_6")
	end

	if M.BLAST_LINES <= (tonumber(lineCount) or 0) then
		unlock("ACH_BLAST_4LINES")
	end
end

function M.onStone()
	if M.runOf(getBattlefield()) then
		unlock("ACH_STONE")
	end
end

function M.onQuestDone(questId)
	if not M.runOf(getBattlefield()) or type(questId) ~= "string" or not questId:match("^[%w_]+$") then
		return
	end

	if not state.quests[questId] then
		state.quests[questId] = true

		evaluate(nil)
	end
end

function M.onBuy()
	local run = M.runOf(getBattlefield())

	if run then
		run.bought = true
	end
end

function M.onSpawn(bf, spawnInfo, spawned)
	if not isRealRun(bf) then
		return
	end

	local grade = (type(spawned) == "table" and spawned.grade) or nil

	if grade == "legendary" then
		unlock("ACH_LEGENDARY")
	elseif grade == "prism" then
		unlock("ACH_PRISM")
	end

	local jokers = 0

	for _, sym in ipairs(type(bf.rosterSymbols) == "table" and bf.rosterSymbols or {}) do
		if sym == "Joker" or sym == "J" then
			jokers = jokers + 1
		end
	end

	if jokers >= 2 then
		unlock("ACH_JOKERS_2")
	end

	local slotGlobal = rawget(_G, "slot")
	local result = type(slotGlobal) == "table" and slotGlobal.result or nil
	local winSeq = type(result) == "table" and result.winSeq or nil

	if type(winSeq) == "table" and winSeq.active then
		if spawnTrack.result ~= result then
			spawnTrack.units = 0
			spawnTrack.result = result
		end

		spawnTrack.units = spawnTrack.units + 1

		if M.SPIN_UNITS <= spawnTrack.units then
			unlock("ACH_EIGHT_SUMMONS")
		end
	end
end

function M.onAbsorb(bf, absorbInfo, unit, absorbRank)
	if not isRealRun(bf) or type(unit) ~= "table" then
		return
	end

	unlock("ACH_ABSORB")

	local rank = tonumber(absorbRank) or unitRank(unit)

	if rank >= 3 then
		unlock("ACH_RANK3")
	end

	if rank >= 2 then
		local run = M.runOf(bf)

		if run then
			run.star2 = true
		end
	end

	for _, imprint in pairs(type(unit.imprints) == "table" and unit.imprints or {}) do
		if imprint then
			unlock("ACH_IMPRINT")

			break
		end
	end

	if M.ABSORB_LV <= (tonumber(unit.absorbLV) or 0) then
		unlock("ACH_ABSORB_LV100")
	end

	local absorbed = type(unit.absorbedSymbols) == "table" and unit.absorbedSymbols or {}
	local allAbsorbed = true

	for _, sym in ipairs(M.ABSORB_LINES) do
		if not absorbed[sym] then
			allAbsorbed = false

			break
		end
	end

	if allAbsorbed then
		unlock("ACH_ABSORB_SIX")
	end
end

function M.onSynergy(bf, synergyState)
	if not isRealRun(bf) or type(synergyState) ~= "table" then
		return
	end

	local ok, faction = pcall(require, "src.data.faction")

	if not ok or type(faction) ~= "table" then
		return
	end

	local changed = false

	for _, factionId in ipairs(faction.ids or {}) do
		local entry = synergyState[factionId]
		local thresholds = faction.getThresholds and faction.getThresholds(factionId)

		if type(entry) == "table" and entry.value ~= nil and thresholds and #thresholds > 0 and (tonumber(entry.tierIndex) or 0) >= #thresholds then
			unlock("ACH_SYNERGY_MAX")

			if not state.factions[factionId] then
				state.factions[factionId] = true
				changed = true
			end
		end
	end

	if changed then
		evaluate(nil)
	end
end

function M.onRanked(mode)
	unlock(mode == "campaign" and "ACH_SPEEDRUN" or "ACH_RANKED")
end

-- 每帧调用: 累计游玩时长, 顺带检查时长/金币成就
function M.frame(dt)
	local bf = getBattlefield()

	if not isRealRun(bf) then
		return
	end

	local reportModule = package.loaded["src.game.run_report"]

	if not reportModule or not reportModule.reportOf or not reportModule.reportOf(bf) then
		return
	end

	dt = tonumber(dt) or 0

	if dt > 0 then
		state.played = state.played + math.min(dt, 0.25)
	end

	if not state.unlocked.ACH_PLAY_50H and state.played >= 50 * M.HOUR then
		evaluate(nil)
	end

	if M.GOLD <= (tonumber(rawget(_G, "coins")) or 0) then
		unlock("ACH_GOLD_10000")
	end
end

function M.isUnlocked(id)
	return state.unlocked[id] ~= nil
end

function M.unlockedAt(id)
	return state.unlocked[id]
end

function M.get(id)
	return BY_ID[id]
end

function M.isHidden(id)
	local entry = BY_ID[id]

	return entry ~= nil and entry.hidden == true and state.unlocked[id] == nil
end

-- 成就进度: 返回 (当前值, 目标值), 不可量化返回 nil
function M.progress(id)
	local entry = BY_ID[id]

	if not entry then
		return nil
	end

	if entry.kind == "clearAll" then
		local count = 0

		for stage = 1, M.STAGES do
			for difficulty = 1, M.DIFFICULTIES do
				if clearedAt(savedProgress, stage, difficulty) then
					count = count + 1
				end
			end
		end

		return count, M.STAGES * M.DIFFICULTIES
	elseif entry.kind == "reach" then
		local target = reachTarget(entry)

		if not target then
			return nil
		end

		return math.min(maxReach(), target), target
	elseif entry.kind == "reachAll" then
		local target = reachTarget(entry)

		if not target then
			return nil
		end

		local count = 0

		for stage = 1, M.STAGES do
			if target <= (state.reach[stage] or 0) then
				count = count + 1
			end
		end

		return count, M.STAGES
	elseif entry.kind == "count" then
		local have, need = countProgress(entry, false)

		if not have or not need then
			return nil
		end

		return math.min(have, need), need
	end

	return nil
end

function M.factionDone(factionId)
	return state.factions[factionId] == true
end

function M.unlockedCount()
	local count = 0

	for _ in pairs(state.unlocked) do
		count = count + 1
	end

	return count
end

-- 每帧节流推送: 启动延迟后先补评一次, 之后把未推送的解锁成就发给 Steam,
-- 失败按 RETRY_WAIT/STATS_RETRY 退避重试, 全部推完后停摆 (math.huge)
function M.update(dt)
	elapsed = elapsed + (tonumber(dt) or 0)

	if elapsed < M.START_DELAY then
		return
	end

	if not started then
		started = true

		evaluate(nil)
	end

	if elapsed < nextPushAt then
		return
	end

	local hasPending = false

	for id in pairs(state.unlocked) do
		if not pushedSet[id] then
			hasPending = true

			break
		end
	end

	if not hasPending then
		nextPushAt = math.huge

		return
	end

	local steam = getSteam()

	if not pushesEnabled() or not steam.available or not steam.available() then
		nextPushAt = elapsed + M.RETRY_WAIT

		return
	end

	if steam.statsReady and not steam.statsReady() then
		nextPushAt = elapsed + M.STATS_RETRY

		return
	end

	local anyPushed = false
	local anyFailed = false

	for _, entry in ipairs(M.LIST) do
		if state.unlocked[entry.id] and not pushedSet[entry.id] then
			local ok, result = pcall(steam.setAchievement, entry.id)

			if not ok or not result then
				anyFailed = true
			else
				pushedSet[entry.id] = true
				anyPushed = true
			end
		end
	end

	if anyPushed then
		pcall(steam.storeStats)
	end

	nextPushAt = anyFailed and elapsed + M.RETRY_WAIT or math.huge
end

return M
