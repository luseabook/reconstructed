-- power.lua (reconstructed from LuaJIT bytecode, stripped/GC64; listing is ground truth)
-- Original: Slotbound-iOS/src/game/power.lua
-- Module: combat-power model. Converts (hp, atk, aspd) into a power score using
--         constants.power baselines, and evaluates a unit's full combat power
--         (periodic attacks, defenses, summons, control effects) plus solvers
--         that invert the power function for one stat at a time.

if jit then
	jit.off(true, true)
end

local constants = require("src.data.constants")

local function getAspdTau()
	return (constants and constants.power or {}).aspdTau or 0.1
end

-- Diminishing-returns attack speed: x / (1 + tau * x)
local function effectiveAspd(aspd)
	local clamped = math.max(0, aspd or 0)

	return clamped / (1 + getAspdTau() * clamped)
end

-- 1 / (1 + tau * x)^2, used to scale the aspd partial derivative
local function aspdCurveFactor(aspd)
	local denom = 1 + getAspdTau() * math.max(0, aspd or 0)

	return 1 / (denom * denom)
end

local function getBaseline()
	local powerCfg = constants and constants.power or {}
	local baseline = powerCfg and powerCfg.baseline or {}

	return {
		alpha = powerCfg.alpha or 0.6,
		betaAtk = powerCfg.betaAtk or 0.7,
		betaASPD = powerCfg.betaASPD or 1.05,
		HP0 = baseline.HP0 or powerCfg.HP0 or 70,
		ATK0 = baseline.ATK0 or powerCfg.ATK0 or 9,
		ASPD0 = baseline.ASPD0 or powerCfg.ASPD0 or 1.5
	}
end

local function getSkillConfig()
	local powerCfg = constants and constants.power or {}
	local skill = powerCfg and powerCfg.skill or {}

	return {
		encounterHorizon = math.max(1, tonumber(skill.encounterHorizon) or 12),
		expectedSecondaryTargetRate = math.max(0, math.min(1, tonumber(skill.expectedSecondaryTargetRate) or 0.45)),
		utilityWeight = math.max(0, tonumber(skill.utilityWeight) or 0.75),
		maxUtilityRatio = math.max(0, tonumber(skill.maxUtilityRatio) or 0.45)
	}
end

-- A profile entry may override a numeric field through a "<name>Field" key:
-- its value is the NAME of a field on the unit to read instead (per the
-- listing, the unit lookup uses entry[fieldKey] itself as the key).
local function fieldValue(unit, entry, name, fallback)
	if type(entry) ~= "table" then
		return fallback
	end

	local fieldKey = name .. "Field"

	if entry[fieldKey] and unit and tonumber(unit[entry[fieldKey]]) ~= nil then
		return tonumber(unit[entry[fieldKey]])
	end

	if tonumber(entry[name]) ~= nil then
		return tonumber(entry[name])
	end

	return fallback
end

local function asList(value)
	if type(value) ~= "table" then
		return {}
	end

	if value[1] ~= nil then
		return value
	end

	return {
		value
	}
end

-- Bisection solver: find delta in [lo, hi] with fn(delta) ~= target.
-- [?] The first argument is accepted (callers pass the current power value)
-- but never used inside, per the listing.
local function solveByBisection(_current, fn, target, lo, hi)
	if target <= 0 then
		return 0
	end

	local doublings = 0

	while doublings < 16 and fn(hi) < target do
		hi = hi * 2
		doublings = doublings + 1

		if hi > 1000000000 then
			break
		end
	end

	if fn(hi) < target then
		return hi
	end

	for _ = 1, 20 do
		local mid = (lo + hi) * 0.5
		local value = fn(mid)

		if math.abs(value - target) <= 0.01 then
			return mid
		end

		if value >= target then
			hi = mid
		else
			lo = mid
		end
	end

	return (lo + hi) * 0.5
end

-- power() may return a table in some builds; take its first element then.
local function firstPowerValue(result)
	if type(result) == "table" and result[1] then
		return result[1]
	end

	return result
end

local M = {}

function M.powerSimple(hp, atk, aspd)
	return math.sqrt(math.max(0, hp or 0) * math.max(0, atk or 0) * effectiveAspd(aspd))
