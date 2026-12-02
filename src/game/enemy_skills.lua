-- src/game/enemy_skills.lua
-- Enemy/boss skill definitions: per-kind skill tables (helpers, methods, constants)
-- for the game's boss and elite units. Reconstructed from the stripped LuaJIT
-- bytecode of the Slotbound mobile ports; structure, constants and call order
-- follow the original disassembly exactly.
-- Note: the original was stripped, so local variable names inside function
-- bodies could not be recovered; many body locals keep neutral slotN names.
-- Block-level helper/constant names are reconstructed from usage evidence.
if jit then
	jit.off(true, true)
end

local succubus, clawed_demon, high_demon, hell_warden, hell_enforcer, demon_lord, skeleton_dragon, space_assassin, space_guardian, space_hunter, space_knight, space_cavalry, space_wizard, crescent_raider, crystal_guard, starlight_paladin, star_priestess, dark_lord, doom_dragon, basic_attack_frames, twin_star_lords, star_judge, cosmic_sovereign, orc_arch_shaman, howl_roar, cave_basilisk, spine_tyrant, razorscale, lizard_brute_setup, lizard_guard_marsh

do
	local beginCharm, bodyWidth, charmAnimFrames, charmApproachPoint, charmCycleDuration, charmFrameDuration, charmTriggerFrame, clearCharmState, clearPendingStates, duration, faceTowards, frontGap, hasTimelessImprint, interval, isAlive, isCrowdControlled, isTimeStoppedFor, power, setAnim
	interval = 7
	duration = 1.2
	frontGap = 1
	charmTriggerFrame = 5
	power = require("src.game.power")
	charmAnimFrames = 6
	charmFrameDuration = 0.12
	charmCycleDuration = charmAnimFrames * charmFrameDuration
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and (tonumber(unit.hp) or 0) > 0
	end
	hasTimelessImprint = function(unit)
		local slot1, slot3, slot4, slot5
		slot1 = pairs
		slot3 = unit and unit.imprints or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5 and slot5.id == "timeless" then
				return true
			end
		end

		return false
	end
	isTimeStoppedFor = function(slot0, slot1)
		return slot0 and (tonumber(slot0.timeStopT) or 0) > 0 and not hasTimelessImprint(slot1)
	end
	setAnim = function(unit, slot1, slot2)
		if not unit or not unit.anim then
			return
		end

		if unit.anim.name ~= slot1 then
			unit.anim.name = slot1
			unit.anim.frame = 1
			unit.anim.t = 0
		end

		if slot2 ~= nil then
			unit.anim.frame = math.max(1, math.floor(tonumber(slot2) or 1))
			unit.anim.t = 0
		end
	end
	faceTowards = function(unit, target)
		if not unit or not target then
			return
		end

		local slot2 = (tonumber(target.x) or 0) - (tonumber(unit.x) or 0)

		if math.abs(slot2) > 0.05 then
			unit.facing = slot2 >= 0 and 1 or -1
		end
	end
	isCrowdControlled = function(slot0)
		return slot0 and ((tonumber(slot0.stunT) or 0) > 0 or (tonumber(slot0.fearT) or 0) > 0 or (tonumber(slot0.bindingT) or 0) > 0 or slot0._kb ~= nil)
	end
	clearPendingStates = function(unit)
		local slot1, slot5, slot6
		if not unit then
			return
		end

		slot1 = {}

		for slot5, slot6 in pairs(unit) do
			if type(slot5) == "string" and string.sub(slot5, 1, 8) == "_pending" then
				slot1[#slot1 + 1] = slot5
			end
		end

		for slot5, slot6 in ipairs(slot1) do
			unit[slot6] = nil
		end

		unit.target = nil
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._meleeLoop = false
		unit._casting = false
	end
	bodyWidth = function(slot0)
		return math.max(1, tonumber(slot0 and (slot0._bodyColW or slot0._visWidth)) or 16)
	end
	charmApproachPoint = function(unit, target, slot2)
		local slot3, slot4, slot5, slot6
		slot3 = tonumber(unit and unit.x) or 0
		slot4 = tonumber(unit and unit.y) or 0
		slot5 = tonumber(target and target.x) or 0

		if tonumber(slot2 and slot2.approachSide) ~= -1 and slot6 ~= 1 then
			slot6 = slot3 <= slot5 and 1 or -1

			if slot2 then
				slot2.approachSide = slot6
			end
		end

		return slot3 + slot6 * ((bodyWidth(unit) + bodyWidth(target)) * 0.5 + math.max(0, tonumber(unit and unit.succubusCharmFrontGap) or frontGap)), slot4, slot6
	end
	beginCharm = function(slot0, slot1)
		if not succubus.matches(slot0) or not succubus.canCharm(slot1, slot0) then
			return false
		end

		clearPendingStates(slot0)

		slot0._succubusCharmState = {
			applied = false,
			t = 0,
			target = slot1
		}
		slot0._bossSkillBusy = true
		slot0._bossSkillManualAnim = true

		faceTowards(slot0, slot1)
		setAnim(slot0, "attack2", 1)

		return true
	end
	clearCharmState = function(slot0)
		if not slot0 then
			return
		end

		slot0._succubusCharmState = nil
		slot0._succubusCharmRecovery = nil
		slot0._bossSkillBusy = nil
		slot0._bossSkillManualAnim = nil

		clearPendingStates(slot0)

		if isAlive(slot0) then
			setAnim(slot0, "idle", 1)
		end
	end

	succubus = {}
	succubus.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Succubus" or slot1 == "서큐버스" or slot1 == "서큐버스 (Succubus)" or slot2 == "Succubus" or slot2 == "서큐버스 (Succubus)"
	end
	succubus.currentPower = function (slot0)
		if not slot0 then
			return 0
		end

		local slot1 = power and power.combatPower and power.combatPower(slot0)

		if tonumber(slot1) then
			return math.max(0, tonumber(slot1))
		end

		return math.max(0, tonumber(slot0.power or slot0._powerRaw or slot0.fixedPower) or 0)
	end
	succubus.canCharm = function (slot0, slot1)
		return isAlive(slot0) and not slot0.isUndyingSoul and not slot0._venomMawSwallowed and not slot0._caveBasiliskPetrified and not slot0._oathHelmStone and not slot0._wastelandPiperCharm and not slot0._succubusCharm and (not slot1 or not require("src.game.unit_abilities").dimensional_duel.separated(nil, slot1, slot0))
	end
	succubus.createWhipHit = function (slot0, slot1)
		if not succubus.matches(slot0) or not slot1 then
			return nil
		end

		return {
			anim = "attack",
			succubusWhip = true,
			triggerFrame = 5,
			target = slot1,
			dmg = math.max(0, tonumber(slot0.dmg) or 0)
		}
	end
	succubus.applyWhipKnockback = function (unit, target)
local slot2, slot3, slot6
		if not succubus.matches(unit) or not isAlive(target) then
			return false
		end

		if require("src.game.unit_abilities").dimensional_duel.separated(nil, unit, target) then
			return false
		end

		slot3 = tonumber(unit.x) or 0
		slot2 = (tonumber(target.x) or 0) - slot3
		slot6 = target._kb
		target._kb = {
			t = 0,
			vx = (tonumber(target._kb and slot6.vx) or 0) + (math.abs((tonumber(target.x) or 0) - slot3) <= 0.05 and ((tonumber(unit.facing) or -1) >= 0 and 1 or -1) or slot2 >= 0 and 1 or -1) * math.max(0, tonumber(unit.succubusWhipKnockbackSpeed) or 36),
			vy = tonumber(slot6 and slot6.vy) or 0,
			dur = math.max(math.max(0.01, tonumber(unit.succubusWhipKnockbackDur) or 0.14), tonumber(slot6 and slot6.dur) or 0)
		}

		return true
	end
	succubus.findHighestPowerAlly = function (unit, slot1)
local slot2, slot3, slot4, slot5, slot6, slot8, slot9, slot10, slot11, slot12, slot13, slot14
		slot2, slot3, slot4, slot5 = nil
		slot6 = ipairs
		slot8 = slot1 or {}

		for slot9, slot10 in slot6(slot8) do
			if succubus.canCharm(slot10, unit) then
				slot11 = succubus.currentPower(slot10)
				slot12 = (tonumber(slot10.x) or 0) - (tonumber(unit and unit.x) or 0)
				slot13 = (tonumber(slot10.y) or 0) - (tonumber(unit and unit.y) or 0)
				slot14 = slot12 * slot12 + slot13 * slot13

				if not slot2 or slot3 < slot11 or slot11 == slot3 and slot14 < slot4 or slot11 == slot3 and slot14 == slot4 and slot9 < slot5 then
					slot2 = slot10
					slot3 = slot11
					slot4 = slot14
					slot5 = slot9
				end
			end
		end

		return slot2, slot3 or 0
	end
	succubus.releaseCharm = function (slot0)
local slot1, slot2
		if not (slot0 and slot0._succubusCharm) then
			return false
		end

		slot1 = slot0._succubusCharm
		slot2 = slot1.owner
		slot0._succubusCharm = nil

		clearPendingStates(slot0)

		slot0._forceRetarget = true

		if not slot0._wastelandPiperCharm and not slot0._caveBasiliskPetrified and not slot0._oathHelmStone and not slot0._marshDriveAir then
			slot0._suppressAttack = nil
		end

		if slot2 and slot2._succubusCharmedTarget == slot0 then
			slot2._succubusCharmedTarget = nil
		end

		if isAlive(slot0) then
			setAnim(slot0, "idle")
		end

		return true
	end
	succubus.applyCharm = function (unit, target, slot2)
		if not succubus.matches(unit) or not succubus.canCharm(target, unit) then
			return false
		end

		if unit._succubusCharmedTarget then
			succubus.releaseCharm(unit._succubusCharmedTarget)
		end

		clearPendingStates(target)

		target._succubusCharm = {
			t = 0,
			owner = unit,
			duration = math.max(0.1, tonumber(slot2) or duration),
			approachSide = (tonumber(target.x) or 0) >= (tonumber(unit.x) or 0) and 1 or -1
		}
		target._suppressAttack = true
		target.hpbarShowT = math.max(tonumber(target.hpbarShowT) or 0, math.max(0.1, tonumber(slot2) or duration))
		unit._succubusCharmedTarget = target

		require("src.game.combat").spitecap.onDebuff(target, nil, "_succubusCharm")
		setAnim(target, "walk")
		require("src.game.combat").piper_mask.guard(target)

		return true
	end
	succubus.update = function (unit, slot1, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10
		if not succubus.matches(slot1) or not isAlive(slot1) then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = math.max(0.1, tonumber(slot1.succubusCharmCd) or interval)
		slot1._succubusCharmClock = tonumber(slot1._succubusCharmClock) or 0
		slot1._succubusCharmNext = tonumber(slot1._succubusCharmNext) or math.max(0.1, tonumber(slot1.succubusCharmFirstDelay) or math.max(0.1, tonumber(slot1.succubusCharmCd) or interval))

		if slot5 then
			slot1._succubusCharmClock = slot1._succubusCharmClock + slot6
		end

		if slot1._succubusCharmRecovery then
			slot1._succubusCharmRecovery = nil
			slot1._bossSkillBusy = nil
			slot1._bossSkillManualAnim = nil

			return false
		end

		if slot1._succubusCharmState then
			slot1._bossSkillBusy = true
			slot1._bossSkillManualAnim = true

			clearPendingStates(slot1)

			if isCrowdControlled(slot1) then
				clearCharmState(slot1)

				return false
			end

			if slot5 then
				slot8 = slot1._succubusCharmState
				slot8.t = (tonumber(slot8.t) or 0) + slot6
				slot9 = math.min(charmAnimFrames, math.max(1, math.floor(slot8.t / charmFrameDuration + 1e-06) + 1))
				slot10 = slot8.target

				if succubus.canCharm(slot8.target, slot1) then
					faceTowards(slot1, slot10)
				end

				setAnim(slot1, "attack2", slot9)

				if not slot8.applied and charmTriggerFrame <= slot9 then
					if not succubus.canCharm(slot10, slot1) then
						slot10 = succubus.findHighestPowerAlly(slot1, unit and unit.allies)
						slot8.target = slot10
					end

					slot8.applied = true

					if slot10 then
						faceTowards(slot1, slot10)
						succubus.applyCharm(slot1, slot10, tonumber(slot1.succubusCharmDur) or duration)
					end
				end

				if charmCycleDuration <= slot8.t then
					slot1._succubusCharmState = nil
					slot1._succubusCharmRecovery = true
					slot1._bossSkillBusy = true
					slot1._bossSkillManualAnim = nil

					setAnim(slot1, "idle", 1)
				end
			end

			return true
		end

		slot1._bossSkillBusy = nil
		slot1._bossSkillManualAnim = nil

		if slot5 and slot1._succubusCharmNext <= slot1._succubusCharmClock then
			if succubus.findHighestPowerAlly(slot1, unit and unit.allies) and beginCharm(slot1, slot9) then
				slot1._succubusCharmNext = slot1._succubusCharmClock + slot7

				return true
			end

			slot1._succubusCharmNext = slot1._succubusCharmClock + slot7
		end

		return false
	end
	succubus.updateWorld = function (unit, slot1)
local slot2, slot3, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot17
		if not unit then
			return
		end

		slot2 = math.max(0, tonumber(slot1) or 0)
		slot3 = ipairs
		slot5 = unit.allies or {}

		for slot6, slot7 in slot3(slot5) do
			if slot7._succubusCharm then
				slot8 = slot7._succubusCharm
				slot9 = slot8.owner

				if not isAlive(slot7) or not isAlive(slot9) or not succubus.matches(slot9) or slot7._venomMawSwallowed then
					succubus.releaseCharm(slot7)
				elseif not isTimeStoppedFor(unit, slot7) then
					slot8.t = (tonumber(slot8.t) or 0) + slot2

					clearPendingStates(slot7)

					slot7._suppressAttack = true

					if (tonumber(slot8.duration) or duration) <= slot8.t then
						succubus.releaseCharm(slot7)
					else
						slot10, slot11, slot12 = charmApproachPoint(slot9, slot7, slot8)
						slot13 = slot10 - (tonumber(slot7.x) or 0)
						slot14 = slot11 - (tonumber(slot7.y) or 0)
						slot15 = math.sqrt(slot13 * slot13 + slot14 * slot14)

						if slot15 <= 0.001 then
							slot7.x = slot10
							slot7.y = slot11
							slot7.facing = slot12 < 0 and 1 or -1

							setAnim(slot7, "idle")
						else
							slot17 = math.min(slot15, math.max(0, tonumber(slot7.speed) or 30) * slot2)
							slot7.x = (tonumber(slot7.x) or 0) + slot13 / slot15 * slot17
							slot7.y = (tonumber(slot7.y) or 0) + slot14 / slot15 * slot17
							slot7.facing = slot12 < 0 and 1 or -1

							if slot15 > slot17 + 0.001 then
								setAnim(slot7, "walk")
							else
								slot7.x = slot10
								slot7.y = slot11

								setAnim(slot7, "idle")
							end
						end
					end
				end
			end
		end
	end
	succubus.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		slot0._succubusCharmState = nil
		slot0._succubusCharmRecovery = nil
		slot0._bossSkillBusy = nil
		slot0._bossSkillManualAnim = nil

		if slot0._succubusCharmedTarget then
			succubus.releaseCharm(slot0._succubusCharmedTarget)
		end
	end
	succubus.constants = {
		INTERVAL = 7,
		DURATION = 1.2,
		FRONT_GAP = 1,
		CHARM_ANIM_FRAMES = charmAnimFrames,
		CHARM_TRIGGER_FRAME = 5,
		CHARM_FRAME_DURATION = charmFrameDuration
	}
end

do
	local applyLeapLanding, canBeTargeted, clampToArea, clearLeapState, clearPendingStates, cooldown, damageMultiplier, findLeapTarget, flightDuration, flightHeight, frameDuration, isAlive, leapMaxFrame, maxDistance, setAttack2Anim, tryBeginLeap, windupDuration
	cooldown = 6
	maxDistance = 80
	damageMultiplier = 1.5
	windupDuration = 0.08
	flightDuration = 0.85
	flightHeight = 42
	frameDuration = 0.08
	leapMaxFrame = 5
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and (tonumber(unit.hp) or 0) > 0
	end
	canBeTargeted = function(slot0, slot1)
		return isAlive(slot0) and not slot0.isUndyingSoul and not slot0._venomMawSwallowed and (not slot1 or not require("src.game.unit_abilities").dimensional_duel.separated(nil, slot1, slot0))
	end
	setAttack2Anim = function(unit, slot1)
		if not unit or not unit.anim then
			return
		end

		unit.anim.name = "attack2"
		unit.anim.frame = math.max(1, math.floor(tonumber(slot1) or 1))
		unit.anim.t = 0
	end
	clearPendingStates = function(unit)
		if not unit then
			return
		end

		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._pendingJesterPrankHit = nil
		unit.shotPending = false
		unit.pendingTarget = nil
		unit.target = nil
		unit._meleeLoop = false
		unit._kb = nil
	end
	findLeapTarget = function(unit, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13, slot14
		slot3, slot4 = nil
		slot5 = slot2 * slot2
		slot6 = tonumber(unit and unit.x) or 0
		slot7 = tonumber(unit and unit.y) or 0
		slot8 = ipairs
		slot10 = slot1 or {}

		for slot11, slot12 in slot8(slot10) do
			if canBeTargeted(slot12, unit) then
				slot13 = (tonumber(slot12.x) or 0) - slot6
				slot14 = (tonumber(slot12.y) or 0) - slot7

				local slot15 = slot13 * slot13 + slot14 * slot14

				if slot5 >= slot15 and (not slot4 or slot15 < slot4) then
					slot3 = slot12
					slot4 = slot15
				end
			end
		end

		return slot3
	end
	clampToArea = function(slot0, slot1, slot2)
		local slot4
		if not (slot0 and slot0.area) then
			return slot1, slot2
		end

		local slot3 = slot0.area
		slot4 = 16

		if tonumber(slot3.x) and tonumber(slot3.w) then
			slot1 = math.max(slot3.x + slot4, math.min(slot3.x + slot3.w - slot4, slot1))
		end

		if tonumber(slot3.y) and tonumber(slot3.h) then
			slot2 = math.max(slot3.y + slot4, math.min(slot3.y + slot3.h - slot4, slot2))
		end

		return slot1, slot2
	end
	tryBeginLeap = function(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot12
		if not clawed_demon.matches(slot1) or not canBeTargeted(slot2, slot1) then
			return false
		end

		slot3 = tonumber(slot1.x) or 0
		slot4 = tonumber(slot1.y) or 0
		slot7 = (tonumber(slot2.x) or slot3) - slot3
		slot8 = (tonumber(slot2.y) or slot4) - slot4

		local slot10 = math.max(1, tonumber(slot1.clawedLeapMaxDistance) or maxDistance)
		local slot9 = math.sqrt(slot7 * slot7 + slot8 * slot8)

		if slot10 < slot9 and slot9 > 0.001 then
			slot5 = slot3 + slot7 / slot9 * slot10
			slot6 = slot4 + slot8 / slot9 * slot10
		end

		slot5, slot12 = clampToArea(slot0, slot5, slot6)
		slot1._clawedDemonLeap = {
			dustSpawned = false,
			damaged = false,
			phase = "windup",
			t = 0,
			target = slot2,
			startX = slot3,
			startY = slot4,
			landingX = slot5,
			landingY = slot12
		}
		slot1._clawedDemonLeapGroundX = slot3
		slot1._clawedDemonLeapGroundY = slot4
		slot1._bossSkillBusy = true
		slot1._bossSkillManualAnim = true

		clearPendingStates(slot1)

		if math.abs(slot5 - slot3) > 0.05 then
			slot1.facing = slot3 <= slot5 and 1 or -1
		end

		setAttack2Anim(slot1, 1)

		return true
	end
	applyLeapLanding = function(unit, slot1, slot2, slot3)
local slot4
		slot1.x = tonumber(slot2.landingX) or tonumber(slot1.x) or 0
		slot1.y = tonumber(slot2.landingY) or tonumber(slot1.y) or 0
		slot1._clawedDemonLeapGroundX = slot1.x
		slot1._clawedDemonLeapGroundY = slot1.y

		setAttack2Anim(slot1, 3)

		if not slot2.dustSpawned then
			slot4 = rawget(_G, "__slotSpawnBossLandingDust")

			if type(slot4) == "function" then
				slot4(unit, slot1, slot2.startX)
			end

			slot2.dustSpawned = true
		end

		if not slot2.damaged and type(slot3) == "function" then
			slot4 = slot2.target

			if not canBeTargeted(slot2.target, slot1) then
				slot2.target = findLeapTarget(slot1, unit and unit.allies, math.max(1, tonumber(slot1.clawedLeapMaxDistance) or maxDistance))
				slot4 = slot2.target
			end

			local slot6 = math.max(0, math.floor((tonumber(slot1.dmg) or 0) * math.max(0, tonumber(slot1.clawedLeapDmgMul) or damageMultiplier) + 0.5))

			if canBeTargeted(slot4, slot1) and slot6 > 0 then
				slot3(slot4, slot6, slot1, {
					skillBig = true
				})
			end

			slot2.damaged = true
		end
	end
	clearLeapState = function(unit)
		unit._clawedDemonLeap = nil
		unit._clawedDemonLeapGroundX = nil
		unit._clawedDemonLeapGroundY = nil
		unit._bossSkillBusy = nil
		unit._bossSkillManualAnim = nil

		if isAlive(unit) and unit.anim then
			unit.anim.name = "idle"
			unit.anim.frame = 1
			unit.anim.t = 0
		end
	end

	clawed_demon = {}
	clawed_demon.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Clawed Demon" or slot1 == "발톱 악마" or slot1 == "발톱 악마 (Clawed Demon)" or slot2 == "Clawed Demon" or slot2 == "발톱 악마" or slot2 == "발톱 악마 (Clawed Demon)"
	end
	clawed_demon.update = function (unit, target, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16
		if not clawed_demon.matches(target) or not isAlive(target) then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = math.max(0.1, tonumber(target.clawedLeapCd) or cooldown)
		target._clawedLeapClock = tonumber(target._clawedLeapClock) or 0
		target._clawedLeapNext = tonumber(target._clawedLeapNext) or math.max(0.1, tonumber(target.clawedLeapFirstDelay) or math.max(0.1, tonumber(target.clawedLeapCd) or cooldown))

		if slot5 then
			target._clawedLeapClock = target._clawedLeapClock + slot6
		end

		if target._clawedDemonLeap then
			slot8 = target._clawedDemonLeap
			target._bossSkillBusy = true
			target._bossSkillManualAnim = true

			clearPendingStates(target)

			if not slot5 then
				return true
			end

			if slot8.phase == "windup" then
				slot8.t = (tonumber(slot8.t) or 0) + slot6
				target.x = tonumber(slot8.startX) or target.x
				target.y = tonumber(slot8.startY) or target.y
				target._clawedDemonLeapGroundX = target.x
				target._clawedDemonLeapGroundY = target.y

				setAttack2Anim(target, 1)

				if math.max(0.01, tonumber(target.clawedLeapWindupDur) or windupDuration) <= slot8.t then
					slot8.phase = "flight"
					slot8.t = 0

					setAttack2Anim(target, 2)
				end

				return true
			end

			if slot8.phase == "flight" then
				slot8.t = (tonumber(slot8.t) or 0) + slot6
				slot9 = math.max(0.05, tonumber(target.clawedLeapFlightDur) or flightDuration)
				slot10 = math.max(0, tonumber(target.clawedLeapHeight) or flightHeight)
				slot11 = tonumber(slot8.startX) or tonumber(target.x) or 0
				slot12 = tonumber(slot8.startY) or tonumber(target.y) or 0
				slot13 = tonumber(slot8.landingX) or slot11
				slot14 = tonumber(slot8.landingY) or slot12
				slot15 = math.max(0, math.min(1, slot8.t / slot9))
				target._clawedDemonLeapGroundX = slot11 + (slot13 - slot11) * slot15
				target._clawedDemonLeapGroundY = slot12 + (slot14 - slot12) * slot15
				slot16 = rawget(_G, "__slotBossFixedLandingFlightPosition")

				if type(slot16) == "function" then
					target.x, target.y = slot16(slot11, slot12, slot13, slot14, slot8.t, slot9, slot10)
				else
					target.x = slot11 + (slot13 - slot11) * slot15
					target.y = slot12 + (slot14 - slot12) * slot15 - math.sin(slot15 * math.pi) * slot10
				end

				setAttack2Anim(target, 2)

				if slot15 >= 1 then
					applyLeapLanding(unit, target, slot8, slot3)

					slot8.phase = "recovery"
					slot8.t = 0
				end

				return true
			end

			slot8.t = (tonumber(slot8.t) or 0) + slot6
			slot9 = math.max(0.01, tonumber(target.clawedLeapFrameDur) or frameDuration)

			setAttack2Anim(target, math.min(leapMaxFrame, 3 + math.floor(slot8.t / slot9)))

			if slot8.t >= slot9 * 3 then
				clearLeapState(target)
			end

			return true
		end

		target._bossSkillBusy = nil
		target._bossSkillManualAnim = nil

		slot10 = nil

		if slot5 and target._clawedLeapNext <= target._clawedLeapClock then
			slot10 = findLeapTarget(target, unit and unit.allies, math.max(1, tonumber(target.clawedLeapMaxDistance) or maxDistance))
		end

		if slot10 and tryBeginLeap(unit, target, slot10) then
			target._clawedLeapNext = target._clawedLeapClock + slot7

			return true
		end

		return false
	end
	clawed_demon.releaseOnDeath = function (unit)
		if not unit then
			return
		end

		local leap = unit._clawedDemonLeap

		if leap then
			unit.x = tonumber(unit._clawedDemonLeapGroundX) or tonumber(leap.landingX) or unit.x
			unit.y = tonumber(unit._clawedDemonLeapGroundY) or tonumber(leap.landingY) or unit.y
		end

		unit._clawedDemonLeap = nil
		unit._clawedDemonLeapGroundX = nil
		unit._clawedDemonLeapGroundY = nil
		unit._bossSkillBusy = nil
		unit._bossSkillManualAnim = nil
	end
	clawed_demon.constants = {
		COOLDOWN = 6,
		MAX_DISTANCE = 80,
		DAMAGE_MULTIPLIER = 1.5,
		WINDUP_DURATION = 0.08,
		FLIGHT_DURATION = 0.85,
		FLIGHT_HEIGHT = 42,
		FRAME_DURATION = 0.08
	}
end

do
	local applyDriveLanding, beginDrive, canAct, clearDriveState, clearPendingStates, collectTargetsInRadius, cooldown, demonKindSet, firstDelay, frameDuration, isAlive, jumpHeight, kindInSet, landingFrame, maxTargets, pickDriveTargets, pushDistance, pushDuration, radius, setAttackAnim, takeoffFrame
	cooldown = 5
	radius = 35
	maxTargets = 2
	pushDistance = 38
	pushDuration = 0.35
	frameDuration = 0.08
	jumpHeight = 14
	takeoffFrame = 2
	landingFrame = 4
	firstDelay = 7
	demonKindSet = {
		["지옥 마녀"] = true,
		["Hell Witch"] = true,
		["지옥 파수꾼 (Hell Warden)"] = true,
		["지옥 파수꾼"] = true,
		Succubus = true,
		["상급 악마 (High Demon)"] = true,
		["상급 악마"] = true,
		["High Demon"] = true,
		["악동 임프 (Rascal Imp)"] = true,
		["악동 임프"] = true,
		["Rascal Imp"] = true,
		["불씨 임프 (Ember Imp)"] = true,
		["불씨 임프"] = true,
		["Ember Imp"] = true,
		["임프 (Imp)"] = true,
		["임프"] = true,
		Imp = true,
		["Hell Warden"] = true,
		["서큐버스"] = true,
		["서큐버스 (Succubus)"] = true,
		["Demon Lord"] = true,
		["마왕"] = true,
		["마왕 (Demon Lord)"] = true,
		["발톱 악마 (Clawed Demon)"] = true,
		["발톱 악마"] = true,
		["Clawed Demon"] = true,
		["지옥 집행관 (Hell Enforcer)"] = true,
		["지옥 집행관"] = true,
		["Hell Enforcer"] = true,
		["지옥 마녀 (Hell Witch)"] = true
	}
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and (tonumber(unit.hp) or 0) > 0
	end
	kindInSet = function(unit, slot1)
		if not unit then
			return false
		end

		return slot1[tostring(unit.kind or "")] or slot1[tostring(unit.skin or "")]
	end
	canAct = function(slot0)
		return isAlive(slot0) and kindInSet(slot0, demonKindSet) and not slot0._tricksterCharm
	end
	setAttackAnim = function(unit, slot1)
		if not unit or not unit.anim then
			return
		end

		unit.anim.name = "attack"
		unit.anim.frame = math.max(1, math.min(firstDelay, math.floor(tonumber(slot1) or 1)))
		unit.anim.t = 0
	end
	clearPendingStates = function(unit)
		if not unit then
			return
		end

		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._pendingJesterPrankHit = nil
		unit.shotPending = false
		unit.pendingTarget = nil
		unit.target = nil
		unit._meleeLoop = false
		unit._kb = nil
	end
	collectTargetsInRadius = function(slot0, target, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot9, slot10, slot11, slot12, slot13
		slot3 = {}
		slot4 = tonumber(target and target.x) or 0
		slot5 = tonumber(target and target.y) or 0
		slot6 = slot2 * slot2
		slot7 = ipairs
		slot9 = slot0 and slot0.enemies or {}

		for slot10, slot11 in slot7(slot9) do
			if slot11 ~= target and canAct(slot11) and not require("src.game.unit_abilities").dimensional_duel.separated(slot0, target, slot11) then
				slot12 = (tonumber(slot11.x) or 0) - slot4
				slot13 = (tonumber(slot11.y) or 0) - slot5

				local slot14 = slot12 * slot12 + slot13 * slot13

				if slot6 >= slot14 then
					slot3[#slot3 + 1] = {
						unit = slot11,
						distanceSq = slot14
					}
				end
			end
		end

		table.sort(slot3, function (unit, target)
			return unit.distanceSq < target.distanceSq
		end)

		return slot3
	end
	pickDriveTargets = function(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot7, slot8, slot9, slot10, slot15
		slot2 = math.max(1, tonumber(slot1.highDemonDriveRadius) or radius)
		slot3 = math.max(0, math.floor(tonumber(slot1.highDemonDriveMaxTargets) or maxTargets))
		slot4 = math.max(0, tonumber(slot1.highDemonDriveDistance) or pushDistance)
		slot5 = math.max(0.05, tonumber(slot1.highDemonDrivePushDur) or pushDuration)
		slot7 = (1 - math.exp(-6 * slot5)) / 6
		slot8 = slot7 > 0 and slot4 / slot7 or 0
		slot9 = collectTargetsInRadius(slot0, slot1, slot2)
		slot10 = 0

		for slot14 = 1, math.min(slot3, #slot9) do
			slot15 = slot9[slot14].unit
			slot15._kb = {
				t = 0,
				vy = 0,
				vx = ((tonumber(slot15.facing) or -1) >= 0 and 1 or -1) * slot8,
				dur = slot5
			}
			slot10 = slot10 + 1
		end

		return slot10
	end
	beginDrive = function(unit)
		local slot1, slot2
		slot1 = tonumber(unit.x) or 0
		slot2 = tonumber(unit.y) or 0
		unit._highDemonDrive = {
			t = 0,
			dustSpawned = false,
			landed = false,
			airborne = false,
			groundX = slot1,
			groundY = slot2
		}
		unit._highDemonDriveGroundX = slot1
		unit._highDemonDriveGroundY = slot2
		unit._bossSkillBusy = true
		unit._bossSkillManualAnim = true

		clearPendingStates(unit)
		setAttackAnim(unit, 1)
	end
	applyDriveLanding = function(slot0, target, slot2)
		target.x = tonumber(slot2.groundX) or target.x
		target.y = tonumber(slot2.groundY) or target.y
		target._highDemonDriveGroundX = target.x
		target._highDemonDriveGroundY = target.y
		slot2.airborne = false

		if slot2.landed then
			return
		end

		slot2.landed = true
		slot2.landingT = tonumber(slot2.t) or 0
		slot2.pushed = pickDriveTargets(slot0, target)

		if not slot2.dustSpawned then
			local slot3 = rawget(_G, "__slotSpawnBossLandingDust")

			if type(slot3) == "function" then
				slot3(slot0, target, slot2.groundX)
			end

			slot2.dustSpawned = true
		end

		if slot0 then
			slot0.hitStopT = math.max(tonumber(slot0.hitStopT) or 0, 0.05)
			slot0.cameraShake = {
				ampY = 1.6,
				t = 0,
				dur = 0.13
			}
		end
	end
	clearDriveState = function(unit)
local slot1
		if unit and unit._highDemonDrive then
			slot1 = unit._highDemonDrive
			unit.x = tonumber(slot1.groundX) or unit.x
			unit.y = tonumber(slot1.groundY) or unit.y
		end

		unit._highDemonDrive = nil
		unit._highDemonDriveGroundX = nil
		unit._highDemonDriveGroundY = nil
		unit._bossSkillBusy = nil
		unit._bossSkillManualAnim = nil

		if isAlive(unit) and unit.anim then
			unit.anim.name = "idle"
			unit.anim.frame = 1
			unit.anim.t = 0
		end
	end

	high_demon = {}
	high_demon.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "High Demon" or slot1 == "상급 악마" or slot1 == "상급 악마 (High Demon)" or slot2 == "High Demon" or slot2 == "상급 악마" or slot2 == "상급 악마 (High Demon)"
	end
	high_demon.update = function (slot0, target, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10, slot11, slot12
		if not high_demon.matches(target) or not isAlive(target) then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = math.max(0.1, tonumber(target.highDemonDriveCd) or cooldown)
		target._highDemonDriveClock = tonumber(target._highDemonDriveClock) or 0
		target._highDemonDriveNext = tonumber(target._highDemonDriveNext) or math.max(0.1, tonumber(target.highDemonDriveFirstDelay) or math.max(0.1, tonumber(target.highDemonDriveCd) or cooldown))

		if slot5 then
			target._highDemonDriveClock = target._highDemonDriveClock + slot6
		end

		if not target._highDemonDrive then
			target._bossSkillBusy = nil
			target._bossSkillManualAnim = nil

			if slot5 and target._highDemonDriveNext <= target._highDemonDriveClock then
				beginDrive(target)

				target._highDemonDriveNext = target._highDemonDriveClock + slot7

				return true
			end

			return false
		end

		target._bossSkillBusy = true
		target._bossSkillManualAnim = true

		clearPendingStates(target)

		if not slot5 then
			return true
		end

		slot8 = target._highDemonDrive
		slot8.t = (tonumber(slot8.t) or 0) + slot6
		slot9 = math.max(0.01, tonumber(target.highDemonDriveFrameDur) or frameDuration)
		slot10 = math.min(firstDelay, 1 + math.floor(slot8.t / slot9 + 1e-06))
		slot11 = slot9 * (takeoffFrame - 1)
		slot12 = slot9 * (landingFrame - 1)

		if slot9 * (takeoffFrame - 1) <= slot8.t and slot8.t < slot12 then
			slot8.airborne = true
			target.x = tonumber(slot8.groundX) or target.x
			target.y = (tonumber(slot8.groundY) or target.y) - math.sin(math.max(0, math.min(1, (slot8.t - slot11) / math.max(0.01, slot12 - slot11))) * math.pi) * math.max(0, tonumber(target.highDemonDriveJumpHeight) or jumpHeight)
		elseif slot12 <= slot8.t then
			applyDriveLanding(slot0, target, slot8)
		else
			target.x = tonumber(slot8.groundX) or target.x
			target.y = tonumber(slot8.groundY) or target.y
		end

		setAttackAnim(target, slot10)

		if slot8.t >= slot9 * firstDelay then
			clearDriveState(target)
		end

		return true
	end
	high_demon.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		clearDriveState(slot0)
	end
	high_demon.drawAbove = function (unit)
local slot1, slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18, slot19, slot21, slot22, slot23, slot24, slot25
		if not unit or not love or not love.graphics then
			return
		end

		slot1 = love.graphics
		slot2, slot3, slot4, slot5 = slot1.getColor()
		slot6, slot7 = slot1.getBlendMode()

		slot1.setBlendMode("add", "alphamultiply")

		slot8 = ipairs
		slot10 = unit.enemies or {}

		for slot11, slot12 in slot8(slot10) do
			if slot12._highDemonDrive and isAlive(slot12) then
				slot13 = slot12._highDemonDrive
				slot14 = tonumber(slot13.t) or 0
				slot15 = 0.55 + 0.35 * math.sin(slot14 * 28)^2
				slot16 = math.floor((tonumber(slot12.x) or 0) + 0.5)
				slot17 = math.floor((tonumber(slot12.y) or 0) - 10 + 0.5)

				slot1.setColor(0.5647058823529412, 0.06274509803921569, 0, 0.55 + 0.35 * math.sin((tonumber(slot13.t) or 0) * 28)^2)

				for slot21 = 1, 4 do
					slot22 = slot14 * 5 + slot21 * math.pi * 0.5
					slot23 = 10 + 3 * math.sin(slot14 * 7 + slot21)
					slot24 = math.floor(slot16 + math.cos(slot22) * slot23 + 0.5)
					slot25 = math.floor(slot17 + math.sin(slot22) * slot23 * 0.65 + 0.5)

					slot1.rectangle("fill", slot24 - 3, slot25, 7, 1)
					slot1.rectangle("fill", slot24, slot25 - 3, 1, 7)
					slot1.setColor(1, 0.28, 0.12, slot15)
					slot1.points(slot24, slot25)
					slot1.setColor(0.5647058823529412, 0.06274509803921569, 0, slot15)
				end

				slot18 = slot13.landingT and slot14 - slot13.landingT or 0

				if slot13.landed and slot13.landingT and slot14 - slot13.landingT >= 0 and slot18 <= 0.24 then
					slot19 = 7 + slot18 * 70
					slot21 = tonumber(slot13.groundY) or tonumber(slot12.y) or 0

					slot1.setColor(0.5647058823529412, 0.06274509803921569, 0, (1 - slot18 / 0.24) * 0.75)
					slot1.rectangle("fill", slot16 - slot19, slot21 + 15, slot19 * 0.7, 1)
					slot1.rectangle("fill", slot16 + slot19 * 0.3, slot21 + 15, slot19 * 0.7, 1)
				end
			end
		end

		slot1.setBlendMode(slot6, slot7)
		slot1.setColor(slot2, slot3, slot4, slot5)
	end
	high_demon.constants = {
		COOLDOWN = 5,
		RADIUS = 35,
		MAX_TARGETS = 2,
		PUSH_DISTANCE = 38,
		PUSH_DURATION = 0.35,
		FRAME_DURATION = 0.08,
		JUMP_HEIGHT = 14,
		TAKEOFF_FRAME = 2,
		LANDING_FRAME = 4
	}
end

do
	local applyBlackout, beginBlackoutCast, blackoutDuration, castAnimation, castFinalFrame, castTriggerFrame, clearBlackoutCast, clearPendingStates, cooldown, fadeInDuration, fadeOutDuration, firstDelay, frameDuration, isAlive, maxBlackoutT, pruneBlackouts, setCastAnim, syncBlackoutDebuffs
	firstDelay = 3
	cooldown = 6
	blackoutDuration = 0.8
	frameDuration = 0.08
	fadeInDuration = 0.18
	fadeOutDuration = 0.3
	castAnimation = "attack2"
	castTriggerFrame = 5
	castFinalFrame = 7
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and (tonumber(unit.hp) or 0) > 0
	end
	setCastAnim = function(unit, slot1)
		if not unit or not unit.anim then
			return
		end

		unit.anim.name = castAnimation
		unit.anim.frame = math.max(1, math.min(castFinalFrame, math.floor(tonumber(slot1) or 1)))
		unit.anim.t = 0
	end
	clearPendingStates = function(unit)
		if not unit then
			return
		end

		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._pendingJesterPrankHit = nil
		unit.shotPending = false
		unit.pendingTarget = nil
		unit.target = nil
		unit._meleeLoop = false
	end
	pruneBlackouts = function(slot0, slot1)
		local slot2, slot3, slot5, slot6, slot7
		slot2 = require("src.game.unit_abilities").dimensional_duel
		slot3 = ipairs
		slot5 = slot0._hellWardenBlackouts or {}

		for slot6, slot7 in slot3(slot5) do
			if isAlive(slot7.owner) and (tonumber(slot7.t) or 0) > 0 and not slot2.separated(slot0, slot7.owner, slot1) then
				return true
			end
		end

		return false
	end
	syncBlackoutDebuffs = function(unit)
		local slot1, slot2, slot4, slot5, slot6
		if not unit then
			return
		end

		slot1 = (tonumber(unit._hellWardenBlackoutT) or 0) > 0
		slot2 = ipairs
		slot4 = unit.allies or {}

		for slot5, slot6 in slot2(slot4) do
			local slot7 = slot1 and pruneBlackouts(unit, slot6)

			if slot7 and not slot6._hellWardenBlackoutBlocked then
				require("src.game.combat").spitecap.onDebuff(slot6, unit, "_hellWardenBlackoutBlocked")
			end

			slot6._hellWardenBlackoutBlocked = slot7 or nil
		end
	end
	maxBlackoutT = function(slot0)
		local slot1, slot2, slot4, slot5, slot6
		if not slot0 then
			return
		end

		slot1 = 0
		slot2 = ipairs
		slot4 = slot0._hellWardenBlackouts or {}

		for slot5, slot6 in slot2(slot4) do
			if isAlive(slot6.owner) then
				slot1 = math.max(slot1, tonumber(slot6.t) or 0)
			end
		end

		slot0._hellWardenBlackoutT = slot1 > 0 and slot1 or nil

		syncBlackoutDebuffs(slot0)
	end
	applyBlackout = function(slot0, slot1)
		local slot2, slot6
		if not slot0 or not isAlive(slot1) then
			return false
		end

		slot2 = math.max(0.05, tonumber(slot1.hellWardenBlackoutDur) or blackoutDuration)
		slot0._hellWardenBlackouts = slot0._hellWardenBlackouts or {}

		for slot6 = #slot0._hellWardenBlackouts, 1, -1 do
			if slot0._hellWardenBlackouts[slot6].owner == slot1 then
				table.remove(slot0._hellWardenBlackouts, slot6)
			end
		end

		slot0._hellWardenBlackouts[#slot0._hellWardenBlackouts + 1] = {
			fresh = true,
			owner = slot1,
			t = slot2
		}
		slot0._hellWardenBlackoutT = math.max(tonumber(slot0._hellWardenBlackoutT) or 0, slot2)
		slot1._hellWardenBlackoutBattlefield = slot0

		syncBlackoutDebuffs(slot0)

		return true
	end
	beginBlackoutCast = function(slot0, slot1)
		slot1._hellWardenBlackoutCast = {
			blackoutApplied = false,
			t = 0
		}
		slot1._bossSkillBusy = true
		slot1._bossSkillManualAnim = true

		clearPendingStates(slot1)
		setCastAnim(slot1, 1)
	end
	clearBlackoutCast = function(unit)
		unit._hellWardenBlackoutCast = nil
		unit._bossSkillBusy = nil
		unit._bossSkillManualAnim = nil

		if isAlive(unit) and unit.anim then
			unit.anim.name = "walk"
			unit.anim.frame = 1
			unit.anim.t = 0
		end
	end

	hell_warden = {}
	hell_warden.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Hell Warden" or slot1 == "지옥 파수꾼" or slot1 == "지옥 파수꾼 (Hell Warden)" or slot2 == "Hell Warden" or slot2 == "지옥 파수꾼" or slot2 == "지옥 파수꾼 (Hell Warden)"
	end
	hell_warden.update = function (slot0, slot1, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10
		if not hell_warden.matches(slot1) or not isAlive(slot1) then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = math.max(0.1, tonumber(slot1.hellWardenBlackoutCd) or cooldown)
		slot1._hellWardenBlackoutClock = tonumber(slot1._hellWardenBlackoutClock) or 0
		slot1._hellWardenBlackoutNext = tonumber(slot1._hellWardenBlackoutNext) or math.max(0.1, tonumber(slot1.hellWardenBlackoutFirstDelay) or firstDelay)

		if slot5 then
			slot1._hellWardenBlackoutClock = slot1._hellWardenBlackoutClock + slot6
		end

		if not slot1._hellWardenBlackoutCast then
			slot1._bossSkillBusy = nil
			slot1._bossSkillManualAnim = nil

			if slot5 and slot1._hellWardenBlackoutNext <= slot1._hellWardenBlackoutClock then
				beginBlackoutCast(slot0, slot1)

				slot1._hellWardenBlackoutNext = slot1._hellWardenBlackoutClock + slot7

				return true
			end

			return false
		end

		slot1._bossSkillBusy = true
		slot1._bossSkillManualAnim = true

		clearPendingStates(slot1)

		if not slot5 then
			return true
		end

		slot8 = slot1._hellWardenBlackoutCast
		slot8.t = (tonumber(slot8.t) or 0) + slot6
		slot9 = math.max(0.01, tonumber(slot1.hellWardenBlackoutFrameDur) or frameDuration)
		slot10 = math.min(castFinalFrame, 1 + math.floor(slot8.t / slot9 + 1e-06))

		setCastAnim(slot1, slot10)

		if castTriggerFrame <= slot10 and not slot8.blackoutApplied then
			slot8.blackoutApplied = applyBlackout(slot0, slot1)
		end

		if slot8.t >= slot9 * castFinalFrame then
			clearBlackoutCast(slot1)
		end

		return true
	end
	hell_warden.updateWorld = function (slot0, slot1)
local slot2, slot3, slot4, slot5, slot6, slot8, slot9
		if not slot0 then
			return
		end

		slot2 = math.max(0, tonumber(slot1) or 0)
		slot3 = slot0._hellWardenBlackouts or {}
		slot4 = {}

		for slot8, slot9 in ipairs(slot3) do
			if isAlive(slot9.owner) and (tonumber(slot9.t) or 0) > 0 then
				if not slot9.fresh then
					slot9.t = math.max(0, (tonumber(slot9.t) or 0) - slot2)
				else
					slot9.fresh = nil
				end

				if slot9.t > 0 then
					slot4[#slot4 + 1] = slot9
				end
			end
		end

		slot0._hellWardenBlackouts = slot4

		maxBlackoutT(slot0)

		slot5 = (tonumber(slot0._hellWardenBlackoutT) or 0) > 0 and 1 or 0
		slot6 = math.max(0, math.min(1, tonumber(slot0._hellWardenBlackoutBlend) or 0))

		if slot6 < slot5 then
			slot6 = math.min(slot5, slot6 + slot2 / fadeInDuration)
		elseif slot5 < slot6 then
			slot6 = math.max(slot5, slot6 - slot2 / fadeOutDuration)
		end

		slot0._hellWardenBlackoutBlend = slot6 > 0 and slot6 or nil
	end
	hell_warden.releaseOnDeath = function (slot0)
local slot2, slot3, slot5, slot6, slot7
		if not slot0 then
			return
		end

		clearBlackoutCast(slot0)

		local battlefield = slot0._hellWardenBlackoutBattlefield

		if battlefield then
			slot2 = {}
			slot3 = ipairs
			slot5 = battlefield._hellWardenBlackouts or {}

			for slot6, slot7 in slot3(slot5) do
				if slot7.owner ~= slot0 and isAlive(slot7.owner) and (tonumber(slot7.t) or 0) > 0 then
					slot2[#slot2 + 1] = slot7
				end
			end

			battlefield._hellWardenBlackouts = slot2

			maxBlackoutT(battlefield)
		end

		slot0._hellWardenBlackoutBattlefield = nil
	end
	hell_warden.constants = {
		FIRST_DELAY = 3,
		COOLDOWN = 6,
		BLACKOUT_DURATION = 0.8,
		FRAME_DURATION = 0.08,
		FADE_IN_DURATION = 0.18,
		FADE_OUT_DURATION = 0.3,
		CAST_ANIMATION = "attack2",
		CAST_TRIGGER_FRAME = 5,
		CAST_FINAL_FRAME = 7
	}
end

do
	local beginExecution, clearExecutionState, configNumber, defaultBarrageDur, defaultBarrageHitCount, defaultBarrageHitMul, defaultExecutionCd, defaultExecutionRadius, defaultGrabDur, defaultGrabOffset, defaultLeapDur, findExecutionTarget, isAllyAlive, releaseExecutionLock, setAnim, stepExecutionBarrage, stepExecutionGrab, stepExecutionLeap, tryLockExecutionTarget
	defaultExecutionCd = 6 -- [?] block-local names in this group (default*) are reconstructed from usage; all values are exact from bytecode
	defaultExecutionRadius = 100
	defaultLeapDur = 0.6
	defaultGrabDur = 0.24
	defaultBarrageDur = 0.9
	defaultBarrageHitCount = 6
	defaultBarrageHitMul = 0.4
	defaultGrabOffset = 12
	configNumber = function(slot0, slot1, slot2)
		local slot3 = slot0 and tonumber(slot0[slot1])

		if slot3 == nil then
			return slot2
		end

		return slot3
	end
	isAllyAlive = function(unit, slot1)
		return unit and unit.side == "ally" and unit.alive and not unit.dying and not unit._venomMawSwallowed and (tonumber(unit.hp) == nil or (tonumber(unit.hp) or 0) > 0) and (not slot1 or not require("src.game.unit_abilities").dimensional_duel.separated(nil, slot1, unit))
	end
	setAnim = function(unit, slot1, slot2)
		if not unit.anim then
			return
		end

		if unit.anim.name ~= slot1 then
			unit.anim.name = slot1
			unit.anim.t = 0
			unit.anim.reverse = nil
		end

		unit.anim.frame = math.max(1, math.floor(tonumber(slot2) or 1))
		unit.anim._desynced = true
	end
	releaseExecutionLock = function(slot0, slot1)
		local slot2
		slot2 = slot1 and slot1.target

		local slot3 = slot2 and slot2._hellEnforcerExecutionLock

		if slot2 and slot2._hellEnforcerExecutionLock and slot3.source == slot0 and slot3.state == slot1 then
			slot2._hellEnforcerExecutionLock = nil
		end
	end
	clearExecutionState = function(unit, slot1)
		releaseExecutionLock(unit, slot1)

		unit._hellEnforcerExecution = nil
		unit._hellEnforcerExecutionManualAnim = nil
		unit.target = nil
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._meleeLoop = false
		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit.coolTicks = 0

		setAnim(unit, "idle", 1)

		return false
	end
	tryLockExecutionTarget = function(slot0, slot1)
		local slot2 = slot1.target

		if not isAllyAlive(slot2, slot0) then
			return false
		end

		local slot3 = slot2._hellEnforcerExecutionLock

		if not slot2._hellEnforcerExecutionLock or slot3.source ~= slot0 or slot3.state ~= slot1 then
			slot2._hellEnforcerExecutionLock = {
				source = slot0,
				state = slot1,
				x = tonumber(slot2.x) or 0,
				y = tonumber(slot2.y) or 0
			}

			slot3 = slot2._hellEnforcerExecutionLock

			require("src.game.combat").spitecap.onDebuff(slot2, nil, "_hellEnforcerExecutionLock")
		end

		slot2.x = slot3.x
		slot2.y = slot3.y
		slot2._kb = nil
		slot2._posLerp = nil

		return true
	end
	findExecutionTarget = function(unit, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot8, slot9, slot10, slot11, slot12
		slot3, slot4 = nil
		slot5 = slot2 * slot2
		slot6 = ipairs
		slot8 = require("src.game.combat").wooden_watchtower.targets(unit, slot1) or {}

		for slot9, slot10 in slot6(slot8) do
			if isAllyAlive(slot10, unit) and not slot10._hellEnforcerExecutionLock then
				slot11 = (tonumber(slot10.x) or 0) - (tonumber(unit.x) or 0)
				slot12 = (tonumber(slot10.y) or 0) - (tonumber(unit.y) or 0)

				local slot13 = slot11 * slot11 + slot12 * slot12

				if slot5 >= slot13 and (slot4 == nil or slot4 < slot13) then
					slot3 = slot10
					slot4 = slot13
				end
			end
		end

		return slot3
	end
	beginExecution = function(unit, slot1)
		local slot2
		slot2 = {
			t = 0,
			hits = 0,
			phase = "leap",
			target = slot1,
			fromX = tonumber(unit.x) or 0,
			fromY = tonumber(unit.y) or 0
		}
		unit._hellEnforcerExecution = slot2
		unit._hellEnforcerExecutionManualAnim = true
		unit._hellEnforcerExecutionCdT = 0
		unit.target = slot1
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._meleeLoop = false
		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._kb = nil
		unit.facing = (tonumber(slot1.x) or 0) >= (tonumber(unit.x) or 0) and 1 or -1

		setAnim(unit, "jump", 1)

		return slot2
	end
	stepExecutionLeap = function(unit, slot1, slot2)
		local slot5, slot6, slot7
		local slot3 = slot1.target
		slot1.t = slot1.t + slot2
		slot5 = math.min(1, slot1.t / math.max(0.05, configNumber(unit, "hellEnforcerExecutionLeapDur", defaultLeapDur)))
		slot6 = slot5 * slot5 * (3 - 2 * slot5)
		slot7 = (tonumber(slot1.target.x) or 0) >= (tonumber(unit.x) or 0) and 1 or -1
		unit.facing = slot7
		unit.x = slot1.fromX + ((tonumber(slot3.x) or 0) - slot7 * configNumber(unit, "hellEnforcerExecutionGrabOffset", defaultGrabOffset) - slot1.fromX) * slot6
		unit.y = slot1.fromY + ((tonumber(slot3.y) or 0) - slot1.fromY) * slot6

		setAnim(unit, "jump", math.min(3, math.floor(slot5 * 3) + 1))

		if slot5 < 1 then
			return true
		end

		slot1.phase = "grab"
		slot1.t = 0

		if not tryLockExecutionTarget(unit, slot1) then
			return false
		end

		setAnim(unit, "attack3", 1)

		return true
	end
	stepExecutionGrab = function(unit, slot1, slot2)
		local slot5
		local slot3 = slot1.target
		if not tryLockExecutionTarget(unit, slot1) then
			return false
		end

		slot1.t = slot1.t + slot2
		slot5 = math.min(1, slot1.t / math.max(0.05, configNumber(unit, "hellEnforcerExecutionGrabDur", defaultGrabDur)))
		unit.facing = (tonumber(slot1.target.x) or 0) >= (tonumber(unit.x) or 0) and 1 or -1
		unit.x = slot3._hellEnforcerExecutionLock.x - unit.facing * configNumber(unit, "hellEnforcerExecutionGrabOffset", defaultGrabOffset)
		unit.y = slot3._hellEnforcerExecutionLock.y

		setAnim(unit, "attack3", math.min(3, math.floor(slot5 * 3) + 1))

		if slot5 < 1 then
			return true
		end

		slot1.phase = "barrage"
		slot1.t = 0
		slot1.hits = 0

		setAnim(unit, "attack", 1)

		return true
	end
	stepExecutionBarrage = function(unit, slot1, slot2, slot3)
		local slot4, slot9, slot10
		if not tryLockExecutionTarget(unit, slot1) then
			return false
		end

		slot4 = slot1.target
		local slot5 = math.max(0.1, configNumber(unit, "hellEnforcerExecutionBarrageDur", defaultBarrageDur))
		local slot6 = math.max(1, math.floor(configNumber(unit, "hellEnforcerExecutionHitCount", defaultBarrageHitCount)))
		local slot7 = 6
		local slot8 = slot5 / slot6
		slot9 = slot8 / slot7
		slot1.t = slot1.t + slot2

		while slot1.hits < slot6 and slot1.t >= slot1.hits * slot8 + slot9 * 2 do
			slot1.hits = slot1.hits + 1

			slot3(slot4, (tonumber(unit.dmg) or 0) * configNumber(unit, "hellEnforcerExecutionHitMul", defaultBarrageHitMul), unit, require("src.game.awakening").isV8Family(unit) and {
				melee = true,
				skillDamage = true,
				skillBig = true,
				nativeActionHitCount = slot6,
				awakeningCast = unit._awakening and unit._awakening.cast
			} or nil)

			if not isAllyAlive(slot4, unit) then
				return false
			end
		end

		slot10 = math.min(slot1.t, math.max(0, slot5 - 1e-06))

		setAnim(unit, "attack", math.min(slot7, math.floor((slot10 - math.min(slot6 - 1, math.floor(slot10 / slot8)) * slot8) / slot9) + 1))

		unit.facing = (tonumber(slot4.x) or 0) >= (tonumber(unit.x) or 0) and 1 or -1
		unit.x = slot4._hellEnforcerExecutionLock.x - unit.facing * configNumber(unit, "hellEnforcerExecutionGrabOffset", defaultGrabOffset)
		unit.y = slot4._hellEnforcerExecutionLock.y

		if slot5 <= slot1.t then
			return false
		end

		return true
	end

	hell_enforcer = {}
	hell_enforcer.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Hell Enforcer" or slot1 == "지옥 집행관" or slot1 == "지옥 집행관 (Hell Enforcer)" or slot2 == "Hell Enforcer" or slot2 == "지옥 집행관" or slot2 == "지옥 집행관 (Hell Enforcer)"
	end
	hell_enforcer.cancel = function (slot0)
		if not slot0 then
			return false
		end

		local slot1 = slot0._hellEnforcerExecution

		if slot1 then
			clearExecutionState(slot0, slot1)
		end

		return slot1 ~= nil
	end
	hell_enforcer.validateTargetLock = function (slot0)
		if not (slot0 and slot0._hellEnforcerExecutionLock) then
			return false
		end

		local slot1 = slot0._hellEnforcerExecutionLock
		local slot2 = slot1.source

		if not slot2 or not slot2.alive or slot2.dying or slot2._hellEnforcerExecution ~= slot1.state or require("src.game.unit_abilities").dimensional_duel.separated(nil, slot2, slot0) then
			slot0._hellEnforcerExecutionLock = nil

			return false
		end

		return true
	end
	hell_enforcer.update = function (unit, slot1, slot2, slot3, slot4)
local slot5, slot6, slot7, slot9
		if not unit or not hell_enforcer.matches(slot1) or not slot1.alive or not not slot1.dying then
			return false
		end

		slot5 = math.max(0, tonumber(slot2) or 0)

		slot6 = slot1._hellEnforcerExecution

		if slot6 then
			if not isAllyAlive(slot6.target, slot1) then
				return clearExecutionState(slot1, slot6)
			end

			if not slot4 then
				return true
			end

			slot7 = nil

			if not ((slot6.phase ~= "leap" or stepExecutionLeap(slot1, slot6, slot5)) and (slot6.phase ~= "grab" or stepExecutionGrab(slot1, slot6, slot5)) and stepExecutionBarrage(slot1, slot6, slot5, slot3)) then
				return clearExecutionState(slot1, slot6)
			end

			return true
		end

		slot7 = math.max(0.1, configNumber(slot1, "hellEnforcerExecutionCd", defaultExecutionCd))
		slot1._hellEnforcerExecutionCdT = math.min(slot7, (tonumber(slot1._hellEnforcerExecutionCdT) or 0) + slot5)

		if slot1._hellEnforcerExecutionCdT < slot7 or not slot4 then
			return false
		end

		slot9 = findExecutionTarget(slot1, unit.allies, math.max(1, configNumber(slot1, "hellEnforcerExecutionRadius", defaultExecutionRadius)))

		if not slot9 then
			return false
		end

		beginExecution(slot1, slot9)

		return true
	end
end

do
	local applyDominionStacks, atkPerStack, clearTargetAndPending, configNumber, demonKindSet, dominionMaxStacks, hpPerStack, isAlive, matchesKindSet, maxStacks, processDominionQueue, setAnimDesync, sizePerStack, splashMaxTargets, splashRadius
	maxStacks = 5
	sizePerStack = 0.08
	atkPerStack = 0.07
	hpPerStack = 0.05
	splashRadius = 35
	splashMaxTargets = 2
	demonKindSet = {
		["지옥 마녀"] = true,
		["Hell Witch"] = true,
		["지옥 파수꾼 (Hell Warden)"] = true,
		["지옥 파수꾼"] = true,
		Succubus = true,
		["상급 악마 (High Demon)"] = true,
		["상급 악마"] = true,
		["High Demon"] = true,
		["악동 임프 (Rascal Imp)"] = true,
		["악동 임프"] = true,
		["Rascal Imp"] = true,
		["불씨 임프 (Ember Imp)"] = true,
		["불씨 임프"] = true,
		["Ember Imp"] = true,
		["임프 (Imp)"] = true,
		["임프"] = true,
		Imp = true,
		["Hell Warden"] = true,
		["서큐버스"] = true,
		["서큐버스 (Succubus)"] = true,
		["Demon Lord"] = true,
		["마왕"] = true,
		["마왕 (Demon Lord)"] = true,
		["발톱 악마 (Clawed Demon)"] = true,
		["발톱 악마"] = true,
		["Clawed Demon"] = true,
		["지옥 집행관 (Hell Enforcer)"] = true,
		["지옥 집행관"] = true,
		["Hell Enforcer"] = true,
		["지옥 마녀 (Hell Witch)"] = true
	}
	configNumber = function(slot0, slot1, slot2)
		local slot3 = slot0 and tonumber(slot0[slot1])

		if not slot3 or slot3 ~= slot3 or slot3 == math.huge or slot3 == -math.huge then
			return slot2
		end

		return slot3
	end
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and (tonumber(unit.hp) or 0) > 0
	end
	matchesKindSet = function(unit)
		if not unit then
			return false
		end

		return demonKindSet[unit.kind] == true or demonKindSet[unit.skin] == true
	end
	clearTargetAndPending = function(unit)
		if not unit then
			return
		end

		unit.target = nil
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._meleeLoop = false
		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._pendingJesterPrankHit = nil
	end
	setAnimDesync = function(unit, slot1)
		if not unit or not unit.anim then
			return
		end

		unit.anim.name = slot1
		unit.anim.frame = 1
		unit.anim.t = 0
		unit.anim.reverse = nil
		unit.anim._desynced = true
	end
	dominionMaxStacks = function(slot0)
		return math.max(1, math.floor(configNumber(slot0, "demonLordDominionMaxStacks", maxStacks)))
	end
	applyDominionStacks = function(unit)
		local slot1, slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10
		slot1 = math.max(0, math.floor(tonumber(unit._demonLordDominionStacks) or 0))

		if dominionMaxStacks(unit) <= slot1 then
			return false
		end

		if not unit._demonLordDominionBaseDmg then
			unit._demonLordDominionBaseDmg = math.max(0, tonumber(unit._baseDmg or unit.dmg) or 0)
		end

		if not unit._demonLordDominionBaseMaxHP then
			unit._demonLordDominionBaseMaxHP = math.max(1, tonumber(unit._baseMaxHP or unit.maxhp or unit.hp) or 1)
		end

		slot2 = slot1 + 1
		slot3 = math.max(0, tonumber(unit._baseDmg or unit.dmg) or 0)
		slot4 = slot3 > 0 and math.max(0, (tonumber(unit.dmg) or 0) / slot3) or 1 -- [?] ratio guard: bytecode keeps a divisor register here; the slot3 == 0 fallback (1) is inferred from the surrounding max/floor pattern
		slot5 = math.max(0, math.floor(unit._demonLordDominionBaseDmg * (1 + configNumber(unit, "demonLordDominionAtkPerStack", atkPerStack) * slot2) + 0.5))
		unit._baseDmg = slot5
		unit.dmg = math.max(0, math.floor(slot5 * slot4 + 0.5))
		slot6 = math.max(1, tonumber(unit._baseMaxHP or unit.maxhp or unit.hp) or 1)
		slot7 = math.max(1, tonumber(unit.maxhp or unit.hp) or 1)
		slot8 = slot7 / slot6
		slot9 = math.max(1, math.floor(unit._demonLordDominionBaseMaxHP * (1 + configNumber(unit, "demonLordDominionHpPerStack", hpPerStack) * slot2) + 0.5))
		slot10 = math.max(1, math.floor(slot9 * slot8 + 0.5))
		unit._baseMaxHP = slot9
		unit.maxhp = slot10
		unit.hp = math.min(slot10, math.max(0, tonumber(unit.hp) or 0) + math.max(0, slot10 - slot7))
		unit._demonLordDominionStacks = slot2
		unit.demonLordDominionScale = 1 + configNumber(unit, "demonLordDominionSizePerStack", sizePerStack) * slot2
		unit._shrinkScalePoof = {
			kind = "grow",
			t = 0,
			dur = 0.4
		}
		unit._demonLordDominionCastSerial = (tonumber(unit._demonLordDominionCastSerial) or 0) + 1

		return true
	end
	processDominionQueue = function(slot0)
		local slot1 = math.max(0, math.floor(tonumber(slot0._demonLordDominionQueue) or 0))

		if slot1 <= 0 or not applyDominionStacks(slot0) then
			slot0._demonLordDominionQueue = 0

			return false
		end

		slot0._demonLordDominionQueue = slot1 - 1
		slot0._demonLordDominionAnimating = true
		slot0._bossSkillBusy = true

		clearTargetAndPending(slot0)
		setAnimDesync(slot0, "attack3")

		return true
	end

	demon_lord = {}
	demon_lord.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Demon Lord" or slot1 == "마왕" or slot1 == "마왕 (Demon Lord)" or slot2 == "Demon Lord" or slot2 == "마왕" or slot2 == "마왕 (Demon Lord)"
	end
	demon_lord.onEnemyDeath = function (unit, target)
local slot2, slot3, slot5, slot6, slot7
		if not unit or not target or target.side ~= "enemy" or target._tricksterCharm or not matchesKindSet(target) then
			return false
		end

		slot2 = false
		slot3 = ipairs
		slot5 = unit.enemies or {}

		for slot6, slot7 in slot3(slot5) do
			if slot7 ~= target and slot7.side == "enemy" and demon_lord.matches(slot7) and isAlive(slot7) and not slot7._tricksterCharm and math.max(0, math.floor(tonumber(slot7._demonLordDominionStacks) or 0)) + math.max(0, math.floor(tonumber(slot7._demonLordDominionQueue) or 0)) < dominionMaxStacks(slot7) then
				slot7._demonLordDominionQueue = (math.max(0, math.floor(tonumber(slot7._demonLordDominionQueue) or 0))) + 1
				slot2 = true
			end
		end

		return slot2
	end
	demon_lord.update = function (slot0, target, slot2, slot3, slot4, slot5)
		if not slot0 or not demon_lord.matches(target) or not isAlive(target) then
			return false
		end

		if target._demonLordDominionAnimating then
			if target.anim and target.anim.name == "attack3" then
				target._bossSkillBusy = true

				return true
			end

			target._demonLordDominionAnimating = nil
			target._bossSkillBusy = nil
		end

		if slot5 and (tonumber(target._demonLordDominionQueue) or 0) > 0 then
			return processDominionQueue(target)
		end

		return false
	end
	demon_lord.afterBasicAttackHit = function (unit, slot1, slot2, slot3)
local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot14, slot15, slot16, slot17, slot18, slot19
		slot4 = math.max(0, math.floor(tonumber(slot1 and slot1._demonLordDominionStacks) or 0))

		if slot4 < 3 or not unit or not slot2 or type(slot3) ~= "function" then
			return false
		end

		slot5 = slot4 >= 5 and 0.6 or slot4 >= 4 and 0.5 or 0.4
		slot6 = math.max(1, configNumber(slot1, "demonLordDominionSplashRadius", splashRadius))
		slot7 = slot6 * slot6
		slot8 = tonumber(slot2.x) or 0
		slot9 = tonumber(slot2.y) or 0
		slot10 = {}
		slot11 = require("src.game.unit_abilities").dimensional_duel
		slot12 = ipairs
		slot14 = unit.allies or {}

		for slot15, slot16 in slot12(slot14) do
			if slot16 ~= slot2 and slot16.side == "ally" and slot16.alive and not slot16.dying and (tonumber(slot16.hp) or 0) > 0 and not slot16.isUndyingSoul and not slot16._venomMawSwallowed and not slot11.separated(unit, slot1, slot16) then
				slot17 = (tonumber(slot16.x) or 0) - slot8
				slot18 = (tonumber(slot16.y) or 0) - slot9

				slot19 = slot17 * slot17 + slot18 * slot18

				if slot7 >= slot19 then
					slot10[#slot10 + 1] = {
						target = slot16,
						distanceSq = slot19,
						index = slot15
					}
				end
			end
		end

		table.sort(slot10, function (unit, target)
			if unit.distanceSq == target.distanceSq then
				return unit.index < target.index
			end

			return unit.distanceSq < target.distanceSq
		end)

		slot12 = math.max(0, math.floor((tonumber(slot1.dmg) or 0) * slot5 + 0.5))
		slot18 = configNumber

		for slot18 = 1, math.min(math.max(0, math.floor(slot18(slot1, "demonLordDominionSplashMaxTargets", splashMaxTargets))), #slot10) do
			slot3(slot10[slot18].target, slot12, slot1, {
				basicAttack = true,
				area_damage = true
			})
		end

		return slot14 > 0
	end
	demon_lord.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		slot0._demonLordDominionQueue = 0
		slot0._demonLordDominionAnimating = nil
		slot0._bossSkillBusy = nil
	end
	demon_lord.constants = {
		MAX_STACKS = 5,
		SIZE_PER_STACK = 0.08,
		ATK_PER_STACK = 0.07,
		HP_PER_STACK = 0.05,
		SPLASH_RADIUS = 35,
		SPLASH_MAX_TARGETS = 2
	}
end

do
	local allyLaneWidth, applySoulImpact, backflowDuration, beginSoulBackflow, canApplySoulBackflow, castAnimation, castFrames, clearPendingStates, clearSoulBackflowCast, cooldown, effectDamageFrame, effectFrames, ellipseDistance, firstDelay, frameDuration, healDamageMul, healMaxHpFrac, isAlive, makeSoulImpact, primaryDamageMul, releaseFrame, setCastAnim, soulAssetFor, soulImpactOriginX, soulImpactOriginY, soulMarkerB, soulMarkerG, soulMarkerR, soulOriginX, soulOriginY, soulSpeed, soulSpriteName, splashDamageMul, splashMaxTargets, splashRadius
	firstDelay = 3
	cooldown = 6
	primaryDamageMul = 1.2
	splashDamageMul = 0.5
	splashRadius = 55
	splashMaxTargets = 2
	backflowDuration = 2.5
	healDamageMul = 0.6
	healMaxHpFrac = 0.25
	castAnimation = "attack2"
	castFrames = 14
	releaseFrame = 3
	effectFrames = 9
	effectDamageFrame = 3
	frameDuration = 0.08
	soulSpriteName = "SkeletonDragonSkill" -- [?] block-local name reconstructed from usage; the string value is exact from bytecode
	soulSpeed = 0.12
	soulMarkerR = 37
	soulMarkerG = 35
	soulMarkerB = 34
	soulOriginX = 55.5
	soulOriginY = 19.5
	soulImpactOriginX = 9.5
	soulImpactOriginY = 19.5
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and not unit._venomMawSwallowed and not unit.isUndyingSoul and (tonumber(unit.hp) == nil or (tonumber(unit.hp) or 0) > 0)
	end
	clearPendingStates = function(unit)
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._meleeLoop = nil
		unit._pendingGoblinHit = nil
		unit._pendingEnemyBasicHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._pendingJesterPrankHit = nil
	end
	setCastAnim = function(unit, slot1)
		if not unit or not unit.anim then
			return
		end

		unit.anim.name = castAnimation
		unit.anim.frame = math.max(1, math.min(castFrames, math.floor(tonumber(slot1) or 1)))
		unit.anim.t = 0
		unit.anim.reverse = nil
		unit.anim._desynced = true
	end
	allyLaneWidth = function(slot0)
		return math.max(1, math.floor((tonumber(slot0 and slot0.ui and slot0.ui.battle and slot0.ui.battle.allySize32) or 32) / 32 + 0.5))
	end
	ellipseDistance = function(slot0, target, slot2)
		local slot4, slot5
		slot4 = (tonumber(slot2 and slot2.x) or 0) - (tonumber(target and target.x) or 0)
		slot5 = ((tonumber(slot2 and slot2.y) or 0) - (tonumber(target and target.y) or 0)) / math.max(0.1, math.min(1, tonumber(slot0 and slot0.ui and slot0.ui.battle and slot0.ui.battle.rangeEllipseYScale) or 0.5))

		return slot4 * slot4 + slot5 * slot5
	end
	soulAssetFor = function(slot0, target)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot17, slot21, slot22, slot23, slot24, slot25
		slot2 = slot0 and slot0.assets and slot0.assets.units
		slot3 = slot2 and (slot2[target.skin] or slot2[target.kind] or slot2["Skeleton Dragon"])

		if not (slot3 and slot3._skeletonDragonSoulBackflowMarker) then
			slot5 = 0
			slot6 = 0
			slot7 = 0
			slot9 = slot3 and slot3.imageData

			if slot3 and slot3.quads and slot3.quads.attack2 and slot3.quads.attack2[releaseFrame] and slot9 then
				slot8 = slot3.quads.attack2[releaseFrame]

				slot10, slot11, slot12, slot13 = slot8:getViewport()

				for slot17 = 0, slot13 - 1 do
					for slot21 = 0, slot12 - 1 do
						slot22, slot23, slot24, slot25 = slot9:getPixel(slot10 + slot21, slot11 + slot17)

						if slot25 and slot25 > 0.05 and math.floor((slot22 or 0) * 255 + 0.5) == soulMarkerR and math.floor((slot23 or 0) * 255 + 0.5) == soulMarkerG and math.floor((slot24 or 0) * 255 + 0.5) == soulMarkerB then
							slot7 = slot7 + 1
							slot6 = slot6 + slot17
							slot5 = slot5 + slot21
						end
					end
				end
			end

			slot4 = {
				x = slot7 > 0 and slot5 / slot7 + 0.5 or soulOriginX,
				y = slot7 > 0 and slot6 / slot7 + 0.5 or soulOriginY
			}

			if slot3 then
				slot3._skeletonDragonSoulBackflowMarker = slot4
			end
		end

		slot5 = tonumber(slot3 and slot3.frameW) or 96
		slot6 = tonumber(slot3 and slot3.frameH) or 32
		slot7 = slot4.x
		slot8 = (tonumber(target.facing) or -1) < 0 and -1 or 1

		if slot8 < 0 then
			slot7 = slot5 - slot7
		end

		slot9 = allyLaneWidth(slot0)

		return (tonumber(target.x) or 0) + (slot7 - slot5 * 0.5) * slot9, (tonumber(target.y) or 0) + (slot4.y - slot6 * 0.5) * slot9, slot9, slot8
	end
	makeSoulImpact = function(unit, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7
		if not unit or not slot1 or not slot2 then
			return nil
		end

		slot3, slot4, slot5, slot6 = soulAssetFor(unit, slot1)
		slot7 = {
			_damagePending = true,
			t = 0,
			kind = "skeleton_dragon_soul_backflow",
			sprite = soulSpriteName,
			x = slot3,
			y = slot4,
			scale = slot5,
			facing = slot6,
			originX = soulImpactOriginX,
			originY = soulImpactOriginY,
			owner = slot1,
			target = slot2,
			_damageFrame = effectDamageFrame,
			anim = {
				t = 0,
				frame = 1,
				name = "soul_backflow",
				loop = false,
				frames = effectFrames,
				speed = soulSpeed
			}
		}
		unit.vfx = unit.vfx or {}
		unit.vfx[#unit.vfx + 1] = slot7

		return slot7
	end
	beginSoulBackflow = function(unit, slot1, slot2)
		unit._skeletonDragonSoulBackflowCast = {
			fired = false,
			t = 0,
			target = slot1
		}
		unit._skeletonDragonSoulBackflowNext = unit._skeletonDragonSoulBackflowClock + slot2
		unit._bossSkillBusy = true
		unit._bossSkillManualAnim = true

		clearPendingStates(unit)

		unit.facing = (tonumber(slot1.x) or 0) >= (tonumber(unit.x) or 0) and 1 or -1

		setCastAnim(unit, 1)
	end
	clearSoulBackflowCast = function(unit)
		unit._skeletonDragonSoulBackflowCast = nil
		unit._bossSkillBusy = nil
		unit._bossSkillManualAnim = nil

		if isAlive(unit) and unit.anim then
			unit.anim.name = "idle"
			unit.anim.frame = 1
			unit.anim.t = 0
			unit.anim.reverse = nil
			unit.anim._desynced = true
		end
	end
	canApplySoulBackflow = function(slot0, target)
		if not isAlive(slot0) or not isAlive(target) then
			return false
		end

		if require("src.game.unit_abilities").dimensional_duel.separated(nil, target, slot0) then
			return false
		end

		local slot2 = target._skeletonDragonSoulBackflowTarget

		if target._skeletonDragonSoulBackflowTarget and slot2 ~= slot0 and slot2._skeletonDragonSoulBackflow and slot2._skeletonDragonSoulBackflow.owner == target then
			slot2._skeletonDragonSoulBackflow = nil
		end

		slot0._skeletonDragonSoulBackflow = {
			visualT = 0,
			owner = target,
			t = math.max(0.1, tonumber(target.soulBackflowDuration) or backflowDuration),
			healRemaining = math.max(1, tonumber(target.maxhp or target.hp) or 1) * math.max(0, tonumber(target.soulBackflowHealMaxHpFrac) or healMaxHpFrac)
		}
		target._skeletonDragonSoulBackflowTarget = slot0

		require("src.game.combat").spitecap.onDebuff(slot0, nil, "_skeletonDragonSoulBackflow")

		return true
	end
	applySoulImpact = function(unit, slot1, slot2)
		local slot4, slot6, slot7, slot8, slot10, slot11, slot12, slot13, slot14
		local slot3 = slot1.owner
		slot1._damagePending = false
		slot4 = slot1.target

		if not isAlive(slot1.owner) or not isAlive(slot4) or type(slot2) ~= "function" then
			return false
		end

		slot1._soulImpactAt = tonumber(slot1.t) or 0
		slot1._soulImpactTargets = {
			slot4
		}

		slot2(slot4, math.max(0, math.floor((tonumber(slot3.dmg) or 0) * math.max(0, tonumber(slot3.soulBackflowPrimaryDamageMul) or primaryDamageMul) + 0.5)), slot3, {
			area_damage = true,
			skillBig = true,
			skillDamage = true,
			hitFlashColor = {
				0.6470588235294118,
				0.9725490196078431,
				0.8549019607843137
			}
		})

		if isAlive(slot4) then
			canApplySoulBackflow(slot4, slot3)
		end

		slot6 = math.max(0, tonumber(slot3.soulBackflowSplashRadius) or splashRadius)
		slot7 = {}
		slot8 = ipairs
		slot10 = unit and unit.allies or {}

		for slot11, slot12 in slot8(slot10) do
			if slot12 ~= slot4 and slot12.side == "ally" and isAlive(slot12) and not require("src.game.unit_abilities").dimensional_duel.separated(unit, slot3, slot12) then
				slot13 = (tonumber(slot12.x) or 0) - (tonumber(slot4.x) or 0)
				slot14 = (tonumber(slot12.y) or 0) - (tonumber(slot4.y) or 0)

				local slot15 = slot13 * slot13 + slot14 * slot14

				if slot15 <= slot6 * slot6 then
					slot7[#slot7 + 1] = {
						target = slot12,
						distanceSquared = slot15,
						index = slot11
					}
				end
			end
		end

		table.sort(slot7, function (unit, target)
			if unit.distanceSquared == target.distanceSquared then
				return unit.index < target.index
			end

			return unit.distanceSquared < target.distanceSquared
		end)

		slot8 = math.max(0, math.floor((tonumber(slot3.dmg) or 0) * math.max(0, tonumber(slot3.soulBackflowSplashDamageMul) or splashDamageMul) + 0.5))
		slot13 = math.max(0, math.floor(tonumber(slot3.soulBackflowSplashMaxTargets) or splashMaxTargets))

		for slot13 = 1, math.min(slot13, #slot7) do
			slot14 = slot7[slot13].target
			slot1._soulImpactTargets[#slot1._soulImpactTargets + 1] = slot14

			slot2(slot14, slot8, slot3, {
				area_damage = true,
				skillDamage = true,
				hitFlashColor = {
					0.2235294117647059,
					0.9372549019607843,
					0.6784313725490196
				}
			})
		end

		unit.hitStopT = math.max(tonumber(unit.hitStopT) or 0, 0.045)

		if (tonumber(slot10 and slot10.ampY) or 0) * (unit.cameraShake and math.max(0, 1 - (tonumber(slot10.t) or 0) / math.max(0.001, tonumber(slot10.dur) or 0.12)) or 0) < 1.5 then
			unit.cameraShake = {
				ampY = 1.5,
				t = 0,
				dur = 0.12
			}
		end

		return true
	end

	skeleton_dragon = {}
	skeleton_dragon.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Skeleton Dragon" or slot1 == "해골 드래곤" or slot1 == "해골 드래곤 (Skeleton Dragon)" or slot2 == "Skeleton Dragon" or slot2 == "해골 드래곤" or slot2 == "해골 드래곤 (Skeleton Dragon)"
	end
	skeleton_dragon.findTarget = function (slot0, target, slot2, slot3)
local slot4, slot5, slot6, slot7, slot8, slot9, slot11, slot12, slot13, slot14, slot15
		slot2 = require("src.game.combat").wooden_watchtower.targets(target, slot2, nil, slot0)

		if not slot0 or not isAlive(target) then
			return nil
		end

		slot4 = math.max(1, tonumber(slot3) or tonumber(target.distance) or 60)
		slot5 = slot4 * slot4
		slot6, slot7, slot8 = nil
		slot9 = ipairs
		slot11 = slot2 or {}

		for slot12, slot13 in slot9(slot11) do
			if slot13.side == "ally" and isAlive(slot13) and not require("src.game.unit_abilities").dimensional_duel.separated(slot0, target, slot13) then
				slot14 = ellipseDistance(slot0, target, slot13)

				if slot14 <= slot5 then
					slot15 = math.max(0, tonumber(slot13.dmg) or 0)

					if slot6 == nil or slot7 < slot15 or slot15 == slot7 and slot14 < slot8 then
						slot6 = slot13
						slot7 = slot15
						slot8 = slot14
					end
				end
			end
		end

		return slot6
	end
	skeleton_dragon.update = function (unit, slot1, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10
		if not unit or not skeleton_dragon.matches(slot1) or not isAlive(slot1) then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = math.max(0.1, tonumber(slot1.soulBackflowCd) or cooldown)
		slot8 = math.max(1, tonumber(slot1.soulBackflowRange) or tonumber(slot1.distance) or 60)
		slot1._skeletonDragonSoulBackflowClock = tonumber(slot1._skeletonDragonSoulBackflowClock) or 0
		slot1._skeletonDragonSoulBackflowNext = tonumber(slot1._skeletonDragonSoulBackflowNext) or math.max(0.1, tonumber(slot1.soulBackflowFirstDelay) or firstDelay)

		if slot5 then
			slot1._skeletonDragonSoulBackflowClock = slot1._skeletonDragonSoulBackflowClock + slot6
		end

		if not slot1._skeletonDragonSoulBackflowCast then
			slot1._bossSkillBusy = nil
			slot1._bossSkillManualAnim = nil

			if slot5 and slot1._skeletonDragonSoulBackflowNext <= slot1._skeletonDragonSoulBackflowClock and skeleton_dragon.findTarget(unit, slot1, unit.allies, slot8) then
				beginSoulBackflow(slot1, slot10, slot7)

				return true
			end

			return false
		end

		slot1._bossSkillBusy = true
		slot1._bossSkillManualAnim = true

		clearPendingStates(slot1)

		if not slot5 then
			return true
		end

		slot9 = slot1._skeletonDragonSoulBackflowCast
		slot9.t = (tonumber(slot9.t) or 0) + slot6
		slot10 = math.min(castFrames, 1 + math.floor(slot9.t / frameDuration + 1e-06))

		setCastAnim(slot1, slot10)

		if releaseFrame <= slot10 and not slot9.fired then
			makeSoulImpact(unit, slot1, slot9.target)

			slot9.fired = true
		end

		if slot9.t >= castFrames * frameDuration then
			clearSoulBackflowCast(slot1)
		end

		return true
	end
	skeleton_dragon.updateWorld = function (unit, slot1, slot2)
local slot3, slot4, slot6, slot7, slot8, slot9, slot10, slot14, slot15
		if not unit then
			return
		end

		slot3 = math.max(0, tonumber(slot1) or 0)
		slot4 = ipairs
		slot6 = unit.enemies or {}

		for slot7, slot8 in slot4(slot6) do
			if slot8._soulBackflowFlows then
				slot9 = slot8._soulBackflowFlows
				slot10 = {}

				for slot14, slot15 in ipairs(slot9) do
					slot15.age = (tonumber(slot15.age) or 0) + slot3

					if slot15.age < 0.8 then
						slot10[#slot10 + 1] = slot15
					end
				end

				slot8._soulBackflowFlows = #slot10 > 0 and slot10 or nil
			end
		end

		slot4 = ipairs
		slot6 = unit.allies or {}

		for slot7, slot8 in slot4(slot6) do
			if slot8._skeletonDragonSoulBackflow then
				slot9.visualT = (tonumber(slot9.visualT) or 0) + math.min(slot3, math.max(0, tonumber(slot9.t) or 0))
				slot9.t = math.max(0, (tonumber(slot9.t) or 0) - slot3)

				if slot9.t <= 0 or not isAlive(slot8) or not isAlive(slot9.owner) then
					if slot9.owner and slot9.owner._skeletonDragonSoulBackflowTarget == slot8 then
						slot9.owner._skeletonDragonSoulBackflowTarget = nil
					end

					slot8._skeletonDragonSoulBackflow = nil
				end
			end
		end
	end
	skeleton_dragon.consumeEffectDamage = function (slot0, target, slot2)
		if not target or target.kind ~= "skeleton_dragon_soul_backflow" or not target._damagePending or not target.anim or (tonumber(target._damageFrame) or effectDamageFrame) > (tonumber(target.anim.frame) or 1) then
			return false
		end

		return applySoulImpact(slot0, target, slot2)
	end
	skeleton_dragon.drawAbove = function (unit)
local slot1, slot2, slot3, slot5, slot6, slot7, slot8, slot15, slot16, slot17, slot18
		if not unit then
			return
		end

		slot1 = require("src.ui.effects").skeleton_dragon

		if slot1.hides() then
			return slot1.drawAbove(unit, function (slot0)
				return soulAssetFor(unit, slot0)
			end)
		end

		slot2 = require("src.ui.effects").soul_backflow_impact
		slot3 = ipairs
		slot5 = unit.enemies or {}

		for slot6, slot7 in slot3(slot5) do
			slot8 = slot7._skeletonDragonSoulBackflowCast

			if slot8 and not slot8.fired and isAlive(slot7) then
				slot15, slot16, slot17, slot18 = soulAssetFor(unit, slot7)

				slot2.drawCharge(slot15, slot16, slot17, slot18, (tonumber(slot8.t) or 0) / ((releaseFrame - 1) * frameDuration))
			end
		end

		slot3 = ipairs
		slot5 = unit.vfx or {}

		for slot6, slot7 in slot3(slot5) do
			if slot7.kind == "skeleton_dragon_soul_backflow" then
				slot2.drawEffect(slot7, unit)
			end
		end
	end
	skeleton_dragon.consumeAllyBasicAttack = function (slot0, slot1)
local slot2, slot3, slot4, slot5, slot7, slot8, slot9
		slot2 = slot0 and slot0._skeletonDragonSoulBackflow
		slot3 = slot2 and slot2.owner

		if not slot2 or (tonumber(slot2.t) or 0) <= 0 or not isAlive(slot0) or not isAlive(slot3) then
			if slot0 and slot2 then
				slot0._skeletonDragonSoulBackflow = nil
			end

			return false
		end

		if require("src.game.unit_abilities").dimensional_duel.separated(nil, slot0, slot3) then
			return false
		end

		slot5 = math.max(0, (tonumber(slot3.maxhp) or tonumber(slot3.hp) or 0) - (tonumber(slot3.hp) or 0))
		slot4 = math.max(0, tonumber(slot2.healRemaining) or 0)
		slot7 = require("src.game.combat").spiked_buckler.healMul(slot3)
		slot8 = math.min(math.max(0, math.floor((tonumber(slot1) or 0) * math.max(0, tonumber(slot3.soulBackflowHealDamageMul) or healDamageMul) + 0.5)), slot4, slot7 > 0 and math.floor(slot5 / slot7) or 0)
		slot9 = slot7 >= 1 and slot8 or math.min(slot5, math.floor(slot8 * slot7 + 0.5))

		if slot9 > 0 then
			slot3.hp = math.min(tonumber(slot3.maxhp) or slot3.hp, (tonumber(slot3.hp) or 0) + slot9)
			slot2.healRemaining = slot4 - slot8
			slot3.hpbarShowT = math.max(tonumber(slot3.hpbarShowT) or 0, 1.2)
			slot3.healPlus = {
				t = 0,
				dur = 0.72,
				spriteAlpha = 0.9,
				spriteTint = true,
				amount = slot9,
				spriteColor = {
					0.22,
					0.9,
					0.48
				}
			}
			slot3.damagePopups = slot3.damagePopups or {}
			slot3.damagePopups[#slot3.damagePopups + 1] = {
				t = 0,
				dur = 0.8,
				kind = "heal",
				amt = slot9,
				stackIdx = math.min(1, #slot3.damagePopups)
			}

			if #slot3.damagePopups > 2 then
				table.remove(slot3.damagePopups, 1)
			end
		end

		slot3._soulBackflowFlows = slot3._soulBackflowFlows or {}
		slot3._soulBackflowFlows[#slot3._soulBackflowFlows + 1] = {
			age = 0,
			from = slot0
		}

		return true
	end
	skeleton_dragon.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		local target = slot0._skeletonDragonSoulBackflowTarget

		if target and target._skeletonDragonSoulBackflow and target._skeletonDragonSoulBackflow.owner == slot0 then
			target._skeletonDragonSoulBackflow = nil
		end

		slot0._skeletonDragonSoulBackflowTarget = nil
		slot0._skeletonDragonSoulBackflowCast = nil
		slot0._bossSkillBusy = nil
		slot0._bossSkillManualAnim = nil
	end
	skeleton_dragon.constants = {
		FIRST_DELAY = 3,
		COOLDOWN = 6,
		PRIMARY_DAMAGE_MUL = 1.2,
		SPLASH_DAMAGE_MUL = 0.5,
		SPLASH_RADIUS = 55,
		SPLASH_MAX_TARGETS = 2,
		BACKFLOW_DURATION = 2.5,
		HEAL_DAMAGE_MUL = 0.6,
		HEAL_MAX_HP_FRAC = 0.25,
		CAST_ANIMATION = "attack2",
		CAST_FRAMES = 14,
		RELEASE_FRAME = 3,
		EFFECT_FRAMES = 9,
		EFFECT_DAMAGE_FRAME = 3
	}
end

do
	local beginShurikenCast, castAnimation, castFinalFrame, clearShurikenCast, clearTargetAndPending, combat, cooldown, ellipseDistance, firstDelay, frameDuration, groundPoint, isAlive, projectiles, range, releaseFrame, setCastAnim
	firstDelay = 5
	cooldown = 5
	range = 140
	frameDuration = 0.11
	releaseFrame = 6
	castAnimation = "attack2"
	castFinalFrame = 11
	combat = require("src.game.combat").stage6_rift
	projectiles = require("src.game.projectiles").space_assassin_shuriken
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and not unit._venomMawSwallowed and not unit.isUndyingSoul and (tonumber(unit.hp) == nil or (tonumber(unit.hp) or 0) > 0)
	end
	clearTargetAndPending = function(unit)
		unit.target = nil
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._meleeLoop = false
		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._pendingJesterPrankHit = nil
	end
	setCastAnim = function(unit, slot1)
		if not unit or not unit.anim then
			return
		end

		unit.anim.name = castAnimation
		unit.anim.frame = math.max(1, math.min(castFinalFrame, math.floor(tonumber(slot1) or 1)))
		unit.anim.t = 0
		unit.anim.reverse = nil
		unit.anim._desynced = true
	end
	groundPoint = function(slot0, target)
		local slot2, slot3, slot4
		slot2 = tonumber(slot0 and slot0.ui and slot0.ui.battle and slot0.ui.battle.allySize32) or 32

		if slot0 and type(slot0.entityGroundPoint) == "function" then
			slot3, slot4 = slot0:entityGroundPoint(target, slot2)

			if slot3 and slot4 then
				return slot3, slot4
			end
		end

		return tonumber(target and target.x) or 0, tonumber(target and target.y) or 0
	end
	ellipseDistance = function(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot8, slot9
		slot3, slot4 = groundPoint(slot0, slot1)
		slot5, slot6 = groundPoint(slot0, slot2)
		slot8 = slot5 - slot3
		slot9 = (slot6 - slot4) / math.max(0.1, math.min(1, tonumber(slot0 and slot0.ui and slot0.ui.battle and slot0.ui.battle.rangeEllipseYScale) or 0.5))

		return slot8 * slot8 + slot9 * slot9
	end
	beginShurikenCast = function(unit, slot1)
		unit._spaceAssassinShurikenCast = {
			fired = false,
			t = 0,
			target = slot1
		}
		unit._bossSkillBusy = true
		unit._bossSkillManualAnim = true

		clearTargetAndPending(unit)

		unit.facing = (tonumber(slot1.x) or 0) >= (tonumber(unit.x) or 0) and 1 or -1

		setCastAnim(unit, 1)
	end
	clearShurikenCast = function(unit)
		unit._spaceAssassinShurikenCast = nil
		unit._bossSkillBusy = nil
		unit._bossSkillManualAnim = nil

		if isAlive(unit) and unit.anim then
			unit.anim.name = "idle"
			unit.anim.frame = 1
			unit.anim.t = 0
			unit.anim.reverse = nil
			unit.anim._desynced = true
		end
	end

	space_assassin = {}
	space_assassin.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Space Assassin" or slot1 == "우주 암살자" or slot1 == "우주 암살자 (Space Assassin)" or slot2 == "Space Assassin" or slot2 == "우주 암살자" or slot2 == "우주 암살자 (Space Assassin)"
	end
	space_assassin.findTarget = function (slot0, slot1, slot2, slot3)
local slot4, slot5, slot6, slot7, slot8, slot9, slot11, slot12, slot13, slot14, slot15
		slot2 = require("src.game.combat").wooden_watchtower.targets(slot1, slot2, nil, slot0)

		if not slot0 or not isAlive(slot1) then
			return nil
		end

		slot4 = combat.entityLane(slot0, slot1)

		if slot4 == nil then
			return nil
		end

		slot5 = math.max(1, tonumber(slot3) or range)
		slot6 = slot5 * slot5
		slot7, slot8 = nil
		slot9 = ipairs
		slot11 = slot2 or {}

		for slot12, slot13 in slot9(slot11) do
			if slot13.side == "ally" and isAlive(slot13) and not require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot1, slot13) then
				slot14 = combat.entityLane(slot0, slot13)

				if slot14 ~= nil and slot14 ~= slot4 then
					slot15 = ellipseDistance(slot0, slot1, slot13)

					if slot15 <= slot6 and (slot8 == nil or slot15 < slot8) then
						slot7 = slot13
						slot8 = slot15
					end
				end
			end
		end

		return slot7, slot8
	end
	space_assassin.update = function (unit, target, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10, slot12, slot13
		if not unit or not space_assassin.matches(target) or not isAlive(target) then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = math.max(0.1, tonumber(target.spaceAssassinShurikenCd) or cooldown)
		slot8 = math.max(1, tonumber(target.spaceAssassinShurikenRange) or range)
		target._spaceAssassinShurikenClock = tonumber(target._spaceAssassinShurikenClock) or 0
		target._spaceAssassinShurikenNext = tonumber(target._spaceAssassinShurikenNext) or math.max(0.1, tonumber(target.spaceAssassinShurikenFirstDelay) or firstDelay)

		if slot5 then
			target._spaceAssassinShurikenClock = target._spaceAssassinShurikenClock + slot6
		end

		if not target._spaceAssassinShurikenCast then
			target._bossSkillBusy = nil
			target._bossSkillManualAnim = nil

			if slot5 and target._spaceAssassinShurikenNext <= target._spaceAssassinShurikenClock then
				slot10 = space_assassin.findTarget(unit, target, unit.allies, slot8)

				if slot10 then
					beginShurikenCast(target, slot10)

					return true
				end
			end

			return false
		end

		target._bossSkillBusy = true
		target._bossSkillManualAnim = true

		clearTargetAndPending(target)

		if not slot5 then
			return true
		end

		slot9 = target._spaceAssassinShurikenCast
		slot10 = math.max(0.01, tonumber(target.spaceAssassinShurikenFrameDur) or frameDuration)
		slot9.t = (tonumber(slot9.t) or 0) + slot6
		slot12 = math.min(castFinalFrame, 1 + math.floor(slot9.t / slot10 + 1e-06))

		setCastAnim(target, slot12)

		if math.max(1, math.min(castFinalFrame, math.floor(tonumber(target.spaceAssassinShurikenReleaseFrame) or releaseFrame))) <= slot12 and not slot9.fired then
			slot13 = space_assassin.findTarget(unit, target, unit.allies, slot8)

			if slot13 then
				target.facing = (tonumber(slot13.x) or 0) >= (tonumber(target.x) or 0) and 1 or -1

				if projectiles.spawn(unit, target, slot13) then
					target._spaceAssassinShurikenNext = target._spaceAssassinShurikenClock + slot7
				end
			end

			slot9.fired = true
		end

		if slot9.t >= slot10 * castFinalFrame then
			clearShurikenCast(target)
		end

		return true
	end
	space_assassin.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		slot0._spaceAssassinShurikenCast = nil
		slot0._bossSkillBusy = nil
		slot0._bossSkillManualAnim = nil
	end
	space_assassin.constants = {
		FIRST_DELAY = 5,
		COOLDOWN = 5,
		RANGE = 140,
		FRAME_DURATION = 0.11,
		RELEASE_FRAME = 6,
		CAST_ANIMATION = "attack2",
		CAST_FINAL_FRAME = 11
	}
end

do
	local activateShield, beginGuardCast, castAnimation, castFinalFrame, clearGuardCast, clearPendingStates, combat, cooldown, damageReduction, firstDelay, frameDuration, isAlive, isProjectileAttack, setAnim, shieldDuration, shieldTriggerFrame
	firstDelay = 3
	cooldown = 6
	shieldDuration = 2.5
	frameDuration = 0.14
	damageReduction = 0
	castAnimation = "attack2"
	castFinalFrame = 12
	shieldTriggerFrame = 7
	combat = require("src.game.combat").stage6_rift
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and not unit._venomMawSwallowed and not unit.isUndyingSoul and (tonumber(unit.hp) == nil or (tonumber(unit.hp) or 0) > 0)
	end
	clearPendingStates = function(unit)
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._meleeLoop = nil
		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._pendingJesterPrankHit = nil
	end
	setAnim = function(unit, slot1, slot2)
		if not unit or not unit.anim then
			return
		end

		unit.anim.name = slot1
		unit.anim.frame = math.max(1, math.floor(tonumber(slot2) or 1))
		unit.anim.t = 0
		unit.anim.reverse = nil
		unit.anim._desynced = true
	end
	isProjectileAttack = function(unit, slot1)
		local slot2 = type(slot1) == "table" and slot1 or nil

		if slot2 and (slot2.singleProjectile == true or slot2.projectileAttack == true or slot2.rangedAttack == true) then
			return true
		end

		if not unit then
			return false
		end

		if unit.ranged == true or unit.isRanged == true or unit.attackType == "ranged" then
			return true
		end

		local slot3 = tostring(unit.role or "")

		if slot3 == "archer" or slot3 == "mage" then
			return true
		end

		return (tonumber(unit.distance) or 0) >= 70
	end
	beginGuardCast = function(slot0, slot1)
		slot0._spaceGuardianGuardCast = {
			shieldActivated = false,
			t = 0
		}
		slot0._spaceGuardianGuardNext = slot0._spaceGuardianGuardClock + slot1
		slot0._bossSkillBusy = true
		slot0._bossSkillManualAnim = true

		clearPendingStates(slot0)
		setAnim(slot0, castAnimation, 1)
	end
	activateShield = function(slot0)
		local slot1, slot2, slot6, slot7, slot8
		slot1 = math.max(0.1, tonumber(slot0.spaceGuardianShieldDur) or shieldDuration)
		slot0._spaceGuardianShieldT = slot1
		slot0._spaceGuardianShieldMaxDur = slot1
		slot0._spaceGuardianShieldActive = true
		slot0._spaceGuardianShieldSpawnBurst = {
			dur = 0.35,
			t = 0
		}
		slot2 = {}

		for slot6 = 1, 12 do
			slot7 = slot6 / 12 * math.pi * 2 + slot6 * 0.35
			slot8 = 40 + slot6 * 7 % 5 * 10

			table.insert(slot2, {
				x = 0,
				y = 0,
				vx = math.cos(slot7) * slot8,
				vy = math.sin(slot7) * slot8 * 0.7,
				life = 0.3 + slot6 * 3 % 4 * 0.03,
				maxLife = 0.3 + slot6 * 3 % 4 * 0.03,
				isLarge = slot6 % 3 == 0
			})
		end

		slot0._spaceGuardianSparks = slot2
	end
	clearGuardCast = function(slot0)
		slot0._spaceGuardianGuardCast = nil
		slot0._bossSkillBusy = nil
		slot0._bossSkillManualAnim = nil

		if isAlive(slot0) then
			setAnim(slot0, "idle", 1)
		end
	end

	space_guardian = {}
	space_guardian.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Space Guardian" or slot1 == "우주 수호자" or slot1 == "우주 수호자 (Space Guardian)" or slot2 == "Space Guardian" or slot2 == "우주 수호자" or slot2 == "우주 수호자 (Space Guardian)"
	end
	space_guardian.update = function (slot0, slot1, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot15, slot16
		if not slot0 or not space_guardian.matches(slot1) or not isAlive(slot1) then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = math.max(0.1, tonumber(slot1.spaceGuardianShieldCd) or cooldown)
		slot1._spaceGuardianGuardClock = tonumber(slot1._spaceGuardianGuardClock) or 0
		slot1._spaceGuardianGuardNext = tonumber(slot1._spaceGuardianGuardNext) or math.max(0.1, tonumber(slot1.spaceGuardianShieldFirstDelay) or firstDelay)

		if slot5 then
			slot1._spaceGuardianGuardClock = slot1._spaceGuardianGuardClock + slot6
		end

		slot1._spaceGuardianShieldHitT = math.max(0, (tonumber(slot1._spaceGuardianShieldHitT) or 0) - slot6)

		if math.max(0, tonumber(slot1._spaceGuardianShieldT) or 0) <= 0 then
			slot1._spaceGuardianShieldT = nil
			slot1._spaceGuardianShieldActive = nil
		else
			if slot5 then
				slot8 = math.max(0, slot8 - slot6)
			end

			slot1._spaceGuardianShieldT = slot8
			slot1._spaceGuardianShieldActive = slot8 > 0 or nil
		end

		if slot1._spaceGuardianShieldSpawnBurst then
			slot9 = slot1._spaceGuardianShieldSpawnBurst
			slot9.t = slot9.t + slot6

			if slot9.dur <= slot9.t then
				slot1._spaceGuardianShieldSpawnBurst = nil
			end
		end

		if slot1._spaceGuardianSparks then
			slot10 = slot1._spaceGuardianSparks
			slot11 = 0

			for slot15, slot16 in ipairs(slot10) do
				slot16.life = slot16.life - slot6

				if slot16.life > 0 then
					slot11 = slot11 + 1
					slot16.x = slot16.x + slot16.vx * slot6
					slot16.y = slot16.y + slot16.vy * slot6
					slot16.vx = slot16.vx * math.max(0, 1 - slot6 * 4.5)
					slot16.vy = slot16.vy * math.max(0, 1 - slot6 * 4.5)
				end
			end

			if slot11 == 0 and not slot9 then
				slot1._spaceGuardianSparks = nil
			end
		end

		if slot1._spaceGuardianGuardCast then
			slot1._bossSkillBusy = true
			slot1._bossSkillManualAnim = true

			clearPendingStates(slot1)

			if not slot5 then
				return true
			end

			slot11 = slot1._spaceGuardianGuardCast
			slot12 = math.max(0.01, tonumber(slot1.spaceGuardianShieldFrameDur) or frameDuration)
			slot11.t = (tonumber(slot11.t) or 0) + slot6
			slot13 = math.min(castFinalFrame, 1 + math.floor(slot11.t / slot12 + 1e-06))

			if not slot11.shieldActivated and shieldTriggerFrame <= slot13 then
				slot13 = shieldTriggerFrame
			end

			setAnim(slot1, castAnimation, slot13)

			if slot13 == shieldTriggerFrame and not slot11.shieldActivated then
				slot11.shieldActivated = true

				activateShield(slot1)
			end

			if slot11.t >= slot12 * castFinalFrame then
				clearGuardCast(slot1)
			end

			return true
		end

		slot1._bossSkillBusy = nil
		slot1._bossSkillManualAnim = nil

		if slot1._spaceGuardianShieldActive then
			return false
		end

		if slot5 and slot1._spaceGuardianGuardNext <= slot1._spaceGuardianGuardClock then
			beginGuardCast(slot1, slot7)

			return true
		end

		return false
	end
	space_guardian.blocksDamageToEnemy = function (slot0, slot1, slot2, slot3)
local slot4, slot5
		if not slot0 or not space_guardian.matches(slot1) or not isAlive(slot1) or not slot1._spaceGuardianShieldActive or (tonumber(slot1._spaceGuardianShieldT) or 0) <= 0 or not isProjectileAttack(slot2, slot3) then
			return false
		end

		slot4 = combat.entityLane(slot0, slot1)
		slot5 = combat.entityLane(slot0, slot2)

		if slot4 == nil or slot5 == nil or slot4 == slot5 then
			return false
		end

		slot1._spaceGuardianShieldHitT = 0.18
		slot1._spaceGuardianShieldHitX = tonumber(slot2 and slot2.x)
		slot1._spaceGuardianShieldHitY = tonumber(slot2 and slot2.y)

		return true
	end
	space_guardian.retainsAllyTarget = function (slot0, slot1, slot2)
		return space_guardian.matches(slot1) and isAlive(slot1) and (slot1._spaceGuardianGuardCast ~= nil or slot1._spaceGuardianShieldActive and (tonumber(slot1._spaceGuardianShieldT) or 0) > 0) and combat.targetAllowed(slot0, slot2, slot1)
	end
	space_guardian.modifyDamageToEnemy = function (slot0, slot1, slot2)
local slot3
		slot3 = math.max(0, tonumber(slot1) or 0)

		if not space_guardian.matches(slot0) or not isAlive(slot0) or not slot0._spaceGuardianShieldActive or (tonumber(slot0._spaceGuardianShieldT) or 0) <= 0 then
			return slot3
		end

		return slot3 * (1 - math.max(0, math.min(1, tonumber(slot0.spaceGuardianShieldDamageReduction) or damageReduction)))
	end
	space_guardian.drawAbove = function (unit)
local slot1, slot2, slot3, slot4, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot16, slot17, slot18, slot19, slot20, slot21, slot22, slot23, slot26, slot27, slot28, slot29, slot30, slot31, slot32
		if not unit or not love or not love.graphics then
			return
		end

		slot1 = require("src.ui.effects").space_guardian

		if slot1.hides() then
			return slot1.drawAbove(unit, space_guardian.matches)
		end

		slot2 = love.timer and love.timer.getTime and love.timer.getTime() or 0
		slot3 = tonumber(unit.ui and unit.ui.battle and unit.ui.battle.allySize32) or 32

		love.graphics.push("all")

		slot4 = ipairs
		slot6 = unit.enemies or {}

		for slot7, slot8 in slot4(slot6) do
			if space_guardian.matches(slot8) and isAlive(slot8) and (slot8._spaceGuardianShieldActive or slot8._spaceGuardianShieldSpawnBurst) then
				slot9, slot10, slot11, slot12 = nil

				if type(unit.entitySpriteBoundsWorld) == "function" then
					slot9, slot10, slot11, slot12 = unit:entitySpriteBoundsWorld(slot8, slot3, true)
				end

				slot13 = math.floor((tonumber(slot9) and slot9 + (tonumber(slot11) or slot3) * 0.5 or tonumber(slot8.x) or 0) + 0.5)
				slot14 = math.floor((tonumber(slot10) and slot10 + (tonumber(slot12) or slot3) * 0.5 or (tonumber(slot8.y) or 0) - slot3 * 0.28) + 0.5)
				slot16 = math.max(0, math.min(1, math.max(0, tonumber(slot8._spaceGuardianShieldT) or 0) / 0.22))
				slot17 = slot8._spaceGuardianShieldSpawnBurst
				slot18 = slot17 and math.min(1, (tonumber(slot17.t) or 0) / math.max(0.01, tonumber(slot17.dur) or 0.35)) or 1
				slot19 = math.max(0, math.min(1, (tonumber(slot8._spaceGuardianShieldHitT) or 0) / 0.18))

				love.graphics.setBlendMode("add", "alphamultiply")

				if slot17 and slot18 < 1 then
					slot20 = (1 - slot18) * (slot8._spaceGuardianShieldActive and slot16 or 1)
					slot21 = math.floor(4 + slot18 * 16)

					love.graphics.setColor(1, 0.92, 0.55, 0.95 * slot20)
					love.graphics.rectangle("fill", slot13 - slot21, slot14 + math.floor(slot12 * 0.44), slot21 * 2 + 1, 1)
					love.graphics.setColor(1, 1, 1, 1 * slot20)
					love.graphics.rectangle("fill", slot13 - 1, slot14 - 1, 3, 3)

					if slot8._spaceGuardianSparks then
						for slot26, slot27 in ipairs(slot8._spaceGuardianSparks) do
							if slot27.life > 0 then
								slot28 = slot27.life / slot27.maxLife * slot20
								slot29 = math.floor(slot13 + slot27.x + 0.5)
								slot30 = math.floor(slot14 + slot27.y + 0.5)

								if slot27.isLarge then
									love.graphics.setColor(1, 0.92, 0.5, 1 * slot28)
									love.graphics.rectangle("fill", slot29 - 1, slot30 - 1, 2, 2)
								else
									love.graphics.setColor(0.35, 0.9, 1, 0.95 * slot28)
									love.graphics.rectangle("fill", slot29, slot30, 1, 1)
								end
							end
						end
					end
				end

				if slot8._spaceGuardianShieldActive and slot16 > 0.001 then
					slot20 = math.floor(slot11 * 0.46 + 4)
					slot21 = math.floor(slot12 * 0.44 + 4)

					slot22 = 4

					for slot26 = 1, 4 do
						slot27 = slot2 * 1.6 + slot26 * math.pi * 2 / slot22
						slot28 = math.floor(slot13 + math.cos(slot27) * slot20 + 0.5)
						slot29 = math.floor(slot14 + math.sin(slot27) * slot21 + 0.5)
						slot31 = (0.55 + 0.45 * (math.sin(slot27) + 1) * 0.5) * slot16
						slot32 = slot27 - 0.16

						love.graphics.setColor(0.3, 0.85, 1, 0.55 * slot31)
						love.graphics.rectangle("fill", math.floor(slot13 + math.cos(slot32) * slot20 + 0.5), math.floor(slot14 + math.sin(slot32) * slot21 + 0.5), 1, 1)
						love.graphics.setColor(0.4, 0.92, 1, 0.95 * slot31)
						love.graphics.rectangle("fill", slot28 - 1, slot29, 3, 1)
						love.graphics.rectangle("fill", slot28, slot29 - 1, 1, 3)
						love.graphics.setColor(1, 1, 1, 1 * slot31)
						love.graphics.rectangle("fill", slot28, slot29, 1, 1)
					end

					if slot19 > 0 then
						slot23 = (slot8.facing == 1 or slot8.facing == -1) and slot8.facing or -1

						love.graphics.setColor(1, 1, 1, slot19 * 1 * slot16)

						for slot27 = 1, 4 do
							love.graphics.rectangle("fill", math.floor(slot13 + slot23 * (slot11 * 0.4 + slot27 * 3) + 0.5), math.floor(slot14 + (slot27 - 2.5) * 5 + 0.5), 1, 1)
						end
					end
				end
			end
		end

		love.graphics.pop()
	end
	space_guardian.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		slot0._spaceGuardianGuardCast = nil
		slot0._spaceGuardianShieldT = nil
		slot0._spaceGuardianShieldActive = nil
		slot0._spaceGuardianShieldHitT = nil
		slot0._spaceGuardianShieldSpawnBurst = nil
		slot0._spaceGuardianSparks = nil
		slot0._bossSkillBusy = nil
		slot0._bossSkillManualAnim = nil
	end
	space_guardian.constants = {
		FIRST_DELAY = 3,
		COOLDOWN = 6,
		SHIELD_DURATION = 2.5,
		DAMAGE_REDUCTION = 0,
		FRAME_DURATION = 0.14,
		CAST_ANIMATION = "attack2",
		CAST_FINAL_FRAME = 12,
		SHIELD_TRIGGER_FRAME = 7
	}
end

do
	local beginGravityCast, castAnimation, castFinalFrame, clearGravityCast, clearTargetAndPending, cooldown, ellipseDistance, firstDelay, frameDuration, groundPoint, impactFlashDuration, isAlive, isRangedUnit, projectiles, rangeDuration, reducedRange, releaseFrame, setCastAnim
	firstDelay = 4
	cooldown = 7
	rangeDuration = 3
	reducedRange = 55
	frameDuration = 0.12
	releaseFrame = 6
	impactFlashDuration = 0.34
	castAnimation = "attack2"
	castFinalFrame = 17
	projectiles = require("src.game.projectiles").space_hunter_gravity_arrow
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and not unit._venomMawSwallowed and not unit.isUndyingSoul and (tonumber(unit.hp) == nil or (tonumber(unit.hp) or 0) > 0)
	end
	clearTargetAndPending = function(unit)
		unit.target = nil
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._meleeLoop = nil
		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._pendingJesterPrankHit = nil
	end
	setCastAnim = function(unit, slot1)
		if not unit or not unit.anim then
			return
		end

		unit.anim.name = castAnimation
		unit.anim.frame = math.max(1, math.min(castFinalFrame, math.floor(tonumber(slot1) or 1)))
		unit.anim.t = 0
		unit.anim.reverse = nil
		unit.anim._desynced = true
	end
	groundPoint = function(slot0, target)
		local slot2, slot3, slot4
		slot2 = tonumber(slot0 and slot0.ui and slot0.ui.battle and slot0.ui.battle.allySize32) or 32

		if slot0 and type(slot0.entityGroundPoint) == "function" then
			slot3, slot4 = slot0:entityGroundPoint(target, slot2)

			if slot3 and slot4 then
				return slot3, slot4
			end
		end

		return tonumber(target and target.x) or 0, tonumber(target and target.y) or 0
	end
	ellipseDistance = function(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot8, slot9
		slot3, slot4 = groundPoint(slot0, slot1)
		slot5, slot6 = groundPoint(slot0, slot2)
		slot8 = slot5 - slot3
		slot9 = (slot6 - slot4) / math.max(0.1, math.min(1, tonumber(slot0 and slot0.ui and slot0.ui.battle and slot0.ui.battle.rangeEllipseYScale) or 0.5))

		return slot8 * slot8 + slot9 * slot9
	end
	isRangedUnit = function(unit)
		local slot2
		if not unit then
			return false
		end

		local slot1 = tostring(unit.role or "")

		if slot1 == "archer" or slot1 == "mage" or slot1 == "ranged" then
			return true
		end

		if unit.ranged == true or unit.isRanged == true or unit.attackType == "ranged" then
			return true
		end

		slot2 = tonumber(unit.distance) or 0

		local slot3 = unit._spaceHunterGravityRange

		if slot3 and slot3.originalDistance ~= nil then
			slot2 = tonumber(slot3.originalDistance) or slot2
		end

		return slot2 >= 70
	end
	beginGravityCast = function(unit, slot1, slot2)
		unit._spaceHunterGravityCast = {
			fired = false,
			t = 0,
			target = slot1
		}
		unit._spaceHunterGravityNext = unit._spaceHunterGravityClock + slot2
		unit._bossSkillBusy = true
		unit._bossSkillManualAnim = true

		clearTargetAndPending(unit)

		unit.facing = (tonumber(slot1.x) or 0) >= (tonumber(unit.x) or 0) and 1 or -1

		setCastAnim(unit, 1)
	end
	clearGravityCast = function(unit)
		unit._spaceHunterGravityCast = nil
		unit._bossSkillBusy = nil
		unit._bossSkillManualAnim = nil

		if isAlive(unit) and unit.anim then
			unit.anim.name = "idle"
			unit.anim.frame = 1
			unit.anim.t = 0
			unit.anim.reverse = nil
			unit.anim._desynced = true
		end
	end

	space_hunter = {}
	space_hunter.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Space Hunter" or slot1 == "우주 사냥꾼" or slot1 == "우주 사냥꾼 (Space Hunter)" or slot2 == "Space Hunter" or slot2 == "우주 사냥꾼" or slot2 == "우주 사냥꾼 (Space Hunter)"
	end
	space_hunter.findTarget = function (slot0, slot1, slot2)
local slot3, slot4, slot5, slot7, slot8, slot9, slot10
		slot2 = require("src.game.combat").wooden_watchtower.targets(slot1, slot2, nil, slot0)

		if not slot0 or not isAlive(slot1) then
			return nil
		end

		slot3, slot4 = nil
		slot5 = ipairs
		slot7 = slot2 or {}

		for slot8, slot9 in slot5(slot7) do
			if slot9.side == "ally" and isAlive(slot9) and isRangedUnit(slot9) and not require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot1, slot9) then
				slot10 = ellipseDistance(slot0, slot1, slot9)

				if slot4 == nil or slot4 < slot10 then
					slot3 = slot9
					slot4 = slot10
				end
			end
		end

		return slot3, slot4
	end
	space_hunter.update = function (unit, target, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10, slot11, slot12
		if not unit or not space_hunter.matches(target) or not isAlive(target) then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = math.max(0.1, tonumber(target.spaceHunterGravityArrowCd) or cooldown)
		target._spaceHunterGravityClock = tonumber(target._spaceHunterGravityClock) or 0
		target._spaceHunterGravityNext = tonumber(target._spaceHunterGravityNext) or math.max(0.1, tonumber(target.spaceHunterGravityArrowFirstDelay) or firstDelay)

		if slot5 then
			target._spaceHunterGravityClock = target._spaceHunterGravityClock + slot6
		end

		if not target._spaceHunterGravityCast then
			target._bossSkillBusy = nil
			target._bossSkillManualAnim = nil

			if slot5 and target._spaceHunterGravityNext <= target._spaceHunterGravityClock then
				slot9 = space_hunter.findTarget(unit, target, unit.allies)

				if slot9 then
					beginGravityCast(target, slot9, slot7)

					return true
				end
			end

			return false
		end

		target._bossSkillBusy = true
		target._bossSkillManualAnim = true

		clearTargetAndPending(target)

		if not slot5 then
			return true
		end

		slot8 = target._spaceHunterGravityCast
		slot9 = math.max(0.01, tonumber(target.spaceHunterGravityArrowFrameDur) or frameDuration)
		slot8.t = (tonumber(slot8.t) or 0) + slot6
		slot10 = math.max(1, math.min(castFinalFrame, math.floor(tonumber(target.spaceHunterGravityArrowReleaseFrame) or releaseFrame)))
		slot11 = math.min(castFinalFrame, 1 + math.floor(slot8.t / slot9 + 1e-06))

		if not slot8.fired and slot10 <= slot11 then
			slot11 = slot10
		end

		setCastAnim(target, slot11)

		if slot11 == slot10 and not slot8.fired then
			slot12 = space_hunter.findTarget(unit, target, unit.allies)

			if slot12 then
				target.facing = (tonumber(slot12.x) or 0) >= (tonumber(target.x) or 0) and 1 or -1

				projectiles.spawn(unit, target, slot12)
			end

			slot8.fired = true
		end

		if slot8.t >= slot9 * castFinalFrame then
			clearGravityCast(target)
		end

		return true
	end
	space_hunter.onProjectileHit = function (slot0, slot1, slot2)
local slot3
		if not slot1 or not slot1.spaceHunterGravityArrow or not slot2 or not isAlive(slot2) then
			return false
		end

		if require("src.game.combat").wooden_watchtower.mounted(slot2) then
			return false
		end

		if slot0 and require("src.game.unit_abilities").dimensional_duel.separated(nil, slot0, slot2) then
			return false
		end

		slot3 = slot2._spaceHunterGravityRange

		if not slot3 then
			slot3 = {
				originalDistance = tonumber(slot2.distance)
			}
			slot2._spaceHunterGravityRange = slot3
		end

		slot3.owner = slot0
		slot3.t = math.max(0.1, tonumber(slot0 and slot0.spaceHunterGravityArrowRangeDur) or rangeDuration)
		slot3.range = math.max(1, tonumber(slot0 and slot0.spaceHunterGravityArrowReducedRange) or reducedRange)
		slot3.dur = slot3.t
		slot3.hitT = impactFlashDuration
		slot3.arrowVY = tonumber(slot1.vy)
		slot3.arrowVX = tonumber(slot1.vx)
		slot2.distance = slot3.range

		require("src.game.combat").spitecap.onDebuff(slot2, nil, "_spaceHunterGravityRange")

		return true
	end
	space_hunter.updateWorld = function (unit, slot1)
local slot2, slot3, slot5, slot6, slot7, slot8
		if not unit then
			return
		end

		slot2 = math.max(0, tonumber(slot1) or 0)
		slot3 = ipairs
		slot5 = unit.allies or {}

		for slot6, slot7 in slot3(slot5) do
			slot8 = slot7._spaceHunterGravityRange

			if slot8 then
				if not isAlive(slot7) or (tonumber(slot8.t) or 0) <= 0 then
					if isAlive(slot7) and slot8.originalDistance ~= nil then
						slot7.distance = slot8.originalDistance
					end

					slot7._spaceHunterGravityRange = nil
				else
					slot8.t = math.max(0, (tonumber(slot8.t) or 0) - slot2)

					if (tonumber(slot8.hitT) or 0) > 0 then
						slot8.hitT = math.max(0, (tonumber(slot8.hitT) or 0) - slot2)
					end

					if slot8.t <= 0 then
						if slot8.originalDistance ~= nil then
							slot7.distance = slot8.originalDistance
						end

						slot7._spaceHunterGravityRange = nil
					else
						slot7.distance = math.max(1, tonumber(slot8.range) or reducedRange)
					end
				end
			end
		end
	end
	space_hunter.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		slot0._spaceHunterGravityCast = nil
		slot0._bossSkillBusy = nil
		slot0._bossSkillManualAnim = nil
	end
	space_hunter.constants = {
		FIRST_DELAY = 4,
		COOLDOWN = 7,
		RANGE_DURATION = 3,
		REDUCED_RANGE = 55,
		FRAME_DURATION = 0.12,
		RELEASE_FRAME = 6,
		IMPACT_FLASH_DURATION = 0.34,
		CAST_ANIMATION = "attack2",
		CAST_FINAL_FRAME = 17
	}
end

do
	local applyBashImpact, bashCastDuration, bashFrameCount, bashLandingX, bashLeapDuration, battleMinX, beginBashCast, castAnimation, castFinalFrame, clearBashCast, clearPendingStates, cooldown, damageMul, ellipseDistance, emberTail, findBashTarget, firstDelay, flightDuration, flightHeight, frameDuration, impactFrame, isAlive, setAnim, setBurnVisual, smoothstep, updateBurnVisual, windupAnimation, windupBack, windupDuration
	firstDelay = 7
	cooldown = 7
	windupDuration = 0.44
	windupBack = 14
	windupAnimation = "walk"
	frameDuration = 0.13
	impactFrame = 4
	castAnimation = "attack2"
	castFinalFrame = 8
	flightDuration = 1.15
	flightHeight = 26
	damageMul = 1
	emberTail = 0.55
	bashFrameCount = 6
	bashLeapDuration = 0.45
	bashCastDuration = 0.52
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and not unit._venomMawSwallowed and not unit.isUndyingSoul and (tonumber(unit.hp) == nil or (tonumber(unit.hp) or 0) > 0)
	end
	clearPendingStates = function(unit)
		unit.target = nil
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._meleeLoop = nil
		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._pendingJesterPrankHit = nil
	end
	setAnim = function(unit, slot1, slot2)
		if not unit or not unit.anim then
			return
		end

		unit.anim.name = slot1
		unit.anim.frame = math.max(1, math.floor(tonumber(slot2) or 1))
		unit.anim.t = 0
		unit.anim.reverse = nil
		unit.anim._desynced = true
	end
	smoothstep = function(slot0)
		slot0 = math.max(0, math.min(1, tonumber(slot0) or 0))

		return slot0 * slot0 * (3 - 2 * slot0)
	end
	setBurnVisual = function(slot0, slot1, slot2)
		local slot3 = slot0._spaceKnightBurn

		if not slot3 then
			slot3 = {
				u = 0,
				flash = 0,
				tail = 0,
				dir = slot2 or -1
			}
		slot0._spaceKnightBurn = slot3
		end

		slot3.u = math.max(0, math.min(1, tonumber(slot1) or 0))
		slot3.dir = slot2 or slot3.dir
		slot3.tail = 0

		return slot3
	end
	updateBurnVisual = function(slot0, slot1, slot2)
		local slot3 = slot0._spaceKnightBurn

		if not slot3 then
			return
		end

		slot3.flash = math.max(0, (tonumber(slot3.flash) or 0) - slot1 / 0.2)

		if slot2 then
			return
		end

		slot3.tail = (tonumber(slot3.tail) or 0) + slot1
		slot3.u = (tonumber(slot3.u) or 0) * math.max(0, 1 - slot1 / emberTail)

		if emberTail <= slot3.tail or slot3.u <= 0.01 then
			slot0._spaceKnightBurn = nil
		end
	end
	ellipseDistance = function(slot0, target, slot2)
		local slot4, slot5
		slot4 = (tonumber(slot2.x) or 0) - (tonumber(target.x) or 0)
		slot5 = ((tonumber(slot2.y) or 0) - (tonumber(target.y) or 0)) / math.max(0.1, math.min(1, tonumber(slot0 and slot0.ui and slot0.ui.battle and slot0.ui.battle.rangeEllipseYScale) or 0.5))

		return math.sqrt(slot4 * slot4 + slot5 * slot5)
	end
	findBashTarget = function(slot0, slot1)
		local slot2 = slot1.target
		if not isAlive(slot1.target) or slot2.side ~= "ally" then
			return nil
		end

		if slot2._marshDriveAir then
			return nil
		end

		if require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot1, slot2) then
			return nil
		end

		if ellipseDistance(slot0, slot1, slot2) > math.max(1, tonumber(slot1.distance) or 55) * 1.15 then
			return nil
		end

		return slot2
	end
	battleMinX = function(slot0, target)
		local slot2 = tonumber(slot0 and slot0.allyBattleMinX)

		if slot2 then
			return slot2
		end

		local slot3 = slot0 and slot0.area

		if slot3 and tonumber(slot3.x) then
			return (tonumber(slot3.x) or 0) + 10
		end

		return tonumber(target and target.x) or 0
	end
	bashLandingX = function(unit, target, slot2)
		return (tonumber(target.x) or 0) - slot2 * math.max(8, (tonumber(unit.distance) or 55) * 0.45)
	end
	beginBashCast = function(unit, slot1, slot2)
		local slot3
		slot3 = (tonumber(slot1.x) or 0) - (tonumber(unit.x) or 0) >= 0 and 1 or -1
		unit._spaceKnightBashCast = {
			t = 0,
			impacted = false,
			phase = "windup",
			target = slot1,
			dir = slot3,
			targetFacing = slot3,
			retreatDir = -slot3,
			braceX = tonumber(unit.x) or 0
		}
		unit._spaceKnightBashNext = unit._spaceKnightBashClock + slot2
		unit._bossSkillBusy = true
		unit._bossSkillManualAnim = true
		unit.facing = slot3
		unit._spaceKnightWindupFacing = slot3

		clearPendingStates(unit)
		setAnim(unit, windupAnimation, bashFrameCount)
	end
	clearBashCast = function(slot0)
		slot0._spaceKnightBashCast = nil
		slot0._spaceKnightWindupFacing = nil
		slot0._bossSkillBusy = nil
		slot0._bossSkillManualAnim = nil

		if isAlive(slot0) then
			setAnim(slot0, "idle", 1)
		end
	end
	applyBashImpact = function(slot0, slot1, slot2, slot3)
		local slot6, slot7, slot8, slot9, slot10
		local slot4 = slot2.target
		setBurnVisual(slot1, 1, slot2.dir).flash = 1

		if not isAlive(slot2.target) then
			return false
		end

		if require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot1, slot4) then
			return false
		end

		slot6 = tonumber(slot4.x) or 0
		slot7 = tonumber(slot4.y) or 0
		slot8 = battleMinX(slot0, slot4)
		slot9 = math.max(0.05, tonumber(slot1.spaceKnightBashFlightDur) or flightDuration)
		slot10 = math.max(0, tonumber(slot1.spaceKnightBashFlightHeight) or flightHeight)

		local slot11 = rawget(_G, "__slotBeginMarshDriveAirborne")

		if type(slot11) == "function" then
			slot11(slot4, slot9, slot10, slot8, slot7)

			slot4._spaceKnightLaunch = {
				startX = slot6,
				owner = slot1
			}
		else
			slot4.x = slot8
			slot4._spaceKnightLaunch = nil
		end

		local slot12 = math.max(0, tonumber(slot1.spaceKnightBashDmgMul) or damageMul)

		if slot12 > 0 and type(slot3) == "function" then
			slot3(slot4, math.max(0, (tonumber(slot1.dmg) or 0) * slot12), slot1, {
				skillBig = true
			})
		end

		slot4.hitShake = {
			amp = 6,
			t = 0,
			dur = 0.35
		}
		slot4.hitFlash = {
			dur = 0.25,
			t = 0
		}
		slot1.hitShake = {
			amp = 3,
			t = 0,
			dur = 0.12
		}
		slot1._spaceKnightBashImpact = {
			t = 0,
			dur = bashCastDuration,
			x = slot6,
			y = slot7,
			dir = slot2.dir
		}

		return true
	end

	space_knight = {}
	space_knight.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Space Knight" or slot1 == "우주 기사" or slot1 == "우주 기사 (Space Knight)" or slot2 == "Space Knight" or slot2 == "우주 기사" or slot2 == "우주 기사 (Space Knight)"
	end
	space_knight.update = function (slot0, slot1, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16
		if not slot0 or not space_knight.matches(slot1) or not isAlive(slot1) then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = math.max(0.1, tonumber(slot1.spaceKnightBashCd) or cooldown)
		slot1._spaceKnightBashClock = tonumber(slot1._spaceKnightBashClock) or 0
		slot1._spaceKnightBashNext = tonumber(slot1._spaceKnightBashNext) or math.max(0.1, tonumber(slot1.spaceKnightBashFirstDelay) or firstDelay)

		if slot5 then
			slot1._spaceKnightBashClock = slot1._spaceKnightBashClock + slot6
		end

		slot8 = slot1._spaceKnightBashImpact

		if slot8 then
			slot8.t = (tonumber(slot8.t) or 0) + slot6

			if (tonumber(slot8.dur) or bashCastDuration) <= slot8.t then
				slot1._spaceKnightBashImpact = nil
			end
		end

		slot9 = slot1._spaceKnightBashCast

		updateBurnVisual(slot1, slot6, slot9 ~= nil)

		if slot9 then
			slot1._bossSkillBusy = true
			slot1._bossSkillManualAnim = true

			clearPendingStates(slot1)

			if not slot5 then
				return true
			end

			slot9.t = (tonumber(slot9.t) or 0) + slot6

			if slot9.phase == "windup" then
				slot10 = slot9.targetFacing or slot9.dir
				slot1.facing = slot10
				slot1._spaceKnightWindupFacing = slot10
				slot11 = math.max(0.05, tonumber(slot1.spaceKnightBashWindupDur) or windupDuration)
				slot13 = math.min(1, slot9.t / slot11)
				slot1.x = slot9.braceX + (slot9.retreatDir or -slot9.dir) * math.max(0, tonumber(slot1.spaceKnightBashWindupBack) or windupBack) * smoothstep(slot13)

				setAnim(slot1, windupAnimation, math.max(1, bashFrameCount - math.floor(slot13 * (bashFrameCount - 1) + 1e-06)))
				setBurnVisual(slot1, 0.2 * slot13 * slot13, slot9.dir)

				if slot11 <= slot9.t then
					slot9.phase = "charge"
					slot9.t = 0
					slot9.chargeX = tonumber(slot1.x) or 0
					slot1._spaceKnightWindupFacing = nil
					slot1.facing = slot9.dir

					setAnim(slot1, castAnimation, 1)
				end

				return true
			end

			slot1._spaceKnightWindupFacing = nil
			slot1.facing = slot9.dir
			slot11 = math.max(1, math.min(castFinalFrame, math.floor(tonumber(slot1.spaceKnightBashImpactFrame) or impactFrame)))
			slot12 = math.min(castFinalFrame, 1 + math.floor(slot9.t / math.max(0.01, tonumber(slot1.spaceKnightBashFrameDur) or frameDuration) + 1e-06))

			if not slot9.impacted and slot11 < slot12 then
				slot12 = slot11
			end

			setAnim(slot1, castAnimation, slot12)

			if not not slot9.impacted then
				setBurnVisual(slot1, math.max(0, 1 - (slot9.t - (tonumber(slot9.impactT) or slot9.t)) / bashLeapDuration), slot9.dir)
			else
				slot14 = math.max(0, math.min(1, slot9.t / math.max(0.01, slot10 * (slot11 - 1))))^1.5

				if isAlive(slot9.target) then
					slot15 = slot9.target
					slot16 = tonumber(slot9.chargeX) or tonumber(slot1.x) or 0
					slot1.x = slot16 + (bashLandingX(slot1, slot15, slot9.dir) - slot16) * slot14
				end

				setBurnVisual(slot1, 0.2 + 0.8 * slot14^1.3, slot9.dir)

				if slot11 <= slot12 then
					slot9.impacted = true
					slot9.impactT = slot9.t

					applyBashImpact(slot0, slot1, slot9, slot3)
				end
			end

			if slot9.t >= slot10 * castFinalFrame then
				clearBashCast(slot1)
			end

			return true
		end

		slot1._spaceKnightWindupFacing = nil
		slot1._bossSkillBusy = nil
		slot1._bossSkillManualAnim = nil

		if not slot5 then
			return false
		end

		if slot1._spaceKnightBashClock < slot1._spaceKnightBashNext then
			return false
		end

		if not findBashTarget(slot0, slot1) then
			return false
		end

		beginBashCast(slot1, slot10, slot7)

		return true
	end
	space_knight.updateWorld = function (unit, slot1)
local slot2, slot4, slot5, slot6, slot7, slot8, slot9
		if not unit then
			return
		end

		slot2 = ipairs
		slot4 = unit.allies or {}

		for slot5, slot6 in slot2(slot4) do
			slot7 = slot6 and slot6._spaceKnightLaunch

			if slot7 then
				slot8 = slot6._marshDriveAir

				if not slot8 then
					slot6._spaceKnightLaunch = nil
				elseif slot8.landed == true then
					if isAlive(slot6) then
						slot9 = rawget(_G, "__slotSpawnBossLandingDust")

						if type(slot9) == "function" then
							slot9(unit, slot6, slot7.startX)
						end
					end

					slot6._spaceKnightLaunch = nil
				end
			end
		end
	end
	space_knight.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		slot0._spaceKnightBashCast = nil
		slot0._spaceKnightWindupFacing = nil
		slot0._spaceKnightBashImpact = nil
		slot0._spaceKnightBurn = nil
		slot0._bossSkillBusy = nil
		slot0._bossSkillManualAnim = nil
	end
	space_knight.drawAbove = function (unit)
local slot1, slot2, slot3, slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18, slot19, slot20, slot21, slot22, slot23, slot24, slot25, slot26, slot27
		slot1 = require("src.ui.effects").space_knight

		if slot1.hides() then
			return slot1.drawAbove(unit, space_knight.matches)
		end

		if not unit or not love or not love.graphics then
			return
		end

		slot2 = false
		slot3 = ipairs
		slot5 = unit.enemies or {}

		for slot6, slot7 in slot3(slot5) do
			if space_knight.matches(slot7) and slot7._spaceKnightBashImpact then
				slot2 = true

				break
			end
		end

		if not slot2 then
			return
		end

		love.graphics.push("all")
		love.graphics.setBlendMode("add", "alphamultiply")

		slot3 = ipairs
		slot5 = unit.enemies or {}

		for slot6, slot7 in slot3(slot5) do
			slot8 = slot7._spaceKnightBashImpact

			if space_knight.matches(slot7) and slot8 then
				slot10 = math.max(0, math.min(1, (tonumber(slot8.t) or 0) / math.max(0.01, tonumber(slot8.dur) or bashCastDuration)))
				slot11 = math.floor(tonumber(slot8.x) or 0)
				slot12 = math.floor(tonumber(slot8.y) or 0)
				slot13 = (tonumber(slot8.dir) or -1) >= 0 and 1 or -1
				slot14 = (1 - slot10) * (1 - slot10)
				slot15 = slot12 - 10

				if slot10 < 0.4 then
					slot16 = slot10 / 0.4
					slot17 = (1 - slot16) * (1 - slot16)
					slot18 = math.floor(18 + slot16 * 32)
					slot19 = math.floor(12 + slot16 * 22)

					love.graphics.setColor(1, 1, 1, slot17 * 0.98)
					love.graphics.rectangle("fill", slot11 - 4, slot15 - 4, 9, 9)
					love.graphics.setColor(1, 0.95, 0.6, slot17 * 0.95)
					love.graphics.rectangle("fill", slot11 - slot18, slot15 - 1, slot18 * 2 + 1, 3)
					love.graphics.rectangle("fill", slot11 - 1, slot15 - slot18, 3, slot18 * 2 + 1)
					love.graphics.setColor(1, 1, 1, slot17)
					love.graphics.rectangle("fill", slot11 - math.floor(slot18 * 0.6), slot15, math.floor(slot18 * 0.6) * 2 + 1, 1)
					love.graphics.rectangle("fill", slot11, slot15 - math.floor(slot18 * 0.6), 1, math.floor(slot18 * 0.6) * 2 + 1)

					slot23 = 0.85

					love.graphics.setColor(0.35, slot23, 1, slot17 * 0.9)

					for slot23 = -slot19, slot19, 2 do
						love.graphics.rectangle("fill", slot11 + slot23, slot15 + slot23, 2, 2)
						love.graphics.rectangle("fill", slot11 + slot23, slot15 - slot23, 2, 2)
					end
				end

				for slot19 = 1, 18 do
					slot20 = math.sin(slot19 * 37.19 + 17.23) * 43758.5453
					slot20 = slot20 - math.floor(slot20)
					slot21 = math.cos(slot19 * 53.83 + 29.41) * 31415.9265
					slot22 = slot19 / 18 * 6.283 + slot20 * 0.4 - 0.2
					slot23 = 55 + (slot21 - math.floor(slot21)) * 110
					slot24 = slot11 + math.cos(slot22) * slot23 * slot10 + slot13 * 20 * slot10
					slot25 = slot15 + math.sin(slot22) * slot23 * slot10 * 0.7 + 26 * slot10 * slot10
					slot26 = slot14 * (0.8 + 0.2 * slot20)
					slot27 = slot19 % 3 == 0 and 3 or 2

					if slot19 % 2 ~= 0 then
						love.graphics.setColor(0.3, 0.85, 1, slot26 * 0.95)
					else
						love.graphics.setColor(1, 0.92, 0.4, slot26 * 0.95)
					end

					love.graphics.rectangle("fill", math.floor(slot24), math.floor(slot25), slot27, slot27)
					love.graphics.setColor(1, 1, 1, slot26)
					love.graphics.rectangle("fill", math.floor(slot24), math.floor(slot25), 1, 1)
				end

				if slot10 < 0.65 then
					slot16 = slot10 / 0.65
					slot17 = (1 - slot16) * (1 - slot16)
					slot18 = math.floor(10 + slot16 * 42)

					love.graphics.setColor(0.35, 0.85, 1, slot17 * 0.75)
					love.graphics.rectangle("fill", slot11 - slot18, slot12 - 1, slot18 * 2 + 1, 3)
					love.graphics.setColor(1, 1, 1, slot17 * 0.95)
					love.graphics.rectangle("fill", slot11 - math.floor(slot18 * 0.5), slot12, math.floor(slot18 * 0.5) * 2 + 1, 1)
				end
			end
		end

		love.graphics.pop()
	end
	space_knight.constants = {
		FIRST_DELAY = 7,
		COOLDOWN = 7,
		WINDUP_DURATION = 0.44,
		WINDUP_BACK = 14,
		FRAME_DURATION = 0.13,
		IMPACT_FRAME = 4,
		FLIGHT_DURATION = 1.15,
		FLIGHT_HEIGHT = 26,
		DAMAGE_MUL = 1,
		EMBER_TAIL = 0.55,
		CAST_ANIMATION = "attack2",
		CAST_FINAL_FRAME = 8,
		WINDUP_ANIMATION = "walk"
	}
end

do
	local beginGravityJump, clampNumber, clearTargetAndPending, combat, easeInOut, finishGravityJump, frameDuration, gravityJumpDuration, isAlive, jumpAnimation, jumpFrames, jumpHeight, setCastAnim
	frameDuration = 0.35
	jumpHeight = 18
	jumpAnimation = "jump"
	jumpFrames = 3
	combat = require("src.game.combat").stage6_rift
	gravityJumpDuration = 0.9
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and not unit._venomMawSwallowed and not unit.isUndyingSoul and (tonumber(unit.hp) == nil or (tonumber(unit.hp) or 0) > 0)
	end
	clearTargetAndPending = function(unit)
		unit.target = nil
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._meleeLoop = nil
		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._pendingJesterPrankHit = nil
	end
	setCastAnim = function(unit, slot1)
		if not unit or not unit.anim then
			return
		end

		unit.anim.name = jumpAnimation
		unit.anim.frame = math.max(1, math.min(jumpFrames, math.floor(tonumber(slot1) or 1)))
		unit.anim.t = 0
		unit.anim.reverse = nil
		unit.anim._desynced = true
	end
	clampNumber = function(slot0, slot1, slot2)
		return math.max(slot1, math.min(slot2, tonumber(slot0) or slot1))
	end
	easeInOut = function(slot0)
		local slot1
		if clampNumber(slot0, 0, 1) < 0.5 then
			slot1 = slot0 * 2

			return 0.5 * (1 - (1 - slot1) * (1 - slot1))
		end

		slot1 = (slot0 - 0.5) * 2

		return 0.5 + 0.5 * slot1 * slot1
	end
	beginGravityJump = function(slot0, target, slot2)
		local slot3, slot4, slot5
		slot3, slot4, slot5 = space_cavalry.oppositeLanePosition(slot0, target)

		if slot5 == nil or slot5 == slot2 then
			return false
		end

		target._spaceCavalryGravityJump = {
			t = 0,
			startX = tonumber(target.x) or 0,
			startY = tonumber(target.y) or 0,
			endX = slot3,
			endY = slot4,
			fromLane = slot2,
			toLane = slot5,
			height = math.max(0, tonumber(target.spaceCavalryGravityJumpHeight) or jumpHeight)
		}
		target._bossSkillBusy = true
		target._bossSkillManualAnim = true

		clearTargetAndPending(target)
		setCastAnim(target, 1)

		return true
	end
	finishGravityJump = function(slot0, target)
		local slot2 = target._spaceCavalryGravityJump

		if target and slot2 then
			target.x = tonumber(slot2.endX) or target.x
			target.y = tonumber(slot2.endY) or target.y
			target._spaceCavalryLanded = {
				t = 0,
				x = target.x,
				y = target.y,
				fromX = slot2.startX,
				fromY = slot2.startY,
				height = slot2.height
			}

			if not slot2.dustSpawned then
				local slot3 = rawget(_G, "__slotSpawnBossLandingDust")

				if type(slot3) == "function" then
					slot3(slot0, target, slot2.startX)
				end

				slot2.dustSpawned = true
			end
		end

		target._spaceCavalryGravityJump = nil
		target._bossSkillBusy = nil
		target._bossSkillManualAnim = nil

		if isAlive(target) and target.anim then
			target.anim.name = "idle"
			target.anim.frame = 1
			target.anim.t = 0
			target.anim.reverse = nil
		end
	end

	space_cavalry = {}
	space_cavalry.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Space Cavalry" or slot1 == "우주 기병" or slot1 == "우주 기병 (Space Cavalry)" or slot2 == "Space Cavalry" or slot2 == "우주 기병" or slot2 == "우주 기병 (Space Cavalry)"
	end
	space_cavalry.oppositeLanePosition = function (slot0, target)
local slot2, slot3, slot4, slot5, slot6, slot9, slot10, slot11, slot12, slot13, slot14
		slot2 = tonumber(target and target.x) or 0
		slot3 = tonumber(target and target.y) or 0
		slot4 = combat.blockedRect(slot0)

		if not slot4 then
			return slot2, slot3, nil
		end

		slot5 = tonumber(slot0 and slot0.ui and slot0.ui.battle and slot0.ui.battle.allySize32) or 32
		slot6 = math.max(1, slot5 * 0.5)
		slot10 = slot0 and slot0.groundBotY
		slot9 = (tonumber(slot0 and slot0.groundTopY) or tonumber(slot0 and slot0.area and slot0.area.y) or 0) + slot6
		slot10 = (tonumber(slot4.y) or slot3) - slot6
		slot11 = (tonumber(slot4.y) or slot3) + (tonumber(slot4.h) or 0) + slot6
		slot12 = (tonumber(slot10) or (tonumber(slot0 and slot0.area and slot0.area.y) or 0) + (tonumber(slot0 and slot0.area and slot0.area.h) or 0)) - slot6

		slot13 = combat.entityLane(slot0, target, slot5)

		if slot13 == -1 then
			return slot2, slot11 + (slot12 - slot11) * clampNumber((slot10 - slot3) / math.max(0.001, slot10 - slot9), 0, 1), 1
		elseif slot13 == 1 then
			return slot2, slot10 - (slot10 - slot9) * clampNumber((slot3 - slot11) / math.max(0.001, slot12 - slot11), 0, 1), -1
		end

		slot14 = (tonumber(slot4.y) or slot3) + (tonumber(slot4.h) or 0) * 0.5

		return slot2, slot14 * 2 - slot3, slot3 <= slot14 and 1 or -1
	end
	space_cavalry.countLivingAlliesByLane = function (unit)
local slot1, slot2, slot4, slot5, slot6, slot7
		slot1 = {
			[-1.0] = 0,
			[1.0] = 0
		}
		slot2 = ipairs
		slot4 = unit and unit.allies or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6.side == "ally" and isAlive(slot6) then
				slot7 = combat.entityLane(unit, slot6)

				if slot7 == -1 or slot7 == 1 then
					slot1[slot7] = slot1[slot7] + 1
				end
			end
		end

		return slot1
	end
	space_cavalry.update = function (slot0, target, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10
		if not slot0 or not space_cavalry.matches(target) or not isAlive(target) then
			return false
		end

		if not target._spaceCavalryGravityJump then
			target._bossSkillBusy = nil
			target._bossSkillManualAnim = nil

			return false
		end

		target._bossSkillBusy = true
		target._bossSkillManualAnim = true

		clearTargetAndPending(target)

		slot6 = target._spaceCavalryGravityJump
		slot7 = math.max(0.02, tonumber(target.spaceCavalryGravityJumpFrameDur) or frameDuration)
		slot8 = slot7 * jumpFrames

		if slot5 then
			slot6.t = (tonumber(slot6.t) or 0) + math.max(0, tonumber(slot2) or 0)
		end

		slot9 = (tonumber(slot6.t) or 0) / slot8
		slot10 = easeInOut(math.min(1, slot9))
		target.x = slot6.startX + (slot6.endX - slot6.startX) * slot10
		target.y = slot6.startY + (slot6.endY - slot6.startY) * slot10

		setCastAnim(target, math.min(jumpFrames, 1 + math.floor((tonumber(slot6.t) or 0) / slot7 + 1e-06)))

		if slot9 >= 1 then
			finishGravityJump(slot0, target)
		end

		return true
	end
	space_cavalry.afterBasicAttackHit = function (slot0, slot1)
local slot2, slot3
		if not slot0 or not space_cavalry.matches(slot1) or not isAlive(slot1) or not not slot1._spaceCavalryGravityJumpChecked then
			return false
		end

		slot1._spaceCavalryGravityJumpChecked = true
		slot2 = combat.entityLane(slot0, slot1)

		if slot2 ~= -1 and slot2 ~= 1 then
			return false
		end

		slot3 = space_cavalry.countLivingAlliesByLane(slot0)

		if slot3[slot2] <= slot3[-slot2] then
			return false
		end

		return beginGravityJump(slot0, slot1, slot2)
	end
	space_cavalry.updateWorld = function (unit, slot1)
local slot2, slot4, slot5, slot6, slot7
		slot2 = ipairs
		slot4 = unit and unit.enemies or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6._spaceCavalryLanded then
				slot7 = slot6._spaceCavalryLanded
				slot7.t = (tonumber(slot7.t) or 0) + math.max(0, tonumber(slot1) or 0)

				if gravityJumpDuration <= slot7.t or not slot6.alive then
					slot6._spaceCavalryLanded = nil
				end
			end
		end
	end
	space_cavalry.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		slot0._spaceCavalryGravityJump = nil
		slot0._spaceCavalryLanded = nil
		slot0._bossSkillBusy = nil
		slot0._bossSkillManualAnim = nil
	end
	space_cavalry.constants = {
		FRAME_DURATION = 0.35,
		JUMP_HEIGHT = 18,
		JUMP_ANIMATION = "jump",
		JUMP_FRAMES = 3
	}
end

do
	local attachExchangeMotion, beginExchangeCast, canExchangeWith, castAnimation, castFinalFrame, clearExchangeCast, clearTargetAndPending, combat, cooldown, crossDuration, crossSway, exchangeDuration, finishExchange, firstDelay, frameDuration, isLivingAlly, liftDuration, liftHeight, lowerDuration, moveExchangeUnit, notSeparated, pickRandomEntry, placeAtRiftSafe, setCastAnim, smoothstep, triggerFrame
	firstDelay = 5
	cooldown = 8
	liftDuration = 0.45
	triggerFrame = 7
	firstDelay = 5
	cooldown = 8
	frameDuration = 0.11
	crossDuration = 0.9
	lowerDuration = 0.45
	liftHeight = 18
	crossSway = 6
	castAnimation = "attack2"
	castFinalFrame = 11
	combat = require("src.game.combat").stage6_rift
	exchangeDuration = 0.8
	isLivingAlly = function(unit)
		return unit and unit.side == "ally" and unit.alive and not unit.dying and not unit._venomMawSwallowed and not unit.isUndyingSoul and (tonumber(unit.hp) == nil or (tonumber(unit.hp) or 0) > 0)
	end
	clearTargetAndPending = function(unit)
		unit.target = nil
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._meleeLoop = nil
		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._pendingJesterPrankHit = nil
	end
	setCastAnim = function(unit, slot1)
		if not unit or not unit.anim then
			return
		end

		unit.anim.name = castAnimation
		unit.anim.frame = math.max(1, math.min(castFinalFrame, math.floor(tonumber(slot1) or 1)))
		unit.anim.t = 0
		unit.anim.reverse = nil
		unit.anim._desynced = true
	end
	pickRandomEntry = function(slot0)
		if not slot0 or #slot0 == 0 then
			return nil
		end

		return slot0[(love and love.math and love.math.random or math.random)(1, #slot0)]
	end
	notSeparated = function(slot0, slot1, slot2)
		local slot3 = require("src.game.unit_abilities").dimensional_duel

		return not slot3.of(slot1) and (not slot2 or not slot3.separated(slot0, slot2, slot1))
	end
	beginExchangeCast = function(slot0, slot1, slot2, slot3)
		slot0._spaceWizardExchangeCast = {
			t = 0,
			exchanged = false,
			upper = slot1,
			lower = slot2
		}
		slot0._spaceWizardExchangeNext = slot0._spaceWizardExchangeClock + slot3
		slot0._bossSkillBusy = true
		slot0._bossSkillManualAnim = true

		clearTargetAndPending(slot0)
		setCastAnim(slot0, 1)
	end
	canExchangeWith = function(slot0, slot1, slot2, slot3)
		return isLivingAlly(slot1) and not slot1._spaceWizardExchangeMotion and notSeparated(slot0, slot1, slot3) and combat.entityLane(slot0, slot1) == slot2
	end
	smoothstep = function(slot0)
		local slot1
		slot1 = math.max(0, math.min(1, tonumber(slot0) or 0))

		return slot1 * slot1 * (3 - 2 * slot1)
	end
	placeAtRiftSafe = function(unit)
		if not unit then
			return
		end

		if unit.baseX ~= nil then
			unit.baseX = unit.x
		end

		if unit.baseY ~= nil then
			unit.baseY = unit.y
		end

		unit._stage6RiftSafeY = unit.y
		unit._stage6RiftSafeX = unit.x
		unit._stage6RiftPlacementSafeX = unit.x
		unit._stage6RiftPlacementSafeY = unit.y
	end
	attachExchangeMotion = function(unit, slot1)
		if not unit or not slot1 then
			return
		end

		slot1.previousSuppressAttack = unit._suppressAttack
		unit._spaceWizardExchangeMotion = slot1
		unit.target = nil
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._casting = false
		unit._meleeLoop = false
		unit._kb = nil
		unit._posLerp = nil
		unit._suppressAttack = true
		unit._forceRetarget = true

		if unit.anim then
			unit.anim.name = "idle"
			unit.anim.frame = 1
			unit.anim.t = 0
			unit.anim.reverse = nil
		end
	end
	moveExchangeUnit = function(unit, slot1, slot2)
		local slot3
		if not unit then
			return
		end

		slot3 = unit._spaceWizardExchangeMotion

		if tonumber(slot1) then
			unit.x = slot1
		end

		if tonumber(slot2) then
			unit.y = slot2
		end

		unit._spaceWizardExchangeMotion = nil
		unit._suppressAttack = slot3 and slot3.previousSuppressAttack or nil
		unit._forceRetarget = true

		placeAtRiftSafe(unit)

		if isLivingAlly(unit) and unit.anim then
			unit.anim.name = "idle"
			unit.anim.frame = 1
			unit.anim.t = 0
			unit.anim.reverse = nil
		end
	end
	finishExchange = function(slot0, slot1, slot2, slot3)
local slot8
		if not slot1 or slot1.done then
			return
		end

		slot1.done = true

		moveExchangeUnit(slot1.upper, slot2 and slot1.lowerX or slot1.upperX, slot2 and slot1.lowerY or slot1.upperY)
		moveExchangeUnit(slot1.lower, slot2 and slot1.upperX or slot1.lowerX, slot2 and slot1.upperY or slot1.lowerY)

		if slot2 then
			if slot1.upper then
				slot1.upper._spaceWizardLanded = {
					t = 0,
					role = "upper",
					fromX = slot1.upperX,
					fromY = slot1.upperY,
					owner = slot1.owner
				}
			end

			if slot1.lower then
				slot1.lower._spaceWizardLanded = {
					t = 0,
					role = "lower",
					fromX = slot1.lowerX,
					fromY = slot1.lowerY,
					owner = slot1.owner
				}
			end
		end

		slot8 = rawget(_G, "__slotSpawnBossLandingDust")

		if slot3 and slot0 and type(slot8) == "function" then
			if isLivingAlly(slot1.upper) then
				slot8(slot0, slot1.upper, slot1.upperX)
			end

			if isLivingAlly(slot1.lower) then
				slot8(slot0, slot1.lower, slot1.lowerX)
			end
		end
	end
	clearExchangeCast = function(unit)
		unit._spaceWizardExchangeCast = nil
		unit._bossSkillBusy = nil
		unit._bossSkillManualAnim = nil

		if unit and unit.alive and not unit.dying and unit.anim then
			unit.anim.name = "idle"
			unit.anim.frame = 1
			unit.anim.t = 0
			unit.anim.reverse = nil
			unit.anim._desynced = true
		end
	end

	space_wizard = {}
	space_wizard.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Space Wizard" or slot1 == "우주 마법사" or slot1 == "우주 마법사 (Space Wizard)" or slot2 == "Space Wizard" or slot2 == "우주 마법사" or slot2 == "우주 마법사 (Space Wizard)"
	end
	space_wizard.pickTargets = function (unit, slot1)
local slot2, slot3, slot4, slot6, slot7, slot8, slot9
		slot2 = {}
		slot3 = {}
		slot4 = ipairs
		slot6 = unit and unit.allies or {}

		for slot7, slot8 in slot4(slot6) do
			if isLivingAlly(slot8) and not slot8._spaceWizardExchangeMotion and notSeparated(unit, slot8, slot1) then
				slot9 = combat.entityLane(unit, slot8)

				if slot9 == -1 then
					slot2[#slot2 + 1] = slot8
				elseif slot9 == 1 then
					slot3[#slot3 + 1] = slot8
				end
			end
		end

		if #slot2 == 0 or #slot3 == 0 then
			return nil, nil
		end

		return pickRandomEntry(slot2), pickRandomEntry(slot3)
	end
	space_wizard.exchangeTargets = function (slot0, target, slot2, slot3)
		if not canExchangeWith(slot0, target, -1, slot3) or not canExchangeWith(slot0, slot2, 1, slot3) then
			return nil
		end

		attachExchangeMotion(target, {
			exchangeRole = "upper",
			t = 0,
			phase = "lift",
			lift = 0
		})
		attachExchangeMotion(slot2, {
			exchangeRole = "lower",
			t = 0,
			phase = "lift",
			lift = 0
		})

		return {
			t = 0,
			owner = slot3,
			upper = target,
			lower = slot2,
			upperX = tonumber(target.x) or 0,
			upperY = tonumber(target.y) or 0,
			lowerX = tonumber(slot2.x) or 0,
			lowerY = tonumber(slot2.y) or 0,
			liftDuration = math.max(0.05, tonumber(slot3 and slot3.spaceWizardExchangeLiftDur) or liftDuration),
			crossDuration = math.max(0.05, tonumber(slot3 and slot3.spaceWizardExchangeCrossDur) or crossDuration),
			lowerDuration = math.max(0.05, tonumber(slot3 and slot3.spaceWizardExchangeLowerDur) or lowerDuration),
			height = math.max(0, tonumber(slot3 and slot3.spaceWizardExchangeLiftHeight) or liftHeight),
			sway = math.max(0, tonumber(slot3 and slot3.spaceWizardExchangeCrossSway) or crossSway)
		}
	end
	space_wizard.updateExchangeTargets = function (slot0, slot1, slot2)
local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13
		if not slot1 or slot1.done then
			return true
		end

		if not isLivingAlly(slot1.upper) or not isLivingAlly(slot1.lower) then
			finishExchange(slot0, slot1, false, false)

			return true
		end

		slot1.t = (tonumber(slot1.t) or 0) + math.max(0, tonumber(slot2) or 0)
		slot3 = slot1.liftDuration
		slot4 = slot1.crossDuration
		slot5 = slot1.lowerDuration
		slot6 = slot3
		slot7 = slot6 + slot4
		slot8 = slot3 + slot1.crossDuration + slot1.lowerDuration
		slot9 = slot1.upper._spaceWizardExchangeMotion
		slot10 = slot1.lower._spaceWizardExchangeMotion

		if not slot9 or not slot10 then
			finishExchange(slot0, slot1, false, false)

			return true
		end

		slot10.t = slot1.t
		slot9.t = slot1.t

		if slot1.t < slot6 then
			slot11 = smoothstep(slot1.t / slot3)
			slot10.phase = "lift"
			slot9.phase = "lift"
			slot10.lift = slot1.height * slot11
			slot9.lift = slot1.height * slot11
			slot1.upper.y = slot1.upperY
			slot1.upper.x = slot1.upperX
			slot1.lower.y = slot1.lowerY
			slot1.lower.x = slot1.lowerX
		elseif slot1.t < slot7 then
			slot11 = (slot1.t - slot6) / slot4
			slot12 = smoothstep(slot11)
			slot13 = math.sin(math.pi * math.max(0, math.min(1, slot11))) * slot1.sway
			slot10.phase = "cross"
			slot9.phase = "cross"
			slot9.lift = slot1.height + math.sin(math.pi * slot11) * 2
			slot10.lift = slot9.lift
			slot1.upper.x = slot1.upperX + (slot1.lowerX - slot1.upperX) * slot12 + slot13
			slot1.upper.y = slot1.upperY + (slot1.lowerY - slot1.upperY) * slot12
			slot1.lower.x = slot1.lowerX + (slot1.upperX - slot1.lowerX) * slot12 - slot13
			slot1.lower.y = slot1.lowerY + (slot1.upperY - slot1.lowerY) * slot12
		else
			slot11 = smoothstep((slot1.t - slot7) / slot5)
			slot10.phase = "lower"
			slot9.phase = "lower"
			slot10.lift = slot1.height * (1 - slot11)
			slot9.lift = slot1.height * (1 - slot11)
			slot1.upper.y = slot1.lowerY
			slot1.upper.x = slot1.lowerX
			slot1.lower.y = slot1.upperY
			slot1.lower.x = slot1.upperX
		end

		slot1.upper._posLerp = nil
		slot1.upper._kb = nil
		slot1.lower._posLerp = nil
		slot1.lower._kb = nil

		if slot8 <= slot1.t then
			finishExchange(slot0, slot1, true, true)

			return true
		end

		return false
	end
	space_wizard.update = function (slot0, target, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13
		if not slot0 or not space_wizard.matches(target) or not target.alive or not not target.dying then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = math.max(0.1, tonumber(target.spaceWizardExchangeCd) or cooldown)
		target._spaceWizardExchangeClock = tonumber(target._spaceWizardExchangeClock) or 0
		target._spaceWizardExchangeNext = tonumber(target._spaceWizardExchangeNext) or math.max(0.1, tonumber(target.spaceWizardExchangeFirstDelay) or firstDelay)

		if slot5 then
			target._spaceWizardExchangeClock = target._spaceWizardExchangeClock + slot6
		end

		if not target._spaceWizardExchangeCast then
			target._bossSkillBusy = nil
			target._bossSkillManualAnim = nil

			if slot5 and target._spaceWizardExchangeNext <= target._spaceWizardExchangeClock then
				slot9, slot10 = space_wizard.pickTargets(slot0, target)

				if slot9 and slot10 then
					beginExchangeCast(target, slot9, slot10, slot7)

					return true
				end
			end

			return false
		end

		target._bossSkillBusy = true
		target._bossSkillManualAnim = true

		clearTargetAndPending(target)

		if not slot5 then
			return true
		end

		slot8 = target._spaceWizardExchangeCast
		slot8.t = (tonumber(slot8.t) or 0) + slot6
		slot10 = math.max(1, math.min(castFinalFrame, math.floor(tonumber(target.spaceWizardExchangeTriggerFrame) or triggerFrame)))
		slot11 = math.min(castFinalFrame, 1 + math.floor(slot8.t / math.max(0.01, tonumber(target.spaceWizardExchangeFrameDur) or frameDuration) + 1e-06))

		if not slot8.exchanged and slot10 <= slot11 then
			slot11 = slot10
		end

		setCastAnim(target, slot11)

		if slot11 == slot10 and not slot8.exchanged then
			slot13 = slot8.lower

			if not canExchangeWith(slot0, slot8.upper, -1, target) or not canExchangeWith(slot0, slot13, 1, target) then
				slot12, slot13 = space_wizard.pickTargets(slot0, target)
			end

			if slot12 and slot13 then
				slot8.exchange = space_wizard.exchangeTargets(slot0, slot12, slot13, target)
			end

			slot8.exchanged = true
			slot8.motionDone = slot8.exchange == nil
		end

		if slot8.exchange then
			slot8.motionDone = space_wizard.updateExchangeTargets(slot0, slot8.exchange, slot6)

			if slot8.motionDone then
				slot8.exchange = nil
			end
		end

		if slot8.t >= slot9 * castFinalFrame and slot8.motionDone ~= false then
			clearExchangeCast(target)
		end

		return true
	end
	space_wizard.updateWorld = function (unit, slot1)
local slot2, slot4, slot5, slot6, slot7
		slot2 = ipairs
		slot4 = unit and unit.allies or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6._spaceWizardLanded then
				slot7 = slot6._spaceWizardLanded
				slot7.t = (tonumber(slot7.t) or 0) + math.max(0, tonumber(slot1) or 0)

				if exchangeDuration <= slot7.t or not slot6.alive then
					slot6._spaceWizardLanded = nil
				end
			end
		end
	end
	space_wizard.drawAbove = function (unit)
		local effects = require("src.ui.effects").space_wizard

		if effects.hides() then
			return effects.drawAbove(unit, space_wizard.matches)
		end
	end
	space_wizard.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		local cast = slot0._spaceWizardExchangeCast

		if cast and cast.exchange then
			finishExchange(nil, cast.exchange, false, false)
		end

		slot0._spaceWizardExchangeCast = nil
		slot0._bossSkillBusy = nil
		slot0._bossSkillManualAnim = nil
	end
	space_wizard.constants = {
		FIRST_DELAY = 5,
		COOLDOWN = 8,
		FRAME_DURATION = 0.11,
		TRIGGER_FRAME = 7,
		LIFT_DURATION = 0.45,
		CROSS_DURATION = 0.9,
		LOWER_DURATION = 0.45,
		LIFT_HEIGHT = 18,
		CROSS_SWAY = 6,
		CAST_ANIMATION = "attack2",
		CAST_FINAL_FRAME = 11
	}
end

do
	local addDeflectVfx, addVfxAt, atan2Compat, attack3FrameCount, beginFlurry, canBeDeflectTarget, clearFlurryState, clearTargetAndPending, combat, cooldown, duration, findDeflectCandidate, findPendingShooter, firstDelay, flurryEndFrame, flurryLoopStartFrame, flurryStartFrame, frameDuration, isAlive, isBasicAttackEvent, pendingHitFields, reflectDamageFrac, setAttack3Anim, unitCenter
	firstDelay = 4
	cooldown = 8
	duration = 2
	frameDuration = 0.08
	reflectDamageFrac = 0.4
	combat = require("src.game.combat").stage6_rift
	flurryStartFrame = 2 -- [?] block-local names in this group (flurry*/attack3FrameCount) are reconstructed from usage; all values are exact from bytecode
	flurryEndFrame = 5
	flurryLoopStartFrame = 6
	attack3FrameCount = 10
	pendingHitFields = {
		"_pendingCavalryHit",
		"_pendingDuelistHit",
		"_pendingWarriorHit",
		"_pendingSpearHit",
		"_pendingBoarHit",
		"_pendingPantherHit",
		"_pendingColossusHit",
		"_pendingHowlHit",
		"_pendingBerserkHit",
		"_pendingOrcHit",
		"_pendingGoblinHit",
		"_pendingJesterPrankHit",
		"_pendingFirebreatherHit"
	}
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and not unit._venomMawSwallowed and not unit.isUndyingSoul and (tonumber(unit.hp) == nil or (tonumber(unit.hp) or 0) > 0)
	end
	setAttack3Anim = function(unit, slot1)
		if not unit or not unit.anim then
			return
		end

		unit.anim.name = "attack3"
		unit.anim.frame = math.max(1, math.min(attack3FrameCount, math.floor(tonumber(slot1) or 1)))
		unit.anim.t = 0
		unit.anim.reverse = nil
		unit.anim._desynced = true
	end
	clearTargetAndPending = function(unit)
		if not unit then
			return
		end

		unit.shotPending = false
		unit.pendingTarget = nil
		unit.target = nil
		unit._meleeLoop = false
		unit._pendingOrcHit = nil
		unit._pendingGoblinHit = nil
		unit._pendingJesterPrankHit = nil
		unit._pendingHowlHit = nil
	end
	atan2Compat = function(slot0, slot1)
		local slot2
		if math.atan2 then
			return math.atan2(slot1, slot0)
		end

		if slot0 == 0 then
			return slot1 >= 0 and math.pi * 0.5 or -math.pi * 0.5
		end

		slot2 = math.atan(slot1 / slot0)

		if slot0 < 0 then
			slot2 = slot2 + math.pi
		end

		return slot2
	end
	unitCenter = function(unit)
		if unit and unit.colX and unit.colY and unit.colW and unit.colH then
			return unit.colX + unit.colW * 0.5, unit.colY + unit.colH * 0.5
		end

		return tonumber(unit and unit.x) or 0, tonumber(unit and unit.y) or 0
	end
	findDeflectCandidate = function(unit, slot1)
		local slot2, slot3, slot4, slot6, slot7, slot8
		slot2 = combat.entityLane(unit, slot1)

		if slot2 ~= -1 and slot2 ~= 1 then
			return nil
		end

		slot3 = {}
		slot4 = ipairs
		slot6 = unit and unit.allies or {}

		for slot7, slot8 in slot4(slot6) do
			if slot8.side == "ally" and isAlive(slot8) and combat.entityLane(unit, slot8) == -slot2 and not require("src.game.unit_abilities").dimensional_duel.separated(unit, slot1, slot8) then
				slot3[#slot3 + 1] = slot8
			end
		end

		if #slot3 == 0 then
			return nil
		end

		return slot3[(love and love.math and love.math.random or math.random)(1, #slot3)]
	end
	isBasicAttackEvent = function(unit, slot1)
		local slot2, slot4, slot5, slot6
		if type(unit) ~= "table" or unit.skillDamage == true or unit.battleSkillDamage == true or unit.basicAttack == false then
			return false
		end

		if unit.target == slot1 then
			return true
		end

		slot2 = ipairs
		slot4 = unit.targets or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6 == slot1 then
				return true
			end
		end

		return false
	end
	canBeDeflectTarget = function(unit, slot1)
		local slot2, slot3, slot6, slot7, slot9, slot11
		if not unit or not unit.alive or unit.side == "enemy" or unit.basicAttack ~= true then
			return false
		end

		if unit.targetOnly then
			return unit.targetOnly == slot1
		end

		slot2, slot3 = unitCenter(slot1)
		slot6 = tonumber(unit.vx) or 0
		slot7 = tonumber(unit.vy) or 0
		local slot4 = slot2 - (tonumber(unit.x) or 0)
		local slot5 = slot3 - (tonumber(unit.y) or 0)
		local slot8 = slot6 * slot6 + slot7 * slot7
		slot9 = slot4 * slot6 + slot5 * slot7

		if slot6 * slot6 + slot7 * slot7 <= 0.0001 or slot9 <= 0 then
			return false
		end

		slot11 = math.max(10, (tonumber(slot1.colW) or 20) * 0.5, (tonumber(slot1.colH) or 20) * 0.5)

		return math.max(0, slot4 * slot4 + slot5 * slot5 - slot9 * slot9 / slot8) <= slot11 * slot11
	end
	findPendingShooter = function(unit, slot1)
		local slot2, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13
		slot2 = ipairs
		slot4 = unit and unit.allies or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6.side == "ally" and isAlive(slot6) then
				if slot6.shotPending and slot6.pendingTarget == slot1 then
					return true
				end

				for slot10, slot11 in ipairs(pendingHitFields) do
					if isBasicAttackEvent(slot6[slot11], slot1) then
						return true
					end
				end

				if slot6.target == slot1 then
					slot7, slot8 = unitCenter(slot6)
					slot9, slot10 = unitCenter(slot1)
					slot11 = slot9 - slot7
					slot12 = slot10 - slot8
					slot13 = math.max(1, tonumber(slot6.distance) or 50) + 6

					if slot11 * slot11 + slot12 * slot12 <= slot13 * slot13 then
						return true
					end
				end
			end
		end

		slot2 = ipairs
		slot4 = unit and unit.projectiles or {}

		for slot5, slot6 in slot2(slot4) do
			if canBeDeflectTarget(slot6, slot1) then
				return true
			end
		end

		return false
	end
	addDeflectVfx = function(unit, target)
		if not unit then
			return
		end

		unit.vfx = unit.vfx or {}
		unit.vfx[#unit.vfx + 1] = {
			t = 0,
			dur = 0.26,
			isProjectile = true,
			kind = "crescent_deflect",
			x = tonumber(target.x) or 0,
			y = tonumber(target.y) or 0,
			ang = atan2Compat(tonumber(target.vx) or 1, tonumber(target.vy) or 0)
		}
	end
	addVfxAt = function(unit, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7
		if not unit then
			return
		end

		unit.vfx = unit.vfx or {}
		slot3, slot4 = unitCenter(slot1)
		slot5, slot6 = nil

		if not slot2 then
			slot6 = slot4
			slot5 = slot3 - 20
		else
			slot5, slot6 = unitCenter(slot2)
		end

		slot7 = atan2Compat(slot5 - slot3, slot6 - slot4)
		unit.vfx[#unit.vfx + 1] = {
			isMelee = true,
			t = 0,
			dur = 0.22,
			kind = "crescent_deflect",
			x = slot3 + math.cos(slot7) * 12,
			y = slot4 + math.sin(slot7) * 12,
			ang = slot7
		}
	end
	beginFlurry = function(slot0, slot1)
		clearTargetAndPending(slot0)

		slot0._crescentRaiderFlurryState = {
			t = 0,
			phase = "startup"
		}
		slot0._crescentRaiderFlurryNext = slot0._crescentRaiderFlurryClock + slot1
		slot0._crescentRaiderFlurryActive = nil
		slot0._bossSkillManualAnim = true
		slot0._bossSkillBusy = true

		setAttack3Anim(slot0, 1)
	end
	clearFlurryState = function(unit)
		unit._crescentRaiderFlurryState = nil
		unit._crescentRaiderFlurryActive = nil
		unit._bossSkillManualAnim = nil
		unit._bossSkillBusy = nil

		if isAlive(unit) and unit.anim then
			unit.anim.t = 0
			unit.anim.frame = 1
			unit.anim.name = "idle"
			unit.anim.reverse = nil
			unit.anim._desynced = true
		end
	end

	crescent_raider = {}
	crescent_raider.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Crescent Raider" or slot1 == "초승달 약탈자" or slot1 == "초승달 약탈자 (Crescent Raider)" or slot2 == "Crescent Raider" or slot2 == "초승달 약탈자" or slot2 == "초승달 약탈자 (Crescent Raider)"
	end
	crescent_raider.isActive = function (slot0)
		return crescent_raider.matches(slot0) and slot0._crescentRaiderFlurryActive == true
	end
	crescent_raider.update = function (slot0, slot1, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10, slot11
		if not slot0 or not crescent_raider.matches(slot1) or not isAlive(slot1) then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = math.max(0.1, tonumber(slot1.crescentRaiderFlurryCd) or cooldown)
		slot8 = math.max(0.1, tonumber(slot1.crescentRaiderFlurryDur) or duration)
		slot9 = math.max(0.02, tonumber(slot1.crescentRaiderFlurryFrameDur) or frameDuration)
		slot1._crescentRaiderFlurryClock = tonumber(slot1._crescentRaiderFlurryClock) or 0
		slot1._crescentRaiderFlurryNext = tonumber(slot1._crescentRaiderFlurryNext) or math.max(0.1, tonumber(slot1.crescentRaiderFlurryFirstDelay) or firstDelay)

		if slot5 then
			slot1._crescentRaiderFlurryClock = slot1._crescentRaiderFlurryClock + slot6
		end

		if not slot1._crescentRaiderFlurryState then
			slot1._crescentRaiderFlurryActive = nil
			slot1._bossSkillManualAnim = nil
			slot1._bossSkillBusy = nil

			if slot5 and slot1._crescentRaiderFlurryNext <= slot1._crescentRaiderFlurryClock then
				beginFlurry(slot1, slot7)

				return true
			end

			return false
		end

		slot1._bossSkillManualAnim = true
		slot1._bossSkillBusy = true

		clearTargetAndPending(slot1)

		if not slot5 then
			return true
		end

		slot10 = slot1._crescentRaiderFlurryState
		slot10.t = (tonumber(slot10.t) or 0) + slot6

		if slot10.phase == "startup" then
			setAttack3Anim(slot1, 1)

			if slot9 <= slot10.t then
				slot10.t = slot10.t - slot9
				slot10.phase = "spin"
				slot1._crescentRaiderFlurryActive = true
			end
		end

		if slot10.phase == "spin" then
			if slot8 > slot10.t then
				setAttack3Anim(slot1, flurryStartFrame + math.floor(slot10.t / slot9) % (flurryEndFrame - flurryStartFrame + 1))

				return true
			else
				slot10.t = slot10.t - slot8
				slot10.phase = "recovery"
				slot1._crescentRaiderFlurryActive = nil
			end
		end

		if slot10.phase == "recovery" then
			slot11 = attack3FrameCount - flurryLoopStartFrame + 1

			if slot10.t >= slot9 * slot11 then
				clearFlurryState(slot1)

				return false
			end

			setAttack3Anim(slot1, flurryLoopStartFrame + math.min(slot11 - 1, math.floor(slot10.t / slot9)))
		end

		return true
	end
	crescent_raider.blocksDamageToEnemy = function (slot0, slot1, slot2, slot3)
local slot4
		if not slot0 or not crescent_raider.isActive(slot1) then
			return false
		end

		slot4 = type(slot3) == "table" and slot3 or {}

		if slot4.battleSkillDamage == true or slot4.skillDamage == true or slot4.skillAttack == true or slot4.skillBig == true or slot4.forceSkillBig == true or slot4.basicAttack ~= true then
			return false
		end

		slot1.hitFlash = {
			t = 0,
			dur = 0.12,
			color = {
				0.2,
				0.88,
				1
			}
		}

		addVfxAt(slot0, slot1, slot2)

		return true
	end
	crescent_raider.tryDeflectProjectile = function (slot0, target, slot2)
local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12
		if not slot0 or not target or not target.alive or not crescent_raider.isActive(slot2) or target.side == "enemy" or target.basicAttack ~= true or target.battleSkillDamage == true or target.crescentRaiderDeflected or not not target.visualOnly then
			return false
		end

		addDeflectVfx(slot0, target)

		slot2.hitFlash = {
			t = 0,
			dur = 0.12,
			color = {
				0.38,
				0.82,
				1
			}
		}

		slot3 = findDeflectCandidate(slot0, slot2)

		if not slot3 then
			target.alive = false

			return true
		end

		slot4 = tonumber(target.vx) or 0
		slot5 = tonumber(target.vy) or 0
		slot6 = math.sqrt(slot4 * slot4 + slot5 * slot5)
		slot7 = math.max(200, math.min(360, slot6 > 1 and slot6 or 260))
		slot8, slot9 = unitCenter(slot3)
		slot10 = slot8 - (tonumber(target.x) or 0)
		slot11 = slot9 - (tonumber(target.y) or 0)
		slot12 = math.sqrt(slot10 * slot10 + slot11 * slot11)

		if slot12 <= 0.0001 then
			slot10 = slot6 > 1 and -slot4 / slot6 or -1
			slot11 = slot6 > 1 and -slot5 / slot6 or 0
		else
			slot11 = slot11 / slot12
			slot10 = slot10 / slot12
		end

		target.crescentRaiderDeflected = true
		target.crescentRaiderDeflectTarget = slot3
		target.owner = slot2
		target.side = "enemy"
		target.targetOnly = slot3
		target.dmg = math.max(1, math.floor((tonumber(target.dmg) or 0) * math.max(0, tonumber(slot2.crescentRaiderFlurryReflectFrac) or reflectDamageFrac) + 0.5))
		target.knockback = nil
		target.pierce = nil
		target.hitTargets = {}
		target.battleSkillDamage = nil
		target.basicAttack = nil
		target.maxTargets = 1
		target.basicAttackCounted = true
		target.isBrace = nil
		target.overdriveChop = nil
		target.bindingDur = nil
		target.shackleSlowFrac = nil
		target.deadlyBulletDamageTakenFrac = nil
		target.galeBowSlowFrac = nil
		target.dragonkinFlameMud = nil
		target.stingerPoison = nil
		target.gazerGaze = nil
		target.caveBasiliskPetrify = nil
		target.spaceHunterGravityArrow = nil
		target.eyeWarlockDarkOrb = nil
		target.bloodMoonSlash = nil
		target.targetsRef = nil
		target.phase = nil
		target.state = "flight"
		target.maxTravel = nil
		target.didDamage = false
		target.startY = target.y
		target.startX = target.x
		target.minHitTravel = 8
		target.life = math.max(tonumber(target.life) or 0, 2.5)
		target.x = (tonumber(target.x) or 0) + slot10 * 4
		target.y = (tonumber(target.y) or 0) + slot11 * 4
		target.vy = slot11 * slot7
		target.vx = slot10 * slot7
		target.dirY = slot11
		target.dirX = slot10
		target.rot = atan2Compat(slot10, slot11)

		return true
	end
	crescent_raider.updateDeflectedProjectile = function (slot0, slot1)
		if not slot0 or not slot1 or not slot1.crescentRaiderDeflected then
			return false
		end

		return isAlive(slot1.crescentRaiderDeflectTarget)
	end
	crescent_raider.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		slot0._crescentRaiderFlurryState = nil
		slot0._crescentRaiderFlurryActive = nil
		slot0._bossSkillManualAnim = nil
		slot0._bossSkillBusy = nil
	end
	crescent_raider.constants = {
		FIRST_DELAY = 4,
		COOLDOWN = 8,
		DURATION = 2,
		FRAME_DURATION = 0.08,
		REFLECT_DAMAGE_FRAC = 0.4
	}
end

do
	local attack2FrameCount, beginBarrierCast, clearBarrierProtection, clearBarrierState, clearTargetAndPending, combat, cooldown, createFrame, firstDelay, frameDuration, isAlive, isCrystalWall, makeWall, setAttack2Anim, shardDamageFrac, shardRange, shardVfxDuration, spawnShards, trackShards, unitCenter, wallDuration, wallHp, wallOffsetDefault, wallRiseDuration
	firstDelay = 8
	cooldown = 8
	frameDuration = 0.11
	createFrame = 4
	wallHp = 1100
	wallDuration = 6
	shardRange = 35
	shardDamageFrac = 0.6
	combat = require("src.game.combat").stage6_rift
	attack2FrameCount = 8
	wallOffsetDefault = 34
	wallRiseDuration = 0.48
	shardVfxDuration = 0.3
	isAlive = function(unit)
		return unit and unit.alive == true and unit.dying ~= true and (tonumber(unit.hp) or 0) > 0
	end
	isCrystalWall = function(slot0)
		return isAlive(slot0) and slot0.isCrystalGuardWall == true
	end
	unitCenter = function(unit)
		if unit and unit.colX and unit.colY and unit.colW and unit.colH then
			return unit.colX + unit.colW * 0.5, unit.colY + unit.colH * 0.5
		end

		return tonumber(unit and unit.x) or 0, tonumber(unit and unit.y) or 0
	end
	clearTargetAndPending = function(unit)
		unit.pendingTarget = nil
		unit.target = nil
		unit._meleeLoop = false
		unit.shotPending = false
		unit._pendingOrcHit = nil
		unit._pendingGoblinHit = nil
		unit._pendingJesterPrankHit = nil
		unit._pendingHowlHit = nil
	end
	setAttack2Anim = function(unit, slot1)
		unit.anim = unit.anim or {}
		unit.anim.name = "attack2"
		unit.anim.frame = math.max(1, math.min(attack2FrameCount, slot1))
		unit.anim.t = 0
		unit.anim.reverse = nil
		unit.anim._desynced = true
	end
	clearBarrierProtection = function(unit)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = unit and unit.enemies or {}

		for slot4, slot5 in slot1(slot3) do
			slot5._crystalGuardBarrierProtectedBy = nil
		end

		slot1 = ipairs
		slot3 = unit and unit.enemies or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.side == "enemy" and not slot5.isCrystalGuardWall and isAlive(slot5) then
				slot5._crystalGuardBarrierProtectedBy = combat.findProtectingCrystalWall(unit, slot5)
			end
		end
	end
	makeWall = function(unit, target)
		local slot2, slot3, slot4
		if not unit or not isAlive(target) then
			return nil
		end

		slot2 = (tonumber(target.facing) or -1) >= 0 and 1 or -1
		slot3 = math.max(1, math.floor(tonumber(target.crystalGuardWallHp) or wallHp))
		slot4 = {
			dying = false,
			speed = 0,
			hpbarShowT = 0,
			displayName = "수정 장벽",
			fixedPower = 0,
			dmg = 0,
			power = 0,
			isCrystalGuardWall = true,
			kind = "Crystal Wall",
			_bossSkillBusy = true,
			side = "enemy",
			coolTicks = 999999,
			_baseDmg = 0,
			distance = 0,
			_crystalGuardWallT = 0,
			_crystalGuardWallRiseT = 0,
			spawnRamp = 0.01,
			spawnT = 1,
			atkTicks = 999999,
			atkPeriod = 999999,
			sym = "C",
			alive = true,
			nameKo = "수정 장벽",
			hp = slot3,
			maxhp = slot3,
			facing = slot2,
			x = (tonumber(target.x) or 0) + slot2 * (tonumber(target.crystalGuardWallOffset) or wallOffsetDefault),
			y = tonumber(target.y) or 0,
			anim = {
				name = "idle",
				t = 0,
				frame = 1
			},
			_baseMaxHP = slot3,
			_crystalGuardOwner = target,
			_crystalGuardFrontDirection = slot2,
			_crystalGuardWallRiseDur = math.max(0.1, tonumber(target.crystalGuardWallRiseDur) or wallRiseDuration),
			_crystalGuardWallDur = math.max(0.1, tonumber(target.crystalGuardWallDuration) or wallDuration),
			_crystalGuardShardRange = math.max(1, tonumber(target.crystalGuardShardRange) or shardRange)
		}

		combat.resolveSpawn(unit, slot4)

		slot4._crystalGuardWallAnchorX = slot4.x
		slot4._crystalGuardWallAnchorY = slot4.y
		unit.enemies[#unit.enemies + 1] = slot4
		target._crystalGuardWall = slot4

		clearBarrierProtection(unit)

		return slot4
	end
	beginBarrierCast = function(slot0, slot1)
		clearTargetAndPending(slot0)

		slot0._crystalGuardBarrierState = {
			t = 0,
			phase = "startup",
			created = false
		}
		slot0._crystalGuardBarrierNext = slot0._crystalGuardBarrierClock + slot1
		slot0._bossSkillManualAnim = true
		slot0._bossSkillBusy = true

		setAttack2Anim(slot0, 1)
	end
	clearBarrierState = function(unit)
		unit._crystalGuardBarrierState = nil
		unit._crystalGuardBarrierHoldX = nil
		unit._crystalGuardBarrierHoldY = nil
		unit._bossSkillManualAnim = nil
		unit._bossSkillBusy = nil

		if isAlive(unit) and unit.anim then
			unit.anim.t = 0
			unit.anim.frame = 1
			unit.anim.name = "idle"
			unit.anim.reverse = nil
			unit.anim._desynced = true
		end
	end
	spawnShards = function(unit, target)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13, slot14, slot15, slot16
		slot2, slot3 = unitCenter(target)
		slot4 = math.max(1, tonumber(target._crystalGuardShardRange) or shardRange)
		slot5 = {}
		slot6 = target
		slot7 = require("src.game.unit_abilities").dimensional_duel
		slot8 = ipairs
		slot10 = unit and unit.allies or {}

		for slot11, slot12 in slot8(slot10) do
			if slot12.side == "ally" and isAlive(slot12) and not slot12._venomMawSwallowed and not slot7.separated(unit, slot6, slot12) then
				slot13, slot14 = unitCenter(slot12)
				slot15 = slot13 - slot2
				slot16 = (slot14 - slot3) / 0.5

				local slot17 = slot15 * slot15 + slot16 * slot16

				if slot17 <= slot4 * slot4 then
					slot5[#slot5 + 1] = {
						entity = slot12,
						distanceSq = slot17,
						x = slot13,
						y = slot14
					}
				end
			end
		end

		table.sort(slot5, function (unit, target)
			return unit.distanceSq < target.distanceSq
		end)

		while #slot5 > 2 do
			table.remove(slot5)
		end

		return slot5, slot2, slot3
	end
	trackShards = function(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot8, slot12, slot13
		slot2, slot3, slot4 = spawnShards(slot0, slot1)
		slot0._crystalGuardShards = slot0._crystalGuardShards or {}
		slot5 = slot1._crystalGuardOwner
		slot6 = slot5

		if not slot5 or require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot5, slot1) then
			slot6 = slot1
		end

		slot8 = math.max(1, math.floor((tonumber(slot5 and slot5.dmg) or 0) * math.max(0, tonumber(slot5 and slot5.crystalGuardShardDamageFrac) or shardDamageFrac) + 0.5))

		for slot12 = 1, 2 do
			slot13 = slot2[slot12]
			slot0._crystalGuardShards[#slot0._crystalGuardShards + 1] = {
				t = 0,
				dur = shardVfxDuration + (slot12 - 1) * 0.04,
				startX = slot3 + (slot12 == 1 and -3 or 3),
				startY = slot4 - 8,
				x = slot3,
				y = slot4 - 8,
				endX = slot13 and slot13.x or slot3 + (tonumber(slot1._crystalGuardFrontDirection) or -1) * shardRange * (0.65 + slot12 * 0.12),
				endY = slot13 and slot13.y or slot4 + (slot12 == 1 and -12 or 12),
				target = slot13 and slot13.entity or nil,
				source = slot6,
				damage = slot8,
				spin = slot12 == 1 and -1 or 1
			}
		end
	end

	crystal_guard = {}
	crystal_guard.matches = function (unit)
local slot1, slot2
		if not unit or unit.isCrystalGuardWall then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Crystal Guard" or slot2 == "Crystal Guard" or slot1 == "수정 근위병" or slot2 == "수정 근위병" or slot1 == "수정 근위병 (Crystal Guard)" or slot2 == "수정 근위병 (Crystal Guard)"
	end
	crystal_guard.hasCombatOpponentInLane = function (unit, slot1)
local slot2, slot3, slot5, slot6, slot7
		if require("src.game.unit_abilities").dimensional_duel.of(slot1) then
			return false
		end

		slot2 = combat.entityLane(unit, slot1)

		if slot2 == nil then
			return false
		end

		slot3 = ipairs
		slot5 = unit and unit.allies or {}

		for slot6, slot7 in slot3(slot5) do
			if slot7.side == "ally" and isAlive(slot7) and not slot7.isUndyingSoul and not slot7._venomMawSwallowed and not slot7._wastelandPiperCharm and not slot7._greatswordDismountLocked and combat.entityLane(unit, slot7) == slot2 then
				return true
			end
		end

		return false
	end
	crystal_guard.hasLivingTeammate = function (unit, slot1)
local slot2, slot4, slot5, slot6
		slot2 = ipairs
		slot4 = unit.enemies or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6 ~= slot1 and isAlive(slot6) and not slot6.isCrystalGuardWall and not slot6.isHusk and not slot6._tricksterCharm and slot6.side ~= "ally" then
				return true
			end
		end

		return false
	end
	crystal_guard.update = function (slot0, target, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10
		if not slot0 or not crystal_guard.matches(target) or not isAlive(target) then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = math.max(0.1, tonumber(target.crystalGuardBarrierCd) or cooldown)
		slot8 = math.max(0.03, tonumber(target.crystalGuardBarrierFrameDur) or frameDuration)
		target._crystalGuardBarrierClock = tonumber(target._crystalGuardBarrierClock) or 0
		target._crystalGuardBarrierNext = tonumber(target._crystalGuardBarrierNext) or math.max(0.1, tonumber(target.crystalGuardBarrierFirstDelay) or firstDelay)

		if slot5 then
			target._crystalGuardBarrierClock = target._crystalGuardBarrierClock + slot6
		end

		slot9 = target._crystalGuardBarrierState

		if not crystal_guard.hasLivingTeammate(slot0, target) then
			if slot9 then
				clearBarrierState(target)
			end

			return false
		end

		if not slot9 then
			target._bossSkillManualAnim = nil
			target._bossSkillBusy = nil

			if slot5 and target._crystalGuardBarrierNext <= target._crystalGuardBarrierClock and not isCrystalWall(target._crystalGuardWall) and crystal_guard.hasCombatOpponentInLane(slot0, target) then
				beginBarrierCast(target, slot7)

				return true
			end

			return false
		end

		target._bossSkillManualAnim = true
		target._bossSkillBusy = true

		clearTargetAndPending(target)

		if slot9.phase == "hold" then
			target.x = tonumber(target._crystalGuardBarrierHoldX) or target.x
			target.y = tonumber(target._crystalGuardBarrierHoldY) or target.y
			target._kb = nil

			setAttack2Anim(target, createFrame)

			if isCrystalWall(target._crystalGuardWall) then
				return true
			end

			slot9.t = 0
			slot9.phase = "recovery"
		end

		if not slot5 then
			return true
		end

		slot9.t = (tonumber(slot9.t) or 0) + slot6

		if slot9.phase == "startup" then
			slot10 = math.min(createFrame, math.floor(slot9.t / slot8) + 1)

			setAttack2Anim(target, slot10)

			if not slot9.created and createFrame <= slot10 then
				slot9.created = true

				if makeWall(slot0, target) then
					slot9.t = 0
					slot9.phase = "hold"
					target._crystalGuardBarrierHoldX = target.x
					target._crystalGuardBarrierHoldY = target.y

					setAttack2Anim(target, createFrame)

					return true
				end

				slot9.t = 0
				slot9.phase = "recovery"
			end
		end

		if slot9.phase == "recovery" then
			slot10 = attack2FrameCount - createFrame

			if slot9.t >= slot8 * slot10 then
				clearBarrierState(target)

				return false
			end

			setAttack2Anim(target, createFrame + 1 + math.min(slot10 - 1, math.floor(slot9.t / slot8)))
		end

		return true
	end
	crystal_guard.onEnemyDeath = function (slot0, slot1)
		if not slot0 or not slot1 or not slot1.isCrystalGuardWall or slot1._crystalGuardShattered then
			return false
		end

		slot1._crystalGuardShattered = true

		local owner = slot1._crystalGuardOwner
		local barrierState = owner and owner._crystalGuardBarrierState

		if owner and owner._crystalGuardWall == slot1 then
			owner._crystalGuardWall = nil

			if barrierState and barrierState.phase == "hold" then
				barrierState.t = 0
				barrierState.phase = "recovery"
			end
		end

		trackShards(slot0, slot1)
		clearBarrierProtection(slot0)

		return true
	end
	crystal_guard.blocksDamageToEnemyGlobal = function (slot0, slot1, slot2)
		if not slot2 or slot2.side ~= "ally" then
			return false
		end

		local wall = combat.findProtectingCrystalWall(slot0, slot1)

		if not wall then
			return false
		end

		wall._crystalGuardBlockPulseT = 0.18
		wall.hitFlash = {
			t = 0,
			dur = 0.14,
			color = {
				0.42,
				0.94,
				1
			}
		}
		wall.hpbarShowT = math.max(tonumber(wall.hpbarShowT) or 0, 0.55)

		return true
	end
	crystal_guard.modifyDamageToEnemyGlobal = function (slot0, slot1, slot2)
local slot3
		slot3 = slot0 and slot0._crystalGuardBarrierProtectedBy

		if slot2 and slot2.side == "ally" and isCrystalWall(slot3) then
			return 0
		end

		return tonumber(slot1) or 0
	end
	crystal_guard.updateWorld = function (unit, slot1, slot2, slot3, slot4)
local slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot14, slot15, slot16
		if not unit then
			return
		end

		slot6 = (tonumber(unit.timeStopT) or 0) > 0 and 0 or math.max(0, tonumber(slot1) or 0)
		slot7 = ipairs
		slot9 = unit.enemies or {}

		for slot10, slot11 in slot7(slot9) do
			if slot11.isCrystalGuardWall then
				slot11._bossSkillBusy = true
				slot11.x = tonumber(slot11._crystalGuardWallAnchorX) or slot11.x
				slot11.y = tonumber(slot11._crystalGuardWallAnchorY) or slot11.y
				slot11._kb = nil
				slot11._crystalGuardWallT = (tonumber(slot11._crystalGuardWallT) or 0) + slot6

				if (tonumber(slot11._crystalGuardWallDur) or wallDuration) <= slot11._crystalGuardWallT then
					slot11.hp = 0

					if not slot11.dying and type(slot4) == "function" then
						slot4(slot11)
					end
				end

				slot11._crystalGuardWallRiseT = math.min(tonumber(slot11._crystalGuardWallRiseDur) or wallRiseDuration, (tonumber(slot11._crystalGuardWallRiseT) or 0) + slot6)

				if (tonumber(slot11._crystalGuardBlockPulseT) or 0) > 0 then
					slot11._crystalGuardBlockPulseT = math.max(0, slot11._crystalGuardBlockPulseT - slot6)
				end

				require("src.game.combat").crystal_barrier.updateCollider(unit, slot11)
			elseif crystal_guard.matches(slot11) and slot11._crystalGuardBarrierState and slot12.phase == "hold" and isCrystalWall(slot11._crystalGuardWall) then
				slot11.x = tonumber(slot11._crystalGuardBarrierHoldX) or slot11.x
				slot11.y = tonumber(slot11._crystalGuardBarrierHoldY) or slot11.y
				slot11._kb = nil
				slot11._bossSkillManualAnim = true
				slot11._bossSkillBusy = true

				setAttack2Anim(slot11, createFrame)
			end
		end

		clearBarrierProtection(unit)

		slot7 = {}
		slot8 = ipairs
		slot10 = unit._crystalGuardShards or {}

		for slot11, slot12 in slot8(slot10) do
			slot12.t = (tonumber(slot12.t) or 0) + slot6
			slot14 = math.max(0, math.min(1, slot12.t / math.max(0.05, tonumber(slot12.dur) or shardVfxDuration)))

			if isAlive(slot12.target) then
				slot15 = slot12.target
				slot12.endX, slot12.endY = unitCenter(slot15)
			end

			slot16 = slot14 * slot14 * (3 - 2 * slot14)
			slot12.x = slot12.startX + (slot12.endX - slot12.startX) * slot16
			slot12.y = slot12.startY + (slot12.endY - slot12.startY) * slot16 - math.sin(slot14 * math.pi) * 7
			slot12.angle = math.atan2 and math.atan2(slot12.endY - slot12.startY, slot12.endX - slot12.startX) or 0

			if slot14 >= 1 then
				if isAlive(slot15) and type(slot2) == "function" then
					slot2(slot15, slot12.damage, slot12.source, {
						skillBig = true,
						skillDamage = true
					})
				end
			else
				slot7[#slot7 + 1] = slot12
			end
		end

		unit._crystalGuardShards = slot7
	end
	crystal_guard.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		slot0._crystalGuardBarrierState = nil
		slot0._crystalGuardBarrierHoldX = nil
		slot0._crystalGuardBarrierHoldY = nil
		slot0._bossSkillManualAnim = nil
		slot0._bossSkillBusy = nil
	end
	crystal_guard.constants = {
		FIRST_DELAY = 8,
		COOLDOWN = 8,
		FRAME_DURATION = 0.11,
		CREATE_FRAME = 4,
		WALL_HP = 1100,
		WALL_DURATION = 6,
		SHARD_RANGE = 35,
		SHARD_DAMAGE_FRAC = 0.6
	}
end

do
	local applySubclass, baseUnitStats, basicKnockbackChance, basicKnockbackDuration, basicKnockbackForce, basicKnockbackIcd, beginTheftCast, canStealFrom, castAnimation, castFinalFrame, clearPendingStates, clearTargetAndPending, clearTheftCast, computePower, cooldown, dataConstants, defMiniArcherMan02, defMiniArcherMan03, defMiniHorseMan03, defMiniSpearMan02, defMiniSpearMan03, defMiniSwordMan02, defMiniSwordMan03, duration, ellipseDistance, faction, firstDelay, frameDuration, gradeTier, groundPoint, isAlive, lineageByPrevRank, lineageByRank, lineageParentNames, makeClassDef, power, previousClass, projectiles, promotionStats, randomInt, rankMultiplier, rankOneClassDef, refreshPower, releaseFrame, resolveClassDef, setCastAnim, shrinkPoofDuration, spawnShrinkPoof, stealStats, theftRevertDelay, unitRank, weaponKindByRange
	firstDelay = 5
	cooldown = 10
	duration = 4
	frameDuration = 0.08
	releaseFrame = 6
	castAnimation = "attack3"
	castFinalFrame = 13
	basicKnockbackChance = 0.25
	basicKnockbackIcd = 2.5
	basicKnockbackForce = 350
	basicKnockbackDuration = 0.3
	baseUnitStats = { A = { aspd = 1.3, distance = 150, atk = 8, hp = 40 }, D = { aspd = 1.2, distance = 60, atk = 23, hp = 120 }, H = { aspd = 1.135, distance = 55, atk = 17, hp = 90 }, J = { aspd = 1, distance = 140, atk = 32, hp = 90 }, Joker = { aspd = 1, distance = 140, atk = 32, hp = 90 }, M = { aspd = 1.135, distance = 140, atk = 17, hp = 55 }, S = { aspd = 1.25, distance = 55, atk = 12, hp = 65 }, W = { aspd = 1.5, distance = 50, atk = 9, hp = 70 } }
	dataConstants = require("src.data.constants")
	power = require("src.game.power")
	promotionStats = require("src.game.promotion_stats")
	faction = require("src.data.faction")
	projectiles = require("src.game.projectiles").starlight_paladin_projectile
	shrinkPoofDuration = 0.4
	theftRevertDelay = 0.9
	makeClassDef = function(slot0, slot1, slot2)
		return {
			id = slot0,
			name = slot1 or slot0,
			key = slot2 or slot0
		}
	end
	defMiniSwordMan02 = makeClassDef("MiniSwordMan02", "병사", "MiniSwordMan02")
	defMiniSwordMan03 = makeClassDef("MiniSwordMan03", "기사", "MiniSwordMan03")
	defMiniArcherMan02 = makeClassDef("MiniArcherMan02", "석궁수", "MiniArcherMan02")
	defMiniArcherMan03 = makeClassDef("MiniArcherMan03", "장궁병", "MiniArcherMan03")
	defMiniSpearMan02 = makeClassDef("MiniSpearMan02", "창위병", "MiniSpearMan02")
	defMiniSpearMan03 = makeClassDef("MiniSpearMan03", "근위병", "MiniSpearMan03")
	defMiniHorseMan03 = makeClassDef("MiniHorseMan03", "중기병", "MiniHorseMan03")
	lineageByRank = {
		[3] = {
			W = {
				MiniSwordMan03 = defMiniSwordMan02,
				["기사"] = defMiniSwordMan02,
				["암기사"] = defMiniSwordMan02,
				["성기사"] = defMiniSwordMan02,
				["해적왕"] = makeClassDef("해적"),
				["엘프기사"] = makeClassDef("엘프병사"),
				["바그"] = makeClassDef("사수 병사"),
				["템플러"] = makeClassDef("성기사"),
				["플레어"] = makeClassDef("염투사"),
				["게이즈"] = makeClassDef("마검사"),
				["마그누스"] = makeClassDef("암검사")
			},
			A = {
				MiniArcherMan03 = defMiniArcherMan02,
				["장궁병"] = defMiniArcherMan02,
				["명사수"] = makeClassDef("순찰자"),
				["하이 엘프"] = makeClassDef("엘프 궁수"),
				["데드아이"] = makeClassDef("레인저")
			},
			S = {
				MiniSpearMan03 = defMiniSpearMan02,
				["근위병"] = defMiniSpearMan02,
				["허스칼"] = defMiniSpearMan02,
				["무법자"] = makeClassDef("약탈자"),
				["하이 엘프 보병"] = makeClassDef("엘프 보병"),
				["바바리안"] = makeClassDef("바이킹"),
				["엘프 근위병"] = makeClassDef("엘프창병"),
				["해골 근위병"] = makeClassDef("엘프창병")
			},
			M = {
				["대주술사"] = makeClassDef("주술사"),
				["대사제"] = makeClassDef("치유술사"),
				["엘프 현자"] = makeClassDef("엘프법사"),
				["원시법사"] = makeClassDef("야생법사"),
				["해골 마도사"] = makeClassDef("엘프 주술사"),
				["현자 엘프"] = makeClassDef("주술사"),
				["암흑술사"] = makeClassDef("주술사"),
				["본메이지"] = makeClassDef("주술사")
			},
			H = {
				MiniHorseMan03 = makeClassDef("돌격병"),
				["중기병"] = makeClassDef("돌격병"),
				["워베어"] = makeClassDef("돌격병"),
				["무법 기병"] = makeClassDef("도끼 기병"),
				["하이 엘프 기병"] = makeClassDef("엘프 기병"),
				["광폭 기병"] = makeClassDef("야만 기병")
			},
			D = {
				["검황"] = makeClassDef("황제"),
				["장군"] = makeClassDef("베테랑"),
				["엔트로드"] = makeClassDef("엔트"),
				["프랑켄슈타인"] = makeClassDef("빅터"),
				["바그"] = makeClassDef("드루이드"),
				["망령"] = makeClassDef("해적왕"),
				["암흑장군"] = makeClassDef("황제"),
				["우드워든"] = makeClassDef("베테랑")
			},
			Joker = {
				Illusionist = makeClassDef("Trickster", "트릭스터", "Trickster"),
				Ringmaster = makeClassDef("FerretTamer", "페럿 조련사", "FerretTamer")
			},
			J = {
				Illusionist = makeClassDef("Trickster", "트릭스터", "Trickster"),
				Ringmaster = makeClassDef("FerretTamer", "페럿 조련사", "FerretTamer")
			}
		},
		[4] = {
			W = {
				["플레어"] = defMiniSwordMan03,
				["팔라딘"] = makeClassDef("성기사"),
				["레버넌트"] = makeClassDef("성기사"),
				["드루이드"] = makeClassDef("엘프기사"),
				["마검사"] = makeClassDef("해골 투사"),
				["암검사"] = makeClassDef("해골 투사")
			},
			A = {
				["로빈 후드"] = defMiniArcherMan03,
				["바이올"] = makeClassDef("엘프 사수")
			},
			S = {
				["크러셔"] = defMiniSpearMan03,
				["소울 리퍼"] = makeClassDef("엘프 근위병")
			},
			M = {
				["루나 현자"] = makeClassDef("대주술사")
			},
			H = {
				["그리즐"] = defMiniHorseMan03,
				["데스 나이트"] = makeClassDef("해골 중기병")
			},
			D = {
				["글로리"] = makeClassDef("성황"),
				["글룸"] = makeClassDef("검황")
			}
		},
		[5] = {
			W = {
				["마그누스"] = makeClassDef("드루이드")
			},
			A = {
				["그린 섀도우"] = makeClassDef("로빈 후드"),
				["바이올렛 둠"] = makeClassDef("바이올")
			},
			S = {
				["글로리"] = makeClassDef("크러셔")
			},
			M = {
				["안틀러"] = makeClassDef("루나 현자")
			},
			H = {
				["우르간"] = makeClassDef("그리즐"),
				["데스 로드"] = makeClassDef("데스 나이트")
			},
			D = {
				["루시엘"] = makeClassDef("글로리"),
				["카오스"] = makeClassDef("글룸")
			}
		}
	}
	lineageByPrevRank = {
		[2] = {
			W = defMiniSwordMan02,
			A = defMiniArcherMan02,
			S = defMiniSpearMan02,
			M = makeClassDef("주술사"),
			H = makeClassDef("돌격병"),
			D = makeClassDef("황제"),
			Joker = makeClassDef("Trickster", "트릭스터", "Trickster"),
			J = makeClassDef("Trickster", "트릭스터", "Trickster")
		},
		[3] = {
			W = defMiniSwordMan03,
			A = defMiniArcherMan03,
			S = defMiniSpearMan03,
			M = makeClassDef("현자 엘프"),
			H = defMiniHorseMan03,
			D = makeClassDef("검황"),
			Joker = makeClassDef("Illusionist", "환술사", "Illusionist"),
			J = makeClassDef("Illusionist", "환술사", "Illusionist")
		}
	}
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and not unit._venomMawSwallowed and not unit.isUndyingSoul and (tonumber(unit.hp) == nil or (tonumber(unit.hp) or 0) > 0)
	end
	unitRank = function(unit)
		return math.max(1, math.floor(tonumber(unit and (unit.rank or unit.star)) or 1))
	end
	gradeTier = function(unit)
local slot1
		slot1 = tostring(unit and unit.grade or "normal"):lower()

		if unit and unit.jackpot5th == true then
			return "prism"
		end

		if slot1 == "legend" or slot1 == "l" then
			return "legendary"
		end

		if slot1 == "r" then
			return "rare"
		end

		return slot1
	end
	rankOneClassDef = function(unit)
		local slot1, slot2
		slot1 = starlight_paladin.RANK_ONE_CLASS[unit and unit.sym]
		slot2 = slot1 and slot1[gradeTier(unit)]

		return slot2 and makeClassDef(slot2) or nil
	end
	lineageParentNames = {
		W = "MiniSwordMan",
		M = "MiniMage",
		D = "결투사",
		H = "기병",
		S = "MiniSpearMan",
		A = "MiniArcherMan"
	}
	resolveClassDef = function(unit, slot1, slot2, slot3)
		local slot4, slot5
		slot4, slot5 = nil

		if slot1 then
			slot4 = slot1.key or slot1.id
			slot5 = slot1.name or slot1.id
		elseif slot3 then
			slot4 = unit and (unit.subclassKey or unit.subclass)
			slot5 = unit and (unit.subclassName or unit.subclass)
		end

		local slot6 = (slot4 or slot5) and promotionStats.getSubclassBaseStats({
			id = slot4 or "",
			name = slot5 or ""
		})

		if slot6 then
			return slot6
		end

		if (tonumber(slot2) or 1) <= 1 then
			return baseUnitStats[unit and unit.sym]
		end

		return nil
	end
	applySubclass = function(unit, slot1)
		if slot1 then
			unit.subclass = slot1.id
			unit.subclassName = slot1.name
			unit.subclassKey = slot1.key
		else
			unit.subclass = nil
			unit.subclassName = nil
			unit.subclassKey = nil
		end

		faction.apply(unit)
	end
	weaponKindByRange = function(unit, slot1)
		if (tonumber(slot1) or 0) >= 70 then
			return "archer"
		end

		if unit and unit.sym == "S" then
			return "spear"
		end

		return "warrior"
	end
	clearTargetAndPending = function(unit)
		if not unit then
			return
		end

		unit.target = nil
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._meleeLoop = nil
		unit._pendingSpearHit = nil

		if unit.anim then
			unit.anim.name = "idle"
			unit.anim.frame = 1
			unit.anim.t = 0
			unit.anim.reverse = nil
			unit.anim._desynced = true
		end
	end
	spawnShrinkPoof = function(slot0, slot1)
		if not slot0 then
			return
		end

		slot0._shrinkScalePoof = {
			t = 0,
			starlightTheft = true,
			dur = shrinkPoofDuration,
			kind = slot1
		}
	end
	clearPendingStates = function(unit)
		unit.target = nil
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._meleeLoop = nil
		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._pendingJesterPrankHit = nil
	end
	setCastAnim = function(unit, slot1)
		if not unit or not unit.anim then
			return
		end

		unit.anim.name = castAnimation
		unit.anim.frame = math.max(1, math.min(castFinalFrame, math.floor(tonumber(slot1) or 1)))
		unit.anim.t = 0
		unit.anim.reverse = nil
		unit.anim._desynced = true
	end
	groundPoint = function(slot0, target)
		local slot2, slot3, slot4
		slot2 = tonumber(slot0 and slot0.ui and slot0.ui.battle and slot0.ui.battle.allySize32) or 32

		if slot0 and type(slot0.entityGroundPoint) == "function" then
			slot3, slot4 = slot0:entityGroundPoint(target, slot2)

			if slot3 and slot4 then
				return slot3, slot4
			end
		end

		return tonumber(target and target.x) or 0, tonumber(target and target.y) or 0
	end
	ellipseDistance = function(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot8, slot9
		slot3, slot4 = groundPoint(slot0, slot1)
		slot5, slot6 = groundPoint(slot0, slot2)
		slot8 = slot5 - slot3
		slot9 = (slot6 - slot4) / math.max(0.1, math.min(1, tonumber(slot0 and slot0.ui and slot0.ui.battle and slot0.ui.battle.rangeEllipseYScale) or 0.5))

		return slot8 * slot8 + slot9 * slot9
	end
	randomInt = function(slot0)
		if slot0 <= 1 then
			return 1
		end

		if love and love.math and love.math.random then
			return love.math.random(slot0)
		end

		return math.random(slot0)
	end
	rankMultiplier = function(unit, slot1)
		local slot3, slot4, slot5, slot6
		slot3 = (dataConstants and dataConstants.evolution or {}).rankMultipliers or {}
		slot4 = slot3[unit and unit.grade or "normal"] or slot3.normal or {}
		slot5 = tonumber(slot4[slot1])
		slot6 = tonumber(slot4[slot1 - 1])

		if slot5 and slot5 > 0 and slot6 and slot6 > 0 then
			return math.max(0.05, math.min(0.95, slot6 / slot5))
		end

		return 0.5
	end
	computePower = function(unit, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot13, slot14
		slot2 = math.max(0, tonumber(unit and (unit.maxhp or unit.hp)) or 0)
		slot3 = math.max(0, tonumber(unit and unit.dmg) or 0)
		slot4 = tonumber(unit and unit.atkPeriod)
		slot5 = slot4 and slot4 > 0 and 1 / slot4 or 0
		slot6 = power.power(slot2, slot3, slot5)
		slot7 = slot6 * math.max(0.05, math.min(0.95, slot1))

		if slot6 <= 0 or slot2 <= 0 or slot3 <= 0 or slot5 <= 0 then
			return math.max(0.05, math.min(0.95, slot1^0.425531914893617))
		end

		slot8 = 0.05
		slot9 = 1

		for slot13 = 1, 24 do
			slot14 = (slot8 + slot9) * 0.5

			if power.power(slot2 * slot14, slot3 * slot14, slot5 * slot14) < slot7 then
				slot8 = slot14
			else
				slot9 = slot14
			end
		end

		return (slot8 + slot9) * 0.5
	end
	refreshPower = function(unit)
		local slot1
		slot1 = tonumber(unit and unit.atkPeriod)
		unit.power, unit._powerRaw, unit._powerMeta = power.power(tonumber(unit and (unit.maxhp or unit.hp)) or 0, tonumber(unit and unit.dmg) or 0, slot1 and slot1 > 0 and 1 / slot1 or 0)
	end
	canStealFrom = function(unit, target)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot14
		if require("src.game.combat").wooden_watchtower.mounted(target) then
			return false
		end

		if not isAlive(target) or unitRank(target) < 2 or target._starlightTheft then
			return false
		end

		slot2 = unitRank(target)
		slot3 = math.max(0.1, tonumber(unit and unit.starlightTheftDuration) or duration)
		slot4 = previousClass(target, slot2)
		slot5 = resolveClassDef(target, nil, slot2, true)
		slot6 = resolveClassDef(target, slot4, slot2 - 1, false)
		slot7 = computePower(target, rankMultiplier(target, slot2))
		slot8 = slot7
		slot9 = slot7
		slot10 = slot7

		if slot5 and slot6 and (tonumber(slot5.hp) or 0) > 0 and (tonumber(slot5.atk) or 0) > 0 and (tonumber(slot5.aspd) or 0) > 0 then
			slot8 = math.max(0.05, (tonumber(slot6.hp) or 0) / slot5.hp)
			slot9 = math.max(0.05, (tonumber(slot6.atk) or 0) / slot5.atk)
			slot10 = math.max(0.05, (tonumber(slot6.aspd) or 0) / slot5.aspd)
		end

		slot11 = {
			owner = unit,
			t = slot3,
			dur = slot3,
			hpScale = slot8,
			damageScale = slot9,
			aspdScale = slot10,
			hadRank = target.rank ~= nil,
			originalRank = target.rank,
			hadStar = target.star ~= nil,
			originalStar = target.star,
			originalSubclass = target.subclass,
			originalSubclassName = target.subclassName,
			originalSubclassKey = target.subclassKey,
			originalDistance = target.distance,
			originalRole = target.role,
			originalFaction = target.faction
		}
		target._starlightTheft = slot11

		require("src.game.combat").spitecap.onDebuff(target, nil, "_starlightTheft")

		target.rank = slot2 - 1

		if slot11.hadStar then
			target.star = slot2 - 1
		end

		applySubclass(target, slot4)

		slot12 = math.max(1, tonumber(target.maxhp or target.hp) or 1)
		target.maxhp = math.max(1, slot12 * slot8)
		target.hp = math.max(0, math.min(target.maxhp, target.maxhp * math.max(0, math.min(1, (tonumber(target.hp) or slot12) / slot12))))
		target.dmg = math.max(0, (tonumber(target.dmg) or 0) * slot9)

		slot14 = tonumber(target.atkPeriod)

		if slot14 and slot14 > 0 then
			target.atkPeriod = slot14 / slot10
			target.atkTicks = math.max(1, math.floor(target.atkPeriod * 60 + 0.5))
			target.coolTicks = math.max(0, math.floor((tonumber(target.coolTicks) or 0) / slot10 + 0.5))
		end

		if slot6 and slot6.distance ~= nil then
			target.distance = slot6.distance
			target.role = weaponKindByRange(target, target.distance)
		end

		target.hpbarShowT = math.max(tonumber(target.hpbarShowT) or 0, slot3)

		clearTargetAndPending(target)
		spawnShrinkPoof(target, "shrink")
		refreshPower(target)
		require("src.game.combat").antidote_fruit.onDebuff(target)

		return true
	end
	stealStats = function(unit, target)
		local slot4, slot5, slot6, slot7
		if not unit or not target then
			return
		end

		slot6 = math.max(0.0001, tonumber(target.hpScale) or 1)
		slot7 = math.max(0.0001, tonumber(target.damageScale) or 1)
		slot4 = math.max(0.0001, tonumber(target.aspdScale) or 1)
		slot5 = math.max(1, tonumber(unit.maxhp or unit.hp) or 1)
		unit.maxhp = math.max(1, slot5 / slot6)
		unit.hp = math.max(0, math.min(unit.maxhp, unit.maxhp * math.max(0, math.min(1, (tonumber(unit.hp) or slot5) / slot5))))
		unit.dmg = math.max(0, (tonumber(unit.dmg) or 0) / slot7)
		slot7 = tonumber(unit.atkPeriod)

		if slot7 and slot7 > 0 then
			unit.atkPeriod = slot7 * slot4
			unit.atkTicks = math.max(1, math.floor(unit.atkPeriod * 60 + 0.5))
			unit.coolTicks = math.max(0, math.floor((tonumber(unit.coolTicks) or 0) * slot4 + 0.5))
		end

		if not target.hadRank then
			unit.rank = nil
		else
			unit.rank = target.originalRank
		end

		if target.hadStar then
			unit.star = target.originalStar
		else
			unit.star = nil
		end

		unit.subclass = target.originalSubclass
		unit.subclassName = target.originalSubclassName
		unit.subclassKey = target.originalSubclassKey
		unit.distance = target.originalDistance
		unit.role = target.originalRole
		unit.faction = target.originalFaction
		unit._starlightTheft = nil
		unit._starlightReturn = {
			t = 0,
			owner = target.owner
		}

		clearTargetAndPending(unit)
		spawnShrinkPoof(unit, "grow")
		refreshPower(unit)
	end
	beginTheftCast = function(unit, slot1, slot2)
		unit._starlightTheftCast = {
			fired = false,
			t = 0,
			target = slot1
		}
		unit._starlightTheftNext = unit._starlightTheftClock + slot2
		unit._bossSkillBusy = true
		unit._bossSkillManualAnim = true

		clearPendingStates(unit)

		unit.facing = (tonumber(slot1.x) or 0) >= (tonumber(unit.x) or 0) and 1 or -1

		setCastAnim(unit, 1)
	end
	clearTheftCast = function(unit)
		unit._starlightTheftCast = nil
		unit._bossSkillBusy = nil
		unit._bossSkillManualAnim = nil

		if isAlive(unit) and unit.anim then
			unit.anim.name = "idle"
			unit.anim.frame = 1
			unit.anim.t = 0
			unit.anim.reverse = nil
			unit.anim._desynced = true
		end
	end

	starlight_paladin = {}
	starlight_paladin.baseUnitStats = baseUnitStats
	starlight_paladin.RANK_ONE_CLASS = {
		W = {
			legendary = "해골 투사",
			advanced = "철퇴병",
			prism = "슬레이어",
			rare = "투사"
		},
		A = {
			legendary = "해골궁수",
			advanced = "정찰병",
			prism = "명궁",
			rare = "총포수"
		},
		S = {
			legendary = "백골 창병",
			advanced = "보병",
			prism = "랜서",
			rare = "창투사"
		},
		M = {
			legendary = "해골술사",
			advanced = "마도사",
			prism = "금단술사",
			rare = "비술사"
		},
		H = {
			legendary = "사령기병",
			advanced = "철기병",
			prism = "환수기병",
			rare = "경기병"
		},
		D = {
			legendary = "셰이드",
			advanced = "드루이드",
			prism = "천사",
			rare = "수호자"
		}
	}
	starlight_paladin.lineageParent = function (unit)
local slot1, slot2, slot5, slot6, slot7, slot11, slot12, slot13, slot15, slot17, slot18, slot19, slot20, slot22, slot24, slot25, slot26, slot30, slot31
		if not starlight_paladin._lineage then
			slot1 = require("src.game.promotion")
			slot2 = {}

			for slot6, slot7 in pairs(starlight_paladin.RANK_ONE_CLASS) do
				slot2[slot6] = slot2[slot6] or {}

				for slot11, slot12 in ipairs({
					"normal",
					"advanced",
					"rare",
					"legendary",
					"prism"
				}) do
					slot13 = slot12 == "normal" and lineageParentNames[slot6] or slot7[slot12]

					if slot13 then
						slot15 = ipairs
						slot17 = slot1.getPromotionOptions({
							rank = 1,
							sym = slot6,
							grade = slot12,
							subclass = slot13,
							subclassName = slot13,
							subclassKey = slot13
						}, 2) or {}

						for slot18, slot19 in slot15(slot17) do
							slot20 = makeClassDef(slot19.id, slot19.name, slot19.asset or slot19.id)
							slot22 = ipairs
							slot24 = slot1.getPromotionOptions({
								rank = 2,
								sym = slot6,
								grade = slot12,
								subclass = slot20.id,
								subclassName = slot20.name,
								subclassKey = slot20.key
							}, 3) or {}

							for slot25, slot26 in slot22(slot24) do
								slot30 = slot26.asset

								for slot30, slot31 in ipairs({
									slot26.id,
									slot26.name,
									slot30
								}) do
									if slot31 and slot2[slot6][slot31] == nil then
										slot2[slot6][slot31] = slot20
									end
								end
							end
						end
					end
				end
			end

			starlight_paladin._lineage = slot2
		end

		if not starlight_paladin._lineage[unit and unit.sym] then
			return nil
		end

		slot5 = unit.subclassName

		for slot5, slot6 in ipairs({
			unit.subclassKey,
			unit.subclass,
			slot5
		}) do
			if slot6 and slot1[slot6] then
				return slot1[slot6]
			end
		end

		return nil
	end
	starlight_paladin.cleanseCombatStats = function (slot0)
local slot1, slot2, slot3, slot4
		slot1 = slot0 and slot0._starlightTheft

		if not slot1 or (slot1.t or 0) <= 0 then
			return false
		end

		slot2 = math.max(0.0001, tonumber(slot1.damageScale) or 1)
		slot3 = math.max(0.0001, tonumber(slot1.aspdScale) or 1)
		slot4 = false

		if slot2 < 1 then
			slot0.dmg = math.max(0, (slot0.dmg or 0) / slot2)
			slot1.damageScale = 1
			slot4 = true
		end

		if slot3 < 1 then
			if slot0.atkPeriod and slot0.atkPeriod > 0 then
				slot0.atkPeriod = slot0.atkPeriod * slot3
				slot0.atkTicks = math.max(1, math.floor(slot0.atkPeriod * 60 + 0.5))
				slot0.coolTicks = math.max(0, math.floor((slot0.coolTicks or 0) * slot3 + 0.5))
			end

			slot1.aspdScale = 1
			slot4 = true
		end

		if slot4 then
			refreshPower(slot0)
		end

		return slot4
	end
	starlight_paladin.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Starlight Paladin" or slot1 == "별빛 성기사" or slot1 == "별빛 성기사 (Starlight Paladin)" or slot2 == "Starlight Paladin" or slot2 == "별빛 성기사" or slot2 == "별빛 성기사 (Starlight Paladin)"
	end
	starlight_paladin.findTarget = function (slot0, slot1, slot2)
local slot3, slot4, slot5, slot7, slot8, slot9, slot10
		slot2 = require("src.game.combat").wooden_watchtower.targets(slot1, slot2, nil, slot0)

		if not slot0 or not isAlive(slot1) then
			return nil
		end

		slot3 = 1
		slot4 = {}
		slot5 = ipairs
		slot7 = slot2 or {}

		for slot8, slot9 in slot5(slot7) do
			slot10 = unitRank(slot9)

			if slot9.side == "ally" and isAlive(slot9) and slot10 >= 2 and not slot9._starlightTheft and not require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot1, slot9) then
				if slot3 < slot10 then
					slot3 = slot10
					slot4 = {
						slot9
					}
				elseif slot10 == slot3 then
					slot4[#slot4 + 1] = slot9
				end
			end
		end

		if #slot4 <= 0 then
			return nil
		end

		return slot4[randomInt(#slot4)]
	end
	starlight_paladin.update = function (unit, target, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13
		if not unit or not starlight_paladin.matches(target) or not isAlive(target) then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = math.max(0, (tonumber(target._starlightBasicKnockbackIcdT) or 0) - slot6)
		target._starlightBasicKnockbackIcdT = slot7 > 0 and slot7 or nil
		slot8 = math.max(0.1, tonumber(target.starlightTheftCd) or cooldown)
		target._starlightTheftClock = tonumber(target._starlightTheftClock) or 0
		target._starlightTheftNext = tonumber(target._starlightTheftNext) or math.max(0.1, tonumber(target.starlightTheftFirstDelay) or firstDelay)

		if slot5 then
			target._starlightTheftClock = target._starlightTheftClock + slot6
		end

		if not target._starlightTheftCast then
			target._bossSkillBusy = nil
			target._bossSkillManualAnim = nil

			if slot5 and target._starlightTheftNext <= target._starlightTheftClock then
				slot10 = starlight_paladin.findTarget(unit, target, unit.allies)

				if slot10 then
					beginTheftCast(target, slot10, slot8)

					return true
				end
			end

			return false
		end

		target._bossSkillBusy = true
		target._bossSkillManualAnim = true

		clearPendingStates(target)

		if not slot5 then
			return true
		end

		slot9 = target._starlightTheftCast
		slot9.t = (tonumber(slot9.t) or 0) + slot6
		slot11 = math.max(1, math.min(castFinalFrame, math.floor(tonumber(target.starlightTheftReleaseFrame) or releaseFrame)))
		slot12 = math.min(castFinalFrame, 1 + math.floor(slot9.t / math.max(0.01, tonumber(target.starlightTheftFrameDur) or frameDuration) + 1e-06))

		if not slot9.fired and slot11 <= slot12 then
			slot12 = slot11
		end

		setCastAnim(target, slot12)

		if slot12 == slot11 and not slot9.fired then
			slot13 = starlight_paladin.findTarget(unit, target, unit.allies)

			if slot13 then
				target.facing = (tonumber(slot13.x) or 0) >= (tonumber(target.x) or 0) and 1 or -1

				projectiles.spawn(unit, target, slot13)
			end

			slot9.fired = true
		end

		if slot9.t >= slot10 * castFinalFrame then
			clearTheftCast(target)
		end

		return true
	end
	starlight_paladin.onProjectileHit = function (slot0, slot1, slot2)
		if not slot1 or not slot1.starlightTheftProjectile or not slot2 or not isAlive(slot2) or unitRank(slot2) < 2 then
			return false
		end

		if slot0 and require("src.game.unit_abilities").dimensional_duel.separated(nil, slot0, slot2) then
			return false
		end

		return canStealFrom(slot0, slot2)
	end
	starlight_paladin.afterBasicAttackHit = function (slot0, target, slot2)
local slot4, slot5, slot6, slot7, slot8, slot9, slot10
		if not slot0 or not starlight_paladin.matches(target) or not isAlive(target) or not isAlive(slot2) then
			return false
		end

		if (tonumber(target._starlightBasicKnockbackIcdT) or 0) > 0 then
			return false
		end

		if require("src.game.unit_abilities").dimensional_duel.separated(slot0, target, slot2) then
			return false
		end

		slot4 = nil

		if math.max(0, math.min(1, tonumber(target.starlightBasicKnockbackChance) or basicKnockbackChance)) <= ((love and love.math and love.math.random) and love.math.random() or math.random()) then
			return false
		end

		slot5 = (tonumber(slot2.x) or 0) - (tonumber(target.x) or 0)
		slot6 = (tonumber(slot2.y) or 0) - (tonumber(target.y) or 0)
		slot7 = math.sqrt(slot5 * slot5 + slot6 * slot6)
		slot8, slot9 = nil

		if slot7 > 0.001 then
			slot9 = slot6 / slot7
			slot8 = slot5 / slot7
		else
			slot8 = (tonumber(target.facing) or -1) >= 0 and 1 or -1
			slot9 = 0
		end

		slot10 = math.max(0, tonumber(target.starlightBasicKnockbackForce) or basicKnockbackForce)
		slot2._kb = slot2._kb or {}
		slot2._kb.vx = (tonumber(slot2._kb.vx) or 0) + slot8 * slot10
		slot2._kb.vy = (tonumber(slot2._kb.vy) or 0) + slot9 * slot10 * 0.5
		slot2._kb.t = 0
		slot2._kb.dur = math.max(math.max(0.01, tonumber(target.starlightBasicKnockbackDuration) or basicKnockbackDuration), tonumber(slot2._kb.dur) or 0)
		target._starlightBasicKnockbackIcdT = math.max(0.01, tonumber(target.starlightBasicKnockbackIcd) or basicKnockbackIcd)

		return true
	end
	starlight_paladin.updateWorld = function (unit, slot1)
local slot2, slot3, slot5, slot6, slot7, slot8, slot9, slot10
		if not unit then
			return
		end

		slot2 = math.max(0, tonumber(slot1) or 0)
		slot3 = ipairs
		slot5 = unit.allies or {}

		for slot6, slot7 in slot3(slot5) do
			if slot7._shrinkScalePoof then
				slot8 = slot7._shrinkScalePoof

				if slot8.starlightTheft then
					slot8.t = (tonumber(slot8.t) or 0) + slot2

					if (tonumber(slot8.dur) or shrinkPoofDuration) <= slot8.t then
						slot7._shrinkScalePoof = nil
					end
				end
			end

			if slot7._starlightTheft then
				slot9 = slot7._starlightTheft
				slot9.t = math.max(0, (tonumber(slot9.t) or 0) - slot2)

				if slot9.t <= 0 then
					stealStats(slot7, slot9)
				end
			end

			if slot7._starlightReturn then
				slot10 = slot7._starlightReturn
				slot10.t = (tonumber(slot10.t) or 0) + slot2

				if theftRevertDelay <= slot10.t then
					slot7._starlightReturn = nil
				end
			end
		end
	end
	starlight_paladin.drawAbove = function (unit)
		local effects = require("src.ui.effects").starlight_paladin

		if effects.hides() then
			return effects.drawAbove(unit, starlight_paladin.matches)
		end
	end
	starlight_paladin.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		slot0._starlightTheftCast = nil
		slot0._starlightBasicKnockbackIcdT = nil
		slot0._bossSkillBusy = nil
		slot0._bossSkillManualAnim = nil
	end
	starlight_paladin.constants = {
		FIRST_DELAY = 5,
		COOLDOWN = 10,
		DURATION = 4,
		FRAME_DURATION = 0.08,
		RELEASE_FRAME = 6,
		CAST_ANIMATION = "attack3",
		CAST_FINAL_FRAME = 13,
		BASIC_KNOCKBACK_CHANCE = 0.25,
		BASIC_KNOCKBACK_ICD = 2.5,
		BASIC_KNOCKBACK_FORCE = 350,
		BASIC_KNOCKBACK_DURATION = 0.3
	}
	previousClass = function (unit, slot1)
local slot2, slot3, slot5, slot8, slot9
		if slot1 <= 2 then
			return rankOneClassDef(unit)
		end

		if slot1 == 3 then
			slot2 = starlight_paladin.lineageParent(unit)

			if slot2 then
				return slot2
			end
		end

		slot2 = lineageByRank[slot1]
		slot3 = slot2 and slot2[unit and unit.sym]

		if slot3 then
			for slot8, slot9 in ipairs({
				unit.subclassKey,
				unit.subclass,
				unit.subclassName
			}) do
				if slot9 and slot3[slot9] then
					return slot3[slot9]
				end
			end
		end

		slot5 = lineageByPrevRank[math.max(1, slot1 - 1)]

		return slot5 and slot5[unit and unit.sym] or nil
	end
	starlight_paladin.previousClass = previousClass
end

do
	local beginHammerRain, castAnimName, castFrames, clearHammerRainCast, clearPendingShots, cooldown, firstDelay, frameInterval, hammerCount, hammerInterval, isAlive, projectiles, sequenceDuration, setCastAnim
	firstDelay = 3
	cooldown = 5
	hammerCount = 8
	castFrames = 8 -- [?] name only: a second 8-valued block local (cast-frame cap / duration term), distinct from hammerCount; value is exact from bytecode
	hammerInterval = 0.375
	sequenceDuration = 3
	projectiles = require("src.game.projectiles").star_priestess_hammer
	castAnimName = "attack2"
	frameInterval = 0.1 -- [?] name only: a 0.1-valued block local (cast-anim frame divisor), distinct from hammerInterval; value is exact from bytecode
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and (tonumber(unit.hp) or 1) > 0
	end
	clearPendingShots = function(unit)
		unit.shotPending = false
		unit.pendingTarget = nil
		unit._pendingGoblinHit = nil
		unit._pendingEnemyBasicHit = nil
	end
	setCastAnim = function(unit, slot1)
		if not unit.anim then
			return
		end

		unit.anim.name = castAnimName
		unit.anim.frame = math.max(1, math.min(hammerCount, math.floor(tonumber(slot1) or 1)))
		unit.anim.t = 0
		unit.anim.reverse = nil
		unit.anim._desynced = true
	end
	beginHammerRain = function(slot0, slot1)
		slot0._hammerRainCast = {
			t = 0,
			nextHammer = 1,
			regionOffset = (love and love.math and love.math.random or math.random)(0, 1)
		}
		slot0._hammerRainNext = slot0._hammerRainClock + slot1
		slot0._bossSkillBusy = true
		slot0._bossSkillManualAnim = true

		clearPendingShots(slot0)
		setCastAnim(slot0, 1)
	end
	clearHammerRainCast = function(unit)
		unit._hammerRainCast = nil
		unit._bossSkillBusy = nil
		unit._bossSkillManualAnim = nil

		if isAlive(unit) and unit.anim then
			unit.anim.name = "idle"
			unit.anim.frame = 1
			unit.anim.t = 0
			unit.anim.reverse = nil
			unit.anim._desynced = true
		end
	end

	star_priestess = {}
	star_priestess.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Star Priestess" or slot1 == "별의 여사제" or slot1 == "별의 여사제 (Star Priestess)" or slot2 == "Star Priestess" or slot2 == "별의 여사제" or slot2 == "별의 여사제 (Star Priestess)"
	end
	star_priestess.update = function (unit, slot1, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10, slot11, slot13
		if not unit or not star_priestess.matches(slot1) or not isAlive(slot1) then
			return false
		end

		slot6 = false
		slot7 = ipairs
		slot9 = unit.allies or {}

		for slot10, slot11 in slot7(slot9) do
			if isAlive(slot11) and not slot11.isUndyingSoul and not slot11._venomMawSwallowed and not slot11._wastelandPiperCharm and not slot11._succubusCharm then
				slot6 = true

				break
			end
		end

		if not slot6 then
			if slot1._hammerRainCast then
				clearHammerRainCast(slot1)
			end

			return false
		end

		slot7 = math.max(0, tonumber(slot2) or 0)
		slot8 = math.max(0.1, tonumber(slot1.hammerRainCd) or cooldown)
		slot9 = math.max(1, math.floor(tonumber(slot1.hammerRainCount) or hammerCount))
		slot10 = math.max(0, tonumber(slot1.hammerRainSequenceDuration) or sequenceDuration)
		slot1._hammerRainClock = tonumber(slot1._hammerRainClock) or 0
		slot1._hammerRainNext = tonumber(slot1._hammerRainNext) or math.max(0.1, tonumber(slot1.hammerRainFirstDelay) or firstDelay)

		if slot5 then
			slot1._hammerRainClock = slot1._hammerRainClock + slot7
		end

		if not slot1._hammerRainCast then
			slot1._bossSkillBusy = nil
			slot1._bossSkillManualAnim = nil

			if slot5 and slot1._hammerRainNext <= slot1._hammerRainClock then
				beginHammerRain(slot1, slot8)

				return true
			end

			return false
		end

		slot1._bossSkillBusy = true
		slot1._bossSkillManualAnim = true

		clearPendingShots(slot1)

		if not slot5 then
			return true
		end

		slot11.t = (tonumber(slot11.t) or 0) + slot7

		setCastAnim(slot1, math.min(castFrames, 1 + math.floor(slot11.t / frameInterval + 1e-06)))

		slot13 = math.max(0.01, tonumber(slot1.hammerRainInterval) or hammerInterval)

		while slot11.nextHammer <= slot9 and slot11.t + 1e-06 >= slot11.nextHammer * slot13 do
			projectiles.spawn(unit, slot1, nil, slot11.nextHammer + (tonumber(slot11.regionOffset) or 0))

			slot11.nextHammer = slot11.nextHammer + 1
		end

		if math.max(slot10, slot9 * slot13, castFrames * frameInterval) <= slot11.t then
			clearHammerRainCast(slot1)
		end

		return true
	end
	star_priestess.drawAbove = function (unit)
		local effects = require("src.ui.effects").star_priestess

		if effects.hides() then
			return effects.drawAbove(unit)
		end
	end
	star_priestess.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		slot0._hammerRainCast = nil
		slot0._bossSkillBusy = nil
		slot0._bossSkillManualAnim = nil
	end
	star_priestess.constants = {
		DAMAGE_MUL = 0.9,
		FIRST_DELAY = 3,
		COOLDOWN = 5,
		HAMMER_COUNT = 8,
		HAMMER_INTERVAL = 0.375,
		SEQUENCE_DURATION = 3
	}
end

do
	local allyLaneWidth, beginFearStrike, beginFearStrikeCast, castAnimation, castFinalFrame, castTriggerFrame, clamp01, clearFearStrikeCast, clearPendingStates, combat, cooldown, damageMultiplier, drawGroundOverlay, drawRegionEdge, drawRegionGlow, drawRegionGradient, drawRegionShine, fadeCurve, fearDuration, fearStrikeDamage, firstDelay, frameDuration, groundPoint, groundRegionColors, groundTopInset, impactVfxDuration, isAlive, openStrike, regionHeight, roundToStep, setCastAnim, setColorWithAlpha, stampStrike, unitCenter
	firstDelay = 4
	cooldown = 6
	damageMultiplier = 0.8
	fearDuration = 1.8
	frameDuration = 0.08
	impactVfxDuration = 2.2
	groundTopInset = 48
	castAnimation = "attack2"
	castTriggerFrame = 15
	castFinalFrame = 20
	combat = require("src.game.combat").placement_area
	groundRegionColors = {
		void = {
			0.14,
			0.035,
			0.26
		},
		shadow = {
			0.43,
			0.24,
			0.92
		},
		violet = {
			0.66,
			0.19,
			1
		},
		mist = {
			0.89,
			0.38,
			1
		},
		core = {
			0.94,
			0.76,
			1
		}
	}
	clamp01 = function(slot0)
		return math.max(0, math.min(1, tonumber(slot0) or 0))
	end
	roundToStep = function(slot0, slot1)
		local slot2
		slot2 = math.max(1, tonumber(slot1) or 1)

		return math.floor((tonumber(slot0) or 0) / slot2 + 0.5) * slot2
	end
	setColorWithAlpha = function(slot0, slot1, slot2)
		slot0.setColor(slot1[1], slot1[2], slot1[3], clamp01(slot2))
	end
	regionHeight = function(slot0, slot1)
		return math.max(slot1 * 18, (slot0.maxY - slot0.minY) * 0.18)
	end
	fadeCurve = function(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot8
		slot8 = clamp01(math.min(slot2 - slot0.minY, slot0.maxY - slot4) / regionHeight(slot0, slot5))

		return slot8 * slot8 * (3 - 2 * slot8)
	end
	drawRegionGradient = function(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot11, slot12, slot13, slot14, slot15, slot16, slot19, slot20, slot21, slot22, slot23, slot24
		if slot4 <= 0.003 then
			return
		end

		slot6 = slot1[2]
		slot7 = slot1[2]

		for slot11 = 4, #slot1, 2 do
			slot6 = math.min(slot6, slot1[slot11])
			slot7 = math.max(slot7, slot1[slot11])
		end

		slot11 = slot7

		for slot11 = roundToStep(slot6, slot2), roundToStep(slot11, slot2) - slot2, slot2 do
			slot12 = slot11 + slot2 * 0.5
			slot13 = math.huge
			slot14 = -math.huge
			slot15 = #slot1 - 1

			for slot19 = 1, #slot1, 2 do
				slot20 = slot1[slot15]
				slot21 = slot1[slot15 + 1]
				slot22 = slot1[slot19]
				slot23 = slot1[slot19 + 1]

				if slot21 <= slot12 and slot12 < slot23 or slot23 <= slot12 and slot12 < slot21 then
					slot24 = slot20 + (slot22 - slot20) * (slot12 - slot21) / (slot23 - slot21)
					slot14 = math.max(slot14, slot24)
					slot13 = math.min(slot13, slot24)
				end

				slot15 = slot19
			end

			if slot13 < slot14 and roundToStep(slot13, slot2) < roundToStep(slot14, slot2) then
				setColorWithAlpha(slot0, slot3, slot4)
				slot0.rectangle("fill", slot13, slot11, slot14 - slot13, slot2)

				if slot5 and slot5 > 0 and slot14 - slot13 >= slot2 * 3 and math.floor(slot11 / slot2) % 3 ~= 0 then
					slot16 = math.max(slot2, roundToStep((slot14 - slot13) * 0.28, slot2))

					setColorWithAlpha(slot0, groundRegionColors.core, slot4 * slot5)
					slot0.rectangle("fill", roundToStep((slot13 + slot14 - slot16) * 0.5, slot2), slot11, slot16, slot2)
				end
			end
		end
	end
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and (tonumber(unit.hp) or 0) > 0
	end
	clearPendingStates = function(unit)
		if not unit then
			return
		end

		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._pendingJesterPrankHit = nil
		unit._pendingEnemyBasicHit = nil
		unit.shotPending = false
		unit.pendingTarget = nil
		unit.target = nil
		unit._meleeLoop = false
	end
	setCastAnim = function(unit, slot1)
		if not unit or not unit.anim then
			return
		end

		unit.anim.name = castAnimation
		unit.anim.frame = math.max(1, math.min(castFinalFrame, math.floor(tonumber(slot1) or 1)))
		unit.anim.t = 0
		unit.anim.reverse = nil
		unit.anim._desynced = true
	end
	groundPoint = function(slot0, target)
		local slot2, slot3, slot4
		slot2 = tonumber(slot0 and slot0.ui and slot0.ui.battle and slot0.ui.battle.allySize32) or 32

		if slot0 and type(slot0.entityGroundPoint) == "function" then
			slot3, slot4 = slot0:entityGroundPoint(target, slot2)

			if slot3 and slot4 then
				return slot3, slot4
			end
		end

		return tonumber(target and target.x) or 0, tonumber(target and target.y) or 0
	end
	allyLaneWidth = function(slot0)
		return math.max(1, math.floor((tonumber(slot0 and slot0.ui and slot0.ui.battle and slot0.ui.battle.allySize32) or 32) / 32 + 0.5))
	end
	drawGroundOverlay = function(slot0, slot1, slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11)
		local slot12, slot13, slot14, slot15, slot19, slot20, slot21, slot22, slot23, slot24, slot25, slot26, slot27, slot28, slot29, slot30, slot31, slot33
		slot12 = 72
		slot13 = math.max(slot8, slot4 - slot6)
		slot14 = math.max(slot8, slot5 - slot7)
		slot15 = (slot9 == 1 or slot9 == 5) and groundRegionColors.mist or (slot9 == 2 or slot9 == 4) and groundRegionColors.violet or groundRegionColors.shadow

		slot0.setBlendMode("add", "alphamultiply")

		for slot19 = 0, slot12 - 1 do
			if (slot19 + slot9 * 3) % 12 ~= 0 then
				slot20 = slot19 / slot12 * math.pi * 2
				slot21 = (slot19 + 0.92) / slot12 * math.pi * 2
				slot22 = ((slot19 * 3 + slot9 * 3) % 5 - 2) * slot8
				slot23 = (((slot19 + 1) * 3 + slot9 * 3) % 5 - 2) * slot8
				slot24 = roundToStep(slot2 + math.cos(slot20) * (slot4 + slot22), slot8)
				slot25 = roundToStep(slot3 + math.sin(slot20) * (slot5 + slot22 * 0.28), slot8)
				slot26 = roundToStep(slot2 + math.cos(slot21) * (slot4 + slot23), slot8)
				slot27 = roundToStep(slot3 + math.sin(slot21) * (slot5 + slot23 * 0.28), slot8)
				slot28 = roundToStep(slot2 + math.cos(slot21) * slot13, slot8)
				slot29 = roundToStep(slot3 + math.sin(slot21) * slot14, slot8)
				slot30 = roundToStep(slot2 + math.cos(slot20) * slot13, slot8)
				slot31 = roundToStep(slot3 + math.sin(slot20) * slot14, slot8)

				if slot8 <= math.abs(slot24 - slot26) + math.abs(slot25 - slot27) then
					slot33 = fadeCurve(slot1, math.min(slot24, slot26, slot30, slot28), math.min(slot25, slot27, slot31, slot29), math.max(slot24, slot26, slot30, slot28), math.max(slot25, slot27, slot31, slot29), slot8)

					if slot33 > 0.001 then
						drawRegionGradient(slot0, {
							slot24,
							slot25,
							slot26,
							slot27,
							slot28,
							slot29,
							slot30,
							slot31
						}, slot8, slot15, slot10 * slot33 * (0.78 + 0.22 * (math.sin(slot20) + 1) * 0.5) * (0.86 + 0.14 * math.sin(slot11 * 4 + slot19 * 0.7)), (slot19 + slot9) % 4 == 0 and 0.6 or nil)
					end
				end
			end
		end
	end
	drawRegionShine = function(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot15, slot16, slot17
		slot6 = 1 - clamp01(slot5 / 1.45)

		if slot6 <= 0.001 then
			return
		end

		slot7 = 0.55 + 0.45 * clamp01(slot5 / 0.24)
		slot8 = slot4 * 18
		slot15 = slot3 - slot1.minY - slot4 * 2
		slot9 = math.max(slot4 * 2, math.min(slot4 * 6, slot15, slot1.maxY - slot3 - slot4 * 2))
		slot10 = {}
		slot11 = 14

		for slot15 = 0, slot11 - 1 do
			slot16 = slot15 / slot11 * math.pi * 2
			slot17 = 0.78 + slot15 * 7 % 5 * 0.055
			slot10[#slot10 + 1] = roundToStep(slot2 + math.cos(slot16) * slot8 * slot7 * slot17, slot4)
			slot10[#slot10 + 1] = roundToStep(slot3 + math.sin(slot16) * slot9 * slot7 * slot17, slot4)
		end

		slot12 = fadeCurve(slot1, slot2 - slot8, slot3 - slot9, slot2 + slot8, slot3 + slot9, slot4)

		slot0.setBlendMode("alpha", "alphamultiply")

		slot16 = slot10

		drawRegionGradient(slot0, slot16, slot4, groundRegionColors.void, 0.3 * slot6 * slot12)

		for slot16 = 1, #slot10, 2 do
			slot10[slot16] = roundToStep(slot2 + (slot10[slot16] - slot2) * 0.52, slot4)
			slot10[slot16 + 1] = roundToStep(slot3 + (slot10[slot16 + 1] - slot3) * 0.62, slot4)
		end

		slot0.setBlendMode("add", "alphamultiply")
		drawRegionGradient(slot0, slot10, slot4, groundRegionColors.violet, 0.48 * slot6 * slot12, 0.35)
	end
	drawRegionGlow = function(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot9, slot10, slot11, slot14, slot15, slot16, slot17, slot18, slot19, slot20, slot23
		if slot5 >= 1.9 then
			return
		end

		slot9 = "alphamultiply"

		slot0.setBlendMode("add", slot9)

		for slot9 = 1, 24 do
			slot10 = slot5 - slot9 % 4 * 0.12
			slot11 = clamp01(slot10 / 0.92)
			slot14 = slot9 * 2.399963 + slot9 % 4 * 0.11
			slot15 = (12 + slot9 % 7 * 10) * slot4 * (1 - (1 - slot11) * (1 - slot11))
			slot16 = roundToStep(slot2 + math.cos(slot14) * slot15, slot4)
			slot17 = roundToStep(slot3 + math.sin(slot14) * slot15 * 0.24, slot4)
			slot18 = clamp01((math.sin(slot14) + 1) * 0.5)
			slot19 = slot4 * (2 + math.floor(slot18 * 2))
			slot20 = slot4 * (1 + math.floor(slot18 * 1.5))

			slot23 = clamp01(slot10 / 0.12) * (1 - clamp01((slot10 - 0.62) / 0.88)) * fadeCurve(slot1, slot16 - slot19, slot17 - slot20, slot16 + slot19, slot17 + slot20, slot4) * (0.82 + 0.18 * math.sin(slot10 * 5 + slot9 * 1.3)) * (slot9 % 4 == 0 and 0.8 or 0.58)

			if slot23 > 0.001 then
				drawRegionGradient(slot0, {
					slot16,
					slot17 - slot20,
					slot16 + slot19,
					slot17,
					slot16,
					slot17 + slot20,
					slot16 - slot19,
					slot17
				}, slot4, slot9 % 4 == 0 and groundRegionColors.mist or groundRegionColors.shadow, slot23, 0.85)
			end
		end
	end
	drawRegionEdge = function(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot10, slot14, slot15, slot16, slot17
		slot6 = math.max(math.abs(slot2 - slot1.minX), math.abs(slot2 - slot1.maxX))
		slot7 = math.max(math.abs(slot3 - slot1.minY), math.abs(slot3 - slot1.maxY))
		slot8 = math.max(slot4 * 8, math.sqrt(slot6 * slot6 + (slot7 / 0.22)^2) * 1.05)
		slot9 = math.max(slot4 * 4, slot8 * 0.22)
		slot10 = {
			0,
			0.15,
			0.3,
			0.45,
			0.6
		}
		slot14 = slot1

		drawRegionShine(slot0, slot14, slot2, slot3, slot4, slot5)

		for slot14 = 1, #slot10 do
			slot15 = slot5 - slot10[slot14]

			if slot15 >= 0 and slot15 < 1.55 then
				slot16 = clamp01(slot15 / 1.12)
				slot17 = slot16 * slot16 * (3 - 2 * slot16)

				drawGroundOverlay(slot0, slot1, slot2, slot3, slot4 * 7 + (slot8 - slot4 * 7) * slot17, slot4 * 3 + (slot9 - slot4 * 3) * slot17, slot4 * (10 - slot14 * 0.65), slot4 * (2.8 - slot14 * 0.18), slot4, slot14, clamp01(slot15 / 0.1) * (slot15 <= 0.64 and 1 or 1 - clamp01((slot15 - 0.64) / 0.91)) * (0.72 - slot14 * 0.045), slot5)
			end
		end

		drawRegionGlow(slot0, slot1, slot2, slot3, slot4, slot5)
	end
	beginFearStrike = function(slot0, target)
		local slot2, slot3, slot4, slot5
		if not slot0 then
			return
		end

		slot2 = dark_lord.getGroundRegions(slot0)

		if #slot2 <= 0 then
			return
		end

		slot3 = allyLaneWidth(slot0)
		slot4, slot5 = groundPoint(slot0, target)
		slot0._darkLordFearStrikeWaves = slot0._darkLordFearStrikeWaves or {}
		slot0._darkLordFearStrikeWaves[#slot0._darkLordFearStrikeWaves + 1] = {
			t = 0,
			fresh = true,
			dur = impactVfxDuration,
			x = roundToStep(slot4 + ((tonumber(target and target.facing) or -1) >= 0 and 1 or -1) * 14 * slot3, slot3),
			y = roundToStep(slot5 + 2 * slot3, slot3),
			regions = slot2
		}
	end
	unitCenter = function(unit)
		if unit.colX and unit.colY and unit.colW and unit.colH then
			return unit.colX + unit.colW * 0.5, unit.colY + unit.colH * 0.5
		end

		return tonumber(unit.x) or 0, tonumber(unit.y) or 0
	end
	fearStrikeDamage = function(unit, slot1, slot2)
		local slot4, slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13, slot14, slot15
		if not unit or not isAlive(slot1) then
			return false
		end

		slot6 = tonumber(slot1.darkLordFearStrikeDmgMul) or damageMultiplier
		slot5 = math.max(0, tonumber(slot1.darkLordFearStrikeFearDur) or fearDuration)
		slot4 = math.max(0, (tonumber(slot1.dmg) or 0) * slot6)
		slot6 = {}

		if slot4 > 0 and type(slot2) == "function" then
			slot7 = require("src.game.unit_abilities").dimensional_duel
			slot8 = ipairs
			slot10 = unit.allies or {}

			for slot11, slot12 in slot8(slot10) do
				if isAlive(slot12) and not slot7.separated(unit, slot1, slot12) then
					slot13 = tonumber(slot12.hp) or 0

					slot2(slot12, slot4, slot1, {
						area_damage = true,
						skillBig = true,
						hitFlashColor = {
							0.76,
							0.43,
							0.91,
							1
						}
					})

					slot6[#slot6 + 1] = slot12
					slot14 = tonumber(slot12.hp) or 0
					slot15 = math.max(1, tonumber(slot12.maxhp) or tonumber(slot12.hp) or 1)

					if slot5 > 0 and isAlive(slot12) and slot14 < slot13 and slot14 / slot15 <= 0.5 then
						slot12.fearT = math.max(tonumber(slot12.fearT) or 0, slot5)

						require("src.game.combat").spitecap.onDebuff(slot12, nil, "fearT")
						require("src.game.combat").piper_mask.guard(slot12)
					end
				end
			end
		end

		beginFearStrike(unit, slot1)
		stampStrike(unit, slot1, slot6)

		unit.hitStopT = math.max(tonumber(unit.hitStopT) or 0, 0.06)
		unit.cameraShake = {
			ampY = 2,
			t = 0,
			dur = 0.12
		}

		return true
	end
	beginFearStrikeCast = function(slot0, slot1)
		slot0._darkLordFearStrikeCast = {
			impactApplied = false,
			t = 0
		}
		slot0._darkLordFearStrikeNext = slot0._darkLordFearStrikeClock + slot1
		slot0._bossSkillBusy = true
		slot0._bossSkillManualAnim = true

		clearPendingStates(slot0)
		setCastAnim(slot0, 1)
	end
	clearFearStrikeCast = function(unit)
		unit._darkLordFearStrikeCast = nil
		unit._bossSkillBusy = nil
		unit._bossSkillManualAnim = nil

		if isAlive(unit) and unit.anim then
			unit.anim.name = "idle"
			unit.anim.frame = 1
			unit.anim.t = 0
			unit.anim.reverse = nil
			unit.anim._desynced = true
		end
	end

	dark_lord = {}
	dark_lord.getGroundRegions = function (slot0)
local slot1, slot5, slot6
		slot1 = {}
		slot6 = slot0

		for slot5, slot6 in ipairs(combat.regions(slot6, 0, groundTopInset)) do
			slot1[#slot1 + 1] = {
				minX = tonumber(slot6.minX) or 0,
				maxX = tonumber(slot6.maxX) or 0,
				minY = tonumber(slot6.minY) or 0,
				maxY = tonumber(slot6.maxY) or 0
			}
		end

		return slot1
	end
	dark_lord.getGroundFadeInset = function (slot0, slot1)
		return regionHeight(slot1, allyLaneWidth(slot0))
	end
	stampStrike = function (slot0, slot1, slot2)
local slot3, slot4, slot5, slot7, slot9, slot10, slot11, slot12, slot13, slot14, slot15
		slot3 = slot1._darkLordStrikeFx
		slot4 = slot0._darkLordFearStrikeWaves
		slot5 = slot4 and slot4[#slot4]

		if not slot3 or not slot5 or slot3.finished then
			return
		end

		slot3.reach = allyLaneWidth(slot0) * 8
		slot3.sy = slot5.y
		slot3.sx = slot5.x
		slot3.hitT = slot3.t or 0
		slot7 = ipairs
		slot9 = slot5.regions or {}

		for slot10, slot11 in slot7(slot9) do
			slot12 = math.max(math.abs(slot5.x - slot11.minX), math.abs(slot5.x - slot11.maxX))
			slot3.reach = math.max(slot3.reach, math.sqrt(slot12 * slot12 + (math.max(math.abs(slot5.y - slot11.minY), math.abs(slot5.y - slot11.maxY)) / 0.22)^2) * 1.05)
			slot3.band = slot3.band or {
				slot11.minY,
				slot11.maxY
			}
			slot3.band[2] = math.max(slot3.band[2], slot11.maxY)
			slot3.band[1] = math.min(slot3.band[1], slot11.minY)
		end

		for slot10, slot11 in ipairs(slot2) do
			slot12, slot13 = unitCenter(slot11)
			slot14, slot15 = groundPoint(slot0, slot11)
			slot3.hits[#slot3.hits + 1] = {
				x = slot12,
				y = slot13,
				footY = slot15
			}
		end
	end
	dark_lord.stampStrike = stampStrike
	openStrike = function (unit, target)
local slot2, slot3
		slot2 = target._darkLordStrikeFx

		if slot2 then
			slot2.finished = true
		end

		slot3 = {
			t = 0,
			kind = "dark_strike",
			owner = target,
			hits = {},
			dur = castFinalFrame * frameDuration + 1.6,
			face = (tonumber(target.facing) or -1) >= 0 and 1 or -1
		}
		target._darkLordStrikeFx = slot3
		unit.vfx = unit.vfx or {}
		unit.vfx[#unit.vfx + 1] = slot3
	end
	dark_lord.openStrike = openStrike
	dark_lord.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = tostring(unit.kind or "")
		slot2 = tostring(unit.skin or "")

		return slot1 == "Dark Lord" or slot1 == "암흑 군주" or slot1 == "암흑 군주 (Dark Lord)" or slot2 == "Dark Lord" or slot2 == "암흑 군주" or slot2 == "암흑 군주 (Dark Lord)"
	end
	dark_lord.update = function (slot0, slot1, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10
		if not slot0 or not dark_lord.matches(slot1) or not isAlive(slot1) then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = math.max(0.1, tonumber(slot1.darkLordFearStrikeCd) or cooldown)
		slot1._darkLordFearStrikeClock = tonumber(slot1._darkLordFearStrikeClock) or 0
		slot1._darkLordFearStrikeNext = tonumber(slot1._darkLordFearStrikeNext) or math.max(0.1, tonumber(slot1.darkLordFearStrikeFirstDelay) or firstDelay)

		if slot5 then
			slot1._darkLordFearStrikeClock = slot1._darkLordFearStrikeClock + slot6
		end

		if not slot1._darkLordFearStrikeCast then
			slot1._bossSkillBusy = nil
			slot1._bossSkillManualAnim = nil

			if slot5 and slot1._darkLordFearStrikeNext <= slot1._darkLordFearStrikeClock then
				beginFearStrikeCast(slot1, slot7)
				openStrike(slot0, slot1)

				return true
			end

			return false
		end

		slot1._bossSkillBusy = true
		slot1._bossSkillManualAnim = true

		clearPendingStates(slot1)

		if not slot5 then
			return true
		end

		slot8 = slot1._darkLordFearStrikeCast
		slot8.t = (tonumber(slot8.t) or 0) + slot6
		slot9 = math.max(0.01, tonumber(slot1.darkLordFearStrikeFrameDur) or frameDuration)
		slot10 = math.min(castFinalFrame, 1 + math.floor(slot8.t / slot9 + 1e-06))

		if castTriggerFrame <= slot10 and not slot8.impactApplied then
			slot10 = castTriggerFrame
		end

		setCastAnim(slot1, slot10)

		if castTriggerFrame <= slot10 and not slot8.impactApplied then
			slot8.impactApplied = true

			fearStrikeDamage(slot0, slot1, slot3)
		end

		if slot8.t >= slot9 * castFinalFrame then
			clearFearStrikeCast(slot1)
		end

		return true
	end
	dark_lord.updateWorld = function (slot0, slot1)
local slot2, slot3, slot4, slot6, slot7, slot8, slot9
		if not slot0 then
			return
		end

		slot2 = math.max(0, tonumber(slot1) or 0)
		slot3 = {}
		slot4 = ipairs
		slot6 = slot0._darkLordFearStrikeWaves or {}

		for slot7, slot8 in slot4(slot6) do
			slot9 = math.max(0.01, tonumber(slot8.dur) or impactVfxDuration)

			if slot8.fresh then
				slot8.fresh = nil
			else
				slot8.t = (tonumber(slot8.t) or 0) + slot2
			end

			if slot9 > (tonumber(slot8.t) or 0) then
				slot3[#slot3 + 1] = slot8
			end
		end

		slot0._darkLordFearStrikeWaves = slot3
	end
	dark_lord.drawBehind = function (slot0)
local slot1, slot2, slot3, slot7, slot8, slot10, slot11, slot12, slot13, slot15, slot16, slot17, slot18, slot19, slot21, slot22, slot23, slot24, slot25, slot26
		if not slot0 or not love or not love.graphics then
			return
		end

		slot1 = love.graphics
		slot2 = slot0._darkLordFearStrikeWaves or {}

		if #slot2 <= 0 then
			return
		end

		slot3 = allyLaneWidth(slot0)

		slot1.push("all")
		slot1.setShader()

		slot7 = "alphamultiply"

		slot1.setBlendMode("alpha", slot7)

		for slot7, slot8 in ipairs(slot2) do
			slot10 = math.min(math.max(0.01, tonumber(slot8.dur) or impactVfxDuration), math.max(0, tonumber(slot8.t) or 0))
			slot11 = tonumber(slot8.x) or 0
			slot12 = tonumber(slot8.y) or 0
			slot13 = ipairs
			slot15 = slot8.regions or {}

			for slot16, slot17 in slot13(slot15) do
				slot18 = math.floor((tonumber(slot17.minX) or 0) + 0.5)
				slot19 = math.floor((tonumber(slot17.minY) or 0) + 0.5)
				slot21 = math.max(0, math.ceil((tonumber(slot17.maxY) or slot19) - slot19))

				if math.max(0, math.ceil((tonumber(slot17.maxX) or slot18) - slot18)) > 0 and slot21 > 0 then
					slot22, slot23 = slot1.transformPoint(slot18, slot19)
					slot24, slot25 = slot1.transformPoint(slot18, slot19 + slot21)

					slot1.push("all")
					slot26 = slot1.getCanvas()
					slot1.intersectScissor(0, slot23, slot26 and slot26:getWidth() or slot1.getWidth(), math.max(0, slot25 - slot23))
					drawRegionEdge(slot1, slot17, slot11, slot12, slot3, slot10)
					slot1.pop()
				end
			end
		end

		slot1.pop()
	end
	dark_lord.afterBasicAttackHit = function (unit, target, slot2)
local slot3, slot4, slot5, slot6
		if not unit or not target or not slot2 then
			return false
		end

		slot3, slot4 = unitCenter(slot2)
		slot5, slot6 = groundPoint(unit, slot2)
		unit.vfx = unit.vfx or {}
		unit.vfx[#unit.vfx + 1] = {
			t = 0,
			dur = 0.7,
			kind = "dark_slash",
			owner = target,
			x = slot3,
			y = slot4,
			footY = slot6,
			bx = tonumber(target.x) or 0,
			by = tonumber(target.y) or 0,
			side = (tonumber(slot2.x) or 0) >= (tonumber(target.x) or 0) and 1 or -1,
			face = (tonumber(target.facing) or -1) >= 0 and 1 or -1
		}

		return false
	end
	dark_lord.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		local strikeFx = slot0._darkLordStrikeFx

		if strikeFx and not strikeFx.hitT then
			strikeFx.finished = true
		end

		slot0._darkLordFearStrikeCast = nil
		slot0._bossSkillBusy = nil
		slot0._bossSkillManualAnim = nil
	end
	dark_lord.constants = {
		FIRST_DELAY = 4,
		COOLDOWN = 6,
		DAMAGE_MULTIPLIER = 0.8,
		FEAR_DURATION = 1.8,
		FRAME_DURATION = 0.08,
		CAST_ANIMATION = "attack2",
		CAST_TRIGGER_FRAME = 15,
		CAST_FINAL_FRAME = 20,
		IMPACT_VFX_DURATION = 2.2,
		GROUND_TOP_INSET = 48
	}
end

do
	local attackFrameCount, castFrameCount, clearPendingStates, copySkillState, defaultAnimFrame, doomDragonNames, doomSkillNames, frameDuration, isAlive, isSkillActive, pendingShotFields, setAnimDesync, vfxFrames, vfxSpeed
	doomDragonNames = {
		["파멸 드래곤 (Doom Dragon)"] = true,
		["파멸 드래곤"] = true,
		["Doom Dragon"] = true
	}
	attackFrameCount = 4
	castFrameCount = 16
	frameDuration = 0.08
	vfxFrames = 9
	vfxSpeed = 0.12
	defaultAnimFrame = 3
	pendingShotFields = {
		"_pendingTwinBolt",
		"_pendingTripleShot",
		"_pendingPrecisionShot",
		"_pendingHeadshot"
	}
	doomSkillNames = {
		PrecisionShot = true,
		TripleShot = true,
		TwinBolt = true,
		Headshot = true
	}
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and not unit._venomMawSwallowed and not unit.isUndyingSoul and (tonumber(unit.hp) or 0) > 0
	end
	isSkillActive = function(unit)
		return unit and (unit.state == "casting" or unit.state == "precast" or unit.state == "active" or unit.active == true) or false
	end
	copySkillState = function(unit, slot1)
		local slot2, slot6, slot7
		slot2 = unit.skill or {}
		slot1.skill = unit.skill
		slot1.inProgress = isSkillActive(slot2)
		slot1.ready = slot2.ready == true
		slot1.cdT = tonumber(slot2.cdT) or 0
		slot1.initialized = slot2._initDelayApplied == true
		slot1.pending = slot1.pending or {}

		for slot6, slot7 in ipairs(pendingShotFields) do
			slot1.pending[slot7] = unit[slot7]
		end
	end
	clearPendingStates = function(unit)
		unit._meleeLoop = nil
		unit.shotPending = false
		unit.pendingTarget = nil
		unit._pendingEnemyBasicHit = nil
		unit._pendingGoblinHit = nil
		unit._pendingHowlHit = nil
		unit._pendingOrcHit = nil
	end
	setAnimDesync = function(unit, slot1, slot2)
		unit.anim = unit.anim or {}
		unit.anim.t = 0
		unit.anim.frame = slot2
		unit.anim.name = slot1
		unit.anim._desynced = true
		unit.anim.reverse = nil
	end

	doom_dragon = {}
	doom_dragon.matches = function (unit)
		return unit ~= nil and (doomDragonNames[unit.kind] == true or doomDragonNames[unit.skin] == true)
	end
	doom_dragon.observeSkillUse = function (unit)
local slot1, slot2, slot3, slot7, slot8
		if not (unit and unit.doomDragonBurn) then
			return false
		end

		slot1 = unit.doomDragonBurn
		slot2 = unit.skill or {}
		slot3 = false

		if slot1.skill == unit.skill then
			slot3 = not slot1.inProgress and isSkillActive(slot2) or not slot1.inProgress and slot1.ready and slot2.ready == false

			if not slot1.inProgress and slot1.initialized and not doomSkillNames[slot2.kind] and (tonumber(slot2.cdT) or 0) >= 0 and (tonumber(slot2.cdT) or 0) < slot1.cdT - 1e-06 then
				slot3 = true
			end

			for slot7, slot8 in ipairs(pendingShotFields) do
				if unit[slot8] and unit[slot8] ~= slot1.pending[slot8] then
					slot3 = true
				end
			end
		end

		if slot3 then
			unit.doomDragonBurn = nil

			return true
		end

		copySkillState(unit, slot1)

		return false
	end
	doom_dragon.applyBurn = function (slot0, slot1)
local slot2
		if require("src.game.combat").status_effects.blindMiss(slot1) then
			return
		end

		if not isAlive(slot0) then
			return
		end

		slot2 = {
			tickT = 0,
			t = 4,
			visualT = 0,
			source = slot1,
			tickDamage = math.max(0, math.floor((tonumber(slot1.dmg) or 0) * 0.25 + 0.5))
		}

		copySkillState(slot0, slot2)

		slot0.doomDragonBurn = slot2

		require("src.game.combat").spitecap.onDebuff(slot0, nil, "doomDragonBurn")
	end
	doom_dragon.findTarget = function (unit, slot1)
local slot2, slot3, slot4, slot5, slot6, slot7, slot8
		slot2 = slot1 and slot1.target

		if not isAlive(slot1) or not isAlive(slot2) or slot2.side ~= "ally" then
			return
		end

		if require("src.game.unit_abilities").dimensional_duel.separated(unit, slot1, slot2) then
			return
		end

		slot3 = false
		slot4 = ipairs
		slot6 = unit.allies or {}

		for slot7, slot8 in slot4(slot6) do
			if slot8 == slot2 then
				slot3 = true

				break
			end
		end

		if not slot3 then
			return
		end

		slot5 = (slot2.x or 0) - (slot1.x or 0)
		slot6 = ((slot2.y or 0) - (slot1.y or 0)) / math.max(0.1, math.min(1, tonumber(unit.ui and unit.ui.battle and unit.ui.battle.rangeEllipseYScale) or 0.5))

		if slot5 * slot5 + slot6 * slot6 <= math.max(1, tonumber(slot1.distance) or 60)^2 then
			return slot2
		end
	end
	doom_dragon.markerPoint = function (slot0, target)
local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot13, slot17, slot18, slot19, slot20, slot21
		slot2 = slot0.assets and slot0.assets.units
		slot3 = slot2 and (slot2[target.skin] or slot2[target.kind] or slot2["Doom Dragon"])

		if not slot3 then
			return
		end

		if not slot3._doomDragonMouthMarker then
			if not slot3.quads or not slot3.quads.attack2 or not slot3.quads.attack2[attackFrameCount] or not slot3.imageData then
				return
			end

			slot5 = slot3.quads.attack2[attackFrameCount]
			slot6, slot7, slot8, slot9 = slot5:getViewport()

			for slot13 = 0, slot9 - 1 do
				for slot17 = 0, slot8 - 1 do
					slot18, slot19, slot20, slot21 = slot3.imageData:getPixel(slot6 + slot17, slot7 + slot13)

					if slot21 > 0 and math.floor(slot18 * 255 + 0.5) == 37 and math.floor(slot19 * 255 + 0.5) == 35 and math.floor(slot20 * 255 + 0.5) == 34 then
						slot4 = {
							x = slot17 + 0.5,
							y = slot13 + 0.5
						}

						break
					end
				end

				if slot4 then
					break
				end
			end

			if not slot4 then
				return
			end

			slot3._doomDragonMouthMarker = slot4
		end

		slot6 = math.max(1, math.floor((tonumber(slot0.ui and slot0.ui.battle and slot0.ui.battle.allySize32) or 32) / 32 + 0.5)) * (tonumber(target.enlargeScale) or 1)

		if _G.Render2 and _G.Render2.getUnitVisualScale then
			slot6 = slot6 * _G.Render2.getUnitVisualScale(target, slot5)
		end

		slot7 = (tonumber(target.facing) or -1) < 0 and -1 or 1

		return (target.x or 0) + (slot4.x - slot3.frameW / 2) * slot6 * slot7, (target.y or 0) + (slot4.y - slot3.frameH / 2) * slot6, slot6, slot7
	end
	doom_dragon.releaseOnDeath = function (slot0)
		slot0._doomDragonCast = nil
		slot0._bossSkillManualAnim = nil
		slot0._bossSkillBusy = nil
	end
	doom_dragon.update = function (unit, slot1, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10, slot11, slot12
		if not doom_dragon.matches(slot1) or not isAlive(slot1) then
			return false
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot1._doomDragonClock = tonumber(slot1._doomDragonClock) or 0
		slot1._doomDragonNext = tonumber(slot1._doomDragonNext) or 4

		if slot5 then
			slot1._doomDragonClock = slot1._doomDragonClock + slot6
		end

		if not slot1._doomDragonCast then
			if not slot5 or slot1._doomDragonClock + 1e-06 < slot1._doomDragonNext then
				return false
			end

			if not doom_dragon.findTarget(unit, slot1) or not doom_dragon.markerPoint(unit, slot1) then
				return false
			end

			slot1._doomDragonCast = {
				t = 0,
				target = slot8
			}
			slot1._doomDragonNext = slot1._doomDragonClock + 7
			slot1.facing = (slot8.x or 0) >= (slot1.x or 0) and 1 or -1
			slot1._bossSkillManualAnim = true
			slot1._bossSkillBusy = true

			clearPendingStates(slot1)
			setAnimDesync(slot1, "attack2", 1)

			return true
		end

		slot1._bossSkillManualAnim = true
		slot1._bossSkillBusy = true

		clearPendingStates(slot1)

		if not slot5 then
			return true
		end

		slot7 = slot1._doomDragonCast
		slot7.t = slot7.t + slot6
		slot8 = math.min(castFrameCount, 1 + math.floor(slot7.t / frameDuration + 1e-06))

		setAnimDesync(slot1, "attack2", slot8)

		if attackFrameCount <= slot8 and not slot7.fired then
			slot9, slot10, slot11, slot12 = doom_dragon.markerPoint(unit, slot1)

			if slot9 then
				unit.vfx = unit.vfx or {}
				unit.vfx[#unit.vfx + 1] = {
					_damagePending = true,
					originY = 19.5,
					originX = 11.5,
					sprite = "DoomDragonSkill",
					t = 0,
					kind = "doom_dragon_burn",
					x = slot9,
					y = slot10,
					scale = slot11,
					facing = slot12,
					owner = slot1,
					target = slot7.target,
					attack = tonumber(slot1.dmg) or 0,
					anim = {
						t = 0,
						frame = 1,
						name = "doom_burn",
						loop = false,
						frames = vfxFrames,
						speed = vfxSpeed
					}
				}
			end

			slot7.fired = true
		end

		if slot7.t + 1e-06 >= castFrameCount * frameDuration then
			doom_dragon.releaseOnDeath(slot1)
			setAnimDesync(slot1, "idle", 1)
		end

		return true
	end
	doom_dragon.consumeEffectDamage = function (unit, slot1, slot2)
local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13
		if not slot1 or slot1.kind ~= "doom_dragon_burn" or not slot1._damagePending or not slot1.anim or defaultAnimFrame > slot1.anim.frame then
			return false
		end

		slot1._damagePending = false
		slot3 = slot1.target
		slot4 = slot1.owner

		if not isAlive(slot1.owner) or not slot3 or type(slot2) ~= "function" then
			return false
		end

		slot5 = {}
		slot6 = math.max(0, tonumber(slot4.doomBurnSplashRadius) or 55)
		slot7 = require("src.game.unit_abilities").dimensional_duel
		slot8 = ipairs
		slot10 = unit.allies or {}

		for slot11, slot12 in slot8(slot10) do
			slot13 = ((slot12.x or 0) - (slot3.x or 0))^2 + ((slot12.y or 0) - (slot3.y or 0))^2

			if slot12 ~= slot3 and slot12.side == "ally" and isAlive(slot12) and not slot7.separated(unit, slot4, slot12) and slot13 <= slot6 * slot6 then
				slot5[#slot5 + 1] = {
					target = slot12,
					d2 = slot13,
					index = slot11
				}
			end
		end

		table.sort(slot5, function (slot0, slot1)
			if slot0.d2 == slot1.d2 then
				return slot0.index < slot1.index
			end

			return slot0.d2 < slot1.d2
		end)
		;(function (unit, slot1, slot2)
			if not isAlive(unit) then
				return
			end

			if (tonumber(slot2(unit, math.max(0, math.floor(slot1.attack * slot1 + 0.5)), slot4, {
				area_damage = true,
				skillDamage = true,
				skillBig = slot2,
				hitFlashColor = {
					1,
					0.47,
					0.12
				}
			})) or 0) > 0 then
				doom_dragon.applyBurn(unit, slot4)

				slot1._doomImpactAt = slot1._doomImpactAt or slot1.t or 0
				slot1._doomImpactTargets = slot1._doomImpactTargets or {}
				slot1._doomImpactTargets[#slot1._doomImpactTargets + 1] = {
					x = unit.colX and unit.colX + (unit.colW or 0) * 0.5 or unit.x or 0,
					y = unit.colY and unit.colY + (unit.colH or 0) * 0.5 or unit.y or 0,
					width = unit.colW or 24 * (slot1.scale or 1),
					height = unit.colH or 28 * (slot1.scale or 1)
				}
			end
		end)(slot3, 1.4, true)

		slot12 = 3

		for slot12 = 1, math.min(slot12, #slot5) do
			slot8(slot5[slot12].target, 0.7, false)
		end

		if slot1._doomImpactAt then
			unit.hitStopT = math.max(tonumber(unit.hitStopT) or 0, 0.055)
			slot9 = unit.cameraShake

			if (tonumber(slot9 and slot9.ampY) or 0) * (unit.cameraShake and math.max(0, 1 - (slot9.t or 0) / math.max(0.001, slot9.dur or 0.2)) or 0) < 3 then
				unit.cameraShake = {
					ampY = 3,
					t = 0,
					dur = 0.2
				}
			end
		end

		return true
	end
	doom_dragon.updateBurns = function (unit, slot1, slot2)
local slot3, slot4, slot6, slot7, slot8, slot9, slot10
		slot3 = math.max(0, tonumber(slot1) or 0)
		slot4 = ipairs
		slot6 = unit.allies or {}

		for slot7, slot8 in slot4(slot6) do
			doom_dragon.observeSkillUse(slot8)

			if slot8.doomDragonBurn then
				slot9 = slot8.doomDragonBurn

				if not not isAlive(slot8) then
					slot10 = math.min(slot3, math.max(0, slot9.t))
					slot9.t = math.max(0, slot9.t - slot3)
					slot9.visualT = slot9.visualT + slot10
					slot9.tickT = slot9.tickT + slot10

					while slot9.tickT + 1e-06 >= 1 and isAlive(slot8) do
						slot9.tickT = math.max(0, slot9.tickT - 1)

						slot2(slot8, slot9.tickDamage, slot9.source, {
							burn = true,
							noHitShake = true,
							dot = true,
							hitFlashColor = {
								1,
								0.47,
								0.12
							}
						})
					end

					if slot9.t <= 0 then
						slot8.doomDragonBurn = nil
					end
				else
					slot8.doomDragonBurn = nil
				end
			end
		end
	end
	doom_dragon.drawAbove = function (unit)
local slot1, slot2, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot13
		slot1 = require("src.ui.effects").doom_dragon_fx
		slot2 = ipairs
		slot4 = unit.enemies or {}

		for slot5, slot6 in slot2(slot4) do
			slot7 = slot6._doomDragonCast

			if slot7 and not slot7.fired and isAlive(slot6) then
				slot8, slot9, slot10, slot11 = doom_dragon.markerPoint(unit, slot6)

				if slot8 then
					slot13 = ({
						{
							-9,
							-7
						},
						{
							-7,
							-6
						},
						{
							-3,
							-2
						}
					})[math.max(1, math.min(3, slot6.anim and slot6.anim.frame or 1))]

					slot1.drawCharge(slot8 + slot13[1] * slot10 * slot11, slot9 + slot13[2] * slot10, slot10, slot11, slot7.t / ((attackFrameCount - 1) * frameDuration))
				end
			end
		end

		slot2 = ipairs
		slot4 = unit.vfx or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6.kind == "doom_dragon_burn" then
				slot1.drawEffect(slot6, unit)
			end
		end
	end
end

do
	local framesByKind, framesFor, maxFrameByKind
	maxFrameByKind = {
		["Space Knight"] = 5,
		["우주 기사"] = 5,
		["우주 기사 (Space Knight)"] = 5,
		["우주 암살자"] = 5,
		["우주 암살자 (Space Assassin)"] = 5,
		["Skeleton Dragon"] = 4,
		["수정 근위병 (Crystal Guard)"] = 4,
		["수정 근위병"] = 4,
		["Crystal Guard"] = 4,
		["해골 드래곤 (Skeleton Dragon)"] = 4,
		["해골 드래곤"] = 4,
		["Space Assassin"] = 5,
		["암흑 군주 (Dark Lord)"] = 6,
		["암흑 군주"] = 6,
		["Dark Lord"] = 6,
		["마왕 (Demon Lord)"] = 4,
		["마왕"] = 4,
		["Demon Lord"] = 4,
		["우주 기병 (Space Cavalry)"] = 5,
		["우주 기병"] = 5,
		["Space Cavalry"] = 5,
		["별빛 성기사 (Starlight Paladin)"] = 5,
		["별빛 성기사"] = 5,
		["Starlight Paladin"] = 5,
		["우주 수호자 (Space Guardian)"] = 5,
		["우주 수호자"] = 5,
		["Space Guardian"] = 5,
		["Twin Star Lords 2"] = 3,
		["쌍성 군주 (Twin Star Lords)"] = 3,
		["쌍성 군주"] = 3,
		["Twin Star Lords"] = 3,
		["파멸 드래곤 (Doom Dragon)"] = 5,
		["파멸 드래곤"] = 5,
		["Doom Dragon"] = 5
	}
	framesByKind = {
		["Crescent Raider"] = {
			attack2 = 4,
			attack = 3
		},
		["초승달 약탈자"] = {
			attack2 = 4,
			attack = 3
		},
		["초승달 약탈자 (Crescent Raider)"] = {
			attack2 = 4,
			attack = 3
		}
	}
	framesFor = function(unit)
		if not unit then
			return nil
		end

		return framesByKind[unit.kind] or framesByKind[unit.skin]
	end

	basic_attack_frames = {}
	basic_attack_frames.get = function (unit)
		if not unit then
			return nil
		end

		return maxFrameByKind[unit.kind] or maxFrameByKind[unit.skin]
	end
	basic_attack_frames.hasAlternating = function (slot0)
		return framesFor(slot0) ~= nil
	end
	basic_attack_frames.takeAlternating = function (slot0)
local slot1, slot2
		slot1 = framesFor(slot0)

		if not slot1 then
			return nil
		end

		slot2 = slot0._enemyBasicLastAttackAnim == "attack" and "attack2" or "attack"
		slot0._enemyBasicLastAttackAnim = slot2

		return slot1[slot2], slot2
	end
end

do
	local aimBarrierAtTarget, barrierDamageFrac, barrierFlashDuration, barrierHitDuration, clearBarrierState, poseBarrier, twinHealthMetatable, wavePhaseDuration, waveSegmentDuration
	barrierHitDuration = 0.18
	waveSegmentDuration = 6
	wavePhaseDuration = 3
	barrierDamageFrac = 0.35
	barrierFlashDuration = 0.18 * 2
	clearBarrierState = function(unit)
		unit._twinStarBarrierActive = nil
		unit._twinStarBarrierPosing = nil
		unit._twinStarBarrierFacing = nil
		unit._twinStarBarrierHitT = nil
		unit._twinStarBarrierHitFresh = nil
		unit._bossSkillBusy = nil
		unit._bossSkillManualAnim = nil

		if unit.anim and unit.anim.name == "shield" and not unit.dying then
			unit.anim.t = 0
			unit.anim.frame = 1
			unit.anim.name = "idle"
		end
	end
	aimBarrierAtTarget = function(unit, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot8, slot9, slot10, slot11, slot12, slot13
		slot2 = require("src.game.combat").stage6_rift
		slot3 = function (unit)
			return unit and unit.alive and not unit.dying and (tonumber(unit.hp) or 0) > 0 and not unit._venomMawSwallowed and unit.side ~= "enemy" and slot2.targetAllowed(unit, slot1, unit)
		end
		slot4 = slot3(slot1.target) and slot1.target or nil

		if not slot4 then
			slot5 = math.huge
			slot6 = ipairs
			slot8 = unit.allies or {}

			for slot9, slot10 in slot6(slot8) do
				if slot3(slot10) then
					slot11 = (slot10.x or 0) - (slot1.x or 0)
					slot12 = (slot10.y or 0) - (slot1.y or 0)
					slot13 = slot11 * slot11 + slot12 * slot12

					if slot5 > slot13 then
						slot5 = slot13
						slot4 = slot10
					end
				end
			end
		end

		slot5 = (tonumber(slot1.facing) or -1) < 0 and -1 or 1
		slot6 = (slot4 and slot4.x or 0) - (slot1.x or 0)

		if slot4 and math.abs(slot6) > 0.05 then
			slot5 = slot6 < 0 and -1 or 1
		end

		slot1._twinStarBarrierFacing = slot5
		slot1.facing = slot5
	end
	poseBarrier = function(unit, slot1, slot2)
		unit.facing = unit._twinStarBarrierFacing or unit.facing or -1
		unit._twinStarBarrierActive = slot2 or nil
		unit._twinStarBarrierPosing = true
		unit._bossSkillBusy = true
		unit._bossSkillManualAnim = true
		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._meleeLoop = false
		unit.shotPending = false
		unit.pendingTarget = nil

		if unit.anim then
			unit.anim.name = "shield"
			unit.anim.frame = slot1
			unit.anim.t = 0
			unit.anim.reverse = nil
		end
	end
	twinHealthMetatable = {
		__index = function (slot0, slot1)
			if slot1 == "hp" or slot1 == "maxhp" then
				return slot0._twinStarHealth[slot1]
			end
		end,
		__newindex = function (slot0, slot1, slot2)
		local slot3
			if slot1 == "hp" or slot1 == "maxhp" then
				slot3 = slot0._twinStarHealth

				if slot1 == "hp" and slot3.dead then
					slot2 = 0
				end

				slot3[slot1] = slot2
			else
				rawset(slot0, slot1, slot2)
			end
		end
	}

	twin_star_lords = {}
	twin_star_lords.matches = function (unit)
local slot1, slot2
		if not unit then
			return false
		end

		slot1 = unit.kind
		slot2 = unit.skin

		return unit._twinStarHealth ~= nil or slot1 == "Twin Star Lords" or slot1 == "쌍성 군주" or slot1 == "쌍성 군주 (Twin Star Lords)" or slot2 == "Twin Star Lords 2" or slot2 == "쌍성 군주 (Twin Star Lords)"
	end
	twin_star_lords.notifyEnemyDamaged = function (slot0, slot1, slot2)
		if not slot0 or not slot0._twinStarBarrierActive or (tonumber(slot2) or 0) <= 0 then
			return false
		end

		slot0._twinStarBarrierHitT = barrierHitDuration
		slot0._twinStarBarrierHitFresh = true
		slot0.hitFlash = nil
		slot0.poisonHitFlash = nil
		slot0.bleedHitFlash = nil

		poseBarrier(slot0, 6, true)
		require("src.ui.effects").twin_star_barrier.emit(slot0)

		return true
	end
	twin_star_lords.modifyDamageToEnemy = function (slot0, slot1, slot2, slot3)
		if slot3 and slot3.twinStarDamageAlreadyReduced then
			return slot1
		end

		if slot0 and slot0._twinStarBarrierActive then
			return (tonumber(slot1) or 0) * barrierDamageFrac
		end

		return tonumber(slot1) or 0
	end
	twin_star_lords.updateWorld = function (unit, slot1)
local slot2, slot3, slot4, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot16, slot17
		if not unit then
			return
		end

		slot2 = math.max(0, tonumber(slot1) or 0)

		if (tonumber(unit.timeStopT) or 0) > 0 or unit._judgementIntroLockActive then
			slot2 = 0
		end

		slot3 = {}
		slot4 = ipairs
		slot6 = unit.enemies or {}

		for slot7, slot8 in slot4(slot6) do
			require("src.ui.effects").twin_star_barrier.update(slot8, slot2)

			if slot8._twinStarHealth then
				slot9 = slot8._twinStarHealth

				if not slot3[slot9] and not slot9.dead then
				slot3[slot9] = true
				slot9.barrierClock = (slot9.barrierClock or 0) + slot2
				slot10 = math.floor((slot9.barrierClock + 1e-06) / waveSegmentDuration)
				slot11 = slot9.barrierClock - slot10 * waveSegmentDuration
				slot12 = slot10 > 0 and slot9.barrierClock - slot10 * waveSegmentDuration < barrierFlashDuration + wavePhaseDuration + barrierHitDuration - 1e-06 and (slot10 - 1) % #slot9.members + 1 or nil

				for slot16, slot17 in ipairs(slot9.members) do
					if slot16 == slot12 and slot17.alive and not slot17.dying and (tonumber(slot17.hp) or 0) > 0 then
						if not slot17._twinStarBarrierPosing then
							aimBarrierAtTarget(unit, slot17)
						end

						if slot11 < barrierFlashDuration - 1e-06 then
							poseBarrier(slot17, math.min(2, 1 + math.floor(math.max(0, slot11) / barrierHitDuration + 1e-06)), false)
						elseif slot11 < barrierFlashDuration + wavePhaseDuration - 1e-06 then
							if slot17._twinStarBarrierHitFresh then
								slot17._twinStarBarrierHitFresh = nil
							else
								slot17._twinStarBarrierHitT = math.max(0, (slot17._twinStarBarrierHitT or 0) - slot2)
							end

							slot17.hitFlash = nil
							slot17.poisonHitFlash = nil
							slot17.bleedHitFlash = nil

							poseBarrier(slot17, (slot17._twinStarBarrierHitT or 0) > 0 and 6 or 3, true)
						else
							slot17._twinStarBarrierHitT = nil
							slot17._twinStarBarrierHitFresh = nil
							slot17.hitFlash = nil
							slot17.poisonHitFlash = nil
							slot17.bleedHitFlash = nil

							poseBarrier(slot17, 7, false)
						end
					elseif slot17._twinStarBarrierPosing then
						clearBarrierState(slot17)
					end
				end
				end
			end
		end
	end
	twin_star_lords.releaseOnDeath = function (slot0)
		clearBarrierState(slot0)

		slot0._twinStarBarrierSparks = nil
	end
	twin_star_lords.drawAbove = function (slot0)
		require("src.ui.effects").twin_star_barrier.drawAbove(slot0)
		require("src.ui.effects").twin_star_lords.drawAbove(slot0)
	end
	twin_star_lords.linkPair = function (unit, slot1)
local slot6, slot7
		if not unit or not slot1 or unit == slot1 then
			return nil
		end

		if unit._twinStarHealth or slot1._twinStarHealth then
			return nil
		end

		assert(getmetatable(unit) == nil and getmetatable(slot1) == nil, "Twin Star Lords must be plain runtime entities before linking")

		local slot2 = {
			barrierClock = 0,
			hp = unit.hp,
			maxhp = unit.maxhp,
			members = {
				unit,
				slot1
			}
		}

		for slot6, slot7 in ipairs(slot2.members) do
			slot7._twinStarHealth = slot2

			rawset(slot7, "hp", nil)
			rawset(slot7, "maxhp", nil)
			setmetatable(slot7, twinHealthMetatable)
		end

		return slot2
	end
	twin_star_lords.linkWave = function (unit)
local slot1, slot2, slot4, slot5, slot6
		slot1 = nil
		slot2 = ipairs
		slot4 = unit.enemies or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6.kind == "Twin Star Lords" and slot6._waveSpawnEnemy and slot6.alive and not slot6.dying and not slot6._twinStarHealth then
				if slot1 then
					return twin_star_lords.linkPair(slot1, slot6)
				end

				slot1 = slot6
			end
		end
	end
	twin_star_lords.finishDeath = function (slot0, slot1)
local slot2, slot6, slot7
		slot2 = slot0 and slot0._twinStarHealth

		if not slot2 or slot2.dead then
			return
		end

		slot2.dead = true
		slot2.hp = 0

		for slot6, slot7 in ipairs(slot2.members) do
			if slot7 ~= slot0 and slot7.alive and not slot7.dying then
				slot1(slot7)
			end
		end
	end
end

do
	local applyScaleVerdict, clearPendingStates, clearScaleState, isAlive, scaleFallDuration, scaleFrameDuration, scaleLiftDuration, scaleLiftHeight, setAnimDesync, verdictKnockback
	scaleLiftDuration = 0.6
	scaleFrameDuration = 0.22
	scaleFallDuration = 0.5
	scaleLiftHeight = 14
	verdictKnockback = 44
	isAlive = function(unit)
		return unit and unit.alive and not unit.dying and (tonumber(unit.hp) or 0) > 0 and not unit.isUndyingSoul and not unit._venomMawSwallowed
	end
	setAnimDesync = function(unit, slot1, slot2)
		unit.anim = unit.anim or {}
		unit.anim.t = 0
		unit.anim.frame = slot2
		unit.anim.name = slot1
		unit.anim._desynced = true
		unit.anim.reverse = nil
		unit.facing = unit._starJudgeScaleFacing or unit.facing or -1
	end
	clearPendingStates = function(unit)
		unit.pendingTarget = nil
		unit.shotPending = false
		unit._pendingEnemyBasicHit = nil
		unit._meleeLoop = false
		unit._pendingGoblinHit = nil
	end
	clearScaleState = function(slot0)
		slot0._starJudgeScaleLift = nil
		slot0._starJudgeScaleState = nil
		slot0._starJudgeScaleFacing = nil
		slot0._starJudgeScaleAirborne = nil
		slot0._bossSkillManualAnim = nil
		slot0._bossSkillBusy = nil

		clearPendingStates(slot0)

		if isAlive(slot0) then
			setAnimDesync(slot0, "idle", 1)
		end
	end
	applyScaleVerdict = function(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot11, slot12
		slot2.released = true
		slot4 = require("src.ui.effects").star_judge_scales
		slot5 = 0

		if not slot2.lane then
			slot1._starJudgeVulnerable = {
				fresh = true,
				t = 0,
				dur = 3
			}

			slot4.emitVerdict(slot0, slot1, true, slot1)
		else
			slot6 = require("src.game.combat").stage6_rift
			slot7 = math.max(0, math.floor((tonumber(slot1.dmg) or 48) * 1.2 + 0.5))

			for slot11, slot12 in ipairs(slot2.targets) do
				if isAlive(slot12) and slot6.entityLane(slot0, slot12) == slot2.lane and not require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot1, slot12) then
					slot4.emitVerdict(slot0, slot12, false, slot1)
					slot3(slot12, slot7, slot1, {
						skillBig = true,
						skillDamage = true,
						hitFlashColor = {
							1,
							0.96,
							0.72
						}
					})

					slot5 = slot5 + 1
				end
			end
		end

		if slot2.lane and slot5 == 0 then
			return
		end

		slot6 = 0.055
		slot7 = 2
		slot8 = 0.16

		if slot5 > 0 then
			slot8 = 0.2
			slot7 = 3.5
			slot6 = 0.09
		end

		slot0.hitStopT = math.max(tonumber(slot0.hitStopT) or 0, slot6)
		slot9 = slot0.cameraShake

		if slot7 > (slot9 and slot9.ampY or 0) * (slot0.cameraShake and math.max(0, 1 - (slot9.t or 0) / math.max(0.001, slot9.dur or 0.16)) or 0) then
			slot0.cameraShake = {
				t = 0,
				dur = slot8,
				ampY = slot7
			}
		end
	end

	star_judge = {}
	star_judge.weighLanes = function (slot0, slot1)
local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot12, slot13, slot14, slot18, slot19
		slot2 = require("src.game.combat").stage6_rift
		slot3 = {
			{},
			[-1] = {}
		}
		slot4 = require("src.game.unit_abilities").dimensional_duel
		slot5 = ipairs
		slot7 = slot0.allies or {}

		for slot8, slot9 in slot5(slot7) do
			if isAlive(slot9) and not slot4.separated(slot0, slot1, slot9) then
				slot10 = slot2.entityLane(slot0, slot9)

				if slot3[slot10] then
					slot3[slot10][#slot3[slot10] + 1] = {
						unit = slot9,
						order = slot8
					}
				end
			end
		end

		slot5 = #slot3[-1]
		slot6 = #slot3[1]
		slot7 = slot5 > slot6 and -1 or slot5 < slot6 and 1 or nil
		slot8 = {}

		if slot7 then
			table.sort(slot3[slot7], function (a, b)
				local da = ((a.unit.x or 0) - (slot1.x or 0))^2 + ((a.unit.y or 0) - (slot1.y or 0))^2
				local db = ((b.unit.x or 0) - (slot1.x or 0))^2 + ((b.unit.y or 0) - (slot1.y or 0))^2

				return da == db and a.order < b.order or da < db
			end)

			slot12 = 3

			for slot12 = 1, math.min(slot12, #slot3[slot7]) do
				slot8[slot12] = slot3[slot7][slot12].unit
			end
		end

		slot9 = {
			{},
			[-1] = {}
		}

		for slot13, slot14 in pairs(slot3) do
			for slot18, slot19 in ipairs(slot14) do
				slot9[slot13][slot18] = slot19.unit
			end
		end

		return slot7, slot8, slot5, slot6, slot9
	end
	star_judge.canBeTargeted = function (slot0, target)
		if not slot0 or not slot0._starJudgeScaleAirborne or not target or target.side ~= "ally" and not target._tricksterCharm then
			return true
		end

		return require("src.game.combat").stage6_rift.isRangedCombatant(target)
	end
	star_judge.blocksDamageToEnemy = function (slot0, slot1, slot2, slot3)
		if slot3 and slot3.dot then
			return false
		end

		return not star_judge.canBeTargeted(slot1, slot2)
	end
	star_judge.modifyDamageToEnemy = function (slot0, slot1)
local slot2
		slot2 = slot0 and slot0._starJudgeVulnerable

		return (tonumber(slot1) or 0) * (slot2 and slot2.t < slot2.dur and 1.2 or 1)
	end
	star_judge.update = function (slot0, target, slot2, slot3, slot4, slot5)
local slot6, slot7, slot8, slot9, slot10, slot11, slot12
		if not slot0 or not star_judge.matches(target) or not isAlive(target) then
			return false
		end

		slot6 = math.max(0, math.min(0.2, tonumber(slot2) or 0))
		target._starJudgeScaleClock = tonumber(target._starJudgeScaleClock) or 0
		target._starJudgeScaleNext = tonumber(target._starJudgeScaleNext) or 7

		if slot5 then
			target._starJudgeScaleClock = target._starJudgeScaleClock + slot6
		end

		if not target._starJudgeScaleState then
			if not slot5 or target._starJudgeScaleClock + 1e-06 < target._starJudgeScaleNext then
				return false
			end

			slot8, slot9, slot10, slot11, slot12 = star_judge.weighLanes(slot0, target)
			target._starJudgeScaleState = {
				t = 0,
				lane = slot8,
				targets = slot9,
				upper = slot10,
				lower = slot11,
				weighed = slot12
			}
			target._starJudgeScaleNext = target._starJudgeScaleClock + 7
			target._starJudgeScaleFacing = target.facing or -1
			target._bossSkillManualAnim = true
			target._bossSkillBusy = true
			target._starJudgeScaleLift = 0

			clearPendingStates(target)
			setAnimDesync(target, "idle", 1)

			return true
		end

		target._bossSkillManualAnim = true
		target._bossSkillBusy = true

		clearPendingStates(target)

		if not slot5 then
			return true
		end

		slot7 = target._starJudgeScaleCast
		slot7.t = slot7.t + slot6

		if slot7.t < scaleLiftDuration then
			slot8 = slot7.t / scaleLiftDuration
			target._starJudgeScaleLift = scaleLiftHeight * slot8 * slot8 * (3 - 2 * slot8)

			setAnimDesync(target, "idle", 1 + math.floor(slot7.t / 0.18) % 4)
		elseif slot7.t < scaleLiftDuration + 7 * scaleFrameDuration then
			target._starJudgeScaleLift = scaleLiftHeight
			slot8 = math.min(7, 1 + math.floor((slot7.t - scaleLiftDuration) / scaleFrameDuration + 1e-06))

			setAnimDesync(target, "attack2", slot8)

			if slot8 >= 6 and not slot7.released then
				applyScaleVerdict(slot0, target, slot7, slot3)
			end
		else
			slot8 = math.min(1, (slot7.t - scaleLiftDuration - 7 * scaleFrameDuration) / scaleFallDuration)
			target._starJudgeScaleLift = scaleLiftHeight * (1 - slot8 * slot8 * (3 - 2 * slot8))

			setAnimDesync(target, "idle", 1 + math.floor((slot7.t - scaleLiftDuration - 7 * scaleFrameDuration) / 0.18) % 4)

			if slot8 >= 1 then
				clearScaleState(target)

				return false
			end
		end

		target._starJudgeScaleAirborne = target._starJudgeScaleLift > 0.001 or nil

		return true
	end
	star_judge.releaseOnDeath = function (slot0)
		if not slot0 then
			return
		end

		clearScaleState(slot0)

		slot0._starJudgeVulnerable = nil
	end
	star_judge.matches = function (unit)
		return unit and unit.starJudgeProjectile == true or false
	end
	star_judge.updateWorld = function (unit, slot1)
local slot2, slot3, slot5, slot6, slot7, slot8
		slot2 = math.max(0, tonumber(slot1) or 0)

		if (tonumber(unit and unit.timeStopT) or 0) > 0 or unit and unit._judgementIntroLockActive then
			slot2 = 0
		end

		require("src.ui.effects").star_judge_impact.update(unit, slot2)
		require("src.ui.effects").star_judge_scales.update(unit, slot2)

		slot3 = ipairs
		slot5 = unit and unit.enemies or {}

		for slot6, slot7 in slot3(slot5) do
			if star_judge.matches(slot7) and slot7.alive and not slot7.dying then
				if slot7._tricksterCharm and slot7._starJudgeScaleState then
					clearScaleState(slot7)
				end

				if slot7._starJudgeVulnerable then
					slot8 = slot7._starJudgeVulnerable

					if slot8.fresh then
						slot8.fresh = nil
					else
						slot8.t = slot8.t + slot2
					end

					if slot8.dur <= slot8.t then
						slot7._starJudgeVulnerable = nil
					end
				end

				require("src.game.combat").stage6_rift.enforceCenterLane(unit, slot7)
			end
		end
	end
	star_judge.drawAbove = function (slot0)
		require("src.ui.effects").star_judge_impact.draw(slot0)
		require("src.ui.effects").star_judge_scales.draw(slot0)
		require("src.ui.effects").star_judge.drawAbove(slot0)
	end
	star_judge.finishVisualImpact = function (slot0, target)
		if not target or not target._starJudgePendingBurst then
			return false
		end

		target._starJudgePendingBurst = nil

		require("src.ui.effects").star_judge_impact.emit(slot0, target.x or 0, target.y or 0, verdictKnockback, target._starJudgeKnockbackProc)

		return true
	end
	star_judge.impact = function (unit, target, slot2, slot3)
local slot4, slot5, slot6, slot8, slot9, slot11, slot12, slot13, slot14, slot15, slot17, slot18, slot19, slot20, slot21, slot22, slot23, slot24, slot25, slot26, slot27, slot28, slot29
		if not unit or not target or not slot2 or not slot3 or target._starJudgeImpactDone then
			return 0
		end

		target._starJudgeImpactDone = true
		slot6 = verdictKnockback
		slot8 = (love and love.math and love.math.random or math.random)() < 0.3
		target._starJudgeKnockbackProc = slot8
		target._starJudgePendingBurst = true

		require("src.ui.effects").star_judge_impact.emitHit(unit, slot2, tonumber(target._starJudgeImpactX) or tonumber(target.x) or slot2.x or 0, tonumber(target._starJudgeImpactY) or tonumber(target.y) or slot2.y or 0, target.vx, target.vy, slot8)

		unit.hitStopT = math.max(tonumber(unit.hitStopT) or 0, slot8 and 0.04 or 0.028)
		slot9 = unit.cameraShake
		slot11 = slot8 and 1.8 or 1.2

		if slot11 > (tonumber(slot9 and slot9.ampY) or 0) * (unit.cameraShake and math.max(0, 1 - (tonumber(slot9.t) or 0) / math.max(0.001, tonumber(slot9.dur) or 0.1)) or 0) then
			unit.cameraShake = {
				t = 0,
				dur = 0.1,
				ampY = slot11
			}
		end

		if slot2.hitFlash then
			slot2.hitFlash.color = {
				1,
				0.94,
				0.72
			}
			slot2.hitFlash.dur = math.max(tonumber(slot2.hitFlash.dur) or 0, 0.18)
		end

		if slot2.hitShake then
			slot2.hitShake.amp = math.max(tonumber(slot2.hitShake.amp) or 0, 5)
			slot2.hitShake.dur = math.max(tonumber(slot2.hitShake.dur) or 0, 0.2)
		end

		if not slot8 then
			return 0
		end

		slot4 = tonumber(target._starJudgeImpactX) or tonumber(target.x) or slot2.x or 0
		slot5 = tonumber(target._starJudgeImpactY) or tonumber(target.y) or slot2.y or 0
		slot12 = 0
		slot13 = target.owner
		slot14 = require("src.game.unit_abilities").dimensional_duel
		slot15 = ipairs
		slot17 = unit.allies or {}

		for slot18, slot19 in slot15(slot17) do
			if slot19.alive and not slot19.dying and (tonumber(slot19.hp) or 0) > 0 and not slot19._venomMawSwallowed and not slot19._caveBasiliskPetrified and not slot19._oathHelmStone and (not slot13 or not slot14.separated(unit, slot13, slot19)) then
				slot20 = slot19.colX and slot19.colX + (slot19.colW or 0) * 0.5 or slot19.x or 0
				slot21 = slot19.colY and slot19.colY + (slot19.colH or 0) * 0.5 or slot19.y or 0
				slot22 = slot20 - slot4
				slot23 = slot21 - slot5
				slot24 = math.sqrt(slot22 * slot22 + slot23 * slot23)
				slot25 = slot19.colX and math.max(slot19.colX, math.min(slot4, slot19.colX + (slot19.colW or 0))) or slot20
				slot26 = slot19.colY and math.max(slot19.colY, math.min(slot5, slot19.colY + (slot19.colH or 0))) or slot21

				if slot19 == slot2 or (slot25 - slot4)^2 + (slot26 - slot5)^2 <= slot6^2 then
					slot27 = 18 - 4 * math.min(1, slot24 / slot6)

					if slot24 < 0.001 then
						slot23 = tonumber(target.vy) or 0
						slot22 = tonumber(target.vx) or -1

						if math.sqrt(slot22 * slot22 + slot23 * slot23) < 0.001 then
							slot24 = 1
							slot23 = 0
							slot22 = -1
						end
					end

					if not slot19._marshDriveAir then
						slot28, slot29 = require("src.game.combat").stage6_rift.clampDestinationToLane(unit, slot19, (slot19.x or 0) + slot22 / slot24 * slot27, (slot19.y or 0) + slot23 / slot24 * slot27)

						slot3(slot19, 0.46, 12, slot28, slot29)

						slot12 = slot12 + 1
					end
				end
			end
		end

		return slot12
	end
end

do
	local anyNotSeparated
	anyNotSeparated = function(slot0, slot1, slot2)
		local slot3, slot7, slot8
		slot3 = require("src.game.unit_abilities").dimensional_duel

		for slot7, slot8 in ipairs(slot1) do
			if not slot3.separated(slot0, slot8, slot2) then
				return true
			end
		end

		return false
	end

	cosmic_sovereign = {}
	cosmic_sovereign.matches = function (slot0)
		return slot0 and slot0.cosmicSovereignProjectile == true or false
	end
	cosmic_sovereign.releaseOnDeath = function (slot0)
		slot0._cosmicPressureState = nil
	end
	cosmic_sovereign.pressureImpact = function (slot0)
local slot1, slot3, slot4
		slot1 = slot0.cameraShake
		slot0.hitStopT = math.max(tonumber(slot0.hitStopT) or 0, 0.04)

		if (slot1 and slot1.ampY or 0) * (slot0.cameraShake and math.max(0, 1 - (slot1.t or 0) / math.max(0.001, slot1.dur or 0.2)) or 0) < 1.8 then
			slot0.cameraShake = {
				ampY = 1.8,
				t = 0,
				dur = 0.2
			}
		end

		slot4 = require("src.audio.procedural_audio").battleVolume(slot0.ui)

		slot3 = slot0.assets and slot0.assets.audio and slot0.assets.audio.cosmicPressure

		if slot0.assets and slot0.assets.audio and slot0.assets.audio.cosmicPressure and slot4 > 0 then
			slot3:stop()
			require("src.audio.procedural_audio").setBattleGain(slot3, slot0.ui, 0.55)
			slot3:play()
		end
	end
	cosmic_sovereign.updatePressure = function (unit, slot1)
local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11
		slot2 = math.max(0, tonumber(slot1) or 0)

		if (unit.timeStopT or 0) > 0 or unit._judgementIntroLockActive then
			slot2 = 0
		end

		slot3 = false
		slot4 = {}
		slot5 = ipairs
		slot7 = unit.enemies or {}

		for slot8, slot9 in slot5(slot7) do
			if cosmic_sovereign.matches(slot9) then
				if slot9.alive and not slot9.dying and (slot9.hp or 0) > 0 and not slot9._tricksterCharm then
					if slot9._cosmicPressureState then
						slot10.t = slot10.t + slot2

						if slot2 > 0 and slot10.t >= 1.2857142857142858 and slot10.t < 3 and not slot10.impact then
							slot10.impact = true

							cosmic_sovereign.pressureImpact(unit)
						end

						if slot10.t + 1e-06 >= 3 then
							slot9._cosmicPressureState = nil
						end
					end

					slot9._cosmicPressureClock = (slot9._cosmicPressureClock or 0) + slot2
					slot11 = slot9._cosmicPressureNext or 6

					if slot2 > 0 and slot11 <= slot9._cosmicPressureClock + 1e-06 and (slot9.stunT or 0) <= 0 and (slot9.bindingT or 0) <= 0 and (slot9.fearT or 0) <= 0 then
						slot9._cosmicPressureState = {
							t = 0
						}
						slot9._cosmicPressureNext = slot9._cosmicPressureClock + 10
					end

					if slot9._cosmicPressureState then
						slot3 = true
						slot4[#slot4 + 1] = slot9
					end
				else
					cosmic_sovereign.releaseOnDeath(slot9)
				end
			end
		end

		slot5 = nil
		slot6 = {}
		slot7 = ipairs
		slot9 = unit.allies or {}

		for slot10, slot11 in slot7(slot9) do
			if slot3 and slot11.alive and not slot11.dying and (slot11.hp or 0) > 0 and not slot11._venomMawSwallowed and not slot11.isUndyingSoul and anyNotSeparated(unit, slot4, slot11) then
				slot6[slot11] = true

				if not slot5 or (slot11.x or 0) > (slot5.x or 0) then
					slot5 = slot11
				end
			end
		end

		slot7 = ipairs
		slot9 = unit.allies or {}

		for slot10, slot11 in slot7(slot9) do
			if slot6[slot11] and slot11 ~= slot5 and not slot11._cosmicPressure then
				require("src.game.combat").spitecap.onDebuff(slot11, unit, "_cosmicPressure")
			end

			slot11._cosmicPressure = slot6[slot11] and slot11 ~= slot5 or nil
		end

		require("src.ui.effects").cosmic_pressure.update(unit, slot2)
	end
	cosmic_sovereign.beginBasicAttack = function (unit, target)
local slot2
		slot2 = unit._cosmicLastBasicAnim == "attack" and "attack2" or "attack"
		unit._cosmicBasicAnim = slot2
		unit._cosmicLastBasicAnim = slot2
		unit.pendingTarget = target
		unit.shotPending = true
		unit.anim = unit.anim or {}
		unit.anim.t = 0
		unit.anim.frame = 1
		unit.anim.name = slot2
		unit.anim._desynced = true
		unit.anim.reverse = nil

		if target then
			unit.facing = unit.x <= target.x and 1 or -1
		end
	end
	cosmic_sovereign.releaseBasicShot = function (unit, target, slot2, slot3, slot4)
local slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15
		if not target.cosmicSovereignProjectile or not target.shotPending then
			return false
		end

		slot5 = target._cosmicBasicAnim

		if not target.anim or target.anim.name ~= slot5 then
			target._cosmicBasicAnim = nil
			target.pendingTarget = nil
			target.shotPending = false

			return false
		end

		if (target.anim.frame or 1) < 4 then
			return false
		end

		slot7 = require("src.game.unit_abilities").dimensional_duel

		if not target.pendingTarget or not slot6.alive or slot6.dying or slot7.separated(unit, target, slot6) then
			slot6 = slot4 and slot4(target, unit.allies)
		end

		target._cosmicBasicAnim = nil
		target.pendingTarget = nil
		target.shotPending = false

		slot8 = unit.assets and unit.assets.projectiles and unit.assets.projectiles.CosmicSovereignProjectile

		if not unit.assets or not unit.assets.projectiles or not unit.assets.projectiles.CosmicSovereignProjectile or not slot6 or not slot6.alive or slot6.dying or slot7.separated(unit, target, slot6) then
			return false
		end

		slot9, slot10 = unit:computePreciseMarkAnchor(slot6)
		slot11, slot12, slot13, slot14, slot15 = require("src.game.projectiles").cosmic_sovereign_projectile.getProjectileLaunch(target, unit:getUnitAssetForEnemy(target), slot2, {
			x = slot9,
			y = slot10
		}, slot8, slot5)

		if not slot11 then
			return false
		end

		slot3(slot11, slot12, slot9, slot10, target.dmg or 60, slot15, "CosmicSovereignProjectile", {
			state = "flight",
			side = "enemy",
			basicAttack = true,
			owner = target,
			flipX = slot5 == "attack"
		})

		return true
	end
end

do
	local pushVfx
	pushVfx = function(unit, slot1)
		unit.vfx = unit.vfx or {}
		unit.vfx[#unit.vfx + 1] = slot1

		return slot1
	end

	orc_arch_shaman = {}
	orc_arch_shaman.ringHitsUnit = function (unit, target, slot2, slot3, slot4)
local slot5, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18, slot20, slot25, slot26, slot30, slot31, slot32, slot33, slot34, slot35, slot36, slot37, slot38, slot39, slot40
		if not unit or not target or not slot2 or not slot2.imageData or not slot2.quads or not slot2.bounds or not target.colX or not target.colY or not target.colW or not target.colH then
			return false
		end

		if not slot2.quads[target.anim and target.anim.name or "idle"] or not slot2.bounds[slot5] then
			slot5 = "idle"
		end

		slot7 = math.max(1, math.min(target.anim and target.anim.frame or 1, slot2.animations and slot2.animations[slot5] and slot2.animations[slot5].frames or 1))
		slot9 = slot2.bounds[slot5] and slot2.bounds[slot5][slot7]

		if not slot2.quads[slot5] or not slot2.quads[slot5][slot7] or not slot9 or not slot9.w or not slot9.h or slot9.w <= 0 or slot9.h <= 0 then
			return false
		end

		slot10 = target.colW / slot9.w
		slot11 = target.colH / slot9.h

		if slot10 <= 0 or slot11 <= 0 then
			return false
		end

		slot8 = slot2.quads[slot5][slot7]
		slot12, slot13 = slot8:getViewport()
		slot14 = unit.x or 0
		slot15 = unit.y or 0
		slot16 = slot3 * slot3
		slot17 = slot4 * slot4
		slot18 = math.max(math.floor(target.colX), math.floor(slot14 - slot4))
		slot20 = math.min(math.ceil(target.colX + target.colW) - 1, math.ceil(slot14 + slot4) - 1)
		slot25 = target.colY + target.colH

		for slot25 = math.max(math.floor(target.colY), math.floor(slot15 - slot4)), math.min(math.ceil(slot25) - 1, math.ceil(slot15 + slot4) - 1) do
			slot26 = slot25 + 0.5

			for slot30 = slot18, slot20 do
				slot31 = slot30 + 0.5
				slot32 = slot30 + 0.5 - slot14
				slot33 = slot26 - slot15
				slot34 = slot32 * slot32 + slot33 * slot33

				if slot16 <= slot34 and slot34 <= slot17 then
					slot36 = (slot26 - target.colY) / slot11

					if (slot31 - target.colX) / slot10 >= 0 and slot35 < slot9.w and slot36 >= 0 and slot36 < slot9.h then
						if (target.facing or 1) < 0 then
							slot35 = slot9.w - 1 - slot35
						end

						slot37, slot38, slot39, slot40 = slot2.imageData:getPixel(math.floor(slot12 + slot9.x + slot35), math.floor(slot13 + slot9.y + slot36))

						if slot40 and slot40 > 0 then
							return true
						end
					end
				end
			end
		end

		return false
	end
	orc_arch_shaman.updateSplash = function (slot0, target, slot2, slot3, slot4, slot5, slot6, slot7)
local slot8, slot9, slot10, slot11, slot12, slot13, slot15, slot16, slot17, slot18, slot19
		slot8 = target._hitCount or 0
		slot9 = target.maxTargets or 2

		if slot8 >= slot9 then
			return
		end

		slot10 = math.max(0, math.min(slot6, slot7) - 1.5)
		slot11 = math.max(slot6, slot7) + 1.5
		slot12 = {}
		slot13 = ipairs
		slot15 = slot2 or {}

		for slot16, slot17 in slot13(slot15) do
			if slot17 ~= target.directTarget and (not target.hitTargets or not target.hitTargets[slot17]) and slot4(slot17, target.owner, slot0) and orc_arch_shaman.ringHitsUnit(target, slot17, slot3(slot17), slot10, slot11) then
				slot18 = (slot17.colX or slot17.x or 0) + (slot17.colW or 0) * 0.5 - (target.x or 0)
				slot19 = (slot17.colY or slot17.y or 0) + (slot17.colH or 0) * 0.5 - (target.y or 0)
				slot12[#slot12 + 1] = {
					ally = slot17,
					d2 = slot18 * slot18 + slot19 * slot19
				}
			end
		end

		table.sort(slot12, function (slot0, slot1)
			return slot0.d2 < slot1.d2
		end)

		target.hitTargets = target.hitTargets or {}

		for slot16, slot17 in ipairs(slot12) do
			if slot9 <= slot8 then
				break
			end

			if not target.hitTargets[slot17.ally] and slot4(slot18, target.owner, slot0) then
				slot5(slot18, target.dmg or 1, target.owner, {
					basicAttack = true,
					area_damage = true
				})

				target.hitTargets[slot18] = true
				slot8 = slot8 + 1
			end
		end

		target._hitCount = slot8
	end
	orc_arch_shaman.LIFE = 3
	orc_arch_shaman.shot = function (slot0, slot1, slot2)
		if not slot0 or not slot2 or slot2.asset ~= "OrcArchShamanAttack" or not slot2.x then
			return nil
		end

		local slot3 = math.sqrt((slot2.vx or 0)^2 + (slot2.vy or 0)^2)

		return pushVfx(slot0, {
			t = 0,
			kind = "arch_shot",
			owner = slot1,
			p = slot2,
			dur = orc_arch_shaman.LIFE,
			x0 = slot2.x,
			y0 = slot2.y,
			dirX = slot3 > 0 and slot2.vx / slot3 or -1,
			dirY = slot3 > 0 and slot2.vy / slot3 or 0,
			path = {
				{
					t = 0,
					x = slot2.x,
					y = slot2.y
				}
			}
		})
	end
	orc_arch_shaman.rune = function (slot0, target, slot2)
		if not slot0 or not slot2 or not slot2.x then
			return nil
		end

		return pushVfx(slot0, {
			t = 0,
			kind = "arch_rune",
			owner = target,
			p = slot2,
			dur = orc_arch_shaman.LIFE,
			tx = slot2.x,
			spawnY = slot2.y,
			groundY = slot2.groundY or slot2.y,
			staffX = target and target.x and target.x + -6.5 * ((target and target.facing or -1) < 0 and -2 or 2),
			staffY = target and target.y and target.y - 20,
			path = {}
		})
	end
	orc_arch_shaman.trackShot = function (slot0, slot1)
local slot2, slot3
		slot2 = slot1.p

		if slot2 and slot2.alive ~= false and not slot1.deadT then
			slot3 = slot1.path
			slot3[#slot3 + 1] = {
				x = slot2.x,
				y = slot2.y,
				t = slot1.t
			}

			if #slot3 > 90 then
				table.remove(slot3, 1)
			end
		elseif not slot1.deadT then
			slot1.deadT = slot1.t
		end

		if slot1.deadT and slot1.t - slot1.deadT > 0.6 or (slot1.dur or orc_arch_shaman.LIFE) <= slot1.t then
			slot1.finished = true
		end
	end
	orc_arch_shaman.trackRune = function (slot0, slot1)
		local slot2 = slot1.p

		if slot2 and slot2.alive ~= false and not slot1.deadT then
			if slot2.phase == "fall" then
				slot1.fallT = slot1.fallT or slot1.t
				slot1.path[#slot1.path + 1] = {
					x = slot2.x,
					y = slot2.y,
					t = slot1.t
				}

				if #slot1.path > 90 then
					table.remove(slot1.path, 1)
				end
			elseif slot2.phase == "impact" and not slot1.impactT then
				slot1.iy = slot2.groundY or slot2.y
				slot1.ix = slot2.x
				slot1.impactT = slot1.t
			end
		elseif not slot1.deadT then
			slot1.deadT = slot1.t
		end

		if slot1.impactT and slot1.t - slot1.impactT > 1 or slot1.deadT and slot1.t - slot1.deadT > 1 or slot1.t >= 4 then
			slot1.finished = true
		end
	end
end

do

	howl_roar = {}
	howl_roar.LIFE = 1.4
	howl_roar.cast = function (unit, slot1)
		if not unit or not slot1 then
			return nil
		end

		local slot2 = slot1._howlRoarFx

		if slot2 then
			slot2.finished = true
		end

		local slot3 = {
			pixel = 2,
			t = 0,
			kind = "howl_roar",
			owner = slot1,
			dur = howl_roar.LIFE,
			struck = {}
		}

		slot1._howlRoarFx = slot3
		unit.vfx = unit.vfx or {}
		unit.vfx[#unit.vfx + 1] = slot3

		return slot3
	end
	howl_roar.struck = function (unit, target)
		local slot2 = unit and unit._howlRoarFx

		if not slot2 or not target or slot2.finished then
			return
		end

		slot2.struck[#slot2.struck + 1] = {
			u = target,
			at = slot2.t or 0,
			x0 = target.x or 0,
			y0 = target.y or 0,
			side = (target.x or 0) < (unit.x or 0) and -1 or 1
		}
	end
	howl_roar.track = function (slot0, slot1)
		local slot2 = slot1.owner
		local slot3 = slot2 and slot2.anim

		if slot2 and slot3 and slot3.name == "attack3" and slot2.alive and not slot2.dying then
			if not slot1.burstT and (slot3.frame or 1) >= 3 then
				slot1.burstT = slot1.t
			end

			if not slot1.hitT and (slot3.frame or 1) >= 5 then
				slot1.hitT = slot1.t
			end
		elseif not slot1.burstT then
			slot1.finished = true
		end

		if (slot1.dur or howl_roar.LIFE) <= (slot1.t or 0) then
			slot1.finished = true
		end

		if slot1.finished and slot2 and slot2._howlRoarFx == slot1 then
			slot2._howlRoarFx = nil
		end
	end
end

do
	local facingSign, pushVfx, unitCenter
	pushVfx = function(unit, slot1)
		unit.vfx = unit.vfx or {}
		unit.vfx[#unit.vfx + 1] = slot1

		return slot1
	end
	unitCenter = function(unit)
		if unit.colX and unit.colY and unit.colW and unit.colH then
			return unit.colX + unit.colW * 0.5, unit.colY + unit.colH * 0.5
		end

		return unit.x or 0, unit.y or 0
	end
	facingSign = function(unit)
		return (unit.facing or -1) < 0 and -1 or 1
	end

	cave_basilisk = {}
	cave_basilisk.LIFE = 12
	cave_basilisk.bite = function (slot0, target, slot2)
local slot3, slot4
		if not slot0 or not target or not slot2 then
			return nil
		end

		slot3, slot4 = unitCenter(slot2)

		return pushVfx(slot0, {
			t = 0,
			dur = 0.6,
			kind = "basilisk_bite",
			owner = target,
			x = slot3,
			y = slot4,
			footY = (slot2.y or slot4) + 26,
			side = (slot2.x or 0) >= (target.x or 0) and 1 or -1,
			bx = target.x or 0,
			by = target.y or 0,
			face = facingSign(target)
		})
	end
	cave_basilisk.gaze = function (slot0, slot1, slot2, slot3)
local slot4, slot5
		if not slot0 or not slot1 or not slot3 then
			return nil
		end

		slot4 = facingSign(slot1)
		slot5 = pushVfx(slot0, {
			t = 0,
			kind = "basilisk_gaze",
			owner = slot1,
			target = slot2,
			p = slot3,
			dur = cave_basilisk.LIFE,
			sx = slot3.startX or slot3.x,
			sy = slot3.startY or slot3.y,
			ex = (slot1.x or 0) + 31 * slot4,
			ey = (slot1.y or 0) + 7,
			face = slot4
		})
		slot3._gazeFx = slot5

		return slot5
	end
	cave_basilisk.trackGaze = function (slot0, slot1)
local slot2, slot3, slot4
		slot2 = slot1.p
		slot3 = slot1.target

		if slot1.p and not slot1.hitT and slot2.state == "dying" then
			slot1.hy = slot2.hitY or slot2.y
			slot1.hx = slot2.hitX or slot2.x
			slot1.hitT = slot1.t
		end

		if slot2 and slot2.alive == false and not slot1.goneT then
			slot1.goneT = slot1.t
		end

		slot4 = slot3 and slot3._caveBasiliskPetrified

		if type(slot4) == "table" and slot4.owner == slot1.owner and not slot1.petT then
			slot1.py = slot3.y
			slot1.px = slot3.x
			slot1.petT = slot1.t

			if not slot1.hitT then
				slot1.hx, slot1.hy = unitCenter(slot3)
				slot1.hitT = slot1.t
			end
		end

		if slot1.petT and not slot1.relT and (not slot3 or not slot3._caveBasiliskPetrified) then
			slot1.rx, slot1.ry = unitCenter(slot3 or {})
			slot1.relT = slot1.t
		end

		if slot1.relT and slot1.t - slot1.relT > 0.6 or (slot1.dur or cave_basilisk.LIFE) <= slot1.t or not slot1.petT and slot1.goneT and slot1.t - slot1.goneT > 1 then
			slot1.finished = true
		end
	end
end

do

	spine_tyrant = {}
	spine_tyrant.LIFE = 6
	spine_tyrant.cast = function (unit, slot1)
		if not unit or not slot1 then
			return nil
		end

		local slot2 = slot1._spineCarapaceFx

		if slot2 then
			slot2.finished = true
		end

		local slot3 = {
			t = 0,
			kind = "spine_carapace",
			owner = slot1,
			dur = spine_tyrant.LIFE,
			reflects = {}
		}

		slot1._spineCarapaceFx = slot3
		unit.vfx = unit.vfx or {}
		unit.vfx[#unit.vfx + 1] = slot3

		return slot3
	end
	spine_tyrant.reflect = function (slot0, slot1, slot2)
		local slot3 = slot1 and slot1._spineCarapaceFx

		if not slot3 or not slot2 or slot3.finished then
			return
		end

		slot3.reflects[#slot3.reflects + 1] = {
			at = slot3.t or 0,
			x = slot2.x or 0,
			y = slot2.y or 0,
			p = slot2,
			path = {}
		}
	end
	spine_tyrant.track = function (slot0, slot1)
local slot2, slot3, slot6, slot7, slot8
		slot2 = slot1.owner

		if slot2 and slot2.alive and not not not slot2.dying then
			slot3 = slot2.anim

			if not slot1.holdT and slot3 and slot3.name == "attack2" and (slot3.frame or 1) >= 5 then
				slot1.holdT = slot1.t
			end

			if not slot1.endT and (slot2._spineCarapaceT or 0) <= 0 then
				slot1.endT = slot1.t
			end
		else
			slot1.endT = slot1.endT or slot1.t
		end

		for slot6, slot7 in ipairs(slot1.reflects) do
			slot8 = slot7.p

			if slot8 and slot8.alive ~= false and slot1.t - slot7.at < 0.3 then
				slot7.path[#slot7.path + 1] = {
					x = slot8.x,
					y = slot8.y,
					t = slot1.t
				}
			end
		end

		if slot1.endT and slot1.t - slot1.endT > 0.6 or (slot1.dur or spine_tyrant.LIFE) <= slot1.t then
			slot1.finished = true

			if slot2 and slot2._spineCarapaceFx == slot1 then
				slot2._spineCarapaceFx = nil
			end
		end
	end
end

do
	local pushVfx
	pushVfx = function(unit, slot1)
		unit.vfx = unit.vfx or {}
		unit.vfx[#unit.vfx + 1] = slot1

		return slot1
	end

	razorscale = {}
	razorscale.LIFE = 20
	razorscale.shot = function (slot0, slot1, slot2)
		if not slot0 or not slot2 or slot2.asset ~= "RazorscaleElderProjectile" or slot2.razorscaleBlade or not slot2.x then
			return nil
		end

		local speed = math.sqrt((slot2.vx or 0)^2 + (slot2.vy or 0)^2)

		return pushVfx(slot0, {
			t = 0,
			dur = 3,
			kind = "razor_shot",
			owner = slot1,
			p = slot2,
			x0 = slot2.x,
			y0 = slot2.y,
			dirX = speed > 0 and slot2.vx / speed or -1,
			dirY = speed > 0 and slot2.vy / speed or 0,
			hx = slot2.x,
			hy = slot2.y,
			path = {
				{
					t = 0,
					x = slot2.x,
					y = slot2.y
				}
			}
		})
	end
	razorscale.trackShot = function (slot0, slot1)
		local slot2 = slot1.p

		if slot2 and slot2.alive ~= false and not slot1.deadT then
			slot1.path[#slot1.path + 1] = {
				x = slot2.x,
				y = slot2.y,
				t = slot1.t
			}

			if #slot1.path > 90 then
				table.remove(slot1.path, 1)
			end

			slot1.hy = slot2.y
			slot1.hx = slot2.x
		elseif not slot1.deadT then
			slot1.deadT = slot1.t
		end

		if slot1.deadT and slot1.t - slot1.deadT > 0.7 or slot1.t >= (slot1.dur or 3) then
			slot1.finished = true
		end
	end
	razorscale.rain = function (slot0, slot1)
local slot2, slot3
		if not slot0 or not slot1 then
			return nil
		end

		slot2 = slot1._razorRainFx

		if slot2 and not slot2.closeT then
			slot2.closeT = slot2.t
		end

		slot3 = pushVfx(slot0, {
			t = 0,
			kind = "razor_rain",
			owner = slot1,
			dur = razorscale.LIFE,
			blades = {},
			areaTop = slot0.area and slot0.area.y or 0
		})
		slot1._razorRainFx = slot3

		return slot3
	end
	razorscale.blade = function (slot0, target)
local slot2, slot3
		slot2 = slot0 and slot0._razorRainFx

		if not slot2 or not target or slot2.finished then
			return
		end

		slot3 = target.groundX or target.x or 0
		slot2.blades[#slot2.blades + 1] = {
			p = target,
			at = slot2.t,
			x = slot3,
			groundY = target.groundY or target.y or 0,
			path = {}
		}
		slot2.x1 = math.max(slot2.x1 or slot3, slot3)
		slot2.x0 = math.min(slot2.x0 or slot3, slot3)
	end
	razorscale.trackRain = function (slot0, slot1)
local slot2, slot3, slot4, slot8, slot9, slot10, slot11
		slot2 = slot1.owner
		slot3 = slot2 and slot2.alive ~= false and not slot2.dying and (slot2._razorscaleRainActive or slot2._razorscaleRainCasting)

		if not slot3 and not slot1.closeT then
			slot1.closeT = slot1.t
		end

		slot4 = #slot1.blades > 0 and not slot3

		for slot8, slot9 in ipairs(slot1.blades) do
			slot10 = slot9.p
			slot11 = slot10 and slot10.razorscaleState

			if not slot9.landT and (slot11 == "grounded" or slot11 == "returning") then
				slot9.landT = slot1.t
			end

			if not slot9.retT and slot11 == "returning" then
				slot9.retT = slot1.t
			end

			if slot9.retT and not slot9.endT and slot10 and slot10.alive ~= false then
				slot9.path[#slot9.path + 1] = {
					x = slot10.x,
					y = slot10.y,
					t = slot1.t
				}

				if #slot9.path > 40 then
					table.remove(slot9.path, 1)
				end
			end

			if not slot9.endT and slot10 and slot10.alive == false then
				slot9.ey = slot10.y
				slot9.ex = slot10.x
				slot9.endT = slot1.t
			end

			if not slot9.endT then
				slot4 = false
			end
		end

		if slot4 and not slot1.allHomeT then
			slot1.allHomeT = slot1.t
		end

		if slot1.allHomeT and slot1.t - slot1.allHomeT > 0.6 or (slot1.dur or razorscale.LIFE) <= slot1.t then
			slot1.finished = true

			if slot2 and slot2._razorRainFx == slot1 then
				slot2._razorRainFx = nil
			end
		end
	end
end

do

	lizard_brute_setup = {}
	lizard_brute_setup.ROUND_T = 4
	lizard_brute_setup.GAIN = 2
	lizard_brute_setup.STALL = 3
	lizard_brute_setup.NEAR = 48
	lizard_brute_setup.step = function (slot0, slot1, slot2, slot3, slot4, slot5)
local slot6, slot7
		slot6 = math.sqrt((slot2.x - slot3)^2 + (slot2.y - slot4)^2)
		slot7 = slot0._lizardBruteSetupWalk

		if not slot7 or slot7.target ~= slot1 then
			slot7 = {
				stall = 0,
				round = 0,
				target = slot1,
				best = slot6
			}
			slot0._lizardBruteSetupWalk = slot7
		end

		slot5 = math.max(0, tonumber(slot5) or 0)

		if ((tonumber(slot2.targetX) or slot3) - slot3)^2 + ((tonumber(slot2.targetY) or slot4) - slot4)^2 <= lizard_brute_setup.NEAR * lizard_brute_setup.NEAR then
			slot7.round = slot7.round + slot5
		end

		if slot6 < slot7.best - lizard_brute_setup.GAIN then
			slot7.stall = 0
			slot7.best = slot6
		else
			slot7.stall = slot7.stall + slot5
		end

		if lizard_brute_setup.ROUND_T <= slot7.round or lizard_brute_setup.STALL <= slot7.stall then
			slot0._lizardBruteSetupWalk = nil
			slot0._lizardBruteSetupGaveUp = slot1

			return true
		end

		return false
	end
	lizard_brute_setup.gaveUp = function (slot0, slot1)
		return slot1 ~= nil and slot0 ~= nil and slot0._lizardBruteSetupGaveUp == slot1
	end
	lizard_brute_setup.castPuddle = function (slot0, slot1, slot2, slot3, slot4)
local slot5, slot6, slot7
		if not lizard_brute_setup.gaveUp(slot0, slot1) or not slot2 then
			return slot2
		end

		slot5 = tonumber(slot2.x)
		slot6 = tonumber(slot3)
		slot7 = tonumber(slot4)

		if tonumber(slot2.x) and slot6 and slot7 and (slot7 - slot6) * (slot5 - slot7) > 0 then
			return slot2
		end

		return nil
	end
	lizard_brute_setup.reset = function (slot0)
		if slot0 then
			slot0._lizardBruteSetupGaveUp = nil
			slot0._lizardBruteSetupWalk = nil
		end
	end
end

do
	local isAlive, isRangedUnit
	isAlive = function(unit)
		return unit and unit.alive ~= false and not unit.dying and (unit.hp == nil or (tonumber(unit.hp) or 0) > 0)
	end
	isRangedUnit = function(unit)
		local slot1
		slot1 = unit.role or unit.base and unit.base.role

		return slot1 == "archer" or slot1 == "mage" or (tonumber(unit.distance or unit.base and unit.base.distance or 0) or 0) >= 70
	end

	lizard_guard_marsh = {}
	lizard_guard_marsh.GAIN = 2
	lizard_guard_marsh.STALL = 3
	lizard_guard_marsh.LEAVE = 1
	lizard_guard_marsh.inReach = function (unit, target)
local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13, slot14, slot15
		if not unit or not target then
			return nil
		end

		slot2 = math.max(1, tonumber(target.distance) or 55)
		slot3 = type(unit._awakeningMetric) == "function" and unit._awakeningMetric or nil
		slot4 = require("src.game.unit_abilities").dimensional_duel
		slot5, slot6, slot7 = nil
		slot8 = ipairs
		slot10 = unit.allies or {}

		for slot11, slot12 in slot8(slot10) do
			if isAlive(slot12) and not slot12.isUndyingSoul and not slot4.separated(unit, target, slot12) then
				slot13 = nil

				if slot3 then
					slot13 = slot3(target, slot12)
				else
					slot14 = (tonumber(slot12.x) or 0) - (tonumber(target.x) or 0)
					slot15 = ((tonumber(slot12.y) or 0) - (tonumber(target.y) or 0)) * 2
					slot13 = slot14 * slot14 + slot15 * slot15
				end

				if slot13 <= slot2 * slot2 then
					slot14 = isRangedUnit(slot12)

					if not slot5 or slot7 and not slot14 or slot7 == slot14 and slot13 < slot6 then
						slot7 = slot14
						slot6 = slot13
						slot5 = slot12
					end
				end
			end
		end

		return slot5, slot5 and math.sqrt(slot6) or nil
	end
	lizard_guard_marsh.goOut = function (slot0)
		if not slot0 then
			return
		end

		slot0._lizardGuardOutFight = true
		slot0._lizardGuardMarshSeeking = nil
		slot0._lizardGuardMarshClaimed = nil
		slot0._lizardGuardMarshSettled = nil
		slot0._lizardGuardMarshAnchorY = nil
		slot0._lizardGuardMarshAnchorX = nil
		slot0._lizardGuardMarshIdleT = nil
		slot0._lizardGuardSeekWalk = nil
	end
	lizard_guard_marsh.isOut = function (slot0)
		return slot0 ~= nil and slot0._lizardGuardOutFight == true
	end
	lizard_guard_marsh.seekStep = function (slot0, slot1, slot2)
local slot3
		slot1 = tonumber(slot1) or 0
		slot3 = slot0._lizardGuardSeekWalk

		if not slot3 then
			slot3 = {
				stall = 0,
				best = slot1
			}
			slot0._lizardGuardSeekWalk = slot3
		end

		if slot1 < slot3.best - lizard_guard_marsh.GAIN then
			slot3.stall = 0
			slot3.best = slot1
		else
			slot3.stall = slot3.stall + math.max(0, tonumber(slot2) or 0)
		end

		return lizard_guard_marsh.STALL <= slot3.stall
	end
	lizard_guard_marsh.marshWait = function (slot0, slot1, slot2)
		slot1._lizardGuardSeekWalk = nil

		if lizard_guard_marsh.inReach(slot0, slot1) then
			slot1._lizardGuardMarshIdleT = 0

			return false
		end

		slot1._lizardGuardMarshIdleT = (tonumber(slot1._lizardGuardMarshIdleT) or 0) + math.max(0, tonumber(slot2) or 0)

		return lizard_guard_marsh.LEAVE <= slot1._lizardGuardMarshIdleT
	end
end

return {
	orc_arch_shaman = orc_arch_shaman,
	cosmic_sovereign = cosmic_sovereign,
	star_judge = star_judge,
	twin_star_lords = twin_star_lords,
	succubus = succubus,
	clawed_demon = clawed_demon,
	high_demon = high_demon,
	hell_warden = hell_warden,
	hell_enforcer = hell_enforcer,
	demon_lord = demon_lord,
	skeleton_dragon = skeleton_dragon,
	doom_dragon = doom_dragon,
	dark_lord = dark_lord,
	space_assassin = space_assassin,
	space_guardian = space_guardian,
	space_hunter = space_hunter,
	space_knight = space_knight,
	space_cavalry = space_cavalry,
	space_wizard = space_wizard,
	crescent_raider = crescent_raider,
	crystal_guard = crystal_guard,
	starlight_paladin = starlight_paladin,
	star_priestess = star_priestess,
	basic_attack_frames = basic_attack_frames,
	howl_roar = howl_roar,
	cave_basilisk = cave_basilisk,
	spine_tyrant = spine_tyrant,
	razorscale = razorscale,
	lizard_brute_setup = lizard_brute_setup,
	lizard_guard_marsh = lizard_guard_marsh,
}
