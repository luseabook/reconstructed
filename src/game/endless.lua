-- src/game/endless.lua
-- Endless-mode rules for Slotbound: wave scaling past the normal loop,
-- depth tribes, elite decoration, fate doors, boss weighting, run records
-- (best / recent / save slots) and the seen-collection for the codex.
-- Reconstructed from stripped LuaJIT 2.1 bytecode; the disassembly listing
-- was treated as ground truth over the automatic decompiler draft.

if jit then
	jit.off(true, true)
end

local M = {}

M.LOOP_FROM = 30
M.HP_GROWTH = 0.036
M.DMG_GROWTH = 0.018
M.EASE = 0.05
M.EASE_WAVES = 10

function M.easeAt(wave)
	return 1 - M.EASE * math.min(1, math.max(0, tonumber(wave) or 0) / M.EASE_WAVES)
end

M.BATTLEFIELD_WEIGHT = { 1.7, 1.5, 1.3, 1.2, 1.1, 1 }
M.WEIGHT_FROM = 20
M.WEIGHT_FULL_AT = 40

function M.weightAt(stageIdx, wave)
	local w = M.BATTLEFIELD_WEIGHT[stageIdx] or 1
	local wn = math.max(0, tonumber(wave) or 0)
	if wn <= M.LOOP_FROM and wn % 10 == 0 then
		return 1
	end
	return 1 + (w - 1) * math.min(1, math.max(0, wn - M.WEIGHT_FROM) / (M.WEIGHT_FULL_AT - M.WEIGHT_FROM))
end

M.NORMAL_WAVES = { 21, 22, 23, 24, 26, 27, 28, 29 }
M.BOSS_WAVES = { 10, 20, 30 }
M.JUDGEMENT_WAVE = 25
M.DIFFICULTY = 3
M.STAGES = 6
M.UNLOCK_STAGE = 6
M.UNLOCK_DIFFICULTY = 1
M.ORIGINITE_STAGE_MULTIPLIERS = { 2, 3, 4, 6, 9, 13 }
M.ORIGINITE_HARD_MULTIPLIER = 3
M.ORIGINITE_HARD_TO_WAVE = 30
M.ORIGINITE_DEEP_GATE = 20
M.RECENT_MAX = 10
M.COLOR = { 0.74, 0.56, 1, 1 }

-- Persistent records: best entry per stage, recent runs, seen-collection.
local records = { best = {}, recent = {} }
-- Run save slots (handed to src.game.run_save for normalization on load).
local slots = {}
-- Result table of the most recent noteDefeat call.
local lastResultState = nil

-- Clamp a value to an integer in [lo, hi]; non-numbers yield `default`.
-- A nil lo/hi leaves that side unbounded.
local function clampInt(v, lo, hi, default)
	local n = tonumber(v)
	if not n or n ~= n then
		return default
	end
	n = math.floor(n)
	if lo and n < lo then
		n = lo
	end
	if hi and hi < n then
		n = hi
	end
	return n
end

-- Park-Miller LCG step; all endless RNG streams are built on this so a
-- run is fully determined by its seed.
local function lcgStep(x)
	return x * 48271 % 2147483647
end

local function shuffledNormalWaves(seed, salt)
	local state = (clampInt(seed, 1, nil, 1) + salt * 7919) % 2147483646 + 1
	for _ = 1, 3 do
		state = lcgStep(state)
	end
	local t = {}
	for i, w in ipairs(M.NORMAL_WAVES) do
		t[i] = w
	end
	for i = #t, 2, -1 do
		state = lcgStep(state)
		local j = state % i + 1
		t[i], t[j] = t[j], t[i]
	end
	return t
end

-- Maps wave % 10 (1..9, with 0 unused) to a slot in the shuffled list.
local waveMap = { 1, 2, 3, 4, nil, 5, 6, 7, 8 }

local function stageOf(bf)
	return clampInt(bf and (bf.stage or bf.currentStage), 1, M.STAGES, 1)
end

function M.isActive(bf)
	return type(bf) == "table" and type(bf.endless) == "table"
end

function M.isEditionLocked()
	local f = rawget(_G, "isDemoMode")
	return type(f) ~= "function" or f() == true
end

function M.isUnlocked()
	if M.isEditionLocked() then
		return false
	end
	local mainmenu = package.loaded["src.ui.mainmenu"]
	return type(mainmenu) == "table"
		and type(mainmenu.isDifficultyCleared) == "function"
		and mainmenu.isDifficultyCleared(M.UNLOCK_STAGE, M.UNLOCK_DIFFICULTY) == true
end

function M.beginRun(bf, seed)
	if type(bf) ~= "table" then
		return nil
	end
	local rng = (love and love.math and love.math.random) or math.random
	bf.endless = {
		seed = clampInt(seed, 1, 2147483646, nil) or rng(1, 2147483646),
	}
	bf.difficulty = M.DIFFICULTY
	bf.endless.report = require("src.game.run_report").new(bf, bf.endless.seed)
	return bf.endless
end

function M.endRun(bf)
	if type(bf) == "table" then
		bf.endless = nil
	end
end

function M.restartIsEndless(bf, fallback)
	if type(bf) == "table" and bf.endless ~= nil then
		return bf.endless == true
	end
	return M.isActive(fallback)
end

function M.exportRun(bf)
	if not M.isActive(bf) then
		return nil
	end
	local e = bf.endless
	local tribes = nil
	if type(e.tribes) == "table" then
		tribes = {}
		for i, s in ipairs(e.tribes) do
			tribes[i] = s
		end
	end
	return {
		seed = e.seed,
		tribes = tribes,
		doorDepth = e.doorDepth,
		doorOffer = e.doorOffer,
		report = require("src.game.run_report").export(e.report),
	}
end

function M.importRun(bf, data)
	if type(bf) ~= "table" then
		return
	end
	if type(data) == "table" then
		local e = M.beginRun(bf, data.seed)
		if type(data.tribes) == "table" then
			e.tribes = {}
			for i, s in ipairs(data.tribes) do
				local a, b
				if type(s) == "string" then
					a, b = s:match("^(%a+)|(%a+)$")
				end
				if not a or not M.TRIBE_TRAITS[a] or not M.TRIBE_TRAITS[b] then
					break
				end
				e.tribes[i] = s
			end
		end
		e.doorDepth = clampInt(data.doorDepth, 1, nil, nil)
		e.doorOffer = e.doorDepth and M.cleanOffer(data.doorOffer, e.doorDepth) or nil
		local rr = require("src.game.run_report")
		e.report = rr.import(data.report) or rr.partial(bf, e.seed)
	end
end