end

function M.computePartials(hp, atk, aspd)
	local hpC = math.max(1e-09, hp or 1)
	local atkC = math.max(1e-09, atk or 1)
	local aspdC = math.max(1e-09, effectiveAspd(aspd))

	return 0.5 * math.sqrt(atkC * aspdC / hpC), 0.5 * math.sqrt(hpC * aspdC / atkC), 0.5 * math.sqrt(hpC * atkC / aspdC) * aspdCurveFactor(aspd)
end

function M.computeBalancedIncrease(hp, atk, aspd, amount, kind)
	local dHp, dAtk, dAspd = M.computePartials(hp, atk, aspd)
	local capW = 15
	local capS = 2
	local capA = 0.2
	local addW = 0
	local addS = 0
	local addA = 0

	if kind == "W" or kind == "warrior" then
		addW = math.max(capW, amount / dHp)
	elseif kind == "S" or kind == "lancer" then
		addS = math.max(capS, amount / dAtk)
	elseif kind == "A" or kind == "archer" then
		addA = math.max(capA, amount / dAspd)
	end

	return addW, addS, addA
end

function M.dps(atk, aspd)
	return math.max(0, atk or 0) * effectiveAspd(aspd)
end

function M.norms(hp, atk, aspd)
	local baseline = getBaseline()

	return math.max(0, hp or 0) / math.max(1e-09, baseline.HP0), math.max(0, atk or 0) / math.max(1e-09, baseline.ATK0), effectiveAspd(aspd) / math.max(1e-09, baseline.ASPD0), baseline
end

function M.power(hp, atk, aspd)
	local hpN, atkN, aspdN, baseline = M.norms(hp, atk, aspd)
	local result = 0

	if hpN > 0 and atkN >= 0 and aspdN >= 0 then
		result = hpN ^ (baseline.alpha or 1) * (atkN ^ (baseline.betaAtk or 1) * aspdN ^ (baseline.betaASPD or 1))
	end

	return 100 * result
end

