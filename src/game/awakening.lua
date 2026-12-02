-- src/game/awakening.lua
-- Game-side awakening logic for Slotbound: versioned awakening rules
-- (v7 / v8 family / v10), offer/choose flow, and the large family of
-- per-awakening combat hooks consumed by the battle systems.
-- Reconstructed from the stripped LuaJIT bytecode of the mobile ports;
-- the disassembly listing was the ground truth for every function.
-- The module is layered: a base implementation is installed first, then
-- later "waves" of definitions override selected hooks for newer
-- awakening versions, each wave closing over a snapshot table of the
-- implementations that existed when it was defined.

if jit then
	jit.off(true, true)
end

local M = {}

M.data = require("src.data.awakening")

local constants = require("src.data.constants")

M.aliasesByVersion = {}

for version, catalog in pairs(M.data.catalogs) do
	local bySym = {}
	M.aliasesByVersion[version] = bySym
	for unitKey, unit in pairs(catalog.units) do
		local names = bySym[unit.sym] or {}
		bySym[unit.sym] = names
		for _, alias in ipairs({ unit.key or unit.name, unit.name, unit.english, unit.name .. " (" .. unit.english .. ")" }) do
			names[alias] = unitKey
		end
		local shared = M.data.units[unitKey]
		if shared and shared.name == unit.name then
			names[shared.key or shared.name] = unitKey
		end
	end
end

local function isAlive(unit)
	return unit and unit.alive ~= false and not unit.dying and (unit.hp == nil or unit.hp > 0)
end

local function finiteOr(value, fallback)
	value = tonumber(value)
	return value and value == value and value ~= math.huge and value ~= -math.huge and value or fallback
end

local function symOf(unit)
	return unit and (unit.sym == "Joker" and "J" or unit.sym)
end

function M.identity(unit)
	if not unit then
		return
	end
	local catalog = M.catalog(unit)
	local aliases = (M.aliasesByVersion[catalog.version] or {})[symOf(unit)] or {}
	local id = aliases[unit.subclassKey] or aliases[unit.subclass] or aliases[unit.subclassName] or aliases[unit.skin] or aliases[unit.name] or (unit.awakening and unit.awakening.unitId)
	if id and catalog.units[id] and catalog.units[id].sym == symOf(unit) then
		return id
	end
end

function M.maxRank(unit)
	local evolution = M.evolution or {}
	return finiteOr(unit and unit.maxRank, finiteOr(evolution.maxRank, finiteOr((evolution.maxRankByGrade or {})[(unit and unit.grade) or "normal"], 3)))
end

function M.capacity(unit)
	local count = 0
	for _, milestone in ipairs(M.data.milestones) do
		if milestone.rank <= M.maxRank(unit) then
			count = count + 1
		end
	end
	return count
end

function M.catalog(unit)
	local version = unit and (unit.awakening and unit.awakening.version or unit.awakeningVersion)
	return M.data.catalogs[version or 10] or M.data
end

local function versionOf(unit, battle)
	local version = unit and (unit.awakening and unit.awakening.version or unit.awakeningVersion)
	battle = battle or unit and unit._awakeningBattle
	return version or battle and battle.awakeningVersion or 10
end

function M.isV7(unit, battle)
	return versionOf(unit, battle) == 7
end

function M.isV8(unit, battle)
	return versionOf(unit, battle) == 8
end

function M.isV10(unit, battle)
	return versionOf(unit, battle) == 10
end

function M.isV8Family(unit, battle)
	local version = versionOf(unit, battle)
	return version == 8 or version == 10
end

function M.isModern(unit, battle)
	local version = versionOf(unit, battle)
	return version == 7 or version == 8 or version == 10
end

function M.bindRun(run, version)
	run.awakeningVersion = version or run.awakeningVersion or 10
	for _, unit in ipairs(run.rosterUnits or {}) do
		unit.awakeningVersion = run.awakeningVersion
	end
end