function M.tableWave(bf, wave)
	local w = clampInt(wave, nil, nil, 0)
	if not M.isActive(bf) or w <= M.LOOP_FROM then
		return wave
	end
	if w % 10 == 0 then
		if M.isGatekeeperWave(w) then
			return M.BOSS_WAVES[#M.BOSS_WAVES]
		end
		return M.BOSS_WAVES[(w / 10 - 4) % #M.BOSS_WAVES + 1]
	elseif w % 10 == 5 then
		return M.JUDGEMENT_WAVE
	end
	return shuffledNormalWaves(bf.endless.seed, math.floor((w - M.LOOP_FROM - 1) / 10))[waveMap[w % 10]]
end

function M.enemyScale(bf)
	if not M.isActive(bf) then
		return 1, 1
	end
	local stage = clampInt(bf.stage or bf.currentStage, 1, M.STAGES, 1)
	local wave = clampInt(bf.wave and bf.wave.id, 0, nil, 0)
	local over = math.max(0, wave - M.LOOP_FROM)
	local w = M.weightAt(stage, wave)
	local ease = M.easeAt(over)
	return w * (1 + M.HP_GROWTH) ^ over * (1 + M.traitSum(bf, "hp", wave)) * ease,
		w * (1 + M.DMG_GROWTH) ^ over * (1 + M.traitSum(bf, "atk", wave)) * ease
end

M.POISON_FLAT_FROM = 150

function M.poisonScale(bf)
	if not M.isActive(bf) then
		return 1
	end
	local wave = clampInt(bf.wave and bf.wave.id, 0, nil, 0)
	if wave <= M.POISON_FLAT_FROM then
		return 1
	end
	return (1 + M.HP_GROWTH) ^ (-(wave - M.POISON_FLAT_FROM))
end

M.BOSS_BASE = {
	["Doom Dragon"] = { hp = 23400, dmg = 32 },
	["Cosmic Sovereign"] = { hp = 31500, dmg = 30 },
}

-- Korean display names alias the same base-stat entries.
for eng, kor in pairs({
	["Cosmic Sovereign"] = "우주 제왕",
	["Doom Dragon"] = "파멸 드래곤",
}) do
	M.BOSS_BASE[kor] = M.BOSS_BASE[eng]
	M.BOSS_BASE[kor .. " (" .. eng .. ")"] = M.BOSS_BASE[eng]
end

function M.baseStats(bf, name, hp, dmg)
	local base = M.isActive(bf) and M.BOSS_BASE[name] or nil
	if base then
		return base.hp, base.dmg
	end
	return hp, dmg
end

function M.gateOriginite(bf, wave)
	if not M.isActive(bf) then
		return nil
	end
	local w = tonumber(wave) or 0
	local amount = M.ORIGINITE_DEEP_GATE
	if w <= M.ORIGINITE_HARD_TO_WAVE then
		amount = math.max(0, math.floor(w / 5))
			* M.ORIGINITE_STAGE_MULTIPLIERS[clampInt(bf.stage or bf.currentStage, 1, M.STAGES, 1)]
			* M.ORIGINITE_HARD_MULTIPLIER
	end
	return math.floor(amount * (1 + M.traitSum(bf, "originite", wave)) + 0.5)
end

M.DEPTH_FROM = 41

M.TRIBES = { "deep", "blood", "frost", "ash", "venom", "royal", "shadow", "sand" }

M.TRIBE_TRAITS = {
	deep = { hp = 0.1 },
	blood = { hp = -0.05, atk = 0.12 },
	frost = { hp = 0.2, aspd = -0.1 },
	ash = { hp = 0.06, dotTaken = -0.4 },
	venom = { atk = 0.06, healCutDur = 2, healCut = 0.3 },
	royal = { hp = 0.15, originite = 0.25 },
	shadow = { meleeTaken = 0.1, rangedTaken = -0.2 },
	sand = { hp = -0.08, aspd = 0.15 },
}

M.RANGED_REACH = 80

function M.depthOf(wave)
	local w = clampInt(wave, 0, nil, 0)
	if w < M.DEPTH_FROM then
		return 0
	end
	return math.floor((w - M.DEPTH_FROM) / 10) + 1
end

function M.depthWaves(depth)
	local d = clampInt(depth, 1, nil, 1)
	local first = M.DEPTH_FROM + (d - 1) * 10
	return first, first + 9
end

function M.tribesAt(depth)
	local d = clampInt(depth, 0, nil, 0)
	if d < 1 then
		return nil
	end
	local n = #M.TRIBES
	local idx = d - 1
	local cycles = math.floor(idx / n)
	return M.TRIBES[idx % n + 1], M.TRIBES[(idx + cycles * 3) % n + 1], cycles
end

function M.depthTribes(bf, depth)
	local e = M.isActive(bf) and bf.endless
	local stored = e and type(e.tribes) == "table" and e.tribes[depth]
	if type(stored) == "string" then
		local a, b = stored:match("^(%a+)|(%a+)$")
		if a and M.TRIBE_TRAITS[a] and M.TRIBE_TRAITS[b] then
			return a, b
		end
	end
	return M.tribesAt(depth)
end

function M.waveTribes(bf, wave)
	if not M.isActive(bf) then
		return nil
	end
	local d = M.depthOf(wave or (bf.wave and bf.wave.id))
	if d < 1 then
		return nil
	end
	local a, b = M.depthTribes(bf, d)
	if not a then
		return nil
	end
	if b == a then
		return { a }
	end
	return { a, b }
end

local function traitSum(bf, key, wave)
	local sum = 0
	for _, tribe in ipairs(M.waveTribes(bf, wave) or {}) do
		sum = sum + (tonumber(M.TRIBE_TRAITS[tribe][key]) or 0)
	end
	return sum
end
M.traitSum = traitSum

function M.strengthAt(bf, wave)
	if not M.isActive(bf) then
		return 1, 1, 1
	end
	local w = clampInt(wave, 0, nil, 0)
	local over = math.max(0, w - M.LOOP_FROM)
	local ease = M.easeAt(over)
	local hpF = (1 + M.HP_GROWTH) ^ over * (1 + traitSum(bf, "hp", w)) * ease
	local atkF = (1 + M.DMG_GROWTH) ^ over * (1 + traitSum(bf, "atk", w)) * (1 + traitSum(bf, "aspd", w)) * ease
	return math.sqrt(math.max(0, hpF * atkF)), hpF, atkF
end

function M.strengthText(value, prefix)
	local v = math.max(0, tonumber(value) or 1)
	prefix = prefix or "x"
	if v >= 9.95 then
		return prefix .. tostring(math.floor(v + 0.5))
	end
	return prefix .. string.format("%.1f", math.floor(v * 10 + 0.5) / 10)
end

M.ELITES = {
	champion = { ring = true, atk = 1.3, hp = 2.5, scale = 1.25 },
	giant = { steady = true, scale = 1.5, aspd = 0.7, move = 0.7, atk = 1.5, hp = 3 },
	runt = { scale = 0.75, ring = true, move = 1.6, aspd = 1.3, hp = 1.2 },
	ironclad = { ring = true, directTaken = 0.6, hp = 1.5, move = 0.85 },
	regen = { regen = 0.04, ring = true, hp = 2, regenDelay = 2 },
	berserk = { enrageAtk = 0.6, enrageAt = 0.5, ring = true, scale = 1.25, enrageScale = 1.4, hp = 2, enrageAspd = 0.4 },
	splitter = { scale = 1.25, ring = true, splitHp = 0.25, split = 2, hp = 2 },
	shade = { look = true, dodge = 0.25, hp = 1.8 },
	wraith = { look = true, ignoreFirst = true, hp = 1.8 },
	gilt = { look = true, scale = 1.25, hp = 2.5, gold = 25 },
	statue = { look = true, hitCap = 0.1, scale = 1.25, move = 0.6, aspd = 0.75, hp = 2.2 },
	frost = { look = true, chill = 0.2, ring = true, hp = 1.8, chillDur = 2 },
	ember = { ring = true, scale = 0.75, explodeR = 40, explode = 1, hp = 1.5 },
	vampire = { look = true, hp = 1.8, lifesteal = 0.3 },
	guardian = { guardR = 80, ring = true, scale = 1.25, hp = 2, guardCut = 0.25 },
	venom = { look = true, poisonDur = 3, poison = 0.2, hp = 1.8 },
	mirror = { look = true, ring = true, hp = 1.8, reflect = 0.2 },
	charger = { firstHit = 2, chargeMove = 1.5, hp = 1.8, ring = true },
}

M.ELITE_FAMILY = {
	{ "champion", "giant", "berserk", "ironclad", "runt", "charger" },
	{ "champion", "wraith", "shade", "venom", "splitter", "regen" },
	{ "champion", "vampire", "runt", "charger", "berserk", "gilt" },
	{ "champion", "ironclad", "regen", "venom", "statue", "giant" },
	{ "champion", "ember", "vampire", "shade", "wraith", "berserk" },
	{ "champion", "mirror", "frost", "guardian", "splitter", "gilt" },
}

M.BOSS_SKIP = { mirror = true, giant = true, champion = true, splitter = true, runt = true }
M.STACK_FROM = { 81, 121, 161 }
M.BOSS_STEPS = { 100, 130, 160, 190, 220, 250, 300 }
M.GATEKEEPER_FROM = 100
M.GATEKEEPER_EVERY = 50
M.GATEKEEPER_HP = 1.5

function M.isGatekeeperWave(wave)
	local w = clampInt(wave, 0, nil, 0)
	return M.GATEKEEPER_FROM <= w and (w - M.GATEKEEPER_FROM) % M.GATEKEEPER_EVERY == 0
end

function M.eliteCount(wave)
	local w = clampInt(wave, 0, nil, 0)
	if w < M.DEPTH_FROM then
		return 0
	end
	if w <= 60 then
		return 1
	elseif w <= 90 then
		return 2
	elseif w <= 130 then
		return 3
	end
	return 4
end

function M.elitePool(stage, count)
	local family = M.ELITE_FAMILY[clampInt(stage, 1, M.STAGES, 1)]
	local out = {}
	for i = 1, math.min(#family, 2 + math.max(1, count or 1)) do
		out[i] = family[i]
	end
	return out
end

function M.kindsPerElite(wave)
	local w = clampInt(wave, 0, nil, 0)
	local n = 1
	for _, from in ipairs(M.STACK_FROM) do
		if from <= w then
			n = n + 1
		end
	end
	return n
end

-- Deterministic per-run random stream: rand(n) returns an integer in 1..n.
local function rngStream(bf, salt1, salt2)
	local state = (clampInt(bf.endless and bf.endless.seed, 1, nil, 1) + salt1 * 7919 + (salt2 or 0) * 104729) % 2147483646 + 1
	for _ = 1, 3 do
		state = lcgStep(state)
	end
	return function(n)
		state = lcgStep(state)
		return state % n + 1
	end
end

-- Elite-kind compatibility: giant/runt exclude each other, only one
-- look-kind per unit, at most two ring-kinds per unit.
local function canAddKind(set, kind)
	local def = M.ELITES[kind]
	if set.giant and kind == "runt" then
		return false
	end
	if set.runt and kind == "giant" then
		return false
	end
	if def.look then
		for k in pairs(set) do
			if M.ELITES[k].look then
				return false
			end
		end
	end
	if def.ring then
		local count = 0
		for k in pairs(set) do
			if M.ELITES[k].ring then
				count = count + 1
			end
		end
		if count >= 2 then
			return false
		end
	end
	return true
end

local function pickKinds(pool, count, rand, allowChampion, ignoreConflicts)
	local t = {}
	for i, kind in ipairs(pool) do
		t[i] = kind
	end
	for i = #t, 2, -1 do
		local j = rand(i)
		t[i], t[j] = t[j], t[i]
	end
	if allowChampion and count == 1 and t[1] == "champion" then
		return { "champion" }
	end
	local picked, seen = {}, {}
	for _, kind in ipairs(t) do
		if #picked >= count then
			break
		end
		if kind ~= "champion" and (ignoreConflicts or canAddKind(seen, kind)) then
			seen[kind] = true
			picked[#picked + 1] = kind
		end
	end
	if #picked == 0 and allowChampion then
		picked[1] = "champion"
	end
	return picked
end

local function seenState()
	records.seen = records.seen or { tribes = {}, elites = {}, gatekeepers = {} }
	return records.seen
end

function M.markTribesSeen(bf, wave)
	for _, tribe in ipairs(M.waveTribes(bf, wave) or {}) do
		seenState().tribes[tribe] = true
	end
end

M.DOOR_FROM = 40
M.DOOR_REWARDS = { core = true, essence = true, fate = true, gold = true }
M.DOOR_GOLD_BASE = 900
M.DOOR_GOLD_STEP = 300
M.DOOR_ESSENCE_BASE = 6
M.DOOR_ESSENCE_STEP = 2
M.DOOR_TWICE_FROM = 5

function M.doorGold(depth)
	return M.DOOR_GOLD_BASE + M.DOOR_GOLD_STEP * clampInt(depth, 1, nil, 1)
end

function M.doorEssence(depth)
	return M.DOOR_ESSENCE_BASE + M.DOOR_ESSENCE_STEP * clampInt(depth, 1, nil, 1)
end

function M.doorPicks(depth)
	return M.DOOR_TWICE_FROM <= clampInt(depth, 1, nil, 1) and 2 or 1
end

function M.isDoorWave(wave)
	local w = clampInt(wave, 0, nil, 0)
	return M.DOOR_FROM <= w and w % 10 == 0
end

function M.onWaveEnd(bf, result)
	require("src.game.run_report").waveEnd(bf, result)
	if not M.isActive(bf) or type(result) ~= "table" or not result.victory or bf.gameOver then
		return
	end
	local wave = clampInt(result.waveId, 0, nil, 0)
	if not M.isDoorWave(wave) then
		return
	end
	local depth = M.depthOf(wave + 1)
	if type(bf.endless.tribes) == "table" and type(bf.endless.tribes[depth]) == "string" then
		return
	end
	bf.endless.doorOffer = nil
	bf.endless.doorDepth = depth
end

-- Fate doors are tied to stone quests: returns the card indices (3 then 2)
-- whose quest can still be completed by owning the card's stone.
function M.fateCards(bf)
	local out = {}
	if not bf or type(bf._stoneQuests) ~= "table" then
		return out
	end
	local stone = require("src.game.stone")
	local quest = require("src.game.quest")
	for _, idx in ipairs({ 3, 2 }) do
		local st = not stone.isBoughtCard(bf, idx) and stone.cardStone(bf, idx)
		local entry = st and quest.get(bf._stoneQuests[st.key])
		if entry and entry.setProgress and not entry.completed and not entry.failed
			and ((bf._ownedStones or {})[idx] or 0) < 1 then
			out[#out + 1] = idx
		end
	end
	return out
end

function M.fateCard(bf)
	return M.fateCards(bf)[1]
end

function M.finishFateCard(bf, idx)
	if M.fateCard(bf) == nil then
		return false
	end
	local stone = require("src.game.stone")
	local quest = require("src.game.quest")
	local st = stone.cardStone(bf, idx)
	local entry = st and quest.get(bf._stoneQuests[st.key])
	if not entry or not entry.setProgress or entry.completed or entry.failed then
		return false
	end
	entry:setProgress(entry.target)
	return entry.completed == true
end

function M.finishFateCards(bf, arg)
	local list = type(arg) == "table" and (arg.cards or { arg.card }) or {}
	local count = 0
	for _, c in ipairs(list) do
		if M.finishFateCard(bf, c) then
			count = count + 1
		end
	end
	return count
end

local function shuffleInPlace(t, rand)
	for i = #t, 2, -1 do
		local j = rand(i)
		t[i], t[j] = t[j], t[i]
	end
	return t
end

-- Validates a stored door offer for `depth`; returns a cleaned copy or nil.
function M.cleanOffer(offer, depth)
	if type(offer) ~= "table" or offer.depth ~= depth or type(offer.doors) ~= "table" then
		return nil
	end
	local out = { depth = depth, doors = {} }
	for i = 1, 3 do
		local door = offer.doors[i]
		if type(door) ~= "table" or not M.TRIBE_TRAITS[door.body] or not M.TRIBE_TRAITS[door.gear]
			or not M.DOOR_REWARDS[door.reward] then
			break
		end
		local card = clampInt(door.card, 2, 3, nil)
		local cards = nil
		if type(door.cards) == "table" then
			cards = {}
			for _, c in ipairs(door.cards) do
				local cc = clampInt(c, 2, 3, nil)
				if cc and cc ~= cards[1] and #cards < 2 then
					cards[#cards + 1] = cc
				end
			end
			if #cards < 2 then
				cards = nil
			end
		end
		out.doors[i] = {
			body = door.body,
			gear = door.gear,
			reward = door.reward,
			card = card,
			cards = cards,
			depth = depth,
		}
	end
	return #out.doors > 0 and out or nil
end

function M.doorOffer(bf, game)
	local e = M.isActive(bf) and bf.endless
	local depth = e and clampInt(e.doorDepth, 1, nil, nil)
	if not depth then
		return nil
	end
	if M.cleanOffer(e.doorOffer, depth) then
		for _, door in ipairs(e.doorOffer.doors) do
			door.depth = depth
		end
		return e.doorOffer
	end
	local rand = rngStream(bf, depth, 31)
	local prevA, prevB
	if depth > 1 then
		prevA, prevB = M.depthTribes(bf, depth - 1)
	end
	local list = {}
	if depth > #M.TRIBES then
		for _, a in ipairs(M.TRIBES) do
			for _, b in ipairs(M.TRIBES) do
				if a ~= b and (a ~= prevA or b ~= prevB) then
					list[#list + 1] = { a, b }
				end
			end
		end
	else
		for _, a in ipairs(M.TRIBES) do
			if a ~= prevA then
				list[#list + 1] = { a, a }
			end
		end
	end
	shuffleInPlace(list, rand)
	local chosen, seenBody = {}, {}
	for _, pair in ipairs(list) do
		if #chosen >= 3 then
			break
		end
		if not seenBody[pair[1]] then
			seenBody[pair[1]] = true
			chosen[#chosen + 1] = pair
		end
	end
	local rewards = { "core", "gold", "essence" }
	local fate = M.fateCards(game)[1]
	if fate then
		rewards[#rewards + 1] = "fate"
	end
	shuffleInPlace(rewards, rand)
	local fatePair = M.doorPicks(depth) >= 2 and #rewards >= 2 and { rewards[1], rewards[2] } or nil
	local offer = { depth = depth, doors = {} }
	for i, pair in ipairs(chosen) do
		local isFate = rewards[i] == "fate"
		offer.doors[i] = {
			body = pair[1],
			gear = pair[2],
			reward = rewards[i],
			card = isFate and fate or nil,
			cards = isFate and fatePair or nil,
			depth = depth,
		}
	end
	e.doorOffer = offer
	return offer
end

function M.chooseDoor(bf, idx)
	local e = M.isActive(bf) and bf.endless
	local offer = e and M.cleanOffer(e.doorOffer, clampInt(e.doorDepth, 1, nil, nil))
	local door = offer and offer.doors[clampInt(idx, 1, 3, 0)]
	if not door then
		return nil
	end
	e.tribes = type(e.tribes) == "table" and e.tribes or {}
	for d = 1, offer.depth - 1 do
		if type(e.tribes[d]) ~= "string" then
			local a, b = M.tribesAt(d)
			e.tribes[d] = a .. "|" .. b
		end
	end
	e.tribes[offer.depth] = door.body .. "|" .. door.gear
	e.doorOffer = nil
	e.doorDepth = nil
	require("src.game.run_report").noteOn(bf, "door", clampInt(idx, 1, 3, 0), door.reward, door.body .. "/" .. door.gear)
	return door
end

local function scaleAttackSpeed(unit, mul)
	local period = tonumber(unit.atkPeriod)
	mul = tonumber(mul) or 1
	if not period or period <= 0 or mul <= 0 or mul == 1 then
		return
	end
	unit.atkPeriod = period / mul
	unit.atkTicks = math.max(1, math.floor(unit.atkPeriod * 60 + 0.5))
	unit._aspdMul = (tonumber(unit._aspdMul) or 1) * mul
end

-- Applies a set of elite kinds to a unit: hp takes the largest multiplier,
-- attack likewise, move/aspd multiply; extra kinds add flat bonuses.
local function applyElites(unit, kinds)
	local hpMul, atkMul, moveMul, aspdMul = 1, 1, 1, 1
	local minScale, maxScale = nil, nil
	local set = {}
	for _, kind in ipairs(kinds) do
		local def = M.ELITES[kind]
		set[kind] = true
		hpMul = math.max(hpMul, def.hp or 1)
		atkMul = math.max(atkMul, def.atk or 1)
		moveMul = moveMul * (def.move or 1)
		aspdMul = aspdMul * (def.aspd or 1)
		local s = def.scale or 1
		if s < 1 then
			minScale = math.min(minScale or 1, s)
		end
		if s > 1 then
			maxScale = math.max(maxScale or 1, s)
		end
	end
	local extra = #kinds - 1
	hpMul = hpMul * (1 + 0.25 * extra)
	atkMul = atkMul * (1 + 0.1 * extra)
	unit.maxhp = math.max(1, math.floor((tonumber(unit.maxhp) or 1) * hpMul + 0.5))
	unit.hp = unit.maxhp
	unit.dmg = math.floor((tonumber(unit.dmg) or 0) * atkMul + 0.5)
	unit._baseDmg = unit.dmg
	unit._baseMaxHP = unit.maxhp
	if tonumber(unit.speed) then
		unit.speed = unit.speed * moveMul
	end
	scaleAttackSpeed(unit, aspdMul)
	unit.endlessElite = { kinds = kinds, set = set, scale = minScale or maxScale or 1 }
	if set.charger then
		unit.endlessElite.chargeSpeed = tonumber(unit.speed)
		if tonumber(unit.speed) then
			unit.speed = unit.speed * M.ELITES.charger.chargeMove
		end
	end
	if set.giant then
		unit.knockbackImmune = true
	end
	return unit.endlessElite
end

local function applyLook(unit)
	local ok, mod = pcall(require, "src.ui.effects")
	if ok and mod and mod.endless_look then
		pcall(mod.endless_look.apply, unit)
	end
end

M.BOSS_TARGET = 3.6
M.BOSS_MEASURED = {
	{ [10.0] = 1.453, [20.0] = 3.957, [30.0] = 5.187 },
	{ [10.0] = 1.664, [20.0] = 3.274, [30.0] = 3.364 },
	{ [10.0] = 1.576, [20.0] = 3.456, [30.0] = 3.748 },
	{ [10.0] = 1.493, [20.0] = 3.851, [30.0] = 3.101 },
	{ [10.0] = 1.619, [20.0] = 3.101, [30.0] = 2.636 },
	{ [10.0] = 1.619, [20.0] = 2.636, [30.0] = 3.018 },
}

local function bossWeight(bf, wave)
	local w = clampInt(wave, 0, nil, 0)
	if not M.isActive(bf) or w <= M.LOOP_FROM or w % 10 ~= 0 then
		return 1
	end
	local row = M.BOSS_MEASURED[stageOf(bf)]
	local measured = row and row[M.tableWave(bf, w)]
	return measured and M.BOSS_TARGET / measured or 1
end
M.bossWeight = bossWeight

local function applyBossWeight(bf, unit, wave)
	local w = M.bossWeight(bf, wave)
	if w == 1 then
		return
	end
	unit.maxhp = math.max(1, math.floor((tonumber(unit.maxhp) or 1) * w ^ 1.5 + 0.5))
	unit.hp = unit.maxhp
	unit.dmg = math.floor((tonumber(unit.dmg) or 0) * w ^ 0.5 + 0.5)
	unit._baseDmg = unit.dmg
	unit._baseMaxHP = unit.maxhp
end

function M.decorate(bf, unit, index, _extra)
	if not M.isActive(bf) or type(unit) ~= "table" then
		return
	end
	local wave = clampInt(bf.wave and bf.wave.id, 0, nil, 0)
	local boss = unit.isBoss or unit.isFinalBoss
	if boss then
		applyBossWeight(bf, unit, wave)
	end
	local ok, mod = pcall(require, "src.ui.effects")
	if ok and mod and mod.endless_look and mod.endless_look.met then
		pcall(mod.endless_look.met, stageOf(bf), unit)
	end
	local depth = M.depthOf(wave)
	if depth < 1 then
		if boss and M.isDoorWave(wave) then
			M.decorateBoss(bf, unit, wave, stageOf(bf))
		end
		return
	end
	local stage = stageOf(bf)
	unit.endlessDepth = depth
	unit.endlessStage = stage
	local a, b = M.depthTribes(bf, depth)
	unit.endlessTribes = { a, b }
	scaleAttackSpeed(unit, 1 + traitSum(bf, "aspd", wave))
	if index == 1 then
		M.markTribesSeen(bf, wave)
		bf._endlessGuardians = nil
	end
	if unit.isBoss or unit.isFinalBoss then
		M.decorateBoss(bf, unit, wave, stage)
	end
	applyLook(unit)
end

function M.decorateWave(bf)
	if not M.isActive(bf) then
		return
	end
	local wave = clampInt(bf.wave and bf.wave.id, 0, nil, 0)
	local depth = M.depthOf(wave)
	local list = bf._endlessWaveEnemies
	if depth < 1 or not list or list.waveId ~= (bf.wave and bf.wave.id) then
		return
	end
	local candidates = {}
	for i, e in ipairs(list) do
		if type(e) == "table" and not e.isBoss and not e.isFinalBoss and not e.endlessElite then
			candidates[#candidates + 1] = { e = e, hp = tonumber(e.maxhp) or 0, i = i }
		end
	end
	local count = math.min(#candidates, M.eliteCount(wave) + (wave % 10 == 5 and 1 or 0))
	if count < 1 then
		return
	end
	table.sort(candidates, function(a, b)
		if a.hp ~= b.hp then
			return b.hp < a.hp
		end
		return a.i < b.i
	end)
	local pool = {}
	for j = 1, math.max(count, math.ceil(#candidates / 2)) do
		pool[j] = candidates[j].e
	end
	local rand = rngStream(bf, wave, 211)
	local stage = stageOf(bf)
	local seen = seenState()
	seen.elites[stage] = seen.elites[stage] or {}
	for _ = 1, count do
		local unit = table.remove(pool, rand(#pool))
		local kinds = pickKinds(M.elitePool(stage, depth), M.kindsPerElite(wave), rngStream(bf, wave, _), true)
		if #kinds > 0 then
			local elite = applyElites(unit, kinds)
			for _, kind in ipairs(kinds) do
				seen.elites[stage][kind] = true
			end
			if elite.set.guardian then
				bf._endlessGuardians = bf._endlessGuardians or {}
				table.insert(bf._endlessGuardians, unit)
			end
			applyLook(unit)
		end
	end
end

function M.bossStepAt(wave)
	local step = 0
	for i, limit in ipairs(M.BOSS_STEPS) do
		if limit <= (tonumber(wave) or 0) then
			step = i
		end
	end
	return step
end

function M.decorateBoss(bf, unit, wave, stage)
	local gate = M.isGatekeeperWave(wave)
	unit.endlessBoss = { step = M.bossStepAt(wave), gatekeeper = gate }
	local count = gate and 3 or wave >= 100 and 3 or wave >= 70 and 2 or wave >= 40 and 1 or 0
	if count <= 0 then
		return
	end
	local pool = {}
	for _, kind in ipairs(M.ELITE_FAMILY[stage]) do
		if not M.BOSS_SKIP[kind] then
			pool[#pool + 1] = kind
		end
	end
	local kinds = pickKinds(pool, count, rngStream(bf, wave, 97), false, true)
	local set = {}
	for _, kind in ipairs(kinds) do
		set[kind] = true
	end
	unit.maxhp = math.max(1, math.floor((tonumber(unit.maxhp) or 1) * (1 + 0.25 * #kinds) * (gate and M.GATEKEEPER_HP or 1) + 0.5))
	unit.hp = unit.maxhp
	unit._baseMaxHP = unit.maxhp
	unit.endlessElite = { kinds = kinds, set = set, scale = 1, boss = true }
	if set.guardian then
		bf._endlessGuardians = bf._endlessGuardians or {}
		table.insert(bf._endlessGuardians, unit)
	end
	if gate then
		local seen = seenState()
		seen.gatekeepers[stage] = math.max(tonumber(seen.gatekeepers[stage]) or 0, wave)
	end
end

M._clock = 0

local function isDirectHit(unit, opts)
	if unit == nil then
		return false
	end
	return require("src.game.unit_abilities").shrink_imprint.direct(unit, opts)
end

local function isRanged(unit)
	return type(unit) == "table" and M.RANGED_REACH <= (tonumber(unit.distance) or 0)
end

function M.modifyDamageToEnemy(bf, target, attacker, dmg, opts)
	if not M.isActive(bf) or type(target) ~= "table" or target.side ~= "enemy" then
		return dmg
	end
	dmg = tonumber(dmg) or 0
	if dmg <= 0 then
		return dmg
	end
	local direct = isDirectHit(attacker, opts)
	if not direct then
		local dot = traitSum(bf, "dotTaken")
		if dot ~= 0 then
			dmg = dmg * (1 + dot)
		end
	elseif type(attacker) == "table" and attacker.side == "ally" then
		dmg = dmg * (1 + (isRanged(attacker) and traitSum(bf, "rangedTaken") or traitSum(bf, "meleeTaken")))
	end
	for _, g in ipairs(bf._endlessGuardians or {}) do
		if g ~= target and g.alive and not g.dying then
			local dx = (g.x or 0) - (target.x or 0)
			local dy = (g.y or 0) - (target.y or 0)
			if dx * dx + dy * dy <= M.ELITES.guardian.guardR ^ 2 then
				dmg = dmg * (1 - M.ELITES.guardian.guardCut)
				break
			end
		end
	end
	if not target.endlessElite then
		return dmg
	end
	local elite = target.endlessElite
	local set = elite.set
	target._endlessCalmT = 0
	if set.wraith and not elite.spent then
		elite.spent = true
		return 0
	end
	if set.shade and direct then
		local rng = (love and love.math and love.math.random) or math.random
		if rng() < M.ELITES.shade.dodge then
			return 0
		end
	end
	if set.ironclad and direct then
		dmg = dmg * M.ELITES.ironclad.directTaken
	end
	if set.statue then
		dmg = math.min(dmg, (tonumber(target.maxhp) or 0) * M.ELITES.statue.hitCap)
	end
	if set.mirror and direct and isRanged(attacker) and attacker.side == "ally" then
		elite.reflects = elite.reflects or {}
		table.insert(elite.reflects, { target = attacker, amount = dmg * M.ELITES.mirror.reflect })
	end
	return dmg
end

function M.modifyDamageToAlly(target, attacker, dmg)
	if type(attacker) ~= "table" or attacker.side ~= "enemy"
		or (not attacker.endlessDepth and not attacker.endlessElite) then
		return dmg
	end
	dmg = tonumber(dmg) or 0
	local bf = rawget(_G, "battlefield")
	if type(target) == "table" and bf and M.isActive(bf) then
		local hc = traitSum(bf, "healCut")
		if hc > 0 then
			target._endlessHealCut = { mul = 1 - hc, untilT = M._clock + M.TRIBE_TRAITS.venom.healCutDur }
		end
	end
	local elite = attacker.endlessElite
	if not elite or dmg <= 0 then
		return dmg
	end
	local set = elite.set
	if set.charger and not elite.charged then
		elite.charged = true
		dmg = dmg * M.ELITES.charger.firstHit
		if elite.chargeSpeed then
			attacker.speed = elite.chargeSpeed
		end
	end
	if set.vampire then
		attacker.hp = math.min(tonumber(attacker.maxhp) or 0,
			(tonumber(attacker.hp) or 0) + dmg * M.ELITES.vampire.lifesteal)
	end
	if type(target) == "table" then
		if set.frost then
			require("src.game.combat").slow_effects.apply(target, "observerSlow",
				M.ELITES.frost.chill, M.ELITES.frost.chillDur)
		end
		if set.venom and not elite.ticking then
			elite.poisons = elite.poisons or {}
			table.insert(elite.poisons, {
				tick = 0,
				target = target,
				dps = dmg * M.ELITES.venom.poison,
				left = M.ELITES.venom.poisonDur,
			})
		end
	end
	return dmg
end

function M.healMultiplier(unit)
	local cut = type(unit) == "table" and unit._endlessHealCut
	if cut and M._clock < (tonumber(cut.untilT) or 0) then
		return tonumber(cut.mul) or 1
	end
	return 1
end

function M.updateEnemy(bf, enemy, dt, onDamage)
	local elite = enemy and enemy.endlessElite
	if not elite or not enemy.alive or enemy.dying then
		return
	end
	dt = tonumber(dt) or 0
	local set = elite.set
	enemy._endlessCalmT = (tonumber(enemy._endlessCalmT) or 0) + dt
	if set.regen and M.ELITES.regen.regenDelay <= enemy._endlessCalmT then
		enemy.hp = math.min(tonumber(enemy.maxhp) or 0,
			(tonumber(enemy.hp) or 0) + (tonumber(enemy.maxhp) or 0) * M.ELITES.regen.regen * dt
				* require("src.game.combat").overtime.healMul(bf))
	end
	if set.berserk and not elite.enraged
		and (tonumber(enemy.hp) or 0) <= (tonumber(enemy.maxhp) or 0) * M.ELITES.berserk.enrageAt then
		elite.enraged = true
		enemy.dmg = math.floor((tonumber(enemy.dmg) or 0) * (1 + M.ELITES.berserk.enrageAtk) + 0.5)
		scaleAttackSpeed(enemy, 1 + M.ELITES.berserk.enrageAspd)
		if not elite.boss then
			elite.scale = math.max(elite.scale or 1, M.ELITES.berserk.enrageScale)
			enemy._shrinkScalePoof = { kind = "grow", t = 0, dur = 0.4 }
		end
	end
	if type(onDamage) ~= "function" then
		return
	end
	if elite.poisons then
		elite.ticking = true
		for i = #elite.poisons, 1, -1 do
			local p = elite.poisons[i]
			p.tick = p.tick + dt
			p.left = p.left - dt
			if p.tick >= 0.5 then
				p.tick = p.tick - 0.5
				if p.target and p.target.alive and not p.target.dying then
					onDamage(p.target, math.max(1, math.floor(p.dps * 0.5 + 0.5)), enemy,
						{ indirect = true, poison = true, dot = true })
				end
			end
			if p.left <= 0 or not p.target or not p.target.alive then
				table.remove(elite.poisons, i)
			end
		end
		elite.ticking = nil
	end
	if elite.reflects then
		for _, r in ipairs(elite.reflects) do
			if r.target and r.target.alive and not r.target.dying and r.amount >= 1 then
				onDamage(r.target, math.floor(r.amount + 0.5), enemy, { indirect = true, reflected = true })
			end
		end
		elite.reflects = nil
	end
end

function M.updateWorld(bf, dt, dealDamage)
	if not M.isActive(bf) then
		return
	end
	M._clock = M._clock + (tonumber(dt) or 0)
	local blasts = bf._endlessBlasts
	if not blasts or #blasts <= 0 or type(dealDamage) ~= "function" then
		return
	end
	bf._endlessBlasts = nil
	for _, blast in ipairs(blasts) do
		for _, ally in ipairs(bf.allies or {}) do
			if ally.alive and not ally.dying then
				local dx = (ally.x or 0) - blast.x
				local dy = (ally.y or 0) - blast.y
				if dx * dx + dy * dy <= blast.r * blast.r then
					dealDamage(ally, math.max(1, math.floor(blast.dmg + 0.5)), blast.source,
						{ areaDamage = true, indirect = true })
				end
			end
		end
	end
end

function M.onEnemyDeath(bf, unit)
	if not M.isActive(bf) or type(unit) ~= "table" then
		return
	end
	local elite = unit.endlessElite
	if not elite or elite.dead then
		return
	end
	elite.dead = true
	local set = elite.set
	if set.gilt then
		bf._endlessGold = (tonumber(bf._endlessGold) or 0) + M.ELITES.gilt.gold
	end
	if set.ember then
		bf._endlessBlasts = bf._endlessBlasts or {}
		table.insert(bf._endlessBlasts, {
			x = unit.x or 0,
			y = unit.y or 0,
			r = M.ELITES.ember.explodeR,
			dmg = (tonumber(unit.dmg) or 0) * M.ELITES.ember.explode,
			source = unit,
		})
		unit._endlessEmberBurst = true
	end
	if set.splitter and not elite.boss and type(bf.spawnEndlessSplit) == "function" then
		for i = 1, M.ELITES.splitter.split do
			bf.spawnEndlessSplit(bf, unit, i, M.ELITES.splitter.splitHp)
		end
	end
end

function M.takeWaveGold(bf)
	if type(bf) ~= "table" then
		return 0
	end
	local gold = math.max(0, math.floor(tonumber(bf._endlessGold) or 0))
	bf._endlessGold = 0
	return gold
end

function M.originiteBonus(bf, wave)
	return traitSum(bf, "originite", wave)
end

M.MEDALS = {
	{ id = "bronze", wave = 50 },
	{ id = "silver", wave = 70 },
	{ id = "gold", wave = 90 },
	{ id = "abyss", wave = 110 },
}

function M.medalOf(stage)
	local best = M.best(stage)
	local wave = best and best.wave or 0
	local medal = nil
	for _, m in ipairs(M.MEDALS) do
		if m.wave <= wave then
			medal = m.id
		end
	end
	return medal
end

function M.seenTribes()
	return seenState().tribes
end

function M.seenElites(stage)
	return seenState().elites[clampInt(stage, 1, M.STAGES, 1)] or {}
end

function M.seenGatekeeper(stage)
	return tonumber(seenState().gatekeepers[clampInt(stage, 1, M.STAGES, 1)]) or 0
end

function M.seeAll()
	local seen = seenState()
	for _, tribe in ipairs(M.TRIBES) do
		seen.tribes[tribe] = true
	end
	for s = 1, M.STAGES do
		seen.elites[s] = seen.elites[s] or {}
		for _, kind in ipairs(M.ELITE_FAMILY[s] or {}) do
			seen.elites[s][kind] = true
		end
		seen.gatekeepers[s] = math.max(tonumber(seen.gatekeepers[s]) or 0, M.GATEKEEPER_FROM)
	end
end

function M.noteSpawn(bf, enemy)
	if not M.isActive(bf) or type(enemy) ~= "table" then
		return
	end
	local waveId = bf.wave and bf.wave.id or 0
	local list = bf._endlessWaveEnemies
	if not list or list.waveId ~= waveId then
		list = { waveId = waveId }
		bf._endlessWaveEnemies = list
	end
	list[#list + 1] = enemy
end

function M.waveProgress(bf)
	local list = type(bf) == "table" and bf._endlessWaveEnemies or nil
	if not list or #list == 0 then
		return 0
	end
	local total, remaining = 0, 0
	for _, e in ipairs(list) do
		local maxhp = math.max(0, tonumber(e.maxhp) or 0)
		total = total + maxhp
		local hp = tonumber(e.hp) or 0
		if hp > 0 then
			remaining = remaining + math.min(maxhp, hp)
		end
	end
	if total <= 0 then
		return 0
	end
	return math.max(0, math.min(99, math.floor((total - remaining) / total * 100)))
end

-- Snapshot of the (up to) 3 strongest roster units for a run record.
local function topUnits(bf)
	local out = {}
	local ok, combat = pcall(require, "src.game.combat")
	local isRoster = ok and combat and combat.battle_results and combat.battle_results.isRosterUnit
	local power = require("src.game.power")
	for _, unit in ipairs(bf.rosterUnits or {}) do
		if type(unit) == "table" and (not isRoster or isRoster(unit)) then
			local stats = unit.stats or {}
			out[#out + 1] = {
				sym = unit.sym,
				rank = unit.rank,
				grade = unit.grade,
				subclass = unit.subclass,
				subclassName = unit.subclassName,
				power = power.powerSimple(stats.hp or 0, stats.atk or 0, stats.aspd or 0),
			}
		end
	end
	table.sort(out, function(a, b)
		return (a.power or 0) > (b.power or 0)
	end)
	local result = {}
	for i = 1, math.min(3, #out) do
		local entry = out[i]
		entry.power = nil
		result[i] = entry
	end
	return result
end

local function coreKeys()
	local ok, cores = pcall(require, "src.game.cores")
	local out = {}
	if ok and cores and cores.getActive then
		for _, entry in ipairs(cores.getActive() or {}) do
			if type(entry) == "table" and entry.key then
				out[#out + 1] = tostring(entry.key)
			end
		end
	end
	return out
end

local function score(entry)
	return (tonumber(entry and entry.wave) or 0) * 100 + (tonumber(entry and entry.pct) or 0)
end
M.score = score

function M.noteDefeat(bf, result)
	if not M.isActive(bf) or bf._endlessRecorded or bf.sandboxMode then
		return nil
	end
	bf._endlessRecorded = true
	local stage = clampInt(bf.stage or bf.currentStage, 1, M.STAGES, 1)
	local entry = {
		stage = stage,
		wave = clampInt(bf.wave and bf.wave.id, 1, nil, 1),
		pct = (result and tonumber(result.pct)) or M.waveProgress(bf),
		machine = require("src.game.machines").get(),
		time = os and os.time and os.time() or 0,
		units = topUnits(bf),
		cores = coreKeys(),
	}
	local newBest = not records.best[stage] or score(records.best[stage]) < score(entry)
	if newBest then
		records.best[stage] = entry
	end
	local finishResult = require("src.game.run_report").finish(bf, entry, newBest, score(entry))
	local runOk = finishResult and (not result or not result.unranked)
	if runOk then
		require("src.leaderboard").submit(finishResult)
	end
	table.insert(records.recent, 1, entry)
	while #records.recent > M.RECENT_MAX do
		table.remove(records.recent)
	end
	lastResultState = {
		entry = entry,
		newBest = newBest,
		best = records.best[stage],
		bf = bf,
		runId = runOk and finishResult.runId or nil,
	}
	return lastResultState
end

function M.lastResult(bf)
	if not lastResultState then
		return nil
	end
	if bf ~= nil and lastResultState.bf ~= bf then
		return nil
	end
	return lastResultState
end

function M.best(stage)
	return records.best[clampInt(stage, 1, M.STAGES, 1)]
end

function M.bestOverall()
	local best = nil
	for s = 1, M.STAGES do
		local e = records.best[s]
		if e and (not best or score(best) < score(e)) then
			best = e
		end
	end
	return best
end

function M.recent(stage)
	local out = {}
	for _, e in ipairs(records.recent) do
		if stage == nil or e.stage == stage then
			out[#out + 1] = e
		end
	end
	return out
end

function M.slot(n)
	return slots[clampInt(n, 1, nil, 1)]
end

function M.setSlot(n, entry)
	slots[clampInt(n, 1, nil, 1)] = entry
end

function M.clearSlot(n)
	local idx = clampInt(n, 1, nil, 1)
	local had = slots[idx] ~= nil
	slots[idx] = nil
	return had
end

function M.slots()
	return slots
end

local function validStage(v)
	local n = tonumber(v)
	if not n or math.floor(n) ~= n or n < 1 or M.STAGES < n then
		return nil
	end
	return n
end

-- Validates/cleans a stored run-record entry; returns nil when unusable.
local function cleanEntry(entry)
	if type(entry) ~= "table" then
		return nil
	end
	local wave = clampInt(entry.wave, 1, nil, nil)
	local stage = validStage(entry.stage)
	if not wave or not stage then
		return nil
	end
	local units = {}
	for i, u in ipairs(type(entry.units) == "table" and entry.units or {}) do
		if i > 3 then
			break
		end
		if type(u) == "table" then
			units[#units + 1] = {
				sym = type(u.sym) == "string" and u.sym or nil,
				rank = clampInt(u.rank, 1, 3, nil),
				grade = type(u.grade) == "string" and u.grade or nil,
				subclass = (type(u.subclass) == "string" or type(u.subclass) == "number") and u.subclass or nil,
				subclassName = type(u.subclassName) == "string" and u.subclassName or nil,
			}
		end
	end
	local cores = {}
	for _, c in ipairs(type(entry.cores) == "table" and entry.cores or {}) do
		if type(c) == "string" then
			cores[#cores + 1] = c
		end
	end
	return {
		stage = stage,
		wave = wave,
		pct = clampInt(entry.pct, 0, 99, 0),
		machine = entry.machine == "blast" and "blast" or "nudge",
		time = clampInt(entry.time, 0, nil, 0),
		units = units,
		cores = cores,
	}
end

function M.serialize()
	return {
		version = 1,
		best = records.best,
		recent = records.recent,
		runSaves = slots,
		seen = records.seen,
	}
end

local function cleanSeen(data)
	local out = { tribes = {}, elites = {}, gatekeepers = {} }
	if type(data) ~= "table" then
		return out
	end
	for k in pairs(type(data.tribes) == "table" and data.tribes or {}) do
		if M.TRIBE_TRAITS[k] then
			out.tribes[k] = true
		end
	end
	for k, v in pairs(type(data.elites) == "table" and data.elites or {}) do
		local stage = validStage(k)
		if stage and type(v) == "table" then
			out.elites[stage] = {}
			for kind in pairs(v) do
				if M.ELITES[kind] then
					out.elites[stage][kind] = true
				end
			end
		end
	end
	for k, v in pairs(type(data.gatekeepers) == "table" and data.gatekeepers or {}) do
		local stage = validStage(k)
		local wave = clampInt(v, 0, nil, nil)
		if stage and wave then
			out.gatekeepers[stage] = wave
		end
	end
	return out
end

function M.load(data)
	records = { best = {}, recent = {} }
	slots = {}
	lastResultState = nil
	if type(data) ~= "table" then
		return
	end
	for k, entry in pairs(type(data.best) == "table" and data.best or {}) do
		local cleaned = cleanEntry(entry)
		local stage = validStage(k)
		if cleaned and stage and cleaned.stage == stage then
			records.best[stage] = cleaned
		end
	end
	for _, entry in ipairs(type(data.recent) == "table" and data.recent or {}) do
		local cleaned = cleanEntry(entry)
		if cleaned then
			records.recent[#records.recent + 1] = cleaned
		end
		if #records.recent >= M.RECENT_MAX then
			break
		end
	end
	slots = require("src.game.run_save").normalizeSlots(data.runSaves)
	records.seen = cleanSeen(data.seen)
end

function M.reset()
	M.load(nil)
end

return M