function M.combatPower(unit, profileArg)
	unit = unit or {}
	profileArg = profileArg or {}

	local skillCfg = getSkillConfig()
	local profile = unit.powerProfile or profileArg.powerProfile or {}

	if type(profile) ~= "table" then
		profile = {}
	end

	local hp = math.max(0, tonumber(profileArg.hp or unit.maxhp or unit.hp or 0) or 0)
	local atk = math.max(0, tonumber(profileArg.atk or unit.dmg or unit.atk or 0) or 0)
	local aspd = tonumber(profileArg.aspd)

	if aspd == nil then
		local atkPeriod = tonumber(unit.atkPeriod)
		local atkTicks = tonumber(unit.atkTicks)

		if atkPeriod and atkPeriod > 0 then
			aspd = 1 / atkPeriod
		elseif atkTicks and atkTicks > 0 then
			aspd = 60 / atkTicks
		else
			aspd = 0
		end
	end

	aspd = math.max(0, aspd or 0)

	local statPower = M.power(hp, atk, aspd)
	local basicDps = atk * aspd
	local bonusDps = 0

	for _, attack in ipairs(asList(profile.periodicAttacks)) do
		local direct = fieldValue(unit, attack, "directMul", fieldValue(unit, attack, "damageMul", 0))
		local splash = fieldValue(unit, attack, "splashMul", 0)
		local splashTargets = math.max(0, fieldValue(unit, attack, "splashTargets", fieldValue(unit, attack, "maxTargets", 0)))
		local secondaryRate = math.max(0, math.min(1, fieldValue(unit, attack, "expectedSecondaryTargetRate", skillCfg.expectedSecondaryTargetRate)))
		local dot = fieldValue(unit, attack, "dotMul", 0)
		local ticks = math.max(0, fieldValue(unit, attack, "ticks", 0))
		local attackPower = atk * math.max(0, direct + splash * splashTargets * secondaryRate + dot * ticks)
		local replacedBasic = 0

		if attack.replacesBasic ~= false then
			replacedBasic = atk * math.max(0, fieldValue(unit, attack, "replacedBasicMul", 1))
		end

		local net = math.max(0, attackPower - replacedBasic)
		local uses = fieldValue(unit, attack, "uses", nil)

		if uses == nil then
			bonusDps = bonusDps + net / math.max(0.1, fieldValue(unit, attack, "cooldown", skillCfg.encounterHorizon))
		else
			bonusDps = bonusDps + net * math.max(0, uses) / math.max(0.1, fieldValue(unit, attack, "horizon", skillCfg.encounterHorizon))
		end
	end

	local offenseRatio = 0

	if basicDps > 0 then
		offenseRatio = math.max(0, bonusDps / basicDps)
	end

	local _, _, _, baseline = M.norms(hp, atk, aspd)
	local offenseMultiplier = (1 + offenseRatio) ^ (baseline.betaAtk or 0.7)
	local effectiveHpMultiplier = 1
	local avoidance = 0

	for _, defense in ipairs(asList(profile.defenses)) do
		local kind = defense.kind

		if kind == "heal" then
			effectiveHpMultiplier = effectiveHpMultiplier + math.max(0, fieldValue(unit, defense, "maxHpFrac", 0)) * math.max(0, fieldValue(unit, defense, "uses", 1)) * math.max(0, math.min(1, fieldValue(unit, defense, "activationRate", 1)))
		elseif kind == "dodge" or kind == "damageReduction" then
			local chance = math.max(0, math.min(0.95, fieldValue(unit, defense, "chance", fieldValue(unit, defense, "reduction", 0))))
			local duration = math.max(0, fieldValue(unit, defense, "duration", 0))
			local interval = fieldValue(unit, defense, "interval", nil)
			local uptime

			if interval and interval > 0 then
				uptime = math.min(1, duration / interval)
			else
				uptime = math.min(1, duration / math.max(0.1, fieldValue(unit, defense, "horizon", skillCfg.encounterHorizon)))
			end

			avoidance = 1 - (1 - avoidance) * (1 - chance * uptime)
		elseif kind == "block" then
			effectiveHpMultiplier = effectiveHpMultiplier + math.max(0, fieldValue(unit, defense, "charges", 0)) * math.max(0, math.min(0.95, fieldValue(unit, defense, "reduction", 0))) * math.max(0, fieldValue(unit, defense, "expectedHitFrac", 0.08))
		end
	end

	if avoidance > 0 then
		effectiveHpMultiplier = effectiveHpMultiplier / math.max(0.05, 1 - avoidance)
	end

	local defenseMultiplier = effectiveHpMultiplier ^ (baseline.alpha or 0.6)
	local summonPower = 0

	for _, summon in ipairs(asList(profile.summons)) do
		summonPower = summonPower + math.max(0, fieldValue(unit, summon, "count", fieldValue(unit, summon, "maxAlive", 0))) * math.max(0, fieldValue(unit, summon, "unitPower", 0)) * math.max(0, math.min(1, fieldValue(unit, summon, "availability", 1))) * (1 + math.max(0, fieldValue(unit, summon, "replacementFactor", 0)))
	end

	local objectivePower = math.max(0, tonumber(profile.objectivePower) or 0)
	local utilityRatio = math.max(0, tonumber(profile.targetPriorityRatio) or 0) + math.max(0, tonumber(profile.utilityRatio) or 0)

	for _, effect in ipairs(asList(profile.controlEffects)) do
		local severity = math.max(0, fieldValue(unit, effect, "severity", 0))
		local duration = math.max(0, fieldValue(unit, effect, "duration", 0))
		local interval = fieldValue(unit, effect, "interval", nil)

		if effect.perBasic == true then
			if aspd > 0 then
				interval = 1 / aspd
			else
				interval = skillCfg.encounterHorizon
			end
		end

		local durationRatio = math.min(1, duration / math.max(0.1, interval or skillCfg.encounterHorizon))
		local targets = math.max(0, fieldValue(unit, effect, "directTargets", 1)) + math.max(0, fieldValue(unit, effect, "secondaryTargets", 0)) * math.max(0, math.min(1, fieldValue(unit, effect, "expectedSecondaryTargetRate", skillCfg.expectedSecondaryTargetRate)))
		local allyWeight = math.max(0, fieldValue(unit, effect, "allyWeight", 1))

		utilityRatio = utilityRatio + skillCfg.utilityWeight * severity * durationRatio * targets * allyWeight
	end

	utilityRatio = math.min(skillCfg.maxUtilityRatio, utilityRatio)

	local calculatedPower = (statPower * offenseMultiplier * defenseMultiplier + summonPower + objectivePower) * (1 + utilityRatio) * math.max(0, tonumber(profile.deliveryMultiplier) or 1)
	local details = {
		statPower = statPower,
		calculatedPower = calculatedPower,
		bonusDps = bonusDps,
		offenseRatio = offenseRatio,
		offenseMultiplier = offenseMultiplier,
		effectiveHpMultiplier = effectiveHpMultiplier,
		defenseMultiplier = defenseMultiplier,
		summonPower = summonPower,
		objectivePower = objectivePower,
		utilityRatio = utilityRatio
	}
	local fixedPower = tonumber(unit.fixedPower)

	if fixedPower ~= nil then
		details.authoredBasePower = fixedPower

		if unit.fixedPowerIncludesSkills == true then
			details.skillContribution = math.max(0, calculatedPower - statPower)
			details.calibratedPower = fixedPower
			details.fixedPowerIncludesSkills = true

			return fixedPower, statPower, details
		end

		if next(profile) ~= nil then
			local skillContribution = math.max(0, calculatedPower - statPower)
			local calibratedPower = fixedPower + skillContribution

			details.skillContribution = skillContribution
			details.calibratedPower = calibratedPower

			return calibratedPower, statPower, details
		end

		return fixedPower, statPower, details
	end

	return calculatedPower, statPower, details