function M.normalize(unit)
	if not unit then
		return
	end
	local awakening = unit.awakening
	if type(awakening) ~= "table" then
		local created = { stage = 0, version = unit.awakeningVersion or 10, selected = {}, seen = {} }
		awakening = created
		unit.awakening = awakening
	end
	awakening.version = awakening.version or unit.awakeningVersion or 10
	local catalog = M.catalog(unit)
	if type(awakening.selected) ~= "table" then
		awakening.selected = {}
	end
	if type(awakening.seen) ~= "table" then
		awakening.seen = {}
	end
	awakening.unitId = M.identity(unit)
	local picked = {}
	local newSelected = {}
	local newLevels = {}
	local oldLevels = type(awakening.levels) == "table" and awakening.levels or {}
	for index, id in ipairs(awakening.selected) do
		local candidate = catalog.candidates[id]
		if candidate and not picked[id] and #newSelected < 5 then
			picked[id] = true
			newSelected[#newSelected + 1] = id
			awakening.seen[id] = true
			newLevels[id] = math.max(1, math.min(5, math.floor(finiteOr(oldLevels[id], index))))
		end
	end
	awakening.selected = newSelected
	awakening.levels = newLevels
	awakening.stage = #newSelected
	if awakening.version == 10 then
		for _, id in ipairs(newSelected) do
			newLevels[id] = #newSelected
		end
	end
	if type(awakening.pending) == "table" then
		local newPending = {}
		local pendingPicked = {}
		for _, id in ipairs(awakening.pending) do
			if catalog.candidates[id] and not picked[id] and not pendingPicked[id] then
				newPending[#newPending + 1] = id
				pendingPicked[id] = true
				awakening.seen[id] = true
			end
		end
		awakening.pending = #newPending > 0 and newPending or nil
	else
		awakening.pending = nil
	end
	return awakening
end

function M.stage(unit)
	return unit and unit.awakening and #(unit.awakening.selected or {}) or 0
end

function M.eligible(unit)
	local id = M.identity(unit)
	if not id then
		return false
	end
	local milestone = M.data.milestones[M.stage(unit) + 1]
	return milestone ~= nil and milestone.rank <= M.maxRank(unit) and finiteOr(unit.rank or unit.star, 1) >= milestone.rank and finiteOr(unit.absorbLV or unit.level, 1) >= milestone.level
end

function M.available(unit, id)
	local upgrade = require("src.ui.upgrade")
	local unlocked = unit and unit.sandboxMode or not upgrade.getAwakeningUnlocked or upgrade.getAwakeningUnlocked()
	return unlocked and M.eligible(id) or false
end

function M.pool(unit)
	local id = M.identity(unit)
	local out = {}
	for _, key in ipairs(id and M.catalog(unit).units[id] and M.catalog(unit).units[id].candidates or {}) do
		if id ~= "D04" or key ~= "D14" then
			out[#out + 1] = key
		end
	end
	return out
end

function M.offer(unit, rng)
	if not M.eligible(unit) then
		return
	end
	local awakening = M.normalize(unit)
	if awakening.pending then
		return awakening.pending
	end
	rng = rng or function(n)
		return love.math.random(n)
	end
	local picked = {}
	local unseen = {}
	local seen = {}
	local rest = {}
	for _, id in ipairs(awakening.selected) do
		picked[id] = true
	end
	for _, id in ipairs(M.pool(unit)) do
		if not picked[id] then
			rest[#rest + 1] = id
			local bucket = awakening.seen[id] and seen or unseen
			bucket[#bucket + 1] = id
		end
	end
	local offers = {}
	local offered = {}
	local function takeFrom(list, count)
		local available = {}
		for _, item in ipairs(list) do
			if not offered[item] then
				available[#available + 1] = item
			end
		end
		for _ = 1, math.min(count, #available) do
			local value = table.remove(available, rng(#available))
			offers[#offers + 1] = value
			offered[value] = true
		end
	end
	if awakening.stage ~= 0 then
		takeFrom(unseen, 2)
		takeFrom(seen, 1)
		takeFrom(rest, 3 - #offers)
	else
		takeFrom(rest, 3)
	end
	for i = #offers, 2, -1 do
		local j = rng(i)
		offers[i], offers[j] = offers[j], offers[i]
	end
	for _, id in ipairs(offers) do
		awakening.seen[id] = true
	end
	awakening.pending = offers
	return offers
end

function M.choose(unit, id)
	if not M.eligible(unit) then
		return false
	end
	local awakening = M.normalize(unit)
	for _, pendingId in ipairs(awakening.pending or {}) do
		if pendingId == id then
			awakening.selected[#awakening.selected + 1] = id
			awakening.stage = #awakening.selected
			awakening.levels[id] = awakening.stage
			if awakening.version == 10 then
				for _, selectedId in ipairs(awakening.selected) do
					awakening.levels[selectedId] = awakening.stage
				end
			end
			awakening.pending = nil
			return true
		end
	end
	return false
end

function M.summary(unit)
	local stage = M.stage(unit)
	local milestone = M.data.milestones[stage + 1]
	local nextText = milestone and "다음 각성: Lv." .. milestone.level .. (milestone.rank > 3 and " / " .. milestone.rank .. "성" or "") or "모든 각성 완료"
	return "각성 " .. stage .. "/" .. M.capacity(unit), nextText
end

function M.has(unit, id)
	local selected = unit and unit.awakening and unit.awakening.selected
	if not selected then
		return false
	end
	local i = 1
	local value = selected[1]
	while value ~= nil and value ~= id do
		i = i + 1
		value = selected[i]
	end
	if value == nil then
		return false
	end
	return M.catalog(unit).candidates[id] and true or false
end

function M.level(unit, id)
	local selected = unit and unit.awakening and unit.awakening.selected
	if not selected then
		return 0
	end
	local i = 1
	local value = selected[1]
	while value ~= nil and value ~= id do
		i = i + 1
		value = selected[i]
	end
	if value == nil or not M.catalog(unit).candidates[id] then
		return 0
	end
	local awakening = unit.awakening
	if awakening.version == 10 then
		return math.min(5, #awakening.selected)
	end
	local rawLevel = type(awakening.levels) == "table" and awakening.levels[id]
	return math.max(1, math.min(5, math.floor(finiteOr(rawLevel, i))))
end

M.values = {
A01 = { 8, 12, 16, 18, 20 },
A02 = { 8, 7, 6, 5.5, 5 },
A03 = { 50, 75, 100, 125, 150 },
A04 = { 8, 12, 16, 18, 20 },
A05 = { 6, 9, 12, 14, 16 },
A06 = { 25, 35, 45, 50, 55 },
A07 = { 8, 12, 16, 18, 20 },
A08 = { 8, 12, 16, 18, 20 },
A09 = { 15, 22, 30, 34, 38 },
A10 = { 6, 10, 14, 16, 18 },
A11 = { 18, 16, 14, 12, 10 },
A12 = { 6, 9, 12, 14, 16 },
A13 = { 8, 12, 16, 20, 24 },
A14 = { 10, 15, 20, 23, 25 },
A15 = { 20, 30, 40, 45, 50 },
D01 = { 6, 10, 14, 17, 20 },
D02 = { 15, 22, 30, 34, 38 },
D03 = { 8, 12, 16, 18, 20 },
D04 = { 6, 10, 14, 16, 20 },
D05 = { 6, 9, 12, 14, 16 },
D06 = { 12, 18, 24, 27, 30 },
D07 = { 10, 15, 20, 23, 25 },
D08 = { 4, 7, 10, 12, 14 },
D09 = { 8, 12, 16, 18, 20 },
D10 = { 6, 9, 12, 14, 16 },
D11 = { 8, 12, 16, 18, 20 },
D12 = { 16, 14, 12, 11, 10 },
D13 = { 100, 120, 140, 150, 160 },
D14 = { 6, 10, 14, 17, 20 },
D15 = { 20, 30, 40, 45, 50 },
H01 = { 15, 22, 30, 34, 38 },
H02 = { 0.4, 0.6, 0.8, 0.9, 1 },
H03 = { 6, 9, 12, 14, 16 },
H04 = { 10, 15, 20, 23, 25 },
H05 = { 25, 38, 50, 58, 65 },
H06 = { 12, 18, 24, 27, 30 },
H07 = { 8, 12, 16, 18, 20 },
H08 = { 8, 12, 16, 20, 24 },
H09 = { 20, 30, 40, 45, 50 },
H10 = { 10, 15, 20, 23, 25 },
H11 = { 10, 15, 20, 23, 25 },
H12 = { 0.2, 0.3, 0.4, 0.45, 0.5 },
H13 = { 14, 12, 10, 9, 8 },
H14 = { 9, 8, 7, 6, 5 },
H15 = { 6, 9, 12, 14, 16 },
J01 = { 8, 12, 16, 18, 20 },
J02 = { 10, 15, 20, 23, 25 },
J03 = { 15, 22, 30, 34, 38 },
J04 = { 20, 30, 40, 45, 50 },
J05 = { 10, 15, 20, 23, 25 },
J06 = { 18, 15, 12, 11, 10 },
J07 = { 10, 15, 20, 23, 25 },
J08 = { 20, 28, 36, 38, 40 },
J09 = { 15, 22, 30, 34, 38 },
J10 = { 15, 22, 30, 34, 38 },
J11 = { 8, 12, 16, 18, 20 },
J12 = { 0.3, 0.4, 0.5, 0.55, 0.6 },
J13 = { 20, 35, 50, 65, 80 },
J14 = { 0.4, 0.6, 0.8, 0.9, 1 },
J15 = { 6, 9, 12, 14, 16 },
J16 = { 10, 15, 20, 23, 25 },
M01 = { 10, 15, 20, 23, 25 },
M02 = { 6, 9, 12, 14, 16 },
M03 = { 10, 15, 20, 23, 25 },
M04 = { 15, 22, 30, 34, 38 },
M05 = { 10, 15, 20, 23, 25 },
M06 = { 4, 6, 8, 9, 10 },
M07 = { 12, 18, 24, 27, 30 },
M08 = { 3, 5, 7, 8, 9 },
M09 = { 6, 9, 12, 14, 16 },
M10 = { 14, 20, 26, 30, 34 },
M11 = { 20, 28, 35, 40, 45 },
M12 = { 8, 12, 16, 18, 20 },
M13 = { 40, 55, 70, 80, 90 },
M14 = { 30, 45, 60, 68, 75 },
M15 = { 12, 18, 24, 27, 30 },
M16 = { 8, 12, 16, 18, 20 },
M17 = { 6, 9, 12, 14, 16 },
M18 = { 14, 12, 10, 9, 8 },
M19 = { 8, 12, 16, 18, 20 },
M20 = { 15, 22, 30, 34, 38 },
M21 = { 6, 9, 12, 14, 16 },
M22 = { 45, 65, 85, 95, 105 },
M23 = { 8, 12, 16, 18, 20 },
M24 = { 8, 12, 16, 18, 20 },
S01 = { 8, 12, 16, 18, 20 },
S02 = { 16, 14, 12, 10, 9 },
S03 = { 8, 12, 16, 18, 20 },
S04 = { 0.3, 0.4, 0.5, 0.6, 0.7 },
S05 = { 10, 15, 20, 23, 25 },
S06 = { 6, 10, 14, 17, 20 },
S07 = { 10, 15, 20, 23, 25 },
S08 = { 5, 8, 10, 12, 14 },
S09 = { 6, 10, 14, 17, 20 },
S10 = { 16, 14, 12, 11, 10 },
S11 = { 10, 15, 20, 23, 25 },
S12 = { 25, 38, 50, 58, 65 },
S13 = { 35, 50, 65, 75, 85 },
S14 = { 70, 85, 100, 110, 120 },
S15 = { 40, 60, 80, 90, 100 },
W01 = { 12, 10, 8, 7, 6 },
W02 = { 12, 18, 24, 27, 30 },
W03 = { 8, 12, 16, 18, 20 },
W04 = { 8, 12, 16, 18, 20 },
W05 = { 6, 9, 12, 14, 16 },
W06 = { 6, 9, 12, 14, 16 },
W07 = { 10, 15, 20, 23, 25 },
W08 = { 16, 14, 12, 10, 9 },
W09 = { 35, 50, 65, 75, 85 },
W10 = { 60, 85, 110, 125, 140 },
W11 = { 8, 12, 16, 18, 20 },
W12 = { 10, 15, 20, 23, 25 },
W13 = { 10, 14, 18, 20, 22 },
W14 = { 14, 12, 10, 9, 8 },
W15 = { 8, 12, 16, 20, 24 },
W16 = { 20, 30, 40, 45, 50 },
W17 = { 10, 16, 22, 25, 28 },
W18 = { 18, 26, 34, 38, 42 },
}

function M.value(unit, id)
	local selected = unit and unit.awakening and unit.awakening.selected
	if not selected then
		return 0
	end
	local i = 1
	local found = selected[1]
	while found ~= nil and found ~= id do
		i = i + 1
		found = selected[i]
	end
	if found == nil then
		return 0
	end
	local values = M.isV10(unit) and M.valuesV10 or M.isV8Family(unit) and M.valuesV8 or M.isV7(unit) and M.valuesV7 or M.values
	local level = M.level(unit, id)
	return level > 0 and values and values[id] and values[id][level] or 0
end

local function stateOf(unit)
	if not unit._awakening then
		unit._awakening = { time = 0, cd = {}, tokens = {}, hits = {} }
	end
	return unit._awakening
end

local function battleTime(battle)
	return battle and battle._awakening and battle._awakening.time or 0
end

local function groundDistance(a, b)
	local battle = a._awakeningBattle or b._awakeningBattle
	local ax, ay = M.groundPoint(a, battle)
	local bx, by = M.groundPoint(b, battle)
	return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

function M.groundPoint(unit)
	return unit.x or 0, unit.groundY or unit._groundY or unit.y or 0
end

local function sameLaneOrRift(a, b)
	if not a or not b or (a.lane and b.lane and a.lane ~= b.lane) then
		return false
	end
	local battle = a._awakeningBattle or b._awakeningBattle
	if not battle then
		return true
	end
	local allowed = _G.__slotStage6RiftTargetAllowed
	if not allowed then
		return true
	end
	return allowed(battle, a, b)
end

local function sideSign(unit)
	return unit.side == "enemy" and -1 or 1
end

local function currentTarget(unit)
	if not unit then
		return
	end
	return unit.pendingTarget or unit._awakening and unit._awakening.target or unit.target or unit._lastAttackTarget
end

local function isRosterUnit(unit)
	return isAlive(unit) and not unit.isShadowMinion and not unit.isSummon and not unit.isFireSpirit and not unit.isWildBeast and not unit.isGuardianGolem and not unit.isWoodenWatchtower and not unit._tricksterCharm and not unit.isDecoyDummy and unit.rosterIndex ~= nil
end

local function canAct(unit)
	return isAlive(unit) and (unit.stunT or 0) <= 0 and (unit.freezeT or 0) <= 0 and (unit._frostSpikeFreezeT or 0) <= 0 and not unit._venomMawSwallowed and not unit._petrified and not unit._caveBasiliskPetrified and not unit._oathHelmStone and not unit._succubusCharm and not unit._wastelandPiperCharm and (unit.fearT or 0) <= 0 and not unit._spaceWizardExchangeMotion and not unit._escapeCloakRetreat and not unit._marshDriveAir and not unit._hellEnforcerExecutionLock and not unit._cosmicPressure
end

local function meleeRange(unit)
	return unit and unit.role ~= "archer" and (unit.distance or 0) < 100
end

local function isBoss(unit)
	return unit and (unit.isBoss or unit.boss or unit._bossSpec or unit.isBossUnit or unit.bossKind or unit.isFinalBoss or unit.finalBoss)
end

local CASTING_FLAGS = { "_batSummonCasting", "_lizardWarlordRoarCasting", "_dragonkinBoilingCasting", "_bloodtailStingCasting", "_bloodMoonSlashCasting", "_curseDollCasting", "_lizardShamanSeedCasting", "_hellWitchSoulCasting", "_spineCarapaceCasting", "_huntingCommandCasting", "_archRageCasting", "_razorscaleRainCasting", "_gazerGazeCasting", "_caveDevourCasting" }
M.CASTING_FLAGS = CASTING_FLAGS

local function isCasting(unit)
	if not unit then
		return false
	end
	local skill = unit.skill
	if skill and (skill.state == "active" or skill.state == "casting" or skill.state == "precast" or skill.active == nil) then
		return true
	end
	if unit._casting or unit._bossSkillBusy or unit._venomMawBusy or unit._spineCarapaceCasting then
		return true
	end
	if unit.side == "enemy" and require("src.game.combat").retaliation_sigil.enemyCasting(unit) then
		return true
	end
	for i = 1, #CASTING_FLAGS do
		local flag = unit[CASTING_FLAGS[i]]
		if flag == true or (type(flag) == "number" and flag > 0) then
			return true
		end
	end
	return false
end

local function isAttackMotion(unit)
	return unit and unit.anim and unit.anim.name:find("attack", 1, true) == 1 and not isCasting(unit) and unit._awakening and unit._awakening.action and not unit._crossfireAttackMotion
end

local function cooldownReady(battle, unit, id)
	return M.has(unit, id) and (stateOf(unit).cd[id] or 0) <= battleTime(battle)
end

local function addCooldown(battle, unit, id, amount)
	stateOf(unit).cd[id] = battleTime(battle) + amount
end

local function activeToken(battle, unit, id)
	local token = stateOf(unit).tokens[id]
	if token and token.expires >= battleTime(battle) then
		return token
	end
end

local function grantToken(battle, unit, id, p, duration, target)
	local existing = activeToken(battle, unit, id)
	if not existing or existing.p <= p then
		stateOf(unit).tokens[id] = { p = p, expires = battleTime(battle) + duration, target = target }
	end
end

local function collectAllies(battle, source, maxDist, filter, useHp)
	local list = {}
	local scores = {}
	for _, ally in ipairs(battle.allies or {}) do
		if ally ~= source and isRosterUnit(ally) and sameLaneOrRift(source, ally) then
			local dist = groundDistance(source, ally)
			if dist <= maxDist then
				if not filter or filter(ally) then
					list[#list + 1] = ally
					scores[ally] = dist
				end
			end
		end
	end
	table.sort(list, function(a, b)
		local ka = useHp and (a.hp or 0) / math.max(1, a.maxhp or 1) or scores[a]
		local kb = useHp and (b.hp or 0) / math.max(1, b.maxhp or 1) or scores[b]
		if ka ~= kb then
			return ka < kb
		end
		if useHp and M.isModern(source, battle) and scores[a] ~= scores[b] then
			return scores[a] < scores[b]
		end
		return tostring(a.uuid or a.rosterIndex or "") < tostring(b.uuid or b.rosterIndex or "")
	end)
	return list
end

local function inFront(a, b)
	return ((b.x or 0) - (a.x or 0)) * sideSign(a) > 0
end

local function findTarget(battle, source, maxDist, front)
	local best, bestDist, bestKey, tied
	for _, ally in ipairs(battle.allies or {}) do
		if ally ~= source and isRosterUnit(ally) and sameLaneOrRift(source, ally) then
			local dist = groundDistance(source, ally)
			if dist <= maxDist then
				local better
				if not front then
					better = not inFront(source, ally) and (not M.isModern(source, battle) or (ally.x or 0) ~= (source.x or 0))
				else
					better = inFront(source, ally)
				end
				if better then
					if not best or dist < bestDist then
						best, bestDist, bestKey, tied = ally, dist, nil, false
					elseif dist == bestDist then
						bestKey = bestKey or tostring(best.uuid or best.rosterIndex or "")
						local key = tostring(ally.uuid or ally.rosterIndex or "")
						if key < bestKey then
							best, bestKey, tied = ally, key, false
						elseif key == bestKey then
							tied = true
						end
					end
				end
			end
		end
	end
	return best, tied
end

local function pickFrontTarget(battle, source, maxDist)
	local best, tied = findTarget(battle, source, maxDist, true)
	if tied then
		local list = collectAllies(battle, source, maxDist, function(unit)
			return inFront(source, unit)
		end)
		return list[1]
	end
	return best
end

local function pickRearTarget(battle, source, maxDist)
	local best, tied = findTarget(battle, source, maxDist, false)
	if tied then
		local list = collectAllies(battle, source, maxDist, function(unit)
			return not inFront(source, unit) and (not M.isModern(source, battle) or (unit.x or 0) ~= (source.x or 0))
		end)
		return list[1]
	end
	return best
end

local function collectEnemies(battle, source, maxDist)
	local list = {}
	local scores = {}
	for _, enemy in ipairs(battle.enemies or {}) do
		if isAlive(enemy) and not enemy._tricksterCharm and sameLaneOrRift(source, enemy) then
			local dist = groundDistance(source, enemy)
			if dist <= maxDist then
				if not battle._awakeningValid or battle._awakeningValid(enemy, source, battle) then
					list[#list + 1] = enemy
					scores[enemy] = dist
				end
			end
		end
	end
	table.sort(list, function(a, b)
		if scores[a] == scores[b] then
			return tostring(a.uuid or a._awakeningSerial or "") < tostring(b.uuid or b._awakeningSerial or "")
		end
		return scores[a] < scores[b]
	end)
	return list
end

local function teamCooldown(battle, unit, team, duration, restart)
	local state = stateOf(unit)
	local readyAt = state.cd["team:" .. team] or 0
	if battleTime(battle) < readyAt then
		return false
	end
	if restart then
		state.cd["team:" .. team] = battleTime(battle) + duration
	end
	return true
end

function M.beginBattle(battle)
	if not battle.awakeningVersion then
		for _, rosterUnit in pairs(battle.rosterUnits or {}) do
			if rosterUnit.awakening then
				battle.awakeningVersion = rosterUnit.awakening.version
				break
			end
		end
	end
	M.bindRun(battle)
	local stage = 0
	for _, ally in ipairs(battle.allies or {}) do
		local rosterUnit = (battle.rosterUnits or {})[ally.rosterIndex or 0]
		ally.awakening = rosterUnit and M.normalize(rosterUnit) or nil
		ally.awakeningVersion = battle.awakeningVersion
		ally._awakening = nil
		ally._awakeningBattle = battle
		stage = math.max(stage, M.stage(ally))
	end
	battle._awakening = { serial = 0, time = 0, queue = {}, budget = {}, stage = stage }
	for _, ally in ipairs(battle.allies or {}) do
		local state = stateOf(ally)
		state.startHP = ally.maxhp or ally.hp or 1
		state.h01 = pickFrontTarget(battle, ally, math.huge) ~= nil
		state.lastBasic = 0
		state.x = ally.x
		state.y = ally.y
		state.still = 0
		state.firstBasic = false
		local key = tostring(ally.uuid or ally.rosterIndex)
		battle._awakening.budget[key] = { spent = 0, cap = state.startHP * ({ 0, 0.1, 0.15, 0.2, 0.22, 0.24 })[stage + 1] }
		state.budgetKey = key
	end
end

function M.budget(battle, unit)
	if not battle or not battle._awakening then
		return { cap = 0, spent = 0 }
	end
	local key = stateOf(unit).budgetKey or tostring(unit.uuid or unit.rosterIndex or unit)
	local entry = battle._awakening.budget[key]
	if not entry then
		entry = { spent = 0, cap = (unit.maxhp or 0) * ({ 0, 0.1, 0.15, 0.2, 0.22, 0.24 })[battle._awakening.stage + 1] }
		battle._awakening.budget[key] = entry
	end
	return entry
end

function M.heal(battle, unit, amount, source, kind)
	if not isAlive(unit) then
		return 0
	end
	local budget = M.budget(battle, unit)
	local healed = math.max(0, math.min(amount or 0, budget.cap - budget.spent, (unit.maxhp or 0) - (unit.hp or 0)))
	unit.hp = (unit.hp or 0) + healed
	budget.spent = budget.spent + healed
	require("src.game.combat").battle_meter.healed(source, healed, nil, kind and "awakening:" .. kind or "awakening", unit)
	return healed
end

function M.shield(battle, unit, key, amount, duration, by)
	if not isAlive(unit) then
		return 0
	end
	local state = stateOf(unit)
	state.shields = state.shields or {}
	local existing = state.shields[key]
	local current = existing and existing.expires >= battleTime(battle) and existing.amount or 0
	local budget = M.budget(battle, unit)
	local added = math.max(0, math.min(amount - current, budget.cap - budget.spent))
	if added > 0 then
		state.shields[key] = { amount = current + added, expires = battleTime(battle) + duration, by = by }
		budget.spent = budget.spent + added
	end
	return added
end

function M.absorb(battle, unit, amount)
	for key, shield in pairs(stateOf(unit).shields or {}) do
		if shield.expires >= battleTime(battle) then
			local taken = math.min(shield.amount, amount)
			shield.amount = shield.amount - taken
			amount = amount - taken
			if taken > 0 then
				require("src.game.combat").battle_meter.shieldFrom(unit, taken, "awakening:" .. tostring(key), shield.by)
			end
		end
	end
	return amount
end

function M.schedule(battle, delay, fn)
	if battle and battle._awakening then
		battle._awakening.queue[#battle._awakening.queue + 1] = { at = battleTime(battle) + delay, run = fn }
	end
end

function M.extra(battle, source, target, amount)
	if not isAlive(target) or amount <= 0 or not battle._awakeningDamage then
		return
	end
	return battle._awakeningDamage(target, amount, source, nil, { noProcs = true, indirect = true, awakeningDamage = true })
end

function M.cooldownCredit(battle, unit, amount)
	local skill = unit and unit.skill
	if not skill or not skill.cd or skill.cd <= 0 or skill.kind == "VictorySignal" then
		return 0
	end
	local state = stateOf(unit)
	local cast = state.cast or {}
	local elapsed = battleTime(battle) - (cast.at or battleTime(battle))
	local window = math.max(cast.external or 0, skill._chainResetCredit or 0, 0, (skill.cdT or 0) - elapsed - (cast.credit or 0))
	local cdFloor = math.min(skill.cd, math.max(0.75, 0.6 * skill.cd))
	local credit = math.max(0, math.min(amount, skill.cd - (skill.cdT or 0), skill.cd * 0.4 - window - (cast.credit or 0), skill.cd - cdFloor - (cast.credit or 0)))
	cast.credit = (cast.credit or 0) + credit
	state.cast = cast
	skill.cdT = (skill.cdT or 0) + credit
	return credit
end

function M.externalCooldown(unit, amount)
	if not unit or not unit._awakeningBattle then
		return
	end
	local state = stateOf(unit)
	state.cast = state.cast or { at = battleTime(unit._awakeningBattle), hits = {} }
	state.cast.external = (state.cast.external or 0) + math.max(0, amount or 0)
end

function M.skillBegin(unit)
	local battle = unit and unit._awakeningBattle
	if not battle then
		return
	end
	local state = stateOf(unit)
	local skill = unit.skill
	if state.cast and state.cast.skill == skill and isCasting(unit) then
		return
	end
	local cast = { credit = 0, at = battleTime(battle), skill = skill, hits = {}, target = state.nextAim or currentTarget(unit), id = (state.castSerial or 0) + 1 }
	state.cast = cast
	state.castSerial = state.cast.id
	state.nextAim = nil
	local token = activeToken(battle, unit, "M12")
	if token then
		state.cast.M12 = token.p
		state.tokens.M12 = nil
	end
end

function M.basicStart(battle, unit, target)
	if not battle or not battle._awakening or not unit or unit._crossfireAttackMotion then
		return
	end
	local state = stateOf(unit)
	state.serial = (state.serial or 0) + 1
	state.target = target
	state.lastBasic = battleTime(battle)
	state.firstBasic = true
	state.action = { clear = true, bonus = 0, id = state.serial, target = target, at = battleTime(battle), hits = {} }
	if isAlive(target) and M.has(unit, "D04") then
		for _, ally in ipairs(collectAllies(battle, unit, 70, meleeRange)) do
			if currentTarget(ally) == target then
				state.action.paired = true
				break
			end
		end
	end
	for _, id in ipairs({ "W02", "W18", "M07" }) do
		local token = activeToken(battle, unit, id)
		if token then
			state.action.bonus = state.action.bonus + token.p
			state.tokens[id] = nil
		end
	end
	for _, id in ipairs({ "D08", "M10" }) do
		local token = activeToken(battle, unit, id)
		if token and token.target == target then
			state.action.bonus = state.action.bonus + token.p
			state.action[id] = true
			if id == "M10" then
				addCooldown(battle, unit, id, 5)
			end
		end
		state.tokens[id] = nil
	end
	if unit.side == "enemy" then
		if state.previousTarget and state.previousTarget ~= target and isRosterUnit(target) then
			for _, ally in ipairs(battle.allies or {}) do
				if ally == state.previousTarget and cooldownReady(battle, ally, "W09") and canAct(ally) and groundDistance(ally, unit) <= (ally.distance or 35) and teamCooldown(battle, unit, "W09", 3) then
					teamCooldown(battle, unit, "W09", 3, true)
					addCooldown(battle, ally, "W09", 6)
					M.extra(battle, ally, unit, (ally.dmg or 0) * M.value(ally, "W09") / 100)
				end
			end
		end
		state.previousTarget = target
		state.action.entry = state.approached and not state.entryAttempted and meleeRange(unit)
		if state.action.entry then
			state.entryAttempted = true
		end
		for _, id in ipairs({ "W11", "J02", "J11" }) do
			local token = activeToken(battle, unit, id)
			if token then
				state.action[id] = token.p
				state.tokens[id] = nil
			end
		end
	end
end

function M.basicRelease(battle, unit)
	if not battle._awakening or not unit then
		return
	end
	local state = stateOf(unit)
	local action = state.action
	if not action or action.released then
		return
	end
	action.released = true
	local target = action.target
	if isAlive(target) then
		local dx = (target.x or 0) - (unit.x or 0)
		local dy = (target.y or 0) - (unit.y or 0)
		local dist = math.max(0.001, groundDistance(unit, target))
		for _, other in ipairs(collectEnemies(battle, unit, dist)) do
			local ox = (other.x or 0) - (unit.x or 0)
			local oy = (other.y or 0) - (unit.y or 0)
			local along = (ox * dx + oy * dy) / dist
			if along > 10 and along < dist - 10 and math.abs(ox * dy - oy * dx) / dist <= 20 then
				action.clear = false
			end
		end
	end
	M.intercept(battle, unit, true)
	if cooldownReady(battle, unit, "S12") then
		for _, ally in ipairs(collectAllies(battle, unit, unit.distance or 35)) do
			if ally ~= target and (stateOf(ally).crossings or {})[unit] and battleTime(battle) - stateOf(ally).crossings[unit] <= 1 then
				M.extra(battle, unit, ally, (unit.dmg or 0) * M.value(unit, "S12") / 100)
				addCooldown(battle, unit, "S12", 6)
				break
			end
		end
	end
	stateOf(unit).tokens.H06 = nil
end

function M.retarget(battle, unit, action)
	local state = stateOf(unit)
	local stateAction = state.action
	if not action or not stateAction or stateAction.released or stateAction.retargeted or isAlive(action.target) then
		return
	end
	local id = M.has(unit, "W07") and "W07" or M.has(unit, "A10") and "A10" or M.has(unit, "D09") and "D09"
	if not id or not cooldownReady(battle, unit, id) then
		return
	end
	local newTarget = findTarget(battle, unit, M.basicRange(battle, unit, nil, unit.distance or 35, false))[1]
	if not newTarget then
		return
	end
	stateAction.retargeted = true
	stateAction.bonus = stateAction.bonus + M.value(unit, id)
	stateAction.target = newTarget
	state.target = newTarget
	action.target = newTarget
	if unit.shotPending then
		unit.pendingTarget = newTarget
	end
	stateAction.retargetId = id
	if id ~= "D09" then
		addCooldown(battle, unit, id, 6)
	end
end

function M.basicBonus(battle, unit, target, action)
	if not unit or not target then
		return 0
	end
	local state = stateOf(unit)
	local total = action and action.bonus or 0
	local function add(id, cond)
		if cond then
			total = total + M.value(unit, id)
		end
	end
	local dist = groundDistance(unit, target)
	local hpFrac = (target.hp or 0) / math.max(1, target.maxhp or 1)
	add("W04", #collectEnemies(battle, unit, 55) >= 2)
	local near = collectEnemies(battle, unit, 70)
	add("W05", #near == 1 and near[1] == target)
	add("W12", hpFrac <= 0.3)
	if cooldownReady(battle, unit, "W17") and state.lastHitTarget and state.lastHitTarget ~= target and battleTime(battle) - (state.lastHitAt or -99) <= 4 then
		add("W17", true)
		action.w17 = true
	end
	add("A01", dist >= 100)
	add("A05", action and action.clear)
	add("A09", isCasting(target))
	add("D02", isCasting(target))
	for _, ally in ipairs(collectAllies(battle, unit, math.huge)) do
		if currentTarget(ally) == target then
			add("A04", true)
			break
		end
	end
	add("S01", dist >= 35)
	add("S03", pickFrontTarget(battle, unit, 55))
	add("S07", hpFrac >= 0.7)
	add("D07", hpFrac >= 0.7)
	for _, enemy in ipairs(collectEnemies(battle, target, 45)) do
		if enemy ~= target and inFront(unit, enemy) and ((enemy.x or 0) - (target.x or 0)) * sideSign(unit) > 0 and math.abs((enemy.x or 0) - (target.x or 0)) <= 40 and math.abs((enemy.y or 0) - (target.y or 0)) <= 20 then
			add("S11", true)
			break
		end
	end
	add("D03", #collectEnemies(battle, target, 50) == 1)
	add("D05", currentTarget(target) == unit)
	add("H04", not meleeRange(target))
	add("H07", collectAllies(battle, unit, 45)[1])
	add("D04", action and action.paired)
	if M.has(unit, "D15") and activeToken(battle, target, "released") and teamCooldown(battle, target, "D15", 6) then
		total = total + M.value(unit, "D15")
		action.d15 = true
	end
	local best = 0
	for _, ally in ipairs(battle.allies or {}) do
		if isRosterUnit(ally) and M.has(ally, "M06") and collectAllies(battle, ally, 70, function(candidate)
			return symOf(ally) ~= symOf(candidate) and isRosterUnit(candidate)
		end)[1] == unit then
			best = math.max(best, M.value(ally, "M06"))
		end
	end
	total = total + best
	local owner = state.summonOwner
	if isAlive(owner) and battleTime(battle) - (stateOf(owner).lastBasic or 0) >= 2 then
		total = total + M.value(owner, "M21")
	end
	if state.charmOwner and not state.charmHit then
		total = total + M.value(state.charmOwner, "J09")
	end
	return math.min(60, total) / 100
end

function M.basicRange(battle, unit, target, range, wide)
	if not battle._awakening or not unit then
		return range
	end
	local state = stateOf(unit)
	local bonus = 0
	if wide then
		bonus = math.max(M.value(unit, "W15"), M.value(unit, "S06"))
	end
	if (state.still or 0) >= 3 then
		bonus = math.max(bonus, M.value(unit, "A08"))
	end
	if M.value(unit, "J05") > 0 and collectEnemies(battle, unit, 60) then
		bonus = math.max(bonus, M.value(unit, "J05"))
	end
	if state.lastHitTarget == target and (state.sameHits or 0) >= 2 then
		bonus = math.max(bonus, M.value(unit, "D01"))
	end
	if M.value(unit, "S09") > 0 then
		for _, ally in ipairs(collectAllies(battle, unit, 55, function(candidate)
			return sameLaneOrRift(unit, candidate)
		end)) do
			if currentTarget(ally) == target then
				bonus = math.max(bonus, M.value(unit, "S09"))
				break
			end
		end
	end
	for _, id in ipairs({ "A13", "S05", "H08" }) do
		local token = activeToken(battle, unit, id)
		if token and token.target == target then
			bonus = math.max(bonus, token.p)
		end
	end
	local a07 = activeToken(battle, unit, "A07")
	if a07 then
		range = math.min(range, math.max(55, (state.originalRange or range) - a07.p))
	end
	return range + bonus
end

function M.damageReduction(battle, defender, attacker, opts)
	opts = opts or {}
	if attacker == defender or opts.awakeningDamage or opts.selfDamage or opts.execution then
		return 1
	end
	local reductions = {}
	local function add(id, value)
		reductions[id] = math.max(reductions[id] or 0, value or M.value(defender, id))
	end
	local dot = opts.dot or opts.burn or opts.poison or opts.bleed
	if not attacker and not dot then
		return 1
	end
	local basic = opts.basicAttack == true
	local area = opts.area_damage or opts.aoe or opts.areaDamage
	local state = stateOf(defender)
	if dot then
		if opts.burn or opts.poison or opts.bleed or opts.dotKind == "burn" or opts.dotKind == "poison" or opts.dotKind == "bleed" then
			add("J07")
			for _, ally in ipairs(battle.allies or {}) do
				if canAct(ally) and M.has(ally, "M16") and collectAllies(battle, ally, 70, function(candidate)
					return (candidate.hp or 0) < (candidate.maxhp or 0)
				end, true)[1] == defender then
					add("M16", M.value(ally, "M16"))
				end
			end
		end
	else
		if basic then
			if isAttackMotion(defender) then
				add("W06")
			end
			if not meleeRange(attacker) and pickFrontTarget(battle, defender, 60) then
				add("M02")
			end
			if state.summonOwner and isAlive(state.summonOwner) and inFront(state.summonOwner, defender) and isAlive(currentTarget(defender)) then
				add("M23", M.value(state.summonOwner, "M23"))
			end
			local token = activeToken(battle, defender, "M19")
			if token then
				add("M19", token.p)
			end
			for _, ally in ipairs(battle.allies or {}) do
				if isAlive(ally) and stateOf(ally).summonOwner == defender and groundDistance(ally, defender) <= 50 then
					add("M24")
					break
				end
			end
			local act = opts.awakeningAction or attacker._awakening and attacker._awakening.action
			if act then
				add("W11", act.W11 or 0)
				add("jesterWeak", math.max(act.J02 or 0, act.J11 or 0))
			end
			if meleeRange(attacker) and currentTarget(defender) ~= attacker and currentTarget(currentTarget(defender)) == defender and pickRearTarget(battle, defender, 60) then
				add("D11")
			end
		elseif not dot then
			local cast = opts.awakeningCast or stateOf(attacker).cast
			if cast and cast.M12 then
				add("M12", cast.M12)
			end
		end
		if pickRearTarget(battle, defender, 60) then
			add("H03")
		end
		if area then
			if not collectAllies(battle, defender, 60)[1] then
				add("A12")
			end
			if isAlive(currentTarget(defender)) and currentTarget(defender) ~= attacker then
				add("D10")
			end
		end
		for _, id in ipairs({ "W03", "W13", "D06", "M03" }) do
			local token = activeToken(battle, defender, id)
			if token and (not token.target or token.target == attacker) then
				add(id, token.p)
				if id == "W03" or id == "M03" then
					state.tokens[id] = nil
					if id == "M03" then
						addCooldown(battle, defender, id, 5)
					end
				end
			end
		end
		for _, ally in ipairs(battle.allies or {}) do
			if isRosterUnit(ally) then
				if basic and meleeRange(attacker) and M.has(ally, "S08") and pickRearTarget(battle, ally, 60) == defender then
					add("S08", M.value(ally, "S08"))
				end
				if M.has(ally, "J15") and not state.firstBasic and state.moving and collectAllies(battle, ally, 70, function(candidate)
					return symOf(candidate) ~= symOf(ally) and not stateOf(candidate).firstBasic and stateOf(candidate).moving
				end)[1] == defender then
					add("J15", M.value(ally, "J15"))
				end
				if area and M.has(ally, "H15") and stateOf(ally).moving and state.moving and pickRearTarget(battle, ally, 60) == defender then
					add("H15", M.value(ally, "H15"))
				end
				if area and M.has(ally, "M17") then
					local src = opts.basicAttack and stateOf(attacker).action or stateOf(attacker).cast
					local cache = src and src["M17:" .. tostring(ally)]
					if not cache then
						cache = collectAllies(battle, ally, 70, function(candidate)
							return (candidate.hp or 0) < (candidate.maxhp or 0)
						end, true)
						if src then
							src["M17:" .. tostring(ally)] = cache
						end
					end
					if #cache >= 2 and (cache[1] == defender or cache[2] == defender) and groundDistance(ally, defender) <= 70 then
						add("M17", M.value(ally, "M17"))
					end
				end
			end
		end
		if basic and opts.projectile and opts.projectile.pierce and not opts.projectile.bossSpecial and not opts.projectile.battleSkillDamage then
			add("M05")
		end
	end
	local result = 1
	for _, value in pairs(reductions) do
		result = result * (1 - value / 100)
	end
	return math.max(0.6, result)
end

function M.stun(battle, unit, duration)
	if not isAlive(unit) or isBoss(unit) or unit.stunImmune or unit.ccImmune or unit.controlImmune or unit.isFinalBoss or unit.finalBoss then
		return false
	end
	unit.stunT = math.max(unit.stunT or 0, duration)
	return true
end

function M.knock(battle, source, target, power)
	if not power or power <= 0 then
		return false
	end
	if not isAlive(target) or isBoss(target) or target.knockbackImmune or target.ccImmune or target.controlImmune then
		return false
	end
	local dx = (target.x or 0) - (source.x or 0)
	local dy = (target.y or 0) - (source.y or 0)
	local dist = math.max(0.001, math.sqrt(dx * dx + dy * dy))
	target._kb = { awakening = true, t = 0, dur = 0.4, vx = dx / dist * power * 20, vy = dy / dist * power * 10, dx = dx / dist * power, dy = dy / dist * power }
	return true
end

function M.knockStep(unit, kb, dt)
	if not kb or not kb.awakening then
		return false
	end
	local t = kb.t or 0
	local nt = math.min(kb.dur, t + math.max(0, dt))
	local frac = (math.exp(-6 * t) - math.exp(-6 * nt)) / (1 - math.exp(-6 * kb.dur))
	unit.x = (unit.x or 0) + (kb.dx or 0) * frac
	unit.y = (unit.y or 0) + (kb.dy or 0) * frac
	kb.t = nt
	return true
end

function M.blockKnockback(battle, defender, attacker)
	if not defender or not attacker or attacker.side == defender.side or not battle._awakening then
		return false
	end
	local state = stateOf(defender)
	if activeToken(battle, defender, "H02") then
		return true
	end
	if cooldownReady(battle, defender, "W08") and isAttackMotion(defender) then
		addCooldown(battle, defender, "W08", M.value(defender, "W08"))
		return true
	end
	if cooldownReady(battle, defender, "S02") and not state.moving and isAlive(currentTarget(defender)) then
		addCooldown(battle, defender, "S02", M.value(defender, "S02"))
		return true
	end
	if M.has(defender, "H02") and not state.h02Used and state.moving and isAlive(currentTarget(defender)) then
		state.h02Used = true
		grantToken(battle, defender, "H02", 1, M.value(defender, "H02"))
		return true
	end
	return false
end

function M.onKnockback(battle, target, attacker)
	if not battle._awakening then
		return
	end
	for _, ally in ipairs(battle.allies or {}) do
		if isAlive(ally) and cooldownReady(battle, ally, "S05") and stateOf(ally).lastHitTarget == target and battleTime(battle) - (stateOf(ally).lastHitAt or -99) <= 3 and attacker and attacker.side == "ally" then
			grantToken(battle, ally, "S05", M.value(ally, "S05"), 3, target)
			addCooldown(battle, ally, "S05", 6)
		end
	end
	if attacker and cooldownReady(battle, target, "H13") and stateOf(target).lastHitTarget == attacker and battleTime(battle) - (stateOf(target).lastHitAt or -99) <= 3 and groundDistance(target, attacker) <= (attacker.distance or 35) + 20 and teamCooldown(battle, attacker, "H13", 3) and M.knock(battle, target, attacker, 15) then
		addCooldown(battle, target, "H13", M.value(target, "H13"))
		teamCooldown(battle, attacker, "H13", 3, true)
	end
end

function M.statusDuration(battle, unit, kind, duration, source)
	if not battle or not battle._awakening or source and source.side == unit.side then
		return duration
	end
	local reduction = 0
	if kind == "stun" or kind == "silence" then
		reduction = M.value(unit, "M01")
	end
	if kind == "slow" or kind == "root" then
		reduction = M.value(unit, "H09")
	end
	for _, ally in ipairs(battle.allies or {}) do
		if isRosterUnit(ally) and symOf(ally) ~= symOf(unit) then
			local id = kind == "stun" and "J16" or (kind == "slow" or kind == "root") and "M04"
			if id and M.has(ally, id) and collectAllies(battle, ally, 70, function(candidate)
				return symOf(candidate) ~= symOf(ally)
			end)[1] == unit then
				reduction = math.max(reduction, M.value(ally, id))
			end
		end
	end
	return duration * (1 - reduction / 100)
end

function M.onDodge(battle, unit, attacker, amount, opts)
	if not opts or not opts.basicAttack or opts.awakeningDamage then
		return
	end
	if M.has(unit, "D08") then
		grantToken(battle, unit, "D08", M.value(unit, "D08"), 4, attacker)
	end
	if opts.projectile and cooldownReady(battle, unit, "A06") then
		M.extra(battle, unit, attacker, amount * M.value(unit, "A06") / 100)
		addCooldown(battle, unit, "A06", 5)
	end
end

function M.ignoreDodge(battle, unit, target, opts)
	local act = opts and opts.awakeningAction or unit and stateOf(unit).action
	return opts and opts.basicAttack and act and act.target == target and act.D08
end

function M.beforeDamage(battle, unit, target, amount, opts)
	if not battle._awakening or not unit or not opts or opts.awakeningDamage or opts.indirect or opts.itemDamage or opts.imprintDamage or opts.crossfireAttack then
		return amount
	end
	if opts.basicAttack then
		local act = opts.awakeningAction or stateOf(unit).action
		M.basicRelease(battle, unit)
		if act and act.target == target then
			act.bonusResolved = act.bonusResolved or M.basicBonus(battle, unit, target, act)
			return amount * (1 + act.bonusResolved)
		end
	elseif opts.battleSkillDamage or opts.skillDamage or opts.skillAttack then
		if opts.dot or opts.burn or opts.bleed or opts.poison then
			return amount
		end
		local cast = opts.awakeningCast or stateOf(unit).cast
		local bonus = 0
		if cast then
			if not cast.target then
				cast.target = target
			end
			if cast.target == target then
				bonus = bonus + M.value(unit, "M08")
			end
			if cast.target and cast.target ~= target then
				bonus = bonus + M.value(unit, "A14")
			end
			if cast.persistent then
				bonus = bonus + M.value(unit, "M09")
			end
		end
		if opts.cycloneFinal then
			bonus = bonus + M.value(unit, "S15")
		end
		return amount * (1 + bonus / 100)
	end
	return amount
end

function M.splitDamage(battle, unit, target, amount, opts)
	local act = opts and (opts.awakeningAction or unit and stateOf(unit).action)
	if not opts or not opts.basicAttack or not act or not act.paired or act.target ~= target or act.split then
		return amount
	end
	act.split = true
	local half = amount / 2
	local range = unit.distance or 35
	M.schedule(battle, 0.15, function()
		if isAlive(unit) and isAlive(target) and sameLaneOrRift(unit, target) and groundDistance(unit, target) <= M.basicRange(battle, unit, target, range, true) then
			battle._awakeningDamage(target, half, unit, nil, { resolvedDamage = true, noProcs = true, indirect = true, awakeningDamage = true })
		end
	end)
	return half
end

function M.afterDamage(battle, unit, target, amount, opts)
	if not battle._awakening or not unit or amount <= 0 or not opts or opts.awakeningDamage or opts.indirect or opts.itemDamage or opts.imprintDamage or opts.crossfireAttack then
		return
	end
	local state = stateOf(unit)
	stateOf(target).lastHurtSource = unit
	if opts.projectile then
		opts.projectile._awakeningHit = true
	end
	if opts.basicAttack then
		local act = opts.awakeningAction or state.action
		if not act or act.hits[target] then
			return
		end
		act.hits[target] = true
		if act.target ~= target then
			if M.identity(unit) == "W08" then
				M.multiHit(battle, unit, act)
			end
			return
		end
		if act.w17 then
			addCooldown(battle, unit, "W17", 4)
		end
		if act.d15 then
			teamCooldown(battle, target, "D15", 6, true)
		end
		if act.retargetId == "D09" then
			addCooldown(battle, unit, "D09", 8)
		end
		state.h01 = false
		state.charmHit = true
		state.sameHits = state.lastHitTarget == target and (state.sameHits or 0) + 1 or 1
		state.lastHitTarget = target
		state.lastHitAt = battleTime(battle)
		for _, id in ipairs({ "S05", "H08", "A13" }) do
			state.tokens[id] = nil
		end
		for _, id in ipairs({ "S13", "J03" }) do
			local token = activeToken(battle, unit, id)
			if token then
				M.extra(battle, unit, target, (unit.dmg or 0) * token.p / 100)
				state.tokens[id] = nil
			end
		end
		local rear = cooldownReady(battle, unit, "W03") and pickRearTarget(battle, unit, 60)
		if rear then
			grantToken(battle, rear, "W03", M.value(unit, "W03"), 2)
			addCooldown(battle, unit, "W03", 4)
		end
		if cooldownReady(battle, unit, "W11") then
			grantToken(battle, target, "W11", M.value(unit, "W11"), 3)
			addCooldown(battle, unit, "W11", 6)
		end
		if cooldownReady(battle, unit, "J02") then
			grantToken(battle, target, "J02", M.value(unit, "J02"), 3)
			addCooldown(battle, unit, "J02", 5)
		end
		if cooldownReady(battle, unit, "M12") and teamCooldown(battle, target, "M12", 6) then
			grantToken(battle, target, "M12", M.value(unit, "M12"), 3)
			addCooldown(battle, unit, "M12", 6)
			teamCooldown(battle, target, "M12", 6, true)
		end
		if cooldownReady(battle, unit, "A02") and groundDistance(unit, target) <= 60 and teamCooldown(battle, target, "A02", 4) and M.knock(battle, unit, target, 15) then
			addCooldown(battle, unit, "A02", M.value(unit, "A02"))
			teamCooldown(battle, target, "A02", 4, true)
		end
		if cooldownReady(battle, unit, "A07") and not meleeRange(target) and not isBoss(target) then
			grantToken(battle, target, "A07", M.value(unit, "A07"), 2)
			addCooldown(battle, unit, "A07", 6)
		end
		if M.has(unit, "J12") and isRosterUnit(currentTarget(target)) and currentTarget(target) ~= unit and teamCooldown(battle, target, "J12", 8) and M.stun(battle, target, M.value(unit, "J12")) then
			teamCooldown(battle, target, "J12", 8, true)
		end
		if cooldownReady(battle, unit, "H05") and (state.travel or 0) >= 30 then
			for _, enemy in ipairs(collectEnemies(battle, target, 35)) do
				if enemy ~= target and sameLaneOrRift(unit, enemy) then
					M.extra(battle, unit, enemy, (unit.dmg or 0) * M.value(unit, "H05") / 100)
					state.travel = 0
					addCooldown(battle, unit, "H05", 7)
					break
				end
			end
		end
		if isRosterUnit(unit) then
			for _, ally in ipairs(battle.allies or {}) do
				if ally ~= unit and isRosterUnit(ally) then
					if currentTarget(target) == ally and cooldownReady(battle, ally, "M03") and not activeToken(battle, ally, "M03") then
						grantToken(battle, ally, "M03", M.value(ally, "M03"), 3, target)
					end
					if symOf(ally) ~= symOf(unit) and currentTarget(ally) == target and cooldownReady(battle, ally, "M10") and not activeToken(battle, ally, "M10") then
						grantToken(battle, ally, "M10", M.value(ally, "M10"), 4, target)
					end
					if symOf(ally) ~= symOf(unit) and groundDistance(ally, unit) <= 70 and sameLaneOrRift(ally, unit) and cooldownReady(battle, ally, "J04") and canAct(ally) and isAlive(target) and groundDistance(ally, target) <= (ally.distance or 120) then
						addCooldown(battle, ally, "J04", 8)
						M.card(battle, ally, target, (ally.dmg or 0) * M.value(ally, "J04") / 100)
					end
				end
			end
		end
		if M.identity(unit) == "W08" then
			M.multiHit(battle, unit, act)
		end
	elseif (opts.battleSkillDamage or opts.skillDamage or opts.skillAttack) and not opts.dot and not opts.burn and not opts.bleed and not opts.poison then
		local cast = opts.awakeningCast or state.cast
		if not cast then
			return
		end
		cast.hits[target] = true
		cast.success = true
		if M.has(unit, "A13") then
			grantToken(battle, unit, "A13", M.value(unit, "A13"), 3, target)
		end
		if cooldownReady(battle, unit, "A11") and not meleeRange(target) and not isBoss(target) and not cast.intercept then
			cast.a11Hits = cast.a11Hits or {}
			cast.a11Hits[target] = true
			if not cast.a11Queued then
				cast.a11Queued = true
				M.schedule(battle, 0, function()
					local token = state.a11Pending and activeToken(battle, state.a11Pending, "A11")
					if token and token.target == unit or not cooldownReady(battle, unit, "A11") then
						return
					end
					local found = nil
					for _, enemy in ipairs(collectEnemies(battle, unit, math.huge)) do
						if cast.a11Hits[enemy] and not activeToken(battle, enemy, "A11") and teamCooldown(battle, enemy, "A11", 6) then
							found = enemy
							break
						end
					end
					if found then
						grantToken(battle, found, "A11", M.value(unit, "A11"), 3, unit)
						state.a11Pending = found
						cast.intercept = true
					end
				end)
			end
		end
		if cooldownReady(battle, unit, "A15") and opts.explosion then
			cast.radius = opts.explosionRadius or 30
			cast.explosion = { x = opts.impactX or target.x, y = opts.impactY or target.y, lane = target.lane }
			cast.lastExplosion = battleTime(battle)
			if not cast.explosionScheduled then
				cast.explosionScheduled = true
				M.schedule(battle, 0.4, function()
					M.explodeAgain(battle, unit, cast)
				end)
			end
		end
		if opts.finalPulse and cooldownReady(battle, unit, "M11") and not cast.finalPulse then
			cast.finalHits = cast.finalHits or {}
			cast.finalHits[target] = true
			if not cast.finalQueued then
				cast.finalQueued = true
				M.schedule(battle, 0, function()
					if not cooldownReady(battle, unit, "M11") then
						return
					end
					local found = nil
					for _, enemy in ipairs(collectEnemies(battle, unit, math.huge)) do
						if cast.finalHits[enemy] then
							found = enemy
							break
						end
					end
					if found then
						cast.finalPulse = true
						addCooldown(battle, unit, "M11", 8)
						M.extra(battle, unit, found, (unit.dmg or 0) * M.value(unit, "M11") / 100)
					end
				end)
			end
		end
		M.multiHit(battle, unit, cast)
	end
end

function M.multiHit(battle, unit, action)
	if not cooldownReady(battle, unit, "W14") or action.interrupted then
		return
	end
	local list = {}
	for hit in pairs(action.hits) do
		list[#list + 1] = hit
	end
	if #list < 2 then
		return
	end
	table.sort(list, function(a, b)
		return groundDistance(unit, a) < groundDistance(unit, b)
	end)
	for _, hit in ipairs(list) do
		local hitAction = stateOf(hit).action
		if isAlive(hit) and not isBoss(hit) and not isCasting(hit) and not hit.ccImmune and not hit.controlImmune and hitAction and not hitAction.released and teamCooldown(battle, hit, "W14", 6) then
			hit.shotPending = false
			hit.pendingTarget = nil
			hit._meleeHitDone = true
			hit._attackHitDone = true
			hit.coolTicks = hit.atkTicks or 60
			if hit.anim then
				hit.anim.name = "idle"
				hit.anim.t = 0
				hit.anim.frame = 1
			end
			for key, value in pairs(hit) do
				if type(key) == "string" and key:sub(1, 8) == "_pending" and key:sub(-3) == "Hit" and type(value) == "table" and value.awakeningAction == hitAction then
					hit[key] = nil
				end
			end
			hitAction.released = true
			action.interrupted = true
			teamCooldown(battle, hit, "W14", 6, true)
			addCooldown(battle, unit, "W14", M.value(unit, "W14"))
			break
		end
	end
end

function M.explodeAgain(battle, unit, cast)
	local delay = 0.4 - (battleTime(battle) - (cast.lastExplosion or 0))
	if delay > 0 then
		M.schedule(battle, delay, function()
			M.explodeAgain(battle, unit, cast)
		end)
		return
	end
	if not cooldownReady(battle, unit, "A15") or not cast.explosion then
		return
	end
	addCooldown(battle, unit, "A15", 8)
	if M.isV7(unit, battle) and cast.explosionAsset then
		battle.projectiles = battle.projectiles or {}
		battle.projectiles[#battle.projectiles + 1] = { life = 0.5, animFrames = 6, animT = 0.1, frame = 2, rot = 0, vy = 0, side = "ally", vx = 0, alive = true, kind = "projectile", awakeningDamage = true, visualOnly = true, asset = cast.explosionAsset, owner = unit, x = cast.explosion.x, y = cast.explosion.y, scale = cast.explosionScale or 1, hitTargets = {} }
	end
	local targets = collectEnemies(battle, cast.explosion, math.min(30, cast.radius or 30))
	for i = 1, math.min(2, #targets) do
		M.extra(battle, unit, targets[i], (unit.dmg or 0) * M.value(unit, "A15") / 100)
	end
end

function M.onHurt(battle, unit, attacker, amount, opts)
	if not battle._awakening or not attacker or attacker == unit or amount <= 0 then
		return
	end
	opts = opts or {}
	if opts.dot or opts.burn or opts.poison or opts.bleed or opts.selfDamage or opts.awakeningDamage or opts.indirect then
		return
	end
	local state = stateOf(unit)
	state.h01 = false
	state.lastHurtSource = attacker
	if cooldownReady(battle, unit, "W02") then
		grantToken(battle, unit, "W02", M.value(unit, "W02"), 4)
		addCooldown(battle, unit, "W02", 4)
	end
	if cooldownReady(battle, unit, "D06") and amount >= (state.startHP or unit.maxhp or 1) * 0.1 then
		grantToken(battle, unit, "D06", M.value(unit, "D06"), 2)
		addCooldown(battle, unit, "D06", 6)
	end
	if opts.basicAttack then
		if cooldownReady(battle, unit, "J01") and isAlive(attacker) and not isBoss(attacker) and not attacker.aspdImmune then
			grantToken(battle, attacker, "J01", M.value(unit, "J01"), 2)
			addCooldown(battle, unit, "J01", 6)
		end
		local act = opts.awakeningAction or stateOf(attacker).action
		if act and act.entry and not stateOf(attacker).s04Used and M.has(unit, "S04") and M.stun(battle, attacker, M.value(unit, "S04")) then
			stateOf(attacker).s04Used = true
		end
	end
	if isRosterUnit(unit) then
		for _, ally in ipairs(collectAllies(battle, unit, 60)) do
			if cooldownReady(battle, ally, "W18") then
				grantToken(battle, ally, "W18", M.value(ally, "W18"), 4)
				addCooldown(battle, ally, "W18", 5)
			end
		end
	end
	local owner = state.summonOwner
	if isAlive(owner) and M.has(owner, "M22") and not stateOf(owner).m22Used then
		stateOf(owner).m22Used = true
		M.shield(battle, owner, "M22", (owner.dmg or 0) * M.value(owner, "M22") / 100, 3, owner)
	end
end

function M.projectileContact(unit, opts)
	if unit and M.has(unit, "M05") and opts.basicAttack and opts.projectile and opts.projectile.pierce and not opts.projectile.bossSpecial and not opts.projectile.battleSkillDamage then
		if type(opts.projectile.pierce) == "table" then
			opts.projectile.pierce.additionalHits = 0
		end
		if not M.isV7(unit, unit._awakeningBattle) then
			opts.projectile.alive = false
		else
			M.deflect(unit._awakeningBattle, opts.projectile, unit)
		end
		opts.projectile._awakeningStopPierce = true
	end
end

function M.nativeBlock(battle, unit)
	if not battle or not battle._awakening then
		return
	end
	local state = stateOf(unit)
	if state.cast and not state.s13 and M.has(unit, "S13") then
		state.s13 = true
		grantToken(battle, unit, "S13", M.value(unit, "S13"), 4)
	end
end

local function isInterceptable(p)
	return p and p.alive ~= false and p.basicAttack and not p.visualOnly and not p._spearCycloneDeflect and not p.battleSkillDamage and not p.awakeningDamage and not p.anchoredLaser and p.kind ~= "laser" and not p.bossSpecial and not p.hit
end

function M.intercept(battle, unit, flag)
	if not battle._awakening or not canAct(unit) then
		return
	end
	local candidates = {}
	for _, p in ipairs(battle.projectiles or {}) do
		if p.side == "enemy" and isInterceptable(p) then
			local projTarget = p.targetOnly or p.target or p._awakeningTarget
			local id, cd, beneficiary = nil, nil, nil
			if flag and groundDistance(unit, p) <= 45 then
				if cooldownReady(battle, unit, "W01") and (projTarget == unit or isRosterUnit(projTarget) and not inFront(unit, projTarget)) then
					id = "W01"
					cd = M.value(unit, id)
				end
				if cooldownReady(battle, unit, "J06") and projTarget == unit then
					id = "J06"
					cd = M.value(unit, id)
				end
			end
			if cooldownReady(battle, unit, "S10") and isRosterUnit(projTarget) and projTarget ~= unit and meleeRange(projTarget) and sameLaneOrRift(unit, projTarget) and groundDistance(unit, projTarget) <= 55 and groundDistance(unit, p) <= 45 then
				id = "S10"
				cd = M.value(unit, id)
			end
			if cooldownReady(battle, unit, "D12") and projTarget == unit and currentTarget(currentTarget(unit)) == unit and p.owner ~= currentTarget(unit) and groundDistance(unit, p) <= 45 then
				id = "D12"
				cd = M.value(unit, id)
			end
			if M.has(unit, "M18") and isRosterUnit(projTarget) and projTarget ~= unit and sameLaneOrRift(unit, projTarget) and groundDistance(unit, projTarget) <= 70 and (projTarget.hp or 0) <= 0.5 * (projTarget.maxhp or 1) and groundDistance(projTarget, p) <= 35 and teamCooldown(battle, projTarget, "M18", M.value(unit, "M18")) then
				id = "M18"
				cd = M.value(unit, id)
				beneficiary = projTarget
			end
			if id then
				candidates[#candidates + 1] = { p = p, id = id, cd = cd, beneficiary = beneficiary, eta = groundDistance(p, projTarget or unit) / math.max(1, math.sqrt((p.vx or 0) ^ 2 + (p.vy or 0) ^ 2)) }
			end
		end
	end
	table.sort(candidates, function(a, b)
		if a.id == "M18" and b.id == "M18" then
			local fa = a.beneficiary.hp / a.beneficiary.maxhp
			local fb = b.beneficiary.hp / b.beneficiary.maxhp
			if fa ~= fb then
				return fa < fb
			end
		end
		return a.eta < b.eta
	end)
	for _, cand in ipairs(candidates) do
		if cand.p.alive ~= false and (cand.beneficiary and teamCooldown(battle, cand.beneficiary, cand.id, cand.cd) or not cand.beneficiary and cooldownReady(battle, unit, cand.id)) then
			cand.p.alive = false
			cand.p._awakeningRemoved = true
			if cand.beneficiary then
				teamCooldown(battle, cand.beneficiary, cand.id, cand.cd, true)
			else
				addCooldown(battle, unit, cand.id, cand.cd)
			end
		end
	end
end

function M.projectile(battle, proj, target)
	if not battle._awakening or not proj or proj._awakeningInitialized then
		return
	end
	proj._awakeningInitialized = true
	proj._awakeningTarget = target or proj.targetOnly or proj.target or currentTarget(proj.owner)
	if proj.basicAttack and proj.owner then
		proj.awakeningAction = proj.awakeningAction or stateOf(proj.owner).action
		M.basicRelease(battle, proj.owner)
		if proj.side ~= "enemy" and not proj.anchoredLaser and not proj.battleSkillDamage then
			local speed = 1 + M.value(proj.owner, "A03") / 100
			proj._awakeningSpeed = speed
			if proj.flightDur then
				proj.flightDur = proj.flightDur / speed
			end
			proj.vx = (proj.vx or 0) * speed
			proj.vy = (proj.vy or 0) * speed
			if proj.speedFinal then
				proj.speedFinal = proj.speedFinal * speed
			end
			if proj.speedStart then
				proj.speedStart = proj.speedStart * speed
			end
			if not proj.maxTravel then
				proj.maxTravel = math.sqrt((proj.vx or 0) ^ 2 + (proj.vy or 0) ^ 2) / speed * (proj.life or 2.5)
			end
			proj.startX = proj.startX or proj.x
			proj.startY = proj.startY or proj.y
		end
		local token = activeToken(battle, proj.owner, "A11")
		if proj.side == "enemy" and isInterceptable(proj) and token and cooldownReady(battle, token.target, "A11") and teamCooldown(battle, proj.owner, "A11", 6) then
			proj.alive = false
			stateOf(proj.owner).tokens.A11 = nil
			addCooldown(battle, token.target, "A11", token.p)
			teamCooldown(battle, proj.owner, "A11", 6, true)
		end
	end
	proj.awakeningCast = proj.awakeningCast or proj.owner and stateOf(proj.owner).cast
	if proj.awakeningCast and (proj.tricksterCharmProjectile or proj.ferretCourier) then
		proj.awakeningCast.pending = (proj.awakeningCast.pending or 0) + 1
	end
end

function M.projectileLost(battle, proj)
	if not proj or proj._awakeningLost or proj._awakeningRemoved or proj.awakeningDamage or not proj.owner then
		return
	end
	proj._awakeningLost = true
	if proj.awakeningCast and (proj.tricksterCharmProjectile or proj.ferretCourier) then
		local cast = proj.awakeningCast
		cast.pending = math.max(0, (cast.pending or 1) - 1)
		if cast.pending == 0 and not cast.success then
			M.failedSkill(battle, proj.owner, cast)
		end
		return
	end
	if not proj.basicAttack then
		return
	end
	if proj._awakeningHit or next(proj.hitTargets or {}) or isAlive(proj._awakeningTarget) then
		return
	end
	if cooldownReady(battle, proj.owner, "M07") then
		grantToken(battle, proj.owner, "M07", M.value(proj.owner, "M07"), 4)
		addCooldown(battle, proj.owner, "M07", 6)
	end
	if cooldownReady(battle, proj.owner, "J03") then
		grantToken(battle, proj.owner, "J03", M.value(proj.owner, "J03"), 4)
		addCooldown(battle, proj.owner, "J03", 6)
	end
end

function M.card(battle, unit, target, dmg)
	battle.projectiles = battle.projectiles or {}
	local proj = { life = 2.5, vx = 0, animT = 0, frame = 1, scale = 1, vy = 0, side = "ally", rot = 0, alive = true, kind = "arrow", awakeningDamage = true, awakeningCard = true, visualOnly = true, hitTargets = {}, asset = __slotGetJesterProjectileAsset and __slotGetJesterProjectileAsset(unit, false) or "JesterCard", owner = unit, x = unit.x, y = unit.y, _awakeningTarget = target, dmg = dmg }
	battle.projectiles[#battle.projectiles + 1] = proj
	return proj
end

function M.updateCard(battle, card, dt)
	local target = card._awakeningTarget
	if not isAlive(target) then
		card.alive = false
		return
	end
	local dx = (target.x or 0) - card.x
	local dy = (target.y or 0) - card.y
	local dist = math.sqrt(dx * dx + dy * dy)
	local step = 240 * dt
	if dist > step + 5 then
		card.x = card.x + dx / dist * step
		card.y = card.y + dy / dist * step
	else
		if not card.awakeningWeakness then
			M.extra(battle, card.owner, target, card.dmg)
		else
			grantToken(battle, target, "J11", card.awakeningWeakness, 3)
		end
		card.alive = false
	end
end

function M.speed(battle, unit, mult)
	if not battle._awakening then
		return 1
	end
	local state = stateOf(unit)
	local bonus = 0
	if state.h01 and not state.firstHit then
		bonus = M.value(unit, "H01")
	end
	local token = activeToken(battle, unit, "H06")
	if token then
		bonus = math.max(bonus, token.p)
	end
	local token2 = activeToken(battle, unit, "M20")
	if token2 and not state.firstBasic then
		bonus = math.max(bonus, token2.p)
	end
	for _, ally in ipairs(battle.allies or {}) do
		if isRosterUnit(ally) and stateOf(ally).moving and state.moving and M.has(ally, "H10") and pickFrontTarget(battle, ally, 60) == unit then
			bonus = math.max(bonus, M.value(ally, "H10"))
		end
	end
	local j10 = activeToken(battle, unit, "J10")
	local base = mult or require("src.game.combat").slow_effects.movementMultiplier(unit)
	return (1 + bonus / 100) * math.min(base, 1 - (j10 and j10.p or 0) / 100) / math.max(0.001, base)
end

function M.attackPeriod(battle, unit, period)
	return period
end

function M.attackSpeedMultiplier(battle, unit, mult)
	local token = battle._awakening and activeToken(battle, unit, "J01")
	return math.min(mult or 1, 1 - (token and token.p or 0) / 100)
end

function M.onDeath(battle, unit)
	if not battle._awakening or stateOf(unit).deathRecorded then
		return
	end
	local state = stateOf(unit)
	state.deathRecorded = true
	if state.summonOwner and (unit.hp or 0) <= 0 and M.has(state.summonOwner, "M19") and not unit._summonExpired then
		stateOf(state.summonOwner).summonDeath = { x = unit.x, y = unit.y, lane = unit.lane }
	end
end

function M.incomingOptions(battle, unit, opts)
	opts = opts or {}
	if not battle._awakening or not unit then
		return opts
	end
	if unit.side == "enemy" then
		require("src.game.combat").retaliation_sigil.observeEnemy(battle, unit)
	end
	local proj = opts.projectile
	if proj and (proj.splashRadius or proj.explosionRadius or proj.eyeWarlockDarkOrb or proj.asset == "ArcaneOrb") then
		opts.area_damage = true
	end
	if opts.damageOverTime or opts.directDamage == false then
		opts.dot = true
	end
	if (unit.side == "enemy" or not M.isV8Family(unit, battle)) and not opts.dot and not opts.burn and not opts.poison and not opts.bleed and not opts.reflected and opts.basicAttack == nil and not opts.skillBig and not opts.skillDamage and not opts.battleSkillDamage and not opts.skillAttack then
		opts.basicAttack = true
	end
	if opts.basicAttack then
		M.basicRelease(battle, unit)
	end
	opts.awakeningAction = opts.awakeningAction or proj and proj.awakeningAction or stateOf(unit).action
	opts.awakeningCast = opts.awakeningCast or proj and proj.awakeningCast or stateOf(unit).cast
	return opts
end

function M.statusApplied(unit, battle, field)
	battle = battle or unit and unit._awakeningBattle
	if not battle or not battle._awakening or not unit or not field then
		return
	end
	local kind = ({ chill = "slow", bindingT = "root", stunT = "stun", observerSlow = "slow", galeBowSlow = "slow", shackleArrowSlow = "slow", heavyKickSlow = "slow", silenceT = "silence", rootT = "root" })[field]
	if not kind then
		return
	end
	local value = unit[field]
	if type(value) == "number" then
		unit[field] = M.statusDuration(battle, unit, kind, value)
	elseif type(value) == "table" and value.dur then
		value.dur = M.statusDuration(battle, unit, kind, value.dur)
	end
end

function M.summon(battle, master, summoned)
	if not battle._awakening or not master or not summoned.isSummon or summoned.master ~= master then
		return
	end
	local identity = M.identity(master)
	if identity ~= "M04" and identity ~= "M06" then
		return
	end
	local state = stateOf(summoned)
	state.summonOwner = master
	state.lastBasic = battleTime(battle)
	summoned._awakeningBattle = battle
	state.budgetKey = tostring(master.uuid or master.rosterIndex) .. ":summon:1"
	if M.isV7(master, battle) then
		state.startHP = summoned.maxhp or summoned.hp or 1
		M.budget(battle, summoned)
	end
	local death = stateOf(master).summonDeath
	if death then
		if M.has(master, "M19") then
			local area = battle.area or {}
			local left = area.x or -math.huge
			local right = left + (area.w or math.huge)
			local top = battle.groundTopY or -math.huge
			local bottom = battle.groundBotY or math.huge
			local inside = sameLaneOrRift(master, death) and left <= death.x and death.x <= right and top <= death.y and death.y <= bottom
			for _, enemy in ipairs(battle.enemies or {}) do
				if collectAllies(enemy) and enemy.isCrystalGuardWall and ((enemy.x or 0) - summoned.x) * ((enemy.x or 0) - death.x) < 0 then
					inside = false
				end
			end
			if inside then
				summoned.x = death.x
				summoned.y = death.y
			end
			grantToken(battle, summoned, "M19", M.value(master, "M19"), 3)
		end
		stateOf(master).summonDeath = nil
	end
	if M.has(master, "M20") then
		grantToken(battle, summoned, "M20", M.value(master, "M20"), 3)
	end
end

function M.nativeHeal(battle, healer, target, amount, opts)
	if require("src.game.unit_abilities").dimensional_duel.separated(battle, healer, target) then
		return 0
	end
	amount = require("src.game.unit_abilities").spell_echo.scaleHeal(battle, healer, target, amount, opts)
	opts = opts or {}
	local scaled = math.max(0, amount or 0)
	if not battle._awakening then
		return require("src.game.combat").guardian_golem.heal(battle, target, scaled, nil, nil, healer)
	end
	if opts.root and M.has(healer, "D13") and collectAllies(battle, healer, M.isV7(healer, battle) and 45 or 70, function(candidate)
		return candidate.hp < candidate.maxhp
	end, true)[1] then
		local rate = M.value(healer, "D13") / 100
		scaled = scaled - M.heal(battle, target, 0.2 * scaled * rate, healer, "D13") / rate
	end
	local injured = opts.injured or 0
	if opts.multi and M.has(healer, "M15") then
		for _, ally in ipairs(opts.injured == nil and battle.allies or {}) do
			local inside = opts.contains and opts.contains(ally) or not opts.contains and ally ~= healer and sameLaneOrRift(healer, ally) and groundDistance(opts.origin or healer, ally) <= (opts.radius or healer.skill.range or 120)
			if isAlive(ally) and not ally.isDecoyDummy and not ally.isGuardianGolem and inside and (ally.hp or 0) < (ally.maxhp or 0) then
				injured = injured + 1
			end
		end
	end
	local healed = require("src.game.combat").guardian_golem.heal(battle, target, scaled, nil, nil, healer)
	if injured == 1 then
		M.heal(battle, target, scaled * M.value(healer, "M15") / 100, healer, "M15")
	end
	local overflow = math.max(0, scaled - healed - (opts.overflowUsed or 0))
	if overflow > 0 and M.has(healer, "M14") then
		opts.awakeningOverflow = opts.awakeningOverflow or {}
		local seen = opts.heal_event_id and opts.awakeningOverflow[opts.heal_event_id]
		local ally = collectAllies(battle, M.isV7(healer, battle) and healer or target, M.isV7(healer, battle) and 45 or 60, function(candidate)
			return candidate ~= healer and candidate ~= target and candidate.hp < candidate.maxhp
		end, true)[1]
		if ally and not seen then
			M.heal(battle, ally, overflow * M.value(healer, "M14") / 100, healer, "M14")
			if opts.heal_event_id then
				opts.awakeningOverflow[opts.heal_event_id] = true
			end
		end
	end
	return healed
end

function M.healTransfer(battle, unit, ring, target, amount)
	local state = stateOf(unit)
	if not state.cast or not M.has(unit, "M13") or state.transfer and state.transfer.ring ~= ring then
		return 0
	end
	if not state.transfer and isAlive(target) and not target._venomMawSwallowed and sameLaneOrRift(unit, target) and groundDistance(ring, target) <= 32 then
		return 0
	end
	if not state.transfer then
		local found = collectAllies(battle, ring, 60, function(candidate)
			return candidate ~= unit and candidate ~= target and candidate.hp < candidate.maxhp
		end, true)[1]
		if not found then
			return 0
		end
		state.transfer = { ring = ring, target = found }
		ring.awakeningTransferred = true
	end
	return M.heal(battle, state.transfer.target, amount * M.value(unit, "M13") / 100, unit, "M13")
end

function M.skillAim(battle, unit, aim, radius, spread, cap, filter, distFn, mode)
	if not aim or not M.has(unit, "M08") then
		return aim
	end
	local best = aim
	local bestCount = -1
	local bestDist = math.huge
	for _, enemy in ipairs(battle.enemies or {}) do
		if isAlive(enemy) and sameLaneOrRift(unit, enemy) and (not filter or filter(enemy, unit, battle)) and (distFn and distFn(unit, enemy) or groundDistance(unit, enemy) ^ 2) <= radius ^ 2 then
			local count = 0
			for _, other in ipairs(battle.enemies or {}) do
				if isAlive(other) and sameLaneOrRift(unit, other) and (not filter or filter(other, unit, battle)) then
					local within = groundDistance(enemy, other) <= spread
					if type(mode) == "function" then
						within = mode(enemy, other)
					elseif mode == "cone" then
						local dx1 = (enemy.x or 0) - (unit.x or 0)
						local dy1 = (enemy.y or 0) - (unit.y or 0)
						local dx2 = (other.x or 0) - (unit.x or 0)
						local dy2 = (other.y or 0) - (unit.y or 0)
						within = groundDistance(unit, other) <= spread and (dx1 * dx2 + dy1 * dy2) / math.max(0.001, groundDistance(unit, enemy) * groundDistance(unit, other)) >= math.cos(math.pi * 0.3)
					end
					if within then
						count = math.min(cap, count + 1)
					end
				end
			end
			local dist = groundDistance(unit, enemy)
			if bestCount < count or count == bestCount and dist < bestDist then
				best, bestCount, bestDist = enemy, count, dist
			end
		end
	end
	stateOf(unit).nextAim = best
	return best
end

function M.persistTarget(battle, unit, cast)
	if not cast or not M.has(unit, "M09") then
		return
	end
	if isAlive(cast.target) then
		cast._awakeningPoint = { x = cast.target.x, y = cast.target.y, lane = cast.target.lane }
	elseif cast._awakeningPoint then
		cast.target = cast._awakeningPoint
		cast.target.alive = true
		cast.target.hp = 1
		cast.target.maxhp = 1
		cast.target.awakeningPoint = true
		local ownerCast = stateOf(unit).cast
		if ownerCast then
			ownerCast.persistent = true
		end
	end
end

function M.burnStart(battle, unit, target, burn)
	if not battle or not battle._awakening or not M.has(unit, "W16") or not teamCooldown(battle, target, "W16", 4) then
		return
	end
	teamCooldown(battle, target, "W16", 4, true)
	burn._awakeningSkipFirst = true
	M.extra(battle, unit, target, (burn.damage or 0) * (1 + M.value(unit, "W16") / 100))
end

function M.bleedBurst(battle, unit, target)
	local cast = stateOf(unit).cast
	local bleed = target and target._bleed
	if not cast or cast.bleedBurst or not bleed or bleed.source ~= unit or not M.has(unit, "S14") then
		return
	end
	cast.bleedBurst = true
	local interval = bleed.tickInterval or 0.5
	local ticks = math.max(0, math.floor(((bleed.dur or 0) - (bleed.t or 0) - (bleed.nextTick or interval)) / interval + 1 + 1e-06))
	target._bleed = nil
	M.extra(battle, unit, target, (bleed.dmg or 0) * ticks * M.value(unit, "S14") / 100)
end

function M.nativeCost(unit, amount)
	return amount * (1 - M.value(unit, "H11") / 100)
end

function M.update(battle, dt)
	if not battle._awakening or battle.mode ~= "battle" or (battle.timeStopT or 0) > 0 or battle._judgementIntroLockActive then
		return
	end
	battle._awakening.time = battleTime(battle) + dt
	local queue = battle._awakening.queue
	for i = #queue, 1, -1 do
		if queue[i].at <= battleTime(battle) then
			table.remove(queue, i).run()
		end
	end
	for _, team in ipairs({ battle.allies or {}, battle.enemies or {} }) do
		for idx, unit in ipairs(team) do
			local state = stateOf(unit)
			unit._awakeningBattle = battle
			unit._awakeningSerial = unit._awakeningSerial or idx
			state.originalRange = state.originalRange or unit.distance
			if not isAlive(unit) then
				M.onDeath(battle, unit)
			else
				if unit.side == "enemy" then
					require("src.game.combat").retaliation_sigil.observeEnemy(battle, unit)
				end
				if unit.side == "enemy" then
					M.filterKnockback(battle, unit)
				end
				local dist = state.x and math.sqrt(((unit.x or 0) - state.x) ^ 2 + ((unit.y or 0) - state.y) ^ 2) or 0
				if state.knockOrigin and groundDistance(unit, state.knockOrigin) > 0.01 then
					M.onKnockback(battle, unit, state.knockOrigin.source)
					state.knockOrigin = nil
				end
				local mobile = dist > 0.01 and not unit._kb and not unit._posLerp and canAct(unit) and not unit._jump and not unit.lift
				state.moving = mobile and isAlive(currentTarget(unit)) and groundDistance(unit, currentTarget(unit)) <= groundDistance({ x = state.x, y = state.y }, currentTarget(unit)) + 0.001
				state.still = (state.still or 0) + (canAct(unit) and dt or 0)
				state.stillTravel = (state.stillTravel or 0) + dist
				if state.stillTravel >= 3 then
					state.still = 0
					state.stillTravel = 0
				end
				state.movement = state.movement or {}
				if state.moving then
					state.movement[#state.movement + 1] = { at = battleTime(battle), n = dist }
					state.approached = true
				end
				state.travel = 0
				for i = #state.movement, 1, -1 do
					local entry = state.movement[i]
					if battleTime(battle) - entry.at > 2 then
						table.remove(state.movement, i)
					else
						state.travel = state.travel + entry.n
					end
				end
				if unit.side == "enemy" and mobile then
					state.crossings = state.crossings or {}
					for _, ally in ipairs(battle.allies or {}) do
						if state.x and state.x >= (ally.x or 0) and (unit.x or 0) < (ally.x or 0) and sameLaneOrRift(unit, ally) then
							state.crossings[ally] = battleTime(battle)
						end
					end
				end
				state.x = unit.x
				state.y = unit.y
				if M.has(unit, "W10") and not state.w10 and (unit.hp or 0) <= 0.35 * (unit.maxhp or 1) and (not M.isV7(unit, battle) or canAct(unit)) then
					local near = collectAllies(battle, unit, M.isV7(unit, battle) and 40 or 70, nil, true)[1]
					if near and (M.shield(battle, near, "W10", (unit.dmg or 0) * M.value(unit, "W10") / 100, 3, unit) > 0 or not M.isV7(unit, battle)) then
						state.w10 = true
					end
				end
				local target = currentTarget(unit)
				if state.previousLiveTarget and not isAlive(state.previousLiveTarget) and target ~= state.previousLiveTarget and isAlive(target) then
					grantToken(battle, unit, "H06", M.value(unit, "H06"), 3, target)
				end
				if isAlive(target) then
					if not M.isV7(unit, battle) and state.distanceTarget == target and state.targetPoint and groundDistance(unit, target) > groundDistance(unit, state.targetPoint) + 0.1 and not target._posLerp and cooldownReady(battle, unit, "H08") then
						grantToken(battle, unit, "H08", M.value(unit, "H08"), 3, target)
						addCooldown(battle, unit, "H08", 5)
					end
					state.previousLiveTarget = target
					state.distanceTarget = target
					state.targetPoint = { x = target.x, y = target.y }
				end
				if not M.isV7(unit, battle) then
					for _, id in ipairs({ "H08", "S05", "A13" }) do
						local token = activeToken(battle, unit, id)
						if token and (token.target ~= target or not isAlive(target)) then
							state.tokens[id] = nil
						end
					end
				end
				for _, field in ipairs({ "_pendingArcaneCore", "_pendingArcaneOrb", "_pendingTwinBolt", "_pendingTripleShot", "_pendingPrecisionShot", "_pendingHeadshot" }) do
					M.trackSkill(battle, unit, unit[field])
				end
				if unit.skill then
					M.trackSkill(battle, unit, unit.skill.kegCast)
					M.trackSkill(battle, unit, unit.skill.flameCast)
				end
				for _, field in ipairs({ "_pendingWarriorHit", "_pendingDuelistHit", "_pendingSpearHit", "_pendingCavalryHit", "_pendingMagnusHit" }) do
					M.retarget(battle, unit, unit[field])
				end
				if unit.shotPending then
					local shot = { target = unit.pendingTarget }
					M.retarget(battle, unit, shot)
				end
				local defending = M.ownShield(unit) or unit._ironwallChallengeBlocking or (unit.guardianChallengeDR or 0) > 0 or unit.skill and (unit.skill.kind == "ShieldWall" or unit.skill.kind == "CounterStance" or unit.skill.kind == "HolyBarrier") and isCasting(unit)
				if state.defending and not defending and M.has(unit, "W13") then
					grantToken(battle, unit, "W13", M.value(unit, "W13"), 2)
				end
				state.defending = defending
				local cc = (unit.silenceT or 0) > 0 or (unit.freezeT or 0) > 0 or (unit._frostSpikeFreezeT or 0) > 0 or (unit._condemningSealT or 0) > 0
				if state.cc and not cc then
					if not M.isV7(unit, battle) then
						grantToken(battle, unit, "released", 1, 2)
					else
						M.sealReleased(battle, unit)
					end
				end
				state.cc = cc
				if not isCasting(unit) and state.wasCasting and state.cast then
					state.cast.finished = true
				end
				state.wasCasting = isCasting(unit)
				if state.cast and not isCasting(unit) and (state.cast.pending or 0) == 0 and not state.cast.success then
					M.failedSkill(battle, unit, state.cast)
				end
				M.intercept(battle, unit, false)
			end
		end
	end
	for _, proj in ipairs(battle.projectiles or {}) do
		if proj.awakeningCard then
			M.updateCard(battle, proj, dt)
		elseif proj.alive ~= false then
			M.projectile(battle, proj)
		end
	end
end

function M.victoryHit(battle, unit, target, opts, countOnly)
	if not M.has(unit, "H14") or isBoss(target) or not opts or not opts.basicAttack or opts.awakeningDamage or opts.indirect then
		return 0
	end
	local state = stateOf(unit)
	local action = opts.awakeningAction or state.action
	if not action or action.victoryCounted or action.target ~= target then
		return 0
	end
	action.victoryCounted = true
	state.wingHits = (state.wingHits or 0) + 1
	if countOnly then
		if state.wingHits >= M.value(unit, "H14") then
			state.wingHits = 0
		end
		return 0
	end
	if state.wingHits >= M.value(unit, "H14") then
		state.wingHits = 0
		return 1
	end
	return 0
end

function M.charm(battle, owner, target, active)
	if not battle or not battle._awakening then
		return
	end
	local state = stateOf(target)
	if active then
		state.charmOwner = owner
		state.charmHit = false
		target._awakeningBattle = battle
		if stateOf(owner).cast then
			stateOf(owner).cast.success = true
		end
	else
		if isAlive(target) and state.charmOwner and M.has(state.charmOwner, "J10") then
			grantToken(battle, target, "J10", M.value(state.charmOwner, "J10"), 2)
		end
		state.charmOwner = nil
	end
end

function M.failedSkill(battle, unit, cast)
	if not cast or not cast.targets or #cast.targets == 0 or isCasting(unit) or (cast.pending or 0) > 0 then
		return
	end
	for _, target in ipairs(cast.targets) do
		if isAlive(target) then
			return
		end
	end
	if not cast.refunded and not cast.success and cooldownReady(battle, unit, "J08") and M.cooldownCredit(battle, unit, (unit.skill.cd or 0) * M.value(unit, "J08") / 100) > 0 then
		addCooldown(battle, unit, "J08", 8)
		cast.refunded = true
	end
end

function M.nativeTargets(battle, targets)
	local cast = battle._awakening and battle._awakening.cast
	if not cast or cast.targets then
		return
	end
	cast.targets = {}
	for _, target in ipairs(targets or {}) do
		cast.targets[#cast.targets + 1] = target
	end
end

function M.charmFallback(battle, unit, filter, extra)
	if not M.has(unit, "J11") then
		return false
	end
	local target = collectEnemies(battle, unit, math.huge)[1]
	if not target or filter and not filter(target, unit, battle) then
		return false
	end
	M.card(battle, unit, target, 0).awakeningWeakness = M.value(unit, "J11")
	unit.skill.cdT = 0
	unit.skill.ready = false
	return true
end

function M.courier(battle, proj)
	local owner = proj.owner
	if not owner or not proj.ferretCourier then
		return
	end
	proj.ferretMoveSpeed = (proj.ferretMoveSpeed or 84) * (1 + M.value(owner, "J13") / 100)
	if M.has(owner, "J14") and not stateOf(owner).deliveryUsed then
		stateOf(owner).deliveryUsed = true
		local delivered = {}
		for _, target in ipairs(proj.ferretCourierTargets or {}) do
			delivered[target] = true
		end
		for _, ally in ipairs(collectAllies(battle, owner, math.huge, function(candidate)
			return symOf(candidate) ~= "J" and not delivered[candidate] and candidate.skill and (candidate.skill.cd or 0) > 0 and candidate.skill.kind ~= "VictorySignal" and require("src.game.unit_abilities").ferret_courier.isValidTarget(owner, candidate)
		end)) do
			proj._awakeningOriginalDeliveries = proj.ferretMaxDeliveries or 2
			proj.ferretCourierTargets[#proj.ferretCourierTargets + 1] = ally
			proj.ferretMaxDeliveries = proj._awakeningOriginalDeliveries + 1
			proj._awakeningDelivery = ally
			break
		end
	end
end

function M.deliver(battle, proj, target, reduceFn)
	local ok, extra
	if proj._awakeningDelivery == target then
		extra = M.cooldownCredit(battle, target, M.value(proj.owner, "J14"))
		ok = extra > 0
	else
		ok, extra = reduceFn(target, proj.ferretCooldownReduction or 2)
	end
	if ok and proj.awakeningCast then
		proj.awakeningCast.success = true
	end
	return ok, extra
end

function M.sandboxSpawn(battle, id)
	if not battle.sandboxMode or battle.mode == "battle" then
		return false
	end
	local def = M.data.units[id]
	if not def then
		return false
	end
	local grade = def.grade or (id:sub(1, 1) == "J" and "special" or ({ W91 = "prism", S01 = "normal", W90 = "prism", S02 = "normal", W01 = "normal", S03 = "advanced", S04 = "advanced", D03 = "advanced", D02 = "normal", D01 = "normal", M04 = "advanced", A04 = "advanced", A03 = "advanced", A02 = "normal", A01 = "normal", M02 = "normal", M01 = "normal", M03 = "advanced", D04 = "advanced", H04 = "advanced", H03 = "advanced", H02 = "normal", H01 = "normal", W08 = "legendary", W07 = "legendary", W06 = "rare", W05 = "rare", W04 = "advanced", W03 = "advanced", W02 = "normal" })[id] or "rare")
	local subclass = def.key or ({ J01 = "Illusionist", W03 = "엘프기사", J02 = "Ringmaster", A01 = "MiniArcherMan03", S01 = "MiniSpearMan03" })[id] or def.name
	battle:spawn(def.sym == "J" and "Joker" or def.sym, 1, {
		needsClassSelect = false,
		rankOverride = 3,
		grade = grade,
		sandboxJokerRankOverride = def.sym == "J",
		subclass = subclass,
		subclassName = def.name,
		subclassKey = subclass
	})
	local meta = battle.rosterSpawnMeta and battle.rosterSpawnMeta[#battle.rosterSpawnMeta]
	if meta then
		meta.awakeningSandboxLevel = battle._awakeningSandboxLevel or 30
	end
	return true
end

function M.sandboxLevel(battle, level)
	if not battle.sandboxMode or battle.mode == "battle" then
		return
	end
	battle._awakeningSandboxLevel = level
	for _, unit in ipairs(battle.rosterUnits or {}) do
		if M.identity(unit) and (unit.rank or 1) >= 3 then
			__slotSetAwakeningLevel(unit, level)
		end
	end
end

local PENDING_HITS = { "_pendingGoblinHit", "_pendingOrcHit", "_pendingHowlHit", "_pendingDuelistHit", "_pendingSpearHit", "_pendingWarriorHit", "_pendingJesterPrankHit", "_pendingCavalryHit", "_pendingSummonHit", "_pendingBerserkHit", "_pendingFirebreatherHit", "_pendingPantherHit", "_pendingColossusHit", "_pendingBoarHit", "_pendingMagnusHit", "_pendingFireSpiritHit", "_pendingEnemyBasicHit" }
M.PENDING_HITS = PENDING_HITS

function M.scanActions(battle)
	if not battle._awakening then
		return
	end
	for _, team in ipairs({ battle.allies or {}, battle.enemies or {} }) do
		for _, unit in ipairs(team) do
			if isAlive(unit) then
				for i = 1, #PENDING_HITS do
					local hit = unit[PENDING_HITS[i]]
					if type(hit) == "table" and hit.target and not hit.awakeningScanned then
						hit.awakeningScanned = true
						if not hit.skillDamage and not hit.skillBig and (hit.basicAttack or unit.side == "enemy") then
							if not stateOf(unit).action or stateOf(unit).action.released then
								M.basicStart(battle, unit, hit.target)
							end
							hit.awakeningAction = stateOf(unit).action
						end
					end
				end
			end
		end
	end
end

function M.observeTarget(battle, unit, target)
	if battle._awakening and unit then
		stateOf(unit).target = target
	end
end

function M.enemySkillBegin(battle, unit)
	if not battle._awakening or not unit then
		return
	end
	local state = stateOf(unit)
	if state.cast and state.cast.enemyActiveSeen and not state.cast.finished and isCasting(unit) then
		return
	end
	state.cast = { at = battleTime(battle), hits = {}, target = currentTarget(unit), enemyActiveSeen = isCasting(unit) }
	local token = activeToken(battle, unit, "M12")
	if token then
		state.cast.M12 = token.p
		state.tokens.M12 = nil
	end
end

function M.filterKnockback(battle, unit)
	if not battle._awakening then
		return false
	end
	local state = stateOf(unit)
	local kb = unit._kb
	if not kb or state.knock == kb or kb.waveHop or kb.awakening then
		return false
	end
	state.knock = kb
	if M.blockKnockback(battle, unit, state.lastHurtSource) then
		unit._kb = nil
		return true
	end
	state.knockOrigin = { x = unit.x, y = unit.y, source = kb.source or state.lastHurtSource }
	return false
end

function M.skillMetric(unit, target, radius, flag)
	if not M.has(unit, "D14") or (not flag and not isCasting(unit)) or not target then
		return radius
	end
	local dx = ((target.x or 0) - (unit.x or 0)) * (unit._attackFacing or unit.facing or 1)
	if dx <= 0 then
		return radius
	end
	local value = M.value(unit, "D14")
	local excess = math.max(0, math.abs(dx) - value)
	return math.max(0, radius - dx * dx + excess * excess)
end

function M.ownShield(unit)
	for _, shield in ipairs(unit._guardianOathShields or {}) do
		if shield.owner == unit and (shield.t or 0) > 0 and (shield.hp or 0) > 0 then
			return true
		end
	end
	return false
end

function M.trackSkill(battle, unit, action)
	if not battle or not battle._awakening or not action then
		return
	end
	local cast = stateOf(unit).cast
	if cast and (action.target or action.target1) and not action.awakeningCast then
		action.awakeningCast = cast
		cast.target = action.target or action.target1
	end
	M.persistTarget(battle, unit, action)
end

function M.healRingEvent(battle, healer, rings)
	local event = { multi = true, injured = 0 }
	event.contains = function(candidate)
		if candidate == healer then
			return false
		end
		for _, ring in ipairs(rings or {}) do
			if not ring.awakeningTransferred and sameLaneOrRift(healer, candidate) and groundDistance(ring, candidate) <= 32 then
				return true
			end
		end
		return false
	end
	for _, ally in ipairs(battle.allies or {}) do
		if isAlive(ally) and not ally.isDecoyDummy and not ally.isGuardianGolem and ally.hp < ally.maxhp and event.contains(ally) then
			event.injured = event.injured + 1
		end
	end
	rings.awakeningHealEvent = event
end

function M.healRings(battle, healer, target, amount, ring)
	if not ring.awakeningHealEvent then
		M.healRingEvent(battle, healer, ring)
	end
	return M.nativeHeal(battle, healer, target, amount, ring.awakeningHealEvent)
end

function M.extendedGroundContact(proj, target, contactFn)
	if contactFn(proj, target) then
		return true
	end
	local forward = proj.awakeningForward or 0
	if forward <= 0 or not proj._damageSource or ((target.x or 0) - (proj._damageSource.x or 0)) * (proj.facing or 1) <= 0 then
		return false
	end
	local copy = {}
	for key, value in pairs(proj) do
		copy[key] = value
	end
	for i = 1, math.ceil(forward) do
		copy.x = proj.x + math.min(i, forward) * (proj.facing or 1)
		if contactFn(copy, target) then
			return true
		end
	end
	return false
end

function M.basicContact(battle, unit, target, range)
	if not isAlive(target) or not sameLaneOrRift(unit, target) then
		return false
	end
	if battle._awakeningValid and not battle._awakeningValid(target, unit, battle) then
		return false
	end
	if battle._awakeningMeleeContact and canAct(unit) then
		return battle._awakeningMeleeContact(unit, target, M.rangeBonus(battle, unit, target, true))
	end
	local reach = M.basicRange(battle, unit, target, range or (unit.distance or 50) + 1, true)
	return (battle._awakeningMetric and battle._awakeningMetric(unit, target) or groundDistance(unit, target) ^ 2) <= reach * reach
end

function M.rangeBonus(battle, unit, target, wide)
	if M.isModern(unit, battle) and M.has(unit, "W15") and battle._awakeningMeleeContact then
		return 0
	end
	return math.max(0, M.basicRange(battle, unit, target, unit.distance or 50, wide) - (unit.distance or 50))
end

function M.bindingAim(battle, unit, aim, distFn, radius)
	local rx = math.min(24, math.max(18, math.floor((radius or 32) * 0.46 + 0.5)))
	local ry = math.max(6, math.floor(rx * 0.34 + 0.5))
	return M.skillAim(battle, unit, aim, unit.skill.range or unit.distance or 120, rx, unit.skill.maxTargets or 3, battle._awakeningValid, distFn, function(a, b)
		local x1 = a.x
		local y1 = a.y
		local x2 = b.x
		local y2 = b.y
		if battle.entityGroundPoint then
			x1, y1 = battle:entityGroundPoint(a, radius)
			x2, y2 = battle:entityGroundPoint(b, radius)
		end
		return ((x1 - x2) / rx) ^ 2 + ((y1 - y2) / ry) ^ 2 <= 1
	end)
end

function M.waveAim(battle, unit, aim, filter, distFn)
	local range = (unit.distance or 140) + 1
	local size = battle.ui and battle.ui.battle and battle.ui.battle.allySize32 or 32
	local asset = battle.assets and battle.assets.projectiles and battle.assets.projectiles.TripleTide
	local maxH = 0
	for _, bound in pairs(asset and asset.bounds or {}) do
		maxH = math.max(maxH, (bound.h or 0) * size / 32)
	end
	maxH = math.max(1, maxH * 0.5) + 5.5 * size / 32
	return M.skillAim(battle, unit, aim, range, range + 32, 3, filter, distFn, function(a, b)
		local dx1 = a.x - unit.x
		local dy1 = a.y - unit.y
		local len = math.max(0.001, math.sqrt(dx1 * dx1 + dy1 * dy1))
		local dx2 = b.x - unit.x
		local dy2 = b.y - unit.y
		local along = (dx2 * dx1 + dy2 * dy1) / len
		return along >= 0 and along <= range + 32 and math.abs(dx2 * dy1 - dy2 * dx1) / len <= maxH
	end)
end

do
local impl = {}
for key, fn in pairs(M) do
	if type(fn) == "function" then
		impl[key] = fn
	end
end

M.valuesV7 = {}
for id in pairs(M.data.catalogs[7].candidates) do
	M.valuesV7[id] = M.values[id]
end
for id, override in pairs({
W02 = { 10, 15, 20, 23, 25 },
W03 = { 4, 6, 8, 9, 10 },
W04 = { 6, 9, 12, 14, 16 },
W06 = { 8, 12, 16, 18, 20 },
W09 = { 20, 30, 40, 45, 50 },
W12 = { 8, 12, 16, 18, 20 },
W14 = { 0.3, 0.4, 0.5, 0.55, 0.6 },
W15 = { 10, 15, 20, 23, 25 },
W17 = { 20, 30, 40, 45, 50 },
W18 = { 12, 18, 24, 27, 30 },
A01 = { 6, 9, 12, 14, 16 },
A04 = { 6, 9, 12, 14, 16 },
A05 = { 5, 8, 10, 12, 14 },
A09 = { 12, 18, 24, 27, 30 },
A13 = { 20, 30, 40, 45, 50 },
A14 = { 6, 9, 12, 14, 16 },
S01 = { 6, 9, 12, 14, 16 },
S03 = { 6, 9, 12, 14, 16 },
S05 = { 15, 20, 25, 28, 30 },
S06 = { 10, 15, 20, 23, 25 },
S07 = { 8, 12, 16, 18, 20 },
S11 = { 15, 25, 35, 40, 45 },
S12 = { 20, 30, 40, 45, 50 },
S14 = { 50, 65, 80, 90, 100 },
M03 = { 6, 9, 12, 14, 16 },
M05 = { 4, 6, 8, 9, 10 },
M06 = { 3, 5, 7, 8, 9 },
M08 = { 3, 4, 5, 6, 7 },
M10 = { 8, 12, 16, 18, 20 },
M11 = { 15, 20, 25, 30, 35 },
M22 = { 6, 9, 12, 14, 16 },
M23 = { 6, 9, 12, 14, 16 },
H04 = { 8, 12, 16, 18, 20 },
H07 = { 6, 9, 12, 14, 16 },
H08 = { 8, 12, 16, 18, 20 },
H12 = { 0.4, 0.6, 0.8, 1, 1.2 },
H13 = { 16, 14, 12, 10, 9 },
H15 = { 4, 6, 8, 9, 10 },
D01 = { 2, 3, 4, 5, 6 },
D02 = { 12, 18, 24, 27, 30 },
D03 = { 6, 9, 12, 14, 16 },
D04 = { 6, 9, 12, 14, 16 },
D05 = { 5, 8, 10, 12, 14 },
D10 = { 5, 7, 10, 12, 14 },
D11 = { 4, 6, 8, 9, 10 },
D12 = { 18, 16, 14, 13, 12 },
D14 = { 4, 6, 8, 10, 12 },
D15 = { 8, 12, 16, 18, 20 },
J08 = { 16, 14, 12, 11, 10 },
J09 = { 12, 18, 24, 27, 30 },
J11 = { 6, 9, 12, 14, 16 },
J12 = { 0.2, 0.3, 0.4, 0.45, 0.5 },
}) do
	M.valuesV7[id] = override
end

local function isDirectDamage(opts)
	return opts and not opts.awakeningDamage and not opts.indirect and not opts.itemDamage and not opts.imprintDamage and not opts.crossfireAttack and not opts.dot and not opts.burn and not opts.bleed and not opts.poison and not opts.selfDamage and not opts.execution and not opts.fixedDamage
end

local function isSkillDamage(opts)
	return opts and (opts.battleSkillDamage or opts.skillDamage or opts.skillAttack or opts.skillBig)
end

local function originalMelee(unit)
	if not unit then
		return false
	end
	local state = stateOf(unit)
	if state.originalMelee == nil then
		state.originalMelee = unit.isRanged ~= true and unit.role ~= "archer" and 100 > (unit.distance or 0)
	end
	return state.originalMelee
end

local function isVulnerable(unit)
	return canAct(unit) and not unit.invuln and (unit._invulnT or 0) <= 0 and not unit._amplifyShieldProtected
end

local function grantIfReady(battle, unit, id, duration, cooldown, target)
	if cooldownReady(battle, unit, id) and not activeToken(battle, unit, id) then
		grantToken(battle, unit, id, M.value(unit, id), duration, target)
		addCooldown(battle, unit, id, cooldown)
	end
end

function M.groundPoint(unit, battle)
	battle = battle or unit._awakeningBattle
	if M.isModern(unit, battle) and battle and battle.entityGroundPoint and unit.side and (unit.hp ~= nil or unit.rosterIndex) then
		return battle:entityGroundPoint(unit, battle.ui and battle.ui.battle and battle.ui.battle.allySize32 or 32)
	end
	return impl.groundPoint(unit)
end

function M.basicStart(battle, unit, target)
	if not M.isV7(unit, battle) then
		return impl.basicStart(battle, unit, target)
	end
	if not battle._awakening or not unit or unit._crossfireAttackMotion then
		return
	end
	local state = stateOf(unit)
	state.serial = (state.serial or 0) + 1
	state.target = target
	state.lastBasic = battleTime(battle)
	state.firstBasic = true
	state.action = { bonus = 0, id = state.serial, target = target, at = battleTime(battle), hits = {} }
	local action = state.action
	for _, id in ipairs({ "W02", "W18", "M10" }) do
		local token = activeToken(battle, unit, id)
		if token then
			action.bonus = action.bonus + token.p
			state.tokens[id] = nil
		end
	end
	local d08 = activeToken(battle, unit, "D08")
	if d08 and d08.target == target then
		action.D08 = d08.p
	end
	state.tokens.D08 = nil
	local front = collectAllies(battle, unit, 45, originalMelee)[1]
	action.paired = front and currentTarget(front) == target
	if state.lastHitTarget and state.lastHitTarget ~= target then
		state.sameHits = 0
		state.lastHitTarget = nil
	end
	action.focus = state.lastHitTarget == target and math.min(3, state.sameHits or 0) or 0
	if state.charmOwner and not state.charmHit then
		action.charmBonus = M.value(state.charmOwner, "J09")
		state.charmHit = true
	end
	for _, id in ipairs({ "W11", "J02" }) do
		local token = activeToken(battle, unit, id)
		if token then
			action.weaken = math.max(action.weaken or 0, token.p)
			state.tokens[id] = nil
		end
	end
	if state.confusedTarget == target then
		action.confused = true
		state.confusedTarget = nil
	end
end

function M.basicRelease(battle, unit)
	if not M.isV7(unit, battle) then
		return impl.basicRelease(battle, unit)
	end
	if not battle._awakening or not unit then
		return
	end
	local action = stateOf(unit).action
	if not action or action.released then
		return
	end
	action.released = true
	action.alone = not collectAllies(battle, unit, 40)[1]
	M.intercept(battle, unit, true)
end

function M.basicBonus(battle, unit, target, action)
	if not M.isV7(unit, battle) then
		return impl.basicBonus(battle, unit, target, action)
	end
	if not unit or not target then
		return 0
	end
	action = action or {}
	local total = (action.bonus or 0) + (action.charmBonus or 0)
	local dist = groundDistance(unit, target)
	local function add(id, cond)
		if cond then
			total = total + M.value(unit, id)
		end
	end
	local near = collectEnemies(battle, unit, 40)
	local hpFrac = (target.hp or 0) / math.max(1, target.maxhp or 1)
	add("W04", #near >= 2)
	add("W05", #near == 1 and near[1] == target and action.target == target)
	add("W12", hpFrac <= 0.3)
	add("A01", dist >= 100)
	add("A05", action.alone)
	add("A09", isCasting(target))
	add("D02", isCasting(target))
	for _, ally in ipairs(collectAllies(battle, unit, math.huge)) do
		if currentTarget(ally) == target then
			add("A04", true)
			break
		end
	end
	add("S01", dist > 45)
	add("S03", pickFrontTarget(battle, unit, 45))
	add("S07", hpFrac >= 0.7)
	local alone = true
	for _, enemy in ipairs(collectEnemies(battle, target, 40)) do
		if enemy ~= target then
			alone = false
			break
		end
	end
	add("D03", alone)
	add("D05", currentTarget(target) == unit)
	add("H04", not originalMelee(target))
	add("H07", collectAllies(battle, unit, 40)[1])
	add("H08", stateOf(target).moving)
	if action.target == target then
		total = total + (action.focus or 0) * M.value(unit, "D01")
		if action.D08 and not action.d08Hit then
			total = total + action.D08
		end
	end
	local best = 0
	for _, ally in ipairs(battle.allies or {}) do
		if canAct(ally) and meleeRange(ally) and M.has(ally, "M06") and collectAllies(battle, ally, 45, function(candidate)
			return symOf(ally) ~= symOf(candidate) and originalMelee(candidate)
		end)[1] == unit then
			best = math.max(best, M.value(ally, "M06"))
		end
	end
	local token = activeToken(battle, unit, "M22")
	if token and token.target == target and isAlive(stateOf(unit).summonOwner) then
		total = total + token.p
	end
	return math.min(60, total + best) / 100
end

function M.basicRange(battle, unit, target, range, wide)
	if not M.isV7(unit, battle) then
		return impl.basicRange(battle, unit, target, range, wide)
	end
	if not battle._awakening or not unit then
		return range
	end
	local state = stateOf(unit)
	local bonus = range * M.value(unit, "W15") / 100
	if (state.still or 0) >= 3 then
		bonus = math.max(bonus, M.value(unit, "A08"))
	end
	if (M.value(unit, "J05") > 0 or M.value(unit, "S09") > 0) and collectEnemies(battle, unit, 45) then
		bonus = math.max(bonus, M.value(unit, "J05"), M.value(unit, "S09"))
	end
	local a07 = activeToken(battle, unit, "A07")
	if a07 then
		range = math.min(range, math.max(55, (state.originalRange or range) - a07.p))
	end
	return range + bonus
end

function M.beforeDamage(battle, unit, target, amount, opts)
	if not M.isV7(unit, battle) then
		return impl.beforeDamage(battle, unit, target, amount, opts)
	end
	if not battle._awakening or not unit or not isDirectDamage(opts) then
		return amount
	end
	if opts.basicAttack then
		M.basicRelease(battle, unit)
		local action = opts.awakeningAction or stateOf(unit).action
		if action and action.confused then
			return amount
		end
		return amount * (1 + M.basicBonus(battle, unit, target, action))
	elseif isSkillDamage(opts) then
		local bonus = M.value(unit, "M08")
		if M.has(unit, "A14") then
			bonus = bonus + M.value(unit, "A14")
		end
		if opts.cycloneFinal then
			bonus = bonus + M.value(unit, "S15")
		end
		return amount * (1 + bonus / 100)
	end
	return amount
end

function M.splitDamage(battle, unit, target, amount, opts)
	if M.isV7(unit, battle) then
		return amount
	end
	return impl.splitDamage(battle, unit, target, amount, opts)
end

function M.damageReduction(battle, defender, attacker, opts)
	if not M.isV7(defender, battle) then
		return impl.damageReduction(battle, defender, attacker, opts)
	end
	opts = opts or {}
	if attacker == defender or opts.awakeningDamage or opts.selfDamage or opts.execution or opts.fixedDamage or opts.indirect then
		return 1
	end
	local reductions = {}
	local function add(id, value)
		reductions[id] = math.max(reductions[id] or 0, value or M.value(defender, id))
	end
	local dot = opts.dot or opts.burn or opts.poison or opts.bleed
	local area = opts.area_damage or opts.aoe or opts.areaDamage or opts.explosion
	local basic = opts.basicAttack == true
	local state = stateOf(defender)
	if dot then
		if opts.burn or opts.poison or opts.bleed or opts.dotKind == "burn" or opts.dotKind == "poison" or opts.dotKind == "bleed" then
			add("J07")
			for _, ally in ipairs(battle.allies or {}) do
				if canAct(ally) and M.has(ally, "M16") and collectAllies(battle, ally, 40, function(candidate)
					return candidate.hp < candidate.maxhp
				end, true)[1] == defender then
					add("M16", M.value(ally, "M16"))
				end
			end
		end
	elseif attacker and (basic or isSkillDamage(opts)) then
		if basic then
			if not originalMelee(attacker) and pickFrontTarget(battle, defender, 45) then
				add("M02")
			end
			if originalMelee(attacker) and pickRearTarget(battle, defender, 45) then
				add("D11")
			end
			local token = activeToken(battle, defender, "M19")
			if token then
				add("M19", token.p)
			end
			for _, ally in ipairs(battle.allies or {}) do
				if isAlive(ally) and stateOf(ally).summonOwner == defender and sameLaneOrRift(defender, ally) and groundDistance(ally, defender) <= 45 then
					add("M24")
					break
				end
			end
			local act = opts.awakeningAction or stateOf(attacker).action
			if act then
				add("nextBasic", act.weaken or 0)
			end
			local proj = opts.projectile
			if proj and not area and not proj.bossSpecial and not proj.battleSkillDamage and not proj.anchoredLaser and proj.kind ~= "laser" then
				add("M05")
			end
		else
			local cast = opts.awakeningCast or stateOf(attacker).cast
			if cast then
				add("M12", cast.M12 or 0)
			end
		end
		local j11 = activeToken(battle, attacker, "J11")
		if j11 and not opts.percentHPDamage then
			add("J11", j11.p)
		end
		if pickRearTarget(battle, defender, 45) then
			add("H03")
		end
		if area then
			if not collectAllies(battle, defender, 40)[1] then
				add("A12")
			end
			if #collectEnemies(battle, defender, 40) == 1 then
				add("D10")
			end
		end
		for _, id in ipairs({ "W13", "D06" }) do
			local token = activeToken(battle, defender, id)
			if token then
				add(id, token.p)
			end
		end
		if isAlive(state.summonOwner) and #collectEnemies(battle, defender, 40) >= 2 then
			add("M23", M.value(state.summonOwner, "M23"))
		end
		for _, ally in ipairs(battle.allies or {}) do
			if canAct(ally) and meleeRange(ally) then
				if M.has(ally, "W03") and pickRearTarget(battle, ally, 45) == defender then
					add("W03", M.value(ally, "W03"))
				end
				if basic and originalMelee(attacker) and M.has(ally, "S08") and pickRearTarget(battle, ally, 45) == defender then
					add("S08", M.value(ally, "S08"))
				end
				if not basic and M.has(ally, "M03") and collectAllies(battle, ally, 45)[1] == defender then
					add("M03", M.value(ally, "M03"))
				end
				if M.has(ally, "J15") and not state.firstBasic and state.moving and collectAllies(battle, ally, 45, function(candidate)
					return symOf(candidate) ~= symOf(ally) and not stateOf(candidate).firstBasic and stateOf(candidate).moving
				end)[1] == defender then
					add("J15", M.value(ally, "J15"))
				end
				if M.has(ally, "H15") and not originalMelee(attacker) then
					local first = collectAllies(battle, ally, 40, originalMelee)[1]
					if first and (ally == defender or first == defender) then
						add("H15", M.value(ally, "H15"))
					end
				end
				if area and M.has(ally, "M17") then
					local src = basic and (opts.awakeningAction or stateOf(attacker).action) or opts.awakeningCast or stateOf(attacker).cast
					local key = "M17:" .. tostring(ally)
					local cache = src and src[key]
					if not cache then
						cache = collectAllies(battle, ally, 40, function(candidate)
							return candidate.hp < candidate.maxhp
						end, true)
						if src then
							src[key] = cache
						end
					end
					if #cache >= 2 and (cache[1] == defender or cache[2] == defender) and groundDistance(ally, defender) <= 40 then
						add("M17", M.value(ally, "M17"))
					end
				end
			end
		end
	end
	local result = 1
	for _, value in pairs(reductions) do
		result = result * (1 - value / 100)
	end
	return math.max(0.6, result)
end

function M.control(battle, unit, id, duration, teamDuration)
	if (unit.stunT or 0) > 0 or not teamCooldown(battle, unit, "control", 6) or not teamCooldown(battle, unit, id, teamDuration) then
		return false
	end
	if not impl.stun(battle, unit, duration) then
		return false
	end
	teamCooldown(battle, unit, "control", 6, true)
	teamCooldown(battle, unit, id, teamDuration, true)
	return true
end

function M.multiHit(battle, unit, action)
	if not M.isV7(unit, battle) then
		return impl.multiHit(battle, unit, action)
	end
	if not cooldownReady(battle, unit, "W14") or action.interrupted then
		return
	end
	local list = {}
	for hit in pairs(action.hits) do
		list[#list + 1] = hit
	end
	if #list < 2 then
		return
	end
	table.sort(list, function(a, b)
		if groundDistance(unit, a) ~= groundDistance(unit, b) then
			return groundDistance(unit, a) < groundDistance(unit, b)
		end
		return tostring(a.uuid or a._awakeningSerial) < tostring(b.uuid or b._awakeningSerial)
	end)
	for _, hit in ipairs(list) do
		if M.control(battle, hit, "W14", M.value(unit, "W14"), 6) then
			action.interrupted = true
			addCooldown(battle, unit, "W14", 12)
			break
		end
	end
end

function M.finishBasic(battle, unit, action)
	if action.finished then
		return
	end
	action.finished = true
	if M.identity(unit) == "W08" and stateOf(unit).action == action and unit._pendingMagnusHit then
		action.finished = nil
		M.schedule(battle, 0.01, function()
			M.finishBasic(battle, unit, action)
		end)
		return
	end
	if not isAlive(unit) or not action.hits[action.target] then
		return
	end
	local target = action.target
	if M.has(unit, "S06") then
		for _, enemy in ipairs(collectEnemies(battle, target, math.sqrt(1450))) do
			local dx = ((enemy.x or 0) - (target.x or 0)) * sideSign(unit)
			if not action.hits[enemy] and dx > 0 and dx <= 35 and math.abs((enemy.y or 0) - (target.y or 0)) <= 15 then
				action.extra = enemy
				M.extra(battle, unit, enemy, (unit.dmg or 0) * M.value(unit, "S06") / 100)
				break
			end
		end
	end
	if cooldownReady(battle, unit, "S12") then
		for _, enemy in ipairs(collectEnemies(battle, unit, math.huge)) do
			local dx = ((enemy.x or 0) - (unit.x or 0)) * sideSign(unit)
			if enemy ~= action.extra and not action.hits[enemy] and dx / math.max(0.001, groundDistance(unit, enemy)) < math.cos(math.pi / 6) and M.basicContact(battle, unit, enemy) then
				M.extra(battle, unit, enemy, (unit.dmg or 0) * M.value(unit, "S12") / 100)
				addCooldown(battle, unit, "S12", 8)
				break
			end
		end
	end
end

function M.afterDamage(battle, unit, target, amount, opts)
	if not M.isV7(unit, battle) then
		return impl.afterDamage(battle, unit, target, amount, opts)
	end
	if not battle._awakening or not unit or amount <= 0 or not isDirectDamage(opts) then
		return
	end
	local state = stateOf(unit)
	stateOf(target).lastHurtSource = unit
	if opts.projectile then
		opts.projectile._awakeningHit = true
	end
	if opts.basicAttack then
		local action = opts.awakeningAction or state.action
		if not action or action.confused then
			return
		end
		local firstHit = not action.hits[target]
		action.hits[target] = true
		if firstHit and M.identity(unit) == "W08" then
			M.multiHit(battle, unit, action)
		end
		if not action.finishQueued then
			action.finishQueued = true
			M.schedule(battle, 0, function()
				M.finishBasic(battle, unit, action)
			end)
		end
		if firstHit and isRosterUnit(unit) then
			for _, ally in ipairs(collectAllies(battle, unit, 45, function(candidate)
				return symOf(candidate) ~= symOf(unit) and canAct(candidate)
			end)) do
				grantIfReady(battle, ally, "M10", 4, 6)
				if cooldownReady(battle, ally, "J04") and M.basicContact(battle, ally, target) then
					addCooldown(battle, ally, "J04", 8)
					M.card(battle, ally, target, (ally.dmg or 0) * M.value(ally, "J04") / 100)
				end
			end
		end
		if not firstHit or action.target ~= target then
			return
		end
		state.h01 = false
		state.sameHits = state.lastHitTarget == target and math.min(3, (state.sameHits or 0) + 1) or 1
		state.lastHitTarget = target
		state.lastHitAt = battleTime(battle)
		action.d08Hit = true
		local s13 = activeToken(battle, unit, "S13")
		if s13 then
			state.tokens.S13 = nil
			M.extra(battle, unit, target, (unit.dmg or 0) * s13.p / 100)
		end
		if M.has(unit, "D04") and action.paired then
			local dmg = (unit.dmg or 0) * M.value(unit, "D04") / 100
			M.schedule(battle, 0.15, function()
				if isAlive(target) and M.basicContact(battle, unit, target) then
					M.extra(battle, unit, target, dmg)
				end
			end)
		end
		if cooldownReady(battle, unit, "W11") then
			grantToken(battle, target, "W11", M.value(unit, "W11"), 3)
			addCooldown(battle, unit, "W11", 6)
		end
		if cooldownReady(battle, unit, "J02") then
			grantToken(battle, target, "J02", M.value(unit, "J02"), 3)
			addCooldown(battle, unit, "J02", 5)
		end
		if cooldownReady(battle, unit, "M12") and teamCooldown(battle, target, "M12", 6) then
			grantToken(battle, target, "M12", M.value(unit, "M12"), 3)
			addCooldown(battle, unit, "M12", 6)
			teamCooldown(battle, target, "M12", 6, true)
		end
		if cooldownReady(battle, unit, "A02") and groundDistance(unit, target) <= 45 and teamCooldown(battle, target, "A02", 4) and M.knock(battle, unit, target, 15) then
			addCooldown(battle, unit, "A02", M.value(unit, "A02"))
			teamCooldown(battle, target, "A02", 4, true)
		end
		if cooldownReady(battle, unit, "A07") and not originalMelee(target) and not isBoss(target) then
			grantToken(battle, target, "A07", M.value(unit, "A07"), 2)
			addCooldown(battle, unit, "A07", 6)
		end
		if cooldownReady(battle, unit, "J12") and M.control(battle, target, "J12", M.value(unit, "J12"), 8) then
			addCooldown(battle, unit, "J12", 10)
		end
		if cooldownReady(battle, unit, "J08") and isAlive(target) and not isBoss(target) and teamCooldown(battle, target, "J08", 12) and not activeToken(battle, target, "J08") then
			grantToken(battle, target, "J08", 1, 3, unit)
			addCooldown(battle, unit, "J08", M.value(unit, "J08"))
			teamCooldown(battle, target, "J08", 12, true)
		end
		if cooldownReady(battle, unit, "H05") and (state.travel or 0) >= 30 then
			for _, enemy in ipairs(collectEnemies(battle, target, 35)) do
				if enemy ~= target and sameLaneOrRift(unit, enemy) then
					M.extra(battle, unit, enemy, (unit.dmg or 0) * M.value(unit, "H05") / 100)
					state.travel = 0
					addCooldown(battle, unit, "H05", 7)
					break
				end
			end
		end
	end
	if isSkillDamage(opts) then
		local cast = opts.awakeningCast or state.cast
		if not cast then
			return
		end
		cast.hits[target] = true
		cast.success = true
		if cooldownReady(battle, unit, "A13") and not cast.followup and isAlive(target) and sameLaneOrRift(unit, target) and not target.invuln and (target._invulnT or 0) <= 0 and (battle._awakeningMetric and battle._awakeningMetric(unit, target) or groundDistance(unit, target) ^ 2) <= (unit.skill and unit.skill.range or unit.distance or 120) ^ 2 then
			cast.followup = true
			addCooldown(battle, unit, "A13", 8)
			local card = M.card(battle, unit, target, (unit.dmg or 0) * M.value(unit, "A13") / 100)
			card.asset = opts.projectile and opts.projectile.asset or unit.projectile or "Arrow"
			card.awakeningFollowup = true
		end
		if cooldownReady(battle, unit, "A15") and opts.explosion then
			cast.radius = opts.explosionRadius or 30
			cast.explosion = { x = opts.impactX or target.x, y = opts.impactY or target.y, lane = target.lane }
			cast.lastExplosion = battleTime(battle)
			cast.explosionAsset = opts.projectile and opts.projectile.asset
			cast.explosionScale = opts.projectile and opts.projectile.scale
			if not cast.explosionScheduled then
				cast.explosionScheduled = true
				M.schedule(battle, 0.4, function()
					M.explodeAgain(battle, unit, cast)
				end)
			end
		end
		M.multiHit(battle, unit, cast)
	end
end

function M.onHurt(battle, unit, attacker, amount, opts)
	if not M.isV7(unit, battle) then
		return impl.onHurt(battle, unit, attacker, amount, opts)
	end
	if not battle._awakening or not attacker or attacker == unit or amount <= 0 or not isDirectDamage(opts) or attacker.side == unit.side then
		return
	end
	local state = stateOf(unit)
	state.h01 = false
	state.lastHurtSource = attacker
	if canAct(unit) then
		grantIfReady(battle, unit, "W02", 4, 4)
		if cooldownReady(battle, unit, "D06") and amount >= (state.startHP or unit.maxhp or 1) * 0.1 then
			grantToken(battle, unit, "D06", M.value(unit, "D06"), 2)
			addCooldown(battle, unit, "D06", 6)
		end
		if cooldownReady(battle, unit, "W09") and groundDistance(unit, attacker) <= 45 and M.basicContact(battle, unit, attacker) and teamCooldown(battle, attacker, "W09", 3) then
			addCooldown(battle, unit, "W09", 6)
			teamCooldown(battle, attacker, "W09", 3, true)
			M.extra(battle, unit, attacker, (unit.dmg or 0) * M.value(unit, "W09") / 100)
		end
		if opts.basicAttack then
			if cooldownReady(battle, unit, "J01") and isAlive(attacker) and not isBoss(attacker) and not attacker.aspdImmune then
				grantToken(battle, attacker, "J01", M.value(unit, "J01"), 2)
				addCooldown(battle, unit, "J01", 6)
			end
			if M.has(unit, "S04") and originalMelee(attacker) and not stateOf(attacker).s04Used and M.basicContact(battle, unit, attacker) and M.control(battle, attacker, "S04", M.value(unit, "S04"), 6) then
				stateOf(attacker).s04Used = true
			end
		end
		if cooldownReady(battle, unit, "M22") and isAlive(attacker) then
			local list = {}
			for _, ally in ipairs(battle.allies or {}) do
				if isAlive(ally) and stateOf(ally).summonOwner == unit and sameLaneOrRift(unit, ally) then
					list[#list + 1] = ally
				end
			end
			table.sort(list, function(a, b)
				return groundDistance(unit, a) < groundDistance(unit, b)
			end)
			if list[1] and not activeToken(battle, list[1], "M22") then
				grantToken(battle, list[1], "M22", M.value(unit, "M22"), 3, attacker)
				addCooldown(battle, unit, "M22", 6)
			end
		end
	end
	if unit.rosterIndex and not unit.isSummon and not unit.isShadowMinion and not unit.isDecoyDummy and not unit.isWoodenWatchtower and not unit._tricksterCharm then
		for _, ally in ipairs(collectAllies(battle, unit, 45, canAct)) do
			grantIfReady(battle, ally, "W18", 4, 5)
		end
	end
end

function M.intercept(battle, unit, flag, deflectMode)
	if not M.isV7(unit, battle) then
		return impl.intercept(battle, unit, flag)
	end
	if not battle._awakening or not canAct(unit) then
		return
	end
	local candidates = {}
	for index, proj in ipairs(battle.projectiles or {}) do
		if proj.side == "enemy" and isInterceptable(proj) and sameLaneOrRift(unit, proj) then
			local projTarget = proj.targetOnly or proj.target or proj._awakeningTarget
			local function consider(id, ok, beneficiary)
				local cd = M.value(unit, id)
				if ok and M.has(unit, id) and (beneficiary and teamCooldown(battle, beneficiary, id, cd) or not beneficiary and cooldownReady(battle, unit, id)) then
					candidates[#candidates + 1] = { p = proj, id = id, cd = cd, beneficiary = beneficiary, index = index, eta = groundDistance(proj, projTarget or unit) / math.max(1, math.sqrt((proj.vx or 0) ^ 2 + (proj.vy or 0) ^ 2)) }
				end
			end
			consider("W01", flag and groundDistance(unit, proj) <= 40 and (projTarget == unit or isRosterUnit(projTarget) and ((projTarget.x or 0) - (unit.x or 0)) * sideSign(unit) < 0))
			consider("J06", flag and projTarget == unit and groundDistance(unit, proj) <= 45)
			consider("A11", deflectMode and groundDistance(unit, proj) <= 40)
			consider("S10", isRosterUnit(projTarget) and projTarget ~= unit and originalMelee(projTarget) and sameLaneOrRift(unit, projTarget) and groundDistance(unit, projTarget) <= 45 and groundDistance(unit, proj) <= 45)
			consider("D12", projTarget == unit and groundDistance(unit, proj) <= 35)
			consider("M18", isRosterUnit(projTarget) and projTarget ~= unit and sameLaneOrRift(unit, projTarget) and groundDistance(unit, projTarget) <= 40 and projTarget.hp <= 0.5 * projTarget.maxhp and groundDistance(projTarget, proj) <= 35, projTarget)
		end
	end
	table.sort(candidates, function(a, b)
		if a.id == "M18" and b.id == "M18" then
			local fa = a.beneficiary.hp / a.beneficiary.maxhp
			local fb = b.beneficiary.hp / b.beneficiary.maxhp
			if fa ~= fb then
				return fa < fb
			end
		end
		if a.eta ~= b.eta then
			return a.eta < b.eta
		end
		return a.index < b.index
	end)
	local deflected = false
	for _, cand in ipairs(candidates) do
		if cand.p.alive ~= false then
			local special = cand.id == "W01" or cand.id == "J06" or cand.id == "A11"
			if not special or not deflected then
				if special then
					deflected = true
				end
				cand.p._awakeningBlocks = cand.p._awakeningBlocks or {}
				local block = cand.p._awakeningBlocks[unit]
				if special or not block or block.expires < battleTime(battle) then
					cand.p._awakeningBlocks[unit] = { owner = unit, target = cand.p.targetOnly or cand.p.target or cand.p._awakeningTarget, id = cand.id, cd = cand.cd, beneficiary = cand.beneficiary, expires = battleTime(battle) + (special and 0.85 or 0.12) }
				end
			end
		end
	end
end

function M.deflect(battle, proj, target)
	if not proj or proj._awakeningDeflect then
		return false
	end
	local vx = proj.vx or 0
	local vy = proj.vy or 0
	local speed = math.sqrt(vx * vx + vy * vy)
	local dir = vx ~= 0 and (vx > 0 and -1 or 1) or (proj.x or 0) >= (target.x or 0) and 1 or -1
	proj.vx = dir * math.max(115, math.min(210, speed * 0.72))
	proj.vy = -math.max(90, math.min(155, speed * 0.4))
	proj._spearCycloneDeflect = { dur = 0.48, t = 0, spin = dir * 12, alpha = proj.alpha or 1 }
	proj._awakeningDeflect = true
	proj._awakeningRemoved = true
	proj.visualOnly = true
	proj.basicAttack = false
	proj.didDamage = true
	proj.pierce = nil
	proj.holdSpawnPosition = nil
	proj.anchoredLaser = nil
	proj.opaqueBottomAnchor = nil
	proj.renderAboveOwner = true
	proj.life = math.max(proj.life or 0, 0.55)
	proj._awakeningBlocks = nil
	return true
end

function M.resolveInterception(battle, proj, target)
	if not proj or not target or not isInterceptable(proj) or proj.side ~= "enemy" then
		return false
	end
	local best = nil
	for _, block in pairs(proj._awakeningBlocks or {}) do
		local owner = block.owner
		if block.target == target and canAct(owner) and sameLaneOrRift(owner, target) and block.expires >= battleTime(battle) and (block.beneficiary and teamCooldown(battle, block.beneficiary, block.id, block.cd) or not block.beneficiary and cooldownReady(battle, owner, block.id)) and (not best or block.expires < best.expires) then
			best = block
		end
	end
	if not best then
		return false
	end
	if best.beneficiary then
		teamCooldown(battle, best.beneficiary, best.id, best.cd, true)
	else
		addCooldown(battle, best.owner, best.id, best.cd)
	end
	return M.deflect(battle, proj, target)
end

function M.projectile(battle, proj, target)
	local fresh = proj and not proj._awakeningInitialized
	impl.projectile(battle, proj, target)
	if fresh and proj and proj.basicAttack and proj.awakeningAction and proj.awakeningAction.confused then
		proj.side = "ally"
		proj.awakeningConfused = true
		proj.targetOnly = proj.awakeningAction.target
	end
	if target and proj.owner and M.isV7(proj.owner, battle) and proj.battleSkillDamage and M.has(proj.owner, "A11") then
		local cast = proj.awakeningCast
		if not cast or not cast.a11Released then
			if cast then
				cast.a11Released = true
			end
			M.intercept(battle, proj.owner, false, true)
		end
	end
end

function M.statusDuration(battle, unit, kind, duration, source)
	if not M.isModern(unit, battle) then
		return impl.statusDuration(battle, unit, kind, duration, source)
	end
	if not battle or not battle._awakening or source and source.side == unit.side then
		return duration
	end
	local notV10 = not M.isV10(unit, battle)
	local reduction = (kind == "stun" or kind == "silence") and M.value(unit, "M01") or (kind == "slow" or kind == "root") and notV10 and M.value(unit, "H09") or 0
	for _, ally in ipairs(battle.allies or {}) do
		if canAct(ally) and isRosterUnit(ally) and symOf(ally) ~= symOf(unit) then
			local id = kind == "stun" and "J16" or (kind == "slow" or kind == "root") and notV10 and "M04" or nil
			if id and M.has(ally, id) and collectAllies(battle, ally, 45, function(candidate)
				return symOf(candidate) ~= symOf(ally)
			end)[1] == unit then
				reduction = math.max(reduction, M.value(ally, id))
			end
		end
	end
	return duration * (1 - reduction / 100)
end

function M.onDodge(battle, unit, attacker, amount, opts)
	if not M.isV7(unit, battle) then
		return impl.onDodge(battle, unit, attacker, amount, opts)
	end
	local action = opts and (opts.awakeningAction or unit and stateOf(unit).action)
	if not isDirectDamage(opts) or not opts.basicAttack or not action or action.target ~= attacker then
		return
	end
	if M.has(unit, "D08") then
		grantToken(battle, unit, "D08", M.value(unit, "D08"), 4, attacker)
	end
	if opts.projectile and cooldownReady(battle, unit, "A06") then
		M.extra(battle, unit, attacker, amount * M.value(unit, "A06") / 100)
		addCooldown(battle, unit, "A06", 5)
	end
end

function M.ignoreDodge(battle, unit, target, opts)
	if not M.isV7(unit, battle) then
		return impl.ignoreDodge(battle, unit, target, opts)
	end
	local action = opts and (opts.awakeningAction or unit and stateOf(unit).action)
	return isDirectDamage(opts) and opts.basicAttack and action and action.target == target and action.D08 and not action.d08Hit
end

function M.speed(battle, unit, mult)
	if not M.isV7(unit, battle) then
		return impl.speed(battle, unit, mult)
	end
	if not battle._awakening then
		return 1
	end
	local state = stateOf(unit)
	local bonus = 0
	if state.h01 and state.moving then
		bonus = M.value(unit, "H01")
	end
	local m20 = activeToken(battle, unit, "M20")
	if m20 and not state.firstBasic then
		bonus = math.max(bonus, m20.p)
	end
	for _, ally in ipairs(battle.allies or {}) do
		local front = isRosterUnit(ally) and canAct(ally) and stateOf(ally).moving and state.moving and M.has(ally, "H10") and pickFrontTarget(battle, ally, 45)
		if front and stateOf(front).moving and (ally == unit or front == unit) then
			bonus = math.max(bonus, M.value(ally, "H10"))
		end
	end
	local j10 = 0
	for _, id in ipairs({ "J10", "S05" }) do
		local token = activeToken(battle, unit, id)
		if token then
			j10 = math.max(j10, token.p)
		end
	end
	local base = mult or require("src.game.combat").slow_effects.movementMultiplier(unit)
	return (1 + bonus / 100) * math.min(base, 1 - j10 / 100) / math.max(0.001, base)
end

function M.attackSpeedMultiplier(battle, unit, mult)
	if not M.isV7(unit, battle) then
		return impl.attackSpeedMultiplier(battle, unit, mult)
	end
	local reduction = 0
	for _, id in ipairs({ "J01", "D15" }) do
		local token = battle._awakening and activeToken(battle, unit, id)
		if token then
			reduction = math.max(reduction, token.p)
		end
	end
	return math.min(mult or 1, 1 - reduction / 100)
end

function M.onKnockback(battle, target, attacker)
	if not M.isV7(target, battle) then
		return impl.onKnockback(battle, target, attacker)
	end
	if not battle._awakening or not attacker or attacker.side == target.side then
		return
	end
	if cooldownReady(battle, attacker, "S05") and canAct(attacker) then
		local astate = stateOf(attacker)
		astate.knocked = astate.knocked or {}
		astate.knocked[target] = true
		if not astate.knockQueued then
			astate.knockQueued = true
			M.schedule(battle, 0, function()
				astate.knockQueued = nil
				local list = {}
				for unit in pairs(astate.knocked) do
					list[#list + 1] = unit
				end
				astate.knocked = {}
				table.sort(list, function(a, b)
					return groundDistance(attacker, a) < groundDistance(attacker, b)
				end)
				for _, unit in ipairs(list) do
					if isAlive(unit) and not isBoss(unit) and not unit.slowImmune and teamCooldown(battle, unit, "S05", 6) and cooldownReady(battle, attacker, "S05") then
						grantToken(battle, unit, "S05", M.value(attacker, "S05"), 2)
						teamCooldown(battle, unit, "S05", 6, true)
						addCooldown(battle, attacker, "S05", 6)
						break
					end
				end
			end)
		end
	end
	if canAct(target) and cooldownReady(battle, target, "H13") and groundDistance(target, attacker) <= 45 and M.basicContact(battle, target, attacker) and teamCooldown(battle, attacker, "H13", 3) and M.knock(battle, target, attacker, 15) then
		addCooldown(battle, target, "H13", M.value(target, "H13"))
		teamCooldown(battle, attacker, "H13", 3, true)
	end
end

function M.failedSkill(battle, unit, cast)
	if not M.isV7(unit, battle) then
		return impl.failedSkill(battle, unit, cast)
	end
end

function M.bleedBurst(battle, unit, target)
	if not M.isV7(unit, battle) then
		return impl.bleedBurst(battle, unit, target)
	end
	local cast = stateOf(unit).cast
	local bleed = target and target._bleed
	if not cast or cast.bleedBurst or not bleed or bleed.source ~= unit or not M.has(unit, "S14") then
		return
	end
	cast.bleedBurst = true
	local interval = bleed.tickInterval or 0.5
	local ticks = math.max(0, math.floor(((bleed.dur or 0) - (bleed.t or 0) - (bleed.nextTick or interval)) / interval + 1 + 1e-06))
	local rate = M.value(unit, "S14") / 100
	local amount = (bleed.dmg or 0) * ticks * rate
	bleed.dmg = (bleed.dmg or 0) * (1 - rate)
	M.extra(battle, unit, target, amount)
end

function M.numericShields(battle, unit)
	local out = {}
	local seen = {}
	local function add(pool, key)
		if pool and not seen[pool] and (pool[key] or 0) > 0 then
			out[#out + 1] = { pool = pool, key = key }
			seen[pool] = true
		end
	end
	for _, field in ipairs({ "_sturdyShield", "_solitaryOathShield", "_escapeCloakShield", "_holyBarrierShield", "_brokenShield", "_chaliceShield" }) do
		local shield = unit[field]
		if shield and (shield.t or 0) > 0 then
			add(shield, "hp")
		end
	end
	if (unit._factionShieldHP or 0) > 0 then
		add(unit, "_factionShieldHP")
	end
	for _, shield in ipairs(unit._guardianOathShields or {}) do
		if (shield.t or 0) > 0 then
			add(shield, "hp")
		end
	end
	for _, shield in pairs(stateOf(unit).shields or {}) do
		if shield.expires >= battleTime(battle) then
			add(shield, "amount")
		end
	end
	return out
end

function M.shieldCapacity(battle, unit)
	local total = 0
	for _, entry in ipairs(M.numericShields(battle, unit)) do
		total = total + entry.pool[entry.key]
	end
	return total
end

function M.consumeShields(battle, unit, amount, bonusPct)
	local entries = M.numericShields(battle, unit)
	local capped = math.min(amount, M.shieldCapacity(battle, unit))
	local total = capped * (1 + (bonusPct or 0) / 100)
	for _, entry in ipairs(entries) do
		local taken = math.min(total, entry.pool[entry.key])
		entry.pool[entry.key] = entry.pool[entry.key] - taken
		total = total - taken
	end
	if capped > 0 then
		unit._factionShieldHitT = 0.35
	end
	return amount - capped
end

function M.enemyShields(battle, attacker, target, amount, opts)
	if not M.isModern(attacker, battle) then
		return amount
	end
	local bonus = not M.isV10(attacker, battle) and isDirectDamage(opts) and opts.basicAttack and M.value(attacker, "W17") + M.value(attacker, "S11") or 0
	return M.consumeShields(battle, target, amount, bonus)
end

function M.transferDamage(battle, attacker, target, amount, opts)
	if not M.isModern(attacker, battle) or not isDirectDamage(opts) or not target or target.side ~= "enemy" or not opts.basicAttack and not isSkillDamage(opts) or amount <= 0 then
		return amount
	end
	local list = {}
	for _, ally in ipairs(battle.allies or {}) do
		if meleeRange(ally) and isVulnerable(ally) and M.has(ally, "W06") and pickFrontTarget(battle, ally, 45) == attacker then
			list[#list + 1] = ally
		end
	end
	table.sort(list, function(a, b)
		if M.stage(a) ~= M.stage(b) then
			return M.stage(b) < M.stage(a)
		end
		if groundDistance(attacker, a) ~= groundDistance(attacker, b) then
			return groundDistance(attacker, a) < groundDistance(attacker, b)
		end
		return tostring(a.uuid or a.rosterIndex) < tostring(b.uuid or b.rosterIndex)
	end)
	local tank = list[1]
	if not tank then
		return amount
	end
	local transfer = math.min(amount * M.value(tank, "W06") / 100, M.shieldCapacity(battle, tank) + math.max(0, tank.hp or 0))
	local hpDamage = M.consumeShields(battle, tank, transfer)
	tank.hp = (tank.hp or 0) - hpDamage
	tank._factionShieldLastHP = tank.hp
	require("src.game.unit_abilities").guardian_oath.recordHP(tank)
	if hpDamage > 0 then
		tank.hpbarShowT = 2
		tank.damagePopups = tank.damagePopups or {}
		tank.damagePopups[#tank.damagePopups + 1] = { transfer = true, t = 0, dur = 0.7, amt = hpDamage }
		if tank.hp <= 0 and battle._awakeningDeath then
			battle._awakeningDeath(tank)
		end
	end
	return amount - transfer
end

function M.coreExpired(battle, proj)
	local owner = proj.owner
	if not owner or not M.isV7(owner, battle) or not isAlive(owner) or not cooldownReady(battle, owner, "M11") or proj.awakeningExpired then
		return
	end
	proj.awakeningExpired = true
	local point = { x = (proj.x or 0) + 16, y = (proj.y or 0) + 6, lane = owner.lane, _awakeningBattle = battle }
	local targets = collectEnemies(battle, point, 35)
	if #targets == 0 then
		return
	end
	addCooldown(battle, owner, "M11", 8)
	for i = 1, math.min(2, #targets) do
		M.extra(battle, owner, targets[i], (owner.dmg or 0) * M.value(owner, "M11") / 100)
	end
end

function M.healTransfer(battle, unit, ring, target, amount)
	if not M.isModern(unit, battle) then
		return impl.healTransfer(battle, unit, ring, target, amount)
	end
	local cast = stateOf(unit).cast
	local transfer = cast and cast.transfer
	if transfer and transfer.ring == ring and isAlive(transfer.target) and sameLaneOrRift(unit, transfer.target) then
		return M.heal(battle, transfer.target, amount * M.value(unit, "M13") / 100, unit, "M13")
	end
	return 0
end

function M.healRelayTick(battle, unit, ring, patient, projectiles)
	if not M.isModern(unit, battle) or not M.has(unit, "M13") or not isAlive(patient) or patient.hp < patient.maxhp then
		return
	end
	local skill = unit.skill
	local cast = stateOf(unit).cast
	local v8 = M.isV8Family(unit, battle)
	if not cast or v8 and ring.awakeningTransferred or not v8 and cast.transfer or not skill or (skill.activeT or 0) >= (skill.dur or 3) then
		return
	end
	local found = collectAllies(battle, unit, 45, function(candidate)
		if candidate == patient or candidate.maxhp <= candidate.hp then
			return false
		end
		for _, proj in ipairs(projectiles or {}) do
			if proj ~= ring and (proj.awakeningTarget == candidate or proj.awakeningRecipient == candidate or proj.awakeningTransfer and proj.awakeningTransfer.target == candidate) then
				return false
			end
		end
		return true
	end, true)[1]
	if found then
		if not v8 then
			cast.transfer = { ring = ring, target = found }
		else
			ring.awakeningTransfer = { target = found }
		end
		ring.awakeningTransferred = true
	end
end

function M.sealApplied(battle, unit, target)
	if not battle or not M.isV7(unit, battle) or not target or target.side ~= "ally" then
		return
	end
	stateOf(unit).alliedSeal = true
	stateOf(unit).cc = true
end

function M.sealReleased(battle, unit)
	local state = stateOf(unit)
	if not state.alliedSeal then
		return
	end
	state.alliedSeal = nil
	if not isAlive(unit) then
		return
	end
	local list = collectEnemies(battle, unit, math.huge, function(candidate)
		return canAct(candidate) and M.has(candidate, "D15") and groundDistance(candidate, unit) <= 45 and M.basicContact(battle, candidate, unit)
	end)
	table.sort(list, function(a, b)
		return M.value(b, "D15") < M.value(a, "D15")
	end)
	if list[1] and teamCooldown(battle, unit, "D15", 6) then
		grantToken(battle, unit, "D15", M.value(list[1], "D15"), 2)
		teamCooldown(battle, unit, "D15", 6, true)
	end
end

function M.guardTarget(battle, unit, target, flag)
	if not M.isV7(unit, battle) or flag or not canAct(unit) or isAttackMotion(unit) or unit.shotPending or isCasting(unit) then
		return target
	end
	local token = activeToken(battle, unit, "M22")
	local owner = stateOf(unit).summonOwner
	if token and isAlive(owner) and isAlive(token.target) and sameLaneOrRift(unit, token.target) and (not battle._awakeningValid or battle._awakeningValid(token.target, unit, battle)) then
		return token.target
	end
	return target
end

function M.redirectBasic(battle, unit, target)
	if not M.isV7(unit, battle) or not isAlive(unit) or isBoss(unit) or not cooldownReady(battle, unit, "J08") then
		return target
	end
	stateOf(unit).tokens.J08 = nil
	for _, enemy in ipairs(collectEnemies(battle, unit, 40)) do
		if enemy ~= unit and M.basicContact(battle, unit, enemy) and not enemy.invuln and (enemy._invulnT or 0) <= 0 then
			stateOf(unit).confusedTarget = enemy
			return enemy
		end
	end
	return target
end

function M.confusedDamage(battle, unit, opts)
	local action = opts and (opts.awakeningAction or opts.projectile and opts.projectile.awakeningAction) or unit and stateOf(unit).action
	return action and action.confused and not isDirectDamage(opts) and (not opts or not opts.dot and not opts.burn and not opts.poison and not opts.bleed)
end

function M.skillMetric(unit, target, radius, flag)
	if not M.isModern(unit) then
		return impl.skillMetric(unit, target, radius, flag)
	end
	if not M.has(unit, "D14") or not target then
		return radius
	end
	local dx = ((target.x or 0) - (unit.x or 0)) * (unit._attackFacing or unit.facing or 1)
	if dx <= 0 then
		return radius
	end
	local excess = math.max(0, math.abs(dx) - M.value(unit, "D14"))
	return math.max(0, radius - dx * dx + excess * excess)
end

function M.originalBasicType(unit, melee)
	local state = stateOf(unit)
	if not state.originalTypeBound then
		state.originalMelee = not melee
		state.originalTypeBound = true
	end
end

function M.basicBox(unit, x1, y1, x2, y2)
	if not M.isModern(unit) or not M.has(unit, "W15") then
		return x1, y1, x2, y2
	end
	local scale = 1 + M.value(unit, "W15") / 100
	local cx = (x1 + x2) / 2
	local cy = (y1 + y2) / 2
	return cx + (x1 - cx) * scale, cy + (y1 - cy) * scale, cx + (x2 - cx) * scale, cy + (y2 - cy) * scale
end

function M.basicVisual(unit, x, y, w, h)
	if not M.isModern(unit) or not M.has(unit, "W15") or not unit.anim or unit.anim.name ~= "attack" or isCasting(unit) then
		return x, y, w, h
	end
	local scale = 1 + M.value(unit, "W15") / 100
	return (unit.x or 0) + (x - (unit.x or 0)) * scale, (unit.y or 0) + (y - (unit.y or 0)) * scale, w * scale, h * scale
end
end

do
local impl = {}
for key, fn in pairs(M) do
	if type(fn) == "function" then
		impl[key] = fn
	end
end

M.valuesV8 = {
	W01 = { 15, 20, 25, 28, 30 },
	W02 = { 8, 12, 16, 18, 20 },
	W03 = { 12, 18, 24, 27, 30 },
	W04 = { 10, 15, 20, 23, 25 },
	W05 = { 8, 12, 16, 18, 20 },
	W06 = { 12, 18, 24, 27, 30 },
	W09 = { 8, 12, 16, 18, 20 },
	W10 = { 8, 10, 12, 14, 16 },
	W11 = { 10, 14, 18, 21, 24 },
	W12 = { 10, 14, 18, 21, 24 },
	W13 = { 10, 15, 20, 23, 25 },
	W14 = { 15, 20, 25, 28, 30 },
	W15 = { 12, 18, 24, 27, 30 },
	W16 = { 20, 25, 30, 35, 40 },
	W17 = { 25, 35, 45, 50, 55 },
	W18 = { 10, 14, 18, 20, 22 },
	A01 = { 8, 12, 16, 18, 20 },
	A02 = { 16, 22, 28, 32, 36 },
	A04 = { 8, 12, 16, 18, 20 },
	A05 = { 10, 15, 20, 23, 25 },
	A07 = { 8, 12, 16, 18, 20 },
	A08 = { 15, 20, 25, 28, 30 },
	A09 = { 30, 35, 40, 45, 50 },
	A11 = { 30, 40, 50, 55, 60 },
	A12 = { 10, 15, 20, 23, 25 },
	A13 = { 20, 30, 40, 45, 50 },
	A14 = { 8, 12, 16, 18, 20 },
	A15 = { 15, 20, 25, 30, 35 },
	S01 = { 8, 12, 16, 18, 20 },
	S03 = { 8, 12, 16, 18, 20 },
	S04 = { 20, 30, 40, 45, 50 },
	S05 = { 10, 15, 20, 23, 25 },
	S06 = { 10, 15, 20, 23, 25 },
	S07 = { 10, 14, 18, 21, 24 },
	S08 = { 6, 9, 12, 14, 16 },
	S09 = { 8, 12, 16, 18, 20 },
	S10 = { 12, 18, 24, 27, 30 },
	S11 = { 20, 30, 40, 45, 50 },
	S12 = { 8, 12, 16, 18, 20 },
	S13 = { 25, 35, 45, 50, 55 },
	S14 = { 5, 10, 15, 18, 20 },
	S15 = { 40, 60, 80, 90, 100 },
	M01 = { 10, 15, 20, 23, 25 },
	M02 = { 8, 12, 16, 18, 20 },
	M03 = { 8, 12, 16, 18, 20 },
	M04 = { 15, 22, 30, 34, 38 },
	M05 = { 6, 9, 12, 14, 16 },
	M06 = { 5, 8, 11, 13, 15 },
	M08 = { 20, 25, 30, 35, 40 },
	M10 = { 3, 4, 5, 6, 7 },
	M11 = { 15, 20, 25, 28, 30 },
	M12 = { 6, 9, 12, 14, 16 },
	M13 = { 60, 70, 80, 90, 100 },
	M14 = { 15, 20, 25, 28, 30 },
	M15 = { 25, 30, 35, 40, 45 },
	M16 = { 12, 18, 24, 27, 30 },
	M17 = { 6, 9, 12, 14, 16 },
	M18 = { -20, -17, -15, -12, -10 },
	M19 = { 8, 12, 16, 18, 20 },
	M20 = { 20, 30, 40, 45, 50 },
	M22 = { 6, 9, 12, 14, 16 },
	M23 = { 10, 14, 18, 21, 24 },
	M24 = { 8, 12, 16, 18, 20 },
	H01 = { 20, 30, 40, 45, 50 },
	H02 = { 4, 6, 8, 9, 10 },
	H03 = { 8, 12, 16, 18, 20 },
	H04 = { 10, 15, 20, 23, 25 },
	H05 = { 10, 15, 20, 23, 25 },
	H07 = { 8, 12, 16, 18, 20 },
	H08 = { 10, 15, 20, 23, 25 },
	H09 = { 20, 30, 40, 45, 50 },
	H10 = { 15, 22, 30, 34, 38 },
	H11 = { 10, 15, 20, 23, 25 },
	H12 = { 6, 9, 12, 14, 16 },
	H13 = { 15, 22, 30, 34, 38 },
	H14 = { 9, 8, 7, 6, 5 },
	H15 = { 6, 9, 12, 14, 16 },
	D01 = { 2, 3, 4, 4.5, 5 },
	D02 = { 15, 20, 25, 28, 30 },
	D03 = { 8, 12, 16, 18, 20 },
	D04 = { 8, 12, 16, 18, 20 },
	D05 = { 8, 12, 16, 18, 20 },
	D06 = { 10, 15, 20, 23, 25 },
	D08 = { 15, 20, 25, 28, 30 },
	D10 = { 8, 12, 16, 18, 20 },
	D11 = { 6, 9, 12, 14, 16 },
	D12 = { 12, 18, 24, 27, 30 },
	D13 = { 10, 15, 20, 23, 25 },
	D14 = { 10, 14, 18, 22, 25 },
	D15 = { 5, 7, 9, 10, 12 },
	J01 = { 6, 9, 12, 14, 16 },
	J02 = { 5, 7, 9, 10, 12 },
	J04 = { 5, 7, 10, 12, 15 },
	J05 = { 10, 15, 20, 23, 25 },
	J06 = { 6, 9, 12, 14, 16 },
	J07 = { 15, 20, 25, 28, 30 },
	J08 = { 60, 70, 80, 90, 100 },
	J09 = { 10, 15, 20, 23, 25 },
	J10 = { 15, 20, 25, 28, 30 },
	J11 = { 40, 60, 80, 90, 100 },
	J12 = { 30, 45, 60, 70, 80 },
	J13 = { 20, 35, 50, 65, 80 },
	J14 = { 30, 40, 50, 55, 60 },
	J15 = { 8, 11, 14, 16, 18 },
	J16 = { 10, 15, 20, 23, 25 },
}

local function isDirectDamageV8(opts)
	return opts and (opts.basicAttack or opts.battleSkillDamage or opts.skillDamage or opts.skillAttack or opts.skillBig) and not opts.awakeningDamage and not opts.indirect and not opts.itemDamage and not opts.imprintDamage and not opts.crossfireAttack and not opts.dot and not opts.burn and not opts.bleed and not opts.poison and not opts.selfDamage and not opts.reflected and not opts.execution and not opts.fixedDamage
end

local function isSkillDamageV8(opts)
	return opts and (opts.battleSkillDamage or opts.skillDamage or opts.skillAttack or opts.skillBig)
end

local function originalMeleeV8(unit)
	if not unit then
		return false
	end
	if stateOf(unit).originalMelee ~= nil then
		return stateOf(unit).originalMelee
	end
	return not unit.isRanged and unit.role ~= "archer" and (unit.distance or 0) < 100
end

local function freeProjectileOpts(opts)
	local proj = opts and opts.projectile
	return proj and not proj.anchoredLaser and not proj.laser and proj.kind ~= "laser" and not proj.beam and not proj.groundEffect and not opts.groundEffect
end

local function anchoredInRange(unit, target)
	return isAlive(unit) and isAlive(target) and currentTarget(unit) == target and sameLaneOrRift(unit, target) and (isAttackMotion(unit) or unit.shotPending or isCasting(unit) or unit._awakening and not unit._awakening.moving and groundDistance(unit, target) <= (unit.distance or 50) + 1 + (unit.side == "ally" and M.value(unit, "A08") + require("src.game.combat").anchored_stance.bonus(unit) or 0))
end

local function isBlocking(unit)
	return M.ownShield(unit) or unit.skill and unit.skill.kind == "CrushingCounter" and unit.skill.state == "active" and unit.skill.counterCast and unit.anim and unit.anim.frame == 3 or unit._ironwallChallengeBlocking or (unit.guardianChallengeDR or 0) > 0 or unit.guardbladeDR and (unit.guardbladeDR.dur or 0) > 0 and (unit.guardbladeDR.source == nil or unit.guardbladeDR.source == unit) or unit.skill and (unit.skill.kind == "ShieldWall" or unit.skill.kind == "CounterStance" or unit.skill.kind == "HolyBarrier") and isCasting(unit)
end

local function loneEnemy(unit, target)
	for _, enemy in ipairs(collectEnemies(unit, target, 40)) do
		if enemy ~= target then
			return false
		end
	end
	return true
end

local function addCharge(unit, id, amount, source)
	local state = stateOf(unit)
	state.charges = state.charges or {}
	local entry = state.charges[id] or { sources = {} }
	state.charges[id] = entry
	entry.sources[source or unit] = amount
end

local function takeCharge(unit, id)
	local state = stateOf(unit)
	local entry = state.charges and state.charges[id]
	if state.charges then
		state.charges[id] = nil
	end
	local best = 0
	local bestSource = nil
	for source, amount in pairs(entry and entry.sources or {}) do
		if isAlive(source) and best < amount then
			best, bestSource = amount, source
		end
	end
	return best, bestSource
end

local function currentSkillAction(unit, opts)
	return unit and (isSkillDamageV8(opts) and (opts.awakeningCast or stateOf(unit).cast) or opts.awakeningAction or stateOf(unit).action)
end

function M.beginBattle(battle)
	impl.beginBattle(battle)
	if not M.isV8Family(nil, battle) then
		return
	end
	battle._awakening.budget = {}
	for _, ally in ipairs(battle.allies or {}) do
		local near = M.has(ally, "J15") and collectAllies(battle, ally, 45, function(candidate)
			return symOf(candidate) ~= symOf(ally)
		end)[1]
		if near then
			M.shield(battle, near, "J15", stateOf(near).startHP * M.value(ally, "J15") / 100, nil, ally)
		end
	end
end

function M.heal(battle, target, amount, source, id)
	if not M.isV8Family(target, battle) then
		return impl.heal(battle, target, amount, source, id)
	end
	if not isAlive(target) then
		return 0
	end
	local applied = math.max(0, math.min(amount or 0, (target.maxhp or 0) - (target.hp or 0)))
	target.hp = target.hp + applied
	require("src.game.combat").battle_meter.healed(source, applied, nil, id and "awakening:" .. id or "awakening", target)
	return applied
end

function M.shield(battle, unit, id, amount, duration, by)
	if not M.isV8Family(unit, battle) then
		return impl.shield(battle, unit, id, amount, duration, by)
	end
	if not isAlive(unit) then
		return 0
	end
	local state = stateOf(unit)
	state.shields = state.shields or {}
	local current = state.shields[id] and state.shields[id].expires >= battleTime(battle) and state.shields[id].amount or 0
	if amount < current then
		by = state.shields[id].by
	end
	state.shields[id] = {
		amount = math.max(current, amount),
		expires = M.isV10(unit) and duration and battleTime(battle) + duration or math.huge,
		by = by
	}
	return math.max(0, amount - current)
end

function M.skillBegin(unit)
	if not M.isV8Family(unit) then
		return impl.skillBegin(unit)
	end
	local battle = unit and unit._awakeningBattle
	if not battle then
		return
	end
	local state = stateOf(unit)
	if state.cast and state.cast.skill == unit.skill and not state.cast.finished and isCasting(unit) then
		return
	end
	if state.action and not state.action.released then
		state.action.finished = true
		state.action.cancelled = true
	end
	if state.cast and not state.cast.effectsFinished then
		state.casts = state.casts or {}
		state.casts[#state.casts + 1] = state.cast
		state.cast.finished = true
	end
	state.castSerial = (state.castSerial or 0) + 1
	local allies = {}
	for _, ally in ipairs(collectAllies(battle, unit, 40, function(candidate)
		return symOf(candidate) ~= symOf(unit)
	end)) do
		allies[symOf(ally)] = true
	end
	local count = 0
	for _ in pairs(allies) do
		count = count + 1
	end
	state.cast = {
		credit = 0,
		at = battleTime(battle),
		id = state.castSerial,
		skill = unit.skill,
		hits = {},
		target = currentTarget(unit),
		symbolBonus = math.min(3, count) * M.value(unit, "M10")
	}
	M.damageActionStart(unit, state.cast, true)
end

function M.damageActionStart(unit, action, isSkill, damaging)
	if not M.isV8Family(unit) or not action or action.weaknessBound then
		return
	end
	if damaging == nil then
		damaging = not isSkill or unit.side == "enemy" or require("src.data.skill").isAttackSkillKind(unit.skill and unit.skill.kind)
	end
	if not damaging then
		return
	end
	action.weaknessBound = true
	action.J02, action.J02Owner = takeCharge(unit, "J02")
	if isSkill then
		action.M12, action.M12Owner = takeCharge(unit, "M12")
	end
end

function M.enemySkillBegin(battle, unit)
	if not M.isV8Family(unit, battle) then
		return impl.enemySkillBegin(battle, unit)
	end
	if not battle._awakening or not unit then
		return
	end
	local state = stateOf(unit)
	if state.cast and state.cast.enemyActiveSeen and not state.cast.finished and isCasting(unit) then
		return
	end
	state.cast = {
		at = battleTime(battle),
		hits = {},
		target = currentTarget(unit),
		enemyActiveSeen = isCasting(unit)
	}
	local pending = unit._summonPending or unit._batSummonCasting or unit._howlPending or unit._berserkPending or unit._berserkAuraPending or unit._archRageCasting or unit._huntingCommandCasting or unit._lizardWarlordRoarCasting
	M.damageActionStart(unit, state.cast, true, not pending and unit._awakeningNonDamagingCast ~= true)
end

function M.basicStart(battle, unit, target)
	if not M.isV8Family(unit, battle) then
		return impl.basicStart(battle, unit, target)
	end
	if not battle or not battle._awakening or not unit or unit._crossfireAttackMotion then
		return
	end
	local state = stateOf(unit)
	if state.action and not state.action.finished then
		local action = state.action
		local anyAlive = false
		for proj in pairs(action.projectiles or {}) do
			if proj.alive ~= false then
				anyAlive = true
			end
		end
		if not action.released or not not anyAlive then
			state.actions = state.actions or {}
			state.actions[#state.actions + 1] = action
		else
			M.finishBasic(battle, unit, action)
		end
	end
	state.serial = (state.serial or 0) + 1
	state.target = target
	if state.focusTarget ~= target or not isAlive(target) then
		state.focusCount = 0
		state.focusTarget = target
	end
	local action = {
		bonus = 0,
		id = state.serial,
		target = target,
		at = battleTime(battle),
		hits = {},
		focus = math.min(5, state.focusCount or 0),
		travel = (state.travel or 0) >= 30
	}
	if action.travel and M.has(unit, "H05") then
		state.travel = 0
	end
	action.targetMoving = M.isV10(unit, battle) and target and stateOf(target).groundMoving == true
	state.action = action
	action.h13Targets = {}
	for _, enemy in ipairs(collectEnemies(battle, unit, math.huge)) do
		if not (state.firstEnemies or {})[enemy] then
			action.h13Targets[enemy] = true
		end
	end
	action.h13 = action.h13Targets[target]
	if state.redirect and state.redirect.target == target then
		action.confused = true
		action.confusedPercent = state.redirect.p
		state.redirect = nil
	end
	M.damageActionStart(unit, action, false)
end

function M.basicRelease(battle, unit)
	if not M.isV8Family(unit, battle) then
		return impl.basicRelease(battle, unit)
	end
	if not unit or not battle._awakening then
		return
	end
	local action = stateOf(unit).action
	if not action or action.released then
		return
	end
	stateOf(unit).firstBasic = true
	stateOf(unit).h01 = false
	action.released = true
	if M.isV10(unit, battle) then
		action.a27 = stateOf(unit).a27
		stateOf(unit).a27 = nil
	end
	action.bonus = takeCharge(unit, "W02")
	action.s13 = takeCharge(unit, "S13")
	action.crowded = #collectEnemies(battle, unit, 40) >= 2
	action.alone = not collectAllies(battle, unit, 40)[1]
end

function M.basicTargets(battle, unit, targets, capacity, contains)
	if not M.isV8Family(unit, battle) then
		return
	end
	local action = stateOf(unit).action
	if not action then
		return
	end
	action.nativeTargets = targets
	action.capacity = capacity or 1
	action.contains = contains
	action.targetCount = #targets
end

function M.basicBonus(battle, unit, target, opts)
	if not M.isV8Family(unit, battle) then
		return impl.basicBonus(battle, unit, target, opts)
	end
	if not unit or not target then
		return 0
	end
	opts = opts or {}
	local total = opts.bonus or 0
	local dist = groundDistance(unit, target)
	local hpFrac = (target.hp or 0) / math.max(1, target.maxhp or 1)
	local function add(id, cond)
		if cond then
			total = total + M.value(unit, id)
		end
	end
	add("W04", opts.crowded)
	add("W05", (opts.targetCount or 1) == 1)
	add("W12", hpFrac <= 0.3)
	if not M.isV10(unit) and M.has(unit, "W18") then
		total = total - 10
	end
	add("A01", dist >= 100)
	add("A02", dist <= 45)
	add("A05", opts.alone)
	add("A09", true)
	for _, ally in ipairs(collectAllies(battle, unit, math.huge)) do
		if anchoredInRange(ally, target) then
			add("A04", true)
			break
		end
	end
	add("S01", dist > 45)
	add("S03", pickFrontTarget(battle, unit, 45))
	add("S07", hpFrac >= 0.7)
	add("H04", not originalMeleeV8(target))
	add("H07", collectAllies(battle, unit, 40)[1])
	add("H08", stateOf(target).groundMoving or M.isV10(unit, battle) and opts.target == target and opts.targetMoving)
	add("H13", opts.h13Targets and opts.h13Targets[target] or not opts.h13Targets and opts.h13 and opts.target == target)
	add("D02", isCasting(target))
	add("D03", loneEnemy(battle, target))
	add("D05", anchoredInRange(target, unit))
	add("D08", true)
	if opts.target == target then
		total = total + (opts.focus or 0) * M.value(unit, "D01")
	end
	local mods = { W18 = 0, M06 = 0 }
	for _, ally in ipairs(battle.allies or {}) do
		if isRosterUnit(ally) and canAct(ally) then
			if M.has(ally, "M06") and collectAllies(battle, ally, 45, function(candidate)
				return symOf(candidate) ~= symOf(ally) and originalMeleeV8(candidate)
			end)[1] == unit then
				mods.M06 = math.max(mods.M06, M.value(ally, "M06"))
			end
			if M.has(ally, "W18") and pickRearTarget(battle, ally, 45) == unit then
				mods.W18 = math.max(mods.W18, M.value(ally, "W18"))
			end
		end
	end
	total = total + mods.M06 + mods.W18
	if unit._tricksterCharm and isAlive(stateOf(unit).charmOwner) then
		total = total + M.value(stateOf(unit).charmOwner, "J09")
	end
	local owner = stateOf(unit).summonOwner
	if isAlive(owner) and M.emergencyGuard(battle, unit, nil, false) == target then
		total = total + M.value(owner, "M22")
	end
	return total / 100
end

function M.basicRange(battle, unit, range, flag, extra)
	if not M.isV8Family(unit, battle) then
		return impl.basicRange(battle, unit, range, flag, extra)
	end
	if not battle or not unit then
		return range
	end
	local bonus = range * M.value(unit, "W15") / 100 + M.value(unit, "A08")
	if (M.value(unit, "S09") > 0 or M.value(unit, "J05") > 0) and pickFrontTarget(battle, unit, 45) then
		bonus = bonus + M.value(unit, "S09") + M.value(unit, "J05")
	end
	local reduction = 0
	if unit.side == "enemy" and not originalMeleeV8(unit) then
		for _, ally in ipairs(battle.allies or {}) do
			if M.has(ally, "A07") and isRosterUnit(ally) and canAct(ally) and anchoredInRange(ally, unit) then
				reduction = math.max(reduction, M.value(ally, "A07"))
			end
		end
	end
	return (reduction > 0 and math.max(55, range - reduction) or range) + bonus
end

function M.beforeDamage(battle, unit, target, amount, opts)
	if not M.isV8Family(unit, battle) then
		return impl.beforeDamage(battle, unit, target, amount, opts)
	end
	if not battle._awakening or not unit or not isDirectDamageV8(opts) then
		return amount
	end
	require("src.game.unit_abilities").spell_echo.record(battle, unit, target, amount, opts)
	local bonus = 0
	if opts.basicAttack then
		M.basicRelease(battle, unit)
		bonus = M.basicBonus(battle, unit, target, opts.awakeningAction or stateOf(unit).action) * 100
	elseif isSkillDamageV8(opts) then
		local cast = opts.awakeningCast or stateOf(unit).cast
		bonus = (cast and cast.symbolBonus or 0) + M.value(unit, "A14") + M.skillBonus(unit, target, opts)
		if not M.isV10(unit) and M.has(unit, "M08") then
			bonus = bonus - 10
		end
		if not M.isV10(unit) and M.has(unit, "D08") then
			bonus = bonus - 20
		end
		if opts.cycloneFinal then
			bonus = bonus + M.value(unit, "S15")
		end
	end
	local sealBonus = 0
	for owner, seal in pairs(stateOf(target).seals or {}) do
		if isAlive(owner) and (seal.expires or math.huge) > battleTime(battle) and (seal.silence and (target._condemningSealT or 0) > 0 or seal.freeze and (target._frostSpikeFreezeT or 0) > 0) then
			sealBonus = math.max(sealBonus, M.value(owner, "D15"))
		end
	end
	return amount * math.max(0, 1 + (bonus + sealBonus) / 100)
end

function M.splitDamage(battle, unit, target, amount, opts)
	if M.isV8Family(unit, battle) then
		return amount
	end
	return impl.splitDamage(battle, unit, target, amount, opts)
end

function M.damageReduction(battle, unit, attacker, opts)
	if not M.isV8Family(unit, battle) then
		return impl.damageReduction(battle, unit, attacker, opts)
	end
	opts = opts or {}
	if not attacker and not opts.dot and not opts.burn and not opts.poison and not opts.bleed or attacker == unit or opts.awakeningDamage or opts.indirect or opts.selfDamage or opts.reflected or opts.execution or opts.fixedDamage then
		return 1
	end
	local caps = {}
	local function add(id, value)
		caps[id] = math.max(caps[id] or 0, value or M.value(unit, id))
	end
	local dot = opts.dot or opts.burn or opts.poison or opts.bleed
	local area = opts.area_damage or opts.aoe or opts.areaDamage or opts.explosion
	local freeProj = freeProjectileOpts(opts)
	local meleeHit = not freeProj and not opts.groundEffect and not opts.beam and originalMeleeV8(attacker)
	local action = currentSkillAction(attacker, opts)
	local state = stateOf(unit)
	if dot then
		if opts.burn or opts.poison or opts.bleed or opts.dotKind == "burn" or opts.dotKind == "poison" or opts.dotKind == "bleed" then
			add("J07")
			for _, ally in ipairs(battle.allies or {}) do
				if canAct(ally) and isRosterUnit(ally) and M.has(ally, "M16") and collectAllies(battle, ally, 40, function(candidate)
					return (candidate.hp or 0) < (candidate.maxhp or 0)
				end, true)[1] == unit then
					add("M16", M.value(ally, "M16"))
				end
			end
		end
	elseif isDirectDamageV8(opts) then
		if freeProj then
			if inFront(unit, attacker) then
				add("W01")
			end
			if pickFrontTarget(battle, unit, 45) then
				add("M02")
			end
			add("M05")
			add("D12")
		elseif not M.isV10(unit) and meleeHit and M.has(unit, "D12") then
			caps.meleeRisk = -5
		end
		if #collectEnemies(battle, unit, 40) >= 2 then
			add("W11")
		end
		if pickRearTarget(battle, unit, 45) then
			add("H03")
			if meleeHit then
				add("D11")
			end
		end
		if state.moving and canAct(unit) then
			add("H02")
		end
		if loneEnemy(battle, attacker) then
			add("D10")
		end
		if area and not collectAllies(battle, unit, 40)[1] then
			add("A12")
		end
		if meleeHit and M.has(unit, "S04") then
			state.firstMelee = state.firstMelee or {}
			if action then
				action.s04 = action.s04 or {}
				if action.s04[unit] == nil then
					action.s04[unit] = not state.firstMelee[attacker]
				end
			end
			if action and action.s04[unit] or not action and not state.firstMelee[attacker] then
				add("S04")
			end
		end
		if M.has(unit, "D06") then
			if action then
				action.impactGuard = action.impactGuard or {}
			end
			local guard = action and action.impactGuard[unit]
			if guard == nil then
				guard = (opts.nativeActionDamage or opts.awakeningPreDefenseDamage or 0) >= (state.startHP or unit.maxhp or 1) * 0.1
				if action then
					action.impactGuard[unit] = guard
				end
			end
			if guard then
				add("D06")
			end
		end
		if action then
			if not action.J02Owner or isAlive(action.J02Owner) then
				add("J02", action.J02 or 0)
			end
			if isSkillDamageV8(opts) and (not action.M12Owner or isAlive(action.M12Owner)) then
				add("M12", action.M12 or 0)
			end
		end
		local summonOwner = state.summonOwner
		if isAlive(summonOwner) and #collectEnemies(battle, unit, 40) >= 2 then
			add("M23", M.value(summonOwner, "M23"))
		end
		for _, ally in ipairs(battle.allies or {}) do
			if isAlive(ally) and stateOf(ally).summonOwner == unit and sameLaneOrRift(unit, ally) and groundDistance(unit, ally) <= 45 then
				add("M24")
				break
			end
		end
		if unit._tricksterCharm and isAlive(state.charmOwner) then
			add("J10", M.value(state.charmOwner, "J10"))
		end
		if area then
			for kind, buff in pairs(unit._victorySignalBuffs or {}) do
				if (buff.t or 0) > 0 then
					add("H12", M.value(kind, "H12"))
				end
			end
		end
		for _, ally in ipairs(battle.allies or {}) do
			if canAct(ally) and isRosterUnit(ally) then
				if freeProj and M.has(ally, "W03") and pickRearTarget(battle, ally, 45) == unit then
					add("W03", M.value(ally, "W03"))
				end
				if M.has(ally, "W13") and isBlocking(ally) and pickRearTarget(battle, ally, 45) == unit then
					add("W13", M.value(ally, "W13"))
				end
				if meleeHit and M.has(ally, "S08") and pickRearTarget(battle, ally, 45) == unit then
					add("S08", M.value(ally, "S08"))
				end
				if freeProj and M.has(ally, "S10") and collectAllies(battle, ally, 45, originalMeleeV8)[1] == unit then
					add("S10", M.value(ally, "S10"))
				end
				if isSkillDamageV8(opts) and M.has(ally, "M03") and collectAllies(battle, ally, 45)[1] == unit then
					add("M03", M.value(ally, "M03"))
				end
				if freeProj and M.has(ally, "H15") then
					local first = collectAllies(battle, ally, 40, originalMeleeV8)[1]
					if first and (ally == unit or first == unit) then
						add("H15", M.value(ally, "H15"))
					end
				end
				if area and M.has(ally, "M17") then
					local list = action and action.areaGuard and action.areaGuard[ally]
					if not list then
						list = collectAllies(battle, ally, 40)
						if action then
							action.areaGuard = action.areaGuard or {}
							action.areaGuard[ally] = list
						end
					end
					if list[1] == unit or list[2] == unit then
						add("M17", M.value(ally, "M17"))
					end
				end
			end
		end
	end
	if M.isV10(unit, battle) and isDirectDamageV8(opts) then
		if require("src.game.unit_abilities").spear_cyclone.active(unit) then
			add("S18", M.param(unit, "S18", "direct_damage_reduction_pct"))
		end
		if require("src.game.unit_abilities").spectral_rush.wraith(unit) then
			add("S23", M.param(unit, "S23", "native_spectral_direct_dr_pct"))
		end
		if require("src.game.unit_abilities").lance_extension.extended(unit) then
			add("S27", M.param(unit, "S27", "native_lance_direct_dr_pct"))
		end
		if opts.basicAttack then
			for owner, seal in pairs(stateOf(attacker).seals or {}) do
				if isAlive(owner) and seal.silence and (seal.expires or math.huge) > battleTime(battle) and (attacker._condemningSealT or 0) > 0 then
					add("D16", M.param(owner, "D16", "silenced_enemy_basic_damage_reduction_pct"))
				end
			end
		end
	end
	local total = 0
	for _, value in pairs(caps) do
		total = total + value
	end
	state.directReduction = not dot and math.min(40, total) or state.directReduction
	return math.max(0.6, 1 - total / 100)
end

function M.impactSnapshot(battle, unit, opts, amount)
	if not M.isV8Family(unit, battle) or not opts then
		return
	end
	opts.awakeningHPBefore = unit.hp or 0
	opts.awakeningShieldBefore = M.shieldCapacity(battle, unit)
	if amount then
		opts.awakeningPreDefenseDamage = amount
		if opts.nativeActionHitCount then
			opts.nativeActionDamage = amount * opts.nativeActionHitCount
		end
	end
end

function M.actualLoss(battle, unit, amount, opts)
	if not M.isV8Family(unit, battle) or not opts or opts.awakeningHPBefore == nil then
		return amount
	end
	return math.min(math.max(0, amount), math.max(0, opts.awakeningHPBefore or 0)) + math.max(0, (opts.awakeningShieldBefore or 0) - M.shieldCapacity(battle, unit))
end

function M.onHurt(battle, unit, attacker, amount, opts)
	if not M.isV8Family(unit, battle) then
		return impl.onHurt(battle, unit, attacker, amount, opts)
	end
	amount = M.actualLoss(battle, unit, amount, opts)
	if not battle._awakening or not attacker or attacker == unit or attacker.side == unit.side or amount <= 0 then
		return
	end
	local state = stateOf(unit)
	state.combatHurt = true
	if not isDirectDamageV8(opts) then
		return
	end
	state.h01 = false
	state.lastHurtSource = attacker
	if not isAlive(unit) then
		return
	end
	if M.has(unit, "W02") then
		addCharge(unit, "W02", M.value(unit, "W02"))
	end
	if M.has(unit, "W09") then
		M.extra(battle, unit, attacker, amount * M.value(unit, "W09") / 100)
	end
	if freeProjectileOpts(opts) and M.has(unit, "J06") then
		M.extra(battle, unit, attacker, amount * M.value(unit, "J06") / 100)
	end
	if M.has(unit, "S04") and originalMeleeV8(attacker) and not freeProjectileOpts(opts) and not opts.groundEffect and not opts.beam then
		state.firstMelee = state.firstMelee or {}
		if not state.firstMelee[attacker] then
			state.firstMelee[attacker] = true
			M.knock(battle, unit, attacker, 15)
		end
	end
end

function M.projectileContact(unit, opts)
	if not M.isV8Family(unit) then
		return impl.projectileContact(unit, opts)
	end
	local proj = opts and opts.projectile
	if M.has(unit, "M05") and isDirectDamageV8(opts) and freeProjectileOpts(opts) and proj.pierce and not proj.bossSpecial then
		if type(proj.pierce) == "table" then
			proj.pierce.additionalHits = 0
		end
		proj._awakeningStopPierce = true
		proj.alive = false
	end
end

function M.nativeBlock(battle, unit)
	if not M.isV8Family(unit, battle) then
		return impl.nativeBlock(battle, unit)
	end
end

function M.intercept(battle, unit, flag, extra)
	if not M.isV8Family(unit, battle) then
		return impl.intercept(battle, unit, flag, extra)
	end
end

function M.resolveInterception(battle, unit, target)
	if M.isV8Family(target, battle) then
		return false
	end
	return impl.resolveInterception(battle, unit, target)
end

function M.onDodge(battle, unit, attacker, amount, opts)
	if not M.isV8Family(unit, battle) then
		return impl.onDodge(battle, unit, attacker, amount, opts)
	end
end

function M.ignoreDodge(battle, unit, target, opts)
	if M.isV8Family(unit, battle) then
		return false
	end
	return impl.ignoreDodge(battle, unit, target, opts)
end

function M.onKnockback(battle, unit, attacker)
	if not M.isV8Family(unit, battle) then
		return impl.onKnockback(battle, unit, attacker)
	end
end

function M.blockKnockback(battle, unit, attacker)
	if not M.isV8Family(unit, battle) then
		return impl.blockKnockback(battle, unit, attacker)
	end
	return M.has(unit, "H02") and canAct(unit) and stateOf(unit).moving == true
end

local function spawnCard(battle, owner, target, amount, source, asset)
	local card = M.card(battle, owner, target, amount)
	card.asset = asset or owner.projectile or "Arrow"
	if type(card.asset) ~= "string" then
		card.asset = "Arrow"
	end
	if source then
		card.y, card.x = source.y, source.x
	end
	return card
end

local function addExtraTarget(battle, unit, action, id, point)
	if not M.has(unit, id) or action[id] or not action.contains then
		return
	end
	for _, enemy in ipairs(collectEnemies(battle, unit, math.huge)) do
		if not action.hits[enemy] and not (action.extras or {})[enemy] and action.contains(enemy) then
			action[id] = true
			action.extras = action.extras or {}
			action.extras[enemy] = true
			local asset = nil
			for proj in pairs(action.projectiles or {}) do
				asset = proj.asset
				break
			end
			spawnCard(battle, unit, enemy, point, nil, asset)
			return
		end
	end
end

function M.nativeProjectileArea(battle, proj, target)
	if not proj or not target or not proj.awakeningOrigin or not battle._awakeningProjectileContact then
		return false
	end
	local origin = proj.awakeningOrigin
	local vx = origin.vx
	local vy = origin.vy
	local len = math.sqrt(vx * vx + vy * vy)
	if len < 0.001 then
		return false
	end
	local cx = (target.colX or target.x or 0) + (target.colW or 0) * 0.5
	local cy = (target.colY or target.y or 0) + (target.colH or 0) * 0.5
	local dist = ((cx - origin.x) * vx + (cy - origin.y) * vy) / len
	if dist < 0 or origin.reach < dist then
		return false
	end
	local contact = {}
	for key, value in pairs(proj) do
		contact[key] = value
	end
	contact.x = origin.x + vx / len * dist
	contact.y = origin.y + vy / len * dist
	contact.colX = (proj.colX or proj.x) - (proj.x or 0) + contact.x
	contact.colY = (proj.colY or proj.y) - (proj.y or 0) + contact.y
	return battle._awakeningProjectileContact(contact, target)
end

function M.skillCircle(battle, unit, target, radius, count, targets)
	M.skillTargets(battle, unit, targets or {}, count, function(candidate)
		return sameLaneOrRift(unit, candidate) and groundDistance(target, candidate) <= radius
	end)
end

function M.finishBasic(battle, unit, action)
	if not M.isV8Family(unit, battle) then
		return impl.finishBasic(battle, unit, action)
	end
	if not action or action.finished then
		return
	end
	action.finished = true
	if not isAlive(unit) then
		return
	end
	local state = stateOf(unit)
	local target = action.target
	if not action.hits[target] then
		state.focusCount = 0
		if action.travel and M.has(unit, "H05") then
			state.travel = math.max(state.travel or 0, 30)
		end
		return
	end
	state.focusCount = state.focusTarget == target and math.min(5, (state.focusCount or 0) + 1) or 1
	state.focusTarget = target
	action.extras = action.extras or {}
	if action.s13 and action.s13 > 0 then
		M.extra(battle, unit, target, (unit.dmg or 0) * action.s13 / 100)
	end
	if M.has(unit, "D04") then
		for _, enemy in ipairs(collectAllies(battle, unit, 45, originalMeleeV8)) do
			if anchoredInRange(enemy, target) then
				M.extra(battle, unit, target, (unit.dmg or 0) * M.value(unit, "D04") / 100)
				break
			end
		end
	end
	if M.has(unit, "H05") and action.travel then
		for _, enemy in ipairs(collectEnemies(battle, target, 40)) do
			if enemy ~= target and not action.hits[enemy] and sameLaneOrRift(unit, enemy) then
				spawnCard(battle, unit, enemy, (unit.dmg or 0) * M.value(unit, "H05") / 100)
				break
			end
		end
	end
	if M.has(unit, "S06") then
		for _, enemy in ipairs(collectEnemies(battle, target, math.sqrt(1450))) do
			local tx, ty = M.groundPoint(target, battle)
			local ex, ey = M.groundPoint(enemy, battle)
			local forward = (ex - tx) * ((unit._attackFacing or unit.facing or sideSign(unit)) < 0 and -1 or 1)
			if not action.hits[enemy] and forward > 0 and forward <= 35 and math.abs(ey - ty) <= 15 then
				action.extras[enemy] = true
				M.extra(battle, unit, enemy, (unit.dmg or 0) * M.value(unit, "S06") / 100)
				break
			end
		end
	end
	if M.has(unit, "S12") then
		for _, enemy in ipairs(collectEnemies(battle, unit, math.huge)) do
			local dx = ((enemy.x or 0) - (unit.x or 0)) * ((unit._attackFacing or unit.facing or sideSign(unit)) < 0 and -1 or 1)
			if not action.hits[enemy] and not action.extras[enemy] and dx >= 0 and dx / math.max(0.001, groundDistance(unit, enemy)) < math.cos(math.pi / 6) and M.basicContact(battle, unit, enemy) then
				action.extras[enemy] = true
				M.extra(battle, unit, enemy, (unit.dmg or 0) * M.value(unit, "S12") / 100)
				break
			end
		end
	end
	if (action.capacity or 1) > 1 then
		addExtraTarget(battle, unit, action, "W14", (unit.dmg or 0) * M.value(unit, "W14") / 100)
	end
	for attacker, entry in pairs(action.j04 or {}) do
		if isAlive(entry.target) and canAct(attacker) and canAct(unit) and sameLaneOrRift(attacker, unit) and groundDistance(attacker, unit) <= 45 then
			spawnCard(battle, attacker, entry.target, entry.amount, unit, "JesterCard")
		end
	end
end

function M.finishSkill(battle, unit, cast)
	if not cast or cast.effectsFinished then
		return
	end
	cast.effectsFinished = true
	if not isAlive(unit) then
		return
	end
	if (cast.capacity or 1) > 1 then
		addExtraTarget(battle, unit, cast, "W14", (unit.dmg or 0) * M.value(unit, "W14") / 100)
	end
	if cast.multiShot then
		addExtraTarget(battle, unit, cast, "A11", M.originalShot(unit, cast) * M.value(unit, "A11") / 100)
	end
end

function M.skillTargets(battle, unit, targets, capacity, contains, multiShot)
	if not M.isV8Family(unit, battle) then
		return
	end
	local cast = stateOf(unit).cast
	if not cast then
		return
	end
	cast.targets = targets
	cast.capacity = capacity or 1
	cast.contains = contains
	cast.multiShot = multiShot
end

function M.afterDamage(battle, unit, target, amount, opts)
	if not M.isV8Family(unit, battle) then
		return impl.afterDamage(battle, unit, target, amount, opts)
	end
	amount = M.actualLoss(battle, target, amount, opts)
	if not battle._awakening or not unit or amount <= 0 or not isDirectDamageV8(opts) then
		return
	end
	stateOf(target).combatHurt = true
	stateOf(target).lastHurtSource = unit
	local action = currentSkillAction(unit, opts)
	if not action or action.confused then
		return
	end
	if opts.basicAttack and not action.firstVictim and action.target ~= target and (not action.target or not action.hits[action.target]) and not isAlive(action.target) then
		action.target = target
	end
	local firstHit = not action.hits[target]
	action.hits[target] = true
	action.success = true
	if opts.basicAttack then
		if not action.firstVictim then
			action.firstVictim = target
		end
		if isRosterUnit(unit) and action.firstVictim == target then
			action.j04 = action.j04 or {}
			for _, ally in ipairs(battle.allies or {}) do
				if canAct(ally) and isRosterUnit(ally) and M.has(ally, "J04") and collectAllies(battle, ally, 45, function(candidate)
					return symOf(candidate) ~= symOf(ally)
				end)[1] == unit then
					local entry = action.j04[ally] or { amount = 0, target = target }
					action.j04[ally] = entry
					entry.amount = entry.amount + amount * M.value(ally, "J04") / 100
				end
			end
		end
		if firstHit then
			local attackerState = stateOf(unit)
			attackerState.firstEnemies = attackerState.firstEnemies or {}
			attackerState.firstEnemies[target] = true
			if (action.h13Targets and action.h13Targets[target] or not action.h13Targets and action.h13 and action.target == target) and M.has(unit, "H13") then
				M.knock(battle, unit, target, 15)
			end
		end
		if not firstHit or action.target ~= target then
			return
		end
		if M.has(unit, "M12") and isAlive(target) then
			addCharge(target, "M12", M.value(unit, "M12"), unit)
		end
		if M.has(unit, "J02") and isAlive(target) then
			addCharge(target, "J02", M.value(unit, "J02"), unit)
		end
		if M.has(unit, "J08") and isAlive(target) and not isBoss(target) and not stateOf(target).j08Used then
			stateOf(target).j08Used = true
			addCharge(target, "J08", M.value(unit, "J08"), unit)
		end
	elseif isSkillDamageV8(opts) then
		action.directTotals = action.directTotals or {}
		action.directTotals[target] = (action.directTotals[target] or 0) + amount
		action.nativePerTarget = math.max(action.nativePerTarget or 0, action.directTotals[target])
		if M.has(unit, "A13") and not action.followup and isAlive(target) then
			action.followup = true
			spawnCard(battle, unit, target, (unit.dmg or 0) * M.value(unit, "A13") / 100, nil, opts.projectile and opts.projectile.asset)
		end
		if M.has(unit, "A15") and opts.explosion and not action.explosion then
			action.explosion = {
				x = opts.impactX or target.x,
				y = opts.impactY or target.y,
				lane = target.lane,
				_awakeningBattle = battle
			}
			action.radius = opts.explosionRadius or 30
			action.explosionProjectile = opts.projectile
		end
	end
end

function M.explosionStarted(battle, proj, extra)
	if not M.isV8Family(proj.owner, battle) or not proj.battleSkillDamage or not M.has(proj.owner, "A15") then
		return
	end
	local cast = proj.awakeningCast
	if not cast or cast.explosion then
		return
	end
	local bounds = extra and extra.bounds and extra.bounds[2]
	cast.explosion = {
		x = proj.x,
		y = proj.y,
		lane = proj.owner.lane,
		_awakeningBattle = battle
	}
	cast.radius = math.min(bounds and bounds.w or 60, bounds and bounds.h or 60) * (proj.scale or 1) * 0.5
	cast.explosionProjectile = proj
end

function M.explodeAgain(battle, unit, action)
	if not M.isV8Family(unit, battle) then
		return impl.explodeAgain(battle, unit, action)
	end
	if not action or action.a15 or not action.explosion or not isAlive(unit) then
		return
	end
	action.a15 = true
	require("src.ui.effects").awakening_combat.explosion(battle, action.explosion, action.explosionProjectile, math.min(40, action.radius or 40))
	local center = action.explosion
	local radius = math.min(40, action.radius or 40)
	local list = {}
	local dists = {}
	for _, enemy in ipairs(collectEnemies(battle, center, math.huge)) do
		local dist = groundDistance(center, enemy)
		if enemy.colX and enemy.colY and enemy.colW and enemy.colH then
			local px = math.max(enemy.colX, math.min(center.x, enemy.colX + enemy.colW))
			local py = math.max(enemy.colY, math.min(center.y, enemy.colY + enemy.colH))
			dist = math.sqrt((px - center.x) ^ 2 + (py - center.y) ^ 2)
		end
		if dist <= radius then
			list[#list + 1] = enemy
			dists[enemy] = dist
		end
	end
	table.sort(list, function(a, b)
		if dists[a] ~= dists[b] then
			return dists[a] < dists[b]
		end
		return tostring(a.uuid or a._awakeningSerial or "") < tostring(b.uuid or b._awakeningSerial or "")
	end)
	for i = 1, math.min(2, #list) do
		M.extra(battle, unit, list[i], (unit.dmg or 0) * M.value(unit, "A15") / 100)
	end
end

function M.projectile(battle, proj, target)
	if not M.isV8Family(proj and proj.owner, battle) then
		return impl.projectile(battle, proj, target)
	end
	if not battle._awakening or not proj or proj._awakeningInitialized or not proj.owner or proj.awakeningDamage then
		return
	end
	proj._awakeningInitialized = true
	proj._awakeningTarget = target or proj.targetOnly or proj.target or currentTarget(proj.owner)
	local ownerState = stateOf(proj.owner)
	if not proj.basicAttack then
		proj.awakeningCast = proj.awakeningCast or ownerState.cast
	else
		proj.awakeningAction = proj.awakeningAction or ownerState.action
		M.basicRelease(battle, proj.owner)
		if proj.awakeningAction and proj.awakeningAction.confused then
			proj.side = "ally"
			proj.awakeningConfused = true
			proj.targetOnly = proj.awakeningAction.target
		end
	end
	local record = proj.basicAttack and proj.awakeningAction or proj.awakeningCast
	if record then
		record.projectiles = record.projectiles or {}
		record.projectiles[proj] = true
		proj.awakeningOrigin = {
			x = proj.x or 0,
			y = proj.y or 0,
			vx = proj._launchVx or proj.vx or 0,
			vy = proj._launchVy or proj.vy or 0,
			reach = proj.maxTravel or math.sqrt((proj.vx or 0) ^ 2 + (proj.vy or 0) ^ 2) * (proj.life or 2)
		}
		if not proj.basicAttack then
			record.capacity = math.max(record.capacity or 1, proj.maxTargets or 1)
			if proj.asset == "TripleShot" or proj.asset == "TwinBolt" then
				record.multiShot = true
				record.capacity = proj.asset == "TripleShot" and 3 or 2
			end
			record.contains = record.contains or function(candidate)
				for other in pairs(record.projectiles) do
					if M.nativeProjectileArea(battle, other, candidate) then
						return true
					end
				end
				return false
			end
		end
	end
end

function M.projectileLost(battle, proj)
	if not M.isV8Family(proj and proj.owner, battle) then
		return impl.projectileLost(battle, proj)
	end
	if not proj or proj._awakeningLost then
		return
	end
	proj._awakeningLost = true
	local cast = proj.awakeningCast
	if cast and cast.explosionProjectile == proj then
		M.explodeAgain(battle, proj.owner, cast)
	end
end

function M.redirectBasic(battle, unit, target)
	if not M.isV8Family(unit, battle) then
		return impl.redirectBasic(battle, unit, target)
	end
	if not canAct(unit) or isBoss(unit) then
		return target
	end
	local p = takeCharge(unit, "J08")
	if p <= 0 then
		return target
	end
	for _, enemy in ipairs(collectEnemies(battle, unit, math.huge)) do
		if enemy ~= unit and M.basicContact(battle, unit, enemy) then
			stateOf(unit).redirect = { target = enemy, p = p }
			return enemy
		end
	end
	return target
end

function M.confusedMultiplier(unit, opts)
	local action = unit and (opts and opts.awakeningAction or stateOf(unit).action)
	return action and action.confused and (action.confusedPercent or 100) / 100 or 1
end

function M.confusedDamage(battle, unit, opts)
	if M.isV8Family(unit, battle) and opts and (opts.awakeningDamage or opts.indirect or opts.noProcs) then
		return false
	end
	return impl.confusedDamage(battle, unit, opts)
end

function M.attackPeriod(battle, unit, period)
	if not M.isV8Family(unit, battle) then
		return impl.attackPeriod(battle, unit, period)
	end
	return period / (M.isV10(unit) and (M.has(unit, "A09") and 0.9 or 1) or (M.has(unit, "A08") and 0.92 or 1) * (M.has(unit, "A09") and 0.8 or 1))
end

function M.basicAnimationMultiplier(battle, unit)
	if not M.isV8Family(unit, battle) or isCasting(unit) or not isAttackMotion(unit) or not stateOf(unit).action or stateOf(unit).action.cancelled then
		return 1
	end
	return 1 / M.attackPeriod(battle, unit, 1)
end

function M.attackSpeedMultiplier(battle, unit, mult)
	if not M.isV8Family(unit, battle) then
		return impl.attackSpeedMultiplier(battle, unit, mult)
	end
	local reduction = 0
	if not isBoss(unit) and not unit.aspdImmune and not unit.slowImmune and not unit.ccImmune and not unit.controlImmune then
		for _, ally in ipairs(battle.allies or {}) do
			if M.has(ally, "J01") and canAct(ally) and isRosterUnit(ally) and anchoredInRange(unit, ally) then
				reduction = math.max(reduction, M.value(ally, "J01"))
			end
		end
		if reduction > 0 and isCasting(unit) then
			reduction = 0
		end
	end
	return math.min(mult or 1, 1 - reduction / 100)
end

function M.speed(battle, unit, mult)
	if not M.isV8Family(unit, battle) then
		return impl.speed(battle, unit, mult)
	end
	if not battle._awakening then
		return 1
	end
	local state = stateOf(unit)
	local bonus = (M.isV10(unit, battle) or state.h01) and M.value(unit, "H01") or 0
	if isAlive(state.summonOwner) and (M.isV10(state.summonOwner, battle) or not state.firstBasic) then
		bonus = bonus + M.value(state.summonOwner, "M20")
	end
	local behind = 0
	if unit.side == "ally" and isRosterUnit(unit) and (M.isV10(unit, battle) or state.moving) then
		local cache = battle._awakening.h10Behind
		if not cache or cache.at ~= battleTime(battle) then
			cache = { at = battleTime(battle), of = {} }
			battle._awakening.h10Behind = cache
		end
		for _, ally in ipairs(battle.allies or {}) do
			if M.value(ally, "H10") > 0 and isRosterUnit(ally) and canAct(ally) and (M.isV10(ally, battle) or stateOf(ally).moving) then
				local behindTarget = cache.of[ally]
				if behindTarget == nil then
					behindTarget = pickRearTarget(battle, ally, 45) or false
					cache.of[ally] = behindTarget
				end
				if behindTarget == unit then
					behind = math.max(behind, M.value(ally, "H10"))
				end
			end
		end
	end
	local slow = 0
	if unit.side == "enemy" and not isBoss(unit) and not unit.slowImmune and not unit.ccImmune and not unit.controlImmune then
		for _, ally in ipairs(battle.allies or {}) do
			if isRosterUnit(ally) and canAct(ally) and M.value(ally, "S05") > 0 and sameLaneOrRift(ally, unit) and groundDistance(ally, unit) <= 45 then
				slow = math.max(slow, M.value(ally, "S05"))
			end
		end
	end
	if mult == nil then
		mult = require("src.game.combat").slow_effects.movementMultiplier(unit)
	end
	local base = mult or 1
	return (1 + (bonus + behind) / 100) * math.min(base, 1 - slow / 100) / math.max(0.001, base)
end

function M.guardTarget(battle, unit, target, flag)
	if not M.isV8Family(unit, battle) then
		return impl.guardTarget(battle, unit, target, flag)
	end
	local owner = stateOf(unit).summonOwner
	if flag or not canAct(unit) or not isAlive(owner) or not M.has(owner, "M22") then
		return target
	end
	local best = nil
	for _, ally in ipairs(battle.allies or {}) do
		if isAlive(ally) and stateOf(ally).summonOwner == owner and sameLaneOrRift(owner, ally) and (not best or groundDistance(owner, ally) < groundDistance(owner, best)) then
			best = ally
		end
	end
	if best ~= unit then
		return target
	end
	for _, enemy in ipairs(collectEnemies(battle, owner, math.huge)) do
		if anchoredInRange(enemy, owner) and sameLaneOrRift(unit, enemy) then
			return enemy
		end
	end
	return target
end

M.emergencyGuard = M.guardTarget

function M.summon(battle, unit, summoned)
	if not M.isV8Family(unit, battle) then
		return impl.summon(battle, unit, summoned)
	end
	if not battle._awakening or not summoned.isSummon or summoned.master ~= unit or M.identity(unit) ~= "M04" and M.identity(unit) ~= "M06" and (not M.isV10(unit) or M.identity(unit) ~= "M10") then
		return
	end
	summoned._awakeningBattle = battle
	summoned.awakeningVersion = unit.awakeningVersion or unit.awakening and unit.awakening.version or 10
	local summonedState = stateOf(summoned)
	summonedState.summonOwner = unit
	summonedState.startHP = summoned.maxhp or summoned.hp or 1
	local death = stateOf(unit).summonDeath
	stateOf(unit).summonDeath = nil
	if death and M.has(unit, "M19") then
		local area = battle.area or {}
		local inside = sameLaneOrRift(unit, death) and death.x >= (area.x or -math.huge) and death.x <= (area.x or 0) + (area.w or math.huge) and death.y >= (battle.groundTopY or -math.huge) and death.y <= (battle.groundBotY or math.huge)
		for _, enemy in ipairs(battle.enemies or {}) do
			if isAlive(enemy) and enemy.isCrystalGuardWall and ((enemy.x or 0) - summoned.x) * ((enemy.x or 0) - death.x) < 0 then
				inside = false
			end
		end
		if inside then
			summoned.y, summoned.x = death.y, death.x
		end
		M.shield(battle, summoned, "M19", summonedState.startHP * M.value(unit, "M19") / 100, nil, unit)
	end
end

function M.onDeath(battle, unit)
	if not M.isV8Family(unit, battle) then
		return impl.onDeath(battle, unit)
	end
	if not battle._awakening or stateOf(unit).deathRecorded then
		return
	end
	local state = stateOf(unit)
	state.deathRecorded = true
	state.charges = nil
	state.a27 = nil
	state.focusCount = 0
	state.focusTarget = nil
	if state.action then
		state.action.a27 = nil
		state.action.finished = true
	end
	state.actions = nil
	if state.summonOwner and state.combatHurt and (unit.hp or 0) <= 0 and not unit._summonExpired and isAlive(state.summonOwner) then
		stateOf(state.summonOwner).summonDeath = { x = unit.x, y = unit.y, lane = unit.lane }
	end
end

function M.healCapacity(unit, capacity)
	if not M.isV8Family(unit) then
		return capacity
	end
	return math.max(1, capacity + (M.has(unit, "M18") and 1 or 0) - (capacity >= 2 and M.has(unit, "M15") and 1 or 0))
end

function M.healMultiplier(unit, targets)
	return 1 + ((targets >= 2 and M.value(unit, "M15") or 0) + M.value(unit, "M18") + (unit.skill and unit.skill.kind == "TripleTide" and M.param(unit, "M25", "heal_bonus_pct") or 0)) / 100
end

function M.nativeHeal(battle, healer, target, amount, opts)
	if not M.isV8Family(healer, battle) then
		return impl.nativeHeal(battle, healer, target, amount, opts)
	end
	if require("src.game.unit_abilities").dimensional_duel.separated(battle, healer, target) then
		return 0
	end
	amount = require("src.game.unit_abilities").spell_echo.scaleHeal(battle, healer, target, amount, opts)
	opts = opts or {}
	local healed = math.max(0, amount or 0)
	if opts.multi then
		healed = healed * M.healMultiplier(healer, opts.nativeMaxTargets or healer.skill and healer.skill.maxTargets or 2)
	end
	if opts.root and M.has(healer, "D13") then
		local near = collectAllies(battle, healer, 45, function(candidate)
			return candidate.hp < candidate.maxhp
		end, true)[1]
		if near then
			healed = healed - M.heal(battle, near, healed * M.value(healer, "D13") / 100, healer, "D13")
		end
	end
	local context = {}
	local golem = require("src.game.combat").guardian_golem.heal(battle, target, healed, nil, context, healer)
	local remaining = math.max(0, healed - golem - (opts.overflowUsed or 0) - (context.overflowUsed or 0))
	if remaining > 0 and M.has(healer, "M14") then
		opts.awakeningOverflow = opts.awakeningOverflow or {}
		if not opts.heal_event_id or not opts.awakeningOverflow[opts.heal_event_id] then
			local found = collectAllies(battle, healer, 45, function(candidate)
				return candidate ~= healer and candidate.hp < candidate.maxhp
			end, true)[1]
			if found then
				M.heal(battle, found, remaining * M.value(healer, "M14") / 100, healer, "M14")
			end
			if opts.heal_event_id then
				opts.awakeningOverflow[opts.heal_event_id] = true
			end
		end
	end
	return healed
end

function M.healTransfer(battle, unit, ring, target, amount)
	if not M.isV8Family(unit, battle) then
		return impl.healTransfer(battle, unit, ring, target, amount)
	end
	local transfer = ring and ring.awakeningTransfer
	if transfer and isAlive(transfer.target) and sameLaneOrRift(unit, transfer.target) then
		return M.heal(battle, transfer.target, amount * M.healMultiplier(unit, unit.skill and unit.skill.maxTargets or 3) * M.value(unit, "M13") / 100, unit, "M13")
	end
	return 0
end

function M.skillAim(battle, unit, target, a4, a5, a6, a7, a8, a9)
	if M.isV8Family(unit, battle) then
		return target
	end
	return impl.skillAim(battle, unit, target, a4, a5, a6, a7, a8, a9)
end

function M.skillScale(unit)
	return M.isV8Family(unit) and 1 + M.value(unit, "M08") / 100 or 1
end

function M.burnStart(battle, unit, target, burn)
	if not M.isV8Family(unit, battle) then
		return impl.burnStart(battle, unit, target, burn)
	end
	if not battle or not M.has(unit, "W16") or burn.awakeningDerived then
		return
	end
	if M.isV10(unit, battle) and burn.source ~= unit then
		return
	end
	local cast = stateOf(unit).cast
	if not cast or cast.burnSpread then
		return
	end
	cast.burnOrigins = cast.burnOrigins or {}
	cast.burnOrigins[#cast.burnOrigins + 1] = { target = target, burn = burn }
end

function M.bleedBurst(battle, unit, target)
	if not M.isV8Family(unit, battle) then
		return impl.bleedBurst(battle, unit, target)
	end
	local bleed = target and target._bleed
	if not bleed or bleed.source ~= unit or not M.has(unit, "S14") or bleed.awakeningCompressed then
		return
	end
	bleed.awakeningCompressed = true
	bleed.dmg = (bleed.dmg or 0) * (1 + M.value(unit, "S14") / 100)
	bleed.dur = (bleed.dur or 0) * 0.5
	bleed.t = (bleed.t or 0) * 0.5
	bleed.tickInterval = (bleed.tickInterval or 0.5) * 0.5
	bleed.nextTick = (bleed.nextTick or 0.5) * 0.5
end

function M.coreExpired(battle, proj)
	if not M.isV8Family(proj.owner, battle) then
		return impl.coreExpired(battle, proj)
	end
	local owner = proj.owner
	if not isAlive(owner) or not M.has(owner, "M11") or proj.awakeningExpired then
		return
	end
	proj.awakeningExpired = true
	local cx = (proj.x or 0) + 16
	local cy = (proj.y or 0) + 6
	local list = {}
	local dists = {}
	for _, enemy in ipairs(collectEnemies(battle, owner, math.huge)) do
		local distSq = ((enemy.x or 0) - cx) ^ 2 + ((enemy.y or 0) - cy) ^ 2
		if distSq <= 1600 then
			list[#list + 1] = enemy
			dists[enemy] = distSq
		end
	end
	table.sort(list, function(a, b)
		if dists[a] ~= dists[b] then
			return dists[a] < dists[b]
		end
		return tostring(a.uuid or a._awakeningSerial or "") < tostring(b.uuid or b._awakeningSerial or "")
	end)
	for i = 1, math.min(2, #list) do
		M.extra(battle, owner, list[i], (owner.dmg or 0) * M.value(owner, "M11") / 100)
	end
end

function M.sealApplied(battle, unit, target)
	if not M.isV8Family(unit, battle) then
		return impl.sealApplied(battle, unit, target)
	end
	if not target or target.side ~= "ally" then
		return
	end
	local state = stateOf(unit)
	state.seals = state.seals or {}
	local frost = target.skill and (target.skill.kind == "FrostSpike" or target.skill.kind == "GlacialShatter")
	state.seals[target] = {
		silence = not frost and (unit._condemningSealT or 0) > 0,
		freeze = frost and (unit._frostSpikeFreezeT or 0) > 0,
		expires = battleTime(battle) + (frost and (unit._frostSpikeFreezeT or 0) or unit._condemningSealT or 0)
	}
end

function M.charm(battle, unit, target, apply, extra)
	if not M.isV8Family(unit, battle) then
		return impl.charm(battle, unit, target, apply)
	end
	if not battle or not battle._awakening then
		return
	end
	local state = stateOf(target)
	if apply then
		state.charmOwner = unit
		target._awakeningBattle = battle
	else
		local owner = state.charmOwner
		state.charmOwner = nil
		if extra and owner == unit and isAlive(unit) and isAlive(target) then
			M.extra(battle, unit, target, (unit.dmg or 0) * M.value(unit, "J12") / 100)
		end
	end
end

function M.charmFallbackTarget(battle, unit, filter)
	if not M.isV8Family(unit, battle) or not M.has(unit, "J11") then
		return nil
	end
	for _, enemy in ipairs(collectEnemies(battle, unit, math.huge)) do
		if not filter or filter(enemy, unit, battle) then
			return enemy
		end
	end
end

function M.charmFallback(battle, unit, filter, extra)
	if not M.isV8Family(unit, battle) then
		return impl.charmFallback(battle, unit, filter, extra)
	end
	if not M.has(unit, "J11") then
		return false
	end
	for _, enemy in ipairs(collectEnemies(battle, unit, math.huge)) do
		if not filter or filter(enemy, unit, battle) then
			if battle._awakeningDamage then
				battle._awakeningDamage(enemy, (unit.dmg or 0) * M.value(unit, "J11") / 100, unit, nil, {
					battleSkillDamage = true,
					basicAttack = false
				})
			end
			unit.skill.cdT = 0
			unit.skill.ready = false
			return true
		end
	end
	return false
end

function M.courier(battle, proj)
	if not M.isV8Family(proj.owner, battle) then
		return impl.courier(battle, proj)
	end
	local owner = proj.owner
	if not owner or not proj.ferretCourier or proj.awakeningCourierBound then
		return
	end
	proj.awakeningCourierBound = true
	proj.ferretMoveSpeed = (proj.ferretMoveSpeed or 84) * (1 + M.value(owner, "J13") / 100)
	if M.has(owner, "J14") then
		local delivered = {}
		for _, target in ipairs(proj.ferretCourierTargets or {}) do
			delivered[target] = true
		end
		for _, candidate in ipairs(collectAllies(battle, owner, math.huge, function(candidate)
			return symOf(candidate) ~= "J" and not delivered[candidate] and candidate.skill and (candidate.skill.cd or 0) > 0 and candidate.skill.kind ~= "VictorySignal" and require("src.game.unit_abilities").ferret_courier.isValidTarget(owner, candidate)
		end)) do
			proj._awakeningOriginalDeliveries = proj.ferretMaxDeliveries or 2
			proj.ferretMaxDeliveries = proj._awakeningOriginalDeliveries + 1
			proj.ferretCourierTargets[#proj.ferretCourierTargets + 1] = candidate
			proj._awakeningDelivery = candidate
			break
		end
	end
end

function M.deliver(battle, proj, target, reduceFn)
	if not M.isV8Family(proj.owner, battle) then
		return impl.deliver(battle, proj, target, reduceFn)
	end
	if proj._awakeningDelivery == target then
		return reduceFn(target, (proj.ferretCooldownReduction or 2) * M.value(proj.owner, "J14") / 100)
	end
	return reduceFn(target, proj.ferretCooldownReduction or 2)
end

function M.update(battle, dt)
	if not M.isV8Family(nil, battle) then
		return impl.update(battle, dt)
	end
	if not battle._awakening or battle.mode ~= "battle" or (battle.timeStopT or 0) > 0 or battle._judgementIntroLockActive then
		return
	end
	battle._awakening.time = battleTime(battle) + dt
	for _, team in ipairs({ battle.allies or {}, battle.enemies or {} }) do
		for index, unit in ipairs(team) do
			unit._awakeningBattle = battle
			unit._awakeningSerial = unit._awakeningSerial or index
			local state = stateOf(unit)
			if isAlive(unit) then
				if state.deathRecorded then
					state.deathRecorded = nil
				end
				if unit.side == "enemy" then
					require("src.game.combat").retaliation_sigil.observeEnemy(battle, unit)
				end
				local gx, gy = M.groundPoint(unit, battle)
				local dist = state.groundX and math.sqrt((gx - state.groundX) ^ 2 + (gy - state.groundY) ^ 2) or 0
				state.groundMoving = dist > 0.01
				local mobile = state.groundMoving and canAct(unit) and not unit._kb and not unit._posLerp and not unit._jump and not unit.lift and not unit._dimensionalPocket and not unit._awakeningTeleported
				unit._awakeningTeleported = nil
				local target = currentTarget(unit)
				state.moving = mobile and isAlive(target) and groundDistance(unit, target) <= groundDistance({ x = state.groundX, y = state.groundY, _awakeningBattle = battle }, target) + 0.001
				if state.moving then
					state.travel = (state.travel or 0) + dist
				end
				state.groundY, state.groundX = gy, gx
				if M.has(unit, "W10") and not state.w10 and canAct(unit) then
					local near = collectAllies(battle, unit, 40, function(candidate)
						if candidate.hp > candidate.maxhp * 0.35 then
							return false
						end
						local shield = stateOf(candidate).shields and stateOf(candidate).shields.W10
						return not shield or shield.expires < battleTime(battle) or shield.amount < (stateOf(candidate).startHP or candidate.maxhp) * M.value(unit, "W10") / 100
					end, true)[1]
					if near and M.shield(battle, near, "W10", (stateOf(near).startHP or near.maxhp) * M.value(unit, "W10") / 100, nil, unit) > 0 then
						state.w10 = true
					end
				end
				local defending = isBlocking(unit)
				if state.defending and not defending and M.has(unit, "S13") then
					addCharge(unit, "S13", M.value(unit, "S13"))
				end
				state.defending = defending
				for owner, seal in pairs(state.seals or {}) do
					if not isAlive(owner) or (seal.expires or math.huge) <= battleTime(battle) or not (seal.silence and 0 < (unit._condemningSealT or 0) or seal.freeze and 0 < (unit._frostSpikeFreezeT or 0)) then
						state.seals[owner] = nil
					end
				end
				local action = state.action
				if action and action.released and not action.finished and not isAttackMotion(unit) then
					local anyAlive = false
					for proj in pairs(action.projectiles or {}) do
						if proj.alive ~= false then
							anyAlive = true
						end
					end
					if not anyAlive then
						M.finishBasic(battle, unit, action)
					end
				end
				for i = #(state.actions or {}), 1, -1 do
					local entry = state.actions[i]
					local anyAlive = false
					for proj in pairs(entry.projectiles or {}) do
						if proj.alive ~= false then
							anyAlive = true
						end
					end
					if not anyAlive then
						M.finishBasic(battle, unit, entry)
						table.remove(state.actions, i)
					end
				end
				local cast = state.cast
				if cast then
					if cast.burnOrigins and not cast.burnSpread then
						for _, origin in ipairs(cast.burnOrigins) do
							for _, enemy in ipairs(collectEnemies(battle, origin.target, 40)) do
								if enemy ~= origin.target and not enemy._flameEruptionBurn then
									local burn = origin.burn
									enemy._flameEruptionBurn = {
										awakeningDerived = true,
										t = burn.t,
										tickT = burn.tickT,
										visualT = burn.visualT,
										source = unit,
										damage = burn.damage * M.value(unit, "W16") / 100,
										awakeningSpread = M.isV10(unit, battle) or nil
									}
									cast.burnSpread = true
									break
								end
							end
							if cast.burnSpread then
								break
							end
						end
						cast.burnOrigins = nil
					end
					if not isCasting(unit) and state.wasCasting then
						cast.finished = true
					end
					if cast.finished or cast.success and not isCasting(unit) then
						local anyActive = false
						for proj in pairs(cast.projectiles or {}) do
							if proj.alive ~= false and not proj.finished then
								anyActive = true
							end
						end
						if not anyActive then
							M.finishSkill(battle, unit, cast)
							if cast.explosion then
								M.explodeAgain(battle, unit, cast)
							end
						end
					end
				end
				for i = #(state.casts or {}), 1, -1 do
					local entry = state.casts[i]
					local anyActive = false
					for proj in pairs(entry.projectiles or {}) do
						if proj.alive ~= false and not proj.finished then
							anyActive = true
						end
					end
					if not anyActive then
						M.finishSkill(battle, unit, entry)
						if entry.explosion then
							M.explodeAgain(battle, unit, entry)
						end
						table.remove(state.casts, i)
					end
				end
				state.wasCasting = isCasting(unit)
				if state.focusTarget and not isAlive(state.focusTarget) then
					state.focusCount = 0
					state.focusTarget = nil
				end
				M.filterKnockback(battle, unit)
			else
				M.onDeath(battle, unit)
			end
		end
	end
	for _, proj in ipairs(battle.projectiles or {}) do
		if proj.awakeningCard then
			M.updateCard(battle, proj, dt)
		elseif proj.alive ~= false then
			M.projectile(battle, proj)
		else
			M.projectileLost(battle, proj)
		end
	end
end

function M.applyStatPreview(stats, unit, battle)
	if not M.isV8Family(unit, battle) or M.stage(unit) == 0 then
		return
	end
	local view = battle or { allies = {} }
	if battle and battle.mode ~= "battle" then
		view = {
			allies = battle.rosterUnits or {},
			enemies = {},
			awakeningVersion = battle.awakeningVersion
		}
	end
	stats.distance = M.basicRange(view, unit, nil, stats.distance or unit.distance or 0)
	local period = 1 / M.attackPeriod(view, unit, 1)
	stats.aspd = (stats.aspd or 0) * period
	if period < 1 then
		stats.aspdDebuffActive = true
	end
	stats.awakeningReduction = unit._awakening and unit._awakening.directReduction or 0
end
end

do
local impl = {}
for key, fn in pairs(M) do
	if type(fn) == "function" then
		impl[key] = fn
	end
end

M.valuesV10 = {}
for id, value in pairs(M.valuesV8) do
	M.valuesV10[id] = value
end
for id, cand in pairs(M.data.catalogs[10].candidates) do
	if cand.values then
		M.valuesV10[id] = cand.values
	else
		for pk, pv in pairs(cand.params or {}) do
			if type(pv) == "table" and type(pv[1]) == "number" then
				M.valuesV10[id] = pv
				break
			end
		end
	end
end
function M.param(unit, id, key, fallback)
	if not M.isV10(unit) or not M.has(unit, id) then
		return fallback or 0
	end
	local value = M.data.catalogs[10].candidates[id].params[key]
	if type(value) == "table" then
		value = value[M.level(unit, id)]
	end
	if value == nil then
		return fallback or 0
	end
	return value
end

function M.runtime(unit)
	local base = unit and unit.primarySkillDef and unit.primarySkillDef.runtime or {}
	if not M.isV10(unit) or M.stage(unit) == 0 then
		return base
	end
	local key = table.concat(unit.awakening.selected, ",") .. ":" .. M.stage(unit)
	local cached = unit._awakeningRuntime
	if cached and cached.base == base and cached.key == key then
		return cached.value
	end
	local out = {}
	for k, v in pairs(base) do
		out[k] = v
	end
	local function apply(id, overrides)
		if M.has(unit, id) then
			for k, v in pairs(overrides) do
				out[k] = v
			end
		end
	end
	local function paramOf(id, key2)
		return M.param(unit, id, key2)
	end
	apply("W19", { maxTargets = 4 })
	apply("W23", { radius = (base.radius or 90) * (1 + paramOf("W23", "radius_bonus_pct") / 100) })
	apply("A19", { maxTargets = 5, dmgMul = paramOf("A19", "target_atk_pct") / 100 })
	apply("A20", { maxTargets = 1 })
	if M.has(unit, "A21") then
		local div = 1 + paramOf("A21", "motion_speed_bonus_pct") / 100
		out.animationSpeed = (base.animationSpeed or 0.09) / div
		out.gap = (base.gap or 0.16) / div
		out.fall = (base.fall or 0.55) / div
	end
	apply("A26", { maxTargets = 1, dmgMul = paramOf("A26", "single_target_atk_pct") / 100, shotMuls = { paramOf("A26", "single_target_atk_pct") / 100 } })
	apply("S17", { maxTargets = 1, dmgMul = paramOf("S17", "target_atk_pct") / 100 })
	apply("S26", { maxTargets = 1, dmgMul = paramOf("S26", "primary_atk_pct") / 100 })
	if M.has(unit, "M29") or M.has(unit, "M30") then
		out.steps = {}
		for i, step in ipairs(base.steps or {}) do
			out.steps[i] = (M.has(unit, "M29") and base.steps[#base.steps - i + 1] or step) * (M.has(unit, "M30") and 0.75 or 1)
		end
		apply("M30", { maxTargets = 4, beams = 4 })
		out.awakeningVariant = true
		out.awakeningReverse = M.has(unit, "M29")
	end
	apply("M32", { maxTargets = 1, maxOrbs = 1, dmgMul = paramOf("M32", "single_target_skill_atk_pct") / 100 })
	apply("M33", { maxTargets = 1, ratio = paramOf("M33", "mirror_power_pct") / 100 })
	apply("M34", { cooldown = paramOf("M34", "cooldown_sec") })
	apply("M35", { cooldown = paramOf("M35", "cooldown_sec") })
	apply("H16", { horseCount = 5, maxTargets = 5 })
	apply("H18", { aspdBonus = paramOf("H18", "signal_aspd_pct") / 100 })
	apply("H23", { maxTargets = 1 })
	apply("H24", { cageHp = paramOf("H24", "cage_maxhp_pct") / 100 })
	apply("H25", { maxTargets = 3, dmgMul = paramOf("H25", "target_atk_pct") / 100 })
	apply("D20", { duration = paramOf("D20", "shrink_duration_sec") })
	apply("D22", { maxTargets = 2, dmgMul = paramOf("D22", "target_atk_pct") / 100 })
	apply("D27", { reach = (base.reach or 34) * (1 + paramOf("D27", "landing_reach_bonus_pct") / 100) })
	apply("W27", { maxTargets = 2, dmgMul = paramOf("W27", "first_slash_atk_pct") / 100, extraDmgMul = paramOf("W27", "second_slash_atk_pct") / 100 })
	apply("W30", { maxTargets = (base.maxTargets or 3) + 1, duration = paramOf("W30", "sword_duration_sec") })
	unit._awakeningRuntime = { base = base, key = key, value = out }
	return out
end

function M.liveCooldown(unit, def)
	def = def or unit and unit.primarySkillDef
	local cd = tonumber(def and def.cooldown)
	if not unit or not cd or cd <= 0 or def.activationType ~= "active" then
		return def and def.cooldown
	end
	cd = tonumber(M.runtime(unit).cooldown) or cd
	local mul = rawget(_G, "__slotGetSkillCooldownMul")
	if type(mul) == "function" then
		cd = cd * (tonumber(mul(unit)) or 1)
	end
	return math.floor(cd * 10 + 0.5) / 10
end

function M.prepare(unit)
	if not M.isV10(unit) or not unit.skill then
		return
	end
	local rt = M.runtime(unit)
	local skill = unit.skill
	for _, field in ipairs({ "dmgMul", "maxTargets", "radius", "horseCount", "aspdBonus", "animationSpeed" }) do
		if rt[field] ~= nil then
			skill[field] = rt[field]
		end
	end
	local oldCd = tonumber(skill.cd)
	local oldCdT = tonumber(skill.cdT)
	if rt.cooldown ~= nil then
		skill.cd = rt.cooldown
	end
	if _G.__slotApplySkillCooldownOption then
		_G.__slotApplySkillCooldownOption(unit)
	end
	if rt.cooldown ~= nil and oldCd and oldCdT and tonumber(skill.cd) and skill.cd ~= oldCd then
		skill.cdT = math.max(0, skill.cd - math.max(0, oldCd - oldCdT))
	end
	if rt.duration ~= nil then
		skill.dur = rt.duration
	end
end

function M.beginBattle(battle)
	impl.beginBattle(battle)
	if M.isV10(nil, battle) then
		for _, ally in ipairs(battle.allies or {}) do
			ally._awakeningOpeningFlurry = nil
			M.prepare(ally)
		end
	end
end

function M.canMoveTarget(unit)
	return unit and not isBoss(unit) and not unit.knockbackImmune and not unit.ccImmune and not unit.controlImmune and not unit.pullImmune and not unit.isCrystalGuardWall
end

function M.pull(battle, source, target, amount)
	if not isAlive(target) or not M.canMoveTarget(target) or amount <= 0 then
		return
	end
	local dx = (source.x or 0) - (target.x or 0)
	local dy = (source.y or 0) - (target.y or 0)
	local len = math.sqrt(dx * dx + dy * dy)
	if len <= 1 then
		return
	end
	target._kb = { height = 0, waveHop = true, t = 0, dur = 0.3, dist = math.min(amount, len - 1), dirX = dx / len, dirY = dy / len }
end

function M.ownedMark(unit, target, kind)
	if not target then
		return false
	end
	if kind == "cannon" then
		return target._shatterCannon and target._shatterCannon.source == unit and (target._shatterCannon.t or 0) > 0
	end
	if kind == "shrink" then
		return target._shrinkRay and target._shrinkRay.source == unit
	end
end

function M.basicBonus(battle, unit, target, opts)
	local bonus = impl.basicBonus(battle, unit, target, opts)
	if not M.isV10(unit, battle) then
		return bonus
	end
	if M.ownedMark(unit, target, "cannon") then
		bonus = bonus + M.param(unit, "A16", "basic_damage_bonus_pct") / 100
	end
	if not unit._salvationUsed then
		bonus = bonus + M.param(unit, "A25", "basic_damage_bonus_pct") / 100
	end
	if M.ownedMark(unit, target, "shrink") then
		bonus = bonus + M.param(unit, "D21", "marked_basic_bonus_pct") / 100
	end
	local owner = stateOf(unit).summonOwner
	if isAlive(owner) and currentTarget(owner) == target then
		bonus = bonus + M.param(owner, "M36", "command_target_basic_damage_bonus_pct") / 100
	end
	return bonus
end

function M.skillBonus(unit, target, opts)
	if not M.isV10(unit) or not opts or opts.awakeningDamage or opts.indirect or opts.dot or opts.basicAttack then
		return 0
	end
	local kind = unit.skill and unit.skill.kind
	local total = 0
	local function add(id, key, cond)
		if cond then
			total = total + M.param(unit, id, key)
		end
	end
	add("W22", "skill_direct_bonus_pct", kind == "CombustionBlast")
	add("A20", "skill_damage_bonus_pct", opts.arrowRain)
	add("A21", "skill_damage_bonus_pct", opts.arrowRain)
	add("S21", "unpullable_primary_direct_bonus_pct", opts.chainSpear and not M.canMoveTarget(target))
	add("M26", "skill_damage_bonus_pct", kind == "TripleTide")
	add("M29", "total_ray_damage_bonus_pct", kind == "AbyssalRay")
	add("M30", "total_ray_damage_bonus_pct", kind == "AbyssalRay")
	add("H16", "skill_damage_bonus_pct", kind == "CallOfThePlains")
	add("H21", "opening_damage_bonus_pct", opts.awakeningOpeningFlurry)
	add("D17", "skill_damage_bonus_pct", kind == "JudgmentsRadiance")
	add("D19", "second_hit_bonus_pct", opts.awakeningGlacialSecond)
	add("S24", "first_spear_bonus_pct", opts.awakeningFirstSpear)
	add("S25", "extra_spear_damage_bonus_pct", opts.awakeningExtraSpear)
	add("D24", "opening_damage_bonus_pct", opts.heavensJudgment == 1)
	add("D26", "landing_damage_bonus_pct", opts.awakeningDescentSlam)
	return total
end
function M.spreadBasicBurn(battle, unit, target, burn)
	if not M.isV10(unit, battle) or not M.has(unit, "W16") or not burn or burn.source ~= unit or burn.awakeningSpread or (burn.t or 0) <= 0 then
		return
	end
	for _, enemy in ipairs(collectEnemies(battle, target, 40)) do
		if enemy ~= target and not enemy._flameEruptionBurn then
			enemy._flameEruptionBurn = {
				awakeningSpread = true,
				awakeningDerived = true,
				t = burn.t,
				tickT = burn.tickT,
				visualT = burn.visualT,
				source = unit,
				damage = burn.damage * M.value(unit, "W16") / 100
			}
			return
		end
	end
end

function M.afterDamage(battle, unit, target, amount, opts)
	impl.afterDamage(battle, unit, target, amount, opts)
	if not M.isV10(unit, battle) or not unit or not target or not opts or opts.awakeningDamage or opts.indirect or opts.dot or opts.burn or opts.bleed or opts.poison or opts.noProcs or amount <= 0 or not battle._awakening then
		return
	end
	local record = opts.basicAttack and (opts.awakeningAction or stateOf(unit).action) or opts.awakeningCast or stateOf(unit).cast
	if not record then
		return
	end
	if opts.basicAttack and record.target == target and not record.v10Basic then
		record.v10Basic = true
		if M.has(unit, "W21") and isAlive(target) then
			local burn = require("src.game.unit_abilities").flame_eruption.applyBurn(target, unit, unit.dmg or 0, false, M.param(unit, "W21", "burn_tick_atk_pct") / 100)
			M.spreadBasicBurn(battle, unit, target, burn)
		end
		if record.a27 then
			M.extra(battle, unit, target, (unit.dmg or 0) * record.a27 / 100)
			record.a27 = nil
		end
	elseif opts.battleSkillDamage or opts.skillDamage then
		if unit.skill and unit.skill.kind == "ConcussionBomb" and M.has(unit, "A18") then
			M.knock(battle, unit, target, M.param(unit, "A18", "knockback_distance"))
		end
		if unit.skill and unit.skill.kind == "SpearCyclone" and M.has(unit, "S19") and (opts.cyclonePulse == nil or opts.cyclonePulse == 1) then
			record.s19 = record.s19 or {}
			if not record.s19[target] then
				record.s19[target] = true
				M.pull(battle, unit, target, M.param(unit, "S19", "pull_distance"))
			end
		end
		if opts.reapersDance then
			M.pull(battle, unit, target, M.param(unit, "D23", "pull_distance_internal"))
		end
		if opts.hollowArrow and not record.a22 then
			record.a22 = true
			M.shield(battle, unit, "A22", (unit.maxhp or 0) * M.param(unit, "A22", "shield_maxhp_pct") / 100, nil, unit)
		end
		if opts.awakeningGlacialSecond and not record.d18 then
			record.d18 = true
			M.shield(battle, unit, "D18", (stateOf(unit).startHP or unit.maxhp or 0) * M.param(unit, "D18", "owner_battle_start_max_hp_shield_pct") / 100, nil, unit)
		end
	end
end

function M.nativeShieldBreak(battle, unit, proj, kind, amount, target, opts)
	if not M.isV10(unit, battle) or kind ~= "RuinTremor" or not M.has(unit, "W25") or proj.awakeningW25 or not target or target.side == unit.side or amount <= 0 or opts and (opts.indirect or opts.awakeningDamage or opts.selfDamage) then
		return
	end
	proj.awakeningW25 = true
	local first = collectEnemies(battle, unit, 40)[1]
	if first then
		M.extra(battle, unit, first, (unit.dmg or 0) * M.param(unit, "W25", "shield_break_atk_pct") / 100)
	end
end

function M.ruinShield(battle, unit, proj)
	if not M.isV10(unit, battle) then
		return
	end
	if proj and proj.origin == "RuinTremor" then
		proj.awakeningW25 = nil
	end
	local first = collectAllies(battle, unit, 45, nil, true)[1]
	if first then
		M.shield(battle, first, "W26", (unit.maxhp or 0) * M.param(unit, "W26", "ally_shield_maxhp_pct") / 100, 3, unit)
	end
end

function M.guardTarget(battle, unit, target, flag)
	if not flag then
		target = M.preferredBasic(battle, unit, target, battle._awakeningValidEnemy)
	end
	local result = impl.guardTarget(battle, unit, target, flag)
	if flag or result ~= target or not M.isV10(unit, battle) or not canAct(unit) then
		return result
	end
	local owner = stateOf(unit).summonOwner
	if isAlive(owner) and M.has(owner, "M36") and isAlive(currentTarget(owner)) and sameLaneOrRift(unit, currentTarget(owner)) then
		return currentTarget(owner)
	end
	return result
end

function M.preferredBasic(battle, unit, target, filter)
	if not M.isV10(unit, battle) or not M.has(unit, "A16") and not M.has(unit, "D21") then
		return target
	end
	for _, enemy in ipairs(collectEnemies(battle, unit, math.huge)) do
		if (M.has(unit, "A16") and M.ownedMark(unit, enemy, "cannon") or M.has(unit, "D21") and M.ownedMark(unit, enemy, "shrink")) and M.basicContact(battle, unit, enemy) and (not filter or filter(enemy, unit, battle)) then
			return enemy
		end
	end
	return target
end

function M.blockKnockback(battle, unit, target)
	if M.isV10(unit, battle) and M.has(unit, "S27") and require("src.game.unit_abilities").lance_extension.extended(unit) then
		return true
	end
	return impl.blockKnockback(battle, unit, target)
end

function M.linkedGuard(battle, unit, target, amount, opts)
	if not M.isV10(unit, battle) or not opts or not opts.basicAttack or opts.awakeningDamage or opts.indirect or amount <= 0 then
		return amount
	end
	local bestAlly, bestCast, bestValue = nil, nil, nil
	for _, ally in ipairs(collectAllies(battle, unit, 45)) do
		local skill = ally.skill
		local cast = skill and skill.counterCast
		if M.has(ally, "S16") and skill.state == "active" and cast and not cast.s16Used and ally.anim and ally.anim.frame == 3 and meleeRange(unit) and collectAllies(battle, ally, 45, meleeRange)[1] == unit then
			local value = (ally.maxhp or 0) * M.param(ally, "S16", "owner_max_hp_absorb_pct") / 100
			if not bestValue or bestValue < value then
				bestAlly, bestCast, bestValue = ally, cast, value
			end
		end
	end
	if bestAlly then
		bestCast.s16Used = true
		return math.max(0, amount - bestValue)
	end
	return amount
end

function M.missingSlashes(battle, unit, filter)
	if not M.isV10(unit, battle) or not M.has(unit, "W28") then
		return 0
	end
	local count = 0
	for _, enemy in ipairs(battle.enemies or {}) do
		if isAlive(enemy) and sameLaneOrRift(unit, enemy) and (not filter or filter(enemy, unit, battle)) then
			count = count + 1
		end
	end
	local rt = M.runtime(unit)
	return math.max(0, (rt.maxTargets or 3) - count) * (rt.extraDmgMul or 0.8) * M.param(unit, "W28", "unused_native_slash_transfer_pct") / 100
end

function M.snipeKill(unit)
	if M.isV10(unit) and M.has(unit, "A27") then
		stateOf(unit).a27 = M.param(unit, "A27", "next_basic_atk_pct")
	end
end

function M.cleanseSignal(battle, unit)
	local maxAllies = M.param(unit, "H19", "max_cleanse_allies")
	if maxAllies <= 0 then
		return
	end
	local ranks = { _condemningSealT = 2, silenceT = 2, stunT = 1, fearT = 3 }
	local entries = {}
	for _, ally in ipairs(battle.allies or {}) do
		if isAlive(ally) and (ally == unit or isRosterUnit(ally)) then
			for _, key in ipairs({ "stunT", "_condemningSealT", "silenceT", "fearT" }) do
				if (ally[key] or 0) > 0 then
					entries[#entries + 1] = { unit = ally, key = key, rank = ranks[key], left = ally[key] }
					break
				end
			end
		end
	end
	table.sort(entries, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		if a.left ~= b.left then
			return b.left < a.left
		end
		local fa = (a.unit.hp or 0) / math.max(1, a.unit.maxhp or 1)
		local fb = (b.unit.hp or 0) / math.max(1, b.unit.maxhp or 1)
		if fa ~= fb then
			return fa < fb
		end
		return tostring(a.unit.uuid or a.unit.rosterIndex or "") < tostring(b.unit.uuid or b.unit.rosterIndex or "")
	end)
	for i = 1, math.min(maxAllies, #entries) do
		entries[i].unit[entries[i].key] = 0
	end
end

function M.temporalSupport(battle, unit, partner, duration)
	if not M.isV10(unit, battle) then
		return
	end
	local amount = (unit.dmg or 0) * M.param(unit, "H27", "shield_atk_pct") / 100
	M.shield(battle, unit, "H27", amount, duration, unit)
	if isAlive(partner) then
		M.shield(battle, partner, "H27", amount, duration, unit)
		local aspd = M.param(unit, "H26", "partner_aspd_pct") / 100
		if aspd > 0 then
			partner._aspdBuff = math.max(partner._aspdBuff or 0, aspd)
			partner._aspdBuffT = math.max(partner._aspdBuffT or 0, duration)
			partner._aspdBuffDur = math.max(partner._aspdBuffDur or 0, duration)
		end
	end
end

function M.judgmentExtra(battle, unit, target, amount)
	if not M.isV10(unit, battle) or not M.has(unit, "D25") then
		return
	end
	for _, enemy in ipairs(collectEnemies(battle, target, 40)) do
		if enemy ~= target and sameLaneOrRift(unit, enemy) then
			M.extra(battle, unit, enemy, (amount or unit.dmg or 0) * M.param(unit, "D25", "secondary_atk_pct") / 100)
			return
		end
	end
end

function M.pathExtra(battle, unit, target, proj, id, key, useTarget)
	local pct = M.param(unit, id, key)
	if not battle or pct <= 0 or proj["awakening" .. id] then
		return
	end
	local sx = proj.awakeningPathX or proj.startX or proj.sx or proj.hx or unit.x or 0
	local sy = proj.awakeningPathY or proj.startY or proj.sy or proj.hy or unit.y or 0
	proj.awakeningPathY, proj.awakeningPathX = sy, sx
	local tx = proj.x or sx
	local ty = proj.y or sy
	if useTarget and target then
		ty = target.colY and target.colY + (target.colH or 0) * 0.5 or target.y or ty
		tx = target.colX and target.colX + (target.colW or 0) * 0.5 or target.x or tx
	end
	local dx = tx - sx
	local dy = ty - sy
	local len = math.sqrt(dx * dx + dy * dy)
	if len < 1 then
		return
	end
	dy = dy / len
	dx = dx / len
	local best, bestDist = nil, nil
	for _, enemy in ipairs(collectEnemies(battle, unit, math.huge)) do
		if enemy ~= target and sameLaneOrRift(unit, enemy) then
			local ex = (enemy.colX and enemy.colX + (enemy.colW or 0) * 0.5 or enemy.x or 0) - sx
			local ey = (enemy.colY and enemy.colY + (enemy.colH or 0) * 0.5 or enemy.y or 0) - sy
			local along = ex * dx + ey * dy
			local perp = math.abs(ex * dy - ey * dx)
			if along > 0 and along <= len and perp <= math.max(8, (enemy.colW or 16) * 0.5) and (not bestDist or along < bestDist) then
				best, bestDist = enemy, along
			end
		end
	end
	if best then
		proj["awakening" .. id] = true
		M.extra(battle, unit, best, (proj.atk or unit.dmg or 0) * pct / 100)
	end
end

function M.projectile(battle, proj, dt)
	impl.projectile(battle, proj, dt)
	if proj and proj.shatterCannon and proj.alive ~= false then
		M.pathExtra(battle, proj.owner, proj.targetOnly, proj, "A17", "extra_target_atk_pct")
	end
end

function M.mirrorCast(battle, unit)
	local seen = {}
	for _, ally in ipairs(collectAllies(battle, unit, 40, function(candidate)
		return symOf(candidate) ~= symOf(unit)
	end)) do
		seen[symOf(ally)] = true
	end
	local count = 0
	for _ in pairs(seen) do
		count = count + 1
	end
	local cast = {
		at = battleTime(battle),
		skill = unit.skill,
		hits = {},
		target = currentTarget(unit),
		symbolBonus = math.min(3, count) * M.value(unit, "M10")
	}
	M.damageActionStart(unit, cast, true, true)
	return cast
end

function M.originalShot(unit, action)
	local kind = unit.skill and unit.skill.kind
	if M.isV10(unit) then
		if kind == "TripleShot" then
			return unit.dmg or 0
		end
		if kind == "GaleBow" then
			return (unit.dmg or 0) * 0.85
		end
		if kind == "ArrowRain" then
			return (unit.dmg or 0) * 0.6
		end
	end
	return action.nativePerTarget or 0
end

function M.defensePierce(battle, unit, opts)
	if not unit or not opts or not opts.basicAttack or not M.isV10(unit, battle) then
		return 0
	end
	if opts.awakeningDamage or opts.indirect or opts.dot or opts.burn or opts.bleed or opts.poison or opts.reflected or opts.crossfireAttack or opts.itemDamage or opts.imprintDamage then
		return 0
	end
	return math.max(0, math.min(1, (M.value(unit, "W17") + M.value(unit, "S11")) / 100))
end

function M.pierceDefense(battle, unit, opts, def, amount)
	def = tonumber(def) or 0
	amount = tonumber(amount) or 0
	if amount <= 0 or def <= amount then
		return amount
	end
	local pierce = M.defensePierce(battle, unit, opts)
	if pierce <= 0 then
		return amount
	end
	return def - (def - amount) * (1 - pierce)
end

function M.slowRelief(unit)
	local battle = unit and unit._awakeningBattle
	if not battle or not battle._awakening or unit.side ~= "ally" or not M.isV10(unit, battle) then
		return 0
	end
	local ward = battle._awakening.m04Ward
	if not ward or ward.at ~= battleTime(battle) then
		ward = { at = battleTime(battle), of = {} }
		battle._awakening.m04Ward = ward
		for _, ally in ipairs(battle.allies or {}) do
			if M.value(ally, "M04") > 0 and isRosterUnit(ally) and canAct(ally) then
				local found = collectAllies(battle, ally, 45, function(candidate)
					return symOf(candidate) ~= symOf(ally)
				end)[1]
				if found then
					ward.of[found] = math.max(ward.of[found] or 0, M.value(ally, "M04"))
				end
			end
		end
	end
	return math.max(0, math.min(1, math.max(M.value(unit, "H09"), ward.of[unit] or 0) / 100))
end

end

return M