end

function M.solveDeltaHP(hp, atk, aspd, target)
	local base = firstPowerValue(M.power(hp, atk, aspd))

	local function deltaPower(delta)
		return math.max(0, firstPowerValue(M.power(hp + math.max(0, delta), atk, aspd)) - base)
	end

	local hi = math.max(1, (getBaseline().HP0 or 70) * 2)

	return solveByBisection(base, deltaPower, target, 0, hi)
end

function M.solveDeltaATK(hp, atk, aspd, target)
	local base = firstPowerValue(M.power(hp, atk, aspd))

	local function deltaPower(delta)
		return math.max(0, firstPowerValue(M.power(hp, atk + math.max(0, delta), aspd)) - base)
	end

	local hi = math.max(1, (getBaseline().ATK0 or 9) * 2)

	return solveByBisection(base, deltaPower, target, 0, hi)
end

function M.solveDeltaASPD(hp, atk, aspd, target)
	local targetDelta = math.max(0, target or 0)

	if targetDelta <= 0 then
		return 0
	end

	local hpClamped = math.max(0, hp or 0)
	local atkClamped = math.max(0, atk or 0)

	if hpClamped <= 0 or atkClamped <= 0 then
		return 0
	end

	local base = firstPowerValue(M.power(hp, atk, aspd))
	local evolution = constants and constants.evolution or {}
	local aspdGrowth = evolution and evolution.aspdGrowth or {}
	local internalScale = aspdGrowth.internalScale or 1

	if internalScale <= 0 then
		internalScale = 1
	end

	local function deltaPower(delta)
		return math.max(0, firstPowerValue(M.power(hp, atk, aspd + math.max(0, delta))) - base)
	end

	local hi = math.max(0.25, (getBaseline().ASPD0 or 1.5) * 2)
	local solved = solveByBisection(base, deltaPower, targetDelta, 0, hi)
	local cap = aspdGrowth.maxDeltaPerAbsorb or aspdGrowth.maxSolveDelta or 1.2
	local maxDeltaRel = aspdGrowth.maxDeltaRel or 0
	local relCap = 0

	if maxDeltaRel and maxDeltaRel > 0 then
		relCap = maxDeltaRel * math.max(0.05, aspd or 0)
	end

	local effectiveCap = cap

	if relCap > 0 then
		effectiveCap = math.min(cap, relCap)
	end

	effectiveCap = math.max(1e-06, effectiveCap)

	return effectiveCap * math.tanh(solved / effectiveCap) / internalScale
end

return M
