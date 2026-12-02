-- src/game/unit_abilities.lua (reconstructed from LuaJIT bytecode)
-- Unit ability definitions: a registry of per-unit skill/attack behavior
-- tables (matches/begin/updateCast/onAnimation/impact/... handlers plus
-- shared targeting, debuff and projectile helpers).
-- NOTE: local variable names inside function bodies (slotN) are neutral
-- placeholders: the bytecode is stripped, so original local names are
-- unrecoverable; all exported names, fields, constants and call order
-- follow the disassembly exactly.

if jit then
	jit.off(true, true)
end

local abyssalRay, angelBasic, arcaneCollapse, arrowRain, boneMageReserve, boneSpearmanBasic, bramblePrison, burstThrust, calculatedLuck, callOfTheDead, cavalryAttack, chainSnipe, chainSpear, cleansingWave, collisionDrive, combustionBlast
local condemningStrike, corpseSlam, crushingCounter, debuffs, dimensionalDuel, duelistAttack, duelistSkillTargeting, fallenWings, ferretCourier, flameCall, flameEruption, flashSlash, frostSpike, guardianOath, guardianSwordfall, heavensJudgment
local hollowArrow, holyBarrier, lanceExtension, lifeSiphon, magnusBasic, moonlitMemory, nightmareFlurry, prismSpearBasic, razorscaleElder, reapersDance, riftArsenal, ruinTremor, rupturingDescent, salvationArrow, shadowHarvest, shadowStep
local shrinkImprint, shrinkRay, spearCyclone, spectralRush, spellEcho, spellbladeVortex, spriteBasicMask, summonAttack, suppressiveRound, timedKeg, tricksterCharm, victorySignal, warriorAttack

do -- razorscaleElder
	razorscaleElder = {}
	local function razorscaleElderUpdateSkillHelper1(slot0)
		return slot0 and slot0.alive ~= false and not slot0.dying and not slot0._venomMawSwallowed and not slot0.isUndyingSoul and (tonumber(slot0.hp) or 1) > 0
	end
	local function razorscaleElderUpdateProjectileHelper1(slot0)
		if slot0 and slot0.colX and slot0.colY and slot0.colW and slot0.colH then
			return slot0.colX + slot0.colW * 0.5, slot0.colY + slot0.colH * 0.5
		end

		return tonumber(slot0 and slot0.x) or 0, tonumber(slot0 and slot0.y) or 0
	end
	local function razorscaleElderUpdateProjectileHelper2(slot0, slot1)
		return slot0 + (slot1 - slot0) * love and love.math and love.math.random or math.random()
	end
	local function razorscaleElderUpdateSkillHelper2(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10
		slot2 = love and love.math and love.math.random or math.random
		slot3 = {}
		slot4 = {}
		slot5 = ipairs
		slot7 = slot0 and slot0.allies or {}

		for slot8, slot9 in slot5(slot7) do
			if razorscaleElderUpdateSkillHelper1(slot9) then
				slot3[#slot3 + 1] = slot9
				slot4[slot9] = true
			end
		end

		if #slot3 <= 0 then
			return nil
		end

		slot5 = {}
		slot6 = ipairs
		slot8 = slot1._razorscaleRainTargetBag or {}

		for slot9, slot10 in slot6(slot8) do
			if slot4[slot10] then
				slot5[#slot5 + 1] = slot10
			end
		end

		if #slot5 <= 0 then
			for slot9, slot10 in ipairs(slot3) do
				slot5[#slot5 + 1] = slot10
			end
		end

		slot1._razorscaleRainTargetBag = slot5

		return table.remove(slot5, slot2(#slot5))
	end
	local function razorscaleElderUpdateSkillHelper3(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10, slot13, slot14, slot15, slot16
		if #(require("src.game.combat").placement_area and slot5.regions and slot5.regions(slot0, slot3, slot4) or {}) > 0 then
			slot7 = tonumber(slot2) or 0
			slot8, slot9 = nil

			for slot13, slot14 in ipairs(slot6) do
				slot16 = math.abs(math.max(slot14.minY, math.min(slot14.maxY, slot7)) - slot7)

				if slot9 == nil or slot16 < slot9 then
					slot9 = slot16
					slot8 = slot15
				end
			end

			slot2 = slot8 or slot2
		end

		if slot0 and slot0.area then
			slot8 = math.max(0, tonumber(slot3) or 0)

			if (tonumber(slot7.x) or 0) + slot8 <= (tonumber(slot7.x) or 0) + (tonumber(slot7.w) or 0) - slot8 then
				slot1 = math.max(slot9, math.min(slot10, tonumber(slot1) or slot9))
			end
		end

		return slot1, slot2
	end
	local function razorscaleElderUpdateProjectileHelper3(slot0, slot1)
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
	local function razorscaleElderUpdateProjectileHelper4(slot0, slot1, slot2, slot3, slot4, slot5, slot6, slot7)
		local slot11, slot12
		slot11 = 1

		return (function (slot0, slot1, slot2, slot3)
			if math.abs(slot1) < 1e-08 then
				return slot2 <= slot0 and slot0 <= slot3
			end

			if (slot2 - slot0) / slot1 > (slot3 - slot0) / slot1 then
				slot5 = slot4
				slot4 = slot5
			end

			-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
			if uv0 < slot4 then
				-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
				uv0 = slot4
			end

			-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
			if slot5 < uv1 then
				-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
				uv1 = slot5
			end

			-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
			return uv0 <= uv1
		end)(slot0, slot2 - slot0, slot4, slot6) and slot12(slot1, slot3 - slot1, slot5, slot7), 0
	end
	local function razorscaleElderUpdateProjectileHelper5(slot0, slot1, slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9)
		local slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18, slot19, slot20, slot21, slot22, slot23
		if type(slot7) ~= "function" then
			return 0
		end

		slot10 = math.max(3, (tonumber(slot1.scale) or 1) * 4)
		slot11 = math.max(8, (tonumber(slot8) or 32) * 0.28)
		slot12 = {}
		slot13 = ipairs
		slot15 = slot0 and slot0.allies or {}

		for slot16, slot17 in slot13(slot15) do
			if razorscaleElderUpdateSkillHelper1(slot17) and not slot6[slot17] then
				slot18, slot19, slot20, slot21 = nil

				if not slot17.colX or not slot17.colY or not slot17.colW or not slot17.colH then
					slot22, slot23 = razorscaleElderUpdateProjectileHelper1(slot17)
					slot19 = slot23 - slot11 - slot10
					slot18 = slot22 - slot11 - slot10
					slot21 = slot23 + slot11 + slot10
					slot20 = slot22 + slot11 + slot10
				else
					slot18 = slot17.colX - slot10
					slot19 = slot17.colY - slot10
					slot20 = slot17.colX + slot17.colW + slot10
					slot21 = slot17.colY + slot17.colH + slot10
				end

				slot22, slot23 = razorscaleElderUpdateProjectileHelper4(slot2, slot3, slot4, slot5, slot18, slot19, slot20, slot21)

				if slot22 then
					slot12[#slot12 + 1] = {
						ally = slot17,
						t = tonumber(slot23) or 0,
						index = slot16
					}
				end
			end
		end

		table.sort(slot12, function (slot0, slot1)
			if slot0.t ~= slot1.t then
				return slot0.t < slot1.t
			end

			return slot0.index < slot1.index
		end)

		slot13 = 0
		slot14 = math.max(1, math.floor(tonumber(slot9) or #slot12))

		for slot18, slot19 in ipairs(slot12) do
			slot20 = slot19.ally
			slot6[slot20] = true

			slot7(slot20, slot1.dmg or 1, slot1.owner, {
				skillBig = true,
				projectile = slot1,
				hitFlashColor = {
					0.88,
					0.92,
					1
				}
			})

			if slot14 <= slot13 + 1 then
				break
			end
		end

		return slot13
	end
	local function razorscaleElderMatches(slot0)
		return slot0 and ((tonumber(slot0.razorscaleRainCd) or 0) > 0 or slot0.kind == "Razorscale Elder" or slot0.kind == "칼비늘 장로" or slot0.kind == "칼비늘 장로 (Razorscale Elder)" or slot0.skin == "칼비늘 장로 (Razorscale Elder)")
	end
	razorscaleElder.matches = razorscaleElderMatches
	local function razorscaleElderGetProjectileAnchor(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot20, slot24, slot25, slot26, slot27, slot28
		slot5 = tonumber(slot1 and slot1.frameW) or 32
		slot6 = tonumber(slot1 and slot1.frameH) or 32
		slot7 = slot1 and slot1.animations and slot1.animations[slot3 or "attack"]
		slot9 = 0
		slot10 = 0
		slot11 = 0

		if slot1 and slot1.imageData and slot7 then
			slot14 = 1
			slot15 = math.min
			slot14 = tonumber(slot7.y) or (math.max(1, tonumber(slot7.row) or 1) - 1) * slot6
			slot15 = slot8:getWidth()
			slot16 = slot8:getHeight()

			if (math.max(slot14, slot15(math.floor(tonumber(slot4) or 1), tonumber(slot7.frames) or 1)) - 1) * slot5 >= 0 and slot14 >= 0 and slot15 >= slot13 + slot5 and slot16 >= slot14 + slot6 then
				for slot20 = 0, slot6 - 1 do
					for slot24 = 0, slot5 - 1 do
						slot25, slot26, slot27, slot28 = slot8.getPixel(slot8, slot13 + slot24, slot14 + slot20)

						if slot28 and slot28 > 0 and math.floor((slot25 or 0) * 255 + 0.5) == 162 and math.floor((slot26 or 0) * 255 + 0.5) == 32 and math.floor((slot27 or 0) * 255 + 0.5) == 18 then
							slot9 = slot9 + slot24 + 0.5
							slot10 = slot10 + slot20 + 0.5
							slot11 = slot11 + 1
						end
					end
				end
			end
		end

		slot12, slot13 = nil

		if slot11 <= 0 then
			slot13 = slot6 * 0.265625
			slot12 = slot5 * 0.796875
		else
			slot13 = slot10 / slot11
			slot12 = slot9 / slot11
		end

		if (tonumber(slot0 and slot0.facing) or -1) < 0 then
			slot12 = slot5 - slot12
		end

		slot15 = (tonumber(slot2) or 32) / math.max(1, slot5)

		return (tonumber(slot0 and slot0.x) or 0) - slot5 * slot15 * 0.5 + slot12 * slot15, (tonumber(slot0 and slot0.y) or 0) - slot6 * slot15 * 0.5 + slot13 * slot15, slot11
	end
	razorscaleElder.getProjectileAnchor = razorscaleElderGetProjectileAnchor
	local function razorscaleElderUpdateSkillHelper4(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot12, slot13, slot15, slot16, slot17, slot18, slot21, slot23
		slot0.projectiles = slot0.projectiles or {}
		slot3 = math.max(0.1, tonumber(slot1.razorscaleBladeFallDur) or 0.45)
		slot4 = math.max(40, tonumber(slot1.razorscaleBladeFallHeight) or 84)
		slot5 = math.max(1, (tonumber(slot2) or 32) / 32)
		slot6 = math.max(1, math.floor((tonumber(slot1.dmg) or 0) * (tonumber(slot1.razorscaleBladeDmgMul) or 0.5) + 0.5))
		slot7 = love and love.math and love.math.random or math.random

		if not razorscaleElderUpdateSkillHelper2(slot0, slot1) then
			return false
		end

		slot9, slot10 = razorscaleElderUpdateProjectileHelper1(slot8)
		slot12 = slot7() < math.max(0, math.min(1, tonumber(slot1.razorscaleBladeNearChance) or 0.6))
		slot13 = slot12 and math.max(0, tonumber(slot1.razorscaleBladeNearMin) or 2) or math.max(0, tonumber(slot1.razorscaleBladeMissMin) or 12)
		slot15 = razorscaleElderUpdateProjectileHelper2(slot13, slot12 and math.max(slot13, tonumber(slot1.razorscaleBladeNearMax) or 10) or math.max(slot13, tonumber(slot1.razorscaleBladeMissMax) or 24))
		slot16 = razorscaleElderUpdateProjectileHelper2(0, math.pi * 2)
		slot17, slot18 = razorscaleElderUpdateSkillHelper3(slot0, slot9 + math.cos(slot16) * slot15, slot10 + math.sin(slot16) * slot15, 8 * slot5 + slot5, 20 * slot5)
		slot21 = math.min(slot18 - slot4, (tonumber(slot0.area and slot0.area.y) or 0) - 8 * slot5 - 2)
		slot23 = {
			kind = "arrow",
			vx = 0,
			life = 30,
			alive = true,
			side = "enemy",
			frame = 1,
			battleSkillDamage = true,
			animT = 0,
			animFrames = 4,
			visualOnly = true,
			razorscaleBlade = true,
			razorscaleState = "falling",
			asset = "RazorscaleElderProjectile",
			x = slot17,
			y = slot21,
			startX = slot17,
			startY = slot21,
			groundX = slot17,
			groundY = slot18,
			vy = math.max(1, slot18 - slot21) / slot3,
			rot = math.pi * 0.5,
			dmg = slot6,
			scale = slot5,
			owner = slot1,
			chainCast = require("src.game.combat").chain_casting.capture(slot1),
			razorscaleSerial = tonumber(slot1._razorscaleRainSerial) or 0,
			razorscaleNearDrop = slot12,
			razorscaleTarget = slot8,
			razorscaleReturnSpeed = math.max(40, tonumber(slot1.razorscaleBladeReturnSpeed) or 230),
			razorscaleFallHits = {},
			razorscaleReturnHits = {}
		}
		slot0.projectiles[#slot0.projectiles + 1] = slot23

		require("src.game.enemy_skills").razorscale.blade(slot1, slot23)

		return true
	end
	local function razorscaleElderUpdateSkill(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot14, slot15, slot16
		if not slot0 or not razorscaleElder.matches(slot1) then
			return false
		end

		slot5 = math.max(0, tonumber(slot2) or 0)

		if slot1.alive == false or slot1.dying or (tonumber(slot1.hp) or 0) <= 0 then
			slot1._razorscaleRainActive = false
			slot1._razorscaleRainCasting = false
			slot1._razorscaleRainReleasing = false

			return false
		end

		slot6 = false
		slot7 = ipairs
		slot9 = slot0.allies or {}

		for slot10, slot11 in slot7(slot9) do
			if razorscaleElderUpdateSkillHelper1(slot11) then
				slot6 = true

				break
			end
		end

		if not slot6 then
			slot1._razorscaleRainCdT = 0
			slot1._razorscaleRainActive = false
			slot1._razorscaleRainCasting = false
			slot1._razorscaleRainReleasing = false
			slot1._razorscaleRainFirstTriggered = false
			slot1._razorscaleRainRecallSerial = slot1._razorscaleRainSerial
			slot1._razorscaleRainRecallT = nil
			slot1._razorscaleRainWaitingSerial = nil

			return false
		end

		if slot1._razorscaleRainRecallT then
			slot1._razorscaleRainRecallT = math.max(0, (tonumber(slot1._razorscaleRainRecallT) or 0) - slot5)

			if slot1._razorscaleRainRecallT <= 0 then
				slot1._razorscaleRainRecallSerial = slot1._razorscaleRainWaitingSerial
				slot1._razorscaleRainRecallT = nil
				slot1._razorscaleRainWaitingSerial = nil
			end
		end

		slot1._razorscaleRainCdT = math.min(slot1._razorscaleRainFirstTriggered and math.max(0.1, tonumber(slot1.razorscaleRainCd) or 9) or math.max(0.1, tonumber(slot1.razorscaleRainFirstDelay) or 5), (tonumber(slot1._razorscaleRainCdT) or 0) + slot5)

		if not slot1._razorscaleRainActive and not slot1._razorscaleRainCasting and not slot1._razorscaleRainReleasing and slot4 ~= false then
			slot8 = slot1.anim and slot1.anim.name or "idle"
			slot9 = slot8 == "attack" or slot8 == "attack2" or slot8 == "attack3" or slot8 == "skill" or slot8 == "jump"

			if slot7 <= slot1._razorscaleRainCdT and not slot9 and (tonumber(slot1.stunT) or 0) <= 0 then
				slot1._razorscaleRainCdT = 0
				slot1._razorscaleRainFirstTriggered = true
				slot1._razorscaleRainCasting = true
				slot1._razorscaleRainActive = false
				slot1._razorscaleRainSerial = (tonumber(slot1._razorscaleRainSerial) or 0) + 1
				slot1._razorscaleRainTargetBag = nil
				slot1._razorscaleRainRecallT = nil
				slot1._razorscaleRainWaitingSerial = nil
				slot1._razorscaleRainT = 0
				slot1._razorscaleRainVolleysFired = 0
				slot1._razorscaleRainLandedCount = 0

				require("src.game.enemy_skills").razorscale.rain(slot0, slot1)

				slot1._meleeLoop = false
				slot1._pendingGoblinHit = nil
				slot1._pendingOrcHit = nil
				slot1._pendingHowlHit = nil
				slot1.shotPending = false
				slot1.pendingTarget = nil
				slot1.coolTicks = math.max(tonumber(slot1.coolTicks) or 0, math.floor(math.max(0.1, tonumber(slot1.razorscaleRainDur) or 4) * 60 + 0.5))
				slot11 = nil
				slot12 = ipairs
				slot14 = slot0.allies or {}

				for slot15, slot16 in slot12(slot14) do
					if razorscaleElderUpdateSkillHelper1(slot16) then
						slot11 = slot16

						break
					end
				end

				if slot11 then
					slot1.facing = (tonumber(slot11.x) or 0) >= (tonumber(slot1.x) or 0) and 1 or -1
				end

				if slot1.anim then
					slot1.anim.name = "attack2"
					slot1.anim.frame = 1
					slot1.anim.t = 0
				end
			end
		end

		if slot1._razorscaleRainCasting then
			if slot1.anim and slot1.anim.name == "attack2" and (tonumber(slot1.anim.frame) or 1) >= 4 then
				slot1.anim.frame = 4
				slot1.anim.t = 0
				slot1._razorscaleRainCasting = false
				slot1._razorscaleRainActive = true
			elseif slot1.anim and slot1.anim.name ~= "attack2" then
				slot1.anim.name = "attack2"
				slot1.anim.frame = 1
				slot1.anim.t = 0
			end
		end

		if slot1._razorscaleRainActive then
			slot10 = 0.1
			slot10 = math.max(0.05, tonumber(slot1.razorscaleRainInterval) or 0.5)
			slot1._razorscaleRainT = math.min(math.max(slot10, tonumber(slot1.razorscaleRainDur) or 4), (tonumber(slot1._razorscaleRainT) or 0) + slot5)

			if math.max(1, math.floor(tonumber(slot1.razorscaleRainVolleys) or 8)) > (tonumber(slot1._razorscaleRainVolleysFired) or 0) then
				slot11 = slot1._razorscaleRainT
				slot12 = tonumber(slot1._razorscaleRainVolleysFired) or 0

				while math.max(1, math.floor(tonumber(slot1.razorscaleRainVolleys) or 8)) > (tonumber(slot1._razorscaleRainVolleysFired) or 0) and slot11 >= (slot12 + 1) * slot10 do
					razorscaleElderUpdateSkillHelper4(slot0, slot1, slot3)

					slot1._razorscaleRainVolleysFired = (tonumber(slot1._razorscaleRainVolleysFired) or 0) + 1
				end
			end

			if slot8 <= slot1._razorscaleRainT then
				slot1._razorscaleRainActive = false
				slot1._razorscaleRainReleasing = true

				if slot1.anim then
					slot1.anim.name = "attack2"
					slot1.anim.frame = 4
					slot1.anim.t = 0
				end

				slot1._razorscaleRainWaitingSerial = slot1._razorscaleRainSerial

				if slot9 <= (tonumber(slot1._razorscaleRainLandedCount) or 0) then
					slot1._razorscaleRainRecallT = math.max(0.1, tonumber(slot1.razorscaleBladeGroundDur) or 2)
				end

				slot1._razorscaleRainT = nil
				slot1._razorscaleRainVolleysFired = nil
			end
		end

		return slot1._razorscaleRainActive == true
	end
	razorscaleElder.updateSkill = razorscaleElderUpdateSkill
	local function razorscaleElderUpdateProjectile(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18
		if not slot0 or not slot1 or not slot1.razorscaleBlade then
			return false
		end

		slot5 = slot1.owner

		if not slot5 or slot5.alive == false or slot5.dying or (tonumber(slot5.hp) or 0) <= 0 then
			slot1.alive = false

			return true
		end

		slot6 = math.max(0, tonumber(slot2) or 0)
		slot7 = tonumber(slot1.x) or 0
		slot8 = tonumber(slot1.y) or 0

		if (slot1.razorscaleState or "falling") == "falling" then
			slot1.y = math.min(tonumber(slot1.groundY) or slot8, slot8 + (tonumber(slot1.vy) or 0) * slot6)

			if not slot1.razorscaleFallHitDone and razorscaleElderUpdateProjectileHelper5(slot0, slot1, slot7, slot8, slot1.x, slot1.y, slot1.razorscaleFallHits, slot3, slot4, 1) > 0 then
				slot1.razorscaleFallHitDone = true
			end

			if slot10 <= slot1.y then
				slot1.x = tonumber(slot1.groundX) or slot1.x
				slot1.y = slot10
				slot1.vy = 0
				slot1.vx = 0
				slot1.razorscaleState = "grounded"
				slot11 = love and love.math and love.math.random or math.random
				slot1.razorscaleGroundRot = math.pi * 0.5 + math.rad(razorscaleElderUpdateProjectileHelper2(7, 16)) * (slot11() < 0.5 and -1 or 1)
				slot1.razorscaleGroundFrame = slot11() < 0.5 and 2 or 4
				slot1.rot = slot1.razorscaleGroundRot
				slot1.frame = slot1.razorscaleGroundFrame
				slot1.animT = 0

				if not slot1._razorscaleLandingCounted and tonumber(slot1.razorscaleSerial) == tonumber(slot5._razorscaleRainSerial) then
					slot1._razorscaleLandingCounted = true
					slot5._razorscaleRainLandedCount = (tonumber(slot5._razorscaleRainLandedCount) or 0) + 1
					slot14 = math.max(1, math.floor(tonumber(slot5.razorscaleRainVolleys) or 8))

					if tonumber(slot5._razorscaleRainWaitingSerial) == tonumber(slot1.razorscaleSerial) and slot14 <= slot5._razorscaleRainLandedCount and not slot5._razorscaleRainRecallT then
						slot5._razorscaleRainRecallT = math.max(0.1, tonumber(slot5.razorscaleBladeGroundDur) or 2)
					end
				end
			end
		elseif slot9 == "grounded" then
			slot1.rot = slot1.razorscaleGroundRot or slot1.rot
			slot1.frame = slot1.razorscaleGroundFrame or slot1.frame
			slot1.animT = 0

			if tonumber(slot5._razorscaleRainRecallSerial) == tonumber(slot1.razorscaleSerial) then
				slot1.razorscaleState = "returning"
				slot1.razorscaleGroundFrame = nil
				slot1.razorscaleGroundRot = nil
			end
		elseif slot9 == "returning" then
			slot10, slot11 = razorscaleElderUpdateProjectileHelper1(slot5)
			slot12 = slot10 - slot7
			slot13 = slot11 - slot8

			if math.sqrt(slot12 * slot12 + slot13 * slot13) <= math.max(5, (tonumber(slot1.razorscaleReturnSpeed) or 230) * slot6) then
				slot1.y = slot11
				slot1.x = slot10

				if not slot1.razorscaleReturnHitDone and razorscaleElderUpdateProjectileHelper5(slot0, slot1, slot7, slot8, slot1.x, slot1.y, slot1.razorscaleReturnHits, slot3, slot4, 1) > 0 then
					slot1.razorscaleReturnHitDone = true
				end

				slot1.alive = false
			elseif slot14 > 1e-06 then
				slot17 = slot12 / slot14
				slot18 = slot13 / slot14
				slot1.x = slot7 + slot17 * slot16
				slot1.y = slot8 + slot18 * slot16
				slot1.vy = slot18 * slot15
				slot1.vx = slot17 * slot15
				slot1.rot = razorscaleElderUpdateProjectileHelper3(slot17, slot18)

				if not slot1.razorscaleReturnHitDone and razorscaleElderUpdateProjectileHelper5(slot0, slot1, slot7, slot8, slot1.x, slot1.y, slot1.razorscaleReturnHits, slot3, slot4, 1) > 0 then
					slot1.razorscaleReturnHitDone = true
				end
			end
		end

		return true
	end
	razorscaleElder.updateProjectile = razorscaleElderUpdateProjectile
end

do -- ferretCourier
	ferretCourier = {}
	local function ferretCourierRemainingCooldownHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and not slot0._venomMawSwallowed and (tonumber(slot0.hp) or 1) > 0
	end
	local function ferretCourierRemainingCooldownHelper2(slot0)
		local slot1
		if not slot0 then
			return false
		end

		slot1 = slot0.state

		return slot0.active == true or slot1 == "active" or slot1 == "casting" or slot1 == "precast" or slot1 == "pre"
	end
	local function ferretCourierRemainingCooldown(slot0, slot1)
		local slot2, slot3, slot5
		if slot1 == slot0 or not ferretCourierRemainingCooldownHelper1(slot1) then
			return nil
		end

		if (tonumber(slot1.skill and slot2.cd) or 0) <= 0 or ferretCourierRemainingCooldownHelper2(slot2) or slot2.ready == true then
			return nil
		end

		if slot3 - (tonumber(slot2.cdT) or 0) <= 0 then
			return nil
		end

		return slot5
	end
	ferretCourier.remainingCooldown = ferretCourierRemainingCooldown
	local function ferretCourierSameLaneHelper1(slot0, slot1)
		local slot2
		if require("src.game.combat").stage6_rift.entityLane(slot0, slot1) == nil then
			slot2 = slot1._stage6WaveLane == "upper" and -1 or slot1._stage6WaveLane == "lower" and 1 or nil
		end

		return slot2
	end
	local function ferretCourierSameLane(slot0, slot1)
		local slot2, slot3
		if not slot0 or not slot1 then
			return true
		end

		slot2 = slot0._awakeningBattle or slot1._awakeningBattle or rawget(_G, "battlefield")

		if not slot2 or tonumber(slot2.stage or slot2.currentStage or 1) ~= 6 then
			return true
		end

		slot3 = ferretCourierSameLaneHelper1(slot2, slot0)

		return slot3 == nil or ferretCourierSameLaneHelper1(slot2, slot1) == slot3
	end
	ferretCourier.sameLane = ferretCourierSameLane
	local function ferretCourierIsValidTarget(slot0, slot1)
		return ferretCourier.remainingCooldown(slot0, slot1) ~= nil and not require("src.game.unit_abilities").dimensional_duel.separated(nil, slot0, slot1) and ferretCourier.sameLane(slot0, slot1)
	end
	ferretCourier.isValidTarget = ferretCourierIsValidTarget
	local function ferretCourierFindTargets(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot9, slot10, slot11, slot12, slot13, slot14
		slot2 = math.max(1, math.floor(tonumber(slot2) or 1))
		slot4 = tonumber(slot0 and slot0.x) or 0
		slot5 = tonumber(slot0 and slot0.y) or 0
		slot6 = {}
		slot7 = ipairs
		slot9 = slot1 or {}

		for slot10, slot11 in slot7(slot9) do
			if ferretCourier.remainingCooldown(slot0, slot11) and (not slot3 or not slot3[slot11]) and ferretCourier.sameLane(slot0, slot11) then
				slot13 = (tonumber(slot11.x) or 0) - slot4
				slot14 = (tonumber(slot11.y) or 0) - slot5
				slot6[#slot6 + 1] = {
					ally = slot11,
					remaining = slot12,
					distance = slot13 * slot13 + slot14 * slot14
				}
			end
		end

		table.sort(slot6, function (slot0, slot1)
			if slot0.remaining ~= slot1.remaining then
				return slot1.remaining < slot0.remaining
			end

			return slot0.distance < slot1.distance
		end)

		slot7 = {}
		slot11 = slot2

		for slot11 = 1, math.min(slot11, #slot6) do
			slot7[slot11] = slot6[slot11].ally
		end

		return slot7
	end
	ferretCourier.findTargets = ferretCourierFindTargets
	local function ferretCourierFindTarget(slot0, slot1, slot2)
		local slot4
		slot4 = ferretCourier.findTargets(slot0, slot1, 1, slot2)[1]

		return slot4, slot4 and ferretCourier.remainingCooldown(slot0, slot4) or nil
	end
	ferretCourier.findTarget = ferretCourierFindTarget
	local function ferretCourierApply(slot0, slot1)
		local slot2, slot3, slot4, slot6, slot7
		if not ferretCourier.isValidTarget(nil, slot0) then
			return false, 0
		end

		slot4 = tonumber(slot2.cdT) or 0

		if math.max(0, math.min(tonumber(slot0.skill.cd) or 0, slot4 + math.max(0, tonumber(slot1) or 2)) - slot4) <= 0 then
			return false, 0
		end

		slot2.cdT = slot6

		require("src.game.awakening").externalCooldown(slot0, slot7)

		if slot3 <= slot6 then
			slot2.ready = true
		end

		slot0.hitFlash = {
			dur = 0.22,
			t = 0,
			color = {
				0.96,
				0.82,
				0.35
			}
		}

		return true, slot7
	end
	ferretCourier.apply = ferretCourierApply
	local function ferretCourierUpdateVisualHelper1(slot0, slot1, slot2, slot3)
		slot0.ferretAnim = slot1
		slot0.animFrames = slot2
		slot0.ferretAnimSpeed = slot3
		slot0.frame = 1
		slot0.animT = 0
	end
	local function ferretCourierUpdateVisualHelper2(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13
		slot8 = slot1 - (tonumber(slot0.x) or 0)
		slot9 = slot2 - (tonumber(slot0.y) or 0)

		if math.sqrt(slot8 * slot8 + slot9 * slot9) <= math.max(0, slot5 or 0) then
			slot0.y = slot2
			slot0.x = slot1
			slot0.vy = 0
			slot0.vx = 0

			return true, 0
		end

		slot11 = slot8 / slot10
		slot12 = slot9 / slot10
		slot13 = math.min(slot10, math.max(0, slot3 or 0) * math.max(0, slot4 or 0))
		slot0.y = slot7 + slot12 * slot13
		slot0.x = slot6 + slot11 * slot13
		slot0.vy = slot12 * (slot3 or 0)
		slot0.vx = slot11 * (slot3 or 0)
		slot0.dirY = slot12
		slot0.dirX = slot11

		if math.abs(slot8) > 0.001 then
			slot0.ferretFacing = slot8 >= 0 and 1 or -1
		end

		slot0.rot = 0

		return slot10 <= slot13, math.max(0, slot10 - slot13)
	end
	local function ferretCourierUpdateVisualHelper3(slot0)
		local slot1
		slot1 = math.max(0, math.min(1, tonumber(slot0) or 0))

		return slot1 * slot1 * (3 - 2 * slot1)
	end
	local function ferretCourierUpdateVisualHelper4(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot9, slot10, slot11, slot12, slot13, slot14
		slot3 = nil
		slot4 = math.huge
		slot5 = tonumber(slot0 and slot0.x) or 0
		slot6 = tonumber(slot0 and slot0.y) or 0
		slot7 = ipairs
		slot9 = slot1 or {}

		for slot10, slot11 in slot7(slot9) do
			if slot11 ~= slot0.owner and ferretCourierRemainingCooldownHelper1(slot11) and (not slot2 or not slot2[slot11]) and ferretCourier.sameLane(slot0.owner, slot11) then
				slot12 = (tonumber(slot11.x) or 0) - slot5
				slot13 = (tonumber(slot11.y) or 0) - slot6

				if slot4 > slot12 * slot12 + slot13 * slot13 then
					slot4 = slot14
					slot3 = slot11
				end
			end
		end

		if slot3 then
			return slot3
		end

		if ferretCourierRemainingCooldownHelper1(slot0 and slot0.owner) then
			return slot0.owner
		end

		return nil
	end
	local function ferretCourierUpdateVisualHelper5(slot0)
		slot0.ferretCourierState = "poof"
		slot0.ferretPoofT = 0
		slot0.alpha = 1
		slot0.frame = math.max(1, tonumber(slot0.frame) or 1)
		slot0.animT = 0
		slot0.ferretAnimSpeed = math.huge
		slot0.vy = 0
		slot0.vx = 0
		slot0._shrinkScalePoof = {
			t = 0,
			dur = 0.4,
			kind = "shrink"
		}
	end
	local function ferretCourierUpdateVisualHelper6(slot0, slot1)
		slot0.ferretDeliveredTargets = slot0.ferretDeliveredTargets or {}

		if slot1 then
			slot0.ferretDeliveredTargets[slot1] = true
		end

		slot0.ferretDeliveriesCompleted = (tonumber(slot0.ferretDeliveriesCompleted) or 0) + 1
	end
	local function ferretCourierUpdateVisualHelper7(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9
		slot2 = slot0.ferretDeliveredTargets or {}

		if slot0._awakeningOriginalDeliveries and slot0._awakeningOriginalDeliveries <= (slot0.ferretDeliveriesCompleted or 0) then
			return slot0._awakeningDelivery and not slot2[slot3] and ferretCourier.isValidTarget(slot0.owner, slot3) and slot3 or nil
		end

		slot3 = ipairs
		slot5 = slot0.ferretCourierTargets or {}

		for slot6, slot7 in slot3(slot5) do
			if not slot2[slot7] and slot7 ~= slot0._awakeningDelivery and ferretCourier.isValidTarget(slot0.owner, slot7) then
				return slot7
			end
		end

		slot3 = {}

		for slot7, slot8 in pairs(slot2) do
			slot3[slot7] = slot8
		end

		if slot0._awakeningDelivery then
			slot3[slot0._awakeningDelivery] = true
		end

		if ferretCourier.findTarget(slot0.owner, slot1, slot3) then
			return slot4
		end

		slot5 = ipairs
		slot7 = slot0.ferretCourierTargets or {}

		for slot8, slot9 in slot5(slot7) do
			if slot9 ~= slot0._awakeningDelivery and not slot2[slot9] and ferretCourierRemainingCooldownHelper1(slot9) and ferretCourier.sameLane(slot0.owner, slot9) then
				return slot9
			end
		end

		return nil
	end
	local function ferretCourierUpdateVisual(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12
		if not slot0 or not slot0.alive then
			return false
		end

		slot2 = math.max(0, tonumber(slot2) or 0)
		slot3 = math.max(1, tonumber(slot3) or 32)

		if (slot0.ferretCourierState or "emerge") == "emerge" then
			slot0.vy = 0
			slot0.vx = 0
			slot0.ferretAnim = "idle"
			slot0.animFrames = 4
			slot0.ferretAnimSpeed = slot0.ferretIdleAnimSpeed or 0.18
			slot0.ferretStateT = (slot0.ferretStateT or 0) + slot2
			slot5 = math.max(0.01, slot0.ferretEmergenceDuration or 0.85)
			slot0.ferretReveal = ferretCourierUpdateVisualHelper3(slot0.ferretStateT / slot5)
			slot0.ferretRiseOffset = 0
			slot0.alpha = 1

			if slot5 <= slot0.ferretStateT then
				slot0.ferretCourierState = "outbound"
				slot0.ferretStateT = 0
				slot0.ferretReveal = 1

				ferretCourierUpdateVisualHelper1(slot0, "walk", 6, slot0.ferretWalkAnimSpeed or 0.16)
			end

			return true
		end

		if slot4 == "outbound" then
			slot0.alpha = 1

			if ferretCourierUpdateVisualHelper2(slot0, tonumber(slot0.ferretBaseX) or tonumber(slot0.x) or 0, tonumber(slot0.ferretBaseY) or tonumber(slot0.y) or 0, slot0.ferretMoveSpeed or 84, slot2, math.max(2, slot3 * 0.05)) then
				slot0.ferretCourierState = "pickup"
				slot0.ferretStateT = 0
				slot0.alpha = 1
				slot0.vy = 0
				slot0.vx = 0
			end

			return true
		end

		if slot4 == "pickup" then
			slot0.vy = 0
			slot0.vx = 0
			slot0.alpha = 1
			slot0.ferretStateT = (slot0.ferretStateT or 0) + slot2

			if slot0.ferretStateT >= (slot0.ferretPickupDuration or 0.42) then
				slot0.ferretCourierState = "return"
				slot0.ferretStateT = 0
				slot0.ferretBaseDepartX = tonumber(slot0.x) or 0
				slot0.ferretBaseDepartY = tonumber(slot0.y) or 0
				slot0.alpha = 1

				ferretCourierUpdateVisualHelper1(slot0, "walk2", 6, slot0.ferretWalkAnimSpeed or 0.16)
			end

			return true
		end

		if slot4 == "return" then
			slot5 = slot0.ferretCourierTarget
			slot7 = slot0.ferretDeliveredTargets

			if slot0._awakeningDelivery and slot0._awakeningOriginalDeliveries and (slot0.ferretDeliveriesCompleted or 0) < slot0._awakeningOriginalDeliveries then
				slot7 = {}
				slot8 = pairs
				slot10 = slot6 or {}

				for slot11, slot12 in slot8(slot10) do
					slot7[slot11] = slot12
				end

				slot7[slot0._awakeningDelivery] = true
			end

			if slot0._awakeningDelivery == slot5 and slot0._awakeningOriginalDeliveries and slot0._awakeningOriginalDeliveries <= (slot0.ferretDeliveriesCompleted or 0) then
				if not ferretCourier.isValidTarget(slot0.owner, slot5) then
					ferretCourierUpdateVisualHelper5(slot0)

					return true
				end
			elseif not ferretCourierRemainingCooldownHelper1(slot5) then
				if not ferretCourier.findTarget(slot0.owner, slot1, slot7) and slot7 ~= slot6 and ferretCourier.findTarget(slot0.owner, slot1, slot6) and slot5 == slot0._awakeningDelivery then
					slot0._awakeningDelivery = nil
				end

				if not slot5 then
					slot5 = ferretCourierUpdateVisualHelper4(slot0, slot1, slot7)
				end
			elseif not ferretCourier.isValidTarget(slot0.owner, slot5) then
				if not ferretCourier.findTarget(slot0.owner, slot1, slot7) and slot7 ~= slot6 and ferretCourier.findTarget(slot0.owner, slot1, slot6) and slot8 == slot0._awakeningDelivery then
					slot0._awakeningDelivery = nil
				end

				slot5 = slot8 or ferretCourier.sameLane(slot0.owner, slot5) and slot5 or ferretCourierUpdateVisualHelper4(slot0, slot1, slot7)
			end

			slot0.ferretCourierTarget = slot5

			if not slot5 then
				ferretCourierUpdateVisualHelper5(slot0)

				return true
			end

			slot9 = tonumber(slot5.x) or 0
			slot0.alpha = 1

			if ferretCourierUpdateVisualHelper2(slot0, slot9 - ((tonumber(slot0.x) or 0) <= slot9 and 1 or -1) * slot3 * 0.34, tonumber(slot5.y) or 0, slot0.ferretMoveSpeed or 84, slot2, math.max(2, slot3 * 0.05)) then
				slot0.ferretCourierState = "give"
				slot0.ferretStateT = 0
				slot0.ferretGiveT = 0
				slot0.ferretDelivered = false
				slot0.ferretFacing = slot11
				slot0.alpha = 1
				slot0.vy = 0
				slot0.vx = 0

				ferretCourierUpdateVisualHelper1(slot0, "give", 5, slot0.ferretGiveAnimSpeed or 0.18)
			end

			return true
		end

		if slot4 == "give" then
			slot0.vy = 0
			slot0.vx = 0
			slot0.alpha = 1
			slot0.ferretGiveT = (slot0.ferretGiveT or 0) + slot2
			slot5 = math.max(0.01, slot0.ferretGiveAnimSpeed or 0.18)

			if not slot0.ferretDelivered and slot0.ferretGiveT >= slot5 * 2 then
				if ferretCourier.isValidTarget(slot0.owner, slot0.ferretCourierTarget) then
					require("src.game.awakening").deliver(slot0.owner._awakeningBattle, slot0, slot0.ferretCourierTarget, ferretCourier.apply)
				end

				slot0.ferretDelivered = true
			end

			if slot0.ferretGiveT >= slot5 * 5 then
				slot0.frame = 5

				ferretCourierUpdateVisualHelper6(slot0, slot0.ferretCourierTarget)

				slot7 = nil

				if math.max(1, math.floor(tonumber(slot0.ferretMaxDeliveries) or 1)) > (slot0.ferretDeliveriesCompleted or 0) then
					slot7 = ferretCourierUpdateVisualHelper7(slot0, slot1)
				end

				if not slot7 then
					ferretCourierUpdateVisualHelper5(slot0)
				else
					slot0.ferretCourierTarget = slot7
					slot0.ferretCourierState = "return"
					slot0.ferretStateT = 0
					slot0.ferretGiveT = 0
					slot0.ferretDelivered = false

					ferretCourierUpdateVisualHelper1(slot0, "walk2", 6, slot0.ferretWalkAnimSpeed or 0.16)
				end
			end

			return true
		end

		if slot4 == "poof" then
			slot0.vy = 0
			slot0.vx = 0
			slot0.ferretPoofT = (slot0.ferretPoofT or 0) + slot2
			slot0.alpha = slot0.ferretPoofT < 0.04 and 1 or 0

			if slot0._shrinkScalePoof then
				slot0._shrinkScalePoof.t = slot0.ferretPoofT
			end

			if slot0.ferretPoofT >= 0.4 then
				slot0._shrinkScalePoof = nil
				slot0.alive = false
			end

			return slot0.alive ~= false
		end

		slot0.alive = false

		return false
	end
	ferretCourier.updateVisual = ferretCourierUpdateVisual
end

do -- tricksterCharm
	tricksterCharm = {}
	local function tricksterCharmIsValidTargetHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (tonumber(slot0.hp) or 0) > 0
	end
	local function tricksterCharmIsValidTargetHelper2(slot0)
		return slot0 and (slot0.isBoss == true or slot0.isFinalBoss == true or slot0.finalBoss == true)
	end
	local function tricksterCharmFindNearestHelper1(slot0, slot1)
		local slot2, slot3
		slot2 = (tonumber(slot1 and slot1.x) or 0) - (tonumber(slot0 and slot0.x) or 0)
		slot3 = (tonumber(slot1 and slot1.y) or 0) - (tonumber(slot0 and slot0.y) or 0)

		return slot2 * slot2 + slot3 * slot3
	end
	local function tricksterCharmApplyHelper1(slot0, slot1)
		if not slot0 or not slot0.anim then
			return
		end

		if slot0.anim.name ~= slot1 then
			slot0.anim.name = slot1
			slot0.anim.frame = 1
			slot0.anim.t = 0
		end
	end
	local function tricksterCharmApplyHelper2(slot0)
		if not slot0 then
			return
		end

		slot0.target = nil
		slot0.pendingTarget = nil
		slot0.shotPending = false
		slot0._meleeLoop = false
		slot0._pendingGoblinHit = nil
		slot0._pendingOrcHit = nil
		slot0._pendingHowlHit = nil
		slot0._pendingJesterPrankHit = nil
		slot0._pendingLizardHunterThrow = nil
		slot0._stingerNeedlePending = nil
		slot0._stingerNeedleFired = false
		slot0._eyeWarlockOrbPending = nil
		slot0._eyeWarlockOrbTarget = nil
		slot0._eyeWarlockOrbCdT = 0
		slot0._archRunePending = false
		slot0._archRuneFired = false
		slot0._archRuneTarget = nil
		slot0._archRuneCdT = 0
		slot0._archRageCasting = false
		slot0._bloodMoonSlashCasting = false
		slot0._bloodMoonSlashFired = false
		slot0._bloodMoonSlashTarget = nil
		slot0._bloodtailStingCasting = false
		slot0._bloodtailStingApplied = false
		slot0._bloodtailStingTarget = nil
		slot0._beholderGazePending = false
		slot0._beholderGazeFired = false
		slot0._beholderGazeTarget = nil
		slot0._beholderGazePreDelayT = 0
		slot0._gazerGazeCasting = nil
		slot0._gazerGazeShot = false
		slot0._curseDollCasting = false
		slot0._curseDollFired = false
		slot0._curseDollTarget = nil
		slot0._huntingCommandCasting = false
		slot0._huntingCommandApplied = false
		slot0._lizardShamanSeedCasting = false
		slot0._lizardShamanSeedFired = false
		slot0._lizardShamanSeedTarget = nil
		slot0._dragonkinBoilingCasting = false
		slot0._dragonkinBoilingApplied = false
		slot0._lizardWarlordRoarCasting = false
		slot0._lizardWarlordRoarApplied = false
		slot0._batSummonCasting = false
		slot0._batSummonFired = false
		slot0._summonPending = false
		slot0._summonFired = false
		slot0._howlPending = false
		slot0._howlApplied = false
		slot0._berserkPending = false
		slot0._berserkApplied = false
		slot0._berserkAuraPending = false
		slot0._berserkAuraApplied = false
		slot0._berserkAuraWindupT = nil
	end
	local function tricksterCharmIsValidTarget(slot0, slot1)
		return tricksterCharmIsValidTargetHelper1(slot0) and not slot0._tricksterCharm and not slot0._venomMawSwallowed and not tricksterCharmIsValidTargetHelper2(slot0) and require("src.game.combat").enemy_entry.canBeTargeted(slot1, slot0)
	end
	tricksterCharm.isValidTarget = tricksterCharmIsValidTarget
	local function tricksterCharmFindNearest(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot7, slot8, slot9, slot10
		slot3, slot4 = nil
		slot5 = ipairs
		slot7 = slot1 or {}

		for slot8, slot9 in slot5(slot7) do
			if slot9 ~= slot0 and tricksterCharm.isValidTarget(slot9, slot2) and not require("src.game.unit_abilities").dimensional_duel.separated(slot2, slot0, slot9) then
				slot10 = tricksterCharmFindNearestHelper1(slot0, slot9)

				if not slot4 or slot10 < slot4 then
					slot4 = slot10
					slot3 = slot9
				end
			end
		end

		return slot3, slot4 and math.sqrt(slot4) or math.huge
	end
	tricksterCharm.findNearest = tricksterCharmFindNearest
	local function tricksterCharmFindNearestMany(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot7, slot8, slot9, slot10
		slot4 = {}
		slot5 = ipairs
		slot7 = slot1 or {}

		for slot8, slot9 in slot5(slot7) do
			if slot9 ~= slot0 and tricksterCharm.isValidTarget(slot9, slot3) and not require("src.game.unit_abilities").dimensional_duel.separated(slot3, slot0, slot9) then
				slot4[#slot4 + 1] = {
					entity = slot9,
					distance = tricksterCharmFindNearestHelper1(slot0, slot9),
					index = slot8
				}
			end
		end

		table.sort(slot4, function (slot0, slot1)
			if slot0.distance == slot1.distance then
				return slot0.index < slot1.index
			end

			return slot0.distance < slot1.distance
		end)

		slot5 = {}
		slot10 = math.max(0, math.floor(tonumber(slot2) or 1))

		for slot10 = 1, math.min(slot10, #slot4) do
			slot5[slot10] = slot4[slot10].entity
		end

		return slot5
	end
	tricksterCharm.findNearestMany = tricksterCharmFindNearestMany
	local function tricksterCharmUpdateHelper1(slot0, slot1)
		local slot2, slot3, slot4, slot6, slot7, slot8, slot9
		slot2, slot3 = nil
		slot4 = ipairs
		slot6 = slot1 or {}

		for slot7, slot8 in slot4(slot6) do
			if slot8 ~= slot0 and tricksterCharmIsValidTargetHelper1(slot8) and not slot8._tricksterCharm and not slot8._venomMawSwallowed and require("src.game.combat").enemy_entry.canBeTargeted(nil, slot8) then
				slot9 = tricksterCharmFindNearestHelper1(slot0, slot8)

				if not slot3 or slot9 < slot3 then
					slot3 = slot9
					slot2 = slot8
				end
			end
		end

		return slot2, slot3 and math.sqrt(slot3) or math.huge
	end
	local function tricksterCharmApply(slot0, slot1, slot2)
		if not tricksterCharm.isValidTarget(slot1) then
			return false
		end

		if require("src.game.unit_abilities").dimensional_duel.separated(nil, slot0, slot1) then
			return false
		end

		tricksterCharmApplyHelper2(slot1)

		slot1._tricksterCharm = {
			cooldown = 0,
			t = 0,
			hit = false,
			owner = slot0,
			chainCast = require("src.game.combat").chain_casting.capture(slot0),
			duration = math.max(0.01, tonumber(slot2) or 3)
		}

		require("src.game.awakening").charm(slot0._awakeningBattle, slot0, slot1, true)

		slot1._tricksterCharmControlled = true
		slot1._bossSkillBusy = false
		slot1._venomMawBusy = false
		slot1._forceRetarget = true
		slot1.hitFlash = {
			dur = 0.28,
			t = 0,
			color = {
				0.95,
				0.24,
				0.64
			}
		}

		tricksterCharmApplyHelper1(slot1, "idle")

		return true
	end
	tricksterCharm.apply = tricksterCharmApply
	local function tricksterCharmRelease(slot0, slot1)
		local slot2
		if not slot0 or not slot0._tricksterCharm then
			return false
		end

		tricksterCharmApplyHelper2(slot0)
		slot2 = slot0._tricksterCharm.owner
		slot0._tricksterCharm = nil

		require("src.game.awakening").charm(slot0._awakeningBattle, slot2, slot0, false, slot1)

		slot0._tricksterCharmControlled = nil
		slot0._forceRetarget = true

		tricksterCharmApplyHelper1(slot0, "idle")

		return true
	end
	tricksterCharm.release = tricksterCharmRelease
	local function tricksterCharmUpdate(slot0, slot1, slot2, slot3, slot4, slot5, slot6, slot7)
		local slot8, slot9, slot10, slot11, slot12, slot13, slot15, slot16, slot17, slot18, slot19, slot20, slot21, slot22
		if not (slot0 and slot0._tricksterCharm) then
			return false
		end

		if not tricksterCharmIsValidTargetHelper1(slot0) then
			tricksterCharm.release(slot0)

			return false
		end

		slot9 = math.max(0, tonumber(slot2) or 0)
		slot10 = math.max(0, tonumber(slot3) or slot9)
		slot8.t = (tonumber(slot8.t) or 0) + slot9

		if slot8.t >= (tonumber(slot8.duration) or 3) then
			tricksterCharm.release(slot0, true)

			return false
		end

		tricksterCharmApplyHelper2(slot0)

		slot0._tricksterCharmControlled = true
		slot0._bossSkillBusy = false
		slot0._venomMawBusy = false
		slot8.cooldown = math.max(0, (tonumber(slot8.cooldown) or 0) - slot9)
		slot11, slot12 = tricksterCharmUpdateHelper1(slot0, slot1)
		slot8.target = slot11
		slot0.target = slot11

		if not slot11 then
			slot8.attackT = nil
			slot8.hit = false

			tricksterCharmApplyHelper1(slot0, "idle")

			return true
		end

		slot0.facing = (tonumber(slot11.x) or 0) >= (tonumber(slot0.x) or 0) and 1 or -1

		if slot6 == false then
			slot8.attackT = nil
			slot8.hit = false

			tricksterCharmApplyHelper1(slot0, "idle")

			return true
		end

		slot13 = slot5 and slot5.animations and slot5.animations.attack
		slot15 = math.max(0.04, tonumber(slot13 and slot13.speed) or 0.1)
		slot16 = math.max(0.3, math.max(1, tonumber(slot13 and slot13.frames) or 4) * slot15)
		slot17 = math.min(slot16 - slot15 * 0.5, math.max(slot15, slot16 * 0.55))

		if slot8.attackT then
			slot8.attackT = slot8.attackT + slot9

			tricksterCharmApplyHelper1(slot0, "attack")

			if not slot8.hit and slot17 <= slot8.attackT then
				slot8.hit = true

				require("src.game.awakening").basicStart(slot0._awakeningBattle, slot0, slot11)

				if tricksterCharmIsValidTargetHelper1(slot11) and not slot11._tricksterCharm and type(slot4) == "function" then
					slot4(slot11, math.max(0, tonumber(slot0.dmg) or 0), slot0, nil, {
						basicAttack = true,
						tricksterCharm = true
					})
				end
			end

			if slot16 <= slot8.attackT then
				slot8.attackT = nil
				slot8.hit = false

				tricksterCharmApplyHelper1(slot0, "idle")
			end

			return true
		end

		if slot12 <= math.max(12, tonumber(slot0.distance) or 50) and slot8.cooldown <= 0 then
			slot8.attackT = 0
			slot8.hit = false
			slot8.cooldown = math.max(0.1, (tonumber(slot0.atkTicks) or 60) / 60)

			tricksterCharmApplyHelper1(slot0, "attack")

			return true
		end

		if slot18 >= slot12 then
			tricksterCharmApplyHelper1(slot0, "idle")
		else
			slot19 = (tonumber(slot11.x) or 0) - (tonumber(slot0.x) or 0)
			slot20 = (tonumber(slot11.y) or 0) - (tonumber(slot0.y) or 0)

			if math.sqrt(slot19 * slot19 + slot20 * slot20) > 0.001 then
				slot22 = math.min(math.max(0, slot12 - slot18 * 0.82), math.max(0, tonumber(slot7) or tonumber(slot0.speed) or 30) * slot10)
				slot0.x = (tonumber(slot0.x) or 0) + slot19 / slot21 * slot22
				slot0.y = (tonumber(slot0.y) or 0) + slot20 / slot21 * slot22
			end

			tricksterCharmApplyHelper1(slot0, "walk")
		end

		return true
	end
	tricksterCharm.update = tricksterCharmUpdate
end

do -- shrinkImprint
	local shrinkImprintDefaultDuration = 3
	local shrinkImprintDefaultAtkReduction = 0.1
	local shrinkImprintDefaultVisualScale = 0.75
	local shrinkImprintPeriodEpsilon = 0.016666666666666666
	local shrinkImprintPoofDuration = 0.4
	shrinkImprint = {}
	local function shrinkImprintGetAttackMultiplierHelper1(slot0, slot1, slot2)
		if (tonumber(slot0) or slot1) < slot1 then
			return slot1
		end

		if slot2 < slot0 then
			return slot2
		end

		return slot0
	end
	local function shrinkImprintGetAttackSpeedMultiplierHelper1(slot0)
		local slot1, slot2
		if not slot0 then
			return nil
		end

		if tonumber(slot0.atkPeriod) and slot1 > 0 then
			return slot1
		end

		if tonumber(slot0.atkTicks) and slot2 > 0 then
			return slot2 / 60
		end

		return nil
	end
	local function shrinkImprintTryApplyHelper1(slot0)
		local slot4, slot5, slot6, slot7
		if not slot0 or not slot0.imprints or slot0.isUndyingSoul then
			return nil
		end

		for slot4, slot5 in pairs(slot0.imprints) do
			if slot5 and slot5.id == "shrink" then
				if slot5.level and slot6[math.max(1, math.min(#require("src.data.constants").imprint.definitions.shrink.levels, math.floor(tonumber(slot5.level) or 1)))] and slot7.stats then
					return slot7.stats
				end

				return slot5.stats or {}
			end
		end

		return nil
	end
	local function shrinkImprintTryApply(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10
		if not slot0 or not slot1 or not slot0.alive or not slot1.alive or slot1.dying or slot0.side ~= "ally" then
			return false
		end

		slot3 = shrinkImprintTryApplyHelper1(slot0)

		if not slot3 then
			return false
		end

		slot4 = shrinkImprintGetAttackMultiplierHelper1(slot3.chance or 0.1, 0, 1)
		slot5 = slot2 or (love and love.math and love.math.random) or math.random

		if slot4 > slot5() then
			return false
		end

		slot6 = shrinkImprintGetAttackSpeedMultiplierHelper1(slot0) or 1
		slot7 = shrinkImprintGetAttackSpeedMultiplierHelper1(slot1) or 1
		slot8 = slot6 + shrinkImprintPeriodEpsilon
		slot9 = 1
		slot10 = shrinkImprint.getVisualScale(slot1) < 0.999

		if slot7 < slot8 then
			slot9 = shrinkImprintGetAttackMultiplierHelper1(slot7 / slot8, 0.05, 1)
		end

		slot1.shrinkDebuff = {
			dur = math.max(0, tonumber(slot3.duration) or shrinkImprintDefaultDuration),
			atkReduction = shrinkImprintGetAttackMultiplierHelper1(slot3.atkReduction or shrinkImprintDefaultAtkReduction, 0, 1),
			attackSpeedMultiplier = slot9,
			visualScale = shrinkImprintGetAttackMultiplierHelper1(slot3.visualScale or shrinkImprintDefaultVisualScale, 0.1, 1),
			source = slot0,
			sourceAttackPeriod = slot6
		}

		if not slot10 then
			slot1._shrinkScalePoof = {
				t = 0,
				kind = "shrink",
				dur = shrinkImprintPoofDuration
			}
		end

		require("src.game.combat").antidote_fruit.onDebuff(slot1)

		return true
	end
	shrinkImprint.tryApply = shrinkImprintTryApply
	local function shrinkImprintUpdate(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7
		slot2 = math.max(0, tonumber(slot1) or 0)
		slot3 = slot0 and slot0._shrinkScalePoof

		if slot3 then
			slot3.t = (tonumber(slot3.t) or 0) + slot2

			if (tonumber(slot3.dur) or shrinkImprintPoofDuration) <= slot3.t then
				slot0._shrinkScalePoof = nil
			end
		end

		if not slot0 or (not slot0.shrinkDebuff and not slot0._shrinkRay) then
			return false
		end

		slot4 = shrinkImprint.getVisualScale(slot0) < 0.999
		slot5 = slot0._shrinkRay

		if slot5 then
			slot5.dur = (tonumber(slot5.dur) or 0) - slot2

			if slot5.dur <= 0 then
				slot0._shrinkRay = nil
			end
		end

		slot6 = slot0.shrinkDebuff

		if slot6 then
			slot6.dur = (tonumber(slot6.dur) or 0) - slot2

			if slot6.dur <= 0 then
				slot0.shrinkDebuff = nil
			end
		end

		slot7 = slot0.shrinkDebuff ~= nil or slot0._shrinkRay ~= nil

		if slot4 and not slot7 then
			slot0._shrinkScalePoof = {
				t = 0,
				kind = "grow",
				dur = shrinkImprintPoofDuration
			}
		end

		return slot0.shrinkDebuff ~= nil
	end
	shrinkImprint.update = shrinkImprintUpdate
	local function shrinkImprintDirect(slot0, slot1)
		if slot0 and (slot0.isFirebreatherBurn or slot0.isPoison or slot0.isDamageOverTime) then
			return false
		end

		slot1 = slot1 or {}

		return not slot1.dot and not slot1.burn and not slot1.poison and not slot1.bleed and not slot1.damageOverTime and not slot1.reflected and not slot1.indirect and slot1.directDamage ~= false
	end
	shrinkImprint.direct = shrinkImprintDirect
	local function shrinkImprintGetAttackMultiplier(slot0, slot1, slot2)
		local slot3, slot4, slot5
		slot3 = 0
		slot4 = slot0 and slot0.shrinkDebuff

		if slot4 and (tonumber(slot4.dur) or 0) > 0 then
			slot3 = shrinkImprintGetAttackMultiplierHelper1(slot4.atkReduction or shrinkImprintDefaultAtkReduction, 0, 1)
		end

		slot5 = slot0 and slot0._shrinkRay

		if slot5 and (tonumber(slot5.dur) or 0) > 0 and shrinkImprint.direct(slot0, slot2) then
			slot3 = math.max(slot3, shrinkImprintGetAttackMultiplierHelper1(slot5.cut or 0, 0, 1))
		end

		return 1 - slot3
	end
	shrinkImprint.getAttackMultiplier = shrinkImprintGetAttackMultiplier
	local function shrinkImprintGetAttackSpeedMultiplier(slot0)
		local slot1, slot2, slot3, slot4
		slot1 = slot0 and slot0.shrinkDebuff

		if not slot1 or (tonumber(slot1.dur) or 0) <= 0 then
			return 1
		end

		slot2 = shrinkImprintGetAttackSpeedMultiplierHelper1(slot0) or 1
		slot3 = shrinkImprintGetAttackSpeedMultiplierHelper1(slot1.source) or tonumber(slot1.sourceAttackPeriod) or 1
		slot4 = slot3 + shrinkImprintPeriodEpsilon

		if slot4 <= slot2 then
			return 1
		end

		return shrinkImprintGetAttackMultiplierHelper1(slot2 / slot4, 0.05, 1)
	end
	shrinkImprint.getAttackSpeedMultiplier = shrinkImprintGetAttackSpeedMultiplier
	local function shrinkImprintGetVisualScale(slot0)
		local slot1, slot2, slot3
		slot1 = 1
		slot2 = slot0 and slot0.shrinkDebuff

		if slot2 and (tonumber(slot2.dur) or 0) > 0 then
			slot1 = shrinkImprintGetAttackMultiplierHelper1(slot2.visualScale or shrinkImprintDefaultVisualScale, 0.1, 1)
		end

		slot3 = slot0 and slot0._shrinkRay

		if slot3 and (tonumber(slot3.dur) or 0) > 0 then
			slot1 = math.min(slot1, shrinkImprintGetAttackMultiplierHelper1(slot3.scale or 1, 0.1, 1))
		end

		return slot1
	end
	shrinkImprint.getVisualScale = shrinkImprintGetVisualScale
	local function shrinkImprintGetPixelPerfectVisualScale(slot0, slot1, slot2)
		return shrinkImprint.snapVisualScale(shrinkImprint.getVisualScale(slot0), math.max(1, tonumber(slot1) or 32) / 32, slot2)
	end
	shrinkImprint.getPixelPerfectVisualScale = shrinkImprintGetPixelPerfectVisualScale
	local function shrinkImprintSnapVisualScale(slot0, slot1, slot2)
		local slot4
		if slot0 >= 0.999 then
			return slot0
		end

		if slot1 * math.max(0.01, tonumber(slot2) or 1) < 3.9999 then
			return slot0
		end

		return shrinkImprintGetAttackMultiplierHelper1(math.max(1, math.floor(slot4 * slot0 + 0.5)) / slot4, 0.1, 1)
	end
	shrinkImprint.snapVisualScale = shrinkImprintSnapVisualScale
	local function shrinkImprintGrowTexelPixels(slot0, slot1, slot2, slot3)
		local slot5, slot6, slot7, slot8, slot10, slot11, slot13
		slot6 = math.max(1, math.floor(slot0 * math.max(0.01, tonumber(slot1) or 1) + 0.5))
		slot7 = 1
		slot8 = math.max
		slot10 = 0
		slot11 = math.floor
		slot13 = tonumber(slot3) or 0

		for slot10 = slot7, slot8(slot10, slot11(slot13)) do
			slot6 = math.max(math.floor(slot6 + 0.0001) + 1, math.floor(slot5 * (1 + slot2 * slot10) + 0.5))
		end

		return slot6, slot6 / slot5
	end
	shrinkImprint.growTexelPixels = shrinkImprintGrowTexelPixels
end

do -- duelistSkillTargeting
	duelistSkillTargeting = { DEFAULT_RANGE = 35, CONTACT_PAD = 8 }
	local function duelistSkillTargetingGetRange(slot0)
		return math.max(1, tonumber(slot0 and slot0.range) or duelistSkillTargeting.DEFAULT_RANGE)
	end
	duelistSkillTargeting.getRange = duelistSkillTargetingGetRange
	local function duelistSkillTargetingInContact(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10
		slot3 = slot0._bodyColY
		slot4 = slot0._bodyColW
		slot5 = slot0._bodyColH
		slot6 = slot1._bodyColX
		slot7 = slot1._bodyColY
		slot8 = slot1._bodyColW
		slot9 = slot1._bodyColH

		if not slot0._bodyColX or not slot3 or not slot4 or not slot5 or not slot6 or not slot7 or not slot8 or not slot9 then
			return false
		end

		if slot1.isHusk or slot1._venomMawSwallowed or slot1.isCrystalGuardWall then
			return false
		end

		return slot6 <= slot2 + slot4 + duelistSkillTargeting.CONTACT_PAD and slot6 + slot8 >= slot2 - slot10 and slot7 <= slot3 + slot5 + slot10 and slot7 + slot9 >= slot3 - slot10
	end
	duelistSkillTargeting.inContact = duelistSkillTargetingInContact
	local function duelistSkillTargetingMeasure(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8
		if not slot0 or not slot1 then
			return false, math.huge
		end

		slot3 = (slot0._attackFacing or slot0.facing or 1) >= 0 and 1 or -1
		slot4 = ((tonumber(slot1.x) or 0) - (tonumber(slot0.x) or 0)) * slot3
		slot5 = (tonumber(slot1.y) or 0) - (tonumber(slot0.y) or 0)
		slot6 = slot4 * slot4 + slot5 * slot5
		slot8 = require("src.game.awakening").skillMetric(slot0, slot1, slot6)
		slot7 = duelistSkillTargeting.getRange(slot2)
		slot8 = slot4 >= -8 and slot8 <= slot7 * slot7

		if not slot8 and duelistSkillTargeting.inContact(slot0, slot1) then
			slot8 = require("src.game.combat").separation.bodyDeltaX(slot0, slot1) * slot3 >= -8
		end

		return slot8, slot6
	end
	duelistSkillTargeting.measure = duelistSkillTargetingMeasure
end

do -- holyBarrier
	holyBarrier = {}
	local function holyBarrierMatches(slot0)
		return slot0 and slot0.skill and slot0.skill._skillDataId == "holy_barrier"
	end
	holyBarrier.matches = holyBarrierMatches
	local function holyBarrierFinishHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0 and not slot0.isUndyingSoul and not slot0._venomMawSwallowed and not slot0._succubusCharm and not slot0._wastelandPiperCharm
	end
	local function holyBarrierBegin(slot0, slot1)
		if not holyBarrier.matches(slot0) then
			return
		end

		slot0.skill.holyBlocked = 0
		slot0.skill.holyGuardReady = false
		slot0.skill.activeT = 0
		slot0._holyGuardLastHP = nil
		slot0._suppressAttack = true
		slot0._casting = true
		slot0.invuln = false
		slot0._fortifyPulseStart = nil
		slot0.hitFlash = nil

		require("src.ui.effects").holy_barrier.begin(slot0, slot1)
	end
	holyBarrier.begin = holyBarrierBegin
	local function holyBarrierOnGuardFrame(slot0)
		if not holyBarrier.matches(slot0) or slot0.skill.state ~= "active" or not slot0.alive or slot0.dying or not slot0.anim or slot0.anim.name ~= "shield" or (slot0.anim.frame or 1) < 3 then
			return
		end

		slot0.anim.t = 0
		slot0.anim.frame = 3

		if slot0.skill.holyGuardReady then
			return
		end

		slot0.skill.holyGuardReady = true
		slot0.skill.activeT = 0
		slot0._holyGuardLastHP = slot0.hp
		slot0.invuln = true
		slot0._fortifyPulseStart = nil
		slot0.hitFlash = nil
	end
	holyBarrier.onGuardFrame = holyBarrierOnGuardFrame
	local function holyBarrierAdvanceGuard(slot0, slot1)
		if not holyBarrier.matches(slot0) then
			return
		end

		if slot0.skill.holyGuardReady then
			slot0.skill.activeT = (slot0.skill.activeT or 0) + math.max(0, slot1 or 0)
		end

		slot0.invuln = slot0.skill.holyGuardReady == true
	end
	holyBarrier.advanceGuard = holyBarrierAdvanceGuard
	local function holyBarrierBlock(slot0, slot1)
		if not holyBarrier.matches(slot0) or slot0.skill.state ~= "active" or not slot0.skill.holyGuardReady or not slot0.alive or not not slot0.dying then
			return false
		end

		slot0._fortifyPulseStart = nil
		slot0.hitFlash = nil
		slot0.skill.holyBlocked = (slot0.skill.holyBlocked or 0) + math.max(0, tonumber(slot1) or 0)

		if (tonumber(slot1) or 0) > 0 then
			require("src.ui.effects").holy_barrier.hit(slot0, true)
		end

		return true
	end
	holyBarrier.block = holyBarrierBlock
	local function holyBarrierAbsorb(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7
		slot5 = math.max(0, tonumber(slot1) or 0)
		slot6 = slot0 and slot0._holyBarrierShield

		if not slot6 or slot6.t <= 0 then
			return slot5
		end

		slot7 = math.min(slot5, slot6.hp)
		slot6.hp = slot6.hp - slot7
		slot6.lastHP = (slot0.hp or 0) - (slot5 - slot7)

		if slot7 > 0 then
			require("src.game.combat").battle_meter.shieldFrom(slot0, slot7, slot6.by and "skill" or "other", slot6.by)

			slot0._factionShieldHitT = 0.35

			require("src.ui.effects").holy_barrier.hit(slot0, false)
		end

		if slot6.hp <= 0 then
			slot0._holyBarrierShield = nil

			require("src.game.combat").shield_break.depleted(slot2, slot0, slot6, slot6.origin or "HolyBarrier", slot7, slot3, slot4)
		end

		return slot5 - slot7
	end
	holyBarrier.absorb = holyBarrierAbsorb
	local function holyBarrierPoll(slot0)
		local slot1, slot2, slot4
		if not slot0 or slot0.dying then
			return 0
		end

		slot1 = 0

		if not holyBarrier.matches(slot0) or slot0.skill.state ~= "active" or not slot0.skill.holyGuardReady then
			slot0._holyGuardLastHP = nil
		else
			if math.max(0, (slot0._holyGuardLastHP or slot0.hp or 0) - (slot0.hp or 0)) > 0 then
				holyBarrier.block(slot0, slot1)

				slot0.hp = slot0.hp + slot1
			end

			slot0._holyGuardLastHP = slot0.hp
		end

		if slot0._holyBarrierShield and slot2.t > 0 then
			slot2.hp = slot2.hp - math.min(math.max(0, (slot2.lastHP or slot0.hp or 0) - (slot0.hp or 0)), slot2.hp)
			slot0.hp = (slot0.hp or 0) + slot4
			slot2.lastHP = slot0.hp
			slot1 = slot1 + slot4

			if slot4 > 0 then
				require("src.ui.effects").holy_barrier.hit(slot0, false)
			end

			if slot2.hp <= 0 then
				slot0._holyBarrierShield = nil
			end
		end

		return slot1
	end
	holyBarrier.poll = holyBarrierPoll
	local function holyBarrierFinish(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot7, slot8, slot9
		if not holyBarrier.matches(slot1) then
			return
		end

		holyBarrier.poll(slot1)

		slot2 = slot1.primarySkillDef and slot1.primarySkillDef.effects or {}
		slot3 = math.min((slot1.skill.holyBlocked or 0) * (slot2.shieldDamageRatio or 1), (slot1.maxhp or 0) * (slot2.shieldMaxHpRatio or 0.4))
		slot1._holyGuardLastHP = nil
		slot1.skill.holyBlocked = nil
		slot1.skill.holyGuardReady = nil

		if not holyBarrierFinishHelper1(slot1) or slot3 <= 0 then
			return
		end

		slot4 = nil
		slot5 = ipairs
		slot7 = slot0.allies or {}

		for slot8, slot9 in slot5(slot7) do
			if slot9 ~= slot1 and not slot9.isDecoyDummy and holyBarrierFinishHelper1(slot9) and not require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot1, slot9) and (not slot4 or slot9.hp < slot4.hp) then
				slot4 = slot9
			end
		end

		if not slot4 then
			return
		end

		slot3 = math.max(slot3, slot4._holyBarrierShield and slot5.hp or 0)
		slot4._holyBarrierShield = {
			fresh = true,
			hp = slot3,
			max = slot3,
			t = slot2.shieldDuration or 3,
			lastHP = slot4.hp,
			by = slot1
		}

		require("src.game.combat").shield_break.register(slot0, slot4._holyBarrierShield, "HolyBarrier")

		slot4.hpbarShowT = math.max(slot4.hpbarShowT or 0, 3)
		slot4._factionShieldHitT = 0.35

		require("src.ui.effects").holy_barrier.receive(slot4)

		return slot4, slot3
	end
	holyBarrier.finish = holyBarrierFinish
	local function holyBarrierUpdate(slot0, slot1)
		local slot2
		require("src.ui.effects").holy_barrier.update(slot0, slot1)

		if not (slot0 and slot0._holyBarrierShield) then
			return
		end

		if not slot0.alive or slot0.dying then
			slot0._holyBarrierShield = nil

			return
		end

		if slot2.fresh then
			slot2.fresh = nil

			return
		end

		slot2.t = slot2.t - math.max(0, tonumber(slot1) or 0)

		if slot2.t <= 0 or slot2.hp <= 0 then
			slot0._holyBarrierShield = nil
		end
	end
	holyBarrier.update = holyBarrierUpdate
end

do -- shadowHarvest
	shadowHarvest = {}
	local function shadowHarvestFootPoint(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot12, slot13, slot14, slot18, slot19, slot20, slot21, slot22
		slot3 = nil
		slot3 = slot2 and (slot0.getUnitAssetForEnemy and slot0:getUnitAssetForEnemy(slot1) or slot0.assets and slot0.assets.units and slot0.assets.units[slot1.skin or slot1.kind]) or slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1)

		if slot3 and slot3.imageData and slot3.quads and slot3.quads.idle and slot3.quads.idle[1] and slot3._shadowHarvestFoot == nil then
			slot5, slot6, slot7, slot8 = slot4.getViewport(slot4)
			slot3._shadowHarvestFoot = false

			for slot12 = slot8 - 1, 0, -1 do
				slot13, slot14 = nil

				for slot18 = 0, slot7 - 1 do
					slot19, slot20, slot21, slot22 = slot3.imageData:getPixel(slot5 + slot18, slot6 + slot12)

					if slot22 > 0 then
						slot13 = slot13 or slot18
						slot14 = slot18
					end
				end

				if slot13 then
					slot3._shadowHarvestFoot = {
						x = (slot13 + slot14 + 1) * 0.5,
						y = slot12 + 1
					}

					break
				end
			end
		end

		if not (slot4 and slot3._shadowHarvestFoot) then
			return slot1.x or 0, (slot1.y or 0) + 16
		end

		return require("src.game.projectiles").spellblade_vortex.spritePoint(slot0, slot1, slot3, slot5.x, slot5.y, slot2)
	end
	local function victorySignalActivateHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function shadowHarvestMatches(slot0)
		return slot0 ~= nil and slot0.skill ~= nil and slot0.skill.kind == "ShadowHarvest"
	end
	shadowHarvest.matches = shadowHarvestMatches
	shadowHarvest.footPoint = shadowHarvestFootPoint
	local function shadowHarvestTrack(slot0, slot1)
		local slot2
		if not victorySignalActivateHelper1(slot1.owner) then
			slot1.finished = true

			return
		end

		slot1.to.x, slot1.to.footY = shadowHarvestFootPoint(slot0, slot2, false)
	end
	shadowHarvest.track = shadowHarvestTrack
	local function shadowHarvestAmount(slot0)
		local slot1
		slot1 = slot0 and slot0.primarySkillDef

		return math.floor((tonumber(slot0 and slot0.maxhp) or 0) * (tonumber(slot1 and slot1.effects and slot1.effects.shieldMaxHpRatio) or 0.15) + 0.5)
	end
	shadowHarvest.amount = shadowHarvestAmount
	local function shadowHarvestBeginBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if shadowHarvest.matches(slot5) then
				slot5.skill.harvestCooldown = 0
			end
		end
	end
	shadowHarvest.beginBattle = shadowHarvestBeginBattle
	local function shadowHarvestUpdate(slot0, slot1)
		local slot2
		if shadowHarvest.matches(slot0) and slot0.skill and (slot2.harvestCooldown or 0) > 0 then
			slot2.harvestCooldown = math.max(0, slot2.harvestCooldown - math.max(0, tonumber(slot1) or 0))
		end
	end
	shadowHarvest.update = shadowHarvestUpdate
	local function shadowHarvestOnKill(slot0, slot1, slot2)
		local slot3, slot4, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13
		if not slot0 or slot0.mode ~= "battle" or not shadowHarvest.matches(slot1) or not victorySignalActivateHelper1(slot1) then
			return
		end

		if (slot1.rank or 1) < (tonumber(slot1.skill.minRank) or 2) or (slot3.harvestCooldown or 0) > 0 then
			return
		end

		if shadowHarvest.amount(slot1) <= 0 then
			return
		end

		slot3.harvestCooldown = tonumber((slot1.primarySkillDef and slot1.primarySkillDef.runtime or {}).internalCooldown) or 3
		slot6 = tonumber(slot3.dur) or 2
		slot8 = not slot1._holyBarrierShield or slot7.origin == "ShadowHarvest" or slot4 >= (slot7.hp or 0)

		if not slot7 then
			slot7 = {
				fresh = true,
				hp = slot4,
				max = slot4,
				t = slot6,
				lastHP = slot1.hp,
				by = slot1
			}
			slot1._holyBarrierShield = slot7

			require("src.game.combat").shield_break.register(slot0, slot7, "ShadowHarvest")
		else
			slot7.hp = math.max(slot7.hp or 0, slot4)
			slot7.max = math.max(slot7.max or 0, slot7.hp)
			slot7.t = math.max(slot7.t or 0, slot6)
			slot7.lastHP = slot1.hp

			if slot8 then
				slot7.by = slot1
				slot7.origin = "ShadowHarvest"
			end
		end

		slot1.hpbarShowT = math.max(slot1.hpbarShowT or 0, slot6)
		slot1._factionShieldHitT = 0.35
		slot9 = require("src.ui.effects").shadow_harvest

		if slot8 then
			require("src.ui.effects").holy_barrier.receive(slot1)

			slot1._holyWardFx.hit = 0
			slot1._holyWardFx.t = -slot9.arrive
			slot1._holyWardFx.ramp = "shadow"
		end

		slot10, slot11 = shadowHarvestFootPoint(slot0, slot2 or slot1, slot2 ~= nil)
		slot12, slot13 = shadowHarvestFootPoint(slot0, slot1, false)
		slot0.vfxList = slot0.vfxList or {}
		slot0.vfxList[#slot0.vfxList + 1] = {
			kind = "shadow_harvest",
			t = 0,
			dur = slot9.duration,
			owner = slot1,
			pixel = math.max(1, math.floor(require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32 + 0.5)),
			from = {
				x = slot10,
				footY = slot11
			},
			to = {
				x = slot12,
				footY = slot13
			}
		}

		return slot7
	end
	shadowHarvest.onKill = shadowHarvestOnKill
end

do -- flameEruption
	flameEruption = {}
	local function suppressiveRoundImpactHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and not slot0._venomMawSwallowed
	end
	local function flameEruptionOnAnimationHelper1(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot7, slot8, slot9, slot10, slot11, slot12
		slot3 = {}
		slot4 = slot1.skill.radius or 110
		slot5 = ipairs
		slot7 = slot0.enemies or {}

		for slot8, slot9 in slot5(slot7) do
			if suppressiveRoundImpactHelper1(slot9) and slot2(slot9, slot1, slot0) then
				slot10 = (slot9.x or 0) - (slot1.x or 0)
				slot11 = (slot9.y or 0) - (slot1.y or 0)

				if slot10 * slot10 + slot11 * slot11 <= slot4 * slot4 then
					slot3[#slot3 + 1] = {
						unit = slot9,
						d2 = slot12,
						index = slot8
					}
				end
			end
		end

		table.sort(slot3, function (slot0, slot1)
			if slot0.d2 == slot1.d2 then
				return slot0.index < slot1.index
			end

			return slot0.d2 < slot1.d2
		end)

		return slot3
	end
	local function flameEruptionUpdateCast(slot0, slot1, slot2, slot3)
		local slot4, slot5
		slot4 = slot1.skill

		if slot4.state == "active" then
			if not slot1.anim or slot1.anim.name ~= "attack2" or not slot4.flameCast then
				slot4.cdT = require("src.game.combat").chain_casting.reset(slot4)
				slot4.flameCast = nil
				slot4.active = false
				slot4.state = nil
				slot1._suppressAttack = false
				slot1._casting = false
				slot1._forceAnimT = 0
				slot1._forceAnim = nil

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = "attack2"

			return
		end

		slot4.cdT = (slot4.cdT or 0) + slot2

		if slot4.cdT < (slot4.cd or 5) then
			return
		end

		slot4.ready = true

		if #flameEruptionOnAnimationHelper1(slot0, slot1, slot3) == 0 or not slot1.anim then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot4.cdT = require("src.game.combat").chain_casting.reset(slot4)
		slot4.ready = false
		slot4.active = true
		slot4.state = "active"
		slot4.flameCast = {
			frame = 1,
			fired = false
		}
		slot1._pendingWarriorHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = "attack2"
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = "attack2"
		slot1.facing = (slot5[1].unit.x or 0) >= (slot1.x or 0) and 1 or -1
	end
	flameEruption.updateCast = flameEruptionUpdateCast
	local function flameEruptionApplyBurn(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7
		if require("src.game.combat").status_effects.blindMiss(slot1) then
			return
		end

		slot6 = (slot1.primarySkillDef and slot1.primarySkillDef.effects or {}).burnDuration or 3

		if slot0._flameEruptionBurn and slot7.t > 0 then
			slot7.t = slot6

			if not slot4 then
				require("src.game.awakening").burnStart(slot1._awakeningBattle, slot1, slot0, slot7)
			end

			return slot7
		end

		if slot3 == nil then
			slot3 = require("src.game.combat").chain_casting.capture(slot1)
		end

		slot0._flameEruptionBurn = {
			fresh = true,
			tickT = 0,
			visualT = 0,
			t = slot6,
			source = slot1,
			chainCast = slot3,
			awakeningDerived = slot4 ~= nil,
			damage = math.max(0, slot2 * (slot4 or slot5.burnTickMul or 0.15))
		}

		if not slot4 then
			require("src.game.awakening").burnStart(slot1._awakeningBattle, slot1, slot0, slot7)
		end

		return slot7
	end
	flameEruption.applyBurn = flameEruptionApplyBurn
	local function flameEruptionOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot10, slot12, slot13, slot14, slot15
		slot6 = slot1.skill
		slot7 = slot6 and slot6.flameCast

		if not suppressiveRoundImpactHelper1(slot1) or not slot7 or slot6.state ~= "active" or not slot1.anim or slot1.anim.name ~= "attack2" then
			return
		end

		slot7.frame = slot1.anim.frame or 1

		if slot7.frame >= 5 and not slot7.fired then
			slot7.fired = true
			slot8 = flameEruptionOnAnimationHelper1(slot0, slot1, slot4)
			slot0.vfx = slot0.vfx or {}
			slot9 = 1
			slot10 = math.min
			slot12 = require("src.game.combat").branching_bloom.limit(slot0, slot1, slot6.maxTargets or 3)

			for slot12 = slot9, slot10(slot12, #slot8) do
				slot14, slot15 = slot0:entityGroundPoint(slot8[slot12].unit, slot5)
				slot0.vfx[#slot0.vfx + 1] = {
					sprite = "FireCone",
					scale = 2,
					opaqueBottomAnchor = true,
					kind = "flame_eruption",
					owner = slot1,
					chainCast = require("src.game.combat").chain_casting.capture(slot1),
					flameCast = slot7,
					x = slot14,
					y = slot15,
					anim = {
						speed = 0.08,
						t = 0,
						name = "play",
						loop = false,
						frame = 1,
						frames = 10
					}
				}

				if not require("src.game.combat").branching_bloom.extra(slot0, slot1, slot12, slot6.maxTargets or 3, slot13, slot3 * (slot6.dmgMul or 1.1), slot2) then
					slot2(slot13, slot3 * (slot6.dmgMul or 1.1), slot1, nil, {
						battleSkillDamage = true
					})

					if suppressiveRoundImpactHelper1(slot13) then
						flameEruption.applyBurn(slot13, slot1, slot3)
					end
				end
			end
		end

		if slot7.frame > 15 then
			slot6.cdT = require("src.game.combat").chain_casting.reset(slot6)
			slot6.flameCast = nil
			slot6.active = false
			slot6.state = nil
			slot1._suppressAttack = false
			slot1._casting = false
			slot1._forceAnimT = 0
			slot1._forceAnim = nil
		end
	end
	flameEruption.onAnimation = flameEruptionOnAnimation
	local function flameEruptionUpdateEffect(slot0)
		local slot1, slot2, slot3
		slot2 = slot0.flameCast

		if not suppressiveRoundImpactHelper1(slot0.owner) or not slot2 or not slot1.skill or slot1.skill.flameCast ~= slot2 or not slot1.anim or slot1.anim.name ~= "attack2" then
			slot0.finished = true

			return
		end

		if slot2.frame - 4 < 1 or slot3 > 10 then
			slot0.finished = true

			return
		end

		slot0.anim.t = 0
		slot0.anim.frame = slot3
	end
	flameEruption.updateEffect = flameEruptionUpdateEffect
	local function flameEruptionUpdateBurn(slot0, slot1, slot2)
		local slot3, slot4
		if not slot0._flameEruptionBurn then
			return
		end

		if not suppressiveRoundImpactHelper1(slot0) then
			slot0._flameEruptionBurn = nil

			return
		end

		if slot3.fresh then
			slot3.fresh = nil

			return
		end

		slot4 = math.max(0, math.min(slot1, slot3.t))
		slot3.t = math.max(0, slot3.t - math.max(0, slot1))
		slot3.visualT = slot3.visualT + slot4
		slot3.tickT = slot3.tickT + slot4

		while slot3.tickT >= 0.999999999 do
			slot3.tickT = math.max(0, slot3.tickT - 1)

			if slot3._awakeningSkipFirst then
				slot3._awakeningSkipFirst = nil
			else
				slot2(slot0, slot3.damage, slot3.source, nil, {
					battleSkillDamage = true,
					dot = true,
					burn = true,
					noCounterReflect = true,
					chainCast = slot3.chainCast or false,
					awakeningDamage = slot3.awakeningDerived,
					indirect = slot3.awakeningDerived,
					noProcs = slot3.awakeningDerived
				})
			end

			if not suppressiveRoundImpactHelper1(slot0) then
				break
			end
		end

		if slot3.t <= 1e-09 or not suppressiveRoundImpactHelper1(slot0) then
			slot0._flameEruptionBurn = nil
		end
	end
	flameEruption.updateBurn = flameEruptionUpdateBurn
end

do -- guardianOath
	guardianOath = {}
	local function guardianOathAbsorbHelper1(slot0)
		return slot0 and not slot0.isDecoyDummy and slot0.alive and not slot0.dying and not slot0.isUndyingSoul and not slot0._venomMawSwallowed and not slot0._succubusCharm and not slot0._wastelandPiperCharm
	end
	local function guardianOathShieldStats(slot0)
		local slot1, slot2, slot3, slot5, slot6, slot7
		slot1 = 0
		slot2 = 0

		if not guardianOathAbsorbHelper1(slot0) then
			return slot1, slot2
		end

		slot3 = ipairs
		slot5 = slot0._guardianOathShields or {}

		for slot6, slot7 in slot3(slot5) do
			if slot7.t > 0 and slot7.hp > 0 then
				slot1 = slot1 + slot7.hp
				slot2 = slot2 + slot7.max
			end
		end

		return slot1, slot2
	end
	guardianOath.shieldStats = guardianOathShieldStats
	local function guardianOathHasShield(slot0)
		return guardianOath.shieldStats(slot0) > 0
	end
	guardianOath.hasShield = guardianOathHasShield
	local function guardianOathRecordHP(slot0)
		if not slot0 or not slot0._guardianOathShields then
			return
		end

		slot0._guardianOathLastHP = slot0.hp
		slot0._factionShieldLastHP = slot0.hp

		if slot0._holyBarrierShield then
			slot0._holyBarrierShield.lastHP = slot0.hp
		end
	end
	guardianOath.recordHP = guardianOathRecordHP
	local function guardianOathBeginHelper1(slot0)
		local slot4, slot5, slot6, slot10
		slot0.t = 0

		for slot4, slot5 in ipairs(slot0.members) do
			slot6 = slot5._guardianOathShields or {}

			for slot10 = #slot6, 1, -1 do
				if slot6[slot10] == slot0 then
					table.remove(slot6, slot10)
				end
			end

			if #slot6 == 0 then
				slot5._guardianOathShields = nil
				slot5._guardianOathLastHP = nil
			end
		end
	end
	local function guardianOathHeldByOther(slot0, slot1)
		local slot2, slot4, slot5, slot6
		slot2 = ipairs
		slot4 = slot0 and slot0._guardianOathShields or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6.owner ~= slot1 and slot6.t > 0 and slot6.hp > 0 then
				return true
			end
		end

		return false
	end
	guardianOath.heldByOther = guardianOathHeldByOther
	local function guardianOathBegin(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot9, slot10
		if not guardianOathAbsorbHelper1(slot1) then
			return
		end

		slot2 = {}
		slot3 = ipairs
		slot5 = slot0.allies or {}

		for slot6, slot7 in slot3(slot5) do
			if slot7 ~= slot1 and guardianOathAbsorbHelper1(slot7) and (slot7.hp or 0) > 0 and not guardianOath.heldByOther(slot7, slot1) and not require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot1, slot7) then
				slot2[#slot2 + 1] = {
					unit = slot7,
					index = slot6
				}
			end
		end

		table.sort(slot2, function (slot0, slot1)
			if slot0.unit.hp == slot1.unit.hp then
				return slot0.index < slot1.index
			end

			return slot0.unit.hp < slot1.unit.hp
		end)

		slot3 = slot1.primarySkillDef and slot1.primarySkillDef.effects or {}
		slot4 = math.max(0, (slot1.maxhp or 0) * (slot3.shieldMaxHpRatio or 0.4)) * (1 + (require("src.game.awakening").param(slot1, "W19", "pool_bonus_pct") + require("src.game.awakening").param(slot1, "W20", "pool_bonus_pct")) / 100)

		require("src.game.combat").shield_break.register(slot0, {
			fresh = true,
			hp = slot4,
			max = slot4,
			t = slot3.shieldDuration or 3,
			owner = slot1,
			chainCast = require("src.game.combat").chain_casting.capture(slot1),
			members = {
				slot1
			}
		}, "GuardianOath")

		slot9 = 2 + require("src.game.awakening").param(slot1, "W19", "extra_allies")

		for slot9 = 1, math.min(slot9, #slot2) do
			slot5.members[#slot5.members + 1] = slot2[slot9].unit
		end

		slot0._guardianOathPools = slot0._guardianOathPools or {}

		for slot9 = #slot0._guardianOathPools, 1, -1 do
			if slot0._guardianOathPools[slot9].owner == slot1 then
				guardianOathBeginHelper1(slot0._guardianOathPools[slot9])
				table.remove(slot0._guardianOathPools, slot9)
			end
		end

		slot0._guardianOathPools[#slot0._guardianOathPools + 1] = slot5

		for slot9, slot10 in ipairs(slot5.members) do
			slot10._guardianOathShields = slot10._guardianOathShields or {}
			slot10._guardianOathShields[#slot10._guardianOathShields + 1] = slot5

			guardianOath.recordHP(slot10)

			slot10.hpbarShowT = math.max(slot10.hpbarShowT or 0, slot5.t)
			slot10._factionShieldHitT = 0.35

			require("src.ui.effects").holy_barrier.receive(slot10, true)
		end

		return slot5
	end
	guardianOath.begin = guardianOathBegin
	local function guardianOathAbsorb(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot9, slot10, slot11, slot12, slot16, slot17
		slot5 = math.max(0, tonumber(slot1) or 0)

		if not guardianOathAbsorbHelper1(slot0) then
			return slot5
		end

		slot6 = 0
		slot7 = ipairs
		slot9 = slot0._guardianOathShields or {}

		for slot10, slot11 in slot7(slot9) do
			if slot11.t > 0 and slot11.hp > 0 and slot5 > 0 and not require("src.game.unit_abilities").dimensional_duel.separated(slot2, slot11.owner, slot0) then
				slot12 = math.min(slot5, slot11.hp)
				slot11.hp = slot11.hp - slot12
				slot5 = slot5 - slot12
				slot6 = slot6 + slot12
				slot16 = slot12
				slot17 = "skill"

				require("src.game.combat").battle_meter.shieldFrom(slot0, slot16, slot17, slot11.owner)

				for slot16, slot17 in ipairs(slot11.members) do
					slot17._factionShieldHitT = 0.35
				end

				if slot11.hp <= 0 then
					require("src.game.combat").shield_break.depleted(slot2, slot0, slot11, "GuardianOath", slot12, slot3, slot4)
				end
			end
		end

		if slot0._guardianOathShields then
			slot0._guardianOathLastHP = (slot0.hp or 0) - slot5
		end

		if slot6 > 0 then
			require("src.ui.effects").holy_barrier.hit(slot0, false)
		end

		return slot5
	end
	guardianOath.absorb = guardianOathAbsorb
	local function guardianOathPoll(slot0)
		local slot1, slot2
		if not slot0 or not slot0._guardianOathShields then
			return 0
		end

		slot1 = math.max(0, (slot0._guardianOathLastHP or slot0.hp or 0) - (slot0.hp or 0))
		slot2 = slot1 - guardianOath.absorb(slot0, slot1)
		slot0.hp = (slot0.hp or 0) + slot2

		guardianOath.recordHP(slot0)

		return slot2
	end
	guardianOath.poll = guardianOathPoll
	local function guardianOathUpdateWorld(slot0, slot1)
		local slot2, slot6, slot7, slot11, slot12, slot13, slot17
		slot2 = slot0._guardianOathPools

		if not slot2 then
			return
		end

		for slot6 = #slot0._guardianOathPools, 1, -1 do
			slot7 = slot2[slot6]

			if slot7.fresh then
				slot7.fresh = nil
			else
				slot7.t = slot7.t - math.max(0, slot1)
			end

			for slot11 = #slot7.members, 1, -1 do
				slot12 = slot7.members[slot11]

				if not guardianOathAbsorbHelper1(slot12) then
					slot13 = slot12._guardianOathShields or {}

					for slot17 = #slot13, 1, -1 do
						if slot13[slot17] == slot7 then
							table.remove(slot13, slot17)
						end
					end

					if #slot13 == 0 then
						slot12._guardianOathShields = nil
						slot12._guardianOathLastHP = nil
					end

					table.remove(slot7.members, slot11)
				end
			end

			if slot7.t <= 0 or slot7.hp <= 0 or #slot7.members == 0 then
				guardianOathBeginHelper1(slot7)
				table.remove(slot2, slot6)
			end
		end

		if #slot2 == 0 then
			slot0._guardianOathPools = nil
		end
	end
	guardianOath.updateWorld = guardianOathUpdateWorld
	local function guardianOathOnRoarFrame(slot0, slot1, slot2)
		local slot3
		slot3 = slot0 and slot0.skill

		if not slot2 or not slot3 or slot3.kind ~= "GuardianOath" or slot3.state ~= "active" or slot3.oathRoared or not slot0.anim or slot0.anim.name ~= "attack2" then
			return
		end

		if require("src.ui.effects").holy_barrier.roar(slot0, slot1) then
			slot3.oathRoared = true

			guardianOath.begin(slot2, slot0)
		end
	end
	guardianOath.onRoarFrame = guardianOathOnRoarFrame
	local function guardianOathUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot9, slot10, slot11
		slot5 = slot1.skill
		slot5.cdT = (slot5.cdT or 0) + slot2

		if slot5.state == "active" then
			slot5.activeT = (slot5.activeT or 0) + slot2

			if slot5.activeT < (slot5.oathCastDuration or 0.9) then
				slot1._suppressAttack = true
				slot1._casting = true
				slot1._forceAnimT = slot2 + 0.1
				slot1._forceAnim = "attack2"
			else
				slot5.active = false
				slot5.state = nil
				slot1._suppressAttack = false
				slot1._casting = false
				slot1._forceAnimT = 0
				slot1._forceAnim = nil
			end

			return
		end

		if slot5.cdT < (slot5.cd or 6) then
			return
		end

		slot6 = nil
		slot7 = ipairs
		slot9 = slot0.enemies or {}

		for slot10, slot11 in slot7(slot9) do
			if slot4(slot11, slot1, slot0) then
				slot6 = slot11

				break
			end
		end

		if not slot6 then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.activeT = 0
		slot5.active = true
		slot5.state = "active"
		slot5.oathRoared = false
		slot7 = slot3 and slot3.animations and slot3.animations.attack2
		slot5.oathCastDuration = (slot7 and slot7.frames or 5) * (slot5.animationSpeed or 0.18)
		slot1._pendingWarriorHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = slot2 + 0.1
		slot1._forceAnim = "attack2"

		if slot1.anim then
			slot1.anim.reverse = nil
			slot1.anim.t = 0
			slot1.anim.frame = 1
			slot1.anim.name = "attack2"
		end
	end
	guardianOath.updateCast = guardianOathUpdateCast
end

do -- combustionBlast
	combustionBlast = {}
	local function flameEruptionOnAnimationHelper2(slot0)
		return slot0 and slot0.alive and not slot0.dying and not slot0._venomMawSwallowed
	end
	local function combustionBlastOnAnimationHelper1(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot8, slot9, slot10, slot11, slot12, slot13
		slot3 = tonumber(slot1.skill and slot1.skill.range) or 135
		slot4 = nil
		slot5 = slot3 * slot3
		slot6 = ipairs
		slot8 = slot0.enemies or {}

		for slot9, slot10 in slot6(slot8) do
			if flameEruptionOnAnimationHelper2(slot10) and slot2(slot10, slot1, slot0) then
				slot11 = (slot10.x or 0) - (slot1.x or 0)
				slot12 = (slot10.y or 0) - (slot1.y or 0)

				if slot5 >= slot11 * slot11 + slot12 * slot12 then
					slot5 = slot13
					slot4 = slot10
				end
			end
		end

		return slot4
	end
	local function combustionBlastOnAnimationHelper2(slot0)
		local slot1
		slot1 = slot0.skill
		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.combustionCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	local function combustionBlastUpdateCast(slot0, slot1, slot2, slot3)
		local slot4, slot5
		slot4 = slot1.skill

		if slot4.state == "active" then
			if not flameEruptionOnAnimationHelper2(slot1) or not slot1.anim or slot1.anim.name ~= "attack3" or not slot4.combustionCast then
				combustionBlastOnAnimationHelper2(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = "attack3"

			return
		end

		slot4.cdT = (slot4.cdT or 0) + slot2

		if slot4.cdT < (slot4.cd or 6) then
			return
		end

		slot4.ready = true
		slot5 = combustionBlastOnAnimationHelper1(slot0, slot1, slot3)

		if not flameEruptionOnAnimationHelper2(slot1) or not slot5 or not slot1.anim then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot4.cdT = require("src.game.combat").chain_casting.reset(slot4)
		slot4.ready = false
		slot4.active = true
		slot4.state = "active"
		slot4.combustionCast = {
			fired = false,
			target = slot5
		}
		slot1._pendingWarriorHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = "attack3"
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = "attack3"
		slot1.facing = (slot5.x or 0) >= (slot1.x or 0) and 1 or -1
	end
	combustionBlast.updateCast = combustionBlastUpdateCast
	local function combustionBlastOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9
		slot6 = slot1.skill
		slot7 = slot6 and slot6.combustionCast

		if not flameEruptionOnAnimationHelper2(slot1) or not slot7 or slot6.state ~= "active" or not slot1.anim or slot1.anim.name ~= "attack3" then
			return
		end

		if (slot1.anim.frame or 1) >= 7 and not slot7.fired then
			slot1.anim.t = 0
			slot1.anim.frame = 7
			slot7.fired = true
			slot8 = slot7.target
			slot9 = tonumber(slot6.range) or 135

			if not flameEruptionOnAnimationHelper2(slot7.target) or not slot5(slot8, slot1, slot0) or ((slot8.x or 0) - (slot1.x or 0))^2 + ((slot8.y or 0) - (slot1.y or 0))^2 > slot9 * slot9 then
				slot8 = combustionBlastOnAnimationHelper1(slot0, slot1, slot5)
			end

			if slot8 then
				require("src.game.projectiles").combustion_blast_projectile.launch(slot0, slot1, slot2, slot3, slot8, slot4)
			end
		end

		if (slot1.anim.frame or 1) > (slot2 and slot2.animations and slot2.animations.attack3 and slot2.animations.attack3.frames or 10) then
			combustionBlastOnAnimationHelper2(slot1)
		end
	end
	combustionBlast.onAnimation = combustionBlastOnAnimation
	local combustionBlastBurnFields = { "_flameEruptionBurn", "firebreatherBurn", "dragonkinBurn", "doomDragonBurn" }
	local function combustionBlastConsumeBurn(slot0)
		local slot1, slot5, slot6, slot7
		slot1 = false

		for slot5, slot6 in ipairs(combustionBlastBurnFields) do
			slot7 = slot0[slot6]

			if slot7 and (tonumber(slot7.t) or 0) > 0 then
				slot1 = true
			end
		end

		if slot1 then
			for slot5, slot6 in ipairs(combustionBlastBurnFields) do
				slot0[slot6] = nil
			end
		end

		return slot1
	end
	combustionBlast.consumeBurn = combustionBlastConsumeBurn
	local function combustionBlastImpact(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15
		if slot1._combustionApplied then
			return
		end

		slot1._combustionApplied = true
		slot5 = {
			slot2
		}
		slot6 = {}
		slot7 = ipairs
		slot9 = slot0.enemies or {}

		for slot10, slot11 in slot7(slot9) do
			if slot11 ~= slot2 and flameEruptionOnAnimationHelper2(slot11) and slot4(slot11, slot1.owner, slot0) then
				slot12 = (slot11.x or 0) - (slot2.x or 0)
				slot13 = (slot11.y or 0) - (slot2.y or 0)

				if slot12 * slot12 + slot13 * slot13 <= (slot1.splashRadius or 65)^2 then
					slot6[#slot6 + 1] = {
						unit = slot11,
						d2 = slot14,
						index = slot10
					}
				end
			end
		end

		table.sort(slot6, function (slot0, slot1)
			if slot0.d2 == slot1.d2 then
				return slot0.index < slot1.index
			end

			return slot0.d2 < slot1.d2
		end)

		slot7 = 1
		slot8 = math.min
		slot10 = #slot6
		slot11 = require("src.game.combat").branching_bloom.limit
		slot13 = slot0
		slot14 = slot1.owner
		slot15 = slot1.maxTargets or 3

		for slot10 = slot7, slot8(slot10, slot11(slot13, slot14, slot15) - 1) do
			slot5[#slot5 + 1] = slot6[slot10].unit
		end

		require("src.game.awakening").skillCircle(slot0, slot1.owner, slot2, slot1.splashRadius or 65, slot1.maxTargets or 3, slot5)

		slot0.vfx = slot0.vfx or {}

		for slot10, slot11 in ipairs(slot5) do
			if flameEruptionOnAnimationHelper2(slot11) and not require("src.game.combat").branching_bloom.extra(slot0, slot1.owner, slot10, slot1.maxTargets or 3, slot11, slot1.dmg, slot3) then
				slot3(slot11, slot1.dmg or 0, slot1.owner, nil, {
					battleSkillDamage = true,
					chainCast = slot1.chainCast or false
				})

				if combustionBlast.consumeBurn(slot11) then
					require("src.ui.effects").combustion_blast.burst(slot0, slot11)

					if flameEruptionOnAnimationHelper2(slot11) then
						slot3(slot11, (slot1.baseATK or 0) * (slot1.explosionMul or 0.8), slot1.owner, nil, {
							battleSkillDamage = true,
							chainCast = slot1.chainCast or false
						})
					end
				elseif flameEruptionOnAnimationHelper2(slot11) then
					require("src.game.unit_abilities").flame_eruption.applyBurn(slot11, slot1.owner, slot1.baseATK or 0, slot1.chainCast or false)
				end
			end
		end
	end
	combustionBlast.impact = combustionBlastImpact
end

do -- suppressiveRound
	suppressiveRound = {}
	local suppressiveRoundFrameDurations = { 0.26, 0.3, 0.38, 0.12, 0.14, 0.14, 0.16 }
	local function combustionBlastImpactHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and not slot0._venomMawSwallowed
	end
	local function suppressiveRoundShatterFrameDuration(slot0, slot1)
		local slot2
		slot2 = slot0 and slot0.skill

		if slot2 and slot2.kind == "ShatterCannon" and slot2.state == "active" and slot0.anim and slot0.anim.name == "attack2" then
			return suppressiveRoundFrameDurations[slot0.anim.frame or 1] or slot1
		end

		return slot1
	end
	suppressiveRound.shatterFrameDuration = suppressiveRoundShatterFrameDuration
	local function suppressiveRoundShatterPresentation(slot0)
		local slot1, slot2, slot3, slot4, slot8
		slot1 = slot0 and slot0.skill
		slot2 = slot1 and slot1.suppressiveCast

		if not combustionBlastImpactHelper1(slot0) or not slot1 or slot1.kind ~= "ShatterCannon" or slot1.state ~= "active" or not slot2 or not slot0.anim or slot0.anim.name ~= "attack2" then
			return
		end

		if (slot0.anim.frame or 1) < 1 or slot3 > 7 then
			return
		end

		slot4 = math.max(0, math.min(slot0.anim.t or 0, suppressiveRoundFrameDurations[slot3]))

		if slot3 <= 3 and not slot2.fired then
			for slot8 = 1, slot3 - 1 do
				slot4 = slot4 + suppressiveRoundFrameDurations[slot8]
			end

			return "charge", slot4, math.min(1, slot4 / 0.94)
		elseif slot3 >= 4 and slot2.launched then
			for slot8 = 4, slot3 - 1 do
				slot4 = slot4 + suppressiveRoundFrameDurations[slot8]
			end

			return "recoil", slot4
		end
	end
	suppressiveRound.shatterPresentation = suppressiveRoundShatterPresentation
	local function suppressiveRoundOnAnimationHelper1(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot8, slot9, slot10, slot11, slot12
		slot3 = nil
		slot4 = -math.huge
		slot5 = math.huge
		slot6 = ipairs
		slot8 = slot0.enemies or {}

		for slot9, slot10 in slot6(slot8) do
			if combustionBlastImpactHelper1(slot10) and slot2(slot10, slot1, slot0) then
				slot12 = ((slot10.x or 0) - (slot1.x or 0))^2 + ((slot10.y or 0) - (slot1.y or 0))^2

				if slot4 < (tonumber(slot10.distance) or 0) or slot11 == slot4 and slot12 < slot5 then
					slot5 = slot12
					slot4 = slot11
					slot3 = slot10
				end
			end
		end

		return slot3
	end
	local function suppressiveRoundOnAnimationHelper2(slot0)
		local slot1
		slot1 = slot0.skill
		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.suppressiveCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	local function suppressiveRoundUpdateCast(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6
		slot4 = slot1.skill
		slot5 = slot4.activeAnim or slot4.kind == "ShatterCannon" and "attack2" or "attack"

		if slot4.state == "active" then
			if not combustionBlastImpactHelper1(slot1) or not slot1.anim or slot1.anim.name ~= slot5 or not slot4.suppressiveCast then
				suppressiveRoundOnAnimationHelper2(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot5

			return
		end

		slot4.cdT = (slot4.cdT or 0) + slot2

		if slot4.cdT < (slot4.cd or 5) then
			return
		end

		slot4.ready = true
		slot6 = suppressiveRoundOnAnimationHelper1(slot0, slot1, slot3)

		if not combustionBlastImpactHelper1(slot1) or not slot6 or not slot1.anim then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot4.cdT = require("src.game.combat").chain_casting.reset(slot4)
		slot4.ready = false
		slot4.active = true
		slot4.state = "active"
		slot4.suppressiveCast = {
			fired = false,
			target = slot6
		}

		if slot4.kind == "ShatterCannon" then
			slot1._shatterChargeCastCount = (slot1._shatterChargeCastCount or 0) + 1
		end

		slot1._volleyFollowup = nil
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot5
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot5
		slot1.anim._desynced = true
		slot1.facing = slot4.kind == "CallOfThePlains" and 1 or (slot6.x or 0) >= (slot1.x or 0) and 1 or -1
		slot1._attackFacing = slot1.facing
	end
	suppressiveRound.updateCast = suppressiveRoundUpdateCast
	local function suppressiveRoundOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot10, slot11
		slot6 = slot1.skill
		slot7 = slot6 and slot6.suppressiveCast
		slot8 = slot6 and (slot6.activeAnim or slot6.kind == "ShatterCannon" and "attack2" or "attack")

		if not combustionBlastImpactHelper1(slot1) or not slot7 or slot6.state ~= "active" or not slot1.anim or slot1.anim.name ~= slot8 then
			return
		end

		slot9 = slot6.releaseFrame or slot6.kind == "ShatterCannon" and 4 or 1

		if not slot7.fired and slot9 <= (slot1.anim.frame or 1) then
			slot1.anim.t = 0
			slot1.anim.frame = slot9
			slot7.fired = true

			if not combustionBlastImpactHelper1(slot7.target) or not slot5(slot10, slot1, slot0) then
				slot10 = suppressiveRoundOnAnimationHelper1(slot0, slot1, slot5)
			end

			if slot10 then
				require("src.game.projectiles").gunslinger_bullet.launchSuppressive(slot0, slot1, slot2, slot3, slot10, slot4)

				slot11 = require("src.audio.procedural_audio")

				if slot6.kind ~= "ShatterCannon" then
					slot11.playArcherAttack(slot0.assets, slot0.ui)
				else
					slot11.playCannonAttack(slot0.assets, slot0.ui)
				end

				slot7.launched = true
			end
		end

		if (slot1.anim.frame or 1) > (slot2 and slot2.animations and slot2.animations[slot8] and slot2.animations[slot8].frames or 10) then
			suppressiveRoundOnAnimationHelper2(slot1)
		end
	end
	suppressiveRound.onAnimation = suppressiveRoundOnAnimation
	local function suppressiveRoundImpactHelper2(slot0, slot1)
		local slot2
		slot2 = slot1

		if slot0._suppressiveRound then
			slot2 = math.min(slot2, slot0._suppressiveRound.baseDistance * 0.65)
		end

		if slot0._shatterCannon then
			slot2 = math.min(slot2, 60)
		end

		slot0.distance = slot2
	end
	local function suppressiveRoundImpact(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6
		if slot0._suppressiveApplied then
			return
		end

		slot0._suppressiveApplied = true

		if slot3 and not slot0.shatterCannon then
			require("src.ui.effects").suppressive_round.impact(slot3, slot0, slot1)
		end

		require("src.game.awakening").pathExtra(slot3, slot0.owner, slot1, slot0, "A17", "extra_target_atk_pct", true)
		slot2(slot1, slot0.dmg or 0, slot0.owner, nil, {
			battleSkillDamage = true,
			projectile = slot0,
			awakeningCast = slot0.awakeningCast,
			chainCast = slot0.chainCast or false
		})

		if combustionBlastImpactHelper1(slot1) then
			if not slot1[slot0.shatterCannon and "_shatterCannon" or "_suppressiveRound"] then
				slot6 = slot1._suppressiveRound or slot1._shatterCannon
				slot1[slot4] = {
					baseDistance = slot6 and slot6.baseDistance or slot1.distance or 0
				}
			end

			suppressiveRoundImpactHelper2(slot1, slot5.baseDistance)

			if (slot5.t or 0) > 0 then
				slot5.lookAge = (slot5.lookAge or 0) + math.max(0, (slot5.dur or slot5.t) - slot5.t)
			end

			slot5.source = slot0.owner
			slot5.t = slot0.debuffDuration or slot0.shatterCannon and 4 or 3
			slot5.dur = slot5.t
			slot5.hitT = 0.34
		end
	end
	suppressiveRound.impact = suppressiveRoundImpact
	local function suppressiveRoundUpdateDebuff(slot0, slot1)
		local slot2, slot6, slot7, slot8
		slot2 = nil

		for slot6 = 1, 2 do
			slot7 = slot6 == 1 and "_suppressiveRound" or "_shatterCannon"
			slot8 = slot0[slot7]

			if slot8 then
				slot2 = slot8.baseDistance
				slot8.t = math.max(0, slot8.t - math.max(0, slot1))
				slot8.hitT = math.max(0, (slot8.hitT or 0) - math.max(0, slot1))

				if slot8.t <= 0 then
					slot0[slot7] = nil
				end
			end
		end

		if slot2 ~= nil then
			suppressiveRoundImpactHelper2(slot0, slot2)
		end
	end
	suppressiveRound.updateDebuff = suppressiveRoundUpdateDebuff
end

do -- debuffs
	debuffs = {}
	local debuffFieldTypes = { _caveBasiliskPetrified = "petrify", _rustyBleed = "elapsed", stunT = "number", _gateNetT = "number", _ankleTrapT = "number", bindingT = "number", _frostSpikeFreezeT = "number", overloadShockT = "number", _flameEruptionBurn = "t", stingerPoison = "dur", doomDragonBurn = "t", shrinkDebuff = "dur", _spaceHunterGravityRange = "t", _shrinkRay = "dur", _bleed = "elapsed", dragonkinBurn = "t", firebreatherBurn = "t", _shatterCannon = "t", _suppressiveRound = "t", poison = "dur", _bramblePrison = "elapsed" }
	local function debuffsIsActive(slot0, slot1)
		local slot2, slot3
		slot2 = debuffFieldTypes[slot1]
		slot3 = slot0 and slot0[slot1]

		if not slot2 or slot3 == nil then
			return false
		end

		if slot2 == "number" then
			return (tonumber(slot3) or 0) > 0
		end

		if type(slot3) ~= "table" then
			return false
		end

		if slot2 == "elapsed" or slot2 == "petrify" then
			return (tonumber(slot3.t) or 0) < (tonumber(slot2 == "petrify" and slot3.duration or slot3.dur) or 0)
		end

		return (tonumber(slot3[slot2]) or 0) > 0
	end
	debuffs.isActive = debuffsIsActive
	local function debuffsHas(slot0)
		local slot4
		for slot4 in pairs(debuffFieldTypes) do
			if debuffs.isActive(slot0, slot4) then
				return true
			end
		end

		return false
	end
	debuffs.has = debuffsHas
end

do -- timedKeg
	timedKeg = {}
	local function timedKegCallBlocked(slot0)
		return (slot0.stunT or 0) > 0 or (slot0.fearT or 0) > 0 or slot0._caveBasiliskPetrified or slot0._oathHelmStone or slot0._venomMawSwallowed or slot0._wastelandPiperCharm or slot0._succubusCharm or slot0._cosmicPressure or slot0._marshDriveAir or slot0._spaceWizardExchangeMotion or slot0._lizardWarlordSkillBlocked
	end
	timedKeg.callBlocked = timedKegCallBlocked
	local function timedKegHasDebuff(slot0)
		return debuffs.has(slot0)
	end
	timedKeg.hasDebuff = timedKegHasDebuff
	local function timedKegOnAnimationHelper1(slot0, slot1, slot2)
		local slot3
		if slot0.skill.kind ~= "ConcussionBomb" and slot0.skill.kind ~= "CleansingWave" and slot0.skill.kind ~= "TripleTide" and slot0.skill.kind ~= "CallOfThePlains" then
			return true
		end

		slot3 = (tonumber(slot0.distance) or 50) + 1

		return (slot2 and slot2(slot0, slot1) or ((slot1.x or 0) - (slot0.x or 0))^2 + ((slot1.y or 0) - (slot0.y or 0))^2) <= slot3 * slot3
	end
	local function timedKegOnAnimationHelper2(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot9, slot10, slot11, slot12, slot13
		slot4 = nil
		slot5 = -1
		slot6 = math.huge
		slot7 = ipairs
		slot9 = slot0.enemies or {}

		for slot10, slot11 in slot7(slot9) do
			if slot11.alive and not slot11.dying and slot2(slot11, slot1, slot0) and timedKegOnAnimationHelper1(slot1, slot11, slot3) then
				slot13 = ((slot11.x or 0) - (slot1.x or 0))^2 + ((slot11.y or 0) - (slot1.y or 0))^2

				if slot5 < ((slot1.skill.kind == "ConcussionBomb" or slot1.skill.kind == "CleansingWave" or slot1.skill.kind == "TripleTide" or slot1.skill.kind == "CallOfThePlains") and 0 or tonumber(slot11.hp) or 0) or slot12 == slot5 and slot13 < slot6 then
					slot6 = slot13
					slot5 = slot12
					slot4 = slot11
				end
			end
		end

		return slot4
	end
	local function timedKegOnAnimationHelper3(slot0)
		local slot1
		slot1 = slot0.skill
		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.kegCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	local function timedKegUpdateCast(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8
		slot6 = slot1.skill
		slot7 = slot6.activeAnim or slot6.kind == "CleansingWave" and "attack3" or "attack2"

		if slot6.kind == "CallOfThePlains" and timedKeg.callBlocked(slot1) then
			if slot6.state == "active" then
				timedKegOnAnimationHelper3(slot1)
			end

			return
		end

		if (slot6.kind == "CleansingWave" or slot6.kind == "TripleTide" or slot6.kind == "CallOfThePlains") and ((slot1.stunT or 0) > 0 or (slot1.fearT or 0) > 0 or slot1._caveBasiliskPetrified or slot1._oathHelmStone or slot1._venomMawSwallowed or slot1._wastelandPiperCharm or slot1._succubusCharm) then
			if slot6.state == "active" then
				timedKegOnAnimationHelper3(slot1)
			end

			return
		end

		if slot6.state == "active" then
			if not slot1.alive or slot1.dying or not slot1.anim or slot1.anim.name ~= slot7 or not slot6.kegCast then
				timedKegOnAnimationHelper3(slot1)

				return
			end

			if slot6.kegCast.callAge then
				slot6.kegCast.callAge = slot6.kegCast.callAge + math.max(0, slot2)
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot7

			return
		end

		slot6.cdT = (slot6.cdT or 0) + slot2

		if slot6.cdT < (slot6.cd or 6) then
			return
		end

		slot6.ready = true
		slot8 = nil

		if slot6.kind ~= "CallOfThePlains" then
			slot8 = timedKegOnAnimationHelper2(slot0, slot1, slot3, slot4)
		end

		if slot6.kind == "TripleTide" then
			slot8 = require("src.game.awakening").waveAim(slot0, slot1, slot8, slot3, slot4)
		end

		if not slot8 and slot6.kind ~= "CallOfThePlains" or not slot1.alive or slot1.dying or not slot1.anim then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot6.cdT = require("src.game.combat").chain_casting.reset(slot6)
		slot6.ready = false
		slot6.active = true
		slot6.state = "active"
		slot6.kegCast = {
			target = slot8
		}

		require("src.game.awakening").trackSkill(slot0, slot1, slot6.kegCast)

		if slot6.kind == "CallOfThePlains" then
			slot6.kegCast.atk = slot5 or slot1.dmg or 5
		end

		slot1._volleyFollowup = nil
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot7
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot7
		slot1.facing = slot6.kind == "CallOfThePlains" and 1 or (slot8.x or 0) >= (slot1.x or 0) and 1 or -1
		slot1._attackFacing = slot1.facing
	end
	timedKeg.updateCast = timedKegUpdateCast
	local function timedKegOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10, slot11
		slot7 = slot1.skill
		slot8 = slot7.activeAnim or slot7.kind == "CleansingWave" and "attack3" or "attack2"
		slot9 = slot7 and slot7.kegCast

		if not slot1.alive or slot1.dying or not slot9 or slot1.anim.name ~= slot8 then
			return
		end

		if slot7.kind == "CallOfThePlains" and timedKeg.callBlocked(slot1) then
			timedKegOnAnimationHelper3(slot1)

			return
		end

		if slot7.kind == "CallOfThePlains" and not slot9.callAge and slot1.anim.frame >= 2 then
			slot1.anim.t = 0
			slot1.anim.frame = 2
			slot9.callAge = 0
		end

		if (slot7.kind == "CallOfThePlains" and 2 or slot7.releaseFrame or slot7.kind == "CleansingWave" and 9 or 6) <= slot1.anim.frame and not slot9.fired then
			slot1.anim.t = 0
			slot1.anim.frame = slot10
			slot9.fired = true

			if slot7.kind == "CallOfThePlains" then
				require("src.game.projectiles").call_of_the_plains.launch(slot0, slot1, slot2, slot3, nil, slot9.atk)
			else
				require("src.game.awakening").trackSkill(slot0, slot1, slot9)

				if (not slot9.target or not slot11.awakeningPoint) and (not slot11 or not slot11.alive or slot11.dying or not slot5(slot11, slot1, slot0) or not timedKegOnAnimationHelper1(slot1, slot11, slot6)) then
					slot11 = timedKegOnAnimationHelper2(slot0, slot1, slot5, slot6)
				end

				if slot11 then
					if slot7.kind == "TripleTide" then
						require("src.game.projectiles").cleansing_wave.launchTriple(slot0, slot1, slot2, slot3, slot11, slot4)
					elseif slot7.kind == "CleansingWave" then
						require("src.game.projectiles").cleansing_wave.launch(slot0, slot1, slot2, slot3, slot11, slot4)
					elseif slot7.kind == "ConcussionBomb" then
						require("src.game.projectiles").grenadier_bomb.launchConcussion(slot0, slot1, slot2, slot3, slot11, slot4)
					else
						require("src.game.projectiles").timed_keg.launch(slot0, slot1, slot2, slot3, slot11, slot4)
					end
				end
			end
		end

		if slot1.anim.frame > (slot2 and slot2.animations and slot2.animations[slot8] and slot2.animations[slot8].frames or 9) then
			timedKegOnAnimationHelper3(slot1)
		end
	end
	timedKeg.onAnimation = timedKegOnAnimation
end

do -- burstThrust
	burstThrust = {}
	local burstThrustFrameDurations = { 0.16, 0.18, 0.32, 0.12, 0.14, 0.14, 0.16 }
	local function burstThrustFrameDuration(slot0, slot1)
		if slot0 and slot0.skill and slot0.skill.kind == "BurstThrust" and slot0.skill.state == "active" and slot0.anim and slot0.anim.name == "attack2" then
			return burstThrustFrameDurations[slot0.anim.frame or 1] or slot1
		end

		return slot1
	end
	burstThrust.frameDuration = burstThrustFrameDuration
	local function burstThrustPresentationTime(slot0)
		local slot1, slot2, slot6
		slot1 = slot0.anim.frame or 1
		slot2 = math.max(0, math.min(slot0.anim.t or 0, burstThrustFrameDurations[slot1] or 0.12))
		slot6 = slot1 - 1

		for slot6 = 1, math.min(slot6, #burstThrustFrameDurations) do
			slot2 = slot2 + burstThrustFrameDurations[slot6]
		end

		return slot2
	end
	burstThrust.presentationTime = burstThrustPresentationTime
	local function burstThrustWindupOffset(slot0, slot1)
		local slot2
		if not slot0 or not slot0.alive or slot0.dying or not slot0.skill or slot0.skill.kind ~= "BurstThrust" or slot0.skill.state ~= "active" or not slot0.skill.burstCast or slot0.skill.burstCast.fired or not slot0.anim or slot0.anim.name ~= "attack2" or slot0.anim.frame ~= 3 then
			return 0
		end

		slot2 = math.max(0, math.min(1, (slot0.anim.t or 0) / burstThrustFrameDurations[3]))

		return math.sin(slot2 * math.pi * 8) * math.sin(slot2 * math.pi) * 1.25 * (slot1 or 1)
	end
	burstThrust.windupOffset = burstThrustWindupOffset
	local function spearCycloneUpdateCastHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying
	end
	local function burstThrustOnAnimationHelper1(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13, slot14, slot15
		slot5 = {}
		slot6 = slot1.skill.kind == "CollisionDrive" and (tonumber(slot1.skill.range) or 35) or (tonumber(slot1.distance) or 50) + 1
		slot7 = slot1._attackFacing or slot1.facing or 1
		slot8 = ipairs
		slot10 = slot0.enemies or {}

		for slot11, slot12 in slot8(slot10) do
			if spearCycloneUpdateCastHelper1(slot12) and slot2(slot12, slot1, slot0) then
				slot13 = (slot12.x or 0) - (slot1.x or 0)
				slot14 = (slot12.y or 0) - (slot1.y or 0)

				if (require("src.game.combat").skill_reach.squared(slot1, slot12, slot3 and slot3(slot1, slot12) or slot13 * slot13 + slot14 * slot14) <= slot6 * slot6 or slot1.skill.kind == "CollisionDrive" and duelistSkillTargeting.inContact(slot1, slot12)) and (not slot4 or slot13 * slot7 >= 0) then
					slot5[#slot5 + 1] = {
						unit = slot12,
						distance = slot15,
						index = slot11
					}
				end
			end
		end

		table.sort(slot5, function (slot0, slot1)
			if slot0.distance == slot1.distance then
				return slot0.index < slot1.index
			end

			return slot0.distance < slot1.distance
		end)

		return slot5
	end
	local function burstThrustFinishCast(slot0)
		local slot1
		slot1 = slot0.skill
		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.burstCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	local function burstThrustUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7
		slot5 = slot1.skill

		if slot5.state == "active" then
			if not spearCycloneUpdateCastHelper1(slot1) or not slot1.anim or slot1.anim.name ~= "attack2" or not slot5.burstCast then
				burstThrustFinishCast(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = "attack2"

			return
		end

		slot5.cdT = (slot5.cdT or 0) + slot2

		if slot5.cdT < (slot5.cd or 5) then
			return
		end

		slot5.ready = true
		slot6 = burstThrustOnAnimationHelper1(slot0, slot1, slot3, slot4, false)

		if not spearCycloneUpdateCastHelper1(slot1) or not slot1.anim or not slot6[1] then
			return
		end

		slot7 = slot6[1].unit

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.burstCast = {
			fired = false,
			target = slot7
		}
		slot1._pendingSpearHit = nil
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = "attack2"
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = "attack2"
		slot1.anim._desynced = true
		slot1.facing = (slot7.x or 0) >= (slot1.x or 0) and 1 or -1
		slot1._attackFacing = slot1.facing
	end
	burstThrust.updateCast = burstThrustUpdateCast
	local function burstThrustLift(slot0, slot1)
		if not spearCycloneUpdateCastHelper1(slot0) or slot0.isBoss or slot0.isFinalBoss or slot0.finalBoss then
			return false
		end

		slot0._burstThrustAir = {
			height = 12,
			t = slot1,
			dur = slot1
		}
		slot0.stunT = math.max(slot0.stunT or 0, slot1)
		slot0._suppressAttack = true
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
		slot0.pendingTarget = nil
		slot0.shotPending = false
		slot0._meleeLoop = false
		slot0._pendingGoblinHit = nil
		slot0._pendingHowlHit = nil
		slot0._pendingOrcHit = nil
		slot0._summonFired = false
		slot0._summonPending = false
		slot0._berserkApplied = false
		slot0._berserkPending = false
		slot0._howlApplied = false
		slot0._howlPending = false
		slot0._kb = nil

		if slot0.anim then
			slot0.anim.reverse = nil
			slot0.anim.t = 0
			slot0.anim.frame = 1
			slot0.anim.name = "idle"
			slot0._stunIdleApplied = true
		end

		return true
	end
	burstThrust.lift = burstThrustLift
	local function burstThrustUpdateAir(slot0, slot1)
		local slot2
		slot2 = slot0._burstThrustAir

		if not slot2 then
			return
		end

		slot2.t = math.max(0, slot2.t - math.max(0, slot1))

		if not spearCycloneUpdateCastHelper1(slot0) or slot2.t <= 0 then
			slot0._burstThrustAir = nil
		end
	end
	burstThrust.updateAir = burstThrustUpdateAir
	local function burstThrustAirLift(slot0, slot1)
		local slot2, slot3
		if not slot0 or not slot0._burstThrustAir or not spearCycloneUpdateCastHelper1(slot0) then
			return 0
		end

		slot3 = math.max(0, math.min(1, 1 - slot2.t / slot2.dur))

		return 4 * slot3 * (1 - slot3) * slot2.height * (slot1 or 1)
	end
	burstThrust.airLift = burstThrustAirLift
	local function burstThrustOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot13, slot14
		slot7 = slot1.skill

		if slot7 and slot7.kind == "CollisionDrive" then
			return require("src.game.unit_abilities").collision_drive.onAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		end

		slot8 = slot7 and slot7.burstCast

		if not spearCycloneUpdateCastHelper1(slot1) or not slot8 or not slot1.anim or slot1.anim.name ~= "attack2" then
			return
		end

		if slot1.anim.frame >= 4 and not slot8.fired then
			slot1.anim.t = 0
			slot1.anim.frame = 4
			slot8.fired = true
			slot13 = require("src.game.combat").branching_bloom.limit(slot0, slot1, 2)

			for slot13 = 1, math.min(slot13, #burstThrustOnAnimationHelper1(slot0, slot1, slot4, slot5, true)) do
				if not require("src.game.combat").branching_bloom.extra(slot0, slot1, slot13, 2, slot9[slot13].unit, slot3 * (slot7.dmgMul or 1.2), slot6) then
					slot6(slot14, slot3 * (slot7.dmgMul or 1.2), slot1, nil, {
						battleSkillDamage = true
					})
					burstThrust.lift(slot14, slot7.dur or 0.5)
				end
			end
		end

		if slot1.anim.frame > (slot2 and slot2.animations and slot2.animations.attack2 and slot2.animations.attack2.frames or 7) then
			burstThrustFinishCast(slot1)
		end
	end
	burstThrust.onAnimation = burstThrustOnAnimation
	burstThrust.finishCast = burstThrustFinishCast
end

do -- crushingCounter
	crushingCounter = {}
	local crushingCounterFrameDurations = { 0.16, 0.18, 0.2, 0.15, 0.12, 0.13, 0.16 }
	local function crushingCounterOnAnimationHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying
	end
	local function spearCycloneActiveHelper1(slot0)
		return crushingCounterOnAnimationHelper1(slot0) and (slot0.stunT or 0) <= 0 and not slot0._venomMawSwallowed and not slot0._cosmicPressure and not slot0._caveBasiliskPetrified and not slot0._oathHelmStone and not slot0._wastelandPiperCharm and not slot0._succubusCharm
	end
	local function crushingCounterFrameDurationHelper1(slot0)
		return spearCycloneActiveHelper1(slot0) and slot0.skill and slot0.skill.kind == "CrushingCounter" and slot0.skill.state == "active" and slot0.skill.counterCast and slot0.anim and slot0.anim.name == "attack2"
	end
	local function crushingCounterOnAnimationHelper2(slot0)
		local slot1
		slot1 = slot0.skill
		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.active = false
		slot1.state = nil
		slot1.counterCast = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	local function crushingCounterFrameDuration(slot0, slot1)
		if not crushingCounterFrameDurationHelper1(slot0) then
			return slot1
		end

		if slot0.anim.frame == 3 then
			return slot0.skill.counterCast.guardDuration or crushingCounterFrameDurations[3]
		end

		return crushingCounterFrameDurations[slot0.anim.frame or 1] or slot1
	end
	crushingCounter.frameDuration = crushingCounterFrameDuration
	local function crushingCounterPresentation(slot0)
		local slot1, slot2, slot3, slot7
		if not crushingCounterFrameDurationHelper1(slot0) then
			return nil
		end

		slot1 = slot0.skill.counterCast
		slot2 = slot0.anim.frame or 1
		slot3 = slot0.anim.t or 0
		slot7 = 7

		for slot7 = 1, math.min(slot7, slot2 - 1) do
			slot3 = slot3 + (slot7 == 3 and (slot1.guardDuration or crushingCounterFrameDurations[3]) or crushingCounterFrameDurations[slot7])
		end

		return slot1, slot3
	end
	crushingCounter.presentation = crushingCounterPresentation
	local function crushingCounterReleaseGuardOnHit(slot0, slot1)
		local slot2
		if (tonumber(slot1) or 0) <= 0 or not crushingCounterFrameDurationHelper1(slot0) or slot0.anim.frame ~= 3 then
			return
		end

		slot2 = slot0.skill.counterCast
		slot2.guardDuration = slot0.anim.t or 0
		slot2.guardEntered = true
		slot0.anim.t = 0
		slot0.anim.frame = 4
	end
	crushingCounter.releaseGuardOnHit = crushingCounterReleaseGuardOnHit
	local function crushingCounterTryBlock(slot0, slot1, slot2)
		local slot3, slot4
		if not slot2 or slot2.basicAttack ~= true or slot2.skillDamage or slot2.battleSkillDamage or slot2.skillBig or slot2.forceSkillBig or slot2.dot or slot2.isDot or slot2.periodic or slot2.reflected or (tonumber(slot1) or 0) <= 0 or not crushingCounterFrameDurationHelper1(slot0) then
			return false
		end

		slot4 = slot0.anim.frame or 1

		if slot0.skill.counterCast.blocked or slot3.fired or slot4 ~= 3 then
			return false
		end

		slot3.blocked = true

		crushingCounter.releaseGuardOnHit(slot0, slot1)

		slot0.blockT = math.max(slot0.blockT or 0, 0.4)
		slot0.hitFlash = {
			dur = 0.12,
			t = 0,
			color = {
				0.85,
				0.9,
				1
			}
		}

		return true
	end
	crushingCounter.tryBlock = crushingCounterTryBlock
	local function crushingCounterUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot11, slot12, slot13, slot14, slot15, slot16
		slot5 = slot1.skill

		if slot5.state == "active" then
			if not crushingCounterFrameDurationHelper1(slot1) then
				crushingCounterOnAnimationHelper2(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = "attack2"
			slot1._attackFacing = slot5.counterCast.facing
			slot1.facing = slot5.counterCast.facing

			return
		end

		slot5.counterCast = nil
		slot5.cdT = (slot5.cdT or 0) + slot2

		if slot5.cdT < (slot5.cd or 6) then
			return
		end

		slot5.ready = true

		if not spearCycloneActiveHelper1(slot1) or not slot1.anim then
			return
		end

		slot6 = (tonumber(slot1.distance) or 50) + 1
		slot7 = nil
		slot8 = slot6 * slot6
		slot9 = ipairs
		slot11 = slot0.enemies or {}

		for slot12, slot13 in slot9(slot11) do
			if crushingCounterOnAnimationHelper1(slot13) and slot3(slot13, slot1, slot0) then
				slot14 = (slot13.x or 0) - (slot1.x or 0)
				slot15 = (slot13.y or 0) - (slot1.y or 0)

				slot16 = require("src.game.combat").skill_reach.squared(slot1, slot13, slot4 and slot4(slot1, slot13) or slot14 * slot14 + slot15 * slot15)

				if slot16 <= slot8 then
					slot8 = slot16
					slot7 = slot13
				end
			end
		end

		if not slot7 then
			return
		end

		slot9 = (slot7.x or 0) >= (slot1.x or 0) and 1 or -1

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.counterCast = {
			blocked = false,
			fired = false,
			facing = slot9
		}
		slot1.shotPending = false
		slot1.pendingTarget = nil
		slot1._pendingSpearHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = "attack2"
		slot1._attackFacing = slot9
		slot1.facing = slot9
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = "attack2"
		slot1.anim._desynced = true
	end
	crushingCounter.updateCast = crushingCounterUpdateCast
	local function crushingCounterImpactGroundPoint(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot17, slot18, slot19, slot20, slot21
		if not slot2 or not slot2.imageData or not slot2.animations or not slot2.animations.attack2 then
			return nil
		end

		slot4 = slot2.frameW or 32
		slot5 = slot2.frameH or 32

		if slot2._crushingGroundMarker == nil then
			slot6 = slot2.animations.attack2.y or 128
			slot7 = 0
			slot8 = 0
			slot9 = 0

			for slot13 = 0, slot5 - 1 do
				for slot17 = 0, slot4 - 1 do
					slot18, slot19, slot20, slot21 = slot2.imageData:getPixel(5 * slot4 + slot17, slot6 + slot13)

					if slot21 > 0 and math.floor(slot18 * 255 + 0.5) == 242 and math.floor(slot19 * 255 + 0.5) == 247 and math.floor(slot20 * 255 + 0.5) == 247 then
						slot9 = slot9 + 1
						slot8 = slot8 + slot13 + 0.5
						slot7 = slot7 + slot17 + 0.5
					end
				end
			end

			slot2._crushingGroundMarker = slot9 > 0 and {
				x = slot7 / slot9,
				y = slot8 / slot9
			} or false
		end

		slot3 = slot2._crushingGroundMarker

		if not slot3 then
			return nil
		end

		slot6 = slot0.ui and slot0.ui.battle and slot0.ui.battle.allySize32 or 32		slot7 = slot6 / slot5
		slot9 = math.floor((slot1.x or 0) - slot4 * slot7 * 0.5) + ((slot1._attackFacing or slot1.facing or 1) < 0 and slot4 - slot3.x or slot3.x) * slot7 + require("src.ui.widgets").sprite_anchor.turnShift(slot1, slot2, slot7)
		slot10 = math.floor((slot1.y or 0) - slot6 * 0.5) + slot3.y * slot7
		slot11 = nil

		if slot0.entityGroundPoint then
			slot12 = nil
			slot12, slot11 = slot0.entityGroundPoint(slot0, slot1, slot6)
		end

		return slot9, math.max(slot10, slot11 or slot1.colY and slot1.colH and slot1.colY + slot1.colH or (slot1.y or 0) + slot6 * 0.5)
	end
	crushingCounter.impactGroundPoint = crushingCounterImpactGroundPoint
	local function crushingCounterOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17
		if not crushingCounterFrameDurationHelper1(slot1) then
			return
		end

		slot7 = slot1.skill
		slot8 = slot1.skill.counterCast

		if slot1.anim.frame >= 3 and not slot8.guardEntered then
			slot8.guardEntered = true
			slot1.anim.t = 0
			slot1.anim.frame = 3
			slot8.guardDuration = crushingCounterFrameDurations[3]
			slot9 = (tonumber(slot1.distance) or 50) + 1
			slot10 = ipairs
			slot12 = slot0.enemies or {}

			for slot13, slot14 in slot10(slot12) do
				if crushingCounterOnAnimationHelper1(slot14) and slot4(slot14, slot1, slot0) then
					slot15 = (slot14.x or 0) - (slot1.x or 0)
					slot16 = (slot14.y or 0) - (slot1.y or 0)
					slot17 = require("src.game.combat").skill_reach.squared(slot1, slot14, slot6 and slot6(slot1, slot14) or slot15 * slot15 + slot16 * slot16)

					if slot15 * slot8.facing >= 0 and slot17 <= slot9 * slot9 then
						slot8.guardDuration = 1

						break
					end
				end
			end

			return
		end

		if slot1.anim.frame >= 6 and not slot8.fired then
			slot8.fired = true
			slot1.anim.t = 0
			slot1.anim.frame = 6
			slot8.y = slot1.y or 0
			slot8.x = slot1.x or 0
			slot9 = {}
			slot10 = {}
			slot11 = ipairs
			slot13 = slot0.enemies or {}

			for slot14, slot15 in slot11(slot13) do
				if crushingCounterOnAnimationHelper1(slot15) and not slot10[slot15] and slot4(slot15, slot1, slot0) then
					slot10[slot15] = true
					slot17 = (slot15.y or 0) - slot8.y

					if ((slot15.x or 0) - slot8.x) * slot8.facing >= 0 and slot16 <= 90 and math.abs(slot17) <= 22.5 then
						slot9[#slot9 + 1] = {
							unit = slot15,
							d2 = slot16 * slot16 + slot17 * slot17,
							index = slot14
						}
					end
				end
			end

			table.sort(slot9, function (slot0, slot1)
				if slot0.d2 == slot1.d2 then
					return slot0.index < slot1.index
				end

				return slot0.d2 < slot1.d2
			end)

			slot8.groundSpots = {}
			slot8.hitTargets = {}
			slot8.groundFrame = 6
			slot8.groundReleased = true
			slot11, slot12 = crushingCounter.impactGroundPoint(slot0, slot1, slot2)

			if slot11 then
				slot8.groundSpots[1] = {
					x = slot11,
					y = slot12
				}
			end

			slot13 = 1
			slot14 = math.min
			slot16 = require("src.game.combat").branching_bloom.limit(slot0, slot1, slot7.maxTargets or 2)

			for slot16 = slot13, slot14(slot16, #slot9) do
				slot8.hitTargets[slot16] = {
					dx = ((slot9[slot16].unit.x or 0) - slot8.x) * slot8.facing,
					dy = (slot17.y or 0) - slot8.y,
					unit = slot17
				}

				if not require("src.game.combat").branching_bloom.extra(slot0, slot1, slot16, slot7.maxTargets or 2, slot17, slot3 * (slot7.dmgMul or 1.5), slot5) then
					slot5(slot17, slot3 * (slot7.dmgMul or 1.5), slot1, nil, {
						battleSkillDamage = true
					})
				end
			end
		end

		if (slot2 and slot2.animations and slot2.animations.attack2 and slot2.animations.attack2.frames or 7) < slot1.anim.frame then
			crushingCounterOnAnimationHelper2(slot1)
		end
	end
	crushingCounter.onAnimation = crushingCounterOnAnimation
	local function crushingCounterWave(slot0)
		local slot1, slot2, slot3, slot4, slot6, slot7
		if not crushingCounterFrameDurationHelper1(slot0) then
			return nil
		end

		if not slot0.skill.counterCast.fired then
			return nil
		end

		slot2 = slot0.anim.t or 0
		slot3 = 6
		slot4 = math.min
		slot6 = 7
		slot7 = slot0.anim.frame or 6

		for slot6 = slot3, slot4(slot6, slot7 - 1) do
			slot2 = slot2 + crushingCounterFrameDurations[slot6]
		end

		return slot1, math.min(1, slot2 / 0.35)
	end
	crushingCounter.wave = crushingCounterWave
	local function crushingCounterGroundWave(slot0)
		local slot1, slot2, slot3, slot4, slot6, slot7
		if not crushingCounterFrameDurationHelper1(slot0) then
			return nil
		end

		if not slot0.skill.counterCast.groundReleased then
			return nil
		end

		slot2 = slot0.anim.t or 0
		slot3 = 6
		slot4 = math.min
		slot6 = 7
		slot7 = slot0.anim.frame or 6

		for slot6 = slot3, slot4(slot6, slot7 - 1) do
			slot2 = slot2 + crushingCounterFrameDurations[slot6]
		end

		return slot1, math.min(1, slot2 / (crushingCounterFrameDurations[6] + crushingCounterFrameDurations[7]))
	end
	crushingCounter.groundWave = crushingCounterGroundWave
end

do -- collisionDrive
	collisionDrive = {}
	local function collisionDriveAdvanceHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying
	end
	local function collisionDriveAdvanceHelper2(slot0)
		return slot0.isBoss or slot0.isFinalBoss or slot0.finalBoss
	end
	local function collisionDriveInterrupt(slot0)
		slot0._suppressAttack = true
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
		slot0._meleeLoop = false
		slot0.pendingTarget = nil
		slot0.shotPending = false
		slot0._pendingGoblinHit = nil
		slot0._pendingHowlHit = nil
		slot0._pendingOrcHit = nil
		slot0._howlApplied = false
		slot0._howlPending = false
		slot0._summonFired = false
		slot0._summonPending = false
		slot0._berserkApplied = false
		slot0._berserkPending = false

		if slot0.anim then
			slot0.anim.reverse = nil
			slot0.anim.t = 0
			slot0.anim.frame = 1
			slot0.anim.name = "idle"
		end
	end
	collisionDrive.interrupt = collisionDriveInterrupt
	local function collisionDriveUpdateHelper1(slot0)
		local slot1, slot2, slot3
		slot1 = slot0._collisionDrive
		slot2 = slot1 and slot1.contactTarget

		if slot2 then
			slot3 = slot2._collisionDrivePassenger

			if slot3 and slot3.drive == slot1 then
				slot2._collisionDrivePassenger = nil

				if (slot2.stunT or 0) > 0 and slot2._casting then
					slot2._suppressAttack = true
				end
			end
		end

		slot0._collisionDrive = nil

		if (slot0.stunT or 0) > 0 and slot0._casting then
			slot0._suppressAttack = true
		end
	end
	local function collisionDriveImpact(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7
		slot3(slot1, slot2 * (slot0.skill.dmgMul or 1.3), slot0, nil, {
			battleSkillDamage = true
		})

		if not collisionDriveAdvanceHelper1(slot1) or collisionDriveAdvanceHelper2(slot1) then
			return
		end

		slot5 = (slot1.x or 0) - (slot0.x or 0)
		slot6 = ((slot1.y or 0) - (slot0.y or 0)) * 0.5

		if math.sqrt(slot5 * slot5 + slot6 * slot6) >= 0.001 then
			slot6 = slot6 / slot7
			slot5 = slot5 / slot7
		else
			slot6 = 0
			slot5 = slot0._attackFacing or slot0.facing or 1
		end

		if slot4 and slot1._collisionDrive and slot1._collisionDrive.owner == slot0 then
			slot1._collisionDrive.atk = slot2

			return
		end

		slot1._collisionDrive = {
			t = 0,
			distance = 12,
			owner = slot0,
			chainCast = require("src.game.combat").chain_casting.capture(slot0),
			atk = slot2,
			dur = slot0.skill.dur or 0.5,
			nx = slot5,
			ny = slot6,
			stunDur = slot0.skill.stunDur or 0.5
		}

		if slot4 then
			slot1._collisionDrive.phase = "windup"
		end

		slot1._kb = nil

		collisionDriveInterrupt(slot1)
	end
	collisionDrive.impact = collisionDriveImpact
	local function collisionDriveAdvanceHelper3(slot0)
		return slot0._bodyColX or slot0.colX or (slot0.x or 0) - 8, slot0._bodyColY or slot0.colY or (slot0.y or 0) - 8, slot0._bodyColW or slot0.colW or 16, slot0._bodyColH or slot0.colH or 16
	end
	local function collisionDriveAdvanceHelper4(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10, slot11, slot12, slot16, slot17, slot18, slot19, slot20, slot21, slot22, slot23
		slot7, slot8, slot9, slot10 = collisionDriveAdvanceHelper3(slot6)
		slot11 = 0
		slot12 = 1
		slot16 = {
			slot1,
			slot5,
			slot8 - slot3,
			slot17
		}
		slot17 = slot8 + slot10

		for slot16, slot17 in ipairs({
			{
				slot0,
				slot4,
				slot7 - slot2,
				slot7 + slot9
			},
			slot16
		}) do
			slot18 = slot17[1]
			slot20 = slot17[3]
			slot21 = slot17[4]

			if math.abs(slot17[2]) < 1e-06 then
				if slot18 < slot20 or slot21 < slot18 then
					return
				end
			else
				if (slot20 - slot18) / slot19 > (slot21 - slot18) / slot19 then
					slot23 = slot22
					slot22 = slot23
				end

				if math.min(slot12, slot23) < math.max(slot11, slot22) then
					return
				end
			end
		end

		return slot11
	end
	local collisionDriveFrameDurations = { 0.22, 0.24, 0.26, 0.28, 0.18, 0.2 }
	local function collisionDriveFrameDuration(slot0, slot1)
		return collisionDriveFrameDurations[slot0.anim and slot0.anim.frame or 1] or slot1
	end
	collisionDrive.frameDuration = collisionDriveFrameDuration
	local function collisionDriveAdvanceHelper5(slot0, slot1, slot2)
		local slot6, slot7
		slot0.y = (slot0.y or 0) + slot2
		slot0.x = (slot0.x or 0) + slot1

		for slot6, slot7 in ipairs({
			"colX",
			"_bodyColX"
		}) do
			if slot0[slot7] then
				slot0[slot7] = slot0[slot7] + slot1
			end
		end

		for slot6, slot7 in ipairs({
			"colY",
			"_bodyColY"
		}) do
			if slot0[slot7] then
				slot0[slot7] = slot0[slot7] + slot2
			end
		end
	end
	local function collisionDriveAdvanceHelper6(slot0, slot1)
		local slot2
		if slot1 and slot1.target and slot2._collisionDrive and slot2._collisionDrive.cast == slot1 and slot2._collisionDrive.phase == "windup" then
			collisionDriveUpdateHelper1(slot2)
		end
	end
	local function collisionDriveAdvanceHelper7(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8
		slot5 = (slot2.target.x or 0) - (slot1.x or 0)
		slot6 = (slot4.y or 0) - (slot1.y or 0)

		if slot2.rangeGroundDy == nil then
			slot2.rangeYScale = slot3 and math.max(0.1, math.min(1, tonumber(slot0.ui and slot0.ui.battle and slot0.ui.battle.rangeEllipseYScale) or 0.5)) or 1
			slot2.rangeStartY = slot6
			slot2.rangeGroundDy = math.sqrt(math.max(0, (slot3 and slot3(slot1, slot4) or slot5 * slot5 + slot6 * slot6) - slot5 * slot5)) * (slot6 < 0 and -1 or 1)
		end

		slot7 = slot2.rangeGroundDy + (slot6 - slot2.rangeStartY) / slot2.rangeYScale

		if duelistSkillTargeting.inContact(slot1, slot4) then
			return 0
		end

		slot8 = require("src.game.combat").skill_reach.dx(slot1, slot4)

		return slot8 * slot8 + slot7 * slot7
	end
	local function collisionDriveAdvance(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18, slot19, slot20, slot21, slot23, slot24, slot25, slot26, slot27, slot28, slot29, slot30
		if slot2.released or not collisionDriveAdvanceHelper1(slot2.target) or not slot3(slot2.target, slot1, slot0) then
			return
		end

		slot5 = tonumber(slot1.skill.range) or 35

		if collisionDriveAdvanceHelper7(slot0, slot1, slot2, slot4) > slot5 * slot5 then
			collisionDriveAdvanceHelper6(slot1, slot2)

			return
		end

		slot7 = slot1.anim.frame or 1
		slot8 = 0
		slot12 = 4

		for slot12 = 1, math.min(slot12, slot7 - 1) do
			slot8 = slot8 + collisionDriveFrameDurations[slot12]
		end

		if slot7 <= 4 then
			slot8 = slot8 + math.min(slot1.anim.t or 0, collisionDriveFrameDurations[slot7])
		end

		slot9 = math.min(1, slot8)
		slot2.walkProgress = slot9

		if math.max(0, slot9 - (slot2.walkProgress or 0)) * 16 <= 0 then
			return
		end

		slot12 = slot2.nx * slot10
		slot13 = slot2.ny * slot10

		if collisionDriveAdvanceHelper2(slot2.target) then
			slot15 = math.min(slot10, math.max(0, math.sqrt(((slot11.x or 0) - (slot1.x or 0))^2 + ((slot11.y or 0) - (slot1.y or 0))^2) - 18))

			collisionDriveAdvanceHelper5(slot1, slot2.nx * slot15, slot2.ny * slot15)

			return
		end

		if not slot11._collisionDrive or slot14.cast ~= slot2 then
			return
		end

		slot15, slot16, slot17, slot18 = collisionDriveAdvanceHelper3(slot11)
		slot19 = 1
		slot20 = nil
		slot21 = ipairs
		slot23 = slot0.enemies or {}

		for slot24, slot25 in slot21(slot23) do
			if slot25 ~= slot11 and collisionDriveAdvanceHelper1(slot25) and slot3(slot25, slot1, slot0) then
				slot26, slot27, slot28, slot29 = collisionDriveAdvanceHelper3(slot25)

				if (slot26 + slot28 * 0.5 - (slot15 + slot17 * 0.5)) * slot2.nx + (slot27 + slot29 * 0.5 - (slot16 + slot18 * 0.5)) * slot2.ny >= 0 and collisionDriveAdvanceHelper4(slot15, slot16, slot17, slot18, slot12, slot13, slot25) and (slot30 < slot19 or slot30 == slot19 and slot25 == slot14.contactTarget) then
					slot20 = slot25
					slot19 = slot30
				end
			end
		end

		if slot20 and not collisionDriveAdvanceHelper2(slot20) then
			if slot14.contactTarget and slot21 ~= slot20 and slot21._collisionDrivePassenger and slot21._collisionDrivePassenger.drive == slot14 then
				slot21._collisionDrivePassenger = nil

				if (slot21.stunT or 0) <= 0 and not slot21._casting then
					slot21._suppressAttack = false
				end
			end

			slot14.contactTarget = slot20
			slot20._collisionDrivePassenger = {
				driver = slot11,
				drive = slot14
			}

			collisionDriveInterrupt(slot20)
			collisionDriveAdvanceHelper5(slot20, slot12 * (1 - slot19), slot13 * (1 - slot19))
			collisionDriveAdvanceHelper5(slot11, slot12, slot13)
			collisionDriveAdvanceHelper5(slot1, slot12, slot13)
		else
			collisionDriveAdvanceHelper5(slot11, slot12 * slot19, slot13 * slot19)
			collisionDriveAdvanceHelper5(slot1, slot12 * slot19, slot13 * slot19)
		end
	end
	collisionDrive.advance = collisionDriveAdvance
	local function collisionDriveUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10
		slot5 = slot1._collisionWindup

		burstThrust.updateCast(slot0, slot1, slot2, slot3, slot4)

		slot6 = slot1.skill.burstCast

		if slot1._collisionWindup and slot5 ~= slot6 then
			collisionDriveAdvanceHelper6(slot1, slot5)
		end

		slot1._collisionWindup = slot6

		if not slot6 then
			return
		end

		if not slot6.initialized then
			slot6.initialized = true

			collisionDriveAdvanceHelper7(slot0, slot1, slot6, slot4)

			slot7 = slot6.target
			slot8 = (slot7.x or 0) - (slot1.x or 0)
			slot9 = ((slot7.y or 0) - (slot1.y or 0)) * 0.5
			slot10 = math.sqrt(slot8 * slot8 + slot9 * slot9)

			if slot10 >= 0.001 then
				slot9 = slot9 / slot10
				slot8 = slot8 / slot10
			else
				slot9 = 0
				slot8 = slot1._attackFacing or 1
			end

			slot6.ny = slot9
			slot6.nx = slot8

			if not collisionDriveAdvanceHelper2(slot7) then
				slot7._collisionDrive = {
					distance = 12,
					phase = "windup",
					t = 0,
					owner = slot1,
					chainCast = require("src.game.combat").chain_casting.capture(slot1),
					cast = slot6,
					nx = slot8,
					ny = slot9,
					dur = slot1.skill.dur or 0.5,
					stunDur = slot1.skill.stunDur or 0.5
				}
				slot7._kb = nil

				collisionDriveInterrupt(slot7)
			end
		end

		if slot2 > 0 then
			collisionDrive.advance(slot0, slot1, slot6, slot3, slot4)
		end
	end
	collisionDrive.updateCast = collisionDriveUpdateCast
	local function collisionDriveOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10
		slot7 = slot1.skill and slot1.skill.burstCast

		if not collisionDriveAdvanceHelper1(slot1) or not slot7 or not slot1.anim or slot1.anim.name ~= "attack2" then
			return
		end

		if slot1.anim.frame >= 4 and not slot7.fired then
			slot1.anim.t = 0
			slot1.anim.frame = 4

			collisionDrive.advance(slot0, slot1, slot7, slot4, slot5)

			slot7.fired = true
			slot8 = slot7.target
			slot9 = tonumber(slot1.skill.range) or 35
			slot10 = slot8 and collisionDriveAdvanceHelper7(slot0, slot1, slot7, slot5)

			if collisionDriveAdvanceHelper1(slot8) and slot4(slot8, slot1, slot0) and slot10 <= slot9 * slot9 then
				collisionDrive.impact(slot1, slot8, slot3, slot6, true)

				if not collisionDriveAdvanceHelper1(slot8) or collisionDriveAdvanceHelper2(slot8) then
					require("src.game.combat").branching_bloom.nearby(slot0, slot1, {
						[slot8] = true
					}, slot3 * (slot1.skill.dmgMul or 1.3), slot4, slot6, slot9)
				end
			else
				collisionDriveAdvanceHelper6(slot1, slot7)
			end
		elseif slot1.anim.frame >= 5 and not slot7.released then
			slot1.anim.t = 0
			slot1.anim.frame = 5

			collisionDrive.advance(slot0, slot1, slot7, slot4, slot5)

			slot7.released = true

			if slot7.target and slot8._collisionDrive and slot9.cast == slot7 and slot9.atk then
				slot9.checkContact = true
				slot9.phase = "release"

				collisionDrive.update(slot0, slot8, 0, slot4, slot6)
			else
				collisionDriveAdvanceHelper6(slot1, slot7)
			end
		end

		if slot1.anim.frame > (slot2 and slot2.animations and slot2.animations.attack2 and slot2.animations.attack2.frames or 6) then
			collisionDriveAdvanceHelper6(slot1, slot7)

			slot1._collisionWindup = nil

			burstThrust.finishCast(slot1)
		end
	end
	collisionDrive.onAnimation = collisionDriveOnAnimation
	local function collisionDriveUpdatePassenger(slot0)
		local slot1
		slot1 = slot0._collisionDrivePassenger

		if slot1 then
			if not collisionDriveAdvanceHelper1(slot0) or not collisionDriveAdvanceHelper1(slot1.driver) or slot1.driver._collisionDrive ~= slot1.drive or slot1.drive.contactTarget ~= slot0 then
				slot0._collisionDrivePassenger = nil

				if (slot0.stunT or 0) > 0 and slot0._casting then
					slot0._suppressAttack = true
				end
			end
		end
	end
	collisionDrive.updatePassenger = collisionDriveUpdatePassenger
	local function collisionDriveUpdate(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot19, slot20, slot21, slot22, slot23, slot24, slot25, slot26
		slot5 = slot1._collisionDrive

		if not slot5 then
			return
		end

		if not collisionDriveAdvanceHelper1(slot1) or collisionDriveAdvanceHelper2(slot1) then
			collisionDriveUpdateHelper1(slot1)

			return
		end

		if slot5.phase == "windup" then
			if not collisionDriveAdvanceHelper1(slot5.owner) or not slot5.owner.skill or slot5.owner.skill.burstCast ~= slot5.cast or not slot5.owner.anim or slot5.owner.anim.name ~= "attack2" then
				collisionDriveUpdateHelper1(slot1)
			end

			return
		end

		if slot2 <= 0 and not slot5.checkContact then
			return
		end

		slot5.checkContact = nil
		slot5.t = math.min(slot5.dur, slot5.t + slot2)
		slot8 = ((1 - math.min(1, slot5.t / slot5.dur))^2 - (1 - slot5.t / slot5.dur)^2) * slot5.distance
		slot9 = slot5.nx * slot8
		slot10 = slot5.ny * slot8
		slot11, slot12, slot13, slot14 = collisionDriveAdvanceHelper3(slot1)
		slot15 = nil
		slot16 = math.huge
		slot17 = ipairs
		slot19 = slot0.enemies or {}

		for slot20, slot21 in slot17(slot19) do
			if slot21 ~= slot1 and collisionDriveAdvanceHelper1(slot21) and not collisionDriveAdvanceHelper2(slot21) and slot3(slot21, slot5.owner, slot0) then
				slot22, slot23, slot24, slot25 = collisionDriveAdvanceHelper3(slot21)
				slot26 = nil

				if (slot22 + slot24 * 0.5 - (slot11 + slot13 * 0.5)) * slot5.nx + (slot23 + slot25 * 0.5 - (slot12 + slot14 * 0.5)) * slot5.ny >= 0 then
					slot26 = collisionDriveAdvanceHelper4(slot11, slot12, slot13, slot14, slot9, slot10, slot21)
				end

				if slot26 and (slot26 < slot16 or slot26 == slot16 and slot21 == slot5.contactTarget) then
					slot16 = slot26
					slot15 = slot21
				end
			end
		end

		if slot15 then
			slot10 = slot10 * slot16
			slot9 = slot9 * slot16
		end

		slot1.y = (slot1.y or 0) + slot10
		slot1.x = (slot1.x or 0) + slot9

		for slot20, slot21 in ipairs({
			"colX",
			"_bodyColX"
		}) do
			if slot1[slot21] then
				slot1[slot21] = slot1[slot21] + slot9
			end
		end

		for slot20, slot21 in ipairs({
			"colY",
			"_bodyColY"
		}) do
			if slot1[slot21] then
				slot1[slot21] = slot1[slot21] + slot10
			end
		end

		if slot15 then
			collisionDriveUpdateHelper1(slot1)
			require("src.game.combat").branching_bloom.nearby(slot0, slot5.owner, {
				[slot1] = true,
				[slot15] = true
			}, slot5.atk * 0.6, slot3, slot4, slot5.owner.skill.range or 35)

			for slot20, slot21 in ipairs({
				slot1,
				slot15
			}) do
				if collisionDriveAdvanceHelper1(slot21) then
					slot4(slot21, slot5.atk * 0.6, slot5.owner, nil, {
						battleSkillDamage = true
					})

					if collisionDriveAdvanceHelper1(slot21) then
						slot21.stunT = math.max(slot21.stunT or 0, slot5.stunDur)
						slot21._kb = nil

						collisionDriveInterrupt(slot21)

						slot21.hitFlash = {
							t = 0,
							dur = 0.16
						}
						slot21.hitShake = {
							dur = 0.18,
							amp = 2,
							t = 0
						}
					end
				end
			end
		elseif slot5.dur <= slot5.t then
			require("src.game.combat").branching_bloom.nearby(slot0, slot5.owner, {
				[slot1] = true
			}, slot5.atk * (slot5.owner.skill.dmgMul or 1.3), slot3, slot4, slot5.owner.skill.range or 35)
			collisionDriveUpdateHelper1(slot1)
		end
	end
	collisionDrive.update = collisionDriveUpdate
end

do -- spearCyclone
	spearCyclone = {}
	local function burstThrustAirLiftHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying
	end
	local function crushingCounterUpdateCastHelper1(slot0)
		return burstThrustAirLiftHelper1(slot0) and (slot0.stunT or 0) <= 0 and not slot0._venomMawSwallowed and not slot0._cosmicPressure and not slot0._caveBasiliskPetrified and not slot0._oathHelmStone and not slot0._wastelandPiperCharm and not slot0._succubusCharm
	end
	local function spearCycloneUpdateCastHelper2(slot0)
		local slot1
		slot1 = slot0.skill
		slot1.activeT = 0
		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.cycloneCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	local function spearCycloneActive(slot0)
		local slot1
		slot1 = slot0 and slot0.skill

		return crushingCounterUpdateCastHelper1(slot0) and slot1 and slot1.kind == "SpearCyclone" and slot1.state == "active" and slot1.cycloneCast and slot1.cycloneCast.t < (slot1.dur or 1) and slot0.anim and slot0.anim.name == "attack2"
	end
	spearCyclone.active = spearCycloneActive
	local function spearCycloneIsBasicProjectile(slot0)
		return slot0 and slot0.alive and slot0.side == "enemy" and slot0.basicAttack == true and not slot0.battleSkillDamage and not slot0.skillDamage and not slot0.skillBig and not slot0.caveBasiliskPetrify and not slot0.gazerGaze and not slot0.bloodMoonSlash and not slot0.starlightTheftProjectile and not slot0.starPriestessHammer and not slot0.dragonkinFlameMud and not slot0.visualOnly and not slot0.didDamage
	end
	spearCyclone.isBasicProjectile = spearCycloneIsBasicProjectile
	local function spearCycloneContact(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10, slot11, slot12, slot13
		slot7 = slot0 - slot4
		slot8 = slot1 - slot5

		if slot7 * slot7 + slot8 * slot8 - slot6 * slot6 <= 0 then
			return 0
		end

		if slot2 * slot2 + slot3 * slot3 <= 1e-06 then
			return nil
		end

		slot11 = slot7 * slot2 + slot8 * slot3

		if slot11 * slot11 - slot10 * slot9 < 0 then
			return nil
		end

		if (-slot11 - math.sqrt(slot12)) / slot10 >= 0 and slot13 <= 1 then
			return slot13
		end
	end
	spearCyclone.contact = spearCycloneContact
	local function spearCycloneUpdateCastHelper3(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17
		slot6, slot7 = require("src.game.projectiles").spear_cyclone_area.worldAnchor(slot0, slot1)

		if not slot6 then
			return
		end

		slot8 = slot5.shapes(slot6, slot7, slot2.radius, slot2.pulses * 0.2)
		slot9 = {}
		slot10 = ipairs
		slot12 = slot0.enemies or {}

		for slot13, slot14 in slot10(slot12) do
			if burstThrustAirLiftHelper1(slot14) and slot3(slot14, slot1, slot0) then
				slot15 = require("src.game.combat").skill_reach.dx(slot1, slot14)
				slot16 = (slot14.y or 0) - (slot1.y or 0)

				if slot15 * slot15 + slot16 * slot16 <= slot2.radius * slot2.radius then
					slot9[slot14] = slot5.hitsTarget(slot8, slot14, slot0.getUnitAssetForEnemy and slot0:getUnitAssetForEnemy(slot14))
				end
			end
		end

		if #slot2.targets < require("src.game.combat").branching_bloom.limit(slot0, slot1, 3) then
			slot10 = {}
			slot11 = ipairs
			slot13 = slot0.enemies or {}

			for slot14, slot15 in slot11(slot13) do
				if burstThrustAirLiftHelper1(slot15) and not slot2.seen[slot15] and slot3(slot15, slot1, slot0) then
					slot16 = (slot15.x or 0) - (slot1.x or 0)
					slot17 = (slot15.y or 0) - (slot1.y or 0)

					if slot9[slot15] then
						slot10[#slot10 + 1] = {
							unit = slot15,
							d2 = slot16 * slot16 + slot17 * slot17,
							index = slot14
						}
					end
				end
			end

			slot14 = function(slot0, slot1)
				if slot0.d2 == slot1.d2 then
					return slot0.index < slot1.index
				end

				return slot0.d2 < slot1.d2
			end

			table.sort(slot10, slot14)

			for slot14, slot15 in ipairs(slot10) do
				if require("src.game.combat").branching_bloom.limit(slot0, slot1, 3) <= #slot2.targets then
					break
				end

				if not slot2.seen[slot15.unit] then
					slot2.seen[slot15.unit] = true
					slot2.targets[#slot2.targets + 1] = slot15.unit
				end
			end
		end

		for slot13, slot14 in ipairs(slot2.targets) do
			if not crushingCounterUpdateCastHelper1(slot1) then
				return
			end

			if burstThrustAirLiftHelper1(slot14) and slot3(slot14, slot1, slot0) and slot9[slot14] and not require("src.game.combat").branching_bloom.extra(slot0, slot1, slot13, 3, slot14, slot2.atk * (slot1.skill.dmgMul or 0.25), slot4) then
				slot4(slot14, slot2.atk * (slot1.skill.dmgMul or 0.25), slot1, nil, {
					battleSkillDamage = true,
					cycloneFinal = slot2.pulses == 5,
					cyclonePulse = slot2.pulses
				})
			end
		end
	end
	local function spearCycloneUpdateCast(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17
		slot7 = slot1.skill

		if slot7.state == "active" then
			if not spearCyclone.active(slot1) then
				spearCycloneUpdateCastHelper2(slot1)

				return
			end

			slot8 = slot7.cycloneCast
			slot8.size = slot6 or slot8.size
			slot8.t = math.min(slot7.dur or 1, slot8.t + math.max(0, slot2))
			slot7.activeT = slot8.t

			while slot8.pulses < 5 and slot8.t + 1e-09 >= (slot8.pulses + 1) * 0.2 do
				slot8.pulses = slot8.pulses + 1

				spearCycloneUpdateCastHelper3(slot0, slot1, slot8, slot3, slot4)

				if not crushingCounterUpdateCastHelper1(slot1) then
					spearCycloneUpdateCastHelper2(slot1)

					return
				end
			end

			if slot8.t >= (slot7.dur or 1) then
				spearCycloneUpdateCastHelper2(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = "attack2"
			slot1.facing = slot8.facing
			slot1._attackFacing = slot8.facing

			return
		end

		slot7.cdT = (slot7.cdT or 0) + slot2

		if slot7.cdT < (slot7.cd or 6) then
			return
		end

		slot7.ready = true

		if not crushingCounterUpdateCastHelper1(slot1) or not slot1.anim then
			return
		end

		slot8 = slot7.range or 40
		slot9 = {}
		slot10 = {}
		slot11 = ipairs
		slot13 = slot0.enemies or {}

		for slot14, slot15 in slot11(slot13) do
			if burstThrustAirLiftHelper1(slot15) and not slot10[slot15] and slot3(slot15, slot1, slot0) then
				slot10[slot15] = true
				slot16 = require("src.game.combat").skill_reach.dx(slot1, slot15)
				slot17 = (slot15.y or 0) - (slot1.y or 0)

				if slot16 * slot16 + slot17 * slot17 <= slot8 * slot8 then
					slot9[#slot9 + 1] = {
						unit = slot15,
						d2 = slot16 * slot16 + slot17 * slot17,
						index = slot14
					}
				end
			end
		end

		table.sort(slot9, function (slot0, slot1)
			if slot0.d2 == slot1.d2 then
				return slot0.index < slot1.index
			end

			return slot0.d2 < slot1.d2
		end)

		slot11 = false

		if #slot9 == 0 then
			slot12 = ipairs
			slot14 = slot0.projectiles or {}

			for slot15, slot16 in slot12(slot14) do
				if spearCyclone.isBasicProjectile(slot16) and spearCyclone.contact(slot16.x or 0, slot16.y or 0, (slot16.vx or 0) * (slot16.holdSpawnPosition and 0 or slot2), (slot16.vy or 0) * (slot16.holdSpawnPosition and 0 or slot2), slot1.x or 0, slot1.y or 0, slot8) then
					slot11 = true

					break
				end
			end
		end

		if #slot9 == 0 and not slot11 then
			return
		end

		slot12 = slot9[1] and ((slot9[1].unit.x or 0) >= (slot1.x or 0) and 1 or -1) or slot1.facing or 1

		require("src.game.combat").chain_casting.begin(slot1)

		slot7.activeT = 0
		slot7.cdT = require("src.game.combat").chain_casting.reset(slot7)
		slot7.ready = false
		slot7.active = true
		slot7.state = "active"
		slot7.cycloneCast = {
			removed = 0,
			pulses = 0,
			t = 0,
			radius = slot8,
			facing = slot12,
			parries = {},
			atk = slot5,
			size = slot6,
			targets = {},
			seen = {}
		}
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingSpearHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = "attack2"
		slot1.facing = slot12
		slot1._attackFacing = slot12
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = "attack2"
		slot1.anim._desynced = true
	end
	spearCyclone.updateCast = spearCycloneUpdateCast
	local function spearCycloneOnAnimation(slot0)
		if spearCyclone.active(slot0) and slot0.anim.frame > 7 then
			slot0.anim.t = 0
			slot0.anim.frame = 7
		end
	end
	spearCyclone.onAnimation = spearCycloneOnAnimation
	local function spearCycloneIntercept(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot18
		if slot2 <= 0 or not spearCyclone.isBasicProjectile(slot1) then
			return false
		end

		slot4 = slot1.holdSpawnPosition and 0 or slot2
		slot5 = (slot1.vx or 0) * slot4
		slot6 = (slot1.vy or 0) * slot4
		slot7, slot8 = nil
		slot9 = ipairs
		slot11 = slot0.allies or {}

		for slot12, slot13 in slot9(slot11) do
			if spearCyclone.active(slot13) and slot13.skill.cycloneCast.removed < require("src.game.awakening").param(slot13, "S18", "projectile_limit", 2) + (not require("src.game.awakening").isV8Family(slot13, slot0) and require("src.game.awakening").has(slot13, "S15") and 1 or 0) then
				slot14, slot15 = require("src.game.projectiles").spear_cyclone_area.worldAnchor(slot0, slot13)
				slot16 = slot13.skill.cycloneCast

				if slot14 and spearCyclone.contact(slot1.x or 0, (slot1.y or 0) / 0.58, slot5, slot6 / 0.58, slot14, slot15 / 0.58, slot16.radius * 1.05 * (1 + 0.06 * math.sin(slot16.t * 26))) and (not slot8 or slot18 < slot8) then
					slot8 = slot18
					slot7 = slot13
				end
			end
		end

		if not slot7 then
			return false
		end

		slot9 = slot7.skill.cycloneCast
		slot9.removed = slot9.removed + 1
		slot9.parries[#slot9.parries + 1] = {
			x = (slot1.x or 0) + slot5 * slot8,
			y = (slot1.y or 0) + slot6 * slot8,
			t = slot9.t
		}
		slot1.y = (slot1.y or 0) + slot6 * slot8
		slot1.x = (slot1.x or 0) + slot5 * slot8
		slot10, slot11 = require("src.game.projectiles").spear_cyclone_area.worldAnchor(slot0, slot7)
		slot12 = slot1.x - slot10
		slot13 = (slot1.y - slot11) / 0.3364

		if math.sqrt(slot12 * slot12 + slot13 * slot13) < 0.001 then
			slot13 = -(slot1.vy or 0)
			slot12 = -(slot1.vx or 1)
			slot14 = math.max(0.001, math.sqrt(slot12 * slot12 + slot13 * slot13))
		end

		slot12 = slot12 / slot14
		slot15 = math.max(130, math.min(260, math.sqrt((slot1.vx or 0)^2 + (slot1.vy or 0)^2) * 0.8))
		slot1.vy = slot13 / slot14 * slot15 - 110
		slot1.vx = slot12 * slot15
		slot1._spearCycloneDeflect = {
			t = 0,
			dur = 0.55,
			spin = (slot12 >= 0 and 1 or -1) * 13,
			alpha = slot1.alpha or 1,
			remaining = math.max(0, slot2 - slot4 * slot8)
		}
		slot1.didDamage = true
		slot1.basicAttack = false
		slot1.visualOnly = true
		slot1.opaqueBottomAnchor = nil
		slot1.anchoredLaser = nil
		slot1.holdSpawnPosition = nil
		slot1.renderAboveOwner = true
		slot1._spearCycloneRemoved = true

		return true
	end
	spearCyclone.intercept = spearCycloneIntercept
	local function spearCycloneUpdateDeflected(slot0, slot1)
		local slot2
		if not slot0._spearCycloneDeflect or slot1 <= 0 then
			return
		end

		if slot2.remaining then
			slot1 = slot2.remaining
			slot2.remaining = nil
		end

		slot1 = math.max(0, math.min(slot1, slot2.dur - slot2.t))
		slot2.t = slot2.t + slot1
		slot0.x = slot0.x + slot0.vx * slot1
		slot0.y = slot0.y + slot0.vy * slot1 + 320 * slot1 * slot1
		slot0.vy = slot0.vy + 640 * slot1
		slot0.rot = (slot0.rot or 0) + slot2.spin * slot1
		slot0.alpha = slot2.alpha * math.min(1, math.max(0, (slot2.dur - slot2.t) / 0.18))

		if slot2.dur <= slot2.t then
			slot0.alive = false
		end
	end
	spearCyclone.updateDeflected = spearCycloneUpdateDeflected
end

do -- cleansingWave
	cleansingWave = {}
	local function cleansingWaveUpdateHorseKnockbackCooldown(slot0, slot1)
		local slot2
		if not slot0._plainsHorseKnockbackT then
			return
		end

		slot0._plainsHorseKnockbackT = slot0._plainsHorseKnockbackT - math.max(0, slot1) > 1e-09 and slot2 or nil
	end
	cleansingWave.updateHorseKnockbackCooldown = cleansingWaveUpdateHorseKnockbackCooldown
	local function cleansingWaveUpdateHop(slot0, slot1)
		local slot2, slot3, slot4, slot5
		slot2 = slot0._kb

		if not slot2 or not slot2.waveHop then
			return
		end

		slot3 = math.min(1, (slot2.t or 0) / slot2.dur)
		slot2.t = math.min(slot2.dur, (slot2.t or 0) + math.max(0, slot1))
		slot4 = slot2.t / slot2.dur
		slot5 = slot2.dist * (2 * slot4 - slot4 * slot4 - (2 * slot3 - slot3 * slot3))
		slot0.x = (slot0.x or 0) + slot2.dirX * slot5
		slot0.y = (slot0.y or 0) + (slot2.dirY or 0) * slot5

		if slot2.dur <= slot2.t then
			slot0._kb = nil
		end
	end
	cleansingWave.updateHop = cleansingWaveUpdateHop
	local function cleansingWaveHopLift(slot0, slot1)
		local slot2, slot3
		slot2 = slot0 and slot0._kb

		if not slot2 or not slot2.waveHop then
			return 0
		end

		slot3 = math.max(0, math.min(1, (slot2.t or 0) / slot2.dur))

		return 4 * slot3 * (1 - slot3) * slot2.height * (slot1 or 1)
	end
	cleansingWave.hopLift = cleansingWaveHopLift
	local cleansingWaveDebuffKeys = { "stingerPoison", "poison", "shrinkDebuff", "_flameEruptionBurn", "firebreatherBurn", "dragonkinBurn", "doomDragonBurn", "_suppressiveRound", "_shatterCannon", "_spaceHunterGravityRange", "_bleed" }
	local function cleansingWaveDebuffKey(slot0)
		local slot4, slot5
		for slot4, slot5 in ipairs(cleansingWaveDebuffKeys) do
			if debuffs.isActive(slot0, slot5) then
				return slot5
			end
		end
	end
	cleansingWave.debuffKey = cleansingWaveDebuffKey
	local function cleansingWaveCleanseOne(slot0, slot1)
		local slot2, slot3
		if not (slot1 or cleansingWave.debuffKey(slot0)) then
			return false
		end

		slot2 = slot0[slot1]

		if slot1 == "gazerAtkDown" then
			if (tonumber(slot2.mul) or 0.8) > 0 then
				slot0.dmg = math.max(0, (tonumber(slot0.dmg) or 0) / slot3)
			end
		elseif slot1 == "_suppressiveRound" or slot1 == "_shatterCannon" then
			slot2.t = 0

			suppressiveRound.updateDebuff(slot0, 0)

			if slot0._spaceHunterGravityRange then
				slot0.distance = math.min(slot0.distance, slot0._spaceHunterGravityRange.range or 55)
			end
		elseif slot1 == "_spaceHunterGravityRange" then
			slot0.distance = slot2.originalDistance or slot0.distance

			if slot0._suppressiveRound then
				slot0.distance = math.min(slot0.distance, slot0._suppressiveRound.baseDistance * 0.65)
			end

			if slot0._shatterCannon then
				slot0.distance = math.min(slot0.distance, 60)
			end
		elseif slot1 == "shrinkDebuff" then
			slot2.dur = 0

			shrinkImprint.update(slot0, 0)
		end

		if slot1 == "stingerPoison" then
			if slot0.poison == slot2 or slot0.poison and slot0.poison.source == "stinger_bat" then
				slot0.poison = nil
			end
		elseif slot1 == "poison" and slot0.stingerPoison == slot2 then
			slot0.stingerPoison = nil
		end

		slot0[slot1] = nil

		return true, slot1
	end
	cleansingWave.cleanseOne = cleansingWaveCleanseOne
end

do -- flameCall
	flameCall = {}
	local function shrinkRayRollHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function flameCallImmune(slot0, slot1)
		return slot0 and slot0.isFireSpirit and slot1 and slot1.burn == true
	end
	flameCall.immune = flameCallImmune
	local function flameCallApplyBurn(slot0, slot1, slot2)
		local slot3
		if not shrinkRayRollHelper1(slot0) or slot0.isFireSpirit then
			return
		end

		if require("src.game.combat").status_effects.blindMiss(slot1) then
			return
		end

		if slot0.firebreatherBurn and slot3.fireSpirit and (slot3.t or 0) > 0 then
			slot3.t = 3

			return
		end

		slot0.firebreatherBurn = {
			fireSpirit = true,
			t = 3,
			tickT = 0,
			visualT = 0,
			source = slot1,
			sourceAtk = slot2 or slot1.dmg or 12,
			tickDamage = math.floor((slot2 or slot1.dmg or 12) * 0.3 + 0.5)
		}
	end
	flameCall.applyBurn = flameCallApplyBurn
	local function flameCallFinish(slot0)
		local slot1, slot2
		slot1 = slot0.skill
		slot2 = slot1 and slot1.flameCast and slot1.flameCast.partner
		if slot0.skill.flameCast and slot1.flameCast.emerging and slot1.flameCast.emerging._fireSpiritEmerging then
			slot1.flameCast.emerging.alive = false
		end

		if slot1.flameCast and slot1.flameCast.partner then
			slot2._flameDescentPartner = nil
			slot2._suppressAttack = false
			slot2._casting = false

			if shrinkRayRollHelper1(slot2) and slot2.anim and slot2.anim.name == "attack2" then
				slot2.anim = {
					t = 0,
					frame = 1,
					name = "idle"
				}
			end
		end

		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.flameCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	flameCall.finish = flameCallFinish
	local function flameCallUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6
		slot5 = slot1.skill

		if not shrinkRayRollHelper1(slot1) or (slot1.stunT or 0) > 0 or (slot1.fearT or 0) > 0 or slot1._caveBasiliskPetrified or slot1._oathHelmStone or slot1._venomMawSwallowed or slot1._succubusCharm or slot1._wastelandPiperCharm then
			if slot5.state then
				flameCall.finish(slot1)
			end

			return
		end

		if slot5.state == "active" then
			if not slot1.anim or slot1.anim.name ~= "attack2" then
				flameCall.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = "attack2"

			return
		end

		slot5.cdT = (slot5.cdT or 0) + slot2

		if slot5.cdT < (slot5.cd or 8) or not slot1.anim then
			return
		end

		slot6 = nil

		if slot5.kind == "FlameDescent" and flameCall.findSpirit(slot0, slot1) then
			if not require("src.game.awakening").skillAim(slot0, slot1, flameCall.chooseTarget(slot0, slot1, slot3, slot4), (slot1.distance or 140) + 1, 45, 3, slot3, slot4) then
				slot5.cdT = math.min(slot5.cdT, slot5.cd or 8)

				return
			end

			slot1.facing = slot1.x <= slot6.x and 1 or -1
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.active = true
		slot5.state = "active"
		slot5.flameCast = {
			fired = false,
			target = slot6
		}

		require("src.game.awakening").trackSkill(slot0, slot1, slot5.flameCast)

		slot1._suppressAttack = true
		slot1._casting = true
		slot1._volleyFollowup = nil
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = "attack2"
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = "attack2"
		slot1._attackFacing = slot1.facing or 1
	end
	flameCall.updateCast = flameCallUpdateCast
	local function flameCallChooseTarget(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot8, slot9, slot10, slot11
		slot4 = nil
		slot5 = ((slot1.distance or 140) + 1)^2
		slot6 = ipairs
		slot8 = slot0.enemies or {}

		for slot9, slot10 in slot6(slot8) do
			if shrinkRayRollHelper1(slot10) and (not slot2 or slot2(slot10, slot1, slot0)) and slot5 >= (slot3 and slot3(slot1, slot10) or (slot10.x - slot1.x)^2 + (slot10.y - slot1.y)^2) then
				slot5 = slot11
				slot4 = slot10
			end
		end

		return slot4
	end
	flameCall.chooseTarget = flameCallChooseTarget
	local function flameCallUpdateSummon(slot0, slot1)
		if not slot0.isFireSpirit then
			return
		end

		slot0._flameEruptionBurn = nil
		slot0.doomDragonBurn = nil
		slot0.dragonkinBurn = nil
		slot0.firebreatherBurn = nil

		if shrinkRayRollHelper1(slot0) and not shrinkRayRollHelper1(slot0.master) then
			slot0._fireSpiritEmerging = nil

			slot1(slot0)
		end
	end
	flameCall.updateSummon = flameCallUpdateSummon
	local function flameCallFindSpirit(slot0, slot1)
		local slot2, slot4, slot5, slot6
		slot2 = ipairs
		slot4 = slot0.allies or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6.isFireSpirit and slot6.master == slot1 and shrinkRayRollHelper1(slot6) then
				return slot6
			end
		end
	end
	flameCall.findSpirit = flameCallFindSpirit
	local function flameCallSpawn(slot0, slot1, slot2)
		local slot6, slot7
		slot7 = slot0._allySpawnIndex
		slot6 = slot2("M", (slot1.x or 0) + (slot1._attackFacing or slot1.facing or 1) * 24, slot1.y or 0)
		slot0._allySpawnIndex = slot7
		slot6.master = slot1
		slot6.isFireSpirit = true
		slot6.isSummon = true
		slot7 = slot1.skill.kind == "FlameDescent"
		slot6.isFlameSpirit = slot7
		slot6.rank = slot7 and 3 or 2
		slot6.grade = "rare"
		slot6.sym = "M"
		slot6.subclassKey = "불 정령"
		slot6.subclassName = "불 정령"
		slot6.subclass = "불 정령"
		slot6.skin = "Fire Spirit"

		if slot7 then
			slot6.subclassKey = "화염 정령"
			slot6.subclassName = "화염 정령"
			slot6.subclass = "화염 정령"
			slot6.skin = "Flame Spirit"
		end

		slot6.displayName = slot6.subclassName
		slot6.speed = 60
		slot6.distance = 50
		slot6.dmg = 12
		slot6.maxhp = 100
		slot6.hp = 100

		if slot7 then
			slot6.maxhp = 170 + (slot1.maxhp or 0) * require("src.game.awakening").param(slot1, "M27", "owner_maxhp_add_pct") / 100
			slot6.speed = 55
			slot6.distance = 55
			slot6.dmg = 18
			slot6.hp = slot6.maxhp
		end

		slot6.atkPeriod = slot7 and 1.25 or 1.4285714285714286
		slot6.atkTicks = math.max(1, math.floor(slot6.atkPeriod * 60 + 0.5))
		slot6.coolTicks = 0
		slot6.life = math.huge
		slot6.role = "warrior"
		slot6.spawnVFX = nil
		slot6.skill = nil
		slot6.imprints = {}
		slot6.randomOption = nil
		slot6.randomOptions = nil
		slot6._baseDmg = slot6.dmg
		slot6._baseMaxHP = slot6.maxhp
		slot6.power, slot6._powerRaw, slot6._powerMeta = require("src.game.power").power(slot6.maxhp, slot6.dmg, 1 / slot6.atkPeriod)
		slot6._suppressAttack = true
		slot6._casting = true
		slot6._fireSpiritEmerging = true
		slot6.anim = {
			t = 0,
			frame = 6,
			reverse = true,
			name = "death"
		}

		require("src.game.awakening").summon(slot0, slot1, slot6)

		slot0.allies[#slot0.allies + 1] = slot6

		return slot6
	end
	flameCall.spawn = flameCallSpawn
	local function flameCallBurst(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot10, slot11, slot12, slot13
		slot6 = {}
		slot7 = (slot1.skill.burstRange or 50) * require("src.game.awakening").skillScale(slot1)
		slot8 = ipairs
		slot10 = slot0.enemies or {}

		for slot11, slot12 in slot8(slot10) do
			slot13 = require("src.game.combat").skill_reach.squared(slot2, slot12, ((slot12.x or 0) - slot2.x)^2 + ((slot12.y or 0) - slot2.y)^2)

			if shrinkRayRollHelper1(slot12) and slot4(slot12, slot1, slot0) and (slot13 <= slot7 * slot7 or duelistSkillTargeting.inContact(slot2, slot12)) then
				slot6[#slot6 + 1] = {
					e = slot12,
					d = slot13
				}
			end
		end

		table.sort(slot6, function (slot0, slot1)
			return slot0.d < slot1.d
		end)

		slot11 = 2

		for slot11 = 1, math.min(slot11, #slot6) do
			slot12 = slot6[slot11].e

			slot5(slot12, slot3 * 0.7, slot1, nil, {
				battleSkillDamage = true
			})
			flameCall.applyBurn(slot12, slot2)
		end

		require("src.ui.effects").fire_spirit_burst.spawn(slot0, slot2, slot7)
	end
	flameCall.burst = flameCallBurst
	local function flameCallOnBasicAnimation(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7
		if not slot1._pendingFireSpiritHit then
			return
		end

		if not shrinkRayRollHelper1(slot1) or slot1._fireSpiritEmerging or (slot1.stunT or 0) > 0 or (slot1.fearT or 0) > 0 or not slot1.anim or slot1.anim.name ~= "attack" then
			slot1._pendingFireSpiritHit = nil

			return
		end

		if slot1.anim.frame < (slot1.isFlameSpirit and 5 or 4) then
			return
		end

		slot1.anim.t = 0
		slot1.anim.frame = slot6
		slot1._pendingFireSpiritHit = nil

		if not shrinkRayRollHelper1(slot5.target) or not slot2(slot7, slot1, slot0) then
			return
		end

		if not duelistSkillTargeting.inContact(slot1, slot7) and require("src.game.combat").skill_reach.squared(slot1, slot7, slot4 and slot4(slot1, slot7) or (slot7.x - slot1.x)^2 + (slot7.y - slot1.y)^2) > ((slot1.distance or 50) + 1)^2 then
			return
		end

		slot3(slot7, slot5.dmg, slot1, nil, {
			battleSkillDamage = false,
			basicAttack = true
		})
	end
	flameCall.onBasicAnimation = flameCallOnBasicAnimation
	local function flameCallOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10
		slot7 = slot1.skill
		slot8 = slot7 and slot7.flameCast

		if not shrinkRayRollHelper1(slot1) or not slot8 or not slot1.anim or slot1.anim.name ~= "attack2" then
			return
		end

		if slot1.anim.frame >= 3 and not slot8.fired then
			slot1.anim.t = 0
			slot1.anim.frame = 3
			slot8.fired = true

			if flameCall.findSpirit(slot0, slot1) and slot7.kind == "FlameDescent" then
				slot8.partner = slot9
				slot9._flameDescentPartner = true
				slot9._suppressAttack = true
				slot9._casting = true
				slot9._pendingFireSpiritHit = nil
				slot9.anim = {
					t = 0,
					frame = 3,
					name = "attack2"
				}
				slot9.facing = slot1._attackFacing or slot1.facing or 1
			elseif slot9 then
				flameCall.burst(slot0, slot1, slot9, slot4, slot5, slot6)
			else
				slot8.emerging = flameCall.spawn(slot0, slot1, slot3)

				if slot7.kind == "FlameDescent" and require("src.game.awakening").param(slot1, "M28", "summon_fireball_pct") > 0 and flameCall.chooseTarget(slot0, slot1, slot5) then
					require("src.game.projectiles").flame_descent.launch(slot0, slot1, slot8.emerging, slot10, slot4 * require("src.game.awakening").param(slot1, "M28", "summon_fireball_pct") / 100)
				end
			end
		end

		if slot8.partner and shrinkRayRollHelper1(slot8.partner) then
			slot9 = slot8.partner
			slot9.anim.frame = math.min(9, slot1.anim.frame)
			slot9.anim.name = "attack2"

			if slot1.anim.frame >= 5 and not slot8.projectileFired then
				slot1.anim.t = 0
				slot1.anim.frame = 5
				slot9.anim.frame = 5
				slot8.projectileFired = true

				require("src.game.awakening").trackSkill(slot0, slot1, slot8)

				if (not slot8.target or not slot10.awakeningPoint) and (not shrinkRayRollHelper1(slot10) or not slot5(slot10, slot1, slot0)) then
					slot10 = flameCall.chooseTarget(slot0, slot1, slot5)
				end

				if slot10 and (slot9.stunT or 0) <= 0 and (slot9.fearT or 0) <= 0 then
					require("src.game.projectiles").flame_descent.launch(slot0, slot1, slot9, slot10, slot4)
				end
			end
		end

		if slot8.emerging and shrinkRayRollHelper1(slot9) and slot9._fireSpiritEmerging then
			if (slot2 and slot2.animations and slot2.animations.attack2 and slot2.animations.attack2.frames or 10) < 8 and slot10 < slot1.anim.frame and not slot8.finalEmergenceHeld then
				slot8.finalEmergenceHeld = true
				slot1.anim.t = 0
				slot1.anim.frame = slot10
				slot9.anim.reverse = true
				slot9.anim.t = 0
				slot9.anim.frame = 1
				slot9.anim.name = "death"

				return
			end

			if slot1.anim.frame > 8 or not not slot8.finalEmergenceHeld then
				slot9._suppressAttack = false
				slot9._casting = false
				slot9._fireSpiritEmerging = nil
				slot9.anim = {
					t = 0,
					frame = 1,
					name = "idle"
				}
			else
				slot9.anim.reverse = true
				slot9.anim.t = 0
				slot9.anim.frame = 9 - slot1.anim.frame
				slot9.anim.name = "death"
			end
		end

		if slot1.anim.frame > (slot2 and slot2.animations and slot2.animations.attack2 and slot2.animations.attack2.frames or 10) then
			flameCall.finish(slot1)
		end
	end
	flameCall.onAnimation = flameCallOnAnimation
end

do -- callOfTheDead
	callOfTheDead = { LINGER = 0.6, STAGGER = 0.08 }
	local callOfTheDeadROSTERS = {}
	local callOfTheDeadROSTERSLich = {}
	callOfTheDeadROSTERSLich[1] = { sym = "\236\150\184\235\141\176\235\147\156 \234\177\176\237\149\156 (Undead Brute)", key = "brute", dy = 0, dx = 48 }
	callOfTheDeadROSTERSLich[2] = { sym = "\235\167\157\236\158\144 (Undead)", key = "undead", dy = -20, dx = 34 }
	callOfTheDeadROSTERSLich[3] = { sym = "\235\182\128\237\140\168\236\158\144 (Rotter)", key = "rotter", dy = 20, dx = 34 }
	callOfTheDeadROSTERS.lich = callOfTheDeadROSTERSLich
	local callOfTheDeadROSTERSLichLord = {}
	callOfTheDeadROSTERSLichLord[1] = { sym = "\235\167\157\236\158\144 \235\143\132\236\130\180\236\158\144 (Undead Butcher)", key = "butcher", dy = 0, dx = 50 }
	callOfTheDeadROSTERSLichLord[2] = { sym = "\235\167\157\236\158\144 \234\178\128\235\179\145 (Undead Swordman)", key = "sword1", dy = -22, dx = 36 }
	callOfTheDeadROSTERSLichLord[3] = { sym = "\236\150\184\235\141\176\235\147\156 \237\157\137\235\172\188 (Undead Abomination)", key = "abomination", dy = 12, dx = 70 }
	callOfTheDeadROSTERS.lich_lord = callOfTheDeadROSTERSLichLord
	callOfTheDead.ROSTERS = callOfTheDeadROSTERS
	callOfTheDead.SLOTS = callOfTheDead.ROSTERS.lich
	local function shadowHarvestOnKillHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function callOfTheDeadOnAnimationHelper1(slot0)
		return shadowHarvestOnKillHelper1(slot0) and (slot0.stunT or 0) <= 0 and (slot0.fearT or 0) <= 0 and not slot0._caveBasiliskPetrified and not slot0._oathHelmStone and not slot0._venomMawSwallowed and not slot0._succubusCharm and not slot0._wastelandPiperCharm
	end
	local function callOfTheDeadRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	callOfTheDead.runtime = callOfTheDeadRuntime
	local function callOfTheDeadMatches(slot0)
		return slot0 ~= nil and slot0.skill ~= nil and slot0.skill.kind == "CallOfTheDead"
	end
	callOfTheDead.matches = callOfTheDeadMatches
	local function callOfTheDeadWaitingForSummons(slot0)
		local slot1, slot2, slot4, slot5, slot6
		slot1 = slot0 and slot0._callOfTheDeadFx

		if not callOfTheDead.matches(slot0) or not shadowHarvestOnKillHelper1(slot0) or not slot1 then
			return false
		end

		slot2 = ipairs
		slot4 = slot1.risers or {}

		for slot5, slot6 in slot2(slot4) do
			if not slot6.stoodAt and shadowHarvestOnKillHelper1(slot6.unit) then
				return true
			end
		end

		return false
	end
	callOfTheDead.waitingForSummons = callOfTheDeadWaitingForSummons
	local function callOfTheDeadRoster(slot0)
		return callOfTheDead.ROSTERS[callOfTheDead.runtime(slot0).roster or "lich"] or callOfTheDead.SLOTS
	end
	callOfTheDead.roster = callOfTheDeadRoster
	local function callOfTheDeadSlots(slot0)
		slot0._deadSlots = slot0._deadSlots or {}

		return slot0._deadSlots
	end
	callOfTheDead.slots = callOfTheDeadSlots
	local function callOfTheDeadEmpty(slot0)
		local slot1, slot2, slot6, slot7
		slot1 = {}
		slot2 = callOfTheDead.slots(slot0)
		slot7 = slot0

		for slot6, slot7 in ipairs(callOfTheDead.roster(slot7)) do
			if not shadowHarvestOnKillHelper1(slot2[slot7.key]) then
				slot1[#slot1 + 1] = slot7
			end
		end

		return slot1
	end
	callOfTheDead.empty = callOfTheDeadEmpty
	local function callOfTheDeadPrime(slot0)
		local slot1
		slot1 = slot0 and slot0.skill

		if not slot1 then
			return
		end

		slot1.cd = tonumber(slot1.cd) or 8
		slot1.calledOnce = nil
		slot1.deadCall = nil
		slot1.active = false
		slot1.state = nil
		slot1.cdT = slot1.cd
		slot1._initDelayApplied = true
		slot0._deadSlots = {}
	end
	callOfTheDead.prime = callOfTheDeadPrime
	local function callOfTheDeadFinish(slot0)
		local slot1, slot2
		slot1 = slot0.skill
		slot2 = slot1 and slot1.deadCall and slot1.deadCall.fx
		if slot0.skill and slot1.deadCall and slot1.deadCall.fx and not slot2.endAt then
			slot2.endAt = slot2.t or 0
		end

		if slot1 then
			slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
			slot1.deadCall = nil
			slot1.active = false
			slot1.state = nil
		end

		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	callOfTheDead.finish = callOfTheDeadFinish
	local function lanceExtensionRetractHelper1(slot0, slot1)
		slot0._suppressAttack = true
		slot0._casting = true
		slot0._forceAnimT = math.max(0.2, (slot1 or 0) + 0.1)
		slot0._forceAnim = "attack2"
	end
	local function callOfTheDeadBegin(slot0, slot1, slot2)
		local slot3, slot4, slot5
		slot3 = slot1.skill
		slot4 = callOfTheDead.runtime(slot1)
		slot3.ready = false
		slot3.active = true
		slot3.state = "active"
		slot3.calledOnce = true
		slot5 = {
			t = 0,
			kind = "call_of_the_dead",
			owner = slot1,
			dur = math.huge,
			style = slot4.style,
			risers = {},
			pixel = math.max(1, require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32),
			asset = slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1),
			charge = ((tonumber(slot4.releaseFrame) or 5) - 1) * (tonumber(slot4.animationSpeed) or 0.12)
		}
		slot5.gy = (slot1.y or 0) + 15 * slot5.pixel
		slot5.gx = slot1.x or 0

		if slot0.entityGroundPoint then
			slot5.gx, slot5.gy = slot0.entityGroundPoint(slot0, slot1)
		end

		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot5
		slot1._callOfTheDeadFx = slot5
		slot3.deadCall = {
			released = false,
			fill = slot2,
			fx = slot5
		}
		slot1._volleyFollowup = nil
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1.anim = slot1.anim or {}
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = "attack2"
		slot1.anim._desynced = true
		slot1._attackFacing = slot1.facing or 1

		return slot5
	end
	callOfTheDead.begin = callOfTheDeadBegin
	local function callOfTheDeadUpdateCast(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot8, slot12
		slot4 = slot1.skill

		if not callOfTheDeadOnAnimationHelper1(slot1) then
			if slot4.state then
				callOfTheDead.finish(slot1)
			end

			return
		end

		if slot4.state == "active" then
			if not slot1.anim or slot1.anim.name ~= "attack2" then
				callOfTheDead.finish(slot1)

				return
			end

			lanceExtensionRetractHelper1(slot1, slot2)

			return
		end

		slot4.cdT = math.min(slot4.cd or 8, (slot4.cdT or 0) + (slot2 or 0))

		if slot4.cdT < (slot4.cd or 8) then
			return
		end

		slot4.ready = true

		if #callOfTheDead.empty(slot1) == 0 or not slot1.anim then
			return
		end

		slot6 = callOfTheDead.runtime(slot1)
		slot8 = {}
		slot12 = slot4.calledOnce and (tonumber(slot6.refill) or 2) or tonumber(slot6.summons) or #callOfTheDead.roster(slot1)

		for slot12 = 1, math.min(slot12, #slot5) do
			slot8[slot12] = slot5[slot12]
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot4.cdT = require("src.game.combat").chain_casting.reset(slot4)

		callOfTheDead.begin(slot0, slot1, slot8)
		lanceExtensionRetractHelper1(slot1, slot2)
	end
	callOfTheDead.updateCast = callOfTheDeadUpdateCast
	local function callOfTheDeadBeginBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if callOfTheDead.matches(slot5) then
				callOfTheDead.updateCast(slot0, slot5, 0)

				if slot5.skill.state == "active" then
					slot5._posLerp = nil
				end
			end
		end
	end
	callOfTheDead.beginBattle = callOfTheDeadBeginBattle
	local function callOfTheDeadFrameDuration(slot0, slot1, slot2)
		local slot3
		slot3 = slot0.skill

		if not slot3 or not slot3.deadCall or not slot0.anim or slot0.anim.name ~= "attack2" then
			return slot1, slot2
		end

		return slot3.animationSpeed or tonumber(callOfTheDead.runtime(slot0).animationSpeed) or 0.12, 1
	end
	callOfTheDead.frameDuration = callOfTheDeadFrameDuration
	local function callOfTheDeadRatios(slot0)
		local slot1, slot2, slot3
		slot1 = require("src.game.promotion_stats").getSubclassBaseStats({
			id = slot0.subclass or slot0.subclassKey,
			name = slot0.subclassName or slot0.subclass,
			sym = slot0.sym
		})
		slot2 = slot1 and tonumber(slot1.hp)
		slot3 = slot1 and tonumber(slot1.atk)

		return slot2 and slot2 > 0 and math.max(1, (tonumber(slot0.maxhp) or slot2) / slot2) or 1, slot3 and slot3 > 0 and math.max(1, (tonumber(slot0.dmg) or slot3) / slot3) or 1
	end
	callOfTheDead.ratios = callOfTheDeadRatios
	local function callOfTheDeadPlace(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7
		slot3 = (slot1._attackFacing or slot1.facing or 1) < 0 and -1 or 1
		slot4 = (slot1.x or 0) + slot3 * slot2.dx
		slot5 = (slot1.y or 0) + slot2.dy
		slot6 = tonumber(slot0.groundTopY)
		slot7 = tonumber(slot0.groundBotY)

		if slot6 and slot7 and slot6 < slot7 then
			slot5 = math.max(slot6 + 4, math.min(slot7 - 4, slot5))
		end

		return slot4, slot5, slot3
	end
	callOfTheDead.place = callOfTheDeadPlace
	local function callOfTheDeadSpawn(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot8, slot9, slot10
		slot4, slot5, slot8.facing = callOfTheDead.place(slot0, slot1, slot2)
		slot8 = slot3(slot2.sym, slot4, slot5, true)
		slot0._allySpawnIndex = slot0._allySpawnIndex
		slot8.deadSlot = slot2.key
		slot8.master = slot1
		slot8.isSummon = true
		slot8.life = math.huge
		slot8.spawnVFX = nil
		slot8.skill = nil
		slot8.imprints = {}
		slot8.randomOption = nil
		slot8.randomOptions = nil
		slot9, slot10 = callOfTheDead.ratios(slot1)
		slot8.maxhp = math.max(1, math.floor((tonumber(slot8.maxhp or slot8.hp) or 1) * slot9 + 0.5))
		slot8.hp = slot8.maxhp
		slot8.dmg = math.max(1, math.floor((tonumber(slot8.dmg) or 1) * slot10 + 0.5))
		slot8._baseDmg = slot8.dmg
		slot8._baseMaxHP = slot8.maxhp
		slot8.power, slot8._powerRaw, slot8._powerMeta = require("src.game.power").power(slot8.maxhp, slot8.dmg, 1 / (slot8.atkPeriod or 1))
		slot8._deadRising = {
			p = 0,
			x = slot4,
			y = slot5
		}
		slot8._suppressAttack = true
		slot8._casting = true
		slot8._forceAnimT = 1
		slot8._forceAnim = "spawn"
		slot8.anim = {
			t = 0,
			frame = 1,
			name = "spawn"
		}

		require("src.game.awakening").summon(slot0, slot1, slot8)

		slot0.allies[#slot0.allies + 1] = slot8
		callOfTheDead.slots(slot1)[slot2.key] = slot8

		return slot8
	end
	callOfTheDead.spawn = callOfTheDeadSpawn
	local function callOfTheDeadOnAnimation(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7
		slot4 = slot1.skill
		slot5 = slot4 and slot4.deadCall

		if not slot5 then
			return
		end

		if not callOfTheDeadOnAnimationHelper1(slot1) or not slot1.anim or slot1.anim.name ~= "attack2" then
			callOfTheDead.finish(slot1)

			return
		end

		slot6 = callOfTheDead.runtime(slot1)

		if not slot5.released and (slot1.anim.frame or 1) >= (tonumber(slot6.releaseFrame) or 5) then
			slot5.released = true

			callOfTheDead.release(slot0, slot1, slot5.fx, slot5.fill, slot3)
		end

		slot7 = slot2 and slot2.animations and slot2.animations.attack2

		if slot1.anim.frame > (slot7 and slot7.frames or 6) then
			callOfTheDead.finish(slot1)
		end
	end
	callOfTheDead.onAnimation = callOfTheDeadOnAnimation
	local function callOfTheDeadRelease(slot0, slot1, slot2, slot3, slot4)
		local slot8, slot9, slot10, slot11, slot12
		slot2.releaseAt = slot2.t or 0

		for slot8, slot9 in ipairs(slot3) do
			slot10 = callOfTheDead.spawn(slot0, slot1, slot9, slot4)
			slot11 = slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot10)
			slot12 = slot11 and slot11.animations and slot11.animations.spawn
			slot2.risers[#slot2.risers + 1] = {
				unit = slot10,
				slot = slot9.key,
				index = slot8,
				at = slot2.releaseAt + (slot8 - 1) * callOfTheDead.STAGGER,
				x = slot10.x,
				y = slot10.y,
				frames = slot12 and slot12.frames or 8,
				speed = slot12 and slot12.speed or 0.1
			}
		end

		return slot2
	end
	callOfTheDead.release = callOfTheDeadRelease
	local function callOfTheDeadShadow(slot0)
		local slot1, slot2
		slot1 = math.max(0, math.min(1, tonumber(slot0 and slot0._deadRising and slot0._deadRising.p) or 1))
		slot2 = slot1 * slot1 * (3 - 2 * slot1)

		return 0.25 + 0.75 * slot2, slot2
	end
	callOfTheDead.shadow = callOfTheDeadShadow
	local function callOfTheDeadTrack(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12
		if slot1.finished then
			return
		end

		slot2 = slot1.t or 0
		slot3 = false
		slot4 = ipairs
		slot6 = slot1.risers or {}

		for slot7, slot8 in slot4(slot6) do
			slot9 = slot8.unit

			if not slot8.stoodAt then
				if not shadowHarvestOnKillHelper1(slot9) then
					slot8.stoodAt = slot2
				else
					slot3 = true
					slot10 = slot2 - slot8.at
					slot11 = slot8.frames * slot8.speed
					slot9._kb = nil
					slot9.y = slot8.y
					slot9.x = slot8.x
					slot9._suppressAttack = true
					slot9._casting = true
					slot9._forceAnimT = 1
					slot9._forceAnim = "spawn"
					slot9._pendingSummonHit = nil
					slot9.pendingTarget = nil
					slot9.shotPending = false
					slot9.anim = slot9.anim or {}

					if slot9._deadRising then
						slot9._deadRising.p = math.max(0, math.min(1, slot10 / slot11))
					end

					if slot10 >= 0 then
						if math.floor(slot10 / slot8.speed) + 1 > slot8.frames then
							slot8.stoodAt = slot2
							slot9._deadRising = nil
							slot9._suppressAttack = false
							slot9._casting = false
							slot9._forceAnimT = 0
							slot9._forceAnim = nil
							slot9.anim.t = 0
							slot9.anim.frame = 1
							slot9.anim.name = "idle"
						else
							slot9.anim.t = slot10 - (slot12 - 1) * slot8.speed
							slot9.anim.frame = slot12
							slot9.anim.name = "spawn"
						end
					else
						slot9.anim.t = 0
						slot9.anim.frame = 1
						slot9.anim.name = "spawn"
					end
				end
			end
		end

		slot4 = slot1.owner

		if not slot1.endAt and (not slot4 or not slot4.skill or not slot4.skill.deadCall or slot4.skill.deadCall.fx ~= slot1) then
			slot1.endAt = slot2
		end

		if not slot3 and slot1.endAt then
			slot5 = slot1.endAt
			slot6 = ipairs
			slot8 = slot1.risers or {}

			for slot9, slot10 in slot6(slot8) do
				slot5 = math.max(slot5, slot10.stoodAt or 0)
			end

			if callOfTheDead.LINGER < slot2 - slot5 then
				slot1.finished = true

				if slot4 and slot4._callOfTheDeadFx == slot1 then
					slot4._callOfTheDeadFx = nil
				end
			end
		end
	end
	callOfTheDead.track = callOfTheDeadTrack
end

do -- summonAttack
	summonAttack = {}
	local summonAttackHitFrames = { ["Undead Swordman"] = 3, ["\235\167\157\236\158\144 \234\178\128\235\179\145"] = 3, ["Undead Butcher"] = 4, ["\235\167\157\236\158\144 \235\143\132\236\130\180\236\158\144 (Undead Butcher)"] = 4, ["Undead Abomination"] = 4, ["\236\150\184\235\141\176\235\147\156 \237\157\137\235\172\188"] = 4, ["\235\182\128\237\140\168\236\158\144 (Rotter)"] = 2, ["\236\150\184\235\141\176\235\147\156 \234\177\176\237\149\156"] = 4, ["\235\167\157\236\158\144 (Undead)"] = 2, ["\235\182\128\237\140\168\236\158\144"] = 2, ["\236\150\184\235\141\176\235\147\156 \234\177\176\237\149\156 (Undead Brute)"] = 4, ["\235\167\157\236\158\144"] = 2, ["\235\167\157\236\158\144 \235\143\132\236\130\180\236\158\144"] = 4, Rotter = 2, ["Undead Brute"] = 4, Undead = 2, ["\235\167\157\236\158\144 \234\178\128\235\179\145 (Undead Swordman)"] = 3, ["\236\150\184\235\141\176\235\147\156 \237\157\137\235\172\188 (Undead Abomination)"] = 4 }
	local function summonAttackHitFrame(slot0)
		local slot4, slot5, slot6
		if not slot0 then
			return
		end

		for slot4, slot5 in ipairs({
			"sym",
			"skin",
			"subclass",
			"subclassName",
			"subclassKey"
		}) do
			if summonAttackHitFrames[slot0[slot5]] then
				return slot6
			end
		end
	end
	summonAttack.hitFrame = summonAttackHitFrame
	local function summonAttackHoldAttackFrame(slot0)
		local slot1
		if summonAttack.hitFrame(slot0) and slot0._pendingSummonHit and slot0.anim and slot0.anim.name == "attack" and slot1 < slot0.anim.frame then
			slot0.anim.t = 0
			slot0.anim.frame = slot1
		end
	end
	summonAttack.holdAttackFrame = summonAttackHoldAttackFrame
	local function summonAttackOnAnimation(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6
		slot4 = slot1 and slot1._pendingSummonHit

		if not slot4 then
			return
		end

		if not slot1.alive or slot1.dying or not slot1.anim or slot1.anim.name ~= "attack" then
			slot1._pendingSummonHit = nil

			return
		end

		slot5 = summonAttack.hitFrame(slot1)

		if not slot5 or slot5 > (slot1.anim.frame or 1) then
			return
		end

		slot1._pendingSummonHit = nil

		slot6 = slot4.target

		if slot6 and slot2(slot6, slot1, slot0) and require("src.game.awakening").basicContact(slot0, slot1, slot6) then
			slot3(slot6, slot4.dmg or slot1.dmg or 5, slot1, nil, {
				battleSkillDamage = slot4.skillDamage == true,
				awakeningAction = slot4.awakeningAction,
				crossfireAttack = slot4.crossfireAttack,
				basicAttack = slot4.basicAttack == true
			})
		end
	end
	summonAttack.onAnimation = summonAttackOnAnimation
end

do -- corpseSlam
	corpseSlam = { GAP = 12, CLOSE = 0.6, HOP = 7, HIT = 4, SPLASH_MAX = 2, SPLASH = 35, SPLASH_MUL = 0.6, MUL = 1.5, CD = 6, STYLE = "grave_wave", LIFE = 1, WAVE = 0.4, FIST = 9 }
	corpseSlam.STEPS = { 0.14, 0.14, 0.12, 0.1, 0.08, 0.08, 0.08, 0.08 }
	corpseSlam.FRAMES = #corpseSlam.STEPS
	corpseSlam.TOTAL = 0
	corpseSlam.AIR = 0
	for i, step in ipairs(corpseSlam.STEPS) do
		if i < corpseSlam.HIT then
			corpseSlam.AIR = corpseSlam.AIR + step
		end
		corpseSlam.TOTAL = corpseSlam.TOTAL + step
	end
	local corpseSlamMatchFrames = { ["Undead Abomination"] = true, ["\236\150\184\235\141\176\235\147\156 \237\157\137\235\172\188"] = true, ["\236\150\184\235\141\176\235\147\156 \237\157\137\235\172\188 (Undead Abomination)"] = true }
	local function corpseSlamMatches(slot0)
		local slot4, slot5
		if not slot0 then
			return false
		end

		for slot4, slot5 in ipairs({
			"sym",
			"skin",
			"subclass",
			"subclassName",
			"subclassKey"
		}) do
			if corpseSlamMatchFrames[slot0[slot5]] then
				return true
			end
		end

		return false
	end
	corpseSlam.matches = corpseSlamMatches
	local function spellEchoFactorHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0 and not slot0._venomMawSwallowed
	end
	local function corpseSlamRollHelper1(slot0)
		return spellEchoFactorHelper1(slot0) and (slot0.stunT or 0) <= 0 and (slot0.fearT or 0) <= 0
	end
	local function rupturingDescentAdvanceHelper1(slot0)
		return math.max(1, require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32)
	end
	local function corpseSlamRipplesHelper1(slot0)
		return math.max(0, math.min(1, slot0))
	end
	local function corpseSlamRipplesHelper2(slot0)
		slot0 = corpseSlamRipplesHelper1(slot0)

		return slot0 * slot0 * (3 - 2 * slot0)
	end
	local function corpseSlamFrameAt(slot0)
		local slot1, slot5, slot6
		slot1 = 0

		for slot5, slot6 in ipairs(corpseSlam.STEPS) do
			if slot0 < slot1 + slot6 or slot5 == corpseSlam.FRAMES then
				return slot5, math.max(0, slot0 - slot1)
			end

			slot1 = slot1 + slot6
		end
	end
	corpseSlam.frameAt = corpseSlamFrameAt
	local function corpseSlamRipples(slot0, slot1)
		local slot2
		slot2 = corpseSlamRipplesHelper1(slot0 / corpseSlam.WAVE)

		return 2 + (slot1 - 2) * (1 - (1 - slot2)^2), math.max(1, math.floor(4 - 2 * slot2 + 0.5)), 4.5 - 2 * slot2, corpseSlamRipplesHelper2(slot0 / 0.08) * (1 - corpseSlamRipplesHelper2((slot2 - 0.45) / 0.55))
	end
	corpseSlam.ripples = corpseSlamRipples
	local function corpseSlamCrest(slot0, slot1, slot2)
		return math.floor((1 - (slot0 / (slot1 + 1))^2) * slot2 + 0.5)
	end
	corpseSlam.crest = corpseSlamCrest
	local function corpseSlamTouches(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9
		slot6 = require("src.game.projectiles")
		slot7 = slot6.spellblade_vortex.targetCover(slot0, slot1)

		if slot7 then
			return slot6.hollow_arrow.coverOverlaps(slot7, slot2, slot3, slot4, slot5)
		end

		slot8 = slot1.x or 0
		slot9 = slot1.y or 0

		return slot4 > slot8 - 12 and slot2 < slot8 + 12 and slot5 > slot9 - 16 and slot3 < slot9 + 30
	end
	corpseSlam.touches = corpseSlamTouches
	local function corpseSlamEntry(slot0, slot1)
		local slot2
		slot2 = slot1._corpseSlamFx

		if slot2 and not slot2.finished then
			return slot2
		end

		slot2 = {
			kind = "corpse_slam",
			readyAt = 0,
			t = 0,
			owner = slot1,
			dur = math.huge,
			style = corpseSlam.STYLE,
			pixel = rupturingDescentAdvanceHelper1(slot0),
			hits = {}
		}
		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot2
		slot1._corpseSlamFx = slot2

		return slot2
	end
	corpseSlam.entry = corpseSlamEntry
	local function corpseSlamReady(slot0, slot1)
		local slot2
		if not corpseSlam.matches(slot1) then
			return false
		end

		return not slot1._corpseSlamFx or slot2.finished or not slot2.state and (slot2.t or 0) >= (slot2.readyAt or 0)
	end
	corpseSlam.ready = corpseSlamReady
	local function corpseSlamRoll(slot0, slot1, slot2)
		local slot3, slot4, slot5
		if not slot2 or not slot2.basicAttack or slot2.skillDamage or not corpseSlam.ready(slot0, slot1) or not corpseSlamRollHelper1(slot1) then
			return false
		end

		if not spellEchoFactorHelper1(slot2.target) then
			return false
		end

		slot4 = corpseSlam.entry(slot0, slot1)
		slot1._pendingSummonHit = nil
		slot4.waveDone = nil
		slot4.impactAt = nil
		slot4.readyAt = slot4.t + corpseSlam.CD
		slot4.startAt = slot4.t
		slot4.state = "hop"
		slot4.splashCount = 0
		slot4.struck = {}
		slot4.hits = {}
		slot4.dmg = tonumber(slot2.dmg) or slot1.dmg or 5
		slot4.target = slot3
		slot4.pixel = rupturingDescentAdvanceHelper1(slot0)
		slot5 = (slot3.x or 0) - (slot1.x or 0)
		slot4.face = slot5 >= 0 and 1 or -1
		slot4.sy = slot1.y or 0
		slot4.sx = slot1.x or 0
		slot4.ly = slot4.sy + ((slot3.y or 0) - (slot1.y or 0)) * corpseSlam.CLOSE
		slot4.lx = slot4.sx + slot5 * corpseSlam.CLOSE

		if math.abs((slot3.x or 0) - slot4.lx) < corpseSlam.GAP then
			slot4.lx = (slot3.x or 0) - slot4.face * corpseSlam.GAP
		end

		slot1.facing = slot4.face
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = 0.2
		slot1._forceAnim = "attack2"
		slot1.anim = slot1.anim or {}
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = "attack2"
		slot1.anim._desynced = true
		slot1._meleeLoop = false
		slot1.pendingTarget = nil
		slot1.shotPending = false

		return true
	end
	corpseSlam.roll = corpseSlamRoll
	local function corpseSlamStop(slot0, slot1)
		slot1.state = nil
		slot0._jumpYOffset = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil

		if slot0.anim and slot0.anim.name == "attack2" then
			slot0.anim.t = 0
			slot0.anim.frame = 1
			slot0.anim.name = "idle"
		end
	end
	corpseSlam.stop = corpseSlamStop
	local function corpseSlamImpact(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13
		slot3 = slot1.owner
		slot1.impactAt = slot1.t
		slot3._jumpYOffset = nil
		slot3.y = slot1.ly
		slot3.x = slot1.lx
		slot4 = slot3.x
		slot5 = (slot3.y or 0) + 15 * slot1.pixel

		if slot0.entityGroundPoint then
			slot4, slot5 = slot0:entityGroundPoint(slot3)
		end

		slot1.iy = slot5
		slot1.ix = slot4 + slot1.face * corpseSlam.FIST * slot1.pixel

		if not spellEchoFactorHelper1(slot1.target) or slot2 and not slot2(slot1.target, slot3, slot0) then
			slot6, slot7 = nil
			slot8 = ipairs
			slot10 = slot0.enemies or {}

			for slot11, slot12 in slot8(slot10) do
				if spellEchoFactorHelper1(slot12) and (not slot2 or slot2(slot12, slot3, slot0)) then
					slot13 = ((slot12.x or 0) - slot1.ix)^2 + ((slot12.y or 0) - slot1.iy)^2

					if not slot7 or slot13 < slot7 then
						slot7 = slot13
						slot6 = slot12
					end
				end
			end

			slot1.target = slot6
		end
	end
	corpseSlam.impact = corpseSlamImpact
	local function corpseSlamWave(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot15, slot16, slot17, slot18, slot19, slot20, slot21, slot23, slot24, slot25
		slot4 = slot1.owner

		if corpseSlam.WAVE < (slot1.t or 0) - slot1.impactAt or not spellEchoFactorHelper1(slot4) then
			slot1.waveDone = true

			return
		end

		slot7, slot8, slot9 = corpseSlam.ripples(slot5, corpseSlam.SPLASH / (slot1.pixel or 2))
		slot10 = corpseSlam.crest(0, slot8, slot9) + 1
		slot11 = {}

		for slot15 = -1, 1, 2 do
			slot16 = math.floor(slot15 * slot7 + 0.5)
			slot17 = slot1.ix + (slot16 - slot8 - 0.5) * slot6
			slot18 = slot1.ix + (slot16 + slot8 + 0.5) * slot6
			slot19 = slot1.iy + (-slot10 - 0.5) * slot6
			slot20 = slot1.iy + 0.5 * slot6
			slot21 = ipairs
			slot23 = slot0.enemies or {}

			for slot24, slot25 in slot21(slot23) do
				if not slot1.struck[slot25] and not slot11[slot25] and spellEchoFactorHelper1(slot25) and (not slot2 or slot2(slot25, slot4, slot0)) and corpseSlam.touches(slot0, slot25, slot17, slot19, slot18, slot20) then
					slot11[slot25] = true
					slot11[#slot11 + 1] = {
						e = slot25,
						d2 = ((slot25.x or 0) - slot1.ix)^2 + ((slot25.y or 0) - slot1.iy)^2
					}
				end
			end
		end

		slot15 = function(slot0, slot1)
			return slot0.d2 < slot1.d2
		end

		table.sort(slot11, slot15)

		for slot15, slot16 in ipairs(slot11) do
			if slot16.e == slot1.target or slot1.splashCount < corpseSlam.SPLASH_MAX then
				slot1.struck[slot17] = true

				if not slot18 then
					slot1.splashCount = slot1.splashCount + 1
				end

				slot1.hits[#slot1.hits + 1] = {
					target = slot17,
					at = slot1.t,
					main = slot18
				}

				slot3(slot17, slot1.dmg * (slot18 and corpseSlam.MUL or corpseSlam.SPLASH_MUL), slot4, nil, {
					corpseSlam = true,
					basicAttack = false
				})
			end
		end
	end
	corpseSlam.wave = corpseSlamWave
	local function corpseSlamTrack(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot8, slot9
		slot4 = slot1.owner

		if slot1.finished then
			return
		end

		if slot1.impactAt and not slot1.waveDone then
			corpseSlam.wave(slot0, slot1, slot2, slot3)
		end

		if not spellEchoFactorHelper1(slot4) then
			if slot1.state then
				corpseSlam.stop(slot4, slot1)
			end

			if not slot1.impactAt or corpseSlam.LIFE < (slot1.t or 0) - slot1.impactAt then
				slot1.finished = true
			end

			return
		end

		if slot1.state ~= "hop" then
			return
		end

		if not corpseSlamRollHelper1(slot4) then
			corpseSlam.stop(slot4, slot1)

			return
		end

		slot4.anim.frame, slot4.anim.t = corpseSlam.frameAt((slot1.t or 0) - (slot1.startAt or 0))
		slot4.anim = slot4.anim or {}
		slot4.anim.name = "attack2"
		slot4._suppressAttack = true
		slot4._casting = true
		slot4._forceAnimT = 0.2
		slot4._forceAnim = "attack2"
		slot4.facing = slot1.face
		slot4._kb = nil

		if slot5 >= corpseSlam.AIR then
			if not slot1.impactAt then
				corpseSlam.impact(slot0, slot1, slot2)
				corpseSlam.wave(slot0, slot1, slot2, slot3)
			end

			slot4.y = slot1.ly
			slot4.x = slot1.lx

			if corpseSlam.TOTAL <= slot5 then
				corpseSlam.stop(slot4, slot1)
			end
		else
			slot8 = slot5 / corpseSlam.AIR
			slot9 = slot8 * slot8 * (3 - 2 * slot8)
			slot4.y = slot1.sy + (slot1.ly - slot1.sy) * slot9
			slot4.x = slot1.sx + (slot1.lx - slot1.sx) * slot9
			slot4._jumpYOffset = corpseSlam.HOP * slot1.pixel * math.sin(slot8^0.8 * math.pi)
		end
	end
	corpseSlam.track = corpseSlamTrack
end

do -- warriorAttack
	warriorAttack = {}
	local warriorAttackHitFrames = { ["\237\140\172\237\133\128"] = 4, ["\235\176\177\234\184\176\236\130\172 (White Knight)"] = 3, ["White Knight"] = 3, ["\235\176\177\234\184\176\236\130\172"] = 3, ["\235\147\128\235\157\188\237\149\156 (Dullahan)"] = 4, Dullahan = 4, ["\235\147\128\235\157\188\237\149\156"] = 4, ["\236\138\172\235\160\136\236\157\180\236\150\180 (Slayer)"] = 4, Slayer = 4, ["\236\138\172\235\160\136\236\157\180\236\150\180"] = 4, Phantom = 4, ["\237\140\172\237\133\128 (Phantom)"] = 4, ["\236\132\177\235\176\176\234\184\176\236\130\172"] = 3, ["Grail Knight"] = 3, ["\236\132\177\235\176\176\234\184\176\236\130\172 (Grail Knight)"] = 3 }
	local function warriorAttackHitFrame(slot0)
		if slot0 and slot0.sym == "W" then
			return warriorAttackHitFrames[slot0.subclass] or warriorAttackHitFrames[slot0.subclassName] or warriorAttackHitFrames[slot0.subclassKey]
		end
	end
	warriorAttack.hitFrame = warriorAttackHitFrame
	local function warriorAttackHoldAttackFrame(slot0)
		local slot1, slot2
		slot1 = slot0 and slot0._pendingWarriorHit

		if warriorAttack.hitFrame(slot0) and slot1 and slot1.basicAttack == true and not slot1.skillDamage and slot0.anim and slot0.anim.name == "attack" and slot2 < slot0.anim.frame then
			slot0.anim.t = 0
			slot0.anim.frame = slot2
		end
	end
	warriorAttack.holdAttackFrame = warriorAttackHoldAttackFrame
end

do -- duelistAttack
	duelistAttack = {}
	local duelistAttackHitFrames = { ["\235\166\172\237\141\188"] = 4, ["\235\160\136\235\178\132\235\132\140\237\138\184 (Revenant)"] = 5, Revenant = 5, ["\235\160\136\235\178\132\235\132\140\237\138\184"] = 5, ["\237\131\128\236\157\180\237\131\132 (Titan)"] = 5, Titan = 5, ["\235\166\172\237\141\188 (Reaper)"] = 4, ["\236\134\140\236\154\184\235\166\172\237\141\188"] = 4, ["Soul Reaper"] = 4, ["\236\134\140\236\154\184\235\166\172\237\141\188 (Soul Reaper)"] = 4, ["\237\131\128\236\157\180\237\131\132"] = 5, CrownRevenant = 5, ["\236\138\164\237\142\153\237\132\176 (Specter)"] = 5, Specter = 5, ["\236\138\164\237\142\153\237\132\176"] = 5, LegendarySpecter = 5, ["\236\133\176\236\157\180\235\147\156 (Shade)"] = 4, Shade = 4, ["\236\133\176\236\157\180\235\147\156"] = 4, ["\237\140\140\235\169\184\236\157\152 \236\178\156\236\130\172 (Angel of Ruin)"] = 3, ["Angel of Ruin"] = 3, ["\237\140\140\235\169\184\236\157\152 \236\178\156\236\130\172"] = 3, ["\237\131\128\235\157\189\236\178\156\236\130\172 (Fallen Angel)"] = 3, ["Fallen Angel"] = 3, ["\237\131\128\235\157\189\236\178\156\236\130\172"] = 3, ["\235\143\132\235\175\184\235\139\136\236\152\168 (Dominion)"] = 3, Dominion = 3, ["\235\143\132\235\175\184\235\139\136\236\152\168"] = 3, ["\235\140\128\236\178\156\236\130\172 (Archangel)"] = 3, Archangel = 3, ["\235\140\128\236\178\156\236\130\172"] = 3, ["\236\178\156\236\130\172 (Angel)"] = 3, Angel = 3, ["\236\178\156\236\130\172"] = 3, Reaper = 4 }
	local duelistAttackReaperKinds = { ["\235\166\172\237\141\188"] = true, ["\236\134\140\236\154\184\235\166\172\237\141\188 (Soul Reaper)"] = true, ["Soul Reaper"] = true, ["\236\134\140\236\154\184\235\166\172\237\141\188"] = true, ["\235\166\172\237\141\188 (Reaper)"] = true, Reaper = true }
	local function duelistAttackIsAlternating(slot0)
		return slot0 ~= nil and slot0.sym == "D" and (duelistAttackReaperKinds[slot0.subclass] or duelistAttackReaperKinds[slot0.subclassName] or duelistAttackReaperKinds[slot0.subclassKey]) == true
	end
	duelistAttack.isAlternating = duelistAttackIsAlternating
	local function duelistAttackIsBasicAttackAnimation(slot0)
		local slot1
		slot1 = slot0 and slot0._pendingDuelistHit

		return slot1 ~= nil and slot1.basicAttack == true and not slot1.skillDamage and slot0.anim ~= nil and (slot0.anim.name == "attack" or duelistAttack.isAlternating(slot0) and slot0.anim.name == "attack2")
	end
	duelistAttack.isBasicAttackAnimation = duelistAttackIsBasicAttackAnimation
	local function duelistAttackChooseBasicAnimation(slot0, slot1)
		local slot2, slot3
		slot2 = slot0 and slot0._pendingDuelistHit

		if not duelistAttack.isAlternating(slot0) or not slot2 or slot2.basicAttack ~= true or slot2.skillDamage then
			return slot1
		end

		slot3 = slot0._lastReaperBasicAnimation == "attack" and "attack2" or "attack"
		slot0._lastReaperBasicAnimation = slot3
		slot2.anim = slot3

		return slot3
	end
	duelistAttack.chooseBasicAnimation = duelistAttackChooseBasicAnimation
	local function duelistAttackHitFrame(slot0)
		if slot0 and slot0.sym == "D" then
			return duelistAttackHitFrames[slot0.subclass] or duelistAttackHitFrames[slot0.subclassName] or duelistAttackHitFrames[slot0.subclassKey]
		end
	end
	duelistAttack.hitFrame = duelistAttackHitFrame
	local function duelistAttackHoldAttackFrame(slot0)
		local slot1
		if duelistAttack.hitFrame(slot0) and duelistAttack.isBasicAttackAnimation(slot0) and slot1 < slot0.anim.frame then
			slot0.anim.t = 0
			slot0.anim.frame = slot1
		end
	end
	duelistAttack.holdAttackFrame = duelistAttackHoldAttackFrame
end

do -- cavalryAttack
	cavalryAttack = {}
	local cavalryAttackRangedKinds = { ["\236\155\148\234\180\145\236\130\172\236\160\156"] = true, ["\236\180\136\236\138\185\235\139\172 \236\151\172\236\153\149 (Crescent Queen)"] = true, ["Crescent Queen"] = true, ["\236\180\136\236\138\185\235\139\172 \236\151\172\236\153\149"] = true, ["\236\155\148\234\180\145\236\130\172\236\160\156 (Moon Priestess)"] = true, ["Moon Priestess"] = true }
	local function cavalryAttackIsRanged(slot0)
		return slot0 ~= nil and slot0.sym == "H" and (cavalryAttackRangedKinds[slot0.subclass] or cavalryAttackRangedKinds[slot0.subclassName] or cavalryAttackRangedKinds[slot0.subclassKey]) == true
	end
	cavalryAttack.isRanged = cavalryAttackIsRanged
	local function cavalryAttackConfigureRanged(slot0)
		if cavalryAttack.isRanged(slot0) then
			slot0.role = "archer"
			slot0.subclass = slot0.subclass or slot0.subclassName or slot0.subclassKey
		end
	end
	cavalryAttack.configureRanged = cavalryAttackConfigureRanged
	local cavalryAttackDreadKinds = { ["Dread Cavalry"] = true, ["\236\130\172\235\160\185\234\184\176\235\179\145"] = true, ["\236\130\172\235\160\185\234\184\176\235\179\145 (Dread Cavalry)"] = true }
	local function cavalryAttackIsDreadCharge(slot0)
		return slot0 and slot0.sym == "H" and (tonumber(slot0.rank) or 1) == 1 and (cavalryAttackDreadKinds[slot0.subclass] or cavalryAttackDreadKinds[slot0.subclassName] or cavalryAttackDreadKinds[slot0.subclassKey]) == true
	end
	cavalryAttack.isDreadCharge = cavalryAttackIsDreadCharge
	local function cavalryAttackRecordDreadAdvance(slot0, slot1, slot2, slot3)
		if not cavalryAttack.isDreadCharge(slot0) then
			slot0._dreadMoveT = nil

			return
		end

		if not slot0.alive or slot0.dying or (slot0.hp or 0) <= 0 or (slot1 or 0) <= 0 or (slot0.stunT or 0) > 0 or (slot0.fearT or 0) > 0 or slot0._kb or slot0._marshDriveAir or (slot2 or 0)^2 + (slot3 or 0)^2 <= 1e-10 then
			return
		end

		slot0._dreadMoveT = math.min(2, (slot0._dreadMoveT or 0) + slot1)
	end
	cavalryAttack.recordDreadAdvance = cavalryAttackRecordDreadAdvance
	local function cavalryAttackBeginDreadAdvance(slot0, slot1)
		if cavalryAttack.isDreadCharge(slot0) then
			slot0._dreadAdvance = {
				x = slot0.x,
				y = slot0.y,
				dt = slot1
			}
		end
	end
	cavalryAttack.beginDreadAdvance = cavalryAttackBeginDreadAdvance
	local function cavalryAttackFinishDreadAdvance(slot0)
		local slot1
		slot1 = slot0._dreadAdvance
		slot0._dreadAdvance = nil

		if slot1 then
			cavalryAttack.recordDreadAdvance(slot0, slot1.dt, (slot0.x or 0) - (slot1.x or 0), (slot0.y or 0) - (slot1.y or 0))
		end
	end
	cavalryAttack.finishDreadAdvance = cavalryAttackFinishDreadAdvance
	local function cavalryAttackConsumeDreadCharge(slot0, slot1)
		if not cavalryAttack.isDreadCharge(slot0) then
			slot0._dreadMoveT = nil

			return 1
		end

		if not slot1 then
			return 1
		end

		slot0._dreadMoveT = nil

		return (slot0._dreadMoveT or 0) >= 1.99999999 and 1.8 or 1
	end
	cavalryAttack.consumeDreadCharge = cavalryAttackConsumeDreadCharge
	local cavalryAttackAdvanceSteps = { ["\236\180\136\236\155\144 \234\184\176\235\179\145 (Steppe Cavalry)"] = 2, ["Steppe Cavalry"] = 2, ["\236\180\136\236\155\144 \234\184\176\235\179\145"] = 2, ["\236\188\132\237\131\128\235\161\156\236\154\176\236\138\164 (Centaur)"] = 3, ["\236\188\132\237\131\128\236\154\176\235\161\156\236\138\164 (Centaur)"] = 3, Centaur = 3, ["\236\188\132\237\131\128\235\161\156\236\154\176\236\138\164"] = 3, ["\236\188\132\237\131\128\236\154\176\235\161\156\236\138\164"] = 3 }
	local function cavalryAttackApplyHit(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot16, slot17, slot18
		slot7 = cavalryAttackAdvanceSteps[slot1.subclass] or cavalryAttackAdvanceSteps[slot1.subclassName] or cavalryAttackAdvanceSteps[slot1.subclassKey] or 1
		slot8 = slot3.dmg or slot1.dmg or 5

		if slot7 == 1 or slot3.skillDamage or slot3.basicAttack ~= true then
			slot4(slot2, slot8, slot1, nil, {
				battleSkillDamage = slot3.skillDamage == true,
				basicAttack = slot3.basicAttack == true,
				imprintDamage = slot3.imprintDamage == true
			})

			return
		end

		slot9 = {}
		slot10 = {}
		slot11 = slot1._attackFacing or slot1.facing or 1
		slot12 = (slot1.distance or 55) + 1
		slot13 = function (e, force)
			local dx, dy, d2
			if not e or slot10[e] or not e.alive or e.dying or (e.hp or 0) <= 0 then
				return
			end

			slot10[e] = true

			if slot5 and not slot5(e, slot1, slot0) then
				return
			end

			if _G.__slotStage6RiftTargetAllowed and not _G.__slotStage6RiftTargetAllowed(slot0, slot1, e) then
				return
			end

			dx = (e.x or 0) - (slot1.x or 0)
			dy = (e.y or 0) - (slot1.y or 0)

			if dx * slot11 < 0 and not force then
				return
			end

			d2 = slot6 and slot6(slot1, e) or dx * dx + dy * dy

			if force or d2 <= slot12 * slot12 then
				slot9[#slot9 + 1] = {
					unit = e,
					d2 = d2,
					order = #slot9 + 1
				}
			end
		end

		slot13(slot2, true)
		slot14 = ipairs
		slot16 = slot0.enemies or {}

		for slot17, slot18 in slot14(slot16) do
			slot13(slot18)
		end

		table.sort(slot9, function (a, b)
			if a.unit == slot2 then
				return b.unit == slot2
			end

			if b.unit == slot2 then
				return true
			end

			if a.d2 == b.d2 then
				return a.order < b.order
			end

			return a.d2 < b.d2
		end)

		slot17 = slot7

		for slot17 = 1, math.min(slot17, #slot9) do
			slot4(slot9[slot17].unit, slot8, slot1, nil, {
				areaDamage = true,
				basicAttack = true,
				battleSkillDamage = false,
				imprintDamage = slot3.imprintDamage == true
			})
		end
	end
	cavalryAttack.applyHit = cavalryAttackApplyHit
	local cavalryAttackHitFrames = { Sylvan = true, ["\236\139\164\235\176\152"] = true, ["\236\136\178\236\157\152 \236\139\172\236\158\165 (Wildheart)"] = true, Wildheart = true, ["\236\136\178\236\157\152 \236\139\172\236\158\165"] = true, ["\237\142\152\236\157\180\236\166\136 (Phase)"] = true, Phase = true, ["\237\142\152\236\157\180\236\166\136"] = true, ["\237\129\172\235\161\156\235\133\184\236\155\140\236\187\164 (Chrono Walker)"] = true, ["Chrono Walker"] = true, ["\237\129\172\235\161\156\235\133\184\236\155\140\236\187\164"] = true, ["\236\180\136\236\155\144 \234\184\176\235\179\145"] = true, ["Steppe Cavalry"] = true, ["\237\155\132\236\130\172\235\165\180"] = true, ["\236\188\132\237\131\128\236\154\176\235\161\156\236\138\164"] = true, ["\236\188\132\237\131\128\235\161\156\236\154\176\236\138\164"] = true, Centaur = true, ["\236\188\132\237\131\128\236\154\176\235\161\156\236\138\164 (Centaur)"] = true, ["\236\188\132\237\131\128\235\161\156\236\154\176\236\138\164 (Centaur)"] = true, ["\236\156\153\235\147\156 \237\155\132\236\130\172\235\165\180 (Winged Hussar)"] = true, ["Winged Hussar"] = true, ["\236\156\153\235\147\156 \237\155\132\236\130\172\235\165\180"] = true, ["\237\155\132\236\130\172\235\165\180 (Hussar)"] = true, Hussar = true, ["\236\180\136\236\155\144 \234\184\176\235\179\145 (Steppe Cavalry)"] = true, ["\234\178\189\234\184\176\235\179\145 (Light Cavalry)"] = true, ["Light Cavalry"] = true, ["\234\178\189\234\184\176\235\179\145"] = true, ["\237\153\152\236\136\152\234\184\176\235\179\145 (Beast Cavalry)"] = true, ["Beast Cavalry"] = true, ["\237\153\152\236\136\152\234\184\176\235\179\145"] = true, ["\236\139\164\235\176\152 (Sylvan)"] = true }
	local cavalryAttackNightmareKinds = { Nightmare = true, ["\235\130\152\236\157\180\237\138\184\235\169\148\236\150\180"] = true, ["\236\130\172\235\160\185\234\184\176\235\179\145 (Dread Cavalry)"] = true, ["Dread Cavalry"] = true, ["\236\130\172\235\160\185\234\184\176\235\179\145"] = true, ["\235\130\152\236\157\180\237\138\184\235\169\148\236\150\180 (Nightmare)"] = true }
	local function cavalryAttackHitFrame(slot0)
		local slot1
		if slot0.sym == "H" and (cavalryAttackNightmareKinds[slot0.subclass] or cavalryAttackNightmareKinds[slot0.subclassName] or cavalryAttackNightmareKinds[slot0.subclassKey]) then
			return 5
		end

		slot1 = require("src.game.projectiles").moon_bolt

		if slot1.matches(slot0) then
			return slot1.FRAME
		end

		if cavalryAttackHitFrames[slot0.subclass] or cavalryAttackHitFrames[slot0.subclassName] or cavalryAttackHitFrames[slot0.subclassKey] then
			return 4
		end
	end
	cavalryAttack.hitFrame = cavalryAttackHitFrame
	local function cavalryAttackHoldAttackFrame(slot0)
		local slot1
		slot1 = cavalryAttack.hitFrame(slot0)

		if slot1 and slot0._pendingCavalryHit and slot0.anim and slot0.anim.name == "attack" and slot1 < slot0.anim.frame then
			slot0.anim.t = 0
			slot0.anim.frame = slot1
		end
	end
	cavalryAttack.holdAttackFrame = cavalryAttackHoldAttackFrame
end

do -- victorySignal
	victorySignal = {}
	local function victorySignalSave(slot0)
		local slot1, slot2, slot3
		slot1 = slot0 and slot0.skill

		if not slot1 or slot1.kind ~= "VictorySignal" then
			return
		end

		slot2 = {
			charge = slot1.victoryCharge or 0,
			bossHits = slot1.victoryBossHits or 0,
			awaitEngagement = slot1.victoryAwaitEngagement == true
		}
		slot0._victorySignalReserve = slot2
		slot3 = slot0._victorySignalRoster

		if slot3 then
			slot3._victorySignalReserve = slot2

			if slot3.skill and slot3.skill.kind == "VictorySignal" then
				slot3.skill.victoryCharge = slot2.charge
				slot3.skill.victoryBossHits = slot2.bossHits
				slot3.skill.victoryAwaitEngagement = slot2.awaitEngagement
			end
		end
	end
	victorySignal.save = victorySignalSave
	local function victorySignalRestore(slot0, slot1)
		local slot2
		if not slot0 or not slot0.skill or slot0.skill.kind ~= "VictorySignal" then
			return
		end

		if slot1 then
			slot0._victorySignalRoster = slot1
		end

		if not (slot1 and slot1._victorySignalReserve or slot0._victorySignalReserve) and slot1 and slot1.skill and slot1.skill.kind == "VictorySignal" then
			victorySignal.save(slot1)

			slot2 = slot1._victorySignalReserve
		end

		if slot2 then
			slot0.skill.victoryCharge = slot2.charge
			slot0.skill.victoryBossHits = slot2.bossHits
			slot0.skill.victoryAwaitEngagement = slot2.awaitEngagement
		end
	end
	victorySignal.restore = victorySignalRestore
	local function victorySignalClearBuff(slot0)
		slot0._victorySignalBuffs = nil
		slot0._victorySignalSPD = nil
		slot0._victorySignalASPD = nil
		slot0._victorySignalT = nil
		slot0._victorySignalFlash = nil
		slot0._victorySignalFX = nil
		slot0._victorySignalTrace = nil
	end
	victorySignal.clearBuff = victorySignalClearBuff
	local function victorySignalOnDeath(slot0)
		if slot0.skill and slot0.skill.kind == "VictorySignal" then
			if slot0.skill.victoryCast then
				victorySignal.finish(slot0)
			end

			slot0.skill.victoryBossHits = 0
			slot0.skill.victoryCharge = 0
			slot0.skill.victoryAwaitEngagement = nil
			slot0.skill.victoryForced = nil

			victorySignal.save(slot0)
		end

		victorySignal.clearBuff(slot0)
	end
	victorySignal.onDeath = victorySignalOnDeath
	local function victorySignalBeginBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			victorySignal.clearBuff(slot5)
			victorySignal.restore(slot5, slot0.rosterUnits and slot0.rosterUnits[slot5.rosterIndex])
		end
	end
	victorySignal.beginBattle = victorySignalBeginBattle
	local function victorySignalEndBattle(slot0)
		local slot1, slot3, slot4, slot5, slot6
		slot1 = ipairs
		slot3 = slot0.rosterUnits or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.allyRef then
				if slot6.alive == false or slot6.dying or (slot6.hp or 0) <= 0 then
					victorySignal.onDeath(slot6)
				elseif slot6.skill and slot6.skill.kind == "VictorySignal" then
					if slot6.skill.victoryCast then
						victorySignal.finish(slot6)
					end

					slot6.skill.victoryAwaitEngagement = require("src.game.awakening").param(slot6, "H18", "charge_threshold", 4) <= (slot6.skill.victoryCharge or 0)

					victorySignal.save(slot6)
				end

				victorySignal.clearBuff(slot6)
			end

			victorySignal.clearBuff(slot5)
		end

		slot1 = ipairs
		slot3 = slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			victorySignal.clearBuff(slot5)
		end
	end
	victorySignal.endBattle = victorySignalEndBattle
	local function victorySignalActivateHelper2(slot0)
		local slot1, slot2, slot3, slot4, slot6, slot7, slot8
		slot1 = 0
		slot2 = 0
		slot3 = 0
		slot4 = pairs
		slot6 = slot0._victorySignalBuffs or {}

		for slot7, slot8 in slot4(slot6) do
			slot2 = slot2 + slot8.spd
			slot1 = slot1 + slot8.aspd
			slot3 = math.max(slot3, slot8.t)
		end

		if slot3 <= 0 then
			victorySignal.clearBuff(slot0)
		else
			slot0._victorySignalT = slot3
			slot0._victorySignalSPD = slot2
			slot0._victorySignalASPD = slot1
		end
	end
	local function victorySignalBarState(slot0)
		local slot1
		slot1 = require("src.game.awakening").param(slot0, "H18", "charge_threshold", 4)

		return true, true, (slot0._victorySignalFlash or 0) > 0 and 1 or math.max(0, math.min(slot1, math.floor(slot0.skill.victoryCharge or 0))) / slot1
	end
	victorySignal.barState = victorySignalBarState
	local function salvationArrowSaverHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function victorySignalFinish(slot0)
		local slot1
		slot1 = slot0.skill
		if slot0.skill.victoryCast and slot1.victoryCast.applied then
			slot1.victoryCharge = math.max(0, (slot1.victoryCharge or 4) - require("src.game.awakening").param(slot0, "H18", "charge_cost", 4))
		end

		slot1.active = false
		slot1.state = nil
		slot1.victoryCast = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil

		victorySignal.save(slot0)
	end
	victorySignal.finish = victorySignalFinish
	local function victorySignalUpdateCast(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13, slot15, slot16, slot17, slot18, slot19, slot20, slot21
		slot4 = slot1.skill

		if not salvationArrowSaverHelper1(slot1) or timedKeg.callBlocked(slot1) then
			if slot4.victoryCast then
				victorySignal.finish(slot1)
			end

			return
		end

		if slot4.victoryCast then
			if not slot1.anim or slot1.anim.name ~= "skill" then
				victorySignal.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = "skill"

			return
		end

		if require("src.game.awakening").param(slot1, "H18", "charge_threshold", 4) < (slot4.victoryCharge or 0) then
			slot4.victoryCharge = slot5
		end

		if slot5 > (slot4.victoryCharge or 0) or not slot1.anim then
			return
		end

		if not slot4.victoryForced then
			slot6 = false
			slot7 = false
			slot8 = ipairs
			slot10 = slot0.enemies or {}

			for slot11, slot12 in slot8(slot10) do
				if salvationArrowSaverHelper1(slot12) then
					slot6 = true

					if slot4.victoryAwaitEngagement then
						slot13 = ipairs
						slot15 = slot0.allies or {}

						for slot16, slot17 in slot13(slot15) do
							if salvationArrowSaverHelper1(slot17) and slot17.x and slot12.x then
								slot18 = slot17.x - slot12.x
								slot19 = (slot17.y or 0) - (slot12.y or 0)
								slot20 = math.max(slot17.distance or 0, slot12.distance or 0)
								slot21 = slot3 and slot3(slot17, slot12) or slot18 * slot18 + slot19 * slot19

								if (not _G.__slotStage6RiftTargetAllowed or _G.__slotStage6RiftTargetAllowed(slot0, slot17, slot12)) and slot21 <= slot20 * slot20 then
									slot7 = true

									break
								end
							end
						end
					end
				end
			end

			if not slot6 then
				slot4.victoryAwaitEngagement = true

				victorySignal.save(slot1)

				return
			end

			if slot4.victoryAwaitEngagement and not slot7 then
				return
			end
		end

		slot4.victoryAwaitEngagement = nil
		slot4.victoryForced = nil
		slot4.victoryCast = {
			applied = false
		}

		require("src.game.combat").chain_casting.begin(slot1)

		slot4.active = true
		slot4.state = "active"
		slot4.activeAnim = "skill"
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingCavalryHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = "skill"
		slot1.anim = {
			t = 0,
			frame = 1,
			name = "skill"
		}
	end
	victorySignal.updateCast = victorySignalUpdateCast
	local function victorySignalForceCharge(slot0)
		if slot0.skill.victoryCast then
			victorySignal.finish(slot0)
		end

		slot0.skill.victoryCharge = require("src.game.awakening").param(slot0, "H18", "charge_threshold", 4)
		slot0.skill.victoryBossHits = 0
		slot0.skill.victoryForced = true
		slot0._victorySignalFlash = nil

		victorySignal.save(slot0)
	end
	victorySignal.forceCharge = victorySignalForceCharge
	local function victorySignalFrameDuration(slot0, slot1)
		if slot0.skill and slot0.skill.victoryCast and slot0.anim.name == "skill" then
			return slot0.anim.frame == 3 and 0.4 or 0.2
		end

		return slot1
	end
	victorySignal.frameDuration = victorySignalFrameDuration
	local function victorySignalOffset(slot0, slot1)
		local slot2
		if not slot0.skill or not slot0.skill.victoryCast or not slot0.anim or slot0.anim.name ~= "skill" or slot0.anim.frame ~= 3 then
			return 0
		end

		slot2 = slot0.anim.t or 0

		return math.sin(slot2 * 85) * 0.7 * (slot1 or 1) * math.max(0, 1 - slot2 / 0.4)
	end
	victorySignal.offset = victorySignalOffset
	local function victorySignalOnAnimation(slot0, slot1, slot2)
		local slot3, slot4
		slot3 = slot1.skill
		slot4 = slot3 and slot3.victoryCast

		if not slot4 then
			return
		end

		if not salvationArrowSaverHelper1(slot1) or timedKeg.callBlocked(slot1) or slot1.anim.name ~= "skill" then
			victorySignal.finish(slot1)

			return
		end

		if slot1.anim.frame >= 3 and not slot4.applied then
			slot1.anim.t = 0
			slot1.anim.frame = 3
			slot4.applied = true

			victorySignal.activate(slot0, slot1)
		end

		if slot1.anim.frame > (slot2 and slot2.animations and slot2.animations.skill and slot2.animations.skill.frames or 6) then
			victorySignal.finish(slot1)
		end
	end
	victorySignal.onAnimation = victorySignalOnAnimation
	local function victorySignalActivate(slot0, slot1)
		local slot2, slot3, slot5, slot6, slot7, slot8, slot9
		require("src.game.awakening").cleanseSignal(slot0, slot1)

		slot2 = slot1.skill
		slot1._victorySignalFlash = 0.45
		slot3 = ipairs
		slot5 = slot0.allies or {}

		for slot6, slot7 in slot3(slot5) do
			if salvationArrowSaverHelper1(slot7) then
				slot7._victorySignalBuffs = slot7._victorySignalBuffs or {}
				slot7._victorySignalBuffs[slot1] = {
					t = (slot2.dur or 4) + (require("src.game.awakening").isV8Family(slot1, slot0) and 0 or require("src.game.awakening").value(slot1, "H12")),
					aspd = slot2.aspdBonus or 0.15,
					spd = slot2.moveBonus or 0
				}

				victorySignalActivateHelper2(slot7)

				slot7._victorySignalTrace = nil
				slot8 = slot7._victorySignalFX

				if slot7 == slot1 or not slot8 or not slot8.large or slot8.t >= slot8.dur then
					slot9 = slot2._skillDataId == "wings_of_victory"
					slot7._victorySignalFX = {
						t = 0,
						dur = slot9 and 1.45 or 1.25,
						large = slot7 == slot1,
						winged = slot9
					}
				end
			end
		end
	end
	victorySignal.activate = victorySignalActivate
	local function victorySignalOnKill(slot0, slot1, slot2)
		local slot3
		slot3 = slot1 and slot1.skill

		if not salvationArrowSaverHelper1(slot1) or not slot3 or slot3.kind ~= "VictorySignal" or not slot2 or (slot1.rank or 2) < (slot3.minRank or 2) then
			return
		end

		if (slot2.hp or 0) <= 0 and not slot2.dying and not slot2._victorySignalKillCredited then
			slot2._victorySignalKillCredited = true
			slot3.victoryCharge = math.min(require("src.game.awakening").param(slot1, "H18", "charge_threshold", 4), (slot3.victoryCharge or 0) + 1)

			victorySignal.save(slot1)
		end
	end
	victorySignal.onKill = victorySignalOnKill
	local function victorySignalOnDamage(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6
		slot5 = slot1 and slot1.skill

		if not salvationArrowSaverHelper1(slot1) or not slot5 or slot5.kind ~= "VictorySignal" or (slot1.rank or 2) < (slot5.minRank or 2) or not slot2 or not slot3 or slot3 <= 0 then
			return
		end

		if require("src.game.awakening").param(slot1, "H18", "charge_threshold", 4) <= (slot5.victoryCharge or 0) then
			return
		end

		victorySignal.onKill(slot0, slot1, slot2)

		slot6 = require("src.game.awakening").victoryHit(slot0, slot1, slot2, slot4, slot2._victorySignalKillCredited == true)

		if (slot2.isBoss or slot2.isFinalBoss or slot2.finalBoss) and slot4 and slot4.basicAttack == true and not slot4.battleSkillDamage and not slot4.dot and not slot4.imprintDamage and not slot4.additionalHit and not slot4.extraHit and not slot4.secondaryDamage and not slot1._inChainProcess and not slot1._inTransferProcess and not slot1._inAnnihilationProcess then
			slot5.victoryBossHits = (slot5.victoryBossHits or 0) + 1

			if slot5.victoryBossHits >= 6 then
				slot5.victoryBossHits = slot5.victoryBossHits - 6
				slot6 = slot6 + 1
			end
		end

		slot5.victoryCharge = math.min(require("src.game.awakening").param(slot1, "H18", "charge_threshold", 4), (slot5.victoryCharge or 0) + slot6)

		victorySignal.save(slot1)
	end
	victorySignal.onDamage = victorySignalOnDamage
	local function victorySignalUpdate(slot0, slot1)
		local slot2, slot5, slot6
		slot1 = math.max(0, slot1)

		if not salvationArrowSaverHelper1(slot0) then
			victorySignal.onDeath(slot0)

			return
		end

		if slot0._victorySignalFX then
			slot2 = slot0._victorySignalFX
			slot2.t = slot2.t + slot1

			if slot2.dur <= slot2.t or not salvationArrowSaverHelper1(slot0) then
				slot0._victorySignalFX = nil
			end
		end

		if slot0._victorySignalBuffs then
			for slot5, slot6 in pairs(slot0._victorySignalBuffs) do
				slot6.t = slot6.t - slot1

				if slot6.t <= 1e-09 then
					slot0._victorySignalBuffs[slot5] = nil
				end
			end

			victorySignalActivateHelper2(slot0)
		elseif slot0._victorySignalT then
			slot0._victorySignalT = math.max(0, slot0._victorySignalT - slot1)

			if slot0._victorySignalT <= 1e-09 or not salvationArrowSaverHelper1(slot0) then
				slot0._victorySignalSPD = nil
				slot0._victorySignalASPD = nil
				slot0._victorySignalT = nil
				slot0._victorySignalTrace = nil
			end
		end

		if slot0._victorySignalFlash then
			slot0._victorySignalFlash = math.max(0, slot0._victorySignalFlash - slot1)

			if slot0._victorySignalFlash <= 0 then
				slot0._victorySignalFlash = nil
			end
		end
	end
	victorySignal.update = victorySignalUpdate
end

do -- spellbladeVortex
	spellbladeVortex = {}
	local function hollowArrowOnAnimationHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 1) > 0 and not slot0._venomMawSwallowed
	end
	local function ruinTremorOnAnimationHelper1(slot0)
		return hollowArrowOnAnimationHelper1(slot0) and (slot0.stunT or 0) <= 0 and (slot0.fearT or 0) <= 0 and not slot0._caveBasiliskPetrified and not slot0._oathHelmStone and not slot0._cosmicPressure and not slot0._succubusCharm and not slot0._wastelandPiperCharm and not slot0._lizardWarlordSkillBlocked
	end
	local function spellbladeVortexTargetable(slot0, slot1, slot2, slot3)
		return hollowArrowOnAnimationHelper1(slot2) and (not slot3 or slot3(slot2, slot1, slot0)) and (not _G.__slotStage6RiftTargetAllowed or _G.__slotStage6RiftTargetAllowed(slot0, slot1, slot2))
	end
	spellbladeVortex.targetable = spellbladeVortexTargetable
	local function ruinTremorStompHelper1(slot0, slot1, slot2)
		return slot2 and slot2(slot0, slot1) or ((slot0.x or 0) - (slot1.x or 0))^2 + ((slot0.y or 0) - (slot1.y or 0))^2
	end
	local function spellbladeVortexFarthest(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot8, slot9, slot10, slot11
		slot4 = nil
		slot5 = -1
		slot6 = ipairs
		slot8 = slot0.enemies or {}

		for slot9, slot10 in slot6(slot8) do
			if spellbladeVortex.targetable(slot0, slot1, slot10, slot2) then
				slot11 = ruinTremorStompHelper1(slot1, slot10, slot3)

				if not slot4 or require("src.game.awakening").param(slot1, "W23", "primary_target_policy") == "closest" and slot11 < slot5 or require("src.game.awakening").param(slot1, "W23", "primary_target_policy") ~= "closest" and slot5 < slot11 then
					slot5 = slot11
					slot4 = slot10
				end
			end
		end

		return slot4
	end
	spellbladeVortex.farthest = spellbladeVortexFarthest
	local function spellbladeVortexFinish(slot0)
		local slot1
		slot1 = slot0.skill
		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.targetRef = nil
		slot1.vortexCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	spellbladeVortex.finish = spellbladeVortexFinish
	local function spellbladeVortexUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6
		slot5 = slot1.skill

		if not ruinTremorOnAnimationHelper1(slot1) then
			if slot5.state == "active" then
				spellbladeVortex.finish(slot1)
			end

			return
		end

		if slot5.state == "active" then
			if not slot5.vortexCast or not slot1.anim or slot1.anim.name ~= (slot5.activeAnim or "attack2") then
				spellbladeVortex.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot5.activeAnim or "attack2"

			return
		end

		slot5.cdT = math.min(slot5.cd or 6, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 6) then
			return
		end

		slot5.ready = true

		if not slot1.anim then
			return
		end

		if not spellbladeVortex.farthest(slot0, slot1, slot3, slot4) then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.vortexCast = {
			fired = false,
			target = slot6
		}
		slot5.targetRef = slot6
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingWarriorHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot5.activeAnim or "attack2"
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot1._forceAnim
		slot1.anim._desynced = true
		slot1.facing = (slot6.x or 0) >= (slot1.x or 0) and 1 or -1
		slot1._attackFacing = slot1.facing
	end
	spellbladeVortex.updateCast = spellbladeVortexUpdateCast
	local function spellbladeVortexOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9
		slot7 = slot1.skill
		slot8 = slot7 and slot7.vortexCast

		if not slot8 then
			return
		end

		if not ruinTremorOnAnimationHelper1(slot1) or not slot1.anim or slot1.anim.name ~= (slot7.activeAnim or "attack2") then
			spellbladeVortex.finish(slot1)

			return
		end

		if not slot8.fired and (slot1.anim.frame or 1) >= (slot7.releaseFrame or 3) then
			slot1.anim.t = 0
			slot1.anim.frame = slot7.releaseFrame or 3
			slot8.fired = true
			slot9 = slot8.target

			if not spellbladeVortex.targetable(slot0, slot1, slot9, slot4) then
				slot9 = spellbladeVortex.farthest(slot0, slot1, slot4, slot5)
			end

			if slot9 then
				(slot6 or require("src.game.projectiles").spellblade_vortex.launch)(slot0, slot1, slot9, slot3, slot5, slot2)
			end
		end

		slot9 = slot2 and slot2.animations and slot2.animations[slot7.activeAnim or "attack2"]

		if slot1.anim.frame > (slot9 and slot9.frames or 8) then
			spellbladeVortex.finish(slot1)
		end
	end
	spellbladeVortex.onAnimation = spellbladeVortexOnAnimation
	local function spellbladeVortexImpact(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15
		if slot1.applied then
			return
		end

		slot1.applied = true

		if not spellbladeVortex.targetable(slot0, slot1.owner, slot1.target, slot2) then
			slot1.finished = true

			return
		end

		slot5 = {}
		slot6 = {
			[slot4] = true
		}
		slot7 = ipairs
		slot9 = slot0.enemies or {}

		for slot10, slot11 in slot7(slot9) do
			if not slot6[slot11] and spellbladeVortex.targetable(slot0, slot1.owner, slot11, slot2) then
				slot6[slot11] = true
				slot5[#slot5 + 1] = {
					target = slot11,
					d = ruinTremorStompHelper1(slot4, slot11, slot1.metric),
					index = slot10
				}
			end
		end

		table.sort(slot5, function (slot0, slot1)
			if slot0.d == slot1.d then
				return slot0.index < slot1.index
			end

			return slot0.d < slot1.d
		end)

		slot7 = {
			slot4
		}
		slot12 = #slot5

		for slot12 = 1, math.min(slot12, require("src.game.combat").branching_bloom.limit(slot0, slot1.owner, 2) - 1) do
			slot7[#slot7 + 1] = slot5[slot12].target
		end

		slot1.victims = slot7

		if slot7[2] and not slot9.isBoss and not slot9.isFinalBoss and not slot9.finalBoss then
			slot10 = (slot4.x or 0) - (slot9.x or 0)
			slot11 = (slot4.y or 0) - (slot9.y or 0)

			if math.sqrt(slot10 * slot10 + slot11 * slot11) > 1e-06 then
				slot13 = math.min(slot1.pullDistance or 50, slot12)
				slot1.pull = {
					progress = 0,
					target = slot9,
					dx = slot10 / slot12 * slot13,
					dy = slot11 / slot12 * slot13
				}
			end
		end

		slot13 = slot1.owner
		slot14 = slot7

		require("src.game.awakening").skillTargets(slot0, slot13, slot14, 2, function (slot0)
			-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
			return spellbladeVortex.targetable(ruinTremorStompHelper1, uv2.owner, slot0, uv3)
		end)

		for slot13, slot14 in ipairs(slot7) do
			if not slot8.extra(slot0, slot1.owner, slot13, 2, slot14, (slot1.atk or 0) * (slot13 == 1 and (slot1.dmgMul or 1.4) or slot1.splashDmgMul or 0.8), slot3) then
				slot3(slot14, slot15, slot1.owner, nil, {
					battleSkillDamage = true,
					basicAttack = false,
					chainCast = slot1.chainCast or false,
					awakeningCast = slot1.awakeningCast
				})
			end
		end
	end
	spellbladeVortex.impact = spellbladeVortexImpact
	local function spellbladeVortexAdvancePull(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8
		slot4 = slot1.pull
		slot5 = slot4 and slot4.target

		if not slot4 then
			return
		end

		if not spellbladeVortex.targetable(slot0, slot1.owner, slot5, slot3) or slot5.isBoss or slot5.isFinalBoss or slot5.finalBoss then
			slot1.pull = nil

			return
		end

		slot6 = math.max(slot4.progress, math.min(1, slot2))
		slot7 = slot4.progress * slot4.progress * (3 - 2 * slot4.progress)
		slot8 = slot6 * slot6 * (3 - 2 * slot6)
		slot5.y = (slot5.y or 0) + slot4.dy * (slot8 - slot7)
		slot5.x = (slot5.x or 0) + slot4.dx * (slot8 - slot7)
		slot4.progress = slot6
	end
	spellbladeVortex.advancePull = spellbladeVortexAdvancePull
end

do -- arcaneCollapse
	arcaneCollapse = {}
	arcaneCollapse.updateCast = spellbladeVortex.updateCast
	arcaneCollapse.finish = spellbladeVortex.finish
	arcaneCollapse.farthest = spellbladeVortex.farthest
	arcaneCollapse.targetable = spellbladeVortex.targetable
	local function arcaneCollapseOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		return spellbladeVortex.onAnimation(slot0, slot1, slot2, slot3, slot4, slot5, require("src.game.projectiles").arcane_collapse.launch)
	end
	arcaneCollapse.onAnimation = arcaneCollapseOnAnimation
	local function arrowRainCandidatesHelper1(slot0, slot1, slot2)
		return slot2 and slot2(slot0, slot1) or ((slot0.x or 0) - (slot1.x or 0))^2 + ((slot0.y or 0) - (slot1.y or 0))^2
	end
	local function arcaneCollapseAdvancePullHelper1(slot0)
		return slot0.isBoss or slot0.isFinalBoss or slot0.finalBoss
	end
	local function arcaneCollapseGather(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17
		if slot1.gathered then
			return
		end

		slot1.gathered = true
		slot1.pulls = {}
		slot1.victims = {}

		if not arcaneCollapse.targetable(slot0, slot1.owner, slot1.target, slot2) then
			return
		end

		slot4 = slot1.radius or 90
		slot5 = {}
		slot6 = {
			[slot3] = true
		}
		slot7 = ipairs
		slot9 = slot0.enemies or {}

		for slot10, slot11 in slot7(slot9) do
			if not slot6[slot11] and arcaneCollapse.targetable(slot0, slot1.owner, slot11, slot2) then
				slot6[slot11] = true

				if arrowRainCandidatesHelper1(slot3, slot11, slot1.metric) <= slot4 * slot4 then
					slot5[#slot5 + 1] = {
						target = slot11,
						d = slot12,
						index = slot10
					}
				end
			end
		end

		table.sort(slot5, function (slot0, slot1)
			if slot0.d == slot1.d then
				return slot0.index < slot1.index
			end

			return slot0.d < slot1.d
		end)

		slot7 = slot1.maxTargets or 3
		slot8 = {
			slot3
		}
		slot12 = #slot5

		for slot12 = 1, math.min(slot12, require("src.game.combat").branching_bloom.limit(slot0, slot1.owner, slot7) - 1) do
			slot8[#slot8 + 1] = slot5[slot12].target
		end

		slot1.victims = slot8
		slot12 = #slot8

		for slot12 = 2, math.min(slot12, slot7) do
			slot13 = slot8[slot12]
			slot14 = (slot3.x or 0) - (slot13.x or 0)
			slot15 = (slot3.y or 0) - (slot13.y or 0)
			slot17 = math.min(slot1.pullDistance or 50, math.sqrt(slot14 * slot14 + slot15 * slot15))

			if not arcaneCollapseAdvancePullHelper1(slot13) and slot17 > 1e-06 then
				slot1.pulls[#slot1.pulls + 1] = {
					progress = 0,
					target = slot13,
					dx = slot14 / slot16 * slot17,
					dy = slot15 / slot16 * slot17
				}
			end
		end

		require("src.game.awakening").skillTargets(slot0, slot1.owner, slot8, slot7, function (slot0)
			-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
			return arcaneCollapse.targetable(arrowRainCandidatesHelper1, arcaneCollapseAdvancePullHelper1.owner, slot0, uv3)
		end)
	end
	arcaneCollapse.gather = arcaneCollapseGather
	local function arcaneCollapseAdvancePull(slot0, slot1, slot2, slot3)
		local slot4, slot7, slot8, slot9, slot10, slot11, slot12
		slot4 = slot1.pulls or {}

		for slot7 = #slot4, 1, -1 do
			if not arcaneCollapse.targetable(slot0, slot1.owner, slot1.pulls[slot7].target, slot3) or arcaneCollapseAdvancePullHelper1(slot9) then
				table.remove(slot1.pulls, slot7)
			else
				slot10 = math.max(slot8.progress, math.min(1, slot2))
				slot11 = slot8.progress * slot8.progress * (3 - 2 * slot8.progress)
				slot12 = slot10 * slot10 * (3 - 2 * slot10)
				slot9.y = (slot9.y or 0) + slot8.dy * (slot12 - slot11)
				slot9.x = (slot9.x or 0) + slot8.dx * (slot12 - slot11)
				slot8.progress = slot10
			end
		end
	end
	arcaneCollapse.advancePull = arcaneCollapseAdvancePull
	arcaneCollapse.BURST_RADIUS = 36
	local function arcaneCollapseExplode(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot16, slot17, slot18
		if slot1.exploded then
			return
		end

		slot1.exploded = true
		slot4 = slot1.target
		slot5 = (slot1.burstRadius or arcaneCollapse.BURST_RADIUS)^2
		slot6 = {}
		slot7 = {}
		slot8 = ipairs
		slot10 = slot1.victims or {}

		for slot11, slot12 in slot8(slot10) do
			if not slot7[slot12] then
				slot7[slot12] = true
				slot6[#slot6 + 1] = slot12
			end
		end

		slot8 = {}
		slot9 = ipairs
		slot11 = slot0.enemies or {}

		for slot12, slot13 in slot9(slot11) do
			if not slot7[slot13] then
				slot8[#slot8 + 1] = {
					target = slot13,
					d = arrowRainCandidatesHelper1(slot4, slot13, slot1.metric),
					index = slot12
				}
			end
		end

		slot12 = function(slot0, slot1)
			if slot0.d == slot1.d then
				return slot0.index < slot1.index
			end

			return slot0.d < slot1.d
		end

		table.sort(slot8, slot12)

		for slot12, slot13 in ipairs(slot8) do
			slot6[#slot6 + 1] = slot13.target
		end

		slot11 = require("src.game.combat").branching_bloom.limit(slot0, slot1.owner, slot1.maxTargets or 3)
		slot12 = 0
		slot1.struck = {}

		for slot16, slot17 in ipairs(slot6) do
			if slot11 <= slot12 then
				break
			end

			if arcaneCollapse.targetable(slot0, slot1.owner, slot17, slot2) and (slot17 == slot4 or arrowRainCandidatesHelper1(slot4, slot17, slot1.metric) <= slot5) then
				slot1.struck[slot12 + 1] = slot17

				if not slot9.extra(slot0, slot1.owner, slot12, slot10, slot17, (slot1.atk or 0) * (slot1.dmgMul or 0.9), slot3) then
					slot3(slot17, slot18, slot1.owner, nil, {
						battleSkillDamage = true,
						basicAttack = false,
						chainCast = slot1.chainCast or false,
						awakeningCast = slot1.awakeningCast
					})

					if slot17 == slot4 then
						require("src.game.awakening").extra(slot0, slot1.owner, slot17, (slot1.atk or 0) * require("src.game.awakening").param(slot1.owner, "W24", "extra_primary_atk_pct") / 100)
					end
				end
			end
		end
	end
	arcaneCollapse.explode = arcaneCollapseExplode
end

do -- ruinTremor
	ruinTremor = {}
	ruinTremor.RADIUS = 64
	ruinTremor.GIVE_UP = 1.5
	ruinTremor.CALM = 0.2
	ruinTremor.KILL_PAUSE = 0.45
	local function arrowRainOnAnimationHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 1) > 0 and not slot0._venomMawSwallowed
	end
	local function hollowArrowOnAnimationHelper2(slot0)
		return arrowRainOnAnimationHelper1(slot0) and (slot0.stunT or 0) <= 0 and (slot0.fearT or 0) <= 0 and not slot0._caveBasiliskPetrified and not slot0._oathHelmStone and not slot0._cosmicPressure and not slot0._succubusCharm and not slot0._wastelandPiperCharm and not slot0._lizardWarlordSkillBlocked
	end
	local function arcaneCollapseFarthestHelper1(slot0, slot1, slot2)
		return slot2 and slot2(slot0, slot1) or ((slot0.x or 0) - (slot1.x or 0))^2 + ((slot0.y or 0) - (slot1.y or 0))^2
	end
	local function ruinTremorMatches(slot0)
		return slot0 ~= nil and slot0.skill ~= nil and slot0.skill.kind == "RuinTremor"
	end
	ruinTremor.matches = ruinTremorMatches
	local function ruinTremorBarFill(slot0)
		local slot1
		if not ruinTremor.matches(slot0) then
			return 1
		end

		if slot0.skill.state == "active" then
			return 1
		end

		return math.max(0, math.min(1, (slot1.cdT or 0) / math.max(0.001, slot1.cd or 5)))
	end
	ruinTremor.barFill = ruinTremorBarFill
	local function ruinTremorTargetable(slot0, slot1, slot2, slot3)
		return arrowRainOnAnimationHelper1(slot2) and (not slot3 or slot3(slot2, slot1, slot0)) and (not _G.__slotStage6RiftTargetAllowed or _G.__slotStage6RiftTargetAllowed(slot0, slot1, slot2))
	end
	ruinTremor.targetable = ruinTremorTargetable
	local function ruinTremorBeginBattle(slot0)
		local slot1, slot3, slot4, slot5, slot6
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if ruinTremor.matches(slot5) then
				slot6.active = false
				slot6.state = nil
				slot6.tremorCast = nil
				slot6.tremorCalm = nil
				slot6.tremorQueued = nil
				slot6.cdT = slot5.skill.cd or 5
			end
		end
	end
	ruinTremor.beginBattle = ruinTremorBeginBattle
	local function ruinTremorOnKill(slot0, slot1, slot2, slot3)
		local slot4
		if not slot0 or slot0.mode ~= "battle" or not ruinTremor.matches(slot1) or not arrowRainOnAnimationHelper1(slot1) then
			return
		end

		if slot3 and slot3.ruinTremor then
			return
		end

		if (slot1.rank or 1) < (tonumber(slot1.skill.minRank) or 3) or slot4.state == "active" or (slot4.cdT or 0) < (slot4.cd or 5) then
			return
		end

		if not slot4.tremorQueued then
			slot4.tremorCalm = 0
			slot4.tremorQueued = 0
		end
	end
	ruinTremor.onKill = ruinTremorOnKill
	local function ruinTremorFinish(slot0)
		local slot1
		slot1 = slot0.skill
		slot1.tremorCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._tremorHold = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	ruinTremor.finish = ruinTremorFinish
	local function ruinTremorUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6
		slot5 = slot1.skill
		slot5.cdT = math.min(slot5.cd or 5, (slot5.cdT or 0) + slot2)

		if slot5.state == "active" then
			if not hollowArrowOnAnimationHelper2(slot1) or not slot1.anim or slot1.anim.name ~= (slot5.activeAnim or "attack3") then
				ruinTremor.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot5.activeAnim or "attack3"

			return
		end

		if not slot5.tremorQueued then
			return
		end

		slot5.tremorQueued = slot5.tremorQueued + slot2
		slot6 = hollowArrowOnAnimationHelper2(slot1) and slot1.anim ~= nil

		if ruinTremor.GIVE_UP < slot5.tremorQueued or not slot6 then
			if slot1._tremorHold then
				slot1._tremorHold = nil
				slot1._casting = false
			end

			if ruinTremor.GIVE_UP < slot5.tremorQueued then
				slot5.tremorCalm = nil
				slot5.tremorQueued = nil
			end

			return
		end

		if tostring(slot1.anim.name):sub(1, 6) == "attack" then
			slot5.tremorCalm = 0

			return
		end

		slot5.tremorCalm = (slot5.tremorCalm or 0) + slot2
		slot1._tremorHold = true
		slot1._casting = true

		if slot5.tremorQueued < ruinTremor.KILL_PAUSE or slot5.tremorCalm < ruinTremor.CALM then
			return
		end

		slot1._tremorHold = nil
		slot5.tremorCalm = nil
		slot5.tremorQueued = nil
		slot5.cdT = 0
		slot5.active = true
		slot5.state = "active"
		slot5.tremorCast = {
			fired = false
		}

		require("src.game.awakening").skillBegin(slot1)

		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingWarriorHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot5.activeAnim or "attack3"
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot1._forceAnim
		slot1.anim._desynced = true
	end
	ruinTremor.updateCast = ruinTremorUpdateCast
	local function ruinTremorStompHelper2(slot0, slot1)
		local slot2, slot3, slot5, slot6, slot7, slot8
		slot2 = slot1.skill
		slot3 = slot1.primarySkillDef
		slot8 = tonumber(slot3 and slot3.effects and slot3.effects.shieldMaxHpRatio) or 0.15
		slot5 = math.floor((tonumber(slot1.maxhp) or 0) * slot8 + 0.5)

		if slot5 <= 0 then
			return
		end

		slot6 = tonumber(slot2.dur) or 3
		slot7 = slot1._holyBarrierShield
		slot8 = not slot7 or slot7.origin == "RuinTremor" or slot5 >= (slot7.hp or 0)

		if slot7 and slot8 then
			slot7.by = slot1
			slot7.origin = "RuinTremor"
			slot7.lastHP = slot1.hp
			slot7.t = slot6
			slot7.max = slot5
			slot7.hp = slot5
			slot7._breakReported = nil
			slot7.pool_id = nil

			require("src.game.combat").shield_break.register(slot0, slot7, "RuinTremor")
		elseif slot7 then
			slot7.t = math.max(slot7.t or 0, slot6)
		else
			slot7 = {
				fresh = true,
				origin = "RuinTremor",
				hp = slot5,
				max = slot5,
				t = slot6,
				lastHP = slot1.hp,
				by = slot1
			}
			slot1._holyBarrierShield = slot7

			require("src.game.combat").shield_break.register(slot0, slot7, "RuinTremor")
		end

		slot1.hpbarShowT = math.max(slot1.hpbarShowT or 0, slot6)
		slot1._factionShieldHitT = 0.35

		if slot8 then
			require("src.ui.effects").holy_barrier.receive(slot1)

			slot1._holyWardFx.ramp = "shadow"
		end
	end
	local function ruinTremorStomp(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot19, slot20, slot21, slot22
		slot6 = slot1.skill
		slot7 = tonumber(slot6.radius) or ruinTremor.RADIUS
		slot8 = {}
		slot9 = ipairs
		slot11 = slot0.enemies or {}

		for slot12, slot13 in slot9(slot11) do
			if ruinTremor.targetable(slot0, slot1, slot13, slot3) then
				slot14 = arcaneCollapseFarthestHelper1(slot1, slot13, slot4)

				if slot14 <= slot7 * slot7 then
					slot8[#slot8 + 1] = {
						target = slot13,
						d = slot14,
						index = slot12
					}
				end
			end
		end

		table.sort(slot8, function (slot0, slot1)
			if slot0.d == slot1.d then
				return slot0.index < slot1.index
			end

			return slot0.d < slot1.d
		end)

		slot9 = tonumber(slot6.maxTargets) or 3
		slot10 = {}
		slot14 = #slot8

		for slot14 = 1, math.min(slot14, slot9) do
			slot10[slot14] = slot8[slot14].target
		end

		slot14 = slot1
		slot15 = slot10

		require("src.game.awakening").skillTargets(slot0, slot14, slot15, slot9, function (slot0)
			-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
			return ruinTremor.targetable(arcaneCollapseFarthestHelper1, ruinTremorStompHelper2, slot0, shadowHarvest) and uv4(ruinTremorStompHelper2, slot0, uv5) <= uv6 * uv6
		end)

		for slot14, slot15 in ipairs(slot10) do
			slot5(slot15, (slot2 or 0) * (slot6.dmgMul or 0.7), slot1, nil, {
				basicAttack = false,
				ruinTremor = true,
				battleSkillDamage = true,
				awakeningCast = slot1._awakening and slot1._awakening.cast
			})
		end

		ruinTremorStompHelper2(slot0, slot1)
		require("src.game.awakening").ruinShield(slot0, slot1, slot1._holyBarrierShield)

		slot6.tremorHits = slot10
		slot11 = require("src.ui.effects").ruin_tremor
		slot13, slot14 = shadowHarvest.footPoint(slot0, slot1, false)
		slot15 = {}

		for slot19, slot20 in ipairs(slot10) do
			slot21, slot22 = slot12(slot0, slot20, true)
			slot15[slot19] = {
				x = slot21,
				footY = slot22,
				target = slot20
			}
		end

		slot0.vfxList = slot0.vfxList or {}
		slot0.vfxList[#slot0.vfxList + 1] = {
			t = 0,
			kind = "ruin_tremor",
			dur = slot11.duration,
			owner = slot1,
			x = slot13,
			footY = slot14,
			radius = slot7,
			hits = slot15,
			groundScale = math.max(0.1, math.min(1, tonumber(slot0.ui and slot0.ui.battle and slot0.ui.battle.rangeEllipseYScale) or 0.5)),
			pixel = math.max(1, math.floor(require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32 + 0.5))
		}
		slot0.cameraShake = {
			t = 0,
			dur = slot11.SHAKE_DUR,
			ampY = slot11.SHAKE_AMP
		}

		return slot10
	end
	ruinTremor.stomp = ruinTremorStomp
	local function ruinTremorOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9
		slot7 = slot1.skill
		slot8 = slot7 and slot7.tremorCast

		if not slot8 then
			return
		end

		if not hollowArrowOnAnimationHelper2(slot1) or not slot1.anim or slot1.anim.name ~= (slot7.activeAnim or "attack3") then
			ruinTremor.finish(slot1)

			return
		end

		if not slot8.fired and (slot1.anim.frame or 1) >= (slot7.releaseFrame or 3) then
			slot1.anim.t = 0
			slot1.anim.frame = slot7.releaseFrame or 3
			slot8.fired = true

			ruinTremor.stomp(slot0, slot1, slot3, slot4, slot5, slot6)
		end

		slot9 = slot2 and slot2.animations and slot2.animations[slot7.activeAnim or "attack3"]

		if slot1.anim.frame > (slot9 and slot9.frames or 9) then
			ruinTremor.finish(slot1)
		end
	end
	ruinTremor.onAnimation = ruinTremorOnAnimation
end

do -- arrowRain
	arrowRain = {}
	arrowRain.KNOCK_HOP = 3
	arrowRain.KNOCK_DUR = 0.3
	arrowRain.KNOCKBACK = 32
	local function ruinTremorOnKillHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 1) > 0 and not slot0._venomMawSwallowed
	end
	local function arrowRainOnAnimationHelper2(slot0)
		return ruinTremorOnKillHelper1(slot0) and (slot0.stunT or 0) <= 0 and (slot0.fearT or 0) <= 0 and not slot0._caveBasiliskPetrified and not slot0._oathHelmStone and not slot0._cosmicPressure and not slot0._succubusCharm and not slot0._wastelandPiperCharm and not slot0._lizardWarlordSkillBlocked
	end
	local function arcaneCollapseExplodeHelper1(slot0, slot1, slot2)
		return slot2 and slot2(slot0, slot1) or ((slot0.x or 0) - (slot1.x or 0))^2 + ((slot0.y or 0) - (slot1.y or 0))^2
	end
	arrowRain.targetable = spellbladeVortex.targetable
	local function arrowRainInRange(slot0, slot1, slot2, slot3, slot4)
		local slot6
		if not spellbladeVortex.targetable(slot0, slot1, slot2, slot3) then
			return false
		end

		slot6 = (tonumber(slot1.distance or slot1.stats and slot1.stats.distance) or 50) + require("src.game.combat").anchored_stance.bonus(slot1) + 1

		return require("src.game.awakening").skillMetric(slot1, slot2, arcaneCollapseExplodeHelper1(slot1, slot2, slot4)) <= slot6 * slot6
	end
	arrowRain.inRange = arrowRainInRange
	local function arrowRainCandidates(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot7, slot8, slot9
		slot4 = {}
		slot5 = ipairs
		slot7 = slot0.enemies or {}

		for slot8, slot9 in slot5(slot7) do
			if arrowRain.inRange(slot0, slot1, slot9, slot2, slot3) then
				slot4[#slot4 + 1] = {
					target = slot9,
					d = arcaneCollapseExplodeHelper1(slot1, slot9, slot3),
					index = slot8
				}
			end
		end

		table.sort(slot4, function (slot0, slot1)
			if slot0.d == slot1.d then
				return slot0.index < slot1.index
			end

			return slot0.d < slot1.d
		end)

		return slot4
	end
	arrowRain.candidates = arrowRainCandidates
	local function arrowRainFinish(slot0)
		local slot1
		slot1 = slot0.skill
		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.targetRef = nil
		slot1.rainCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	arrowRain.finish = arrowRainFinish
	local function arrowRainUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7
		slot5 = slot1.skill

		if not arrowRainOnAnimationHelper2(slot1) then
			if slot5.state == "active" then
				arrowRain.finish(slot1)
			end

			return
		end

		if slot5.state == "active" then
			if not slot5.rainCast or not slot1.anim or slot1.anim.name ~= (slot5.activeAnim or "attack3") then
				arrowRain.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot5.activeAnim or "attack3"

			return
		end

		slot5.cdT = math.min(slot5.cd or 7, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 7) then
			return
		end

		slot5.ready = true

		if not slot1.anim then
			return
		end

		if not arrowRain.candidates(slot0, slot1, slot3, slot4)[1] then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.rainCast = {
			fired = false
		}
		slot5.targetRef = slot6.target
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingWarriorHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot5.activeAnim or "attack3"
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot1._forceAnim
		slot1.anim._desynced = true
		slot1.facing = (slot7.x or 0) >= (slot1.x or 0) and 1 or -1
		slot1._attackFacing = slot1.facing
	end
	arrowRain.updateCast = arrowRainUpdateCast
	local function arrowRainRelease(slot0, slot1, slot2, slot3, slot4)
		local slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14
		slot14 = slot1.skill
		slot6 = require("src.game.awakening").runtime(slot1)
		slot7 = tonumber(slot14.maxTargets) or 3
		slot8 = arrowRain.candidates(slot0, slot1, slot3, slot4)

		if require("src.game.awakening").param(slot1, "A20", "arrow_count") > 0 then
			table.sort(slot8, function (slot0, slot1)
				if slot0.target.hp == slot1.target.hp then
					return slot0.d < slot1.d
				end

				return slot1.target.hp < slot0.target.hp
			end)
		end

		slot9 = {}
		slot13 = #slot8

		for slot13 = 1, math.min(slot13, slot7) do
			slot9[slot13] = slot8[slot13].target
		end

		if #slot9 == 0 then
			return nil
		end

		require("src.game.awakening").skillTargets(slot0, slot1, slot9, slot7, function (slot0)
			-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
			return arrowRain.inRange(uv1, uv2, slot0, uv3, uv4)
		end, true)

		slot10 = {}
		slot11 = 1
		slot12 = tonumber(slot6.arrows) or 3

		for slot14 = slot11, slot12 do
			slot10[slot14] = {
				target = slot9[(slot14 - 1) % #slot9 + 1]
			}
		end

		if slot7 < require("src.game.combat").branching_bloom.limit(slot0, slot1, slot7) and slot8[slot7 + 1] then
			slot10[#slot10 + 1] = {
				bloom = true,
				target = slot8[slot7 + 1].target
			}
		end

		return require("src.game.projectiles").arrow_rain.launch(slot0, slot1, slot10, slot2, slot4, slot7, {
			gap = tonumber(slot6.gap),
			style = slot6.style,
			height = tonumber(slot6.height),
			fall = tonumber(slot6.fall)
		})
	end
	arrowRain.release = arrowRainRelease
	local function arrowRainOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8
		slot6 = slot1.skill
		slot7 = slot6 and slot6.rainCast

		if not slot7 then
			return
		end

		if not arrowRainOnAnimationHelper2(slot1) or not slot1.anim or slot1.anim.name ~= (slot6.activeAnim or "attack3") then
			arrowRain.finish(slot1)

			return
		end

		if not slot7.fired and (slot1.anim.frame or 1) >= (slot6.releaseFrame or 12) then
			slot1.anim.t = 0
			slot1.anim.frame = slot6.releaseFrame or 12
			slot7.fired = true

			arrowRain.release(slot0, slot1, slot3, slot4, slot5)
		end

		slot8 = slot2 and slot2.animations and slot2.animations[slot6.activeAnim or "attack3"]

		if slot1.anim.frame > (slot8 and slot8.frames or 14) then
			arrowRain.finish(slot1)
		end
	end
	arrowRain.onAnimation = arrowRainOnAnimation
	local function arrowRainPushable(slot0)
		return not slot0.isBoss and not slot0.isFinalBoss and not slot0.finalBoss and not slot0.knockbackImmune and not slot0.ccImmune and not slot0.controlImmune
	end
	arrowRain.pushable = arrowRainPushable
	arrowRain.CATCH_RADIUS = 22
	local function arrowRainCatch(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot14, slot15, slot16, slot17
		slot4 = slot2.x - (slot2.offX or 0)
		slot5 = slot2.footY - (slot2.offY or 0)
		slot6 = 1 / math.max(0.1, math.min(1, tonumber(slot0.ui and slot0.ui.battle and slot0.ui.battle.rangeEllipseYScale) or 0.5))

		slot7 = function(slot0)
			-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
			return ((slot0.x or 0) - arrowRain)^2 + (((slot0.y or 0) - spellbladeVortex) * uv2)^2
		end

		slot8 = arrowRain.CATCH_RADIUS^2

		if spellbladeVortex.targetable(slot0, slot1.owner, slot2.target, slot3) and slot7(slot9) <= slot8 then
			return slot9
		end

		if slot2.bloom then
			return nil
		end

		slot10, slot11 = nil
		slot12 = ipairs
		slot14 = slot0.enemies or {}

		for slot15, slot16 in slot12(slot14) do
			if spellbladeVortex.targetable(slot0, slot1.owner, slot16, slot3) and slot7(slot16) <= slot8 and (not slot11 or slot17 < slot11) then
				slot11 = slot17
				slot10 = slot16
			end
		end

		return slot10
	end
	arrowRain.catch = arrowRainCatch
	local function arrowRainRetarget(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot8, slot9, slot10, slot11
		slot4, slot5 = nil
		slot6 = ipairs
		slot8 = slot0.enemies or {}

		for slot9, slot10 in slot6(slot8) do
			if arrowRain.inRange(slot0, slot1.owner, slot10, slot3, slot1.metric) then
				slot11 = ((slot10.x or 0) - (slot2.target.x or 0))^2 + ((slot10.y or 0) - (slot2.target.y or 0))^2

				if not slot5 or require("src.game.awakening").param(slot1.owner, "A20", "arrow_count") > 0 and (slot10.hp or 0) > (slot4.hp or 0) or require("src.game.awakening").param(slot1.owner, "A20", "arrow_count") == 0 and slot11 < slot5 then
					slot5 = slot11
					slot4 = slot10
				end
			end
		end

		return slot4
	end
	arrowRain.retarget = arrowRainRetarget
	local function arrowRainHit(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6
		slot5 = slot2.target

		if not spellbladeVortex.targetable(slot0, slot1.owner, slot5, slot3) then
			return false
		end

		slot6 = (slot1.atk or 0) * (slot1.dmgMul or 0.7)

		if slot2.bloom then
			require("src.game.combat").branching_bloom.extra(slot0, slot1.owner, (slot1.base or 3) + 1, slot1.base or 3, slot5, slot6, slot4)

			return true
		end

		if not slot1.knocked[slot5] then
			slot1.knocked[slot5] = true

			if arrowRain.pushable(slot5) then
				slot5._kb = {
					waveHop = true,
					t = 0,
					dirY = 0,
					dur = arrowRain.KNOCK_DUR,
					dist = arrowRain.KNOCKBACK,
					dirX = (slot5.x or 0) >= (slot1.owner.x or 0) and 1 or -1,
					height = arrowRain.KNOCK_HOP
				}
				slot1.pushed[#slot1.pushed + 1] = slot5
			end
		end

		slot4(slot5, slot6, slot1.owner, nil, {
			basicAttack = false,
			battleSkillDamage = true,
			arrowRain = true,
			chainCast = slot1.chainCast or false,
			awakeningCast = slot1.awakeningCast
		})

		return true
	end
	arrowRain.hit = arrowRainHit
	local function arrowRainCarryFallen(slot0, slot1)
		local slot2, slot4, slot5, slot6, slot7
		slot2 = ipairs
		slot4 = slot0.pushed or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6._kb and slot7.waveHop and (slot6.dying or not slot6.alive or (slot6.hp or 1) <= 0) then
				cleansingWave.updateHop(slot6, slot1)
			end
		end
	end
	arrowRain.carryFallen = arrowRainCarryFallen
end

do -- hollowArrow
	hollowArrow = {}
	local hollowArrowCHARGEFRAMES = { nil, nil, nil, nil, 0.22, 0.26, 0.3 }
	hollowArrow.CHARGE_FRAMES = hollowArrowCHARGEFRAMES
	local function hollowArrowFrameDuration(slot0, slot1)
		local slot2
		slot2 = slot0 and slot0.skill

		if slot2 and slot2.kind == "HollowArrow" and slot2.state == "active" and slot2.hollowCast and not slot2.hollowCast.fired and slot0.anim and slot0.anim.name == (slot2.activeAnim or "attack2") then
			return hollowArrow.CHARGE_FRAMES[slot0.anim.frame] or slot1
		end

		return slot1
	end
	hollowArrow.frameDuration = hollowArrowFrameDuration
	local function riftArsenalPlaceHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 1) > 0 and not slot0._venomMawSwallowed
	end
	local function arcaneCollapseUpdateCastHelper1(slot0)
		return riftArsenalPlaceHelper1(slot0) and (slot0.stunT or 0) <= 0 and (slot0.fearT or 0) <= 0 and not slot0._caveBasiliskPetrified and not slot0._oathHelmStone and not slot0._cosmicPressure and not slot0._succubusCharm and not slot0._wastelandPiperCharm and not slot0._lizardWarlordSkillBlocked
	end
	hollowArrow.targetable = spellbladeVortex.targetable
	local function hollowArrowNearest(slot0, slot1, slot2, slot3)
		local slot4
		return arrowRain.candidates(slot0, slot1, slot2, slot3)[1] and slot4.target
	end
	hollowArrow.nearest = hollowArrowNearest
	local function hollowArrowNearestAny(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot8, slot9, slot10, slot11
		slot4, slot5 = nil
		slot6 = ipairs
		slot8 = slot0.enemies or {}

		for slot9, slot10 in slot6(slot8) do
			if spellbladeVortex.targetable(slot0, slot1, slot10, slot2) then
				slot11 = slot3 and slot3(slot1, slot10) or ((slot10.x or 0) - (slot1.x or 0))^2 + ((slot10.y or 0) - (slot1.y or 0))^2

				if not slot5 or slot11 < slot5 then
					slot5 = slot11
					slot4 = slot10
				end
			end
		end

		return slot4
	end
	hollowArrow.nearestAny = hollowArrowNearestAny
	local function hollowArrowFinish(slot0)
		local slot1
		slot1 = slot0.skill
		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.targetRef = nil
		slot1.hollowCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	hollowArrow.finish = hollowArrowFinish
	local function hollowArrowUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6
		slot5 = slot1.skill

		if not arcaneCollapseUpdateCastHelper1(slot1) then
			if slot5.state == "active" then
				hollowArrow.finish(slot1)
			end

			return
		end

		if slot5.state == "active" then
			if not slot5.hollowCast or not slot1.anim or slot1.anim.name ~= (slot5.activeAnim or "attack2") then
				hollowArrow.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot5.activeAnim or "attack2"

			return
		end

		slot5.cdT = math.min(slot5.cd or 7, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 7) then
			return
		end

		slot5.ready = true

		if not slot1.anim then
			return
		end

		if not hollowArrow.nearest(slot0, slot1, slot3, slot4) then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.hollowCast = {
			fired = false,
			target = slot6
		}
		slot5.targetRef = slot6
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingWarriorHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot5.activeAnim or "attack2"
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot1._forceAnim
		slot1.anim._desynced = true
		slot1.facing = (slot6.x or 0) >= (slot1.x or 0) and 1 or -1
		slot1._attackFacing = slot1.facing
	end
	hollowArrow.updateCast = hollowArrowUpdateCast
	local function hollowArrowOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8
		slot6 = slot1.skill
		slot7 = slot6 and slot6.hollowCast

		if not slot7 then
			return
		end

		if not arcaneCollapseUpdateCastHelper1(slot1) or not slot1.anim or slot1.anim.name ~= (slot6.activeAnim or "attack2") then
			hollowArrow.finish(slot1)

			return
		end

		if not slot7.fired and (slot1.anim.frame or 1) >= (slot6.releaseFrame or 8) then
			slot1.anim.t = 0
			slot1.anim.frame = slot6.releaseFrame or 8
			slot7.fired = true

			if not hollowArrow.targetable(slot0, slot1, slot7.target, slot4) then
				slot8 = hollowArrow.nearest(slot0, slot1, slot4, slot5) or hollowArrow.nearestAny(slot0, slot1, slot4, slot5)
			end

			if slot8 then
				slot1.facing = (slot8.x or 0) >= (slot1.x or 0) and 1 or -1
				slot1._attackFacing = slot1.facing
			end

			slot7.arrow = require("src.game.projectiles").hollow_arrow.launch(slot0, slot1, slot8, slot3, slot2)
		end

		slot8 = slot2 and slot2.animations and slot2.animations[slot6.activeAnim or "attack2"]

		if slot1.anim.frame > (slot8 and slot8.frames or 10) then
			hollowArrow.finish(slot1)
		end
	end
	hollowArrow.onAnimation = hollowArrowOnAnimation
	local function hollowArrowSwallowable(slot0)
		return spearCyclone.isBasicProjectile(slot0) and not slot0.anchoredLaser and not slot0._spearCycloneDeflect and not slot0._hollowArrowSwallowed and (slot0.spawnDelay or 0) <= 0 and slot0.state ~= "dying" and slot0.state ~= "post_hit_travel"
	end
	hollowArrow.swallowable = hollowArrowSwallowable
	local function hollowArrowMultiplier(slot0)
		local slot1, slot2, slot3
		slot1 = math.min(slot0.maxSwallow or 2, #(slot0.swallows or {}))
		slot2 = slot0.dmgMul or 1.7
		slot3 = slot0.swallowDmgMul or 0.3

		return slot2 + slot3 * slot1
	end
	hollowArrow.multiplier = hollowArrowMultiplier
	local function hollowArrowStrike(slot0, slot1, slot2, slot3, slot4)
		if not spellbladeVortex.targetable(slot0, slot1.owner, slot2, slot3) then
			return false
		end

		if slot1.awakeningPierced then
			require("src.game.awakening").extra(slot0, slot1.owner, slot2, (slot1.atk or 0) * require("src.game.awakening").param(slot1.owner, "A23", "rear_target_atk_pct") / 100)

			return true
		end

		slot4(slot2, (slot1.atk or 0) * hollowArrow.multiplier(slot1), slot1.owner, nil, {
			basicAttack = false,
			battleSkillDamage = true,
			hollowArrow = true,
			chainCast = slot1.chainCast or false,
			awakeningCast = slot1.awakeningCast
		})

		return true
	end
	hollowArrow.strike = hollowArrowStrike
end

do -- chainSpear
	chainSpear = { PULL_TO = 55, RANGE = 180, LIFT = 3 }
	local function lanceExtensionReachesHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 1) > 0 and not slot0._venomMawSwallowed
	end
	local function chainSpearCanAct(slot0)
		return lanceExtensionReachesHelper1(slot0) and (slot0.stunT or 0) <= 0 and (slot0.fearT or 0) <= 0 and not slot0._caveBasiliskPetrified and not slot0._oathHelmStone and not slot0._cosmicPressure and not slot0._succubusCharm and not slot0._wastelandPiperCharm and not slot0._lizardWarlordSkillBlocked
	end
	chainSpear.canAct = chainSpearCanAct
	chainSpear.targetable = spellbladeVortex.targetable
	local function spectralRushAimHelper1(slot0, slot1, slot2)
		return slot2 and slot2(slot0, slot1) or ((slot1.x or 0) - (slot0.x or 0))^2 + ((slot1.y or 0) - (slot0.y or 0))^2
	end
	local function chainSpearRange(slot0)
		return tonumber(slot0.skill and slot0.skill.range) or chainSpear.RANGE
	end
	chainSpear.range = chainSpearRange
	local function chainSpearInRange(slot0, slot1, slot2, slot3, slot4)
		local slot5
		if not spellbladeVortex.targetable(slot0, slot1, slot2, slot3) then
			return false
		end

		slot5 = chainSpear.range(slot1)

		return require("src.game.awakening").skillMetric(slot1, slot2, spectralRushAimHelper1(slot1, slot2, slot4)) <= slot5 * slot5
	end
	chainSpear.inRange = chainSpearInRange
	local function chainSpearFarthest(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot8, slot9, slot10, slot11
		slot4, slot5 = nil
		slot6 = ipairs
		slot8 = slot0.enemies or {}

		for slot9, slot10 in slot6(slot8) do
			if chainSpear.inRange(slot0, slot1, slot10, slot2, slot3) then
				slot11 = spectralRushAimHelper1(slot1, slot10, slot3)

				if not slot5 or slot5 < slot11 then
					slot5 = slot11
					slot4 = slot10
				end
			end
		end

		return slot4
	end
	chainSpear.farthest = chainSpearFarthest
	local function chainSpearFinish(slot0)
		local slot1
		slot1 = slot0.skill
		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.targetRef = nil
		slot1.spearCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	chainSpear.finish = chainSpearFinish
	local function chainSpearUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6
		slot5 = slot1.skill

		if not chainSpear.canCast(slot1) then
			if slot5.state == "active" then
				chainSpear.finish(slot1)
			end

			return
		end

		if slot5.state == "active" then
			if not slot5.spearCast or not slot1.anim or slot1.anim.name ~= (slot5.activeAnim or "attack2") then
				chainSpear.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot5.activeAnim or "attack2"

			return
		end

		slot5.cdT = math.min(slot5.cd or 7, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 7) then
			return
		end

		slot5.ready = true

		if not slot1.anim then
			return
		end

		if not chainSpear.farthest(slot0, slot1, slot3, slot4) then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.spearCast = {
			fired = false,
			target = slot6
		}
		slot5.targetRef = slot6
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingSpearHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot5.activeAnim or "attack2"
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot1._forceAnim
		slot1.anim._desynced = true
		slot1.facing = (slot6.x or 0) >= (slot1.x or 0) and 1 or -1
		slot1._attackFacing = slot1.facing
	end
	chainSpear.updateCast = chainSpearUpdateCast
	chainSpear.canCast = chainSpear.canAct
	local function chainSpearOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9
		slot6 = slot1.skill
		slot7 = slot6 and slot6.spearCast

		if not slot7 then
			return
		end

		if not chainSpear.canCast(slot1) or not slot1.anim or slot1.anim.name ~= (slot6.activeAnim or "attack2") then
			chainSpear.finish(slot1)

			return
		end

		slot8 = slot6.releaseFrame or 3

		if not slot7.fired and slot8 <= (slot1.anim.frame or 1) then
			slot1.anim.t = 0
			slot1.anim.frame = slot8
			slot7.fired = true

			if not chainSpear.targetable(slot0, slot1, slot7.target, slot4) then
				slot9 = chainSpear.farthest(slot0, slot1, slot4, slot5) or hollowArrow.nearestAny(slot0, slot1, slot4, slot5)
			end

			if slot9 then
				slot1.facing = (slot9.x or 0) >= (slot1.x or 0) and 1 or -1
				slot1._attackFacing = slot1.facing
			end

			slot7.spear = require("src.game.projectiles").chain_spear.launch(slot0, slot1, slot9, slot3, slot2)
		end

		if slot7.fired and slot7.spear and not slot7.spear.finished then
			slot1.anim.t = 0
			slot1.anim.frame = slot8
		end

		slot9 = slot2 and slot2.animations and slot2.animations[slot6.activeAnim or "attack2"]

		if slot1.anim.frame > (slot9 and slot9.frames or 6) then
			chainSpear.finish(slot1)
		end
	end
	chainSpear.onAnimation = chainSpearOnAnimation
	local function chainSpearBite(slot0, slot1, slot2, slot3)
		local slot4
		if not spellbladeVortex.targetable(slot0, slot1.owner, slot1.target, slot2) then
			return false
		end

		slot3(slot4, (slot1.atk or 0) * (slot1.dmgMul or 1.5), slot1.owner, nil, {
			chainSpear = true,
			basicAttack = false,
			battleSkillDamage = true,
			chainCast = slot1.chainCast or false,
			awakeningCast = slot1.awakeningCast
		})

		if slot1.bleed and lanceExtensionReachesHelper1(slot4) then
			chainSpear.bleed(slot1, slot4)
			require("src.game.awakening").bleedBurst(slot0, slot1.owner, slot4)
		end

		return true
	end
	chainSpear.bite = chainSpearBite
	local function chainSpearBleed(slot0, slot1)
		local slot2, slot3, slot4
		slot2 = slot0.bleed
		slot4 = slot1._bleed
		slot3 = math.max(1, math.floor((slot0.atk or 0) * slot0.bleed.mul + 0.5))

		if slot4 and (slot4.t or 0) < (slot4.dur or 3) then
			slot4.dur = slot4.awakeningCompressed and slot2.dur * 0.5 or slot2.dur
			slot4.t = 0

			if slot3 > (slot4.dmg or 0) then
				if slot4.awakeningCompressed then
					slot4.nextTick = math.min(slot4.nextTick or slot2.interval, slot2.interval)
					slot4.tickInterval = slot2.interval
					slot4.dur = slot2.dur
				end

				slot4.awakeningCompressed = nil
				slot4.chainCast = slot0.chainCast or false
				slot4.source = slot0.owner
				slot4.dmg = slot3
			end

			return slot4
		end

		slot1._bleed = {
			t = 0,
			dmg = slot3,
			dur = slot2.dur,
			tickInterval = slot2.interval,
			nextTick = slot2.interval,
			source = slot0.owner,
			chainCast = slot0.chainCast or false
		}

		return slot1._bleed
	end
	chainSpear.bleed = chainSpearBleed
	local function chainSpearDragGoal(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8
		if not spellbladeVortex.targetable(slot0, slot1.owner, slot1.target, slot2) or not arrowRain.pushable(slot3) then
			return nil
		end

		slot5 = (slot3.x or 0) - (slot4.x or 0)
		slot6 = (slot3.y or 0) - (slot4.y or 0)

		if math.sqrt(slot5 * slot5 + slot6 * slot6) <= (slot1.pullTo or chainSpear.PULL_TO) + 1 then
			return nil
		end

		return (slot4.x or 0) + slot5 / slot7 * slot8, (slot4.y or 0) + slot6 / slot7 * slot8
	end
	chainSpear.dragGoal = chainSpearDragGoal
	local function chainSpearSeize(slot0, slot1, slot2)
		slot0._chainSpearDrag = {
			age = 0,
			t = 0,
			spear = slot1,
			dur = slot2
		}
		slot0._kb = nil

		collisionDrive.interrupt(slot0)
	end
	chainSpear.seize = chainSpearSeize
	local function chainSpearRelease(slot0, slot1)
		local slot2
		slot2 = slot0 and slot0._chainSpearDrag

		if slot2 and (not slot1 or slot2.spear == slot1) then
			slot0._chainSpearDrag = nil

			if (slot0.stunT or 0) <= 0 and not slot0._casting then
				slot0._suppressAttack = false
			end
		end
	end
	chainSpear.release = chainSpearRelease
	local function chainSpearTick(slot0, slot1)
		local slot2
		slot2 = slot0._chainSpearDrag

		if not slot2 then
			return
		end

		slot2.age = slot2.age + math.max(0, slot1 or 0)

		if slot2.spear.finished or slot2.age > slot2.dur + 0.5 or not lanceExtensionReachesHelper1(slot0) then
			chainSpear.release(slot0)
		end
	end
	chainSpear.tick = chainSpearTick
	local function chainSpearDragLift(slot0, slot1)
		local slot2, slot3
		if not (slot0 and slot0._chainSpearDrag) then
			return 0
		end

		slot2 = slot0._chainSpearDrag
		slot3 = math.max(0, math.min(1, slot2.t / math.max(0.001, slot2.dur)))

		return 4 * slot3 * (1 - slot3) * chainSpear.LIFT * (slot1 or 1)
	end
	chainSpear.dragLift = chainSpearDragLift
end

do -- chainSnipe
	chainSnipe = {}
	local function chainSnipeMarkHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 1) > 0 and not slot0._venomMawSwallowed
	end
	chainSnipe.canCast = chainSpear.canAct
	chainSnipe.targetable = spellbladeVortex.targetable
	local function chainSnipeRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	chainSnipe.runtime = chainSnipeRuntime
	local function chainSnipeMaxShots(slot0)
		local slot1, slot2
		slot1 = chainSnipe.runtime(slot0)
		slot2 = tonumber(slot1.maxTargets)

		if slot2 then
			return slot2
		end

		slot2 = slot1.shotMuls

		if slot2 then
			return #slot2
		end

		return 2
	end
	chainSnipe.maxShots = chainSnipeMaxShots
	local function riftArsenalInRangeHelper1(slot0, slot1, slot2)
		return slot2 and slot2(slot0, slot1) or ((slot1.x or 0) - (slot0.x or 0))^2 + ((slot1.y or 0) - (slot0.y or 0))^2
	end
	local function chainSnipeEngaged(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot7, slot8, slot9
		slot4 = tonumber(slot1.distance) or 200
		slot5 = ipairs
		slot7 = slot0.enemies or {}

		for slot8, slot9 in slot5(slot7) do
			if spellbladeVortex.targetable(slot0, slot1, slot9, slot2) and require("src.game.awakening").skillMetric(slot1, slot9, riftArsenalInRangeHelper1(slot1, slot9, slot3)) <= slot4 * slot4 then
				return true
			end
		end

		return false
	end
	chainSnipe.engaged = chainSnipeEngaged
	local function chainSnipeWeakest(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13, slot14
		slot5, slot6, slot7 = nil
		slot8 = ipairs
		slot10 = slot0.enemies or {}

		for slot11, slot12 in slot8(slot10) do
			if spellbladeVortex.targetable(slot0, slot1, slot12, slot2) and (not slot4 or not slot4[slot12]) then
				slot13 = tonumber(slot12.hp) or 0
				slot14 = riftArsenalInRangeHelper1(slot1, slot12, slot3)

				if not slot5 or slot13 < slot6 or slot13 == slot6 and slot14 < slot7 then
					slot7 = slot14
					slot6 = slot13
					slot5 = slot12
				end
			end
		end

		return slot5
	end
	chainSnipe.weakest = chainSnipeWeakest
	local function chainSnipeOnAnimationHelper1(slot0, slot1)
		if not slot1 then
			return
		end

		slot0.facing = (slot1.x or 0) >= (slot0.x or 0) and 1 or -1
		slot0._attackFacing = slot0.facing
	end
	local function spellEchoUpdateCastHelper1(slot0, slot1, slot2)
		slot0._suppressAttack = true
		slot0._casting = true
		slot0._forceAnimT = math.max(0.2, (slot2 or 0) + 0.1)
		slot0._forceAnim = slot1.activeAnim or "attack2"
	end
	local function chainSnipeFinish(slot0)
		local slot1, slot2
		slot1 = slot0.skill
		slot2 = slot1 and slot1.snipeCast
		if slot0.skill and slot1.snipeCast and slot2.fx then
			slot2.fx.finished = true
		end

		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.targetRef = nil
		slot1.snipeCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	chainSnipe.finish = chainSnipeFinish
	local function chainSnipeMark(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6
		slot3 = slot2.fx

		if not slot3 then
			return
		end

		slot4 = slot2.target
		slot3.mx, slot3.my = require("src.game.projectiles").chain_snipe.muzzle(slot0, slot1)

		if slot4 and chainSnipeMarkHelper1(slot4) then
			slot5 = require("src.game.projectiles").spellblade_vortex
			slot3.tx, slot3.ty = slot5.targetPoint(slot0, slot4)
			slot6 = slot5.targetCover(slot0, slot4, slot3.cover)
			slot3.cover = slot6
			slot3.th = slot6 and slot6.half or 12
		end

		slot3.from = slot2.from
		slot3.aimAt = slot2.aimAt
		slot3.fired = slot2.fired
		slot3.phase = slot2.phase
		slot3.shot = slot2.shot
		slot3.bullet = slot2.bullet
	end
	chainSnipe.mark = chainSnipeMark
	local function chainSnipeUpdateCastHelper1(slot0, slot1, slot2, slot3)
		local slot4, slot5
		slot2.phase = "aim"
		slot2.bullet = nil
		slot2.fired = false
		slot2.target = slot3
		slot2.aimAt = slot2.fx and slot2.fx.t or 0
		slot1.skill.targetRef = slot3
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1

		chainSnipeOnAnimationHelper1(slot1, slot3)

		if chainSnipe.runtime(slot1).chargeSound and slot0 then
			slot5, slot2.chargeVoice = require("src.audio.procedural_audio").playSkillSound(slot0.assets, slot0.ui, slot4)
		end
	end
	local function chainSnipeUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9
		slot5 = slot1.skill

		if not chainSnipe.canCast(slot1) then
			if slot5.state == "active" then
				chainSnipe.finish(slot1)
			end

			return
		end

		slot6 = slot5.activeAnim or "attack2"

		if slot5.state == "active" then
			if not slot5.snipeCast or not slot1.anim or slot1.anim.name ~= slot6 then
				chainSnipe.finish(slot1)

				return
			end

			spellEchoUpdateCastHelper1(slot1, slot5, slot2)
			chainSnipe.mark(slot0, slot1, slot7)

			if slot7.phase ~= "wait" then
				return
			end

			if slot7.bullet and not slot8.finished and slot8.state == "flight" then
				return
			end

			if slot8 and slot8.killed and slot7.shot < chainSnipe.maxShots(slot1) and chainSnipe.weakest(slot0, slot1, slot3, slot4, slot7.hit) then
				slot7.from = {
					x = slot8.hitX or slot8.x,
					y = slot8.hitY or slot8.y
				}
				slot7.shot = slot7.shot + 1

				chainSnipeUpdateCastHelper1(slot0, slot1, slot7, slot9)

				return
			end

			chainSnipe.finish(slot1)

			return
		end

		slot5.cdT = math.min(slot5.cd or 7, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 7) then
			return
		end

		slot5.ready = true

		if not slot1.anim or not chainSnipe.engaged(slot0, slot1, slot3, slot4) then
			return
		end

		if not chainSnipe.weakest(slot0, slot1, slot3, slot4) then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot8 = {
			shot = 1,
			hit = {}
		}
		slot5.snipeCast = slot8
		slot8.fx = {
			kind = "chain_snipe_cast",
			t = 0,
			dur = math.huge,
			owner = slot1,
			cast = slot8,
			style = chainSnipe.runtime(slot1).style,
			pixel = math.max(1, math.floor(require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32 + 0.5))
		}
		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot8.fx
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingWarriorHit = nil

		spellEchoUpdateCastHelper1(slot1, slot5, slot2)

		slot1.anim.name = slot6
		slot1.anim._desynced = true

		chainSnipeUpdateCastHelper1(slot0, slot1, slot8, slot7)
		chainSnipe.mark(slot0, slot1, slot8)
	end
	chainSnipe.updateCast = chainSnipeUpdateCast
	local function chainSnipeOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot10, slot11, slot12
		slot6 = slot1.skill
		slot7 = slot6 and slot6.snipeCast

		if not slot7 then
			return
		end

		slot8 = slot6.activeAnim or "attack2"

		if not chainSnipe.canCast(slot1) or not slot1.anim or slot1.anim.name ~= slot8 then
			chainSnipe.finish(slot1)

			return
		end

		slot9 = slot6.releaseFrame or 5

		if not slot7.fired and slot9 <= (slot1.anim.frame or 1) then
			slot1.anim.t = 0
			slot1.anim.frame = slot9
			slot7.fired = true

			if not chainSnipe.targetable(slot0, slot1, slot7.target, slot4) or slot7.hit[slot10] then
				slot10 = chainSnipe.weakest(slot0, slot1, slot4, slot5, slot7.hit)
			end

			chainSnipeOnAnimationHelper1(slot1, slot10)

			slot7.target = slot10

			if slot10 then
				slot7.hit[slot10] = true
			end

			slot7.bullet = require("src.game.projectiles").chain_snipe.launch(slot0, slot1, slot10, slot3, slot2, slot7.shot)
			slot11 = require("src.audio.procedural_audio")

			slot11.stopSkillSound(slot7.chargeVoice)

			slot7.chargeVoice = nil

			slot11.playSkillSound(slot0.assets, slot0.ui, chainSnipe.runtime(slot1).shotSound)

			slot12 = slot7.fx

			if slot7.bullet and slot12 and slot12.ty and slot12.th then
				slot7.bullet.aimTop = slot12.ty - math.max(10, slot12.th)
			end
		end

		slot10 = slot2 and slot2.animations and slot2.animations[slot8]
		slot11 = slot10 and slot10.frames or 8

		if slot7.fired and slot11 < slot1.anim.frame then
			slot1.anim.t = 0
			slot1.anim.frame = slot11
			slot7.phase = "wait"
		end
	end
	chainSnipe.onAnimation = chainSnipeOnAnimation
	local function chainSnipeStrike(slot0, slot1, slot2, slot3)
		local slot4
		if not spellbladeVortex.targetable(slot0, slot1.owner, slot1.target, slot2) then
			return false
		end

		slot3(slot4, (slot1.atk or 0) * (slot1.dmgMul or 2.4), slot1.owner, nil, {
			basicAttack = false,
			battleSkillDamage = true,
			chainSnipe = true,
			chainCast = slot1.chainCast or false,
			awakeningCast = slot1.awakeningCast
		})

		slot1.killed = not chainSnipeMarkHelper1(slot4)

		if slot1.killed then
			require("src.game.awakening").snipeKill(slot1.owner)
		end

		return true
	end
	chainSnipe.strike = chainSnipeStrike
end

do -- riftArsenal
	riftArsenal = { GAP = 0.12, SINK = 0.2, HOLD = 0.06, TURN = 0.18, CLOSE_FRAME = 0.05, RIFT_CLOSE = 0.2, RANGE = 170, EMERGE = 0.28, SPEAR_FRAME = 0.07, RIFT_OPEN = 0.24, RIFT_FRAME = 0.06, SPEAR_BOTTOM = 28, RIFT_Y = -30 }
	local function abyssalRayTargetableHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 1) > 0 and not slot0._venomMawSwallowed
	end
	local function spellEchoChargeHelper1()
		return require("src.game.projectiles").spellblade_vortex
	end
	riftArsenal.canCast = chainSpear.canAct
	riftArsenal.targetable = spellbladeVortex.targetable
	riftArsenal.open = setmetatable({}, { __mode = "k" })
	local function riftArsenalRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	riftArsenal.runtime = riftArsenalRuntime
	local function chainSpearFarthestHelper1(slot0, slot1, slot2)
		return slot2 and slot2(slot0, slot1) or ((slot1.x or 0) - (slot0.x or 0))^2 + ((slot1.y or 0) - (slot0.y or 0))^2
	end
	local function riftArsenalRange(slot0)
		return tonumber(slot0.skill and slot0.skill.range) or riftArsenal.RANGE
	end
	riftArsenal.range = riftArsenalRange
	local function riftArsenalInRange(slot0, slot1, slot2, slot3, slot4)
		local slot5
		if not spellbladeVortex.targetable(slot0, slot1, slot2, slot3) then
			return false
		end

		slot5 = riftArsenal.range(slot1)

		return require("src.game.awakening").skillMetric(slot1, slot2, chainSpearFarthestHelper1(slot1, slot2, slot4)) <= slot5 * slot5
	end
	riftArsenal.inRange = riftArsenalInRange
	local function riftArsenalNearest(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot8, slot9, slot10, slot11
		slot4, slot5 = nil
		slot6 = ipairs
		slot8 = slot0.enemies or {}

		for slot9, slot10 in slot6(slot8) do
			if riftArsenal.inRange(slot0, slot1, slot10, slot2, slot3) then
				slot11 = chainSpearFarthestHelper1(slot1, slot10, slot3)

				if not slot5 or slot11 < slot5 then
					slot5 = slot11
					slot4 = slot10
				end
			end
		end

		return slot4
	end
	riftArsenal.nearest = riftArsenalNearest
	local function riftArsenalIsOpen(slot0, slot1)
		local slot2, slot4, slot5, slot6
		if not slot1 or slot1.finished then
			return false
		end

		slot2 = ipairs
		slot4 = slot0.vfx or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6 == slot1 then
				return true
			end
		end

		return false
	end
	riftArsenal.isOpen = riftArsenalIsOpen
	local function riftArsenalUpdateCastHelper1(slot0, slot1, slot2)
		slot0._suppressAttack = true
		slot0._casting = true
		slot0._forceAnimT = math.max(0.2, (slot2 or 0) + 0.1)
		slot0._forceAnim = slot1.activeAnim or "attack2"
	end
	riftArsenal.CHARGE_AFTER = 0.7
	local function riftArsenalChargeTipHelper1(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot13, slot14, slot15, slot19, slot20, slot21, slot22, slot23
		slot3 = slot0.quads and slot0.quads[slot1]

		if not slot3 or not slot3[math.max(1, math.min(#slot3, slot2 or 1))] or not slot0.imageData then
			return nil
		end

		slot5, slot6, slot7, slot8 = slot4:getViewport()
		slot0._riftTips = slot0._riftTips or {}

		if slot0._riftTips[slot5 .. ":" .. slot6] == nil then
			slot0._riftTips[slot9] = false

			for slot13 = 0, slot8 - 1 do
				slot14, slot15 = nil

				for slot19 = 0, slot7 - 1 do
					slot20, slot21, slot22, slot23 = slot0.imageData:getPixel(slot5 + slot19, slot6 + slot13)

					if slot23 > 0 then
						slot14 = slot14 or slot19
						slot15 = slot19
					end
				end

				if slot14 then
					slot0._riftTips[slot9] = {
						(slot14 + slot15 + 1) * 0.5,
						slot13 + 0.5
					}

					break
				end
			end
		end

		return slot0._riftTips[slot9] or nil
	end
	local function riftArsenalChargeTip(slot0, slot1, slot2)
		local slot3, slot4
		if not slot2 or not slot1.anim then
			return
		end

		slot3 = slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1)

		if not (slot3 and riftArsenalChargeTipHelper1(slot3, slot1.anim.name, slot1.anim.frame)) then
			return
		end

		slot2.tipX, slot2.tipY = spellEchoChargeHelper1().spritePoint(slot0, slot1, slot3, slot4[1], slot4[2], false, true)
		slot2.texel = math.max(1, math.abs(spellEchoChargeHelper1().spritePoint(slot0, slot1, slot3, slot4[1] + 1, slot4[2], false, true) - slot2.tipX))
		slot2.frame = slot1.anim.frame
	end
	riftArsenal.chargeTip = riftArsenalChargeTip
	local function riftArsenalFinish(slot0)
		local slot1, slot2
		slot1 = slot0.skill
		slot2 = slot1 and slot1.riftCast and slot1.riftCast.fx
		if slot0.skill.riftCast and slot1.riftCast.fx and not slot2.openAt then
			slot2.finished = true
		end

		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.targetRef = nil
		slot1.riftCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	riftArsenal.finish = riftArsenalFinish
	local function riftArsenalUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9
		slot5 = slot1.skill

		if not riftArsenal.canCast(slot1) then
			if slot5.state == "active" then
				riftArsenal.finish(slot1)
			end

			return
		end

		slot6 = slot5.activeAnim or "attack2"

		if slot5.state == "active" then
			if not slot5.riftCast or not slot1.anim or slot1.anim.name ~= slot6 then
				riftArsenal.finish(slot1)

				return
			end

			riftArsenalUpdateCastHelper1(slot1, slot5, slot2)

			if not slot5.riftCast.opened then
				riftArsenal.chargeTip(slot0, slot1, slot5.riftCast.fx)
			end

			return
		end

		slot5.cdT = math.min(slot5.cd or 7, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 7) then
			return
		end

		slot5.ready = true

		if riftArsenal.isOpen(slot0, slot5.rift) then
			return
		end

		slot5.rift = nil

		if not slot1.anim then
			return
		end

		if not riftArsenal.nearest(slot0, slot1, slot3, slot4) then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot8 = riftArsenal.runtime(slot1)
		slot9 = {
			kind = "rift_arsenal_charge",
			t = 0,
			dur = math.huge,
			owner = slot1,
			style = slot8.style,
			sheet = slot8.sheet,
			riftSheet = slot8.riftSheet
		}
		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot9
		slot5.riftCast = {
			target = slot7,
			fx = slot9
		}
		slot5.targetRef = slot7
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingWarriorHit = nil
		slot1._pendingSpearHit = nil

		riftArsenalUpdateCastHelper1(slot1, slot5, slot2)

		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot6
		slot1.anim._desynced = true
		slot1.facing = (slot7.x or 0) >= (slot1.x or 0) and 1 or -1
		slot1._attackFacing = slot1.facing

		riftArsenal.chargeTip(slot0, slot1, slot9)
	end
	riftArsenal.updateCast = riftArsenalUpdateCast
	local function riftArsenalPlace(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7
		if not abyssalRayTargetableHelper1(slot1.owner) then
			return
		end

		if not (slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot2) or slot1.asset) then
			return
		end

		slot1.asset = slot3
		slot4 = slot3.bounds and slot3.bounds.idle and slot3.bounds.idle[1]
		slot5 = slot4 and slot4.x + slot4.w * 0.5 or (slot3.frameW or 32) * 0.5
		slot6 = (slot4 and slot4.y or 0) + riftArsenal.RIFT_Y + 16 - (riftArsenal.spearBottom(slot1.sheet) - riftArsenal.SPEAR_BOTTOM)
		slot7, slot1.y = spellEchoChargeHelper1().spritePoint(slot0, slot2, slot3, slot5, slot6, false, true)
		slot1.texel = math.max(1, math.abs(spellEchoChargeHelper1().spritePoint(slot0, slot2, slot3, slot5 + 1, slot6, false, true) - slot7))
		slot1.x = slot7
	end
	riftArsenal.place = riftArsenalPlace
	local function riftArsenalSpearBottom(slot0)
		local slot1, slot2
		slot1 = require("src.game.projectiles").rift_spear.geometry(slot0)

		if slot1 then
			slot2 = slot1.boxes[slot1.frames].y1

			if slot2 then
				return slot2
			end
		end

		return riftArsenal.SPEAR_BOTTOM
	end
	riftArsenal.spearBottom = riftArsenalSpearBottom
	local function riftArsenalTiming(slot0)
		local slot1, slot2, slot3
		if slot0.openT then
			return slot0
		end

		slot1 = require("src.game.projectiles").rift_spear
		slot2 = slot1.geometry(slot0.riftSheet)
		slot0.riftFrames = slot2 and slot2.frames or 4
		slot3 = slot1.geometry(slot0.sheet)
		slot0.spearFrames = slot3 and slot3.frames or 4
		slot0.emergeT = slot0.spearFrames * riftArsenal.SPEAR_FRAME
		slot0.openT = slot0.riftFrames * riftArsenal.RIFT_FRAME
		slot0.closeT = slot0.riftFrames * riftArsenal.CLOSE_FRAME

		return slot0
	end
	riftArsenal.timing = riftArsenalTiming
	local function riftArsenalPivot(slot0)
		local slot1, slot2
		slot1 = slot0.texel or 2
		slot2 = require("src.game.projectiles").rift_spear.geometry(slot0.sheet)

		return (slot0.x or 0) + ((slot2 and slot2.pivotX or 16.5) - 16) * slot1, (slot0.y or 0) + ((slot2 and slot2.pivotY or 16.5) - 16) * slot1
	end
	riftArsenal.pivot = riftArsenalPivot
	local function riftArsenalOpenRift(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6
		slot5 = riftArsenal.runtime(slot1)
		slot6 = {
			state = "open",
			drawn = 0,
			t = 0,
			nextAt = 0,
			extra = 0,
			kind = "rift_arsenal",
			dur = math.huge,
			owner = slot1,
			bf = slot0,
			window = tonumber(slot5.duration) or 4,
			queue = {
				tonumber(slot5.dmgMul) or 1.8
			},
			maxExtra = tonumber(slot5.maxExtra) or 2,
			extraMul = tonumber(slot5.extraDmgMul) or 1,
			throws = {},
			pulses = {},
			atk = slot3,
			metric = slot4,
			asset = slot2,
			style = slot5.style,
			impact = tonumber(slot5.impactTime),
			sheet = slot5.sheet or require("src.game.projectiles").rift_spear.SHEET,
			riftSheet = slot5.riftSheet,
			pixel = math.max(1, math.floor(spellEchoChargeHelper1().drawSize(slot0) / 32 + 0.5)),
			chainCast = require("src.game.combat").chain_casting.capture(slot1),
			awakeningCast = slot1._awakening and slot1._awakening.cast
		}

		riftArsenal.timing(slot6)
		riftArsenal.place(slot0, slot6)

		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot6
		riftArsenal.open[slot6] = true

		return slot6
	end
	riftArsenal.openRift = riftArsenalOpenRift
	local function riftArsenalOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9
		slot6 = slot1.skill
		slot7 = slot6 and slot6.riftCast

		if not slot7 then
			return
		end

		slot8 = slot6.activeAnim or "attack2"

		if not riftArsenal.canCast(slot1) or not slot1.anim or slot1.anim.name ~= slot8 then
			riftArsenal.finish(slot1)

			return
		end

		if not slot7.opened and (slot1.anim.frame or 1) >= (slot6.releaseFrame or 6) then
			slot7.opened = true

			riftArsenal.chargeTip(slot0, slot1, slot7.fx)

			slot6.rift = riftArsenal.openRift(slot0, slot1, slot2, slot3, slot5)

			slot9 = slot7.fx

			if slot9 then
				slot9.dur = (slot9.t or 0) + riftArsenal.CHARGE_AFTER
				slot9.openAt = slot9.t or 0
				slot9.texel = slot6.rift.texel
				slot9.riftY = slot6.rift.y
				slot9.riftX = slot6.rift.x
			end
		end

		slot9 = slot2 and slot2.animations and slot2.animations[slot8]

		if slot1.anim.frame > (slot9 and slot9.frames or 8) then
			riftArsenal.finish(slot1)
		end
	end
	riftArsenal.onAnimation = riftArsenalOnAnimation
	local function riftArsenalAllyCastHelper1(slot0)
		return slot0.isSummon or slot0.isClone or slot0.isShadowMinion or slot0.isFireSpirit or slot0.isFlameSpirit or slot0.isHusk or slot0.isUndyingSoul or slot0._itemOwner
	end
	local function riftArsenalAllyCast(slot0)
		local slot1, slot2, slot6, slot7, slot8, slot10, slot11, slot12
		if not slot0 or slot0.side ~= "ally" or riftArsenalAllyCastHelper1(slot0) or slot0._spellEchoActive then
			return
		end

		if not slot0.skill or slot1.state == "active" or slot1.state == "casting" or slot1.state == "precast" then
			return
		end

		if not slot0.primarySkillDef or slot2.activationType ~= "active" then
			return
		end

		for slot6 in pairs(riftArsenal.open) do
			if slot6.finished or slot6.state ~= "open" then
				riftArsenal.open[slot6] = nil
			elseif slot6.owner ~= slot0 and (slot6.t or 0) < slot6.window and slot6.extra < slot6.maxExtra then
				slot7 = false
				slot8 = ipairs
				slot10 = slot6.bf and slot6.bf.allies or {}

				for slot11, slot12 in slot8(slot10) do
					if slot12 == slot0 then
						slot7 = true

						break
					end
				end

				if slot7 then
					slot6.extra = slot6.extra + 1
					slot6.queue[#slot6.queue + 1] = slot6.extraMul
					slot6.awakeningCasters = slot6.awakeningCasters or {}
					slot6.awakeningCasters[#slot6.queue] = slot0
					slot6.pulses[#slot6.pulses + 1] = slot6.t or 0
				end
			end
		end
	end
	riftArsenal.allyCast = riftArsenalAllyCast
	local function riftArsenalUpdateRiftHelper1(slot0)
		return (slot0 + math.pi) % (2 * math.pi) - math.pi
	end
	local function riftArsenalUpdateRiftHelper2(slot0)
		slot0 = math.max(0, math.min(1, slot0))

		return slot0 * slot0 * (3 - 2 * slot0)
	end
	local function riftArsenalUpdateRiftHelper3(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6
		slot3, slot4 = riftArsenal.pivot(slot1)
		slot5, slot6 = spellEchoChargeHelper1().targetPoint(slot0, slot2)

		return math.atan2(slot6 - slot4, slot5 - slot3)
	end
	local function riftArsenalUpdateRiftHelper4(slot0, slot1, slot2, slot3, slot4)
		slot2.turnAt = slot4
		slot2.from = slot2.angle
		slot2.phase = "turn"
		slot2.target = slot3
	end
	local function riftArsenalUpdateRiftHelper5(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12
		if not riftArsenal.targetable(slot0, slot1.owner, slot2.target, slot4) then
			if not riftArsenal.nearest(slot0, slot5, slot4, slot1.metric) then
				slot2.target = nil
				slot2.phase = "wait"

				return
			end

			riftArsenalUpdateRiftHelper4(slot0, slot1, slot2, slot6, slot3)

			return
		end

		slot2.angle = riftArsenalUpdateRiftHelper3(slot0, slot1, slot6)
		slot7, slot8 = riftArsenal.pivot(slot1)
		slot9 = math.cos(slot2.angle)
		slot10 = math.sin(slot2.angle)

		require("src.game.projectiles").rift_spear.spawn(slot0, slot5, slot6, slot1.atk, slot7, slot8, slot9, slot10, slot2.mul, slot2.shot, slot1)

		slot11, slot12 = spellEchoChargeHelper1().targetPoint(slot0, slot6)
		slot1.throws[#slot1.throws + 1] = {
			at = slot3,
			x = slot7,
			y = slot8,
			dx = slot9,
			dy = slot10,
			tx = slot11,
			ty = slot12,
			shot = slot2.shot
		}
		slot1.nextAt = slot3 + riftArsenal.GAP
		slot1.spear = nil
	end
	local function riftArsenalUpdateRiftHelper6(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8
		slot5 = slot1.owner

		if slot2.phase == "emerge" then
			if slot3 - slot2.at < (slot1.emergeT or riftArsenal.EMERGE) then
				return
			end

			slot2.phase = "wait"
		end

		if slot2.phase == "wait" then
			slot6 = riftArsenal.nearest(slot0, slot5, slot4, slot1.metric)

			if slot2.caster and require("src.game.awakening").param(slot5, "S25", "extra_spear_damage_bonus_pct") > 0 then
				slot7 = slot2.caster.skill and slot2.caster.skill.targetRef or slot2.caster.target or slot2.caster._target

				if require("src.data.skill").isTimedAttackSkill(slot2.caster.primarySkillDef) and slot7 and slot7.side and slot7.side ~= slot5.side and riftArsenal.targetable(slot0, slot5, slot7, slot4) and riftArsenal.inRange(slot0, slot5, slot7, slot4, slot1.metric) then
					slot6 = slot7
				end
			end

			if slot6 then
				riftArsenalUpdateRiftHelper4(slot0, slot1, slot2, slot6, slot3)
			end

			return
		end

		if slot2.phase == "turn" or slot2.phase == "hold" then
			slot6 = slot2.target

			if not riftArsenal.targetable(slot0, slot5, slot2.target, slot4) then
				if not riftArsenal.nearest(slot0, slot5, slot4, slot1.metric) then
					slot2.target = nil
					slot2.phase = "wait"

					return
				end

				riftArsenalUpdateRiftHelper4(slot0, slot1, slot2, slot6, slot3)
			end

			slot7 = riftArsenalUpdateRiftHelper3(slot0, slot1, slot6)

			if slot2.phase ~= "turn" then
				slot2.angle = slot7

				if riftArsenal.HOLD <= slot3 - slot2.holdAt then
					riftArsenalUpdateRiftHelper5(slot0, slot1, slot2, slot3, slot4)
				end
			else
				slot8 = (slot3 - slot2.turnAt) / riftArsenal.TURN
				slot2.angle = slot2.from + riftArsenalUpdateRiftHelper1(slot7 - slot2.from) * riftArsenalUpdateRiftHelper2(slot8)

				if slot8 >= 1 then
					slot2.holdAt = slot3
					slot2.phase = "hold"
					slot2.angle = slot7
				end
			end
		end
	end
	local function riftArsenalClose(slot0, slot1)
		local slot2
		if slot0.state == "closing" then
			return
		end

		slot2 = slot0.spear
		slot1 = slot1 or slot0.t or 0
		slot0.closeAt = slot1
		slot0.state = "closing"
		slot0.closeFrom = slot2 and slot2.phase == "sink" and slot2.at + riftArsenal.SINK or slot1
		slot0.queue = {}
		riftArsenal.open[slot0] = nil
	end
	riftArsenal.close = riftArsenalClose
	local function riftArsenalUpdateRift(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot11, slot12
		if slot1.finished then
			return
		end

		slot1.bf = slot0
		slot4 = slot1.t or 0
		slot5 = slot1.owner

		riftArsenal.place(slot0, slot1)

		if slot1.state == "open" then
			if not not abyssalRayTargetableHelper1(slot5) then
				if not slot1.spear and #slot1.queue > 0 and (slot1.openT or riftArsenal.RIFT_OPEN) <= slot4 and slot1.nextAt <= slot4 then
					slot1.drawn = slot1.drawn + 1
					slot6 = {
						phase = "emerge",
						at = slot4,
						mul = table.remove(slot1.queue, 1),
						shot = slot1.drawn,
						angle = math.pi / 2
					}

					if slot1.awakeningCasters then
						slot6.caster = slot1.awakeningCasters[1]
						slot7 = {}

						for slot11, slot12 in pairs(slot1.awakeningCasters) do
							if slot11 > 1 then
								slot7[slot11 - 1] = slot12
							end
						end

						slot1.awakeningCasters = slot7
					end

					slot1.spear = slot6
				end

				if slot6 then
					riftArsenalUpdateRiftHelper6(slot0, slot1, slot6, slot4, slot2)
				end

				if slot1.window <= slot4 then
					if slot1.spear and slot6.phase == "wait" then
						slot6.at = slot4
						slot6.phase = "sink"

						riftArsenal.close(slot1, slot4)
					elseif not slot6 and #slot1.queue == 0 then
						riftArsenal.close(slot1, slot4)
					end
				end
			else
				if slot1.spear then
					slot1.spear.at = slot4
					slot1.spear.phase = "sink"
				end

				riftArsenal.close(slot1, slot4)
			end
		end

		if slot1.spear and slot6.phase == "sink" and riftArsenal.SINK <= slot4 - slot6.at then
			slot1.spear = nil
		end

		if slot1.state == "closing" and not slot1.spear and slot4 >= (slot1.closeFrom or slot4) + (slot1.closeT or riftArsenal.RIFT_CLOSE) then
			slot1.finished = true
		end
	end
	riftArsenal.updateRift = riftArsenalUpdateRift
	local function riftArsenalStrike(slot0, slot1, slot2, slot3)
		local slot4
		if not spellbladeVortex.targetable(slot0, slot1.owner, slot1.target, slot2) then
			return false
		end

		slot3(slot4, (slot1.atk or 0) * (slot1.mul or 1.8), slot1.owner, nil, {
			riftArsenal = true,
			basicAttack = false,
			battleSkillDamage = true,
			awakeningFirstSpear = (slot1.shot or 1) == 1,
			awakeningExtraSpear = (slot1.shot or 1) > 1,
			chainCast = slot1.chainCast or false,
			awakeningCast = slot1.awakeningCast
		})

		slot1.killed = not abyssalRayTargetableHelper1(slot4)

		return true
	end
	riftArsenal.strike = riftArsenalStrike
end

do -- spectralRush
	spectralRush = { RANGE = 150, PATH_HALF = 16, PUSH_HOP = 2, PUSH_DUR = 0.25, PUSH = 18, HUSK_IDLE = 0.24 }
	spectralRush.canAct = chainSpear.canAct
	spectralRush.targetable = spellbladeVortex.targetable
	local function chainSnipeEngagedHelper1(slot0, slot1, slot2)
		return slot2 and slot2(slot0, slot1) or ((slot1.x or 0) - (slot0.x or 0))^2 + ((slot1.y or 0) - (slot0.y or 0))^2
	end
	local function spectralRushRange(slot0)
		return tonumber(slot0.skill and slot0.skill.range) or spectralRush.RANGE
	end
	spectralRush.range = spectralRushRange
	local function spectralRushInRange(slot0, slot1, slot2, slot3, slot4)
		local slot5
		if not spellbladeVortex.targetable(slot0, slot1, slot2, slot3) then
			return false
		end

		slot5 = spectralRush.range(slot1)

		return require("src.game.awakening").skillMetric(slot1, slot2, chainSnipeEngagedHelper1(slot1, slot2, slot4)) <= slot5 * slot5
	end
	spectralRush.inRange = spectralRushInRange
	local function spectralRushLineCount(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot13, slot14, slot15, slot16, slot17, slot18
		slot4 = slot1.x or 0
		slot5 = slot1.y or 0
		slot6 = slot4 - (slot2.x or 0)
		slot7 = slot5 - (slot2.y or 0)
		slot8 = math.sqrt(slot6 * slot6 + slot7 * slot7)

		if slot8 < 1e-06 then
			return 1
		end

		slot6 = slot6 / slot8
		slot7 = slot7 / slot8
		slot9 = require("src.game.projectiles").spectral_rush.REACH
		slot10 = 0
		slot11 = ipairs
		slot13 = slot0.enemies or {}

		for slot14, slot15 in slot11(slot13) do
			slot16 = (slot15.x or 0) - slot4
			slot17 = (slot15.y or 0) - slot5
			slot18 = slot16 * slot6 + slot17 * slot7

			if spellbladeVortex.targetable(slot0, slot1, slot15, slot3) and slot18 >= 0 and slot18 <= slot9 and math.abs(slot16 * slot7 - slot17 * slot6) <= spectralRush.PATH_HALF then
				slot10 = slot10 + 1
			end
		end

		return slot10
	end
	spectralRush.lineCount = spectralRushLineCount
	local function spectralRushAim(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot9, slot10, slot11, slot12, slot13
		slot4, slot5, slot6 = nil
		slot7 = ipairs
		slot9 = slot0.enemies or {}

		for slot10, slot11 in slot7(slot9) do
			if spectralRush.inRange(slot0, slot1, slot11, slot2, slot3) then
				slot12 = spectralRush.lineCount(slot0, slot1, slot11, slot2)
				slot13 = chainSnipeEngagedHelper1(slot1, slot11, slot3)

				if not slot4 or slot5 < slot12 or slot12 == slot5 and slot13 < slot6 then
					slot6 = slot13
					slot5 = slot12
					slot4 = slot11
				end
			end
		end

		return slot4
	end
	spectralRush.aim = spectralRushAim
	local function spectralRushFinish(slot0)
		local slot1
		slot1 = slot0.skill
		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.targetRef = nil
		slot1.wraithCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil

		if slot0.anim and slot0.anim.reverse then
			slot0.anim.reverse = nil
		end
	end
	spectralRush.finish = spectralRushFinish
	local function spectralRushMerge(slot0, slot1)
		local slot2, slot3
		slot2 = slot0.skill
		slot3 = slot2.wraithCast
		slot3.mergeDur = slot1 * (slot2.animationSpeed or 0.1)
		slot3.mergeT = 0
		slot3.phase = "merge"
		slot0.anim.reverse = true
		slot0.anim.t = 0
		slot0.anim.frame = slot1
		slot0.anim.name = slot2.activeAnim or "attack2"
	end
	spectralRush.merge = spectralRushMerge
	local function spectralRushUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8
		slot5 = slot1.skill

		if not spectralRush.canAct(slot1) then
			if slot5.state == "active" then
				spectralRush.finish(slot1)
			end

			return
		end

		if slot5.state == "active" then
			slot7 = slot5.activeAnim or "attack2"

			if not slot5.wraithCast or not slot1.anim then
				spectralRush.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1.facing = slot6.facing

			if slot6.phase == "emerge" then
				if slot1.anim.name ~= slot7 then
					spectralRush.finish(slot1)

					return
				end

				slot6.chargeT = (slot6.chargeT or 0) + slot2
			elseif slot6.phase == "hollow" then
				slot8 = slot6.wraith

				if slot1.anim.name ~= "idle" then
					slot1.anim.reverse = nil
					slot1.anim.t = 0
					slot1.anim.frame = 1
					slot1.anim.name = "idle"
				end

				if not slot8 or slot8.merged or slot8.finished then
					spectralRush.merge(slot1, 3)
				elseif slot8.arriveT and slot8.arriveT - (slot8.t or 0) <= (slot5.animationSpeed or 0.1) + 1e-09 then
					spectralRush.merge(slot1, 4)
				end
			elseif slot6.phase == "merge" then
				if slot1.anim.name ~= slot7 then
					slot1.anim.t = 0
					slot1.anim.frame = 1
					slot1.anim.name = slot7
				end

				slot1.anim.reverse = true
				slot6.mergeT = slot6.mergeT + slot2

				if slot6.mergeT >= slot6.mergeDur - 1e-09 then
					spectralRush.finish(slot1)

					slot1.anim.t = 0
					slot1.anim.frame = 1
					slot1.anim.name = "idle"

					return
				end
			end

			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot1.anim.name

			return
		end

		slot5.cdT = math.min(slot5.cd or 7, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 7) then
			return
		end

		slot5.ready = true

		if not slot1.anim then
			return
		end

		if not spectralRush.aim(slot0, slot1, slot3, slot4) then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot7 = (slot6.x or 0) >= (slot1.x or 0) and 1 or -1
		slot5.wraithCast = {
			chargeT = 0,
			phase = "emerge",
			fired = false,
			target = slot6,
			facing = slot7,
			style = require("src.game.awakening").runtime(slot1).style
		}
		slot5.targetRef = slot6
		slot5.wraithCast.mx, slot5.wraithCast.my = require("src.game.projectiles").spectral_rush.marker(slot0, slot1)
		slot1._spectralRushRim = nil
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingSpearHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot5.activeAnim or "attack2"
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot1._forceAnim
		slot1.anim._desynced = true
		slot1._attackFacing = slot7
		slot1.facing = slot7
	end
	spectralRush.updateCast = spectralRushUpdateCast
	local function spectralRushOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9
		slot6 = slot1.skill
		slot7 = slot6 and slot6.wraithCast

		if not slot6 or not slot7 or slot7.phase ~= "emerge" then
			return
		end

		if not spectralRush.canAct(slot1) or not slot1.anim or slot1.anim.name ~= (slot6.activeAnim or "attack2") then
			spectralRush.finish(slot1)

			return
		end

		slot8 = slot6.releaseFrame or 4

		if not slot7.fired and slot8 <= (slot1.anim.frame or 1) then
			slot1.anim.t = 0
			slot1.anim.frame = slot8
			slot7.fired = true

			if not spectralRush.targetable(slot0, slot1, slot7.target, slot4) then
				slot9 = spectralRush.aim(slot0, slot1, slot4, slot5) or hollowArrow.nearestAny(slot0, slot1, slot4, slot5)
			end

			if slot9 then
				slot7.facing = (slot9.x or 0) >= (slot1.x or 0) and 1 or -1
				slot1._attackFacing = slot7.facing
				slot1.facing = slot7.facing
			end

			slot7.wraith = require("src.game.projectiles").spectral_rush.launch(slot0, slot1, slot9, slot3, slot2)

			if not slot7.wraith then
				spectralRush.finish(slot1)
			end

			return
		end

		slot9 = slot2 and slot2.animations and slot2.animations[slot6.activeAnim or "attack2"]

		if slot7.fired and slot1.anim.frame > (slot9 and slot9.frames or 4) then
			slot7.phase = "hollow"
			slot1.anim.reverse = nil
			slot1.anim.t = 0
			slot1.anim.frame = 1
			slot1.anim.name = "idle"
		end
	end
	spectralRush.onAnimation = spectralRushOnAnimation
	local function spectralRushFrameDuration(slot0, slot1, slot2)
		local slot3, slot4
		slot3 = slot0.skill

		if not slot3 or slot3.state ~= "active" then
			return slot1, slot2
		end

		slot4 = slot3.wraithCast

		if not slot4 or not slot0.anim then
			return slot1, slot2
		end

		if slot0.anim.name == (slot3.activeAnim or "attack2") then
			return slot3.animationSpeed or 0.1, 1
		end

		if slot0.anim.name == "idle" and slot4.phase == "hollow" then
			return spectralRush.HUSK_IDLE, 1
		end

		return slot1, slot2
	end
	spectralRush.frameDuration = spectralRushFrameDuration
	local function spectralRushWraith(slot0)
		local slot1
		slot1 = slot0 and slot0._spectralRushWraith

		if slot1 and not slot1.merged and not slot1.finished and slot1.state == "fade" then
			return slot1
		end

		return nil
	end
	spectralRush.wraith = spectralRushWraith
	local function spectralRushRelease(slot0, slot1)
		if slot0 and slot0._spectralRushWraith == slot1 then
			slot0._spectralRushWraith = nil
		end
	end
	spectralRush.release = spectralRushRelease
	local function spectralRushMerged(slot0, slot1)
		if slot0 and not slot1.awakeningHealed and not slot1.awakeningCancelled then
			slot1.awakeningHealed = true

			require("src.game.awakening").heal(slot0._awakeningBattle, slot0, (slot0.maxhp or 0) * require("src.game.awakening").param(slot0, "S22", "heal_maxhp_pct") / 100, slot0, "S22")
		end

		spectralRush.release(slot0, slot1)

		if slot0 then
			slot0._spectralRushRim = slot1
		end
	end
	spectralRush.merged = spectralRushMerged
	local function spectralRushEndBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			slot5._spectralRushRim = nil
			slot5._spectralRushWraith = nil
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "spectral_rush" then
				slot5.finished = true
			end
		end
	end
	spectralRush.endBattle = spectralRushEndBattle
	local function spectralRushStrike(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6
		if not spellbladeVortex.targetable(slot0, slot1.owner, slot2, slot4) then
			return false
		end

		slot6 = (slot1.atk or 0) * (slot1.dmgMul or 1.3)

		if slot3 > (slot1.base or 3) then
			require("src.game.combat").branching_bloom.extra(slot0, slot1.owner, slot3, slot1.base or 3, slot2, slot6, slot5)

			return true
		end

		if arrowRain.pushable(slot2) then
			slot2._kb = {
				waveHop = true,
				t = 0,
				dirY = 0,
				dur = spectralRush.PUSH_DUR,
				dist = spectralRush.PUSH,
				dirX = slot1.face or 1,
				height = spectralRush.PUSH_HOP
			}
		end

		slot5(slot2, slot6, slot1.owner, nil, {
			basicAttack = false,
			battleSkillDamage = true,
			spectralRush = true,
			chainCast = slot1.chainCast or false,
			awakeningCast = slot1.awakeningCast
		})

		return true
	end
	spectralRush.strike = spectralRushStrike
	local function spectralRushStrikeBack(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7
		if not spellbladeVortex.targetable(slot0, slot1.owner, slot2, slot4) then
			return false
		end

		slot6 = (slot1.atk or 0) * (slot1.returnDmgMul or 0.8)

		if slot3 then
			slot7 = slot1.base or 3

			require("src.game.combat").branching_bloom.extra(slot0, slot1.owner, slot7 + 1, slot7, slot2, slot6, slot5)

			return true
		end

		slot5(slot2, slot6, slot1.owner, nil, {
			basicAttack = false,
			spectralRush = true,
			battleSkillDamage = true,
			spectralReturn = true,
			chainCast = slot1.chainCast or false,
			awakeningCast = slot1.awakeningCast
		})

		return true
	end
	spectralRush.strikeBack = spectralRushStrikeBack
end

do -- abyssalRay
	abyssalRay = { SWAY_PERIOD = 0.6, WINDUP = 0.4, SWAY_EASE = 0.25 }
	local abyssalRaySWAY = { 0.7, 1.2 }
	abyssalRay.SWAY = abyssalRaySWAY
	abyssalRay.canAct = chainSpear.canAct
	abyssalRay.targetable = spellbladeVortex.targetable
	local function abyssalRayRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	abyssalRay.runtime = abyssalRayRuntime
	local function abyssalRayNearest(slot0, slot1, slot2, slot3)
		local slot4
		return arrowRain.candidates(slot0, slot1, slot2, slot3)[1] and slot4.target
	end
	abyssalRay.nearest = abyssalRayNearest
	local function abyssalRayPick(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13, slot14
		slot5, slot6, slot7 = nil
		slot8 = ipairs
		slot10 = slot0.enemies or {}

		for slot11, slot12 in slot8(slot10) do
			if abyssalRay.targetable(slot0, slot1, slot12, slot2) then
				slot13 = slot4 and slot4[slot12] or 0
				slot14 = slot3 and slot3(slot1, slot12) or ((slot12.x or 0) - (slot1.x or 0))^2 + ((slot12.y or 0) - (slot1.y or 0))^2

				if not slot5 or slot13 < slot6 or slot13 == slot6 and slot14 < slot7 then
					slot7 = slot14
					slot6 = slot13
					slot5 = slot12
				end
			end
		end

		return slot5
	end
	abyssalRay.pick = abyssalRayPick
	local function abyssalRayRetarget(slot0, slot1, slot2, slot3)
		return abyssalRay.pick(slot0, slot1, slot2, slot3)
	end
	abyssalRay.retarget = abyssalRayRetarget
	local function abyssalRayTargets(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot11, slot12
		slot6 = {}
		slot7 = {}

		for slot11 = 1, slot4 do
			slot12 = slot11 == 1 and slot5 and abyssalRay.targetable(slot0, slot1, slot5, slot2) and slot5 or abyssalRay.pick(slot0, slot1, slot2, slot3, slot6)
			slot7[slot11] = slot12

			if slot12 then
				slot6[slot12] = (slot6[slot12] or 0) + 1
			end
		end

		return slot7
	end
	abyssalRay.targets = abyssalRayTargets
	local function abyssalRayFace(slot0, slot1)
		local slot2, slot3
		slot2 = (slot1.x or 0) >= (slot0.x or 0) and 1 or -1
		slot0._attackFacing = slot2
		slot0.facing = slot2
		slot3 = slot0.skill and slot0.skill.rayCast

		if slot3 then
			slot3.facing = slot2
		end
	end
	abyssalRay.face = abyssalRayFace
	local function abyssalRayHolding(slot0, slot1)
		local slot2, slot3
		slot2 = slot0 and slot0.skill
		slot3 = slot2 and slot2.state == "active" and slot2.rayCast

		return slot3 and slot3.ray == slot1 and (slot3.phase == "windup" or slot3.phase == "beam") and abyssalRay.canAct(slot0) or false
	end
	abyssalRay.holding = abyssalRayHolding
	local function abyssalRayFinish(slot0)
		local slot1, slot2
		slot1 = slot0.skill
		slot2 = slot1 and slot1.rayCast
		if slot0.skill.rayCast and slot2.ray then
			require("src.game.projectiles").abyssal_ray.stop(slot2.ray)
		end

		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.targetRef = nil
		slot1.rayCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	abyssalRay.finish = abyssalRayFinish
	local function abyssalRayUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7
		slot5 = slot1.skill

		if not abyssalRay.canAct(slot1) then
			if slot5.state == "active" then
				abyssalRay.finish(slot1)
			end

			return
		end

		slot6 = slot5.activeAnim or "attack2"

		if slot5.state == "active" then
			if not slot5.rayCast or not slot1.anim or slot1.anim.name ~= slot6 then
				abyssalRay.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1.facing = slot7.facing

			if slot7.phase == "beam" then
				slot1.anim.t = 0
				slot1.anim.frame = slot5.releaseFrame or 4
				slot7.beamT = slot7.beamT + slot2

				if not slot7.ray or slot7.ray.state ~= "beam" then
					slot7.phase = "recover"
				end
			end

			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot6

			return
		end

		slot5.cdT = math.min(slot5.cd or 6, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 6) then
			return
		end

		slot5.ready = true

		if not slot1.anim then
			return
		end

		if not abyssalRay.nearest(slot0, slot1, slot3, slot4) then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.rayCast = {
			beamT = 0,
			phase = "windup",
			target = slot7,
			beam = tonumber(abyssalRay.runtime(slot1).beam) or 3
		}
		slot5.targetRef = slot7
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingWarriorHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot6
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot6
		slot1.anim._desynced = true

		abyssalRay.face(slot1, slot7)

		slot5.rayCast.ray = require("src.game.projectiles").abyssal_ray.spawn(slot0, slot1, slot7, slot4)
	end
	abyssalRay.updateCast = abyssalRayUpdateCast
	local function abyssalRayOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9
		slot6 = slot1.skill
		slot7 = slot6 and slot6.rayCast

		if not slot7 then
			return
		end

		if not abyssalRay.canAct(slot1) or not slot1.anim or slot1.anim.name ~= (slot6.activeAnim or "attack2") then
			abyssalRay.finish(slot1)

			return
		end

		slot8 = slot6.releaseFrame or 4

		if slot7.phase == "windup" and slot8 <= (slot1.anim.frame or 1) then
			slot1.anim.t = 0
			slot1.anim.frame = slot8

			if abyssalRay.targets(slot0, slot1, slot4, slot5, slot7.ray and slot7.ray.beams or 1, slot7.target)[1] then
				abyssalRay.face(slot1, slot9[1])
			end

			slot7.beamT = 0
			slot7.phase = "beam"

			if not slot7.ray or not require("src.game.projectiles").abyssal_ray.release(slot0, slot7.ray, slot9, slot3) then
				abyssalRay.finish(slot1)
			end

			return
		end

		if slot7.phase == "beam" then
			slot1.anim.t = 0
			slot1.anim.frame = slot8

			return
		end

		slot9 = slot2 and slot2.animations and slot2.animations[slot6.activeAnim or "attack2"]

		if slot1.anim.frame > (slot9 and slot9.frames or 10) then
			abyssalRay.finish(slot1)
		end
	end
	abyssalRay.onAnimation = abyssalRayOnAnimation
	local function abyssalRayFrameDuration(slot0, slot1, slot2)
		local slot3, slot4, slot5
		slot3 = slot0.skill

		if not slot3 or slot3.state ~= "active" then
			return slot1, slot2
		end

		slot4 = slot3.rayCast

		if not slot4 or not slot0.anim or slot0.anim.name ~= (slot3.activeAnim or "attack2") then
			return slot1, slot2
		end

		slot5 = slot3.releaseFrame or 4

		if slot4.phase ~= "recover" and slot5 <= (slot0.anim.frame or 1) then
			return math.huge, 1
		end

		if slot4.phase == "windup" then
			return (tonumber(abyssalRay.runtime(slot0).windup) or abyssalRay.WINDUP) / math.max(1, slot5 - 1), 1
		end

		return slot3.animationSpeed or 0.08, 1
	end
	abyssalRay.frameDuration = abyssalRayFrameDuration
	local function abyssalRaySway(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot8
		slot3 = slot0 and slot0.skill

		if not slot3 or slot3.kind ~= "AbyssalRay" or slot3.state ~= "active" or not slot3.rayCast or slot4.phase ~= "beam" or not slot0.anim or slot0.anim.frame ~= (slot3.releaseFrame or 4) then
			return 0
		end

		slot5 = slot4.beamT or 0
		slot6 = slot4.beam or 3
		slot2 = slot2 or abyssalRay.runtime(slot0)
		slot8 = slot2.sway or abyssalRay.SWAY

		return math.floor(math.sin(2 * math.pi * slot5 / (slot2.swayPeriod or abyssalRay.SWAY_PERIOD)) * (slot8[1] + (slot8[2] - slot8[1]) * math.max(0, math.min(1, slot5 / slot6))) * math.max(0, math.min(1, slot5 / abyssalRay.SWAY_EASE, (slot6 - slot5) / abyssalRay.SWAY_EASE)) * math.abs(slot1 or 2) + 0.5)
	end
	abyssalRay.sway = abyssalRaySway
	local function abyssalRayStrike(slot0, slot1, slot2, slot3, slot4, slot5)
		if not spellbladeVortex.targetable(slot0, slot1.owner, slot2, slot4) then
			return false
		end

		slot5(slot2, (slot1.atk or 0) * slot3, slot1.owner, nil, {
			basicAttack = false,
			battleSkillDamage = true,
			abyssalRay = true,
			chainCast = slot1.chainCast or false,
			awakeningCast = slot1.awakeningCast
		})

		return true
	end
	abyssalRay.strike = abyssalRayStrike
	local function abyssalRayEndBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.skill and slot5.skill.kind == "AbyssalRay" and slot5.skill.rayCast then
				abyssalRay.finish(slot5)
			end
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "abyssal_ray" then
				slot5.finished = true
			end
		end
	end
	abyssalRay.endBattle = abyssalRayEndBattle
end

do -- lifeSiphon
	lifeSiphon = {}
	lifeSiphon.canAct = chainSpear.canAct
	lifeSiphon.targetable = spellbladeVortex.targetable
	local function lifeSiphonRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	lifeSiphon.runtime = lifeSiphonRuntime
	local function lifeSiphonCandidates(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot8, slot9, slot10, slot11
		if not tonumber(lifeSiphon.runtime(slot1).range) then
			return arrowRain.candidates(slot0, slot1, slot2, slot3)
		end

		slot5 = {}
		slot6 = ipairs
		slot8 = slot0.enemies or {}

		for slot9, slot10 in slot6(slot8) do
			if spellbladeVortex.targetable(slot0, slot1, slot10, slot2) and require("src.game.awakening").skillMetric(slot1, slot10, slot3 and slot3(slot1, slot10) or ((slot10.x or 0) - (slot1.x or 0))^2 + ((slot10.y or 0) - (slot1.y or 0))^2) <= slot4 * slot4 then
				slot5[#slot5 + 1] = {
					target = slot10,
					d = slot11,
					index = slot9
				}
			end
		end

		table.sort(slot5, function (slot0, slot1)
			if slot0.d == slot1.d then
				return slot0.index < slot1.index
			end

			return slot0.d < slot1.d
		end)

		return slot5
	end
	lifeSiphon.candidates = lifeSiphonCandidates
	local function lifeSiphonHealthiest(slot0, slot1, slot2, slot3)
		local slot4, slot8, slot9
		slot4 = nil
		slot9 = slot0

		for slot8, slot9 in ipairs(lifeSiphon.candidates(slot9, slot1, slot2, slot3)) do
			if not slot4 or (slot9.target.hp or 0) > (slot4.hp or 0) then
				slot4 = slot9.target
			end
		end

		return slot4
	end
	lifeSiphon.healthiest = lifeSiphonHealthiest
	local function lifeSiphonTargets(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot10, slot11, slot12, slot13
		slot6 = {}
		slot11 = slot0

		for slot10, slot11 in ipairs(lifeSiphon.candidates(slot11, slot1, slot2, slot3)) do
			slot6[#slot6 + 1] = slot11
		end

		table.sort(slot6, function (slot0, slot1)
			if (slot0.target.hp or 0) ~= (slot1.target.hp or 0) then
				return slot3 < slot2
			end

			if slot0.d ~= slot1.d then
				return slot0.d < slot1.d
			end

			return slot0.index < slot1.index
		end)

		slot7 = {}
		slot8 = {}

		if slot5 and lifeSiphon.targetable(slot0, slot1, slot5, slot2) then
			slot8[slot5] = true
			slot7[1] = slot5
		end

		for slot12, slot13 in ipairs(slot6) do
			if slot4 <= #slot7 then
				break
			end

			if not slot8[slot13.target] then
				slot8[slot13.target] = true
				slot7[#slot7 + 1] = slot13.target
			end
		end

		return slot7
	end
	lifeSiphon.targets = lifeSiphonTargets
	local function lifeSiphonFinish(slot0)
		local slot1, slot2
		slot1 = slot0.skill
		slot2 = slot1 and slot1.siphonCast
		if slot0.skill.siphonCast and slot2.bolt and slot2.bolt.state == "charge" then
			slot2.bolt.finished = true
		end

		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.targetRef = nil
		slot1.siphonCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	lifeSiphon.finish = lifeSiphonFinish
	local function lifeSiphonUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8
		slot5 = slot1.skill

		if not lifeSiphon.canAct(slot1) then
			if slot5.state == "active" then
				lifeSiphon.finish(slot1)
			end

			return
		end

		slot6 = slot5.activeAnim or "attack"

		if slot5.state == "active" then
			if not slot5.siphonCast or not slot1.anim or slot1.anim.name ~= slot6 then
				lifeSiphon.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot6

			return
		end

		slot1._footingHold = nil
		slot5.cdT = math.min(slot5.cd or 6, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 6) then
			return
		end

		slot5.ready = true

		if not slot1.anim then
			return
		end

		if not lifeSiphon.healthiest(slot0, slot1, slot3, slot4) then
			return
		end

		if require("src.game.combat").ranged_footing.applies(slot1) and not slot8.canAttack(slot1) then
			slot1._footingHold = true

			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.siphonCast = {
			fired = false,
			target = slot7,
			count = math.max(1, tonumber(lifeSiphon.runtime(slot1).maxTargets) or 1)
		}
		slot5.targetRef = slot7
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingWarriorHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot6
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot6
		slot1.anim._desynced = true
		slot1.facing = (slot7.x or 0) >= (slot1.x or 0) and 1 or -1
		slot1._attackFacing = slot1.facing
		slot5.siphonCast.bolt = require("src.game.projectiles").life_siphon.spawn(slot0, slot1, slot7)
	end
	lifeSiphon.updateCast = lifeSiphonUpdateCast
	local function lifeSiphonOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9
		slot6 = slot1.skill
		slot7 = slot6 and slot6.siphonCast

		if not slot7 then
			return
		end

		if not lifeSiphon.canAct(slot1) or not slot1.anim or slot1.anim.name ~= (slot6.activeAnim or "attack") then
			lifeSiphon.finish(slot1)

			return
		end

		slot8 = slot6.releaseFrame or 5

		if not slot7.fired and slot8 <= (slot1.anim.frame or 1) then
			slot1.anim.t = 0
			slot1.anim.frame = slot8
			slot7.fired = true

			if not lifeSiphon.targets(slot0, slot1, slot4, slot5, slot7.count or 1, slot7.target)[1] then
				slot9[1] = hollowArrow.nearestAny(slot0, slot1, slot4, slot5)
			end

			if slot9[1] then
				slot1.facing = (slot9[1].x or 0) >= (slot1.x or 0) and 1 or -1
				slot1._attackFacing = slot1.facing
			end

			slot7.bolts = lifeSiphon.volley(slot0, slot1, slot9, slot3, slot2, slot7.bolt)
			slot7.bolt = slot7.bolts[1]

			return
		end

		slot9 = slot2 and slot2.animations and slot2.animations[slot6.activeAnim or "attack"]

		if slot1.anim.frame > (slot9 and slot9.frames or 7) then
			lifeSiphon.finish(slot1)
		end
	end
	lifeSiphon.onAnimation = lifeSiphonOnAnimation
	local function lifeSiphonVolley(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot10, slot12, slot13, slot14
		slot6 = {}

		for slot10 = 1, #slot2 do
			slot6[slot10] = slot10
		end

		table.sort(slot6, function (slot0, slot1)
			return (lifeSiphon[slot0].y or 0) < (lifeSiphon[slot1].y or 0)
		end)

		slot7 = tonumber(lifeSiphon.runtime(slot1).bend) or 0
		slot8 = {}

		for slot12, slot13 in ipairs(slot6) do
			slot8[slot13] = #slot2 > 1 and slot7 * ((slot12 - 1) / (#slot2 - 1) * 2 - 1) or 0
		end

		slot9 = require("src.game.projectiles").life_siphon

		if not slot5 or not slot9.release(slot0, slot5, slot2[1], slot3, slot8[1] or 0) then
			slot5 = slot9.launch(slot0, slot1, slot2[1], slot3, slot4, slot8[1] or 0)
		end

		slot10 = {
			slot5
		}

		for slot14 = 2, #slot2 do
			slot10[slot14] = slot9.launch(slot0, slot1, slot2[slot14], slot3, slot4, slot8[slot14])
		end

		return slot10
	end
	lifeSiphon.volley = lifeSiphonVolley
	local function lifeSiphonStrike(slot0, slot1, slot2, slot3, slot4)
		if not spellbladeVortex.targetable(slot0, slot1.owner, slot2, slot3) then
			return 0
		end

		slot4(slot2, (slot1.atk or 0) * (slot1.dmgMul or 1.6), slot1.owner, nil, {
			basicAttack = false,
			lifeSiphon = true,
			battleSkillDamage = true,
			chainCast = slot1.chainCast or false,
			awakeningCast = slot1.awakeningCast
		})

		return math.max(0, math.max(0, tonumber(slot2.hp) or 0) - math.max(0, tonumber(slot2.hp) or 0))
	end
	lifeSiphon.strike = lifeSiphonStrike
	local function reapersDanceTargetableHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function lifeSiphonStanding(slot0)
		return reapersDanceTargetableHelper1(slot0) and true or false
	end
	lifeSiphon.standing = lifeSiphonStanding
	local function lifeSiphonWoundedHelper1(slot0, slot1)
		return ((slot0.hp or 0) + (slot1 and slot1[slot0] or 0)) / math.max(1e-09, tonumber(slot0.maxhp) or 0)
	end
	local function lifeSiphonWounded(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot8, slot9, slot10, slot11, slot12
		slot4, slot5 = nil
		slot6 = ipairs
		slot8 = slot0 and slot0.allies or {}

		for slot9, slot10 in slot6(slot8) do
			slot11 = tonumber(slot10.maxhp) or 0

			if reapersDanceTargetableHelper1(slot10) and slot11 > 0 and not slot10.isDecoyDummy and not slot10.isGuardianGolem and (not slot3 or not require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot3, slot10)) and lifeSiphonWoundedHelper1(slot10, slot2) <= (slot1 or 0.7) + 1e-09 and (not slot5 or slot12 < slot5) then
				slot5 = slot12
				slot4 = slot10
			end
		end

		return slot4
	end
	lifeSiphon.wounded = lifeSiphonWounded
	local function lifeSiphonWoundedEnough(slot0, slot1, slot2)
		return lifeSiphonWoundedHelper1(slot0, slot2) <= (slot1 or 0.7) + 1e-09
	end
	lifeSiphon.woundedEnough = lifeSiphonWoundedEnough
	local function lifeSiphonHealable(slot0)
		return reapersDanceTargetableHelper1(slot0) and not slot0.isDecoyDummy and not slot0.isGuardianGolem
	end
	lifeSiphon.healable = lifeSiphonHealable
	local function lifeSiphonHeal(slot0, slot1, slot2)
		local slot3
		slot3 = require("src.game.awakening").nativeHeal(slot0, slot1.owner, slot2, math.max(0, slot1.amount or 0), {})

		if not slot1.awakeningShieldUsed then
			slot1.awakeningShieldUsed = true

			require("src.game.awakening").shield(slot0, slot2, "M31", (slot1.awakeningATK or 0) * require("src.game.awakening").param(slot1.owner, "M31", "orb_shield_atk_pct") / 100, nil, slot1.owner)
		end

		if slot3 > 0 then
			require("src.ui.effects").healing_feedback.apply(slot2, slot3)
			require("src.ui.effects").healing_feedback.healerPlus(slot0, slot2)
		end

		return slot3
	end
	lifeSiphon.heal = lifeSiphonHeal
	local function lifeSiphonEndBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.skill and slot5.skill.kind == "LifeSiphon" and slot5.skill.siphonCast then
				lifeSiphon.finish(slot5)
			end

			slot5._lifeOrbs = nil
			slot5._lifeOrb = nil
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "life_siphon" or slot5.kind == "life_orb" then
				slot5.finished = true
			end
		end
	end
	lifeSiphon.endBattle = lifeSiphonEndBattle
end

do -- moonlitMemory
	moonlitMemory = { RELEASE = 0.45, FADE = 0.45, LINGER = 0.5 }
	moonlitMemory.canAct = chainSpear.canAct
	local function moonlitMemoryRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	moonlitMemory.runtime = moonlitMemoryRuntime
	local function nightmareFlurryRollHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function moonlitMemoryFinishCast(slot0)
		local slot1, slot2
		slot1 = slot0.skill
		slot2 = slot1 and slot1.memoryCast

		if slot0.skill.memoryCast and slot2.memory and slot2.memory.state == "charge" then
			slot2.memory.finished = true
		end

		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.memoryCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	moonlitMemory.finishCast = moonlitMemoryFinishCast
	local function moonlitMemoryUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6
		slot5 = slot1.skill

		if not moonlitMemory.canAct(slot1) then
			if slot5.memoryCast then
				moonlitMemory.finishCast(slot1)
			end

			return
		end

		slot6 = slot5.activeAnim or "attack3"

		if slot5.memoryCast then
			if not slot1.anim or slot1.anim.name ~= slot6 then
				moonlitMemory.finishCast(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot6

			return
		end

		slot5.cdT = math.min(slot5.cd or 8, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 8) then
			return
		end

		slot5.ready = true

		if not slot1.anim or not arrowRain.candidates(slot0, slot1, slot3, slot4)[1] then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.memoryCast = {
			released = false
		}
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingWarriorHit = nil
		slot1._pendingCavalryHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot6
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot6
		slot1.anim._desynced = true
		slot5.memoryCast.memory = moonlitMemory.charge(slot0, slot1)
	end
	moonlitMemory.updateCast = moonlitMemoryUpdateCast
	local function moonlitMemoryMarker(slot0, slot1)
		local slot2, slot3
		slot2 = slot1 and slot1.skill or {}
		slot3 = moonlitMemory.runtime(slot1).marker or {
			247,
			247,
			247
		}

		return require("src.game.projectiles").space_hunter_projectile.findAttackMarker(slot0, {
			exactPixel = true,
			cacheKey = "_moonlitMemoryMarker",
			animation = slot2.activeAnim or "attack3",
			frame = slot2.releaseFrame or 4,
			r = slot3[1],
			g = slot3[2],
			b = slot3[3]
		})
	end
	moonlitMemory.marker = moonlitMemoryMarker
	local function moonlitMemorySource(slot0, slot1)
		local slot2, slot3, slot4
		slot3, slot4 = nil
		slot2 = slot0 and slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1)

		if slot2 then
			slot3, slot4 = moonlitMemory.marker(slot2, slot1)
		end

		if not slot3 then
			return nil
		end

		return require("src.game.projectiles").spellblade_vortex.spritePoint(slot0, slot1, slot2, slot3, slot4, false)
	end
	moonlitMemory.source = moonlitMemorySource
	local function moonlitMemoryCharge(slot0, slot1)
		local slot2, slot3, slot4
		slot2 = {
			kind = "moonlit_memory",
			stored = 0,
			cap = 0,
			t = 0,
			state = "charge",
			dur = math.huge,
			owner = slot1,
			style = moonlitMemory.runtime(slot1).style,
			hover = tonumber(moonlitMemory.runtime(slot1).hover),
			x = slot1.x,
			y = slot1.y,
			motes = {},
			heals = {},
			pixel = math.max(1, math.floor(require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32 + 0.5))
		}

		slot3, slot4 = moonlitMemory.source(slot0, slot1)
		slot2.sy = slot4
		slot2.sx = slot3

		if not slot2.sx then
			slot2.sy = (slot1.y or 0) - 11 * slot2.pixel / 2
			slot2.sx = (slot1.x or 0) - 9 * slot2.pixel / 2
		end

		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot2

		return slot2
	end
	moonlitMemory.charge = moonlitMemoryCharge
	local function moonlitMemoryFrameDuration(slot0, slot1, slot2)
		local slot3
		slot3 = slot0.skill

		if not slot3 or not slot3.memoryCast or not slot0.anim or slot0.anim.name ~= (slot3.activeAnim or "attack3") then
			return slot1, slot2
		end

		return slot3.animationSpeed or 0.1, 1
	end
	moonlitMemory.frameDuration = moonlitMemoryFrameDuration
	local function moonlitMemoryOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9
		slot6 = slot1.skill
		slot7 = slot6 and slot6.memoryCast

		if not slot7 then
			return
		end

		if not moonlitMemory.canAct(slot1) or not slot1.anim or slot1.anim.name ~= (slot6.activeAnim or "attack3") then
			moonlitMemory.finishCast(slot1)

			return
		end

		slot8 = slot6.releaseFrame or 4

		if not slot7.released and slot8 <= (slot1.anim.frame or 1) then
			slot1.anim.t = 0
			slot1.anim.frame = slot8
			slot7.released = true
			slot7.memory = moonlitMemory.begin(slot0, slot1, slot3, slot7.memory)

			return
		end

		slot9 = slot2 and slot2.animations and slot2.animations[slot6.activeAnim or "attack3"]

		if slot1.anim.frame > (slot9 and slot9.frames or 7) then
			moonlitMemory.finishCast(slot1)
		end
	end
	moonlitMemory.onAnimation = moonlitMemoryOnAnimation
	local function moonlitMemoryBegin(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11
		slot4 = moonlitMemory.runtime(slot1)
		slot5 = (tonumber(slot4.capMul) or 3) * math.min(math.max(0, tonumber(slot2) or 0), tonumber(slot4.atkCap) or math.huge)
		slot6 = {}
		slot7 = ipairs
		slot9 = slot0.allies or {}

		for slot10, slot11 in slot7(slot9) do
			if nightmareFlurryRollHelper1(slot11) and not slot11.isDecoyDummy then
				slot6[#slot6 + 1] = slot11
			end
		end

		if not slot3 or not not slot3.finished then
			slot3 = moonlitMemory.charge(slot0, slot1)
		end

		slot3.chargeT = slot3.t
		slot3.stored = 0
		slot3.cap = slot5
		slot3.ratio = tonumber(slot4.ratio) or 0.3
		slot3.span = tonumber(slot4.duration) or 4
		slot3.state = "memory"
		slot3.t = 0
		slot3.y = slot1.y
		slot3.x = slot1.x
		slot3.heals = {}
		slot3.motes = {}
		slot3.allies = slot6
		slot3.maxTargets = tonumber(slot4.maxTargets) or 2
		slot3.strikeDelay = tonumber(slot4.strikeDelay)
		slot3.strikeRange = tonumber(slot4.strikeRange)
		slot3.strikeRatio = tonumber(slot4.strikeRatio)
		slot3.split = slot4.split == true
		slot7, slot8 = moonlitMemory.source(slot0, slot1)

		if slot7 then
			slot3.sy = slot8
			slot3.sx = slot7
		end

		slot0._moonlitMemories = slot0._moonlitMemories or {}

		table.insert(slot0._moonlitMemories, slot3)

		return slot3
	end
	moonlitMemory.begin = moonlitMemoryBegin
	local function moonlitMemoryTrackHelper1(slot0, slot1)
		local slot2, slot3, slot6
		slot3 = slot0 and slot0._moonlitMemories or {}

		for slot6 = #slot3, 1, -1 do
			if slot2[slot6] == slot1 then
				table.remove(slot2, slot6)
			end
		end
	end
	local function moonlitMemoryDirect(slot0, slot1, slot2)
		if not slot0 or slot0.side ~= "ally" or not slot1 or slot1.side ~= "enemy" or slot1 == slot0 then
			return false
		end

		if slot1._tricksterCharm or slot1.isFirebreatherBurn or slot1.isPoison or slot1.isDamageOverTime then
			return false
		end

		slot2 = slot2 or {}

		return not slot2.dot and not slot2.burn and not slot2.poison and not slot2.bleed and not slot2.damageOverTime and not slot2.hpCost and not slot2.hpLoss and not slot2.selfDamage and not slot2.indirect and not slot2.reflected and slot2.directDamage ~= false
	end
	moonlitMemory.direct = moonlitMemoryDirect
	local function moonlitMemoryRecord(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot11, slot12, slot13
		slot6 = slot0 and slot0._moonlitMemories

		if not slot6 or not slot6[1] or (tonumber(slot3) or 0) <= 0 or not moonlitMemory.direct(slot1, slot2, slot5) then
			return
		end

		slot7 = math.min(slot3, math.max(0, tonumber(slot4) or 0))

		if slot7 <= 0 then
			return
		end

		for slot11, slot12 in ipairs(slot6) do
			slot13 = math.min(slot7 * slot12.ratio, math.max(0, slot12.cap - slot12.stored))

			if slot12.state == "memory" and not slot12.finished and not require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot12.owner, slot1) and slot13 > 0 then
				slot12.stored = slot12.stored + slot13
				slot12.motes[#slot12.motes + 1] = {
					t = slot12.t or 0,
					ally = slot1,
					x = slot1.x,
					y = slot1.y,
					amount = slot13
				}
			end
		end
	end
	moonlitMemory.record = moonlitMemoryRecord
	local function moonlitMemoryPlan(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16
		if require("src.game.awakening").param(slot4, "H23", "single_target_total_heal_pct") > 0 then
			slot1 = slot1 * require("src.game.awakening").param(slot4, "H23", "single_target_total_heal_pct") / 100
			slot2 = 1
		end

		slot5 = {}
		slot6 = ipairs
		slot8 = slot0 and slot0.allies or {}

		for slot9, slot10 in slot6(slot8) do
			slot11 = tonumber(slot10.maxhp) or 0

			if nightmareFlurryRollHelper1(slot10) and slot11 > 0 and not slot10.isDecoyDummy and not slot10.isGuardianGolem and slot11 > (slot10.hp or 0) and (not slot4 or not require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot4, slot10)) then
				slot5[#slot5 + 1] = {
					ally = slot10,
					share = (slot10.hp or 0) / slot11,
					index = slot9
				}
			end
		end

		table.sort(slot5, function (slot0, slot1)
			if slot0.share ~= slot1.share then
				return slot0.share < slot1.share
			end

			return slot0.index < slot1.index
		end)

		slot6 = {}

		if (slot1 or 0) <= 0 then
			return slot6
		end

		slot7 = 1
		slot8 = math.min
		slot10 = slot2 or 2

		for slot10 = slot7, slot8(slot10, #slot5) do
			slot11 = slot5[slot10].ally
			slot6[#slot6 + 1] = {
				ally = slot11,
				need = (slot11.maxhp or 0) - (slot11.hp or 0),
				amount = math.min(slot1, (slot11.maxhp or 0) - (slot11.hp or 0))
			}
		end

		if slot3 then
			slot7 = slot1
			slot8 = {}

			for slot12, slot13 in ipairs(slot6) do
				slot13.amount = 0
				slot8[#slot8 + 1] = slot13
			end

			while slot7 > 1e-09 and slot8[1] do
				slot9 = slot7 / #slot8
				slot10 = {}

				for slot14, slot15 in ipairs(slot8) do
					slot16 = math.min(slot9, slot15.need - slot15.amount)
					slot7 = slot7 - slot16
					slot15.amount = slot15.amount + slot16

					if slot15.need - slot15.amount > 1e-09 then
						slot10[#slot10 + 1] = slot15
					end
				end

				if #slot10 == #slot8 then
					break
				end

				slot8 = slot10
			end
		end

		return slot6
	end
	moonlitMemory.plan = moonlitMemoryPlan
	local function moonlitMemoryStrongest(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot8, slot9, slot10, slot11
		slot4, slot5 = nil
		slot6 = ipairs
		slot8 = slot0 and slot0.enemies or {}

		for slot9, slot10 in slot6(slot8) do
			if nightmareFlurryRollHelper1(slot10) and (not slot2 or slot2(slot10, slot1, slot0)) then
				slot11 = ((slot10.x or 0) - (slot1.x or 0))^2 + ((slot10.y or 0) - (slot1.y or 0))^2

				if (not slot3 or slot11 <= slot3 * slot3) and (not slot4 or (slot10.hp or 0) > (slot4.hp or 0) or (slot10.hp or 0) == (slot4.hp or 0) and slot11 < slot5) then
					slot5 = slot11
					slot4 = slot10
				end
			end
		end

		return slot4
	end
	moonlitMemory.strongest = moonlitMemoryStrongest
	local function moonlitMemoryHeal(slot0, slot1)
		local slot5, slot6, slot7, slot8
		slot1.healed = true

		for slot5, slot6 in ipairs(slot1.heals) do
			slot8 = slot1.split and (slot6.amount or 0) or slot1.stored or 0

			if nightmareFlurryRollHelper1(slot6.ally) and slot8 > 0 then
				slot6.healed = require("src.game.awakening").nativeHeal(slot0, slot1.owner, slot7, slot8, {})

				require("src.game.awakening").shield(slot0, slot7, "H22", (slot1.stored or 0) * require("src.game.awakening").param(slot1.owner, "H22", "stored_amount_shield_pct") / 100 / math.max(1, #slot1.heals), nil, slot1.owner)

				if slot6.healed > 0 then
					require("src.ui.effects").healing_feedback.apply(slot7, slot6.healed)
					require("src.ui.effects").healing_feedback.healerPlus(slot0, slot7)
				end
			end
		end
	end
	moonlitMemory.heal = moonlitMemoryHeal
	local function moonlitMemoryStrikeNow(slot0, slot1, slot2, slot3)
		local slot4, slot5
		slot4 = slot1.strike
		slot4.done = true

		if not slot4.target or not nightmareFlurryRollHelper1(slot4.target) or slot2 and not slot2(slot4.target, slot1.owner, slot0) then
			slot4.target = moonlitMemory.strongest(slot0, slot1.owner, slot2, slot1.strikeRange)
		end

		if not slot4.target or not slot3 then
			return
		end

		slot4.y = slot4.target.y
		slot4.x = slot4.target.x

		slot5 = math.max(0, tonumber(slot4.target.hp) or 0)
		slot3(slot4.target, slot4.amount, slot1.owner, nil, {
			moonlitMemory = true,
			basicAttack = false,
			battleSkillDamage = true
		})

		slot4.dealt = slot5 - math.max(0, tonumber(slot4.target.hp) or 0)
	end
	moonlitMemory.strikeNow = moonlitMemoryStrikeNow
	local function moonlitMemoryTrack(slot0, slot1, slot2, slot3)
		local slot4, slot5
		if slot1.finished then
			return
		end

		slot4 = slot1.t or 0

		if nightmareFlurryRollHelper1(slot1.owner) then
			slot1.y = slot1.owner.y
			slot1.x = slot1.owner.x
		end

		if slot1.state == "charge" then
			if not nightmareFlurryRollHelper1(slot1.owner) then
				slot1.finished = true
			end

			return
		end

		if slot1.state == "memory" then
			if not nightmareFlurryRollHelper1(slot1.owner) then
				slot1.endT = slot4
				slot1.state = "fade"

				moonlitMemoryTrackHelper1(slot0, slot1)

				return
			end

			if slot4 < slot1.span then
				return
			end

			moonlitMemoryTrackHelper1(slot0, slot1)

			slot1.endT = slot1.span
			slot1.heals = moonlitMemory.plan(slot0, slot1.stored, slot1.maxTargets, slot1.split, slot1.owner)

			if (slot1.strikeRatio or 0) > 0 and (slot1.stored or 0) > 0 and moonlitMemory.strongest(slot0, slot1.owner, slot2, slot1.strikeRange) then
				slot1.strike = {
					target = slot5,
					amount = slot1.stored * slot1.strikeRatio,
					x = slot5.x,
					y = slot5.y
				}
			end

			slot1.state = (slot1.heals[1] or slot1.strike) and "release" or "fade"
		elseif slot1.state == "release" then
			if not slot1.healed and slot4 >= slot1.endT + moonlitMemory.RELEASE then
				moonlitMemory.heal(slot0, slot1)
			end

			if slot1.strike and not slot5.done then
				if slot5.target and nightmareFlurryRollHelper1(slot5.target) then
					slot5.y = slot5.target.y
					slot5.x = slot5.target.x
				end

				if slot4 >= slot1.endT + (slot1.strikeDelay or moonlitMemory.RELEASE) then
					moonlitMemory.strikeNow(slot0, slot1, slot2, slot3)
				end
			end

			if slot4 >= slot1.endT + math.max(moonlitMemory.RELEASE, slot5 and slot1.strikeDelay or 0) + moonlitMemory.LINGER then
				slot1.finished = true
			end
		elseif slot4 >= (slot1.endT or 0) + moonlitMemory.FADE then
			slot1.finished = true
		end
	end
	moonlitMemory.track = moonlitMemoryTrack
	local function moonlitMemoryEndBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.skill and slot5.skill.kind == "MoonlitMemory" and slot5.skill.memoryCast then
				moonlitMemory.finishCast(slot5)
			end
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "moonlit_memory" then
				slot5.finished = true
			end
		end

		if slot0 then
			slot0._moonlitMemories = nil
		end
	end
	moonlitMemory.endBattle = moonlitMemoryEndBattle
end

do -- spellEcho
	spellEcho = { BREAK = 0.55, ECHO_MAX = 6, ECHO_IDLE = 0.7, ECHO_MIN = 0.5, ARM_WAIT = 3, ARM_DELAY = 0.25, RATIO = 0.5, WINDOW = 5, FLY = 0.3, ORB_Y = 15, FIRST = 2, FADE = 0.5 }
	local spellEchoCORE = { [14258687] = true, [13195722] = true, [15451135] = true }
	spellEcho.CORE = spellEchoCORE
	spellEcho.canAct = chainSpear.canAct
	local function riftArsenalChargeTipHelper2()
		return require("src.game.projectiles").spellblade_vortex
	end
	local function spellEchoRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	spellEcho.runtime = spellEchoRuntime
	local function rupturingDescentAwaitedHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0 and not slot0._venomMawSwallowed
	end
	local function spellEchoPickHelper1(slot0)
		return slot0.isSummon or slot0.isClone or slot0.isShadowMinion or slot0.isFireSpirit or slot0.isFlameSpirit or slot0.isHusk or slot0.isUndyingSoul or slot0._itemOwner or slot0.isDecoyDummy or slot0.isGuardianGolem
	end
	local function spellEchoOrbOf(slot0)
		local slot1
		slot1 = slot0 and slot0._spellEchoOrb

		if not slot1 or slot1.finished then
			return nil
		end

		return slot1
	end
	spellEcho.orbOf = spellEchoOrbOf
	local function spellEchoEchoable(slot0, slot1)
		local slot2
		slot2 = slot0 and slot0.primarySkillDef

		if not slot0 or not slot2 or slot2.activationType ~= "active" or not slot2.runtime or not slot0.skill then
			return false
		end

		if (tonumber(slot2.runtime.cooldown or slot2.cooldown) or 0) <= 0 then
			return false
		end

		if require("src.data.skill").isTimedAttackSkill(slot2) then
			return true
		end

		return not slot1 and (slot2.category or ""):find("heal", 1, true) ~= nil
	end
	spellEcho.echoable = spellEchoEchoable
	local function spellEchoPick(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot7, slot8, slot9, slot10
		slot2, slot3 = nil
		slot4 = spellEcho.runtime(slot1).attackOnly
		slot5 = ipairs
		slot7 = slot0 and slot0.allies or {}

		for slot8, slot9 in slot5(slot7) do
			if slot9 ~= slot1 and rupturingDescentAwaitedHelper1(slot9) and not spellEchoPickHelper1(slot9) and not spellEcho.orbOf(slot9) and spellEcho.echoable(slot9, slot4) and not require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot1, slot9) then
				slot10 = ((slot9.x or 0) - (slot1.x or 0))^2 + ((slot9.y or 0) - (slot1.y or 0))^2

				if not slot3 or slot10 < slot3 then
					slot3 = slot10
					slot2 = slot9
				end
			end
		end

		return slot2
	end
	spellEcho.pick = spellEchoPick
	local function spellEchoUpdateCastHelper2(slot0, slot1, slot2)
		local slot3, slot5, slot6, slot7
		slot3 = ipairs
		slot5 = slot0 and slot0.enemies or {}

		for slot6, slot7 in slot3(slot5) do
			if spellbladeVortex.targetable(slot0, slot1, slot7, slot2) then
				return true
			end
		end

		return false
	end
	local function chainSnipeUpdateCastHelper2(slot0, slot1, slot2)
		slot0._suppressAttack = true
		slot0._casting = true
		slot0._forceAnimT = math.max(0.2, (slot2 or 0) + 0.1)
		slot0._forceAnim = slot1.activeAnim or "attack2"
	end
	local function spellEchoChargeAllHelper1(slot0)
		slot0.orbs = slot0.orbs or {
			slot0.orb
		}

		return slot0.orbs
	end
	local function spellEchoFinishCast(slot0)
		local slot1, slot2, slot3, slot5, slot6, slot7
		slot1 = slot0.skill
		slot2 = slot1 and slot1.echoCast
		slot3 = ipairs
		slot5 = slot2 and spellEchoChargeAllHelper1(slot2) or {}

		for slot6, slot7 in slot3(slot5) do
			if slot7.state == "cast" then
				slot7.finished = true

				if slot7.ally and slot7.ally._spellEchoOrb == slot7 then
					slot7.ally._spellEchoOrb = nil
				end
			end
		end

		if slot1 then
			slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
			slot1.echoCast = nil
			slot1.active = false
			slot1.state = nil
		end

		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	spellEcho.finishCast = spellEchoFinishCast
	local function spellEchoPrime(slot0)
		local slot1
		if not (slot0 and slot0.skill) then
			return
		end

		slot1 = slot0.skill
		slot1.cdT = math.max(tonumber(slot1.cdT) or 0, (slot1.cd or 8) - (tonumber(spellEcho.runtime(slot0).firstReady) or spellEcho.FIRST))
	end
	spellEcho.prime = spellEchoPrime
	local function spellEchoUpdateCast(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6
		slot4 = slot1.skill

		if not spellEcho.canAct(slot1) then
			if slot4.echoCast then
				spellEcho.finishCast(slot1)
			end

			return
		end

		slot5 = slot4.activeAnim or "attack2"

		if slot4.echoCast then
			if not slot1.anim or slot1.anim.name ~= slot5 then
				spellEcho.finishCast(slot1)

				return
			end

			chainSnipeUpdateCastHelper2(slot1, slot4, slot2)

			return
		end

		slot4.cdT = math.min(slot4.cd or 8, (slot4.cdT or 0) + slot2)

		if slot4.cdT < (slot4.cd or 8) then
			return
		end

		slot4.ready = true

		if not slot1.anim or not spellEchoUpdateCastHelper2(slot0, slot1, slot3) then
			return
		end

		if spellEcho.remainingSlots(slot0, slot1) <= 0 then
			return
		end

		if not spellEcho.pick(slot0, slot1) then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot4.cdT = require("src.game.combat").chain_casting.reset(slot4)
		slot4.ready = false
		slot4.active = true
		slot4.state = "active"
		slot4.echoCast = {
			released = false,
			ally = slot6,
			orbs = {}
		}
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingWarriorHit = nil
		slot1._pendingSpearHit = nil

		chainSnipeUpdateCastHelper2(slot1, slot4, slot2)

		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot5
		slot1.anim._desynced = true

		if math.abs((slot6.x or 0) - (slot1.x or 0)) > 1 then
			slot1.facing = (slot6.x or 0) >= (slot1.x or 0) and 1 or -1
		end

		spellEcho.chargeAll(slot0, slot1, slot4.echoCast)
	end
	spellEcho.updateCast = spellEchoUpdateCast
	local function spellEchoChargeAll(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot9, slot10, bonus
		slot3 = spellEcho.remainingSlots(slot0, slot1)
		bonus = require("src.game.awakening").isV10(slot1, slot0) and #spellEchoChargeAllHelper1(slot2) or 0
		slot4 = spellEchoChargeAllHelper1(slot2)
		slot5 = slot2.ally

		for slot9 = #slot4 + 1, slot3 + bonus do
			slot5 = slot5 or spellEcho.pick(slot0, slot1)

			if not slot5 then
				break
			end

			slot4[slot9] = spellEcho.charge(slot0, slot1, slot5, slot9)
			slot5 = nil
		end

		for slot9, slot10 in ipairs(slot4) do
			slot10.count = #slot4
		end

		slot2.orb = slot4[1]

		return slot2.orb
	end
	spellEcho.chargeAll = spellEchoChargeAll
	local function spellEchoFrameDuration(slot0, slot1, slot2)
		local slot3
		slot3 = slot0.skill

		if not slot3 or not slot3.echoCast or not slot0.anim or slot0.anim.name ~= (slot3.activeAnim or "attack2") then
			return slot1, slot2
		end

		return slot3.animationSpeed or 0.075, 1
	end
	spellEcho.frameDuration = spellEchoFrameDuration
	local spellEchoCoreCache = {}
	local function spellEchoCoreOf(slot0)
		local slot1, slot2
		slot1 = spellEcho.runtime(slot0).core

		if type(slot1) ~= "table" then
			return spellEcho.CORE
		end

		slot2 = spellEchoCoreCache[slot1]

		if not slot2 then
			slot2 = {}

			for slot6, slot7 in ipairs(slot1) do
				slot2[slot7] = true
			end

			spellEchoCoreCache[slot1] = slot2
		end

		return slot2
	end
	spellEcho.coreOf = spellEchoCoreOf
	local function spellEchoOrbPixel(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot18, slot22, slot23, slot24, slot25, slot26
		slot3 = slot3 or spellEcho.CORE
		slot4 = slot0 and slot0.quads and slot0.quads[slot1]

		if not slot4 or not slot4[math.max(1, math.min(#slot4, slot2 or 1))] or not slot0.imageData then
			return nil
		end

		slot10, slot12, slot8, slot9 = slot5:getViewport()
		slot0._spellEchoOrbs = slot0._spellEchoOrbs or {}

		if slot0._spellEchoOrbs[slot10 .. ":" .. slot12 .. (slot3 == spellEcho.CORE and "" or ":c")] == nil then
			slot12 = 0
			slot13 = 0
			slot14 = 0
			slot18 = slot9

			for slot18 = 0, math.min(slot18, 16) - 1 do
				for slot22 = 0, slot8 - 1 do
					slot23, slot24, slot25, slot26 = slot0.imageData:getPixel(slot6 + slot22, slot7 + slot18)

					if slot26 > 0 and slot3[math.floor(slot23 * 255 + 0.5) * 65536 + math.floor(slot24 * 255 + 0.5) * 256 + math.floor(slot25 * 255 + 0.5)] then
						slot14 = slot14 + 1
						slot13 = slot13 + slot18 + 0.5
						slot12 = slot12 + slot22 + 0.5
					end
				end
			end

			slot0._spellEchoOrbs[slot10] = slot14 > 0 and {
				slot12 / slot14,
				slot13 / slot14
			} or false
		end

		return slot11 and slot11[1], slot11 and slot11[2]
	end
	spellEcho.orbPixel = spellEchoOrbPixel
	local function spellEchoSource(slot0, slot1, slot2)
		local slot3, slot4
		if not slot2 and (not slot0.getUnitAssetForAlly or not slot0:getUnitAssetForAlly(slot1)) or not slot1.anim then
			return nil
		end

		slot3, slot4 = spellEcho.orbPixel(slot2, slot1.anim.name, slot1.anim.frame, spellEcho.coreOf(slot1))

		if not slot3 then
			return nil
		end

		return riftArsenalChargeTipHelper2().spritePoint(slot0, slot1, slot2, slot3, slot4, false, true)
	end
	spellEcho.source = spellEchoSource
	local function spellEchoAtkOf(slot0)
		return (tonumber(slot0 and slot0.dmg) or 5) * (tonumber(slot0 and slot0._forestDmgMul) or 1)
	end
	spellEcho.atkOf = spellEchoAtkOf
	local function spellEchoCharge(slot0, slot1, slot2, slot3)
		local slot4, slot5
		slot4 = spellEcho.runtime(slot1)
		slot5 = {
			kind = "spell_echo",
			t = 0,
			count = 1,
			state = "cast",
			dur = math.huge,
			owner = slot1,
			ally = slot2,
			bf = slot0,
			style = slot4.style,
			window = tonumber(slot4.duration) or spellEcho.WINDOW,
			ratio = tonumber(slot4.ratio) or spellEcho.RATIO,
			hits = {},
			ownAtk = slot4.ownAtk and true or nil,
			ownerAtk = spellEcho.atkOf(slot1),
			attackOnly = slot4.attackOnly and true or nil,
			index = slot3 or 1,
			orbY = tonumber(slot4.orbY),
			fly = tonumber(slot4.flyTime) or spellEcho.FLY,
			pixel = math.max(1, math.floor(riftArsenalChargeTipHelper2().drawSize(slot0) / 32 + 0.5)),
			casterAsset = slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1)
		}
		slot5.sx, slot5.sy = spellEcho.source(slot0, slot1, slot5.casterAsset)

		if not slot5.sx then
			slot5.sy = (slot1.y or 0) - 12 * slot5.pixel
			slot5.sx = slot1.x or 0
		end

		slot2._spellEchoOrb = slot5

		spellEcho.place(slot0, slot5)

		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot5

		return slot5
	end
	spellEcho.charge = spellEchoCharge
	local function spellEchoPlace(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7
		if not rupturingDescentAwaitedHelper1(slot1.ally) then
			return
		end

		if not (slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot2) or slot1.asset) then
			return
		end

		slot1.asset = slot3
		slot4 = slot3.bounds and slot3.bounds.idle and slot3.bounds.idle[1]
		slot5 = require("src.ui.widgets").sprite_anchor.idleFootX(slot3) or slot4 and slot4.x + slot4.w * 0.5 or (slot3.frameW or 32) * 0.5
		slot6 = (slot4 and slot4.y or 0) - (slot1.orbY or spellEcho.ORB_Y)
		slot7, slot1.y = riftArsenalChargeTipHelper2().spritePoint(slot0, slot2, slot3, slot5, slot6, false, true)
		slot1.texel = math.max(1, math.abs(riftArsenalChargeTipHelper2().spritePoint(slot0, slot2, slot3, slot5 + 1, slot6, false, true) - slot7))
		slot1.x = slot7
	end
	spellEcho.place = spellEchoPlace
	local function spellEchoOnAnimation(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot12, slot13, slot14, slot15
		slot3 = slot1.skill
		slot4 = slot3 and slot3.echoCast

		if not slot4 then
			return
		end

		slot5 = slot3.activeAnim or "attack2"

		if not spellEcho.canAct(slot1) or not slot1.anim or slot1.anim.name ~= slot5 then
			spellEcho.finishCast(slot1)

			return
		end

		slot7, slot8 = spellEcho.source(slot0, slot1, slot2)

		for slot12, slot13 in ipairs(spellEchoChargeAllHelper1(slot4)) do
			if slot7 and slot13.state == "cast" then
				slot13.sy = slot8
				slot13.sx = slot7
			end
		end

		if not slot4.released and (slot1.anim.frame or 1) >= (slot3.releaseFrame or 5) then
			slot4.released = true

			for slot12, slot13 in ipairs(slot6) do
				if slot13.state == "cast" then
					if not rupturingDescentAwaitedHelper1(slot13.ally) then
						slot13.finished = true

						if slot13.ally and slot13.ally._spellEchoOrb == slot13 then
							slot13.ally._spellEchoOrb = nil
						end

						if spellEcho.pick(slot0, slot1) then
							slot15 = spellEcho.charge(slot0, slot1, slot14, slot12)
							slot15.sy = slot13.sy
							slot15.sx = slot13.sx
							slot15.count = slot13.count
							slot13 = slot15
							slot6[slot12] = slot15
						end
					end

					if not slot13.finished then
						spellEcho.release(slot0, slot13)
					end
				end
			end

			slot4.orb = slot6[1]
			slot4.ally = slot4.orb and slot4.orb.ally
		end

		slot9 = slot2 and slot2.animations and slot2.animations[slot5]

		if slot1.anim.frame > (slot9 and slot9.frames or 8) then
			spellEcho.finishCast(slot1)
		end
	end
	spellEcho.onAnimation = spellEchoOnAnimation
	local function spellEchoRelease(slot0, slot1)
		slot1.flyAt = slot1.t or 0
		slot1.state = slot1.state == "cast" and "fly" or slot1.state
		slot1.fromY = slot1.sy
		slot1.fromX = slot1.sx
	end
	spellEcho.release = spellEchoRelease
	local function spellEchoAllyCastHelper1(slot0, slot1)
		return rupturingDescentAwaitedHelper1(slot0) and slot1 and (slot1.state == "active" or slot1.state == "casting" or slot1.state == "precast")
	end
	local function spellEchoAllyCast(slot0)
		local slot1, slot2, slot3
		if not spellEcho.orbOf(slot0) or slot1.ally ~= slot0 then
			return
		end

		if not slot0.skill or spellEchoAllyCastHelper1(slot0, slot2) or not spellEcho.echoable(slot0, slot1.attackOnly) then
			return
		end

		slot3 = slot1.t or 0

		if slot1.state == "watch" then
			slot1.skill = slot2
			slot1.lastAt = slot3
			slot1.captureAt = slot3
			slot1.state = "capture"
			slot1.events = {}
			slot1.captureCast = nil
		elseif slot1.state == "arm" then
			slot1.lastAt = slot3
			slot1.echoAt = slot3
			slot1.state = "echo"
			slot0._spellEchoActive = slot1
		end
	end
	spellEcho.allyCast = spellEchoAllyCast
	local function spellEchoScaleHelper1(slot0)
		local slot1
		slot1 = slot0 and slot0._spellEchoActive

		if slot1 and not slot1.finished and slot1.state == "echo" and slot1.ally == slot0 then
			return slot1
		end

		return nil
	end
	local function spellEchoFactor(slot0)
		local slot1, slot2, slot3
		slot1 = slot0.ratio or spellEcho.RATIO

		if slot0.ownAtk then
			slot3 = spellEcho.atkOf(slot0.ally)

			if (rupturingDescentAwaitedHelper1(slot0.owner) and spellEcho.atkOf(slot0.owner) or slot0.ownerAtk) and slot3 > 0 then
				slot1 = slot1 * slot2 / slot3
			end
		end

		return slot1
	end
	spellEcho.factor = spellEchoFactor
	local function spellEchoScale(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6
		if not spellEchoScaleHelper1(slot3) or not slot5 or not slot1 or slot1.side ~= "enemy" or (tonumber(slot2) or 0) <= 0 then
			return slot2
		end

		if (slot4 or {}).basicAttack or slot4.itemDamage or slot4.fromItem or slot4.imprintDamage or slot4.reflected or slot4.reflection then
			return slot2
		end

		slot6.lastAt = slot6.t or 0
		slot6.hits[#slot6.hits + 1] = {
			at = slot6.t or 0,
			target = slot1,
			x = slot1.x,
			y = slot1.y
		}

		return slot2 * spellEcho.factor(slot6)
	end
	spellEcho.scale = spellEchoScale
	local function spellEchoScaleHeal(slot0, slot1, slot2, slot3, slot4)
		local slot5
		slot5 = spellEchoScaleHelper1(slot1)

		if not slot5 or (tonumber(slot3) or 0) <= 0 or not slot2 then
			return slot3
		end

		slot5.lastAt = slot5.t or 0
		slot5.hits[#slot5.hits + 1] = {
			heal = true,
			at = slot5.t or 0,
			target = slot2,
			x = slot2.x,
			y = slot2.y
		}

		return slot3 * spellEcho.factor(slot5)
	end
	spellEcho.scaleHeal = spellEchoScaleHeal
	local function spellEchoFade(slot0, slot1)
		slot0.endAt = slot1 or slot0.t or 0
		slot0.state = "fade"
	end
	spellEcho.fade = spellEchoFade
	local function spellEchoArmHelper1(slot0, slot1)
		return slot0.owner == slot1 or slot0.caster == slot1 or slot0.source == slot1
	end
	local function spellEchoArmHelper2(slot0, slot1, slot2, slot3)
		local slot4, slot6, slot7, slot8, slot12, slot13
		slot4 = ipairs
		slot6 = {
			slot0.vfx or {},
			slot0.projectiles or {}
		}

		for slot7, slot8 in slot4(slot6) do
			for slot12, slot13 in ipairs(slot8) do
				if slot13 ~= slot1 and spellEchoArmHelper1(slot13, slot1.ally) and slot13._spellEchoSeen == nil and (slot2 ~= "_spellEcho" or not slot13.basicAttack) then
					slot13._spellEchoSeen = true
					slot13[slot2] = slot3
				end
			end
		end
	end
	local function spellEchoArm(slot0, slot1, slot2)
		local slot3
		if require("src.game.awakening").isV10(slot1.owner, slot0) and slot1.attackOnly then
			slot1.echoAt = slot2 or slot1.t or 0
			slot1.state = "echo"
			slot1.awakeningCast = require("src.game.awakening").mirrorCast(slot0, slot1.owner)

			return
		end

		slot1.armAt = slot2 or slot1.t or 0
		slot1.state = "arm"

		spellEchoArmHelper2(slot0, slot1, "_spellEchoBefore", true)

		if slot1.skill then
			slot1.cdBefore = slot3.cdT
			slot3.cdT = math.max(tonumber(slot3.cdT) or 0, tonumber(slot3.cd) or 0)
			slot3.ready = true
		end
	end
	spellEcho.arm = spellEchoArm
	local function spellEchoEndEcho(slot0, slot1)
		local slot2, slot3
		slot2 = slot0.ally

		if slot2 and slot2._spellEchoActive == slot0 then
			slot2._spellEchoActive = nil
		end

		slot3 = slot0.skill

		if slot3 and slot3.cd and slot0.echoAt and slot0.captureAt then
			slot3.cdT = math.min(slot3.cd, (tonumber(slot3.cdT) or 0) + (slot0.echoAt - slot0.captureAt))
		end

		slot0.endAt = slot1
		slot0.state = "break"
	end
	spellEcho.endEcho = spellEchoEndEcho
	local function spellEchoTrack(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6
		if slot1.finished then
			return
		end

		slot1.bf = slot0
		slot4 = slot1.t or 0
		slot5 = slot1.ally

		spellEcho.place(slot0, slot1)

		if slot1.state == "cast" then
			if not rupturingDescentAwaitedHelper1(slot1.owner) or not rupturingDescentAwaitedHelper1(slot5) then
				slot1.finished = true

				if slot5 and slot5._spellEchoOrb == slot1 then
					slot5._spellEchoOrb = nil
				end
			end

			return
		end

		if slot1.state == "fly" then
			if not rupturingDescentAwaitedHelper1(slot5) then
				spellEcho.fade(slot1, slot4)

				return
			end

			if (slot1.fly or spellEcho.FLY) <= slot4 - slot1.flyAt then
				slot1.watchAt = slot4
				slot1.state = "watch"
			end

			return
		end

		if slot1.state == "watch" then
			if not rupturingDescentAwaitedHelper1(slot5) or slot1.window <= slot4 - slot1.watchAt then
				spellEcho.fade(slot1, slot4)
			end

			return
		end

		if slot1.state == "capture" then
			if not rupturingDescentAwaitedHelper1(slot5) then
				spellEcho.fade(slot1, slot4)

				return
			end

			if spellEchoAllyCastHelper1(slot5, slot1.skill) or spellEcho.pendingCapture(slot0, slot1) then
				slot1.lastAt = slot4
			elseif spellEcho.ARM_DELAY <= slot4 - slot1.lastAt then
				spellEcho.arm(slot0, slot1, slot4)
			end

			return
		end

		if slot1.state == "arm" then
			spellEchoArmHelper2(slot0, slot1, "_spellEchoBefore", true)

			if rupturingDescentAwaitedHelper1(slot5) and spellEchoAllyCastHelper1(slot5, slot1.skill) then
				slot1.lastAt = slot4
				slot1.echoAt = slot4
				slot1.state = "echo"
				slot5._spellEchoActive = slot1

				return
			end

			if not rupturingDescentAwaitedHelper1(slot5) or spellEcho.ARM_WAIT <= slot4 - slot1.armAt then
				if slot1.skill and slot1.cdBefore and not spellEchoAllyCastHelper1(slot5, slot6) then
					slot6.ready = (slot1.cdBefore or 0) >= (slot6.cd or 0)
					slot6.cdT = slot1.cdBefore
				end

				spellEcho.fade(slot1, slot4)
			end

			return
		end

		if slot1.state == "echo" then
			if require("src.game.awakening").isV10(slot1.owner, slot0) and slot1.attackOnly then
				spellEcho.replay(slot0, slot1, slot4, slot2)

				return
			end

			spellEchoArmHelper2(slot0, slot1, "_spellEcho", slot1)

			if spellEchoAllyCastHelper1(slot5, slot1.skill) then
				slot1.lastAt = slot4
			end

			if spellEcho.ECHO_MAX <= slot4 - slot1.echoAt or not rupturingDescentAwaitedHelper1(slot5) or spellEcho.ECHO_MIN <= slot6 and spellEcho.ECHO_IDLE <= slot4 - (slot1.lastAt or slot4) then
				spellEcho.endEcho(slot1, slot4)
			end

			return
		end

		if (slot1.state == "break" and spellEcho.BREAK or spellEcho.FADE) <= slot4 - (slot1.endAt or slot4) then
			slot1.finished = true

			if slot5 and slot5._spellEchoOrb == slot1 then
				slot5._spellEchoOrb = nil
			end
		end
	end
	spellEcho.track = spellEchoTrack
	local function spellEchoEndBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.skill and slot5.skill.kind == "SpellEcho" and slot5.skill.echoCast then
				spellEcho.finishCast(slot5)
			end

			slot5._spellEchoActive = nil
			slot5._spellEchoOrb = nil
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "spell_echo" then
				slot5.finished = true
			end
		end
	end
	spellEcho.endBattle = spellEchoEndBattle
	local function spellEchoRecord(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7
		if not spellEcho.orbOf(slot1) or slot5.state ~= "capture" or not require("src.game.awakening").isV10(slot5.owner, slot0) or not slot5.attackOnly then
			return
		end

		if not (slot4 or {}).battleSkillDamage and not slot4.skillDamage and not slot4.skillAttack and not slot4.skillBig or slot4.basicAttack or slot4.awakeningDamage or slot4.indirect or slot4.itemDamage or slot4.imprintDamage or slot4.reflected or slot4.dot or slot4.burn or slot4.bleed or slot4.poison then
			return
		end

		if spellEcho.atkOf(slot1) <= 0 then
			return
		end

		slot7 = slot4.awakeningCast or slot1._awakening and slot1._awakening.cast

		if slot5.captureCast and slot7 and slot5.captureCast ~= slot7 then
			return
		end

		slot5.captureCast = slot5.captureCast or slot7
		slot5.events = slot5.events or {}
		slot5.events[#slot5.events + 1] = {
			target = slot2,
			coefficient = slot3 / slot6,
			at = (slot5.t or 0) - (slot5.captureAt or 0)
		}
		slot5.lastAt = slot5.t or 0
	end
	spellEcho.record = spellEchoRecord
	local function spellEchoPendingCapture(slot0, slot1)
		local slot2, slot3, slot5, slot6, slot7, slot11, slot12
		if not slot1.attackOnly or not require("src.game.awakening").isV10(slot1.owner, slot0) then
			return false
		end

		slot1.captureCast = slot1.captureCast or slot1.ally and slot1.ally._awakening and slot1.ally._awakening.cast
		slot3 = ipairs
		slot5 = {
			slot0.projectiles or {},
			slot0.vfx or {}
		}

		for slot6, slot7 in slot3(slot5) do
			for slot11, slot12 in ipairs(slot7) do
				if slot12 ~= slot1 and (slot12.owner == slot1.ally or slot12._damageSource == slot1.ally) and not slot12.basicAttack and not slot12.finished and slot12.alive ~= false and slot12.awakeningCast and slot12.awakeningCast == slot2 then
					if slot12.kind == "arrow_rain" and slot12.finished then
						-- Nothing
					elseif slot12.kind == "frost_spike_ground" and slot12._shatterDealt then
						-- Nothing
					elseif not slot12.t or not slot12.dur or slot12.dur > slot12.t then
						return true
					end
				end
			end
		end

		return false
	end
	spellEcho.pendingCapture = spellEchoPendingCapture
	local function spellEchoRemainingSlots(slot0, slot1)
		local slot2, slot3, slot4, slot6, slot7, slot8
		slot2 = math.max(1, math.floor(tonumber(spellEcho.runtime(slot1).maxTargets) or 1))

		if not require("src.game.awakening").isV10(slot1, slot0) then
			return slot2
		end

		slot3 = 0
		slot4 = ipairs
		slot6 = slot0.vfx or {}

		for slot7, slot8 in slot4(slot6) do
			if slot8.kind == "spell_echo" and slot8.owner == slot1 and not slot8.finished and slot8.state ~= "fade" and slot8.state ~= "break" then
				slot3 = slot3 + 1
			end
		end

		return math.max(0, slot2 - slot3)
	end
	spellEcho.remainingSlots = spellEchoRemainingSlots
	local function spellEchoReplay(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot7, slot8, slot9, slot10, slot12, slot13, slot14, slot15
		if not rupturingDescentAwaitedHelper1(slot1.owner) then
			spellEcho.fade(slot1, slot2)

			return
		end

		slot4 = require("src.game.awakening")
		slot1.replayIndex = slot1.replayIndex or 1
		slot5 = slot1.events or {}

		while slot5[slot1.replayIndex] and slot2 - slot1.echoAt + 1e-09 >= slot5[slot1.replayIndex].at - (slot5[1] and slot5[1].at or 0) do
			slot1.replayIndex = slot1.replayIndex + 1

			if not rupturingDescentAwaitedHelper1(slot5[slot1.replayIndex].target) then
				slot9 = nil
				slot10 = ipairs
				slot12 = slot0.enemies or {}

				for slot13, slot14 in slot10(slot12) do
					if rupturingDescentAwaitedHelper1(slot14) and (not slot3 or slot3(slot14, slot1.owner, slot0)) and not require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot1.owner, slot14) then
						slot15 = ((slot14.x or 0) - (slot7.target.x or 0))^2 + ((slot14.y or 0) - (slot7.target.y or 0))^2

						if not slot9 or slot15 < slot9 then
							slot9 = slot15
							slot8 = slot14
						end
					end
				end
			end

			if rupturingDescentAwaitedHelper1(slot8) and (not slot3 or slot3(slot8, slot1.owner, slot0)) and not require("src.game.unit_abilities").dimensional_duel.separated(slot0, slot1.owner, slot8) then
				slot4.extra(slot0, slot1.owner, slot8, slot4.beforeDamage(slot0, slot1.owner, slot8, slot7.coefficient * spellEcho.atkOf(slot1.owner) * (slot1.ratio or 0.8), {
					battleSkillDamage = true,
					awakeningCast = slot1.awakeningCast
				}))

				slot1.hits[#slot1.hits + 1] = {
					at = slot2,
					target = slot8,
					x = slot8.x,
					y = slot8.y
				}
			end
		end

		if not slot5[slot1.replayIndex] then
			slot1.endAt = slot2
			slot1.state = "break"
		end
	end
	spellEcho.replay = spellEchoReplay
end

do -- nightmareFlurry
	nightmareFlurry = {}
	local function nightmareFlurryBeginHelper1()
		return require("src.game.projectiles").spellblade_vortex
	end
	nightmareFlurry.canAct = chainSpear.canAct
	nightmareFlurry.targetable = spellbladeVortex.targetable
	local function nightmareFlurryScript(slot0)
		local slot1, slot5
		slot1 = {
			{
				f = 1,
				d = 0.1
			},
			{
				f = 2,
				d = 0.1
			},
			{
				f = 3,
				d = 0.16
			}
		}

		for slot5 = 1, slot0 do
			slot1[#slot1 + 1] = {
				f = 4,
				d = slot5 == slot0 and 0.22 or 0.14,
				stab = slot5
			}

			if slot5 < slot0 then
				slot1[#slot1 + 1] = {
					f = 3,
					d = slot5 == slot0 - 1 and 0.12 or 0.08
				}
			end
		end

		for slot5 = 5, 9 do
			slot1[#slot1 + 1] = {
				d = 0.1,
				f = slot5
			}
		end

		return slot1
	end
	nightmareFlurry.script = nightmareFlurryScript
	nightmareFlurry.SCRIPT = nightmareFlurry.script(3)
	local function nightmareFlurryAfter(slot0)
		local slot4
		for slot4 = #slot0, 1, -1 do
			if slot0[slot4].stab then
				return slot4 + 1
			end
		end

		return 1
	end
	nightmareFlurry.after = nightmareFlurryAfter
	nightmareFlurry.AFTER = nightmareFlurry.after(nightmareFlurry.SCRIPT)
	local nightmareFlurryScriptCache = {}
	local function nightmareFlurryScriptOf(slot0)
		local slot1, slot3
		slot1 = math.max(1, math.floor(tonumber(nightmareFlurry.runtime(slot0).jabs) or 3))
		slot3 = nightmareFlurryScriptCache[slot1]

		if not slot3 then
			slot3 = nightmareFlurry.script(slot1)
			nightmareFlurryScriptCache[slot1] = slot3
		end

		return nightmareFlurryScriptCache[slot1]
	end
	nightmareFlurry.scriptOf = nightmareFlurryScriptOf
	local function nightmareFlurryAnim(slot0)
		return slot0 and slot0.skill and slot0.skill.activeAnim or nightmareFlurry.runtime(slot0).activeAnim or "attack3"
	end
	nightmareFlurry.anim = nightmareFlurryAnim
	nightmareFlurry.REACH = 40
	nightmareFlurry.LINGER = 0.6
	local nightmareFlurrySTEPS = { 0.4, 0.4, 1.2 }
	nightmareFlurry.STEPS = nightmareFlurrySTEPS
	local function nightmareFlurryRandom()
		return (love and love.math and love.math.random or math.random)()
	end
	nightmareFlurry.random = nightmareFlurryRandom
	local function nightmareFlurryRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	nightmareFlurry.runtime = nightmareFlurryRuntime
	local function nightmareFlurryMatches(slot0)
		return slot0 ~= nil and slot0.skill ~= nil and slot0.skill.kind == "NightmareFlurry"
	end
	nightmareFlurry.matches = nightmareFlurryMatches
	local function moonlitMemoryBeginHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function nightmareFlurryStabTime(slot0, slot1)
		local slot2, slot3, slot5, slot6, slot7
		slot2 = 0
		slot3 = ipairs
		slot5 = slot1 or nightmareFlurry.SCRIPT

		for slot6, slot7 in slot3(slot5) do
			if slot7.stab == slot0 then
				return slot2
			end

			slot2 = slot2 + slot7.d
		end
	end
	nightmareFlurry.stabTime = nightmareFlurryStabTime
	local function nightmareFlurryDuration(slot0)
		local slot1, slot2, slot4, slot5, slot6
		slot1 = 0
		slot2 = ipairs
		slot4 = slot0 or nightmareFlurry.SCRIPT

		for slot5, slot6 in slot2(slot4) do
			slot1 = slot1 + slot6.d
		end

		return slot1
	end
	nightmareFlurry.duration = nightmareFlurryDuration
	local function nightmareFlurryBarFill(slot0)
		local slot1, slot2
		slot1 = slot0.skill
		slot2 = tonumber(nightmareFlurry.runtime(slot0).internalCooldown) or 2

		return 1 - math.max(0, math.min(1, (slot1.flurryCooldown or 0) / math.max(0.001, slot2)))
	end
	nightmareFlurry.barFill = nightmareFlurryBarFill
	local function nightmareFlurryRoll(slot0, slot1, slot2)
		local slot3, slot4, slot5
		slot3 = slot1 and slot1.skill

		if not nightmareFlurry.matches(slot1) or not slot2 or slot2.basicAttack ~= true or not moonlitMemoryBeginHelper1(slot1) then
			return false
		end

		slot4 = nightmareFlurry.runtime(slot1)

		if slot3.state == "active" or (slot1.rank or 1) < (tonumber(slot4.minRank) or 2) then
			return false
		end

		if slot2.crossfireAttack or slot2.overdriveChop or slot1._isBraceAttack or not nightmareFlurry.canAct(slot1) then
			return false
		end

		if _G.__slotIsAllySkillBlockedByLizardWarlord and _G.__slotIsAllySkillBlockedByLizardWarlord(slot0, slot1) then
			return false
		end

		slot5 = require("src.game.awakening").param(slot1, "H21", "per_battle") > 0 and not slot1._awakeningOpeningFlurry

		if not slot3.flurryForced then
			if (slot3.flurryCooldown or 0) > 0 then
				return false
			end

			if not slot5 and nightmareFlurry.random() >= (tonumber(slot4.chance) or 0.2) then
				return false
			end
		end

		slot3.flurryForced = nil

		nightmareFlurry.begin(slot0, slot1, slot2.target)

		if slot5 then
			slot1._awakeningOpeningFlurry = true
			slot3.flurryCast.awakeningOpening = true
		end

		return true
	end
	nightmareFlurry.roll = nightmareFlurryRoll
	local function nightmareFlurryBegin(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7
		slot3 = slot1.skill
		slot4 = nightmareFlurry.runtime(slot1)
		slot3.flurryCooldown = tonumber(slot4.internalCooldown) or 2
		slot3.targetRef = slot2
		slot3.active = true
		slot3.state = "active"
		slot1._pendingCavalryHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot5 = nightmareFlurry.anim(slot1)
		slot6 = nightmareFlurry.scriptOf(slot1)
		slot1._forceAnimT = 0.2
		slot1._forceAnim = slot5
		slot1.anim = slot1.anim or {}
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot5
		slot1.anim._desynced = true
		slot7 = {
			t = 0,
			kind = "nightmare_flurry",
			owner = slot1,
			target = slot2,
			dur = math.huge,
			stabs = {},
			pixel = math.max(1, math.floor(nightmareFlurryBeginHelper1().drawSize(slot0) / 32 + 0.5)),
			style = slot4.style,
			firstAt = nightmareFlurry.stabTime(1, slot6),
			jabs = #(slot4.steps or nightmareFlurry.STEPS),
			asset = slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1)
		}
		slot1._nightmareFlurryFx = slot7
		slot3.flurryCast = {
			hits = 0,
			shown = 1,
			step = 1,
			target = slot2,
			fx = slot7,
			anim = slot5,
			script = slot6
		}
		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot7

		nightmareFlurry.track(slot0, slot7)

		return slot3.flurryCast
	end
	nightmareFlurry.begin = nightmareFlurryBegin
	local function nightmareFlurryFinish(slot0)
		local slot1, slot2
		slot1 = slot0.skill
		slot2 = slot1 and slot1.flurryCast
		if slot0.skill and slot1.flurryCast and slot2.fx and not slot2.fx.endT then
			slot2.fx.endT = slot2.fx.t or 0
		end

		if slot1 then
			slot1.targetRef = nil
			slot1.flurryCast = nil
			slot1.active = false
			slot1.state = nil
		end

		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	nightmareFlurry.finish = nightmareFlurryFinish
	local function nightmareFlurryUpdateCast(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7
		slot6 = slot1.skill

		if slot5 then
			slot6.flurryForced = true
		end

		if (slot6.flurryCooldown or 0) > 0 then
			slot6.flurryCooldown = math.max(0, slot6.flurryCooldown - math.max(0, slot2 or 0))
		end

		if slot6.state ~= "active" then
			return
		end

		slot7 = slot6.flurryCast

		if not nightmareFlurry.canAct(slot1) or not slot7 or not slot1.anim or slot1.anim.name ~= slot7.anim then
			nightmareFlurry.finish(slot1)

			return
		end

		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, (slot2 or 0) + 0.1)
		slot1._forceAnim = slot7.anim
	end
	nightmareFlurry.updateCast = nightmareFlurryUpdateCast
	local function nightmareFlurryFrameDuration(slot0, slot1, slot2)
		local slot3, slot4, slot5
		slot3 = slot0.skill
		slot4 = slot3 and slot3.flurryCast

		if not slot4 or not slot0.anim or slot0.anim.name ~= slot4.anim then
			return slot1, slot2
		end

		slot5 = slot4.script[slot4.step]

		return (slot5 and slot5.d) or slot1, 1
	end
	nightmareFlurry.frameDuration = nightmareFlurryFrameDuration
	local function nightmareFlurryReachable(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13
		slot4 = (slot1.facing or 1) < 0 and -1 or 1
		slot5 = (slot1.distance or 55) + 1
		slot6, slot7 = nil
		slot8 = ipairs
		slot10 = slot0.enemies or {}

		for slot11, slot12 in slot8(slot10) do
			if nightmareFlurry.targetable(slot0, slot1, slot12, slot2) and ((slot12.x or 0) - (slot1.x or 0)) * slot4 >= 0 and (slot3 and slot3(slot1, slot12) or ((slot12.x or 0) - (slot1.x or 0))^2 + ((slot12.y or 0) - (slot1.y or 0))^2) <= slot5 * slot5 and (not slot7 or slot13 < slot7) then
				slot7 = slot13
				slot6 = slot12
			end
		end

		return slot6
	end
	nightmareFlurry.reachable = nightmareFlurryReachable
	local function nightmareFlurryStab(slot0, slot1, slot2, slot3, slot4, slot5, slot6, slot7)
		local slot8, slot9, slot10
		slot8 = slot2.target

		if slot3 > 1 and not nightmareFlurry.targetable(slot0, slot1, slot8, slot5) and slot2.awakeningKilled and not slot2.awakeningTransferred and require("src.game.awakening").has(slot1, "H20") and require("src.game.awakening").isV10(slot1) then
			slot9 = nightmareFlurry.reachable(slot0, slot1, slot5, slot6)

			if slot9 then
				slot2.target = slot9
				slot8 = slot9
				slot2.awakeningTransferred = true
				slot2.over = false

				if slot2.fx then
					slot2.fx.target = slot8
				end
			end
		end

		if slot3 == 1 and not nightmareFlurry.targetable(slot0, slot1, slot8, slot5) then
			slot8 = nightmareFlurry.reachable(slot0, slot1, slot5, slot6)
			slot2.target = slot8

			if slot2.fx then
				slot2.fx.target = slot8
			end
		end

		slot9 = slot2.fx

		if slot9 then
			nightmareFlurry.track(slot0, slot9)
		end

		slot10 = nightmareFlurry.runtime(slot1).steps or nightmareFlurry.STEPS

		if not nightmareFlurry.targetable(slot0, slot1, slot8, slot5) then
			slot2.over = true

			if slot9 then
				slot9.stabs[#slot9.stabs + 1] = {
					miss = true,
					k = slot3,
					at = slot9.t,
					big = slot3 == #slot10
				}
			end

			return
		end

		slot7(slot8, (slot4 or 0) * (slot10[slot3] or 0) * (slot2.awakeningTransferred and require("src.game.awakening").param(slot1, "H20", "remaining_combo_transfer_pct") / 100 or 1), slot1, nil, {
			battleSkillDamage = true,
			basicAttack = false,
			nightmareFlurry = slot3,
			awakeningOpeningFlurry = slot2.awakeningOpening
		})

		slot2.hits = slot2.hits + 1

		if slot9 then
			slot9.stabs[#slot9.stabs + 1] = {
				k = slot3,
				at = slot9.t,
				big = slot3 == #slot10
			}
		end

		if not moonlitMemoryBeginHelper1(slot8) then
			slot2.awakeningKilled = true
			slot2.over = not require("src.game.awakening").isV10(slot1) or not require("src.game.awakening").has(slot1, "H20") or not not slot2.awakeningTransferred
		end
	end
	nightmareFlurry.stab = nightmareFlurryStab
	local function nightmareFlurryOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10, slot14, slot15
		slot7 = slot1.skill
		slot8 = slot7 and slot7.flurryCast

		if not slot8 then
			return
		end

		if not nightmareFlurry.canAct(slot1) or not slot1.anim or slot1.anim.name ~= slot8.anim then
			nightmareFlurry.finish(slot1)

			return
		end

		slot9 = slot1.anim.frame or 1
		slot10 = slot8.shown or 1
		slot10 = nightmareFlurry.after(slot8.script)

		for slot14 = 1, slot9 - slot10 do
			if slot8.hits > 0 and not nightmareFlurry.targetable(slot0, slot1, slot8.target, slot4) and (not slot8.awakeningKilled or not require("src.game.awakening").isV10(slot1) or not require("src.game.awakening").has(slot1, "H20") or not not slot8.awakeningTransferred) then
				slot8.over = true
			end

			slot8.step = slot8.step + 1

			if slot8.over and slot8.step < slot10 then
				slot8.step = slot10
			end

			slot15 = slot8.script[slot8.step]

			if not slot15 then
				nightmareFlurry.finish(slot1)

				return
			end

			if slot15.stab then
				nightmareFlurry.stab(slot0, slot1, slot8, slot15.stab, slot3, slot4, slot5, slot6)
			end
		end

		if slot9 > 0 then
			slot1.anim.frame = slot8.script[slot8.step].f
			slot8.shown = slot1.anim.frame
		end
	end
	nightmareFlurry.onAnimation = nightmareFlurryOnAnimation
	local function nightmareFlurryTrack(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8
		slot2 = slot1.owner
		slot3 = slot1.target
		slot4 = nightmareFlurry.runtime(slot2)
		slot5 = slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot2)

		if slot5 and slot2 then
			slot6 = slot4.tip or {
				x = 30.5,
				y = 19.5
			}
			slot7 = slot4.charge or {
				x = 21.5,
				y = 20.5
			}
			slot1.ox, slot1.oy = nightmareFlurryBeginHelper1().spritePoint(slot0, slot2, slot5, slot6.x, slot6.y, false)
			slot1.cx, slot1.cy = nightmareFlurryBeginHelper1().spritePoint(slot0, slot2, slot5, slot7.x, slot7.y, false)
			slot1.face = (slot2.facing or 1) >= 0 and 1 or -1
		end

		slot1.face = slot1.face or 1

		if slot3 and moonlitMemoryBeginHelper1(slot3) and #slot1.stabs == 0 then
			slot6 = nil
			slot1.hx, slot6 = nightmareFlurryBeginHelper1().targetPoint(slot0, slot3, "idle", 1)
			slot7 = nightmareFlurryBeginHelper1().targetCover(slot0, slot3, false, "idle", 1)
			slot8 = math.max(0, (slot7 and slot7.half or 0) - (slot1.pixel or 2) * 3)
			slot1.hy = math.max(slot6 - slot8, math.min(slot6 + slot8, slot1.oy or slot6))
		end

		if slot1.ox and not slot1.hx and #slot1.stabs == 0 then
			slot1.hy = slot1.oy
			slot1.hx = slot1.ox + slot1.face * nightmareFlurry.REACH
		end

		slot1.hy = slot1.hy or slot1.oy

		if slot1.endT and (slot1.t or 0) >= slot1.endT + nightmareFlurry.LINGER then
			slot1.finished = true
		end

		if slot1.finished and slot2 and slot2._nightmareFlurryFx == slot1 then
			slot2._nightmareFlurryFx = nil
		end
	end
	nightmareFlurry.track = nightmareFlurryTrack
	local function nightmareFlurryEndBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if nightmareFlurry.matches(slot5) then
				if slot5.skill.flurryCast then
					nightmareFlurry.finish(slot5)
				end

				slot5.skill.flurryForced = nil
				slot5.skill.flurryCooldown = 0
				slot5._nightmareFlurryFx = nil
			end
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "nightmare_flurry" then
				slot5.finished = true
			end
		end
	end
	nightmareFlurry.endBattle = nightmareFlurryEndBattle
end

do -- condemningStrike
	condemningStrike = {}
	local function shadowStepBusyHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 1) > 0
	end
	local function condemningStrikeBlocked(slot0)
		return slot0 and (tonumber(slot0._condemningSealT) or 0) > 0 or false
	end
	condemningStrike.blocked = condemningStrikeBlocked
	local function condemningStrikeUpdateSeal(slot0, slot1)
		local slot2
		if not slot0 or not slot0._condemningSealT then
			return
		end

		slot2 = slot0._condemningSealT - math.max(0, slot1)
		slot0._condemningSealT = shadowStepBusyHelper1(slot0) and slot2 > 1e-09 and slot2 or nil

		if not slot0._condemningSealT and shadowStepBusyHelper1(slot0) and slot0._hellWitchSoulQueue and _G.__slotStartNextHellWitchSoulAbduction then
			_G.__slotStartNextHellWitchSoulAbduction(slot0)
		end
	end
	condemningStrike.updateSeal = condemningStrikeUpdateSeal
	local function condemningStrikeSeal(slot0, slot1, slot2)
		local slot3
		slot3 = shadowStepBusyHelper1(slot0)

		if not slot3 then
			return
		end

		if slot0.isBoss or slot0.isFinalBoss or slot0.finalBoss then
			slot3 = slot2 or 1
		else
			slot3 = slot1 or 2
		end

		slot0._condemningSealT = math.max(slot0._condemningSealT or 0, slot3)
	end
	condemningStrike.seal = condemningStrikeSeal
	local function condemningStrikeNeedsApproachHelper1(slot0)
		return shadowStepBusyHelper1(slot0) and (slot0.stunT or 0) <= 0 and (slot0.fearT or 0) <= 0 and not slot0._venomMawSwallowed and not slot0._caveBasiliskPetrified and not slot0._oathHelmStone and not slot0._succubusCharm and not slot0._wastelandPiperCharm and not slot0._cosmicPressure
	end
	local function condemningStrikeNeedsApproachHelper2(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6
		if not shadowStepBusyHelper1(slot2) or slot3 and not slot3(slot2, slot1, slot0) then
			return false
		end

		if _G.__slotStage6RiftTargetAllowed and not _G.__slotStage6RiftTargetAllowed(slot0, slot1, slot2) then
			return false
		end

		slot5 = (slot2.x or 0) - (slot1.x or 0)
		slot6 = (slot2.y or 0) - (slot1.y or 0)

		if duelistSkillTargeting.inContact(slot1, slot2) then
			return true
		end

		return require("src.game.awakening").skillMetric(slot1, slot2, require("src.game.combat").skill_reach.squared(slot1, slot2, slot4 and slot4(slot1, slot2) or slot5 * slot5 + slot6 * slot6)) <= (slot1.skill and slot1.skill.range or 40)^2
	end
	local function condemningStrikeNeedsApproach(slot0, slot1, slot2, slot3, slot4)
		local slot5
		slot5 = slot1 and slot1.skill

		if not slot5 or slot5.kind ~= "CondemningStrike" and slot5.kind ~= "JudgmentsRadiance" and slot5.kind ~= "FrostSpike" and slot5.kind ~= "GlacialShatter" or not condemningStrikeNeedsApproachHelper1(slot1) or slot5.state == "active" or (slot5.cdT or 0) < (slot5.cd or 6) or slot1._lizardWarlordSkillBlocked or slot1._pendingDuelistHit or slot1._dimensionalPocket or not shadowStepBusyHelper1(slot2) or slot3 and not slot3(slot2, slot1, slot0) then
			return false
		end

		if _G.__slotStage6RiftTargetAllowed and not _G.__slotStage6RiftTargetAllowed(slot0, slot1, slot2) then
			return false
		end

		return not condemningStrikeNeedsApproachHelper2(slot0, slot1, slot2, slot3, slot4)
	end
	condemningStrike.needsApproach = condemningStrikeNeedsApproach
	local function condemningStrikeApproach(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot10, slot11
		slot6 = (slot2.x or 0) - (slot1.x or 0)
		slot7 = (slot2.y or 0) - (slot1.y or 0)

		if slot0.entityGroundPoint then
			slot8, slot9 = slot0.entityGroundPoint(slot0, slot1, slot4)
			slot10, slot11 = slot0.entityGroundPoint(slot0, slot2, slot5)
			slot7 = slot11 - slot9
		end

		if math.sqrt(slot6 * slot6 + slot7 * slot7) <= 1e-09 then
			return
		end

		slot9 = math.min(math.max(0, slot3), slot8)
		slot1.y = slot1.y + slot7 / slot8 * slot9
		slot1.x = slot1.x + slot6 / slot8 * slot9
	end
	condemningStrike.approach = condemningStrikeApproach
	local function condemningStrikeFinish(slot0)
		local slot1
		slot1 = slot0.skill
		if not slot0.skill then
			return
		end

		if slot1.kind == "JudgmentsRadiance" and slot1.condemningCast and slot1.condemningCast.impactT then
			slot0._judgmentAfterglow = slot1.condemningCast
		end

		slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
		slot1.condemningCast = nil
		slot1.active = false
		slot1.state = nil
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	condemningStrike.finish = condemningStrikeFinish
	local function condemningStrikeUpdateAfterglow(slot0, slot1)
		local slot2
		slot2 = slot0._judgmentAfterglow

		if not slot2 then
			return
		end

		slot2.impactT = slot2.impactT + math.max(0, slot1)

		if not shadowStepBusyHelper1(slot0) or slot2.impactT >= 2.2 then
			slot0._judgmentAfterglow = nil
		end
	end
	condemningStrike.updateAfterglow = condemningStrikeUpdateAfterglow
	local function condemningStrikeUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13
		slot5 = slot1.skill

		if not condemningStrikeNeedsApproachHelper1(slot1) then
			if slot5.state == "active" then
				condemningStrike.finish(slot1)
			end

			return
		end

		if slot5.state == "active" then
			if slot5.condemningCast and slot5.condemningCast.impactT then
				slot5.condemningCast.impactT = slot5.condemningCast.impactT + math.max(0, slot2)
			end

			if not slot1.anim or slot1.anim.name ~= (slot5.activeAnim or "attack3") then
				condemningStrike.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot5.activeAnim or "attack3"

			return
		end

		slot5.cdT = math.min(slot5.cd or 6, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 6) then
			return
		end

		slot5.ready = true

		if not slot1.anim or slot1._pendingDuelistHit then
			return
		end

		slot6 = nil
		slot7 = math.huge
		slot8 = ipairs
		slot10 = slot0.enemies or {}

		for slot11, slot12 in slot8(slot10) do
			if condemningStrikeNeedsApproachHelper2(slot0, slot1, slot12, slot3, slot4) and slot7 > (slot4 and slot4(slot1, slot12) or ((slot12.x or 0) - (slot1.x or 0))^2 + ((slot12.y or 0) - (slot1.y or 0))^2) then
				slot7 = slot13
				slot6 = slot12
			end
		end

		if not slot6 then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.condemningCast = {
			fired = false,
			target = slot6
		}
		slot1._volleyFollowup = nil
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot5.activeAnim or "attack3"
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot1._forceAnim
		slot1.anim._desynced = true
		slot1.facing = (slot6.x or 0) >= (slot1.x or 0) and 1 or -1
		slot1._attackFacing = slot1.facing
	end
	condemningStrike.updateCast = condemningStrikeUpdateCast
	local function condemningStrikeOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10, slot11, slot13, slot14, slot15, slot16
		slot7 = slot1.skill
		slot8 = slot7 and slot7.condemningCast

		if not slot8 then
			return
		end

		if not condemningStrikeNeedsApproachHelper1(slot1) or not slot1.anim or slot1.anim.name ~= (slot7.activeAnim or "attack3") then
			condemningStrike.finish(slot1)

			return
		end

		if not slot8.fired and slot1.anim.frame >= (slot7.releaseFrame or 5) then
			slot1.anim.t = 0
			slot1.anim.frame = slot7.releaseFrame or 5
			slot8.fired = true
			slot9 = {}

			if slot7.kind == "FrostSpike" or slot7.kind == "GlacialShatter" then
				require("src.game.unit_abilities").frost_spike.release(slot0, slot1, slot3, slot4, slot5)
			elseif slot7.kind == "JudgmentsRadiance" then
				slot10 = {}
				slot11 = ipairs
				slot13 = slot0.enemies or {}

				for slot14, slot15 in slot11(slot13) do
					if condemningStrikeNeedsApproachHelper2(slot0, slot1, slot15, slot4, slot5) then
						slot10[#slot10 + 1] = {
							target = slot15,
							d = slot5 and slot5(slot1, slot15) or ((slot15.x or 0) - (slot1.x or 0))^2 + ((slot15.y or 0) - (slot1.y or 0))^2,
							index = slot14
						}
					end
				end

				table.sort(slot10, function (slot0, slot1)
					if slot0.d == slot1.d then
						return slot0.index < slot1.index
					end

					return slot0.d < slot1.d
				end)

				slot11 = {}

				for slot15, slot16 in ipairs(slot10) do
					if not slot11[slot16.target] then
						slot9[#slot9 + 1] = slot16.target
						slot11[slot16.target] = true

						if require("src.game.combat").branching_bloom.limit(slot0, slot1, math.max(1, slot7.maxTargets or 2)) <= #slot9 then
							break
						end
					end
				end
			elseif condemningStrikeNeedsApproachHelper2(slot0, slot1, slot8.target, slot4, slot5) then
				slot9[1] = slot8.target
			end

			for slot13, slot14 in ipairs(slot9) do
				if not require("src.game.combat").branching_bloom.extra(slot0, slot1, slot13, slot7.maxTargets or 2, slot14, slot3 * (slot7.dmgMul or 1.8), slot6) then
					slot6(slot14, slot3 * (slot7.dmgMul or 1.8), slot1, nil, {
						battleSkillDamage = true,
						basicAttack = false,
						hitFlashColor = {
							1,
							1,
							0.75
						}
					})
					condemningStrike.seal(slot14, slot7.dur or 2, slot7.bossDuration or 1)
					require("src.game.awakening").sealApplied(slot0, slot14, slot1)
				end

				if slot14.isBoss or slot14.isFinalBoss or slot14.finalBoss then
					slot8.effectTarget = slot14
				end
			end

			if #slot9 > 0 then
				slot8.impactT = 0
				slot0.hitStopT = math.max(slot0.hitStopT or 0, slot7.kind == "JudgmentsRadiance" and 0.1 or 0.065)

				if slot7.kind == "JudgmentsRadiance" and (slot10 and slot10.ampY or 0) * (slot0.cameraShake and math.max(0, 1 - (slot10.t or 0) / math.max(0.001, slot10.dur or 0.16)) or 0) < 3 then
					slot0.cameraShake = {
						dur = 0.16,
						ampY = 3,
						t = 0
					}
				end
			end
		end

		slot9 = slot2 and slot2.animations and slot2.animations[slot7.activeAnim or "attack3"]

		if slot1.anim.frame > (slot9 and slot9.frames or 10) then
			condemningStrike.finish(slot1)
		end
	end
	condemningStrike.onAnimation = condemningStrikeOnAnimation
end

do -- frostSpike
	frostSpike = {}
	local function frostSpikeFreezeHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 1) > 0
	end
	local function frostSpikeFreeze(slot0, slot1)
		if not frostSpikeFreezeHelper1(slot0) or slot0.isBoss or slot0.isFinalBoss or slot0.finalBoss then
			return
		end

		if slot0.anim and not slot0._frostSpikePose then
			slot0._frostSpikePose = {
				name = slot0.anim.name,
				frame = slot0.anim.frame,
				t = slot0.anim.t,
				facing = slot0.facing
			}
		end

		slot0._frostSpikeFreezeT = math.max(slot0._frostSpikeFreezeT or 0, slot1 or 1)
		slot0.stunT = math.max(slot0.stunT or 0, slot1 or 1)

		condemningStrike.seal(slot0, slot1 or 1)
	end
	frostSpike.freeze = frostSpikeFreeze
	local function frostSpikeUpdateFreeze(slot0, slot1)
		local slot2
		if not slot0._frostSpikeFreezeT then
			return
		end

		slot2 = slot0._frostSpikeFreezeT - math.max(0, slot1)
		slot0._frostSpikeFreezeT = frostSpikeFreezeHelper1(slot0) and slot2 > 1e-09 and slot2 or nil

		if not slot0._frostSpikeFreezeT then
			slot0._frostSpikePose = nil
		end
	end
	frostSpike.updateFreeze = frostSpikeUpdateFreeze
	local function frostSpikeHoldPose(slot0)
		local slot1
		if slot0._frostSpikePose and slot0.anim and frostSpikeFreezeHelper1(slot0) and (slot0._frostSpikeFreezeT or 0) > 0 then
			slot0.anim.t = slot1.t
			slot0.anim.frame = slot1.frame
			slot0.anim.name = slot1.name
			slot0.facing = slot1.facing
		end
	end
	frostSpike.holdPose = frostSpikeHoldPose
	local function frostSpikeRelease(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18
		slot6 = slot1.skill.kind == "GlacialShatter"
		slot7 = slot1._attackFacing or slot1.facing or 1
		slot8 = {}
		slot9 = {}
		slot10 = ipairs
		slot12 = slot0.enemies or {}

		for slot13, slot14 in slot10(slot12) do
			slot15 = (slot14.x or 0) - (slot1.x or 0)
			slot16 = (slot14.y or 0) - (slot1.y or 0)
			slot17 = slot4 and slot4(slot1, slot14) or slot15 * slot15 + slot16 * slot16

			if frostSpikeFreezeHelper1(slot14) and not slot9[slot14] and (not slot3 or slot3(slot14, slot1, slot0)) and (not _G.__slotStage6RiftTargetAllowed or _G.__slotStage6RiftTargetAllowed(slot0, slot1, slot14)) and slot15 * slot7 >= 0 and require("src.game.awakening").skillMetric(slot1, slot14, slot17, true) <= (slot5.range or 130)^2 then
				slot8[#slot8 + 1] = {
					target = slot14,
					d = slot17,
					index = slot13
				}
				slot9[slot14] = true
			end
		end

		table.sort(slot8, function (slot0, slot1)
			if slot0.d == slot1.d then
				return slot0.index < slot1.index
			end

			return slot0.d < slot1.d
		end)

		slot11 = math.max(1, math.floor((slot0.ui and slot0.ui.battle and slot0.ui.battle.allySize32 or 32) / 32 + 0.5))
		slot0.vfx = slot0.vfx or {}
		slot15 = #slot8

		for slot15 = 1, math.min(slot15, 1) do
			slot16 = slot8[slot15].target
			slot17 = slot16.x
			slot18 = slot16.y

			if slot0.entityGroundPoint then
				slot17, slot18 = slot0:entityGroundPoint(slot16, slot10)
			end

			slot0.vfx[#slot0.vfx + 1] = {
				sortAgainstUnitY = true,
				opaqueBottomAnchor = true,
				kind = "frost_spike_ground",
				sprite = slot6 and "GlacialShatter" or "FrostSpike",
				x = slot17,
				y = slot18,
				depthY = slot16.y,
				scale = slot11,
				facing = slot7,
				anim = {
					frames = 12,
					t = 0,
					loop = false,
					frame = 1,
					speed = 0.14
				},
				_damageSource = slot1,
				awakeningCast = slot1._awakening and slot1._awakening.cast,
				awakeningForward = require("src.game.awakening").value(slot1, "D14"),
				chainCast = require("src.game.combat").chain_casting.capture(slot1),
				_damageTarget = slot16,
				_hitDmg = slot2 * (slot5.dmgMul or 1.1),
				_shatterDmg = slot6 and slot2 * 0.7 or nil,
				_maxTargets = slot6 and 3 or 2,
				freezeDuration = slot5.dur or 1
			}
		end
	end
	frostSpike.release = frostSpikeRelease
	local function frostSpikeUpdateEffect(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18, slot19
		if not slot0.anim then
			return
		end

		slot6 = slot0.sprite == "GlacialShatter" and 4 or 3

		if not slot0._damageDealt and slot6 <= slot0.anim.frame then
			slot0._damageDealt = true

			if slot6 < slot0.anim.frame then
				slot0.anim.t = 0
				slot0.anim.frame = slot6
			end

			if slot5 then
				slot0.anim.speed = (slot0.freezeDuration or 1.5) / 6
			end

			slot7 = {}
			slot8 = slot3 and slot3.assets and slot3.assets.projectiles and slot3.assets.projectiles[slot0.sprite]
			slot9 = {}
			slot10 = {}
			slot11 = ipairs
			slot13 = slot3 and slot3.enemies or {}

			for slot14, slot15 in slot11(slot13) do
				if frostSpikeFreezeHelper1(slot15) and not slot10[slot15] and (not slot1 or slot1(slot15, slot0._damageSource, slot3)) and (not _G.__slotStage6RiftTargetAllowed or _G.__slotStage6RiftTargetAllowed(slot3, slot0._damageSource, slot15)) then
					slot10[slot15] = true
					slot16 = slot4 and slot4(slot15) or slot3.assets and slot3.assets.units and slot3.assets.units[slot15.skin or slot15.kind]

					if require("src.game.awakening").extendedGroundContact(slot0, slot15, function (slot0, slot1)
						-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
						return require("src.game.projectiles").ground_sprite_mask.hitsTarget(slot0, frostSpikeFreezeHelper1, frostSpike, slot1, uv2)
					end) then
						slot17 = (slot15.x or 0) - (slot0.x or 0)
						slot18 = (slot15.y or 0) - (slot0.y or 0)
						slot9[#slot9 + 1] = {
							target = slot15,
							d = slot17 * slot17 + slot18 * slot18,
							index = slot14
						}
					end
				end
			end

			table.sort(slot9, function (slot0, slot1)
				if slot0.d == slot1.d then
					return slot0.index < slot1.index
				end

				return slot0.d < slot1.d
			end)

			slot11 = 1
			slot12 = math.min
			slot14 = #slot9
			slot15 = require("src.game.combat").branching_bloom.limit
			slot17 = slot3
			slot18 = slot0._damageSource
			slot19 = slot0._maxTargets or slot5 and 3 or 2

			for slot14 = slot11, slot12(slot14, slot15(slot17, slot18, slot19)) do
				slot7[#slot7 + 1] = slot9[slot14].target
			end

			slot0._hitTargets = slot7
			slot0._initialHit = #slot7 > 0

			for slot14, slot15 in ipairs(slot7) do
				if not require("src.game.combat").branching_bloom.extra(slot3, slot0._damageSource, slot14, slot0._maxTargets, slot15, slot0._hitDmg, slot2) then
					slot2(slot15, slot0._hitDmg, slot0._damageSource, nil, {
						basicAttack = false,
						battleSkillDamage = true,
						awakeningCast = slot0.awakeningCast,
						chainCast = slot0.chainCast or false,
						hitFlashColor = {
							0.65,
							0.9,
							1
						}
					})
					frostSpike.freeze(slot15, slot0.freezeDuration)
					require("src.game.awakening").sealApplied(slot3, slot15, slot0._damageSource)
				end
			end
		end

		if slot5 and slot0._damageDealt and not slot0._shatterDealt and (slot0.anim.frame >= 10 or require("src.game.awakening").param(slot0._damageSource, "D19", "second_hit_bonus_pct", -1) >= 0) then
			slot0._shatterDealt = true
			slot0.anim.speed = 0.14
			slot0.anim.t = 0
			slot0.anim.frame = 10
			slot7 = ipairs
			slot9 = slot0._hitTargets or {}

			for slot10, slot11 in slot7(slot9) do
				if frostSpikeFreezeHelper1(slot11) and (not slot1 or slot1(slot11, slot0._damageSource, slot3)) and not require("src.game.combat").branching_bloom.extra(slot3, slot0._damageSource, slot10, slot0._maxTargets, slot11, slot0._shatterDmg, slot2) then
					slot2(slot11, slot0._shatterDmg, slot0._damageSource, nil, {
						basicAttack = false,
						awakeningGlacialSecond = true,
						battleSkillDamage = true,
						awakeningCast = slot0.awakeningCast,
						chainCast = slot0.chainCast or false,
						hitFlashColor = {
							0.8,
							0.95,
							1
						}
					})
				end
			end
		end
	end
	frostSpike.updateEffect = frostSpikeUpdateEffect
end

do -- calculatedLuck
	calculatedLuck = {}
	local randomoption = require("src.data.randomoption")
	local function calculatedLuckOnNudgeComplete(slot0, slot1)
		local slot2, slot3, slot4, slot6, slot7, slot8, slot9, slot13, slot14, slot15
		if not slot0 or type(slot1) ~= "table" or slot1.kind ~= "nudge" and slot1.kind ~= "blast" or slot1.resolved ~= true or slot1._calculatedLuckProcessed then
			return 0
		end

		slot1._calculatedLuckProcessed = true

		if type(slot1.newRewardWinningLines) ~= "table" or #slot1.newRewardWinningLines == 0 then
			return 0
		end

		slot2 = 0
		slot3 = {}
		slot4 = ipairs
		slot6 = slot0.rosterUnits or {}

		for slot7, slot8 in slot4(slot6) do
			if not slot8.isSummon then
				slot9 = slot8.randomOptions or slot8.randomOption and {
					slot8.randomOption
				} or {}

				for slot13, slot14 in ipairs(slot9) do
					if slot14 and tostring(slot14.id) == "23" and not slot3[slot14] then
						slot3[slot14] = true
						slot14.calculatedLuckStacks = randomoption.getCalculatedLuckStacks(slot14) + 1
						slot2 = slot2 + 1
						slot8.randomOptions = slot9
						slot8.randomOption = slot9[1]

						if slot0.rosterSpawnMeta and slot0.rosterSpawnMeta[slot7] then
							slot15.randomOption = slot9[1]
							slot15.randomOptions = slot9
						end
					end
				end
			end
		end

		return slot2
	end
	calculatedLuck.onNudgeComplete = calculatedLuckOnNudgeComplete
end

do -- magnusBasic
	magnusBasic = {}
	local function magnusBasicMatches(slot0)
		return slot0 and (slot0.subclass == "마그누스" or slot0.subclassName == "마그누스" or slot0.subclassKey == "마그누스")
	end
	magnusBasic.matches = magnusBasicMatches
	local magnusBasicWeakCache = setmetatable({}, { __mode = "k" })
	local function magnusBasicUpdateHelper1(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot11, slot15, slot16, slot17, slot18, slot19
		if not magnusBasicWeakCache[slot0] then
			magnusBasicWeakCache[slot0] = {}
		end

		if slot2[slot1] then
			return slot2[slot1]
		end

		slot4 = slot0.bounds and slot0.bounds.attack and slot0.bounds.attack[slot1]

		if not slot0.quads or not slot0.quads.attack or not slot0.quads.attack[slot1] or not slot4 or not slot0.imageData then
			return nil
		end

		slot5, slot6 = slot3.getViewport(slot3)
		slot7 = {}

		for slot11 = slot4.y, slot4.y + slot4.h - 1 do
			for slot15 = slot4.x, slot4.x + slot4.w - 1 do
				slot16, slot17, slot18, slot19 = slot0.imageData:getPixel(slot5 + slot15, slot6 + slot11)

				if slot19 and slot19 > 0.05 then
					slot7[#slot7 + 1] = {
						slot15,
						slot11
					}
				end
			end
		end

		slot2[slot1] = slot7

		return slot7
	end
	local function magnusBasicUpdateHelper2(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot12
		slot4 = slot3 / (slot2.frameH or 32)

		if not (slot2.bounds and slot2.bounds.idle and slot2.bounds.idle[1]) then
			return nil
		end

		slot12 = slot0.ui and slot0.ui.battle and slot0.ui.battle.magnusSpriteOffset

		return math.floor((slot1.x or 0) - slot3 / 2) + math.floor((slot3 - (slot2.frameW or 32) * slot4) / 2 + 0.5) - (slot5.x + slot5.w * 0.5 - (slot2.frameW or 32) * 0.5) * slot4 + math.floor((slot12 and slot12.x or -3) * slot4 + 0.5) + require("src.ui.widgets").sprite_anchor.turnShift(slot1, slot2, slot4) + require("src.game.projectiles").imp_explosion.getVisualOffsetX(slot1), math.floor(math.floor((slot1.y or 0) - slot3 / 2) + slot3 - (slot5.y + slot5.h) * slot4 + 0.5) + math.floor((slot12 and slot12.y or -1) * slot4 + 0.5), slot4
	end
	local function magnusBasicUpdateHelper3(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18, slot19, slot20, slot21, slot22, slot23, slot24, slot25, slot26, slot30, slot31, slot32, slot33, slot34, slot35, slot36, slot37, slot38, slot39, slot45, slot49, slot51, slot52, slot53, slot54
		if not slot0.getUnitAssetForEnemy or not slot0:getUnitAssetForEnemy(slot2) or not slot7.imageData or not slot2.colX or not slot2.colY or not slot2.colW or not slot2.colH or slot2.colW <= 0 or slot2.colH <= 0 then
			return false
		end

		slot8 = slot2.anim and slot2.anim.name or "idle"

		if not slot7.quads or not slot7.quads[slot8] then
			slot8 = "idle"
		end

		slot10 = math.max(1, math.min(slot2.anim and slot2.anim.frame or 1, slot7.animations and slot7.animations[slot8] and slot7.animations[slot8].frames or 1))
		slot12 = slot7.bounds and slot7.bounds[slot8] and slot7.bounds[slot8][slot10]
		slot13 = slot3.bounds and slot3.bounds.attack and slot3.bounds.attack[slot5]
		slot14 = magnusBasicUpdateHelper1(slot3, slot5)
		slot15, slot16, slot17 = magnusBasicUpdateHelper2(slot0, slot1, slot3, slot4)

		if not slot7.quads or not slot7.quads[slot8] or not slot7.quads[slot8][slot10] or not slot12 or not slot13 or not slot14 or not slot15 or slot12.w <= 0 or slot12.h <= 0 then
			return false
		end

		slot18 = (slot1.facing or 1) < 0 and -1 or 1
		slot15, slot16, slot17 = require("src.game.awakening").basicVisual(slot1, slot15, slot16, slot17, slot17)
		slot20 = slot16 + slot13.y * slot17
		slot22 = slot2.colY

		if slot2.colX + require("src.game.projectiles").imp_explosion.getVisualOffsetX(slot2) >= slot15 + (slot6 or 0) * slot18 + (slot18 < 0 and slot3.frameW - slot13.x - slot13.w or slot13.x) * slot17 + slot13.w * slot17 or slot19 >= slot21 + slot2.colW or slot22 >= slot20 + slot13.h * slot17 or slot20 >= slot22 + slot2.colH then
			return false
		end

		slot23, slot24 = slot11.getViewport(slot11)
		slot25 = slot2.colW / slot12.w
		slot26 = slot2.colH / slot12.h

		for slot30, slot31 in ipairs(slot14) do
			slot32 = slot15 + (slot18 < 0 and slot3.frameW - slot31[1] - 1 or slot31[1]) * slot17
			slot33 = slot16 + slot31[2] * slot17
			slot36 = math.max(slot33, slot22)
			slot37 = math.min(slot33 + slot17, slot22 + slot2.colH)

			if math.max(slot32, slot21) < math.min(slot32 + slot17, slot21 + slot2.colW) and slot36 < slot37 then
				slot38 = math.max(0, math.floor((slot34 - slot21) / slot25))
				slot39 = math.min(slot12.w - 1, math.ceil((slot35 - slot21) / slot25) - 1)
				slot45 = (slot36 - slot22) / slot26

				for slot45 = math.max(0, math.floor(slot45)), math.min(slot12.h - 1, math.ceil((slot37 - slot22) / slot26) - 1) do
					for slot49 = slot38, slot39 do
						slot51, slot52, slot53, slot54 = slot7.imageData:getPixel(slot23 + slot12.x + ((slot2.facing or 1) < 0 and slot12.w - 1 - slot49 or slot49), slot24 + slot12.y + slot45)

						if slot54 and slot54 > 0.05 then
							return true
						end
					end
				end
			end
		end

		return false
	end
	local function magnusBasicUpdate(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot17, slot18, slot19, slot20, slot21
		if not slot1 or not slot1.anim or slot1.anim.name ~= "attack" then
			return true
		end

		if not slot0.getUnitAssetForAlly then
			return true
		end

		slot6 = slot0:getUnitAssetForAlly(slot1)

		if not slot6 or not slot6.imageData or not slot6.quads or not slot6.bounds then
			return true
		end

		if math.min(slot1.anim.frame or 1, slot6 and slot6.animations and slot6.animations.attack and slot6.animations.attack.frames or 10) < 3 then
			return false
		end

		if require("src.game.awakening").isV8Family(slot1, slot0) and not slot2.awakeningTargets then
			slot9 = {}

			slot10 = function(slot0)
				-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
				if not slot0.alive or slot0.dying or magnusBasicUpdateHelper3 and not magnusBasicUpdateHelper3(slot0, uv1, uv2) then
					return false
				end

				-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
				for slot4 = 3, uv3 do
					-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
					if uv4(uv2, uv1, slot0, uv5, uv6, slot4) then
						return true
					end
				end

				return false
			end

			slot11 = ipairs
			slot13 = slot0.enemies or {}

			for slot14, slot15 in slot11(slot13) do
				if slot10(slot15) then
					slot9[#slot9 + 1] = slot15
				end
			end

			table.sort(slot9, function (slot0, slot1)
				if slot0 == magnusBasicUpdateHelper3.target then
					return slot1 ~= magnusBasicUpdateHelper3.target
				end

				if slot1 == magnusBasicUpdateHelper3.target then
					return false
				end

				-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
				return (slot0.x - uv1.x)^2 + (slot0.y - uv1.y)^2 < (slot1.x - uv1.x)^2 + (slot1.y - uv1.y)^2
			end)

			slot11 = {}
			slot15 = 3

			for slot15 = 1, math.min(slot15, #slot9) do
				slot11[slot15] = slot9[slot15]
			end

			slot2.awakeningTargets = true

			require("src.game.awakening").basicTargets(slot0, slot1, slot11, 3, slot10)
		end

		slot2.targets = slot2.targets or {}
		slot2.count = slot2.count or 0
		slot9 = math.max
		slot11 = 3
		slot12 = math.min
		slot14 = slot8
		slot15 = slot2.lastFrame or 2

		for slot13 = slot9(slot11, slot12(slot14, slot15 + 1)), slot8 do
			slot14 = {}
			slot15 = ipairs
			slot17 = slot0.enemies or {}

			for slot18, slot19 in slot15(slot17) do
				if not slot2.targets[slot19] and (not slot5 or slot5(slot19, slot1, slot0)) and (not _G.__slotStage6RiftTargetAllowed or _G.__slotStage6RiftTargetAllowed(slot0, slot1, slot19)) and (magnusBasicUpdateHelper3(slot0, slot1, slot19, slot6, slot3, slot13) or not require("src.game.awakening").isModern(slot1) and slot19 == slot2.target and require("src.game.awakening").value(slot1, "W15") > 0 and magnusBasicUpdateHelper3(slot0, slot1, slot19, slot6, slot3, slot13, require("src.game.awakening").value(slot1, "W15"))) then
					slot20 = (slot19.x or 0) - (slot1.x or 0)
					slot21 = (slot19.y or 0) - (slot1.y or 0)
					slot14[#slot14 + 1] = {
						enemy = slot19,
						distance = slot20 * slot20 + slot21 * slot21,
						index = slot18
					}
				end
			end

			slot18 = function(slot0, slot1)
				if slot0.enemy == magnusBasicUpdateHelper3.target or slot1.enemy == magnusBasicUpdateHelper3.target then
					return slot0.enemy == magnusBasicUpdateHelper3.target
				end

				if slot0.distance == slot1.distance then
					return slot0.index < slot1.index
				end

				return slot0.distance < slot1.distance
			end

			table.sort(slot14, slot18)

			for slot18, slot19 in ipairs(slot14) do
				if slot2.count >= 3 then
					break
				end

				slot20 = slot19.enemy
				slot2.targets[slot20] = true
				slot2.count = slot2.count + 1

				slot4(slot20, slot2.count == 0 and slot2.dmg or math.floor((slot2.dmg or 0) * 0.6 + 0.5), slot1, nil, {
					areaDamage = true,
					battleSkillDamage = slot2.skillDamage == true,
					imprintDamage = slot2.imprintDamage == true,
					crossfireAttack = slot2.crossfireAttack,
					basicAttack = slot2.basicAttack == true
				})
			end

			if slot2.count >= 3 then
				break
			end
		end

		slot2.lastFrame = slot8

		return slot2.count >= 3 or slot7 <= slot8
	end
	magnusBasic.update = magnusBasicUpdate
end

do -- boneSpearmanBasic
	boneSpearmanBasic = { pullDistance = 4, pullDuration = 0.12 }
	local function boneSpearmanBasicMatches(slot0)
		local slot4, slot5, slot6
		if not slot0 or slot0.sym ~= "S" then
			return false
		end

		for slot4, slot5 in ipairs({
			"subclass",
			"subclassName",
			"subclassKey"
		}) do
			if slot0[slot5] == "백골 창병" or slot6 == "Bone Spearman" or slot6 == "백골 창병 (Bone Spearman)" then
				return true
			end
		end

		return false
	end
	boneSpearmanBasic.matches = boneSpearmanBasicMatches
	local function boneSpearmanBasicOnHit(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6
		if not boneSpearmanBasic.matches(slot0) or not slot2 or not slot2.basicAttack or slot2.skillDamage or not slot1 or not slot1.alive or slot1.dying or (slot1.hp or 0) <= 0 or slot1.isBoss or slot1.isFinalBoss or slot1.finalBoss then
			return
		end

		slot3 = (slot0.x or 0) - (slot1.x or 0)
		slot4 = (slot0.y or 0) - (slot1.y or 0)

		if math.sqrt(slot3 * slot3 + slot4 * slot4) <= 1e-06 then
			return
		end

		slot6 = math.min(boneSpearmanBasic.pullDistance, slot5)
		slot1._boneSpearPulls = slot1._boneSpearPulls or {}
		slot1._boneSpearPulls[#slot1._boneSpearPulls + 1] = {
			progress = 0,
			dx = slot3 / slot5 * slot6,
			dy = slot4 / slot5 * slot6
		}
	end
	boneSpearmanBasic.onHit = boneSpearmanBasicOnHit
	local function boneSpearmanBasicUpdatePull(slot0, slot1)
		local slot2, slot3, slot7, slot8, slot9, slot10, slot11
		slot0._boneSpearPullStep = nil

		if not slot0._boneSpearPulls then
			return
		end

		if not slot0.alive or slot0.dying or (slot0.hp or 0) <= 0 or slot0.isBoss or slot0.isFinalBoss or slot0.finalBoss then
			slot0._boneSpearPulls = nil

			return
		end

		if math.max(0, slot1 or 0) / boneSpearmanBasic.pullDuration > 0 then
			slot0._boneSpearPullStep = true
		end

		for slot7 = #slot2, 1, -1 do
			slot9 = slot2[slot7].progress
			slot10 = math.min(1, slot9 + slot3)
			slot11 = slot10 * slot10 * (3 - 2 * slot10) - slot9 * slot9 * (3 - 2 * slot9)
			slot0.y = (slot0.y or 0) + slot8.dy * slot11
			slot0.x = (slot0.x or 0) + slot8.dx * slot11
			slot8.progress = slot10

			if slot10 >= 1 then
				table.remove(slot2, slot7)
			end
		end

		if #slot2 == 0 then
			slot0._boneSpearPulls = nil
		end
	end
	boneSpearmanBasic.updatePull = boneSpearmanBasicUpdatePull
end

do -- boneMageReserve
	boneMageReserve = { burstGap = 0.12, maxAmmo = 3 }
	local function boneMageReserveMatches(slot0)
		return require("src.game.projectiles").gunslinger_bullet.isBoneMage(slot0)
	end
	boneMageReserve.matches = boneMageReserveMatches
	local function boneMageReserveState(slot0)
		local slot1
		slot1 = slot0._boneMageReserve

		if not slot1 then
			slot1 = {
				rewind = false,
				followup = false,
				burst = false,
				engaged = false,
				count = 0
			}
			slot0._boneMageReserve = slot1
		end

		return slot1
	end
	boneMageReserve.state = boneMageReserveState
	local function boneMageReserveBlocked(slot0)
		return not slot0 or slot0.alive == false or slot0.dying or (slot0.hp or 1) <= 0 or (slot0.stunT or 0) > 0 or (slot0.fearT or 0) > 0 or slot0._wastelandPiperCharm or slot0._succubusCharm or slot0._cosmicPressure or slot0._caveBasiliskPetrified or slot0._oathHelmStone or slot0._venomMawSwallowed or slot0._marshDriveAir or slot0._spaceWizardExchangeMotion or slot0._hellEnforcerExecutionLock or slot0._suppressAttack or slot0._forceAnim or slot0._casting
	end
	boneMageReserve.blocked = boneMageReserveBlocked
	local function boneMageReserveTarget(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13
		slot5 = require("src.game.combat").anchored_stance.range(slot1) + 1
		slot6 = nil
		slot7 = slot5 * slot5
		slot8 = ipairs
		slot10 = slot0.enemies or {}

		for slot11, slot12 in slot8(slot10) do
			if slot2(slot12, slot1, slot0) and (not slot4 or slot4(slot0, slot1, slot12)) and slot3(slot1, slot12) <= slot7 then
				slot7 = slot13
				slot6 = slot12
			end
		end

		return slot6
	end
	boneMageReserve.target = boneMageReserveTarget
	local function boneMageReserveUpdate(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7
		if not boneMageReserve.matches(slot1) then
			return
		end

		if boneMageReserve.state(slot1).burst and not slot1.shotPending then
			slot7.followup = false
			slot7.rewind = false
			slot7.burst = false
		end

		if slot0.mode ~= "battle" or slot6 or slot2 <= 0 or boneMageReserve.blocked(slot1) or not slot7.engaged or slot1.shotPending or slot7.burst or boneMageReserve.maxAmmo <= slot7.count then
			return
		end

		if boneMageReserve.target(slot0, slot1, slot3, slot4, slot5) then
			return
		end

		if (slot1.coolTicks or 0) <= 0 then
			slot7.count = slot7.count + 1
			slot1.coolTicks = math.max(1, slot7.periodTicks or slot1.atkTicks or 48)
		end
	end
	boneMageReserve.update = boneMageReserveUpdate
	local function boneMageReserveReady(slot0)
		return boneMageReserve.matches(slot0) and slot0._boneMageReserve and slot0._boneMageReserve.count > 0 and not slot0.shotPending and not boneMageReserve.blocked(slot0)
	end
	boneMageReserve.ready = boneMageReserveReady
	local function boneMageReserveBegin(slot0)
		local slot1
		if not boneMageReserve.matches(slot0) then
			return
		end

		slot1 = boneMageReserve.state(slot0)
		slot1.burst = slot1.count > 0
		slot1.followup = false
		slot1.rewind = false
		slot1.periodTicks = math.max(1, slot0.coolTicks or slot0.atkTicks or 48)
	end
	boneMageReserve.begin = boneMageReserveBegin
	local function boneMageReserveReleased(slot0, slot1)
		local slot2
		if not boneMageReserve.matches(slot0) or slot1 then
			return
		end

		slot2 = boneMageReserve.state(slot0)
		slot2.engaged = true

		if not slot2.burst then
			return
		end

		slot2.count = math.max(0, slot2.count - 1)

		if slot2.count <= 0 then
			slot2.followup = false
			slot2.burst = false
			slot0.coolTicks = slot2.periodTicks or slot0.atkTicks or 48
		else
			slot2.rewind = true
		end
	end
	boneMageReserve.released = boneMageReserveReleased
	local function boneMageReservePrepare(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7
		slot6 = slot1._boneMageReserve

		if not slot6 or not slot6.rewind then
			return
		end

		if slot5 then
			return
		end

		slot6.rewind = false

		if boneMageReserve.blocked(slot1) or not slot1.shotPending or not slot1.anim or slot1.anim.name ~= "attack" then
			slot6.followup = false
			slot6.burst = false
			slot1.shotPending = false

			return
		end

		slot7 = boneMageReserve.target(slot0, slot1, slot2, slot3, slot4)

		if not slot7 then
			slot6.followup = false
			slot6.burst = false
			slot1.shotPending = false
			slot1.pendingTarget = nil

			return
		end

		slot1.pendingTarget = slot7
		slot1._attackFacing = (slot7.x or 0) >= (slot1.x or 0) and 1 or -1
		slot1.facing = slot1._attackFacing
		slot1.anim.t = 0
		slot1.anim.frame = 3
		slot6.followup = true

		require("src.game.awakening").basicStart(slot0, slot1, slot7)
	end
	boneMageReserve.prepare = boneMageReservePrepare
	local function boneMageReserveReleaseTarget(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7
		slot6 = slot1._boneMageReserve

		if not slot6 or not slot6.burst or slot1._isVolleyShot then
			return slot2
		end

		slot7 = require("src.game.combat").anchored_stance.range(slot1) + 1

		if not boneMageReserve.blocked(slot1) then
			if slot2 and slot3(slot2, slot1, slot0) and (not slot5 or slot5(slot0, slot1, slot2)) and slot4(slot1, slot2) <= slot7 * slot7 then
				return slot2
			end

			slot2 = boneMageReserve.target(slot0, slot1, slot3, slot4, slot5)

			if slot2 then
				slot1._attackFacing = (slot2.x or 0) >= (slot1.x or 0) and 1 or -1
				slot1.facing = slot1._attackFacing

				return slot2
			end
		end

		slot6.followup = false
		slot6.rewind = false
		slot6.burst = false
		slot1.pendingTarget = nil

		return nil
	end
	boneMageReserve.releaseTarget = boneMageReserveReleaseTarget
	local function boneMageReserveAnimation(slot0, slot1, slot2)
		local slot3
		slot3 = slot0._boneMageReserve

		if slot3 and slot3.followup and slot0.anim and slot0.anim.name == "attack" and slot0.anim.frame == 3 then
			return boneMageReserve.burstGap, 1
		end

		return slot1, slot2
	end
	boneMageReserve.animation = boneMageReserveAnimation
	local function boneMageReservePending(slot0)
		local slot1
		slot1 = slot0._boneMageReserve

		return slot1 and slot1.rewind or false
	end
	boneMageReserve.pending = boneMageReservePending
end

do -- shadowStep
	shadowStep = { GAP = 3, COOLDOWN = 3, MAX = 130, REACH_MAX = 150, REACH_MIN = 60, OUT = 0.4, FX = 1.2, IN = 0.5 }
	local shadowStepShadeKinds = { ["\236\133\176\236\157\180\235\147\156 (Shade)"] = true, Shade = true, ["\236\133\176\236\157\180\235\147\156"] = true }
	local function condemningStrikeNeedsApproachHelper3(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 1) > 0
	end
	local function shadowStepMatches(slot0)
		return slot0 ~= nil and slot0.sym == "D" and (tonumber(slot0.rank or slot0.star) or 1) <= 1 and (shadowStepShadeKinds[slot0.subclass] or shadowStepShadeKinds[slot0.subclassName] or shadowStepShadeKinds[slot0.subclassKey]) == true
	end
	shadowStep.matches = shadowStepMatches
	local function shadowStepHeld(slot0)
		return (slot0.stunT or 0) > 0 or (slot0.fearT or 0) > 0 or (slot0.bindingT or 0) > 0 or (slot0.rootT or 0) > 0 or (slot0._ankleTrapT or 0) > 0 or (slot0._gateNetT or 0) > 0 or (slot0.freezeT or 0) > 0 or (slot0._frostSpikeFreezeT or 0) > 0 or slot0._caveBasiliskPetrified or slot0._oathHelmStone or slot0._cosmicPressure or slot0._succubusCharm or slot0._wastelandPiperCharm or slot0._marshDriveAir or slot0._hellEnforcerExecutionLock or slot0._spaceWizardExchangeMotion or slot0._escapeCloakRetreat or slot0._venomMawSwallowed or slot0._collisionDrivePassenger or slot0._kb or slot0._posLerp or slot0._dimensionalPocket or rawget(slot0, "_dimensionalDuel") or false
	end
	shadowStep.held = shadowStepHeld
	local function shadowStepReady(slot0, slot1)
		local slot2, slot3
		slot2 = slot0._waveTimeAcc or 0
		slot3 = slot1._shadowStepAt

		return slot3 == nil or slot2 < slot3 or slot2 - slot3 >= shadowStep.COOLDOWN - 1e-09
	end
	shadowStep.ready = shadowStepReady
	local function shadowStepBusy(slot0, slot1)
		local slot2, slot3
		if slot1 and slot1._tunnelBusy and require("src.game.combat").tunnel.busy(slot0, slot1) then
			return true
		end

		if not (slot1 and slot1._shadowStep) then
			return false
		end

		slot3 = slot0 and slot0._waveTimeAcc or 0

		if not condemningStrikeNeedsApproachHelper3(slot1) or slot3 < slot2.at or slot3 - slot2.at > slot2.outT + slot2.inT + 0.5 or slot2.fx.finished then
			slot1._shadowStep = nil

			return false
		end

		return true
	end
	shadowStep.busy = shadowStepBusy
	local function shadowStepProtected(slot0, slot1)
		local slot2
		if slot1 and slot1._tunnelBusy and require("src.game.combat").tunnel.protected(slot0, slot1) then
			return true
		end

		if not slot1 or not slot1._shadowStep or not condemningStrikeNeedsApproachHelper3(slot1) or slot2.fx.finished then
			return false
		end

		if slot0 and not shadowStep.busy(slot0, slot1) then
			return false
		end

		return (slot2.fx.t or 0) < slot2.outT + slot2.inT
	end
	shadowStep.protected = shadowStepProtected
	local function shadowStepPose(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot11
		slot2 = slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1)
		slot3, slot4 = nil

		if slot0.entityGroundPoint then
			slot3, slot4 = slot0.entityGroundPoint(slot0, slot1)
		end

		slot5 = {
			footX = slot3 or slot1.x or 0,
			footY = slot4 or (slot1.y or 0) + 16,
			w = slot1._bodyColW or 24
		}

		if not slot2 then
			return slot5
		end

		slot6 = require("src.game.projectiles").spellblade_vortex
		slot5.x0, slot5.y0 = slot6.spritePoint(slot0, slot1, slot2, 0, 0, false)
		slot7, slot8 = slot6.spritePoint(slot0, slot1, slot2, 1, 1, false)
		slot5.dx = slot7 - slot5.x0
		slot5.dy = slot8 - slot5.y0
		slot9 = slot1.anim and slot1.anim.name or "idle"

		if not slot2.animations or not slot2.animations[slot9] then
			slot9 = "idle"
		end

		slot11 = slot2.quads and slot2.quads[slot9]
		slot5.quad = slot11 and slot11[math.max(1, math.min(slot2.animations and slot2.animations[slot9] and slot2.animations[slot9].frames or 1, slot1.anim and slot1.anim.frame or 1))]
		slot5.asset = slot2

		return slot5
	end
	shadowStep.pose = shadowStepPose
	local function shadowStepDestination(slot0, slot1, slot2)
		local slot4, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16
		if not slot1._bodyColX or not slot1._bodyColW or not slot2._bodyColX or not slot2._bodyColW then
			return nil
		end

		slot4 = require("src.game.combat").separation.bodyDeltaX(slot1, slot2) >= 0 and 1 or -1
		slot8 = slot0.ui and slot0.ui.battle
		slot9 = math.max(0.1, math.min(1, tonumber(slot8 and slot8.rangeEllipseYScale) or 0.5))
		slot11 = (slot2.y or slot1.y or 0) - (slot1.y or 0)

		if ((slot1.x or 0) + slot2._bodyColX + slot2._bodyColW * 0.5 - slot4 * ((slot2._bodyColW + slot1._bodyColW) * 0.5 + shadowStep.GAP) - (slot1._bodyColX + slot1._bodyColW * 0.5) - (slot1.x or 0)) * slot4 < 0 or slot10 * slot10 + (slot11 / slot9)^2 > shadowStep.MAX * shadowStep.MAX then
			return nil
		end

		slot12 = ipairs
		slot14 = slot0.enemies or {}

		for slot15, slot16 in slot12(slot14) do
			if slot16 ~= slot2 and slot16.isCrystalGuardWall and condemningStrikeNeedsApproachHelper3(slot16) and ((slot16.x or 0) - (slot1.x or 0)) * ((slot16.x or 0) - slot6) <= 0 then
				return nil
			end
		end

		slot13, slot14 = require("src.game.combat").stage6_rift.clampDestinationToLane(slot0, slot1, slot6, slot7)

		if math.abs((slot14 or slot7) - slot7) > 0.5 then
			return nil
		end

		return slot6, slot7, slot4
	end
	shadowStep.destination = shadowStepDestination
	local function shadowStepTrackHelper1(slot0, slot1, slot2)
		local slot6, slot7
		slot0.y = slot0.y + slot2
		slot0.x = slot0.x + slot1

		for slot6, slot7 in ipairs({
			"colX",
			"_bodyColX"
		}) do
			if slot0[slot7] then
				slot0[slot7] = slot0[slot7] + slot1
			end
		end

		for slot6, slot7 in ipairs({
			"colY",
			"_bodyColY"
		}) do
			if slot0[slot7] then
				slot0[slot7] = slot0[slot7] + slot2
			end
		end
	end
	local function shadowStepTry(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13
		if shadowStep.busy(slot0, slot1) then
			return true
		end

		if not shadowStep.matches(slot1) or not condemningStrikeNeedsApproachHelper3(slot1) or not condemningStrikeNeedsApproachHelper3(slot2) or shadowStep.held(slot1) or not shadowStep.ready(slot0, slot1) then
			return false
		end

		if not slot3 or slot3 <= shadowStep.REACH_MIN or shadowStep.REACH_MAX < slot3 then
			return false
		end

		slot4, slot5, slot6 = shadowStep.destination(slot0, slot1, slot2)

		if not slot4 then
			return false
		end

		shadowStepTrackHelper1(slot1, slot4 - slot1.x, slot5 - slot1.y)

		slot10 = not slot0._awakeningMeleeContact or slot9(slot1, slot2)
		slot11 = slot10 and shadowStep.pose(slot0, slot1)

		shadowStepTrackHelper1(slot1, slot7 - slot1.x, slot8 - slot1.y)

		if not slot10 then
			return false
		end

		slot1._walkAnimGraceT = nil
		slot1.facing = slot6
		slot12 = slot0._waveTimeAcc or 0
		slot1._shadowStepAt = slot12
		slot1._shadowStep = {
			at = slot12,
			target = slot2,
			toX = slot4,
			toY = slot5,
			outT = shadowStep.OUT,
			inT = shadowStep.IN,
			fx = {
				kind = "shadow_step",
				t = 0,
				dur = shadowStep.FX,
				owner = slot1,
				face = slot6,
				outT = shadowStep.OUT,
				inT = shadowStep.IN,
				from = shadowStep.pose(slot0, slot1),
				landX = slot11.footX,
				landY = slot11.footY
			}
		}
		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot13

		return true
	end
	shadowStep.try = shadowStepTry
	local function shadowStepTrack(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8
		slot2 = slot1.owner
		slot3 = slot2 and slot2._shadowStep

		if not slot3 or slot3.fx ~= slot1 then
			return
		end

		if not condemningStrikeNeedsApproachHelper3(slot2) then
			slot2._shadowStep = nil

			return
		end

		slot4 = slot1.t or 0

		if not slot3.moved and slot3.outT <= slot4 then
			slot3.moved = true
			slot5 = slot3.toX
			slot6 = slot3.toY

			if condemningStrikeNeedsApproachHelper3(slot3.target) then
				slot7, slot8 = shadowStep.destination(slot0, slot2, slot3.target)

				if slot7 then
					slot6 = slot8
					slot5 = slot7
				end
			end

			shadowStepTrackHelper1(slot2, slot5 - slot2.x, slot6 - slot2.y)

			slot1.to = shadowStep.pose(slot0, slot2)
			slot1.landY = slot1.to.footY
			slot1.landX = slot1.to.footX
		end

		if slot3.moved then
			slot1.to = shadowStep.pose(slot0, slot2)
		else
			slot1.from = shadowStep.pose(slot0, slot2)
		end

		if slot4 >= slot3.outT + slot3.inT then
			slot2._shadowStep = nil
		end
	end
	shadowStep.track = shadowStepTrack
end

do -- shrinkRay
	shrinkRay = {}
	shrinkRay.canAct = chainSpear.canAct
	local function lifeSiphonHealableHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function shrinkRayRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	shrinkRay.runtime = shrinkRayRuntime
	local function shrinkRayMatches(slot0)
		return slot0 ~= nil and slot0.sym == "D" and slot0.skill ~= nil and slot0.skill.kind == "ShrinkRay"
	end
	shrinkRay.matches = shrinkRayMatches
	local function shrinkRayIsBoss(slot0)
		return slot0 ~= nil and (slot0.isBoss == true or slot0.isFinalBoss == true or slot0.finalBoss == true)
	end
	shrinkRay.isBoss = shrinkRayIsBoss
	local function shrinkRayAnim(slot0)
		return shrinkRay.runtime(slot0).activeAnim or "attack2"
	end
	shrinkRay.anim = shrinkRayAnim
	local function shrinkRayCooldown(slot0)
		return tonumber(shrinkRay.runtime(slot0).cooldown) or 7
	end
	shrinkRay.cooldown = shrinkRayCooldown
	local function shrinkRayTargetable(slot0, slot1, slot2, slot3)
		return lifeSiphonHealableHelper1(slot2) and (not slot3 or slot3(slot2, slot1, slot0)) and (not _G.__slotStage6RiftTargetAllowed or _G.__slotStage6RiftTargetAllowed(slot0, slot1, slot2))
	end
	shrinkRay.targetable = shrinkRayTargetable
	local function shrinkRayPicks(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15
		slot4 = slot4 or slot0._awakeningMetric
		slot5 = shrinkRay.runtime(slot1)
		slot6 = tonumber(slot5.range) or 150
		slot7 = math.max(1, math.floor(tonumber(slot5.maxTargets) or 1))
		slot8 = {}
		slot9 = ipairs
		slot11 = slot0.enemies or {}

		for slot12, slot13 in slot9(slot11) do
			if shrinkRay.targetable(slot0, slot1, slot13, slot3) then
				slot14 = slot4 and slot4(slot1, slot13) or ((slot13.x or 0) - (slot1.x or 0))^2 + ((slot13.y or 0) - (slot1.y or 0))^2

				if slot14 <= slot6 * slot6 then
					slot8[#slot8 + 1] = {
						e = slot13,
						d = slot14
					}
				end
			end
		end

		table.sort(slot8, function (slot0, slot1)
			return slot1.d < slot0.d
		end)

		slot9 = {}

		if slot8[1] then
			slot10 = (slot8[1].e.x or 0) >= (slot1.x or 0) and 1 or -1

			for slot14, slot15 in ipairs(slot8) do
				if slot7 <= #slot9 then
					break
				end

				if #slot9 == 0 or ((slot15.e.x or 0) - (slot1.x or 0)) * slot10 >= 0 then
					slot9[#slot9 + 1] = slot15.e
				end
			end
		elseif shrinkRay.targetable(slot0, slot1, slot2, slot3) then
			slot9[1] = slot2
		end

		return slot9
	end
	shrinkRay.picks = shrinkRayPicks
	local function shrinkRayPick(slot0, slot1, slot2, slot3, slot4)
		return shrinkRay.picks(slot0, slot1, slot2, slot3, slot4)[1]
	end
	shrinkRay.pick = shrinkRayPick
	local function shrinkRayBarFill(slot0)
		local slot1
		slot1 = slot0.skill

		if slot1.state == "active" then
			return 1
		end

		return math.max(0, math.min(1, (slot1.cdT or 0) / math.max(0.001, slot1.cd or shrinkRay.cooldown(slot0))))
	end
	shrinkRay.barFill = shrinkRayBarFill
	local function shrinkRayRoll(slot0, slot1, slot2)
		local slot3, slot4
		slot3 = slot1 and slot1.skill

		if not shrinkRay.matches(slot1) or not slot2 or slot2.basicAttack ~= true or not lifeSiphonHealableHelper1(slot1) then
			return false
		end

		if shrinkRay.runtime(slot1).castOnCooldown then
			return false
		end

		if slot3.state == "active" or (slot1.rank or 1) < (tonumber(slot4.minRank) or 2) then
			return false
		end

		if slot2.crossfireAttack or slot2.overdriveChop or slot1._isBraceAttack or not shrinkRay.canAct(slot1) then
			return false
		end

		if _G.__slotIsAllySkillBlockedByLizardWarlord and _G.__slotIsAllySkillBlockedByLizardWarlord(slot0, slot1) then
			return false
		end

		if not slot3.rayForced and (slot3.cdT or 0) < (slot3.cd or shrinkRay.cooldown(slot1)) - 1e-09 then
			return false
		end

		slot3.rayForced = nil

		shrinkRay.begin(slot0, slot1, slot2.target)

		return true
	end
	shrinkRay.roll = shrinkRayRoll
	local function shrinkRayBegin(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6
		slot3 = slot1.skill
		slot3.rayForced = nil
		slot3.cdT = 0
		slot3.cd = shrinkRay.cooldown(slot1)
		slot3.active = true
		slot3.state = "active"
		slot1._pendingDuelistHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = 0.2
		slot4 = shrinkRay.anim(slot1)
		slot1._forceAnim = slot4
		slot1.anim = slot1.anim or {}
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot4
		slot1.anim._desynced = true
		slot5 = shrinkRay.pick(slot0, slot1, slot2)
		slot3.rayCast = {
			fired = false,
			fallback = slot2,
			target = slot5,
			anim = slot4
		}
		slot3.targetRef = slot5

		if slot5 then
			slot6 = (slot5.x or 0) >= (slot1.x or 0) and 1 or -1
			slot1._attackFacing = slot6
			slot1.facing = slot6
		end

		return slot3.rayCast
	end
	shrinkRay.begin = shrinkRayBegin
	local function shrinkRayFinish(slot0)
		local slot1
		slot1 = slot0.skill

		if slot1 then
			slot1.targetRef = nil
			slot1.rayCast = nil
			slot1.active = false
			slot1.state = nil
		end

		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	shrinkRay.finish = shrinkRayFinish
	local function shrinkRayUpdateCast(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9
		slot6 = slot1.skill
		slot1.skill.cd = shrinkRay.cooldown(slot1)
		slot7 = slot0._waveTimeAcc or 0

		if slot6.rayBattle ~= slot0 or slot7 < (slot6.rayClock or 0) then
			slot6.cdT = slot6.cd
		end

		slot6.rayClock = slot7
		slot6.rayBattle = slot0

		if slot5 then
			slot6.rayForced = true
		end

		slot6.cdT = math.min(slot6.cd, (slot6.cdT or 0) + math.max(0, slot2 or 0))

		if slot6.state ~= "active" then
			slot8 = shrinkRay.runtime(slot1)

			if not slot8.castOnCooldown or (slot2 or 0) <= 0 or not shrinkRay.matches(slot1) or not shrinkRay.canAct(slot1) or (slot1.rank or 1) < (tonumber(slot8.minRank) or 2) or slot1._pendingDuelistHit or slot1._casting then
				return
			end

			if _G.__slotIsAllySkillBlockedByLizardWarlord and _G.__slotIsAllySkillBlockedByLizardWarlord(slot0, slot1) then
				return
			end

			if not slot6.rayForced and (slot6.cdT or 0) < slot6.cd - 1e-09 then
				return
			end

			slot9 = shrinkRay.pick(slot0, slot1, nil, slot3, slot4)

			if not slot9 then
				return
			end

			shrinkRay.begin(slot0, slot1, slot9)

			return
		end

		slot8 = slot6.rayCast

		if not shrinkRay.canAct(slot1) or not slot8 or not slot1.anim or slot1.anim.name ~= slot8.anim then
			shrinkRay.finish(slot1)

			return
		end

		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, (slot2 or 0) + 0.1)
		slot1._forceAnim = slot8.anim
	end
	shrinkRay.updateCast = shrinkRayUpdateCast
	local function shrinkRayFrameDuration(slot0, slot1, slot2)
		local slot3, slot4
		slot3 = slot0.skill
		slot4 = slot3 and slot3.rayCast

		if not slot4 or not slot0.anim or slot0.anim.name ~= slot4.anim then
			return slot1, slot2
		end

		return tonumber(shrinkRay.runtime(slot0).animationSpeed) or 0.08, 1
	end
	shrinkRay.frameDuration = shrinkRayFrameDuration
	local function shrinkRayOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot17
		slot6 = slot1.skill
		slot7 = slot6 and slot6.rayCast

		if not slot7 then
			return
		end

		if not shrinkRay.canAct(slot1) or not slot1.anim or slot1.anim.name ~= slot7.anim then
			shrinkRay.finish(slot1)

			return
		end

		slot8 = shrinkRay.runtime(slot1)
		slot9 = tonumber(slot8.releaseFrame) or 7

		if not slot7.fired and slot9 <= (slot1.anim.frame or 1) then
			slot1.anim.t = 0
			slot1.anim.frame = slot9
			slot7.fired = true
			slot10 = shrinkRay.picks(slot0, slot1, slot7.fallback, slot4, slot5)

			if slot10[1] then
				slot11 = (slot10[1].x or 0) >= (slot1.x or 0) and 1 or -1
				slot1._attackFacing = slot11
				slot1.facing = slot11
			end

			slot11 = require("src.game.projectiles").shrink_ray
			slot12, slot13 = slot11.origin(slot0, slot1, slot2)
			slot7.beams = {}

			for slot17 = 1, math.max(1, #slot10) do
				slot7.beams[slot17] = slot11.launch(slot0, slot1, slot10[slot17], slot3, tonumber(slot8.dmgMul) or 1.4, slot8.style, slot12, slot13, slot17, math.max(1, #slot10))
			end

			slot7.beam = slot7.beams[1]

			return
		end

		if (slot2 and slot2.animations and slot2.animations[slot7.anim] and slot2.animations[slot7.anim].frames or 12) < (slot1.anim.frame or 1) then
			shrinkRay.finish(slot1)
		end
	end
	shrinkRay.onAnimation = shrinkRayOnAnimation
	local function shrinkRayStrike(slot0, slot1, slot2, slot3)
		local slot4
		slot4 = slot1.owner

		if slot3 then
			slot3(slot2, (slot1.atk or 0) * (slot1.dmgMul or 1.4), slot4, nil, {
				shrinkRay = true,
				basicAttack = false,
				battleSkillDamage = true
			})
		end

		if not lifeSiphonHealableHelper1(slot2) then
			return nil
		end

		return shrinkRay.shrink(slot2, slot4)
	end
	shrinkRay.strike = shrinkRayStrike
	local function shrinkRayShrink(slot0, slot1)
		local slot2, slot3, slot5, slot6
		slot2 = shrinkRay.runtime(slot1)
		slot3 = shrinkRay.isBoss(slot0)
		slot5 = shrinkImprint.getVisualScale(slot0) >= 0.999
		slot6 = {
			dur = tonumber(slot2.duration) or 3,
			cut = slot3 and (tonumber(slot2.bossCut) or 0.1) or tonumber(slot2.cut) or 0.3,
			scale = slot3 and (tonumber(slot2.bossScale) or 0.9) or tonumber(slot2.scale) or 0.75,
			source = slot1,
			boss = slot3
		}
		slot0._shrinkRay = slot6

		if slot5 then
			slot0._shrinkScalePoof = {
				t = 0,
				dur = 0.4,
				kind = "shrink"
			}
		end

		require("src.game.combat").antidote_fruit.onDebuff(slot0)

		return slot0._shrinkRay
	end
	shrinkRay.shrink = shrinkRayShrink
	local function shrinkRayEndBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if shrinkRay.matches(slot5) then
				if slot5.skill.rayCast then
					shrinkRay.finish(slot5)
				end

				slot5.skill.rayBattle = nil
				slot5.skill.rayForced = nil
			end
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.enemies or {}

		for slot4, slot5 in slot1(slot3) do
			slot5._shrinkRay = nil
		end
	end
	shrinkRay.endBattle = shrinkRayEndBattle
end

do -- reapersDance
	reapersDance = { LINGER = 0.9 }
	reapersDance.canAct = chainSpear.canAct
	local function heavensJudgmentOnAnimationHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function reapersDanceRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	reapersDance.runtime = reapersDanceRuntime
	local function reapersDanceAnim(slot0)
		return slot0.skill and slot0.skill.activeAnim or reapersDance.runtime(slot0).activeAnim or "attack3"
	end
	reapersDance.anim = reapersDanceAnim
	local function reapersDanceTargetable(slot0, slot1, slot2, slot3)
		return heavensJudgmentOnAnimationHelper1(slot2) and (not slot3 or slot3(slot2, slot1, slot0)) and (not _G.__slotStage6RiftTargetAllowed or _G.__slotStage6RiftTargetAllowed(slot0, slot1, slot2))
	end
	reapersDance.targetable = reapersDanceTargetable
	local function reapersDanceTargets(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13
		slot3 = slot3 or slot0._awakeningMetric
		slot4 = reapersDance.runtime(slot1)
		slot5 = tonumber(slot4.radius) or 70
		slot6 = math.max(1, math.floor(tonumber(slot4.maxTargets) or 3))
		slot7 = {}
		slot8 = ipairs
		slot10 = slot0.enemies or {}

		for slot11, slot12 in slot8(slot10) do
			slot13 = nil

			if reapersDance.targetable(slot0, slot1, slot12, slot2) then
				slot13 = require("src.game.combat").skill_reach.squared(slot1, slot12, slot3 and slot3(slot1, slot12) or ((slot12.x or 0) - (slot1.x or 0))^2 + ((slot12.y or 0) - (slot1.y or 0))^2)
			end

			if slot13 and slot13 <= slot5 * slot5 then
				slot7[#slot7 + 1] = {
					e = slot12,
					d = slot13,
					index = slot11
				}
			end
		end

		table.sort(slot7, function (slot0, slot1)
			if slot0.d == slot1.d then
				return slot0.index < slot1.index
			end

			return slot0.d < slot1.d
		end)

		slot8 = {}
		slot12 = slot6

		for slot12 = 1, math.min(slot12, #slot7) do
			slot8[slot12] = slot7[slot12].e
		end

		return slot8
	end
	reapersDance.targets = reapersDanceTargets
	local function reapersDanceFinish(slot0)
		local slot1, slot2
		slot1 = slot0.skill
		slot2 = slot1 and slot1.danceCast
		if slot0.skill and slot1.danceCast and slot2.fx and slot2.fx.state == "charge" then
			slot2.fx.finished = true
		end

		if slot1 then
			slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
			slot1.danceCast = nil
			slot1.active = false
			slot1.state = nil
		end

		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	reapersDance.finish = reapersDanceFinish
	local function reapersDancePose(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot11, slot12
		slot3 = slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1)

		if not slot3 or not slot3.animations then
			slot2.pose = nil

			return
		end

		slot4 = require("src.game.projectiles").shrink_ray
		slot5, slot6 = slot4.pixel(slot0, slot1, slot3, 0, 0)
		slot7, slot8 = slot4.pixel(slot0, slot1, slot3, 1, 1)
		slot9 = slot1.anim and slot1.anim.name or "idle"

		if not slot3.animations[slot9] then
			slot9 = slot3.animationAliases and slot3.animationAliases[slot9] or "idle"
		end

		if not slot3.animations[slot9] then
			slot9 = "idle"
		end

		slot12 = slot3.animations[slot9] and slot3.animations[slot9].frames or 1
		slot11 = slot3.quads and slot3.quads[slot9]
		slot2.pose = {
			x0 = slot5,
			y0 = slot6,
			dx = slot7 - slot5,
			dy = slot8 - slot6,
			asset = slot3,
			quad = slot11 and slot11[math.max(1, math.min(slot12, slot1.anim and slot1.anim.frame or 1))]
		}
		slot12 = slot3.bodyBounds or slot3.bounds and slot3.bounds.idle and slot3.bounds.idle[1]

		if slot12 then
			slot2.cx, slot2.cy = slot4.pixel(slot0, slot1, slot3, slot12.x + slot12.w * 0.5, slot12.y + slot12.h * 0.5)
		end
	end
	reapersDance.pose = reapersDancePose
	local function reapersDancePlace(slot0, slot1, slot2)
		local slot3, slot4
		slot3, slot4 = nil

		if slot0.entityGroundPoint then
			slot3, slot4 = slot0.entityGroundPoint(slot0, slot1)
		end

		slot2.footY = slot4 or (slot1.y or 0) + 32
		slot2.x = slot3 or slot1.x or 0
		slot2.y = slot2.footY - 10 * (slot2.pixel or 2)
		slot2.face = (slot1.facing or 1) < 0 and -1 or 1

		reapersDance.pose(slot0, slot1, slot2)

		slot2.cy = slot2.cy or slot2.y
		slot2.cx = slot2.cx or slot2.x
	end
	reapersDance.place = reapersDancePlace
	local function reapersDanceCharge(slot0, slot1)
		local slot2, slot3
		slot2 = reapersDance.runtime(slot1)
		slot3 = {
			kind = "reapers_dance",
			t = 0,
			state = "charge",
			dur = math.huge,
			owner = slot1,
			style = slot2.style,
			hits = {},
			radius = tonumber(slot2.radius) or 70,
			linger = tonumber(slot2.linger),
			pixel = math.max(1, math.floor(require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32 + 0.5))
		}

		reapersDance.place(slot0, slot1, slot3)

		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot3

		return slot3
	end
	reapersDance.charge = reapersDanceCharge
	local function reapersDanceUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6
		slot5 = slot1.skill

		if not reapersDance.canAct(slot1) then
			if slot5.danceCast then
				reapersDance.finish(slot1)
			end

			return
		end

		slot6 = reapersDance.anim(slot1)

		if slot5.danceCast then
			if not slot1.anim or slot1.anim.name ~= slot6 then
				reapersDance.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot6

			return
		end

		slot5.cdT = math.min(slot5.cd or 7, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 7) then
			return
		end

		slot5.ready = true

		if not slot1.anim or not reapersDance.targets(slot0, slot1, slot3, slot4)[1] then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.danceCast = {
			struck = false
		}
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingDuelistHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot6
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot6
		slot1.anim._desynced = true
		slot5.danceCast.fx = reapersDance.charge(slot0, slot1)
	end
	reapersDance.updateCast = reapersDanceUpdateCast
	local function reapersDanceFrameDuration(slot0, slot1, slot2)
		local slot3
		slot3 = slot0.skill

		if not slot3 or not slot3.danceCast or not slot0.anim or slot0.anim.name ~= reapersDance.anim(slot0) then
			return slot1, slot2
		end

		return tonumber(slot3.animationSpeed) or tonumber(reapersDance.runtime(slot0).animationSpeed) or 0.08, 1
	end
	reapersDance.frameDuration = reapersDanceFrameDuration
	local function reapersDanceOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot17, slot18, slot19, slot20, slot21
		slot7 = slot1.skill
		slot8 = slot7 and slot7.danceCast

		if not slot8 then
			return
		end

		slot9 = reapersDance.anim(slot1)

		if not reapersDance.canAct(slot1) or not slot1.anim or slot1.anim.name ~= slot9 then
			reapersDance.finish(slot1)

			return
		end

		slot11 = tonumber(slot7.releaseFrame) or tonumber(reapersDance.runtime(slot1).releaseFrame) or 7

		if not slot8.struck and slot11 <= (slot1.anim.frame or 1) then
			slot1.anim.t = 0
			slot1.anim.frame = slot11
			slot8.struck = true

			if not slot8.fx or not not slot12.finished then
				slot8.fx = reapersDance.charge(slot0, slot1)
			end

			slot17 = slot12

			reapersDance.place(slot0, slot1, slot17)

			slot12.sweepT = slot12.t
			slot12.state = "sweep"
			slot12.sweepCy = slot12.cy
			slot12.sweepCx = slot12.cx
			slot12.sweepPose = slot12.pose
			slot13 = require("src.game.projectiles").spellblade_vortex
			slot18 = slot0

			for slot17, slot18 in ipairs(reapersDance.targets(slot18, slot1, slot4, slot5)) do
				slot19, slot20 = slot13.targetPoint(slot0, slot18)
				slot12.hits[#slot12.hits + 1] = {
					target = slot18,
					x = slot19,
					y = slot20,
					half = slot13.targetCover(slot0, slot18) and slot21.half or 16
				}

				if slot6 then
					slot6(slot18, (slot3 or 0) * (tonumber(slot10.dmgMul) or 1.6), slot1, nil, {
						basicAttack = false,
						battleSkillDamage = true,
						reapersDance = true
					})
				end
			end

			return
		end

		slot12 = slot2 and slot2.animations and slot2.animations[slot9]

		if (slot1.anim.frame or 1) > (slot12 and slot12.frames or 12) then
			reapersDance.finish(slot1)
		end
	end
	reapersDance.onAnimation = reapersDanceOnAnimation
	local function reapersDanceTrack(slot0, slot1)
		if slot1.state == "charge" then
			if heavensJudgmentOnAnimationHelper1(slot1.owner) then
				reapersDance.place(slot0, slot1.owner, slot1)
			end
		elseif slot1.state == "sweep" then
			if not heavensJudgmentOnAnimationHelper1(slot1.owner) then
				slot1.pose = nil
			else
				reapersDance.pose(slot0, slot1.owner, slot1)
			end

			if (slot1.linger or reapersDance.LINGER) <= (slot1.t or 0) - (slot1.sweepT or 0) then
				slot1.finished = true
			end
		end
	end
	reapersDance.track = reapersDanceTrack
	local function reapersDanceEndBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.skill and slot5.skill.kind == "ReapersDance" and slot5.skill.danceCast then
				reapersDance.finish(slot5)
			end
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "reapers_dance" then
				slot5.finished = true
			end
		end
	end
	reapersDance.endBattle = reapersDanceEndBattle
end

do -- bramblePrison
	bramblePrison = { STRUCK = 0.55, GROW = 0.22, LINGER = 0.8 }
	bramblePrison.canAct = chainSpear.canAct
	local function guardianSwordfallTrackHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function bramblePrisonRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	bramblePrison.runtime = bramblePrisonRuntime
	local function bramblePrisonAnim(slot0)
		return slot0.skill and slot0.skill.activeAnim or bramblePrison.runtime(slot0).activeAnim or "attack2"
	end
	bramblePrison.anim = bramblePrisonAnim
	local function bramblePrisonIsBoss(slot0)
		return slot0 ~= nil and (slot0.isBoss == true or slot0.isFinalBoss == true or slot0.finalBoss == true)
	end
	bramblePrison.isBoss = bramblePrisonIsBoss
	local function bramblePrisonNow(slot0)
		return slot0 and slot0._waveTimeAcc or 0
	end
	bramblePrison.now = bramblePrisonNow
	local function bramblePrisonTargetable(slot0, slot1, slot2, slot3)
		return guardianSwordfallTrackHelper1(slot2) and (not slot3 or slot3(slot2, slot1, slot0)) and (not _G.__slotStage6RiftTargetAllowed or _G.__slotStage6RiftTargetAllowed(slot0, slot1, slot2))
	end
	bramblePrison.targetable = bramblePrisonTargetable
	local function bramblePrisonCageable(slot0, slot1)
		return guardianSwordfallTrackHelper1(slot1) and not slot1._bramblePrison and bramblePrison.now(slot0) >= (slot1._brambleFreeAt or -math.huge)
	end
	bramblePrison.cageable = bramblePrisonCageable
	local function bramblePrisonPicks(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10, slot12, slot14, slot15, slot16, slot17
		slot3 = slot3 or slot0._awakeningMetric
		slot5 = bramblePrison.runtime(slot1)
		slot6 = tonumber(slot5.range) or 70
		slot7 = math.max(1, math.floor(tonumber(slot5.maxTargets) or 1))
		slot8 = {}
		slot9 = {}

		slot10 = function(slot0)
			return require("src.game.combat").skill_reach.squared(slot1, slot0, slot3 and slot3(slot1, slot0) or ((slot0.x or 0) - (slot1.x or 0))^2 + ((slot0.y or 0) - (slot1.y or 0))^2)
		end

		for slot14, slot15 in ipairs(slot0.enemies or {}) do
			if (not slot4 or not slot4[slot15]) and bramblePrison.targetable(slot0, slot1, slot15, slot2) then
				slot16 = slot10(slot15)

				if slot16 <= slot6 * slot6 then
					slot17 = bramblePrison.cageable(slot0, slot15) and slot8 or slot9
					slot17[#slot17 + 1] = {
						e = slot15,
						d = slot16,
						index = slot14,
						cur = slot15 == slot1.target
					}
				end
			end
		end

		table.sort(slot8, function (slot0, slot1)
			if slot0.cur ~= slot1.cur then
				return slot0.cur
			end

			if slot0.d == slot1.d then
				return slot0.index < slot1.index
			end

			return slot0.d < slot1.d
		end)
		table.sort(slot9, function (slot0, slot1)
			if slot0.d == slot1.d then
				return slot0.index < slot1.index
			end

			return slot0.d < slot1.d
		end)

		slot12 = {}

		for slot16, slot17 in ipairs(slot8) do
			if slot7 > #slot12 then
				slot12[#slot12 + 1] = slot17.e
			end
		end

		for slot16, slot17 in ipairs(slot9) do
			if slot7 > #slot12 then
				slot12[#slot12 + 1] = slot17.e
			end
		end

		return slot12
	end
	bramblePrison.picks = bramblePrisonPicks
	local function bramblePrisonPick(slot0, slot1, slot2, slot3)
		return bramblePrison.picks(slot0, slot1, slot2, slot3)[1]
	end
	bramblePrison.pick = bramblePrisonPick
	local function bramblePrisonFinish(slot0)
		local slot1
		slot1 = slot0.skill

		if slot1 then
			slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
			slot1.prisonCast = nil
			slot1.active = false
			slot1.state = nil
		end

		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	bramblePrison.finish = bramblePrisonFinish
	local function bramblePrisonUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9
		slot5 = slot1.skill

		if not bramblePrison.canAct(slot1) then
			if slot5.prisonCast then
				bramblePrison.finish(slot1)
			end

			return
		end

		slot6 = bramblePrison.anim(slot1)

		if slot5.prisonCast then
			if not slot1.anim or slot1.anim.name ~= slot6 then
				bramblePrison.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot6

			return
		end

		slot5.cdT = math.min(slot5.cd or 7, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 7) then
			return
		end

		slot5.ready = true

		if not (slot1.anim and bramblePrison.picks(slot0, slot1, slot3, slot4) or {})[1] then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.prisonCast = {
			struck = false,
			target = slot8,
			targets = slot7
		}
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingDuelistHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot6
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot6
		slot1.anim._desynced = true
		slot9 = (slot8.x or 0) >= (slot1.x or 0) and 1 or -1
		slot1._attackFacing = slot9
		slot1.facing = slot9
	end
	bramblePrison.updateCast = bramblePrisonUpdateCast
	local function bramblePrisonFrameDuration(slot0, slot1, slot2)
		local slot3, slot4, slot5
		slot3 = slot0.skill

		if not slot3 or not slot3.prisonCast or not slot0.anim or slot0.anim.name ~= bramblePrison.anim(slot0) then
			return slot1, slot2
		end

		slot4 = bramblePrison.runtime(slot0)
		slot5 = slot4.frameSpeeds

		if slot5 and slot5[slot0.anim.frame or 1] then
			return tonumber(slot5[slot0.anim.frame or 1]), 1
		end

		return tonumber(slot3.animationSpeed) or tonumber(slot4.animationSpeed) or 0.09, 1
	end
	bramblePrison.frameDuration = bramblePrisonFrameDuration
	local function bramblePrisonMeasure(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot13, slot17, slot18, slot19, slot20, slot21, slot22, slot23
		slot3 = slot1.x or 0
		slot4 = (slot1.y or 0) + 16

		if slot0.entityGroundPoint then
			slot3, slot4 = slot0.entityGroundPoint(slot0, slot1)
		end

		slot2.gy = slot4
		slot2.gx = slot3

		slot5 = require("src.game.projectiles").spellblade_vortex.targetCover(slot0, slot1, nil, "idle", 1)

		if slot5 and slot5.data then
			slot6, slot7, slot8, slot9 = nil

			for slot13 = 0, slot5.qh - 1 do
				for slot17 = 0, slot5.qw - 1 do
					slot18, slot19, slot20, slot21 = slot5.data:getPixel(slot5.qx + slot17, slot5.qy + slot13)

					if slot21 > 0 then
						slot22 = slot5.ox + slot5.ux * (slot17 + 0.5)
						slot23 = slot5.oy + slot5.uy * (slot13 + 0.5)
						slot8 = math.max(slot8 or slot22, slot22)
						slot6 = math.min(slot6 or slot22, slot22)
						slot9 = math.max(slot9 or slot23, slot23)
						slot7 = math.min(slot7 or slot23, slot23)
					end
				end
			end

			if slot6 then
				slot2.box = {
					x0 = slot6,
					x1 = slot8,
					y0 = slot7,
					y1 = slot9
				}
			end
		end

		if not slot2.box then
			slot6 = require("src.game.projectiles").spellblade_vortex.drawSize(slot0)
			slot2.box = {
				x0 = slot3 - slot6 * 0.3,
				x1 = slot3 + slot6 * 0.3,
				y0 = slot4 - slot6 * 0.8,
				y1 = slot4
			}
		end
	end
	bramblePrison.measure = bramblePrisonMeasure
	local function bramblePrisonImprison(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7
		slot4 = bramblePrison.runtime(slot1)
		slot5 = bramblePrison.isBoss(slot2)
		slot6 = math.max(1, math.floor((tonumber(slot1.maxhp) or 100) * (tonumber(slot4.cageHp) or 0.15) + 0.5))
		slot7 = {
			t = 0,
			hp = slot6,
			maxhp = slot6,
			dur = slot5 and (tonumber(slot4.bossDuration) or 1) or tonumber(slot4.duration) or 3,
			x = slot2.x,
			y = slot2.y,
			owner = slot1,
			boss = slot5,
			immune = tonumber(slot4.immune) or 4
		}
		slot2._bramblePrison = slot7
		slot2._meleeLoop = false
		slot2._pendingOrcHit = nil
		slot2._pendingGoblinHit = nil
		slot2.pendingTarget = nil
		slot2.shotPending = false
		slot2._pendingJesterPrankHit = nil
		slot2._pendingLizardHunterThrow = nil
		slot2._pendingFirebreatherHit = nil
		slot2._pendingHowlHit = nil
		slot2._kb = nil
		slot3.state = "hold"
		slot3.prison = slot7

		return slot7
	end
	bramblePrison.imprison = bramblePrisonImprison
	local function bramblePrisonOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18, slot19, slot22, slot23, slot24
		slot7 = slot1.skill
		slot8 = slot7 and slot7.prisonCast

		if not slot8 then
			return
		end

		slot9 = bramblePrison.anim(slot1)

		if not bramblePrison.canAct(slot1) or not slot1.anim or slot1.anim.name ~= slot9 then
			bramblePrison.finish(slot1)

			return
		end

		slot11 = tonumber(slot7.releaseFrame) or tonumber(bramblePrison.runtime(slot1).releaseFrame) or 5

		if not slot8.struck and slot11 <= (slot1.anim.frame or 1) then
			slot1.anim.t = 0
			slot1.anim.frame = slot11
			slot8.struck = true
			slot12 = math.max(1, math.floor(tonumber(slot10.maxTargets) or 1))
			slot13 = {}
			slot14 = {}
			slot15 = ipairs
			slot17 = slot8.targets or {
				slot8.target
			}

			for slot18, slot19 in slot15(slot17) do
				if slot12 > #slot13 and bramblePrison.targetable(slot0, slot1, slot19, slot4) then
					slot13[#slot13 + 1] = slot19
					slot14[slot19] = true
				end
			end

			if slot12 > #slot13 then
				slot19 = slot0

				for slot18, slot19 in ipairs(bramblePrison.picks(slot19, slot1, slot4, slot5, slot14)) do
					if slot12 > #slot13 then
						slot13[#slot13 + 1] = slot19
					end
				end
			end

			if not slot13[1] then
				return
			end

			slot15 = slot1.x or 0
			slot16 = (slot1.y or 0) + 16

			if slot0.entityGroundPoint then
				slot15, slot16 = slot0.entityGroundPoint(slot0, slot1)
			end

			slot17 = math.max(1, math.floor(require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32 + 0.5))
			slot18 = (slot13[1].x or 0) >= (slot1.x or 0) and 1 or -1
			slot8.fxs = {}

			for slot22, slot23 in ipairs(slot13) do
				slot24 = {
					state = "gone",
					t = 0,
					how = "wither",
					kind = "bramble_prison",
					dur = math.huge,
					owner = slot1,
					target = slot23,
					style = slot10.style,
					hits = {},
					seed = math.floor((slot23.x or 0) * 7 + (slot23.y or 0) * 3) % 97,
					k = slot22,
					stomp = slot22 == 1,
					stompStyle = slot10.stomp,
					face = (slot1.x or 0) >= (slot23.x or 0) and 1 or -1,
					pixel = slot17
				}

				bramblePrison.measure(slot0, slot23, slot24)

				slot24.fromY = slot16
				slot24.fromX = slot15 + slot18 * 8 * slot17
				slot0.vfx = slot0.vfx or {}
				slot0.vfx[#slot0.vfx + 1] = slot24
				slot8.fxs[slot22] = slot24

				if slot6 then
					slot6(slot23, (slot3 or 0) * (tonumber(slot10.dmgMul) or 1.2), slot1, nil, {
						basicAttack = false,
						battleSkillDamage = true,
						bramblePrison = true
					})
				end

				if not bramblePrison.cageable(slot0, slot23) then
					slot24.endT = bramblePrison.STRUCK
				else
					bramblePrison.imprison(slot0, slot1, slot23, slot24)
				end
			end

			slot8.fx = slot8.fxs[1]

			return
		end

		slot12 = slot2 and slot2.animations and slot2.animations[slot9]

		if (slot1.anim.frame or 1) > (slot12 and slot12.frames or 6) then
			bramblePrison.finish(slot1)
		end
	end
	bramblePrison.onAnimation = bramblePrisonOnAnimation
	local function bramblePrisonRelease(slot0, slot1, slot2)
		local slot3, slot4
		slot3 = slot1.prison
		slot4 = slot1.target

		if slot1.target and slot3 and slot4._bramblePrison == slot3 then
			slot4._bramblePrison = nil
			slot4._brambleFreeAt = bramblePrison.now(slot0) + (slot3.immune or 4)
		end

		slot1.endT = slot1.t or 0
		slot1.how = slot2
		slot1.state = "gone"
	end
	bramblePrison.release = bramblePrisonRelease
	local function bramblePrisonSwing(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9
		slot4 = slot1.anim

		if not slot4 then
			return
		end

		if slot2.swing then
			if slot4.name ~= "attack" then
				slot2.swing = nil

				return
			end

			if (slot4.frame or 1) < slot2.swing then
				return
			end

			slot2.swing = nil
			slot2.hp = math.max(0, slot2.hp - math.max(1, (tonumber(slot1.dmg) or 1) * (1 - (slot1._shrinkRay and tonumber(slot1._shrinkRay.cut) or 0))))
			slot3.hits[#slot3.hits + 1] = {
				t = slot3.t or 0,
				hp = slot2.hp
			}

			return
		end

		if (slot1.coolTicks or 0) > 0 or (slot1.stunT or 0) > 0 or (slot1.fearT or 0) > 0 then
			return
		end

		if slot4.name ~= "idle" and slot4.name ~= "walk" then
			return
		end

		if slot1.noBasicAttack == true or require("src.game.combat").pursuit_wedge.isPassThrough(slot1) then
			return
		end

		slot5 = ipairs
		slot7 = slot0.allies or {}

		for slot8, slot9 in slot5(slot7) do
			if slot9 and slot9.alive and not slot9.dying and slot9._overloadDischargeAnimLock then
				return
			end
		end

		slot5 = slot0.getUnitAssetForEnemy and slot0:getUnitAssetForEnemy(slot1)

		if not (slot5 and slot5.animations and slot5.animations.attack) then
			return
		end

		slot2.swing = math.max(1, math.min(slot6.frames or 1, require("src.game.enemy_skills").basic_attack_frames.get(slot1) or math.ceil((slot6.frames or 4) * 0.6)))
		slot1.coolTicks = slot1.atkTicks or 60
		slot1.facing = slot3.face
		slot4.reverse = nil
		slot4.t = 0
		slot4.frame = 1
		slot4.name = "attack"
	end
	bramblePrison.swing = bramblePrisonSwing
	local function bramblePrisonTrack(slot0, slot1)
		local slot2, slot3, slot4, slot5
		slot2 = slot1.t or 0
		slot3 = math.max(0, slot2 - (slot1.lastT or slot2))
		slot1.lastT = slot2

		if slot1.state == "hold" then
			slot5 = slot1.prison

			if not guardianSwordfallTrackHelper1(slot1.target) or slot4._bramblePrison ~= slot5 then
				bramblePrison.release(slot0, slot1, "wither")

				return
			end

			slot5.t = slot5.t + slot3

			if slot4._bossSkillBusy or slot4._berserkPending or slot4._fireBreathReady or slot4._lizardBruteMarshDriveReady then
				bramblePrison.release(slot0, slot1, "break")

				return
			end

			slot4._kb = nil
			slot4.y = slot5.y
			slot4.x = slot5.x

			bramblePrison.swing(slot0, slot4, slot5, slot1)

			if slot5.hp <= 0 then
				bramblePrison.release(slot0, slot1, "break")
			elseif slot5.dur <= slot5.t then
				bramblePrison.release(slot0, slot1, "wither")
			end
		elseif bramblePrison.LINGER < slot2 - (slot1.endT or 0) then
			slot1.finished = true
		end
	end
	bramblePrison.track = bramblePrisonTrack
	local function bramblePrisonEndBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.skill and slot5.skill.kind == "BramblePrison" and slot5.skill.prisonCast then
				bramblePrison.finish(slot5)
			end
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.enemies or {}

		for slot4, slot5 in slot1(slot3) do
			slot5._brambleFreeAt = nil
			slot5._bramblePrison = nil
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "bramble_prison" then
				slot5.finished = true
			end
		end
	end
	bramblePrison.endBattle = bramblePrisonEndBattle
end

do -- dimensionalDuel
	dimensionalDuel = { CONTACT = 3, LIFT = 70, TRAIL_N = 6, STEP_IN = 12, CHARGE = 0.35, HALF = 60, IN = 0.28, OUT = 0.2, TRAIL = 0.05, SLASH = 0.45, LINGER = 0.7 }
	dimensionalDuel.canAct = chainSpear.canAct
	local function flashSlashTargetableHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function dimensionalDuelTrackHelper1(slot0)
		local slot1, slot3, slot4, slot5
		if slot0.isMirror then
			return true
		end

		slot1 = pairs
		slot3 = slot0.imprints or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5 and slot5.id == "timeless" then
				return true
			end
		end

		return false
	end
	local function dimensionalDuelRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	dimensionalDuel.runtime = dimensionalDuelRuntime
	local function dimensionalDuelAnim(slot0)
		return slot0.skill and slot0.skill.activeAnim or dimensionalDuel.runtime(slot0).activeAnim or "attack2"
	end
	dimensionalDuel.anim = dimensionalDuelAnim
	local function dimensionalDuelMatches(slot0)
		return slot0 ~= nil and slot0.skill ~= nil and slot0.skill.kind == "DimensionalDuel"
	end
	dimensionalDuel.matches = dimensionalDuelMatches
	dimensionalDuel.isBoss = bramblePrison.isBoss
	local function dimensionalDuelOf(slot0)
		local slot1
		if (type(slot0) == "table" and rawget(slot0, "_dimensionalDuel") or nil) and slot1.over then
			slot0._dimensionalDuel = nil
			slot1 = nil
		end

		return slot1 or type(slot0) == "table" and rawget(slot0, "_skyborne") or nil
	end
	dimensionalDuel.of = dimensionalDuelOf
	local function dimensionalDuelSeparated(slot0, slot1, slot2)
		if slot1 == slot2 then
			return false
		end

		return dimensionalDuel.of(slot1) ~= dimensionalDuel.of(slot2)
	end
	dimensionalDuel.separated = dimensionalDuelSeparated
	local function dimensionalDuelTogether(slot0, slot1)
		local slot2
		if not slot0 or not slot1 or slot0 == slot1 then
			return false
		end

		return rawget(slot0, "_dimensionalPocket") ~= nil and not slot2.over and slot2.stage == "away" and rawget(slot1, "_dimensionalPocket") == slot2
	end
	dimensionalDuel.together = dimensionalDuelTogether
	local function dimensionalDuelBlocks(slot0, slot1, slot2, slot3)
		if not slot1 or slot1 == slot2 then
			return false
		end

		if not dimensionalDuel.of(slot1) and not dimensionalDuel.of(slot2) then
			return false
		end

		if slot3 and (slot3.dot or slot3.burn or slot3.poison or slot3.bleed or slot3.damageOverTime or slot3.directDamage == false or slot3.combatExperienceReplay) then
			return false
		end

		return dimensionalDuel.separated(slot0, slot1, slot2)
	end
	dimensionalDuel.blocks = dimensionalDuelBlocks
	local function dimensionalDuelTargetable(slot0, slot1, slot2, slot3)
		return flashSlashTargetableHelper1(slot2) and (not slot3 or slot3(slot2, slot1, slot0)) and (not _G.__slotStage6RiftTargetAllowed or _G.__slotStage6RiftTargetAllowed(slot0, slot1, slot2))
	end
	dimensionalDuel.targetable = dimensionalDuelTargetable
	local function dimensionalDuelReachedBy(slot0, slot1, slot2)
		local slot6, slot7
		if not slot2 then
			return true
		end

		for slot6, slot7 in ipairs(slot2) do
			if (tonumber(slot7.t) or 0) > 0 and flashSlashTargetableHelper1(slot7.owner) and not dimensionalDuel.separated(slot0, slot7.owner, slot1) then
				return true
			end
		end

		return false
	end
	dimensionalDuel.reachedBy = dimensionalDuelReachedBy
	local function dimensionalDuelLast(slot0, slot1)
		local slot2, slot3, slot5, slot6, slot7
		slot2 = require("src.game.combat").rockfall

		if slot2 and slot2.hasPending and slot2.hasPending(slot0) then
			return false
		end

		if slot0._enemySpawnQueue and not slot0._enemySpawned then
			return false
		end

		slot3 = ipairs
		slot5 = slot0.enemies or {}

		for slot6, slot7 in slot3(slot5) do
			if slot7 ~= slot1 and flashSlashTargetableHelper1(slot7) and not slot7.isHusk and not slot7._tricksterCharm and not slot7.isCrystalGuardWall and (not dimensionalDuel.of(slot7) or dimensionalDuel.of(slot7) == dimensionalDuel.of(slot1)) then
				return false
			end
		end

		return true
	end
	dimensionalDuel.last = dimensionalDuelLast
	local function dimensionalDuelPick(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot12, slot13, slot14, slot15
		slot3 = slot3 or slot0._awakeningMetric
		slot4 = tonumber(dimensionalDuel.runtime(slot1).range) or 70

		slot5 = function(slot0)
			-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
			return require("src.game.combat").skill_reach.squared(dimensionalDuel, slot0, uv1 and uv1(dimensionalDuel, slot0) or ((slot0.x or 0) - (dimensionalDuel.x or 0))^2 + ((slot0.y or 0) - (dimensionalDuel.y or 0))^2)
		end

		slot6 = slot1.target
		slot7, slot8, slot9 = nil
		slot10 = ipairs
		slot12 = slot0.enemies or {}

		for slot13, slot14 in slot10(slot12) do
			if dimensionalDuel.targetable(slot0, slot1, slot14, slot2) then
				slot15 = slot5(slot14)

				if slot14 == slot6 and slot15 <= slot4 * slot4 then
					return slot6
				end

				if slot15 <= slot4 * slot4 and (not slot7 or slot15 < slot8 or slot15 == slot8 and slot13 < slot9) then
					slot9 = slot13
					slot8 = slot15
					slot7 = slot14
				end
			end
		end

		return slot7
	end
	dimensionalDuel.pick = dimensionalDuelPick
	local function dimensionalDuelFinish(slot0)
		local slot1
		slot1 = slot0.skill

		if slot1 then
			slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
			slot1.duelCast = nil
			slot1.active = false
			slot1.state = nil
		end

		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	dimensionalDuel.finish = dimensionalDuelFinish
	local function dimensionalDuelUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8
		slot5 = slot1.skill

		if not dimensionalDuel.canAct(slot1) then
			if slot5.duelCast then
				dimensionalDuel.finish(slot1)
			end

			return
		end

		slot6 = dimensionalDuel.anim(slot1)

		if slot5.duelCast then
			if not slot1.anim or slot1.anim.name ~= slot6 then
				dimensionalDuel.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot6

			return
		end

		slot5.cdT = math.min(slot5.cd or 8, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 8) then
			return
		end

		slot5.ready = true

		if not (slot1.anim and dimensionalDuel.pick(slot0, slot1, slot3, slot4)) then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.duelCast = {
			struck = false,
			target = slot7
		}
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingDuelistHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot6
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot6
		slot1.anim._desynced = true
		slot8 = (slot7.x or 0) >= (slot1.x or 0) and 1 or -1
		slot1._attackFacing = slot8
		slot1.facing = slot8

		if dimensionalDuel.runtime(slot1).charge then
			slot5.duelCast.charge = dimensionalDuel.chargeEntry(slot0, slot1)
		end
	end
	dimensionalDuel.updateCast = dimensionalDuelUpdateCast
	local function dimensionalDuelFrameDuration(slot0, slot1, slot2)
		local slot3, slot4
		slot3 = slot0.skill
		slot4 = slot0.anim and slot0.anim.name

		if slot0.skill and slot3.duelCast and slot4 == dimensionalDuel.anim(slot0) then
			return tonumber(slot3.animationSpeed) or tonumber(dimensionalDuel.runtime(slot0).animationSpeed) or 0.08, 1
		end

		if slot4 == "attack" and (slot0._aspdBuffT or 0) > 0 then
			return slot1, slot2 * (1 + math.max(0, tonumber(slot0._aspdBuff) or 0))
		end

		return slot1, slot2
	end
	dimensionalDuel.frameDuration = dimensionalDuelFrameDuration
	local function dimensionalDuelPose(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11
		slot3 = nil
		slot3 = slot2 and slot0.getUnitAssetForEnemy and slot0:getUnitAssetForEnemy(slot1) or slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1)
		slot4, slot5 = nil

		if slot0.entityGroundPoint then
			slot4, slot5 = slot0.entityGroundPoint(slot0, slot1)
		end

		slot6 = {
			footX = slot4 or slot1.x or 0,
			footY = slot5 or (slot1.y or 0) + 16
		}

		if not slot3 or not slot3.quads or not slot3.imageData then
			return slot6
		end

		slot7 = require("src.game.projectiles").spellblade_vortex
		slot6.x0, slot6.y0 = slot7.spritePoint(slot0, slot1, slot3, 0, 0, slot2 == true)
		slot8, slot9 = slot7.spritePoint(slot0, slot1, slot3, 1, 1, slot2 == true)
		slot6.dx = slot8 - slot6.x0
		slot6.dy = slot9 - slot6.y0
		slot10 = slot1.anim and slot1.anim.name or "idle"

		if not slot3.animations or not slot3.animations[slot10] then
			slot10 = slot3.animations and slot3.animations.walk and "walk" or "idle"
		end

		slot11 = slot3.quads[slot10]
		slot6.quad = slot11 and slot11[math.max(1, math.min(#slot11, slot1.anim and slot1.anim.frame or 1))]
		slot6.asset = slot3

		return slot6
	end
	dimensionalDuel.pose = dimensionalDuelPose
	local function dimensionalDuelPlaceHelper1(slot0, slot1, slot2, slot3)
		local slot4
		if not slot3.quad or slot2 - (slot0[slot1 .. "T"] or -1) < dimensionalDuel.TRAIL then
			return
		end

		slot0[slot1 .. "T"] = slot2
		slot4 = slot0[slot1] or {}
		slot0[slot1] = slot4
		slot4[#slot4 + 1] = {
			t = slot2,
			pose = slot3
		}

		if dimensionalDuel.TRAIL_N < #slot4 then
			table.remove(slot4, 1)
		end
	end
	local function dimensionalDuelPlace(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7
		slot2 = slot1.t or 0
		slot3 = slot1.owner

		if flashSlashTargetableHelper1(slot1.owner) then
			slot4 = dimensionalDuel.pose(slot0, slot3, false)
			slot1.a = {
				x = slot4.footX,
				y = slot4.footY,
				pose = slot4.quad and slot4 or nil
			}

			if slot4.quad and dimensionalDuel.TRAIL <= slot2 - (slot1.trailT or -1) then
				slot1.trailT = slot2
				slot1.trail = slot1.trail or {}
				slot1.trail[#slot1.trail + 1] = {
					t = slot2,
					pose = slot4
				}

				if dimensionalDuel.TRAIL_N < #slot1.trail then
					table.remove(slot1.trail, 1)
				end
			end
		elseif slot1.a then
			slot1.a.gone = true
		end

		slot4 = dimensionalDuel.runtime(slot3).charge
		slot5 = slot1.duel and slot1.duel.enemy or slot1.target

		if slot5 and flashSlashTargetableHelper1(slot5) then
			slot6 = dimensionalDuel.pose(slot0, slot5, true)
			slot1.b = {
				x = slot6.footX,
				y = slot6.footY,
				pose = slot6.quad and slot6 or nil
			}

			if slot4 then
				dimensionalDuelPlaceHelper1(slot1, "trailB", slot2, slot6)
			end
		elseif slot1.b then
			slot1.b.gone = true
		end

		slot6 = slot1.duel and slot1.duel.ally or slot1.ally

		if slot6 and flashSlashTargetableHelper1(slot6) and (not slot1.allyHomeT or slot1.allyHomeT > slot2) then
			slot7 = dimensionalDuel.pose(slot0, slot6, false)
			slot1.c = {
				x = slot7.footX,
				y = slot7.footY,
				pose = slot7.quad and slot7 or nil
			}

			if slot4 then
				dimensionalDuelPlaceHelper1(slot1, "trailC", slot2, slot7)
			end
		elseif slot1.c then
			slot1.c.gone = true
		end
	end
	dimensionalDuel.place = dimensionalDuelPlace
	local function dimensionalDuelEntry(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6
		slot2 = ipairs
		slot4 = slot0.vfx or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6.kind == "dimensional_duel" and slot6.part == "duel" and slot6.owner == slot1 and not slot6.finished and not slot6.endT then
				return slot6
			end
		end

		slot2 = ipairs
		slot4 = slot0.vfx or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6.kind == "dimensional_duel" and slot6.part == "duel" and slot6.owner == slot1 and not slot6.finished then
				slot6.hasteEnd = math.min(slot6.hasteEnd or 0, slot6.t or 0)
			end
		end

		slot3 = {
			kind = "dimensional_duel",
			_spellEchoSeen = false,
			t = 0,
			part = "duel",
			dur = math.huge,
			owner = slot1,
			style = dimensionalDuel.runtime(slot1).style,
			seed = math.floor((slot1.x or 0) * 3 + (slot1.y or 0) * 7) % 89,
			pixel = math.max(1, math.floor(require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32 + 0.5))
		}
		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot3

		dimensionalDuel.place(slot0, slot3)

		return slot3
	end
	dimensionalDuel.entry = dimensionalDuelEntry
	local function dimensionalDuelChargeEntry(slot0, slot1)
		local slot2, slot3, slot4
		slot2 = dimensionalDuel.runtime(slot1)
		slot3 = {
			kind = "dimensional_duel",
			_spellEchoSeen = false,
			t = 0,
			part = "charge",
			dur = math.huge,
			owner = slot1,
			style = slot2.style,
			seed = math.floor((slot1.x or 0) * 3 + (slot1.y or 0) * 7) % 89,
			pixel = math.max(1, math.floor(require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32 + 0.5))
		}
		slot4 = dimensionalDuel.pose(slot0, slot1, false)
		slot3.a = {
			x = slot4.footX,
			y = slot4.footY,
			pose = slot4.quad and slot4 or nil
		}
		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot3

		return slot3
	end
	dimensionalDuel.chargeEntry = dimensionalDuelChargeEntry
	local dimensionalDuelPendingFields = { "shotPending", "pendingTarget", "_pendingGoblinHit", "_pendingOrcHit", "_meleeLoop", "_pendingHowlHit", "_pendingFirebreatherHit", "_pendingLizardHunterThrow", "_pendingJesterPrankHit" }
	local function dimensionalDuelSeverHelper1(slot0)
		local slot4, slot5
		for slot4, slot5 in ipairs(dimensionalDuelPendingFields) do
			if slot5 ~= "shotPending" and slot5 == "_meleeLoop" then
				-- Nothing
			end

			slot0[slot5] = nil
		end
	end
	local function dimensionalDuelSever(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9
		slot2 = slot1.ally

		slot3 = function(slot0)
			return slot0 ~= nil and (slot0 == slot1.owner or slot0 == slot2)
		end

		slot4 = ipairs
		slot6 = slot0.enemies or {}

		for slot7, slot8 in slot4(slot6) do
			if slot8 ~= slot1.enemy and (slot3(slot8.target) or slot3(slot8.pendingTarget)) then
				dimensionalDuelSeverHelper1(slot8)

				slot8.target = nil
			end
		end

		slot4 = slot1.enemy

		if not slot3(slot4.target) then
			dimensionalDuelSeverHelper1(slot4)

			slot4.target = nil
		end

		if slot4.pendingTarget and not slot3(slot4.pendingTarget) then
			dimensionalDuelSeverHelper1(slot4)
		end

		slot5 = ipairs
		slot7 = slot0.allies or {}

		for slot8, slot9 in slot5(slot7) do
			if not slot3(slot9) and slot9.target == slot1.enemy then
				slot9.target = nil
			end
		end

		if slot2 and (slot2.target ~= slot4 or slot2.pendingTarget and slot2.pendingTarget ~= slot4) then
			slot2.pendingTarget = nil
			slot2.shotPending = false
			slot2.target = nil
		end

		slot5 = ipairs
		slot7 = slot0.projectiles or {}

		for slot8, slot9 in slot5(slot7) do
			if slot9.owner == slot1.enemy or slot9.owner == slot1.owner then
				slot9.alive = false
			end
		end

		if slot4._bramblePrison then
			slot5 = ipairs
			slot7 = slot0.vfx or {}

			for slot8, slot9 in slot5(slot7) do
				if slot9.kind == "bramble_prison" and slot9.prison == slot4._bramblePrison then
					bramblePrison.release(slot0, slot9, "break")
				end
			end
		end

		if slot4._batSummonCasting then
			slot4._batSkillManualAdvanced = false
			slot4._batSummonT = nil
			slot4._batSummonFired = false
			slot4._batSummonCasting = false

			if slot4.anim and slot4.anim.name == "skill" then
				slot4.anim.t = 0
				slot4.anim.frame = 1
				slot4.anim.name = "idle"
			end
		end

		if slot4._summonPending then
			slot4._summonFired = false
			slot4._summonPending = false

			if slot4.anim and slot4.anim.name == "attack2" then
				slot4.anim.t = 0
				slot4.anim.frame = 1
				slot4.anim.name = "idle"
			end
		end

		if slot4._succubusCharmedTarget then
			require("src.game.enemy_skills").succubus.releaseCharm(slot4._succubusCharmedTarget)
		end
	end
	dimensionalDuel.sever = dimensionalDuelSever
	local function dimensionalDuelSettle(slot0)
		local slot1, slot2
		if not slot0 then
			return
		end

		if slot0._marshDriveAir then
			slot0._marshDriveAir.landed = true
		end

		slot1 = require("src.game.enemy_skills")
		slot2 = slot0._clawedDemonLeap or slot0._highDemonDrive or slot0._spaceKnightBashCast or slot0._spaceCavalryGravityJump or slot0._crystalGuardBarrierState or slot0._greatswordRiderMarshLeap or slot0._hellEnforcerExecution

		if slot0._hellEnforcerExecution then
			slot1.hell_enforcer.cancel(slot0)
		end

		if slot0._clawedDemonLeap then
			slot1.clawed_demon.releaseOnDeath(slot0)
		end

		if slot0._highDemonDrive then
			slot1.high_demon.releaseOnDeath(slot0)
		end

		if slot0._spaceKnightBashCast then
			slot1.space_knight.releaseOnDeath(slot0)
		end

		if slot0._spaceCavalryGravityJump then
			slot1.space_cavalry.releaseOnDeath(slot0)
		end

		if slot0._crystalGuardBarrierState then
			slot1.crystal_guard.releaseOnDeath(slot0)
		end

		if slot0._greatswordRiderMarshLeap then
			slot0._greatswordRiderMarshLeapGroundY = nil
			slot0._greatswordRiderMarshLeapGroundX = nil
			slot0._greatswordRiderMarshLeap = nil
		end

		if type(slot0._pendingGoblinHit) == "table" and slot0._pendingGoblinHit.marshDrivePuddle then
			slot0._pendingGoblinHit = nil
		end

		if slot2 and flashSlashTargetableHelper1(slot0) and slot0.anim then
			slot0.anim._desynced = true
			slot0.anim.reverse = nil
			slot0.anim.t = 0
			slot0.anim.frame = 1
			slot0.anim.name = "idle"
		end
	end
	dimensionalDuel.settle = dimensionalDuelSettle
	local function dimensionalDuelMoveTo(slot0, slot1, slot2)
		local slot3, slot4, slot8, slot9
		slot3 = slot1 - (slot0.x or 0)
		slot4 = slot2 - (slot0.y or 0)
		slot0.y = slot2
		slot0.x = slot1
		slot0._awakeningTeleported = true

		for slot8, slot9 in ipairs({
			"colX",
			"_bodyColX"
		}) do
			if slot0[slot9] then
				slot0[slot9] = slot0[slot9] + slot3
			end
		end

		for slot8, slot9 in ipairs({
			"colY",
			"_bodyColY"
		}) do
			if slot0[slot9] then
				slot0[slot9] = slot0[slot9] + slot4
			end
		end

		slot0._hellEnforcerExecutionLock = nil
		slot0._lizardBruteAttackLock = nil
		slot0._kb = nil
		slot0._posLerp = nil
		slot0._stage6RiftSafeY = slot2
		slot0._stage6RiftSafeX = slot1

		if slot0._stage6RiftPlacementSafeX ~= nil then
			slot0._stage6RiftPlacementSafeY = slot2
			slot0._stage6RiftPlacementSafeX = slot1
		end
	end
	dimensionalDuel.moveTo = dimensionalDuelMoveTo
	local function dimensionalDuelGoHelper1(slot0, slot1)
		local slot2, slot3
		if slot0.entityGroundPoint then
			slot2, slot3 = slot0.entityGroundPoint(slot0, slot1)

			if slot3 then
				return slot3 - (slot1.y or 0)
			end
		end

		return 30
	end
	local function dimensionalDuelSlotsHelper1(slot0)
		local slot1, slot2
		slot1 = math.min(slot0.a.x, slot0.b.x)
		slot2 = math.max(slot0.a.x, slot0.b.x)

		if slot0.c then
			slot2 = math.max(slot2, slot0.c.x)
			slot1 = math.min(slot1, slot0.c.x)
		end

		return (slot1 + slot2) * 0.5
	end
	local function dimensionalDuelSlots(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18, slot19, slot20, slot21, slot23, slot24
		slot4 = (slot2.x or 0) >= (slot1.x or 0) and 1 or -1
		slot5 = ((slot1.x or 0) + (slot2.x or 0)) * 0.5
		slot6 = slot0.area
		slot7 = -math.huge
		slot8 = math.huge

		if slot6 and slot6.w then
			slot8 = slot6.x + slot6.w * 0.85 - dimensionalDuel.HALF
			slot7 = slot6.x + slot6.w * 0.16 + dimensionalDuel.HALF
		end

		slot5 = math.max(slot7, math.min(slot8, slot5))
		slot9 = {}
		slot10 = ipairs
		slot12 = slot0.vfx or {}

		for slot13, slot14 in slot10(slot12) do
			if slot14.kind == "dimensional_duel" and slot14.part == "duel" and slot14.duel and not slot15.over and slot15.slots and slot15.owner ~= slot1 then
				slot9[#slot9 + 1] = dimensionalDuelSlotsHelper1(slot15.slots)
			end
		end

		if #slot9 > 0 then
			slot10 = dimensionalDuel.HALF * 2 + 8
			slot11 = slot5
			slot12 = nil
			slot13 = {
				slot5,
				slot7,
				slot8
			}

			for slot17, slot18 in ipairs(slot9) do
				slot13[#slot13 + 1] = slot18 - slot10
				slot13[#slot13 + 1] = slot18 + slot10
			end

			for slot17, slot18 in ipairs(slot13) do
				slot24 = slot8
				slot18 = math.max(slot7, math.min(slot24, slot18))
				slot19 = math.huge

				for slot23, slot24 in ipairs(slot9) do
					slot19 = math.min(slot19, math.abs(slot18 - slot24))
				end

				slot20 = slot10 <= slot19 and -math.abs(slot18 - slot5) or slot19 - 1000000000

				if slot18 > -math.huge and slot18 < math.huge and (not slot12 or slot12 < slot20) then
					slot12 = slot20
					slot11 = slot18
				end
			end

			slot5 = slot11
		end

		slot11 = tonumber(slot0.groundTopY) and slot10 - 4 - dimensionalDuelGoHelper1(slot0, slot1) or math.min(slot1.y or 0, slot2.y or 0) - dimensionalDuel.LIFT

		slot12 = function(slot0)
			slot1 = slot0._bodyColW or 24

			return slot1, (slot0._bodyColX and slot0._bodyColX + slot1 * 0.5 or slot0.x or 0) - (slot0.x or 0)
		end

		slot13, slot14 = slot12(slot1)
		slot15, slot16 = slot12(slot2)
		slot17 = (slot13 + slot15) * 0.5 - dimensionalDuel.CONTACT

		if not slot3 then
			return {
				x = slot5 - slot4 * slot17 * 0.5 - slot14,
				y = slot11,
				face = slot4
			}, {
				x = slot5 + slot4 * slot17 * 0.5 - slot16,
				y = slot11,
				face = -slot4
			}
		end

		slot18, slot19 = slot12(slot3)
		slot20 = (slot15 + slot18) * 0.5 - dimensionalDuel.CONTACT
		slot21 = slot5 + slot4 * (slot17 - slot20) * 0.5

		return {
			x = slot21 - slot4 * slot17 - slot14,
			y = slot11,
			face = slot4
		}, {
			x = slot21 - slot16,
			y = slot11,
			face = -slot4
		}, {
			x = slot21 + slot4 * slot20 - slot19,
			y = slot11,
			face = -slot4
		}
	end
	dimensionalDuel.slots = dimensionalDuelSlots
	local function dimensionalDuelHold(slot0, slot1)
		local slot2, slot6, slot7, slot8, slot9
		slot2 = slot1.stage == "away" or slot1.stage == "leave"

		for slot6, slot7 in ipairs({
			"a",
			"b",
			"c"
		}) do
			slot9 = (slot2 and slot1.slots or slot1.homes)[slot7]

			slot8 = slot7 == "a" and slot1.owner or slot7 == "b" and slot1.enemy or slot1.ally

			if slot8 and slot8.alive and slot9 then
				dimensionalDuelMoveTo(slot8, slot9.x, slot9.y)

				if slot2 then
					slot8.facing = slot9.face

					if slot7 == "b" and slot1.ally and slot8.target == slot1.ally then
						slot8.facing = -slot9.face
					end
				end
			end
		end
	end
	dimensionalDuel.hold = dimensionalDuelHold
	local function dimensionalDuelGo(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17
		slot2 = slot1.fx
		slot3 = slot1.fx.t or 0
		slot4 = slot1.owner
		slot5 = slot1.enemy
		slot1.slots = {}
		slot1.slots.a, slot1.slots.b, slot1.slots.c = dimensionalDuel.slots(slot0, slot4, slot1.enemy, slot1.ally)
		slot7 = slot4.x or 0
		slot8 = (slot4.y or 0) + dimensionalDuelGoHelper1(slot0, slot4)
		slot9 = slot5.x or 0
		slot10 = (slot5.y or 0) + dimensionalDuelGoHelper1(slot0, slot5)

		if slot0.entityGroundPoint then
			slot7, slot8 = slot0:entityGroundPoint(slot4)
			slot9, slot10 = slot0:entityGroundPoint(slot5)
		end

		slot2.homeB = {
			x = slot9,
			y = slot10
		}
		slot2.homeA = {
			x = slot7,
			y = slot8
		}
		slot1.stage = "away"
		slot5._dimensionalPocket = slot1
		slot4._dimensionalPocket = slot1

		dimensionalDuel.settle(slot4)
		dimensionalDuel.settle(slot5)

		slot11 = function(slot0)
			if dimensionalDuel.entityGroundPoint then
				return dimensionalDuel:entityGroundPoint(slot0)
			end

			return slot0.x or 0, (slot0.y or 0) + dimensionalDuelGoHelper1(dimensionalDuel, slot0)
		end

		if slot6 then
			slot12, slot13 = slot11(slot6)
			slot2.homeC = {
				x = slot12,
				y = slot13
			}
			slot6._dimensionalPocket = slot1

			dimensionalDuel.settle(slot6)

			if slot6._shadowStep then
				slot6._shadowStep.fx.finished = true
				slot6._shadowStep = nil
			end
		end

		dimensionalDuel.hold(slot0, slot1)

		slot5.target = slot4
		slot4.target = slot5

		if slot6 then
			slot6.target = slot5

			dimensionalDuel.stepIn(slot0, slot1)
		end

		slot12, slot13 = slot11(slot4)
		slot14, slot15 = slot11(slot5)
		slot2.awayB = {
			x = slot14,
			y = slot15
		}
		slot2.awayA = {
			x = slot12,
			y = slot13
		}

		if slot6 then
			slot16, slot17 = slot11(slot6)
			slot2.awayC = {
				x = slot16,
				y = slot17
			}
		end

		slot2.trailT = nil
		slot2.trail = {}
		slot2._pocket = nil
		slot2.openT = slot3
		slot2.trailCT = nil
		slot2.trailC = nil
		slot2.trailBT = nil
		slot2.trailB = nil
	end
	dimensionalDuel.go = dimensionalDuelGo
	local function dimensionalDuelLeave(slot0, slot1)
		local slot2, slot3
		slot2 = slot1.fx
		slot3 = slot1.fx.t or 0
		slot1.stage = "leave"
		slot2.endT = slot3
		slot2.leaveT = slot3 - dimensionalDuel.OUT * (1 - (slot2.goT and math.max(0, math.min(1, (slot3 - slot2.goT) / dimensionalDuel.IN)) or 1))
		slot2.homeT = slot2.leaveT + dimensionalDuel.OUT
	end
	dimensionalDuel.leave = dimensionalDuelLeave
	local function dimensionalDuelBack(slot0, slot1)
		local slot2, slot3, slot6, slot7, slot8, slot9
		slot2 = slot1.fx

		if slot1.stage == "away" or slot1.stage == "leave" then
			for slot6, slot7 in ipairs({
				"a",
				"b",
				"c"
			}) do
				slot8 = slot7 == "a" and slot1.owner or slot7 == "b" and slot1.enemy or slot1.ally
				slot9 = slot1.homes[slot7]

				if slot8 and slot8.alive and slot9 then
					dimensionalDuel.settle(slot8)
					dimensionalDuelMoveTo(slot8, slot9.x, slot9.y)

					slot8.facing = slot9.face
				end
			end

			slot2.trailT = nil
			slot2.trail = {}
			slot2.homeT = slot2.t or 0
			slot2.trailCT = nil
			slot2.trailC = nil
			slot2.trailBT = nil
			slot2.trailB = nil
		end

		slot8 = slot1.owner
		slot9 = slot1.enemy
		slot9._dimensionalPocket = nil
		slot8._dimensionalPocket = nil
		slot1.over = true

		if rawget(slot8, "_dimensionalDuel") == slot1 then
			slot8._dimensionalDuel = nil
		end

		if rawget(slot9, "_dimensionalDuel") == slot1 then
			slot9._dimensionalDuel = nil
		end

		slot3 = slot1.ally

		if slot3 then
			if rawget(slot3, "_dimensionalPocket") == slot1 then
				slot3._dimensionalPocket = nil
			end

			if rawget(slot3, "_dimensionalDuel") == slot1 then
				slot3._dimensionalDuel = nil
			end
		end

		if slot2.openT and not slot2.endT then
			slot2.endT = slot2.t or 0
		end
	end
	dimensionalDuel.back = dimensionalDuelBack
	local dimensionalDuelCompanionFlags = { "isSummon", "isClone", "isShadowMinion", "isFireSpirit", "isFlameSpirit", "isHusk", "isUndyingSoul", "isDecoyDummy", "isGuardianGolem", "isWildBeast", "isWoodenWatchtower", "isItemEffect", "_itemOwner", "isMirror", "isTower" }
	local function dimensionalDuelCompanionOk(slot0, slot1, slot2)
		local slot3, slot6, slot7
		if not slot2 or slot2 == slot1 or slot2.side and slot2.side ~= "ally" or not flashSlashTargetableHelper1(slot2) then
			return false
		end

		for slot6, slot7 in ipairs(dimensionalDuelCompanionFlags) do
			if slot2[slot7] then
				return false
			end
		end

		if slot2._venomMawSwallowed or slot2._succubusCharm or slot2._wastelandPiperCharm or slot2._tricksterCharm or slot2._caveBasiliskPetrified or slot2._oathHelmStone or slot2._hellEnforcerExecutionLock or slot2._spaceWizardExchangeMotion or slot2._marshDriveAir or slot2._spaceKnightLaunch or slot2._cosmicPressure or slot2._starJudgeScaleAirborne or slot2._escapeCloakRetreat or slot2._collisionDrivePassenger then
			return false
		end

		if require("src.game.combat").wooden_watchtower.mounted(slot2) then
			return false
		end

		slot3 = slot2.skill

		if slot2._casting or slot2._forceAnim or slot2._collisionWindup or shadowStep.busy(slot0, slot2) or slot3 and (slot3.flashCast or slot3.burstCast or slot3.state == "casting" or slot3.state == "precast") then
			return false
		end

		return not dimensionalDuel.of(slot2) and not rawget(slot2, "_dimensionalPocket") and not rawget(slot2, "_dimensionalSlit")
	end
	dimensionalDuel.companionOk = dimensionalDuelCompanionOk
	local function dimensionalDuelCompanion(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot12, slot13, slot14, slot15
		if not tonumber(dimensionalDuel.runtime(slot1).allyRange) or slot3 <= 0 then
			return nil
		end

		slot2 = slot2 or slot0._awakeningMetric
		slot5 = require("src.game.combat").stage6_rift
		slot7 = tonumber(slot0.stage or slot0.currentStage or 1) == 6 and (function (slot0)
			-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
			if dimensionalDuel.entityLane(uv1, slot0) == nil then
				slot1 = slot0._stage6WaveLane == "upper" and -1 or slot0._stage6WaveLane == "lower" and 1 or nil
			end

			return slot1
		end)(slot1)
		slot8, slot9 = nil
		slot10 = ipairs
		slot12 = slot0.allies or {}

		for slot13, slot14 in slot10(slot12) do
			if dimensionalDuel.companionOk(slot0, slot1, slot14) and (not slot4 or slot7 ~= nil and slot6(slot14) == slot7) and (slot2 and slot2(slot1, slot14) or ((slot14.x or 0) - (slot1.x or 0))^2 + ((slot14.y or 0) - (slot1.y or 0))^2) <= slot3 * slot3 and (not slot9 or slot15 < slot9) then
				slot9 = slot15
				slot8 = slot14
			end
		end

		return slot8
	end
	dimensionalDuel.companion = dimensionalDuelCompanion
	local function dimensionalDuelStepIn(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot11
		slot2 = slot1.ally
		slot3 = slot1.enemy
		slot4 = slot1.slots and slot1.slots.c

		if not slot2 or not slot4 or not slot2.alive then
			return
		end

		slot5 = require("src.game.unit_abilities")
		slot6 = function ()
			if slot5.prism_spear_basic.limit(slot2) then
				return slot5.prism_spear_basic.touches(slot0, slot2, slot3)
			end

			if slot5.angel_basic.matches(slot2) then
				return slot5.angel_basic.canStart(slot0, slot2, slot3)
			end

			return true
		end

		if slot6() then
			return
		end

		slot7 = slot4.x

		for slot11 = 1, dimensionalDuel.STEP_IN do
			dimensionalDuelMoveTo(slot2, slot7 + slot4.face * slot11, slot4.y)

			if slot6() then
				slot4.x = slot2.x

				return
			end
		end

		dimensionalDuelMoveTo(slot2, slot7, slot4.y)
	end
	dimensionalDuel.stepIn = dimensionalDuelStepIn
	local function dimensionalDuelPart(slot0, slot1)
		local slot2, slot3
		slot2 = slot1.fx
		slot3 = slot1.fx.t or 0

		if slot1.stage == "out" then
			slot2.allyHomeT = slot3 - dimensionalDuel.IN * (1 - math.max(0, math.min(1, (slot3 - (slot2.cutT or 0)) / dimensionalDuel.OUT)))

			dimensionalDuel.unhook(slot0, slot1)
		elseif slot1.stage == "away" then
			slot2.allyLeaveT = slot3 - dimensionalDuel.OUT * (1 - (slot2.goT and math.max(0, math.min(1, (slot3 - slot2.goT) / dimensionalDuel.IN)) or 1))
			slot2.allyHomeT = slot2.allyLeaveT + dimensionalDuel.OUT
			slot1.allyLeaving = true
		end
	end
	dimensionalDuel.part = dimensionalDuelPart
	local function dimensionalDuelUnhook(slot0, slot1)
		local slot2
		slot2 = slot1.ally

		if slot1.stage ~= "out" and slot2.alive and slot1.homes.c then
			dimensionalDuel.settle(slot2)
			dimensionalDuelMoveTo(slot2, slot1.homes.c.x, slot1.homes.c.y)

			slot2.facing = slot1.homes.c.face
			slot1.fx.trailCT = nil
			slot1.fx.trailC = nil
		end

		if rawget(slot2, "_dimensionalPocket") == slot1 then
			slot2._dimensionalPocket = nil
		end

		if rawget(slot2, "_dimensionalDuel") == slot1 then
			slot2._dimensionalDuel = nil
		end

		slot1.allyLeaving = nil
		slot1.ally = nil

		if slot1.slots then
			slot1.slots.c = nil
		end
	end
	dimensionalDuel.unhook = dimensionalDuelUnhook
	local function dimensionalDuelBegin(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8
		if dimensionalDuel.of(slot1) then
			if slot6.owner ~= slot1 or slot6.enemy ~= slot2 or slot6.stage == "leave" then
				return nil
			end

			slot6.dur = slot4
			slot6.t = 0
			slot3.duelDur = slot4

			return slot6
		end

		if dimensionalDuel.of(slot2) then
			return nil
		end

		slot7 = dimensionalDuel.companion(slot0, slot1, slot5)
		slot8 = slot3.t or 0
		slot6 = {
			t = 0,
			stage = "out",
			owner = slot1,
			enemy = slot2,
			ally = slot7,
			dur = slot4,
			fx = slot3,
			homes = {
				a = {
					x = slot1.x or 0,
					y = slot1.y or 0,
					face = (slot1.facing or 1) < 0 and -1 or 1
				},
				b = {
					x = slot2.x or 0,
					y = slot2.y or 0,
					face = (slot2.facing or -1) < 0 and -1 or 1
				},
				c = slot7 and {
					x = slot7.x or 0,
					y = slot7.y or 0,
					face = (slot7.facing or 1) < 0 and -1 or 1
				} or nil
			}
		}
		slot2._dimensionalDuel = slot6
		slot1._dimensionalDuel = slot6
		slot2._dimensionalSlit = slot3
		slot1._dimensionalSlit = slot3

		if slot3.ally and slot3.ally ~= slot7 and rawget(slot3.ally, "_dimensionalSlit") == slot3 then
			slot3.ally._dimensionalSlit = nil
		end

		if slot7 then
			slot7._dimensionalSlit = slot3
			slot7._dimensionalDuel = slot6
		end

		slot3.duelDur = slot4
		slot3.ally = slot7
		slot3.target = slot2
		slot3.duel = slot6
		slot3.homeB = nil
		slot3.homeA = nil
		slot3.homeT = nil
		slot3.leaveT = nil
		slot3.endT = nil
		slot3.openT = nil
		slot3.goT = slot8 + dimensionalDuel.OUT
		slot3.cutT = slot8
		slot3._pocket = nil
		slot3.awayB = nil
		slot3.awayA = nil
		slot3.allyHomeT = nil
		slot3.allyLeaveT = nil
		slot3.awayC = nil
		slot3.homeC = nil
		slot3.c = nil
		slot3.trailCT = nil
		slot3.trailC = nil
		slot3.trailBT = nil
		slot3.trailB = nil

		dimensionalDuel.sever(slot0, slot6)

		return slot6
	end
	dimensionalDuel.begin = dimensionalDuelBegin
	local function dimensionalDuelClose(slot0, slot1)
		if slot1.over then
			return
		end

		if slot1.stage == "away" then
			dimensionalDuel.leave(slot0, slot1)
		elseif slot1.stage == "out" then
			slot1.fx.homeT = (slot1.fx.t or 0) - dimensionalDuel.IN * (1 - math.max(0, math.min(1, ((slot1.fx.t or 0) - (slot1.fx.cutT or 0)) / dimensionalDuel.OUT)))

			dimensionalDuel.back(slot0, slot1)
		end
	end
	dimensionalDuel.close = dimensionalDuelClose
	local function dimensionalDuelOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot19, slot20
		slot7 = slot1.skill
		slot8 = slot7 and slot7.duelCast

		if not slot8 then
			return
		end

		slot9 = dimensionalDuel.anim(slot1)

		if not dimensionalDuel.canAct(slot1) or not slot1.anim or slot1.anim.name ~= slot9 then
			dimensionalDuel.finish(slot1)

			return
		end

		slot11 = tonumber(slot7.releaseFrame) or tonumber(dimensionalDuel.runtime(slot1).releaseFrame) or 6

		if not slot8.struck and slot11 <= (slot1.anim.frame or 1) then
			slot1.anim.t = 0
			slot1.anim.frame = slot11
			slot8.struck = true

			if slot8.charge and not slot8.charge.releaseT then
				slot8.charge.releaseT = slot8.charge.t or 0
			end

			if not dimensionalDuel.targetable(slot0, slot1, slot8.target, slot4) then
				slot12 = dimensionalDuel.pick(slot0, slot1, slot4, slot5)
			end

			if not slot12 then
				return
			end

			slot13 = require("src.game.projectiles").spellblade_vortex
			slot14, slot15 = slot13.targetPoint(slot0, slot12)
			slot16 = slot13.targetCover(slot0, slot12)
			slot0.vfx = slot0.vfx or {}
			slot0.vfx[#slot0.vfx + 1] = {
				kind = "dimensional_duel",
				t = 0,
				part = "slash",
				dur = math.huge,
				owner = slot1,
				target = slot12,
				style = slot10.style,
				pixel = math.max(1, math.floor(slot13.drawSize(slot0) / 32 + 0.5)),
				face = (slot12.x or 0) >= (slot1.x or 0) and 1 or -1,
				hit = {
					x = slot14,
					y = slot15,
					half = slot16 and slot16.half or 20
				},
				life = tonumber(slot10.slashLife)
			}

			if slot6 then
				slot6(slot12, (slot3 or 0) * (tonumber(slot10.dmgMul) or 2), slot1, nil, {
					basicAttack = false,
					dimensionalDuel = true,
					battleSkillDamage = true
				})
			end

			slot19 = tonumber(slot10.duration) or 2.5
			slot1._aspdBuffDur = slot19
			slot1._aspdBuffT = slot19
			slot1._aspdBuff = tonumber(slot10.aspdBonus) or 0.5

			require("src.game.awakening").temporalSupport(slot0, slot1, nil, slot19)

			slot20.hasteEnd = (dimensionalDuel.entry(slot0, slot1).t or 0) + slot19
			slot20.hit = slot20.hit or {
				x = slot14,
				y = slot15,
				half = slot16 and slot16.half or 20
			}

			if flashSlashTargetableHelper1(slot12) and not dimensionalDuel.isBoss(slot12) and not slot12.isCrystalGuardWall and not dimensionalDuel.last(slot0, slot12) and dimensionalDuel.begin(slot0, slot1, slot12, slot20, slot19, slot5) then
				slot20.hit = {
					x = slot14,
					y = slot15,
					half = slot16 and slot16.half or 20
				}

				require("src.game.awakening").temporalSupport(slot0, slot1, dimensionalDuel.of(slot1) and dimensionalDuel.of(slot1).ally, slot19)
			end

			return
		end

		slot12 = slot2 and slot2.animations and slot2.animations[slot9]

		if (slot1.anim.frame or 1) > (slot12 and slot12.frames or 9) then
			dimensionalDuel.finish(slot1)
		end
	end
	dimensionalDuel.onAnimation = dimensionalDuelOnAnimation
	local function dimensionalDuelTrackCharge(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6
		slot2 = slot1.t or 0
		slot3 = math.max(0, slot2 - (slot1.lastT or slot2))
		slot1.lastT = slot2

		if not flashSlashTargetableHelper1(slot1.owner) then
			slot1.finished = true

			return
		end

		if slot1.releaseT and (slot0.timeStopT or 0) > 0 and not dimensionalDuelTrackHelper1(slot4) then
			slot1.releaseT = slot1.releaseT + slot3
		end

		slot5 = slot4.skill and slot4.skill.duelCast

		if not slot1.releaseT and (not slot5 or slot5.charge ~= slot1) then
			slot1.releaseT = slot2
		end

		slot6 = dimensionalDuel.pose(slot0, slot4, false)
		slot1.a = {
			x = slot6.footX,
			y = slot6.footY,
			pose = slot6.quad and slot6 or nil
		}

		if slot1.releaseT and dimensionalDuel.CHARGE <= slot2 - slot1.releaseT then
			slot1.finished = true
		end
	end
	dimensionalDuel.trackCharge = dimensionalDuelTrackCharge
	local function dimensionalDuelTrack(slot0, slot1)
		local slot2, slot3, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12
		slot2 = slot1.t or 0

		if slot1.part == "slash" then
			if (slot1.life or dimensionalDuel.SLASH) < slot2 then
				slot1.finished = true
			end

			return
		end

		if slot1.part == "charge" then
			dimensionalDuel.trackCharge(slot0, slot1)

			return
		end

		slot3 = math.max(0, slot2 - (slot1.lastT or slot2))
		slot1.lastT = slot2

		if (slot0.timeStopT or 0) > 0 and (not slot1.owner or not dimensionalDuelTrackHelper1(slot1.owner)) then
			for slot8, slot9 in ipairs({
				"hasteEnd",
				"goT",
				"homeT",
				"leaveT",
				"endT",
				"openT",
				"cutT",
				"allyLeaveT",
				"allyHomeT"
			}) do
				if slot1[slot9] then
					slot1[slot9] = slot1[slot9] + slot3
				end
			end

			slot3 = 0
		end

		if slot1.duel and not slot5.over then
			slot5.t = slot5.t + slot3
			slot6 = slot5.enemy

			if slot5.ally and not slot5.allyLeaving and (not flashSlashTargetableHelper1(slot7) or slot7._succubusCharm or slot7._wastelandPiperCharm) then
				dimensionalDuel.part(slot0, slot5)
			end

			if slot5.ally and slot5.allyLeaving and slot2 >= (slot1.allyHomeT or 0) then
				dimensionalDuel.unhook(slot0, slot5)
			end

			slot8 = not flashSlashTargetableHelper1(slot5.owner) or not flashSlashTargetableHelper1(slot6) or slot6._tricksterCharm or slot6._succubusCharm or dimensionalDuel.isBoss(slot6) or dimensionalDuel.last(slot0, slot6)

			if slot5.stage == "out" then
				if slot8 then
					dimensionalDuel.close(slot0, slot5)
				elseif slot2 >= (slot1.goT or 0) then
					dimensionalDuel.go(slot0, slot5)
				end
			elseif slot5.stage == "away" and (slot8 or slot5.t >= slot5.dur - dimensionalDuel.OUT) then
				dimensionalDuel.leave(slot0, slot5)
			end

			if not slot5.over and slot5.stage == "leave" and slot2 >= (slot1.homeT or 0) then
				dimensionalDuel.back(slot0, slot5)
			end

			if not slot5.over then
				dimensionalDuel.hold(slot0, slot5)
			end
		end

		if slot1.homeT and slot2 > slot1.homeT + dimensionalDuel.IN then
			slot9 = slot1.target

			for slot9, slot10 in ipairs({
				slot1.owner,
				slot9
			}) do
				if slot10 and rawget(slot10, "_dimensionalSlit") == slot1 then
					slot10._dimensionalSlit = nil
				end
			end
		end

		if slot1.ally and rawget(slot6, "_dimensionalSlit") == slot1 and (slot1.allyHomeT and slot2 > slot1.allyHomeT + dimensionalDuel.IN or slot1.homeT and slot2 > slot1.homeT + dimensionalDuel.IN) then
			slot6._dimensionalSlit = nil
		end

		if not flashSlashTargetableHelper1(slot1.owner) then
			slot1.hasteEnd = math.min(slot1.hasteEnd or slot2, slot2)
		end

		dimensionalDuel.place(slot0, slot1)

		if not (slot5 and not slot5.over) and dimensionalDuel.LINGER < slot2 - math.max(slot1.hasteEnd or 0, slot1.endT or 0, (slot1.homeT or 0) + dimensionalDuel.IN) then
			slot1.finished = true
			slot11 = slot1.target

			for slot11, slot12 in ipairs({
				slot1.owner,
				slot11
			}) do
				if slot12 and rawget(slot12, "_dimensionalSlit") == slot1 then
					slot12._dimensionalSlit = nil
				end
			end

			if slot6 and rawget(slot6, "_dimensionalSlit") == slot1 then
				slot6._dimensionalSlit = nil
			end
		end
	end
	dimensionalDuel.track = dimensionalDuelTrack
	local function dimensionalDuelEndBattle(slot0)
		local slot1, slot3, slot4, slot5, slot6
		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "dimensional_duel" and slot5.duel and not slot6.over then
				slot6.stage = slot6.stage == "out" and "out" or "leave"

				dimensionalDuel.back(slot0, slot6)
			end
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if dimensionalDuel.matches(slot5) and slot5.skill.duelCast then
				dimensionalDuel.finish(slot5)
			end

			slot5._dimensionalSlit = nil
			slot5._dimensionalPocket = nil
			slot5._dimensionalDuel = nil
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.enemies or {}

		for slot4, slot5 in slot1(slot3) do
			slot5._dimensionalSlit = nil
			slot5._dimensionalPocket = nil
			slot5._dimensionalDuel = nil
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "dimensional_duel" then
				slot5.finished = true
			end
		end
	end
	dimensionalDuel.endBattle = dimensionalDuelEndBattle
end

do -- flashSlash
	flashSlash = { GAP = 4, VANISH = 6, LINGER = 0.5, MARGIN = 14 }
	flashSlash.canAct = chainSpear.canAct
	local function flameCallApplyBurnHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function flashSlashOnAnimationHelper1(slot0)
		return require("src.game.combat").battle_speed.x1Now(slot0)
	end
	local function flashSlashOnAnimationHelper2(slot0, slot1, slot2)
		local slot3
		slot3 = flashSlashOnAnimationHelper1(slot0)
		slot1.flashX1 = slot3
		slot2.gap = slot3 - (slot1.flashX1 or -9)

		return slot3
	end
	local function flashSlashRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	flashSlash.runtime = flashSlashRuntime
	local function flashSlashMatches(slot0)
		return slot0 ~= nil and slot0.skill ~= nil and slot0.skill.kind == "FlashSlash"
	end
	flashSlash.matches = flashSlashMatches
	local function flashSlashCharges(slot0)
		return math.max(1, math.floor(tonumber(flashSlash.runtime(slot0).charges) or 7))
	end
	flashSlash.charges = flashSlashCharges
	local function flashSlashMaxTargets(slot0)
		return math.max(1, math.floor(tonumber(flashSlash.runtime(slot0).maxTargets) or 1))
	end
	flashSlash.maxTargets = flashSlashMaxTargets
	local function flashSlashOnBasic(slot0)
		local slot1
		if not flashSlash.matches(slot0) or slot0.skill.flashCast then
			return
		end

		slot1.flashCharge = math.min(flashSlash.charges(slot0), (slot0.skill.flashCharge or 0) + 1)
	end
	flashSlash.onBasic = flashSlashOnBasic
	local function flashSlashBarFill(slot0)
		local slot1
		slot1 = slot0 and slot0.skill

		if not slot1 or slot1.flashCast then
			return 0
		end

		return (slot1.flashCharge or 0) / flashSlash.charges(slot0)
	end
	flashSlash.barFill = flashSlashBarFill
	local function flashSlashTargetable(slot0, slot1, slot2, slot3)
		local slot4
		if not flameCallApplyBurnHelper1(slot2) or slot3 and not slot3(slot2, slot1, slot0) then
			return false
		end

		if _G.__slotStage6RiftTargetAllowed and not _G.__slotStage6RiftTargetAllowed(slot0, slot1, slot2) then
			return false
		end

		slot4 = slot0.area

		return slot2._enteredBattlefield == true or not slot4 or not slot4.w or (slot2.x or 0) <= slot4.x + slot4.w - flashSlash.MARGIN and (slot2.x or 0) >= slot4.x + flashSlash.MARGIN
	end
	flashSlash.targetable = flashSlashTargetable
	local function flashSlashFarthest(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot8, slot9, slot10, slot11
		slot4, slot5 = nil
		slot6 = ipairs
		slot8 = slot0.enemies or {}

		for slot9, slot10 in slot6(slot8) do
			if flashSlash.targetable(slot0, slot1, slot10, slot2) then
				slot11 = slot3 and slot3(slot1, slot10) or ((slot10.x or 0) - (slot1.x or 0))^2 + ((slot10.y or 0) - (slot1.y or 0))^2

				if not slot5 or slot11 > slot5 + 1e-09 then
					slot5 = slot11
					slot4 = slot10
				end
			end
		end

		return slot4
	end
	flashSlash.farthest = flashSlashFarthest
	local function flashSlashNextTarget(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot10, slot11, slot12, slot13
		slot4 = slot0.ui and slot0.ui.battle
		slot5 = math.max(0.1, math.min(1, tonumber(slot4 and slot4.rangeEllipseYScale) or 0.5))
		slot6, slot7 = nil
		slot8 = ipairs
		slot10 = slot0.enemies or {}

		for slot11, slot12 in slot8(slot10) do
			if not slot2.struck[slot12] and flashSlash.targetable(slot0, slot1, slot12, slot3) then
				slot13 = ((slot12.x or 0) - slot2.homeX)^2 + (((slot12.y or 0) - slot2.homeY) / slot5)^2

				if not slot7 or slot13 > slot7 + 1e-09 then
					slot7 = slot13
					slot6 = slot12
				end
			end
		end

		return slot6
	end
	flashSlash.nextTarget = flashSlashNextTarget
	local function flashSlashBehindHelper1(slot0)
		return slot0._bodyColX and slot0._bodyColW and slot0._bodyColX + slot0._bodyColW * 0.5 or slot0.x or 0, slot0._bodyColW or 24
	end
	local function flashSlashBehind(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot9, slot10, slot11, slot12, slot13, slot14, slot15
		slot4, slot5 = flashSlashBehindHelper1(slot1)
		slot6, slot7 = flashSlashBehindHelper1(slot2)
		slot9 = (slot7 + slot5) * 0.5 + flashSlash.GAP
		slot9 = ((slot3 or slot4) <= slot6 and 1 or -1) * slot9
		slot9 = slot6 + slot9
		slot10 = (slot1.x or 0) + slot9 - slot4
		slot11 = slot2.y or slot1.y or 0
		slot12 = slot0.area

		if slot12 and slot12.w then
			slot13 = (slot1.x or 0) - slot4
			slot10 = math.max(slot12.x + flashSlash.MARGIN + slot5 * 0.5 + slot13, math.min(slot12.x + slot12.w - flashSlash.MARGIN - slot5 * 0.5 + slot13, slot10))
		end

		slot14, slot15 = require("src.game.combat").stage6_rift.clampDestinationToLane(slot0, slot1, slot10, slot11)

		return slot10, slot15 or slot11, slot10 <= (slot2.x or 0) and 1 or -1
	end
	flashSlash.behind = flashSlashBehind
	local function flashSlashOnAnimationHelper3(slot0, slot1, slot2)
		local slot6, slot7
		slot0.y = (slot0.y or 0) + slot2
		slot0.x = (slot0.x or 0) + slot1

		for slot6, slot7 in ipairs({
			"colX",
			"_bodyColX"
		}) do
			if slot0[slot7] then
				slot0[slot7] = slot0[slot7] + slot1
			end
		end

		for slot6, slot7 in ipairs({
			"colY",
			"_bodyColY"
		}) do
			if slot0[slot7] then
				slot0[slot7] = slot0[slot7] + slot2
			end
		end

		slot0._posLerp = nil
	end
	local function flashSlashSpot(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6
		slot3 = shadowStep.pose(slot0, slot1)
		slot4 = {
			x = slot3.footX,
			y = slot3.footY,
			face = (slot1.facing or 1) < 0 and -1 or 1
		}

		if slot3.asset and (slot5.bodyBounds or slot5.bounds and slot5.bounds.idle and slot5.bounds.idle[1]) and slot3.x0 then
			slot4.cx = slot3.x0 + (slot6.x + slot6.w * 0.5) * (slot3.dx or 2)
			slot4.cy = slot3.y0 + (slot6.y + slot6.h * 0.5) * (slot3.dy or 2)
		else
			slot4.cy = slot4.y - 22
			slot4.cx = slot4.x
		end

		if slot2 then
			slot2.cy = slot4.cy
			slot2.cx = slot4.cx
			slot2.pose = slot3
		end

		return slot4
	end
	flashSlash.spot = flashSlashSpot
	local function flashSlashFinish(slot0)
		local slot1, slot2
		slot1 = slot0.skill
		slot2 = slot1 and slot1.flashCast
		if slot0.skill and slot1.flashCast and slot2.fx and slot2.fx.phase ~= "done" then
			slot2.fx.at.done = slot2.fx.t or 0
			slot2.fx.phase = "done"
		end

		if slot1 then
			slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
			slot1.flashCast = nil
			slot1.active = false
			slot1.state = nil
		end

		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	flashSlash.finish = flashSlashFinish
	local function flashSlashOnAnimationHelper4(slot0, slot1, slot2)
		slot0.anim.reverse = nil
		slot0.anim.t = 0
		slot0.anim.frame = slot2 or 1
		slot0.anim.name = slot1
		slot0.anim._desynced = true
		slot0._forceAnim = slot1
	end
	local function flashSlashOnAnimationHelper5(slot0, slot1)
		local slot2
		slot0.phase = slot1

		if slot0.fx then
			slot2.phase = slot1
			slot2.at[slot1] = slot2.t or 0

			if slot1 == "hop" or slot1 == "back" then
				slot2.slashPose = slot2.pose
				slot2.legs[#slot2.legs + 1] = {
					from = slot2.legs[#slot2.legs] and slot2.legs[#slot2.legs].to,
					pose = slot2.pose,
					vanishT = slot2.t or 0
				}
			end
		end
	end
	local function flashSlashTeleportAnim(slot0)
		return flashSlash.runtime(slot0).teleportAnim or "attack3"
	end
	flashSlash.teleportAnim = flashSlashTeleportAnim
	local function flashSlashSlashAnim(slot0)
		return flashSlash.runtime(slot0).activeAnim or "attack2"
	end
	flashSlash.slashAnim = flashSlashSlashAnim
	local function flashSlashAnimOf(slot0, slot1)
		return slot1.phase == "slash" and flashSlash.slashAnim(slot0) or flashSlash.teleportAnim(slot0)
	end
	flashSlash.animOf = flashSlashAnimOf
	local function flashSlashUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot10
		slot5 = slot1.skill

		if not flashSlash.canAct(slot1) then
			if slot5.flashCast then
				flashSlash.finish(slot1)
			end

			return
		end

		if slot5.flashCast then
			if not slot1.anim or slot1.anim.name ~= flashSlash.animOf(slot1, slot6) then
				flashSlash.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot1.anim.name
			slot1.facing = slot6.face

			return
		end

		if (slot5.flashCharge or 0) < flashSlash.charges(slot1) or slot1._pendingWarriorHit or not slot1.anim or dimensionalDuel.of(slot1) then
			return
		end

		if not flashSlash.farthest(slot0, slot1, slot3, slot4) then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.flashCharge = 0
		slot5.active = true
		slot5.state = "active"
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingWarriorHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)

		flashSlashOnAnimationHelper4(slot1, flashSlash.teleportAnim(slot1), 1)

		slot8 = (slot1.facing or 1) < 0 and -1 or 1
		slot6 = {
			count = 0,
			phase = "out",
			target = slot7,
			homeX = slot1.x,
			homeY = slot1.y,
			homeBodyX = flashSlashBehindHelper1(slot1),
			homeFace = slot8,
			face = slot8,
			struck = {}
		}
		slot5.flashCast = slot6
		slot6.awakeningMissing = require("src.game.awakening").missingSlashes(slot0, slot1, slot3)
		slot10 = {
			t = 0,
			phase = "out",
			kind = "flash_slash",
			dur = math.huge,
			at = {
				out = 0
			},
			owner = slot1,
			target = slot7,
			style = flashSlash.runtime(slot1).style,
			legs = {},
			strikes = {},
			pixel = math.max(1, math.floor(require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32 + 0.5)),
			x1 = flashSlashOnAnimationHelper1(slot0),
			home = flashSlashSpot(slot0, slot1, slot10)
		}
		slot10.homePose = slot10.pose
		slot10.legs[1] = {
			vanishT = 0,
			from = slot10.home,
			pose = slot10.pose
		}
		slot10.face = slot8
		slot10.animName = slot1.anim.name
		slot10.animFrame = 1
		slot6.fx = slot10
		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot10
	end
	flashSlash.updateCast = flashSlashUpdateCast
	local function flashSlashFrameDuration(slot0, slot1, slot2)
		local slot3
		slot3 = slot0.skill

		if not slot3 or not slot3.flashCast then
			return slot1, slot2
		end

		return tonumber(slot3.animationSpeed) or tonumber(flashSlash.runtime(slot0).animationSpeed) or 0.08, 1
	end
	flashSlash.frameDuration = flashSlashFrameDuration
	local function flashSlashOnAnimationHelper6(slot0, slot1, slot2)
		local slot3, slot4, slot5
		if not slot2.fx then
			return
		end

		slot4 = flashSlashSpot(slot0, slot1, slot3)

		if slot3.legs[#slot3.legs] then
			slot5.appearT = slot3.t or 0
			slot5.to = slot4
			slot5.appearX1 = flashSlashOnAnimationHelper2(slot0, slot3, slot5)
		end

		if slot2.phase == "in" then
			if slot2.count == 0 then
				slot3.dest = slot4
			end
		else
			slot3.back = slot4
		end
	end
	local function flashSlashOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18, slot19, slot20, slot21
		slot7 = slot1.skill
		slot8 = slot7 and slot7.flashCast

		if not slot8 then
			return
		end

		if not flashSlash.canAct(slot1) or not slot1.anim or slot1.anim.name ~= flashSlash.animOf(slot1, slot8) then
			flashSlash.finish(slot1)

			return
		end

		slot9 = slot1.anim.frame or 1
		slot10 = slot8.fx

		if slot8.phase == "out" or slot8.phase == "hop" or slot8.phase == "back" then
			if slot9 <= flashSlash.VANISH then
				return
			end

			slot11 = nil

			if slot8.phase ~= "back" then
				slot11 = slot8.target

				if slot8.count > 0 or not flashSlash.targetable(slot0, slot1, slot11, slot4) then
					slot11 = slot8.count == 0 and flashSlash.farthest(slot0, slot1, slot4, slot5) or flashSlash.nextTarget(slot0, slot1, slot8, slot4)
				end
			end

			if not slot11 then
				flashSlashOnAnimationHelper3(slot1, slot8.homeX - slot1.x, slot8.homeY - slot1.y)

				slot8.face = slot8.homeFace

				flashSlashOnAnimationHelper5(slot8, "home")
			else
				slot8.target = slot11
				slot12, slot13, slot8.face = flashSlash.behind(slot0, slot1, slot11, slot8.homeBodyX)

				flashSlashOnAnimationHelper3(slot1, slot12 - slot1.x, slot13 - slot1.y)
				flashSlashOnAnimationHelper5(slot8, "in")

				if slot10 then
					slot10.target = slot11
				end
			end

			slot1.facing = slot8.face
			slot1.anim.t = 0
			slot1.anim.frame = flashSlash.VANISH + 1

			flashSlashOnAnimationHelper6(slot0, slot1, slot8)

			return
		end

		slot11 = slot2 and slot2.animations and slot2.animations[slot1.anim.name] and slot2.animations[slot1.anim.name].frames or 10

		if slot8.phase == "in" then
			if slot11 < slot9 then
				flashSlashOnAnimationHelper5(slot8, "slash")
				flashSlashOnAnimationHelper4(slot1, flashSlash.slashAnim(slot1), 1)

				slot8.hit = false

				if slot10 then
					slot10.strikes[#slot10.strikes + 1] = {
						target = slot8.target,
						k = slot8.count + 1,
						gatherT = slot10.t or 0,
						face = slot8.face
					}
				end
			end

			return
		end

		if slot8.phase == "slash" then
			slot13 = tonumber(slot7.releaseFrame) or tonumber(flashSlash.runtime(slot1).releaseFrame) or 6

			if not slot8.hit and slot13 <= slot9 then
				slot1.anim.t = 0
				slot1.anim.frame = slot13
				slot8.hit = true
				slot8.count = slot8.count + 1
				slot8.struck[slot8.target] = true
				slot15 = slot10 and slot10.strikes[#slot10.strikes]

				if slot10 then
					slot10.at.hit = slot10.t or 0
				end

				if slot15 then
					slot15.hitT = slot10.t or 0
					slot15.hitX1 = flashSlashOnAnimationHelper2(slot0, slot10, slot15)
				end

				if flashSlash.targetable(slot0, slot1, slot14, slot4) then
					slot16 = require("src.game.projectiles").spellblade_vortex
					slot17, slot18 = slot16.targetPoint(slot0, slot14)
					slot20 = {
						x = slot17,
						y = slot18,
						half = slot16.targetCover(slot0, slot14) and slot19.half or 16,
						target = slot14
					}

					if slot15 then
						slot15.hit = slot20
					end

					if slot10 and slot8.count == 1 then
						slot10.hit = slot20
					end

					slot21 = slot8.count == 1 and (tonumber(slot12.dmgMul) or 1.5) or tonumber(slot12.extraDmgMul) or tonumber(slot12.dmgMul) or 1.5

					if slot6 then
						slot6(slot14, (slot3 or 0) * (slot21 + (slot8.count == 1 and slot8.awakeningMissing or 0)), slot1, nil, {
							basicAttack = false,
							battleSkillDamage = true,
							flashSlash = true
						})
					end
				end

				return
			end

			if slot11 < slot9 then
				flashSlashOnAnimationHelper5(slot8, slot8.count < flashSlash.maxTargets(slot1) and flashSlash.nextTarget(slot0, slot1, slot8, slot4) and "hop" or "back")
				flashSlashOnAnimationHelper4(slot1, flashSlash.teleportAnim(slot1), 1)
			end

			return
		end

		if slot8.phase == "home" and slot11 < slot9 then
			if slot10 then
				slot10.at.doneX1 = flashSlashOnAnimationHelper1(slot0)
				slot10.at.done = slot10.t or 0
				slot10.phase = "done"
			end

			flashSlash.finish(slot1)

			slot1.anim.t = 0
			slot1.anim.frame = 1
			slot1.anim.name = "idle"
		end
	end
	flashSlash.onAnimation = flashSlashOnAnimation
	local function flashSlashTrack(slot0, slot1)
		local slot2
		slot2 = slot1.owner
		slot1.x1 = flashSlashOnAnimationHelper1(slot0)

		if slot1.phase ~= "done" and flameCallApplyBurnHelper1(slot2) then
			flashSlashSpot(slot0, slot2, slot1)

			slot1.face = (slot2.facing or 1) < 0 and -1 or 1
			slot1.animName = slot2.anim and slot2.anim.name
			slot1.animFrame = slot2.anim and slot2.anim.frame or 1
		elseif slot1.phase ~= "done" then
			slot1.at.done = slot1.t or 0
			slot1.phase = "done"
		end

		if slot1.phase == "done" then
			slot1.at.doneX1 = slot1.at.doneX1 or slot1.x1

			if flashSlash.LINGER <= (slot1.t or 0) - (slot1.at.done or 0) and flashSlash.LINGER <= slot1.x1 - slot1.at.doneX1 then
				slot1.finished = true
			end
		end
	end
	flashSlash.track = flashSlashTrack
	local function flashSlashEndBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if flashSlash.matches(slot5) then
				if slot5.skill.flashCast then
					flashSlash.finish(slot5)
				end

				slot5.skill.flashCharge = 0
			end
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "flash_slash" then
				slot5.finished = true
			end
		end
	end
	flashSlash.endBattle = flashSlashEndBattle
end

do -- guardianSwordfall
	guardianSwordfall = { BREAK = 0.7, OFF = 26, FAR = 76, NEAR = 14, INSET = 4, FALL = 0.34, APPEAR = 0.14, SKY_MARGIN = 12, FALL_H = 150, FADE = 0.45, LINGER = 0.6, STAGGER = 0.1 }
	guardianSwordfall.canAct = chainSpear.canAct
	local function dimensionalDuelCompanionOkHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function guardianSwordfallReleaseHelper1()
		return require("src.game.projectiles").guardian_sword
	end
	local function guardianSwordfallRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	guardianSwordfall.runtime = guardianSwordfallRuntime
	local function guardianSwordfallAnim(slot0)
		return slot0.skill and slot0.skill.activeAnim or guardianSwordfall.runtime(slot0).activeAnim or "attack2"
	end
	guardianSwordfall.anim = guardianSwordfallAnim
	local function guardianSwordfallLandAt()
		return guardianSwordfall.APPEAR + guardianSwordfall.FALL
	end
	guardianSwordfall.landAt = guardianSwordfallLandAt
	local function guardianSwordfallGuard(slot0, slot1)
		local slot2, slot4, slot5, slot6
		slot2 = ipairs
		slot4 = slot0 and slot0._guardianSwords or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6.ally == slot1 and slot6.state == "guard" and not slot6.finished then
				return slot6
			end
		end
	end
	guardianSwordfall.guard = guardianSwordfallGuard
	local function guardianSwordfallWards(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot16, slot17, slot18, slot19
		slot4 = guardianSwordfall.runtime(slot1)
		slot5 = tonumber(slot4.threat) or 90
		slot6 = {}
		slot7 = ipairs
		slot9 = slot0.allies or {}

		for slot10, slot11 in slot7(slot9) do
			if dimensionalDuelCompanionOkHelper1(slot11) and not slot11.isDecoyDummy and not slot11._venomMawSwallowed and not dimensionalDuel.separated(slot0, slot1, slot11) then
				slot12, slot13 = nil
				slot14 = ipairs
				slot16 = slot0.enemies or {}

				for slot17, slot18 in slot14(slot16) do
					if flashSlash.targetable(slot0, slot11, slot18, slot2) then
						slot19 = slot3 and slot3(slot11, slot18) or ((slot18.x or 0) - (slot11.x or 0))^2 + ((slot18.y or 0) - (slot11.y or 0))^2
					end

					if slot19 and slot19 <= slot5 * slot5 and (not slot13 or slot19 < slot13) then
						slot13 = slot19
						slot12 = slot18
					end
				end

				if slot12 then
					slot6[#slot6 + 1] = {
						ally = slot11,
						enemy = slot12,
						d = slot13,
						index = slot10,
						guarded = guardianSwordfall.guard(slot0, slot11) ~= nil
					}
				end
			end
		end

		table.sort(slot6, function (slot0, slot1)
			if slot0.guarded ~= slot1.guarded then
				return not slot0.guarded
			end

			if slot0.d ~= slot1.d then
				return slot0.d < slot1.d
			end

			return slot0.index < slot1.index
		end)

		slot7 = {}
		slot8 = 1
		slot9 = math.min
		slot11 = math.max(1, math.floor(tonumber(slot4.maxTargets) or 2))

		for slot11 = slot8, slot9(slot11, #slot6) do
			slot7[slot11] = slot6[slot11]
		end

		return slot7
	end
	guardianSwordfall.wards = guardianSwordfallWards
	local function guardianSwordfallSpot(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7
		slot4, slot5 = nil

		if slot0.entityGroundPoint then
			slot4, slot5 = slot0.entityGroundPoint(slot0, slot1)
		end

		slot5 = slot5 or (slot1.y or 0) + 32
		slot4 = slot4 or slot1.x or 0
		slot6 = (slot1.facing or 1) < 0 and -1 or 1

		if not slot2 then
			return slot4 + slot6 * guardianSwordfall.OFF, slot5, slot6
		end

		if slot4 < (slot2.x or 0) then
			slot6 = 1
		elseif slot4 > (slot2.x or 0) then
			slot6 = -1
		end

		slot7 = (guardianSwordfallReleaseHelper1().nearEdge(slot0, slot2, slot6) - slot4) * slot6 + guardianSwordfall.INSET * (slot3 or 2)

		if guardianSwordfall.FAR < slot7 then
			slot7 = guardianSwordfall.OFF
		elseif slot7 < guardianSwordfall.NEAR then
			slot7 = guardianSwordfall.NEAR
		end

		return slot4 + slot6 * slot7, slot5, slot6
	end
	guardianSwordfall.spot = guardianSwordfallSpot
	local function guardianSwordfallPlace(slot0, slot1, slot2)
		local slot3
		slot3 = shadowStep.pose(slot0, slot1)
		slot2.face = (slot1.facing or 1) < 0 and -1 or 1
		slot2.footY = slot3.footY
		slot2.x = slot3.footX
		slot2.pose = slot3
	end
	guardianSwordfall.place = guardianSwordfallPlace
	local function salvationArrowArrowPointHelper1(slot0)
		return math.max(1, math.floor(require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32 + 0.5))
	end
	local function guardianSwordfallCharge(slot0, slot1)
		local slot2
		slot2 = {
			t = 0,
			kind = "guardian_swordfall",
			state = "charge",
			dur = math.huge,
			owner = slot1,
			style = guardianSwordfall.runtime(slot1).style,
			pixel = salvationArrowArrowPointHelper1(slot0),
			swords = {}
		}

		guardianSwordfall.place(slot0, slot1, slot2)

		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot2

		return slot2
	end
	guardianSwordfall.charge = guardianSwordfallCharge
	local function guardianSwordfallFinish(slot0)
		local slot1, slot2
		slot1 = slot0.skill
		slot2 = slot1 and slot1.swordCast
		if slot0.skill and slot1.swordCast and slot2.fx and slot2.fx.state == "charge" then
			slot2.fx.finished = true
		end

		if slot1 then
			slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
			slot1.swordCast = nil
			slot1.active = false
			slot1.state = nil
		end

		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	guardianSwordfall.finish = guardianSwordfallFinish
	local function guardianSwordfallUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6
		slot5 = slot1.skill

		if not guardianSwordfall.canAct(slot1) then
			if slot5.swordCast then
				guardianSwordfall.finish(slot1)
			end

			return
		end

		slot6 = guardianSwordfall.anim(slot1)

		if slot5.swordCast then
			if not slot1.anim or slot1.anim.name ~= slot6 then
				guardianSwordfall.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot6

			return
		end

		slot5.cdT = math.min(slot5.cd or 7, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 7) then
			return
		end

		slot5.ready = true

		if not slot1.anim or not guardianSwordfall.wards(slot0, slot1, slot3, slot4)[1] then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.swordCast = {
			released = false
		}
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingWarriorHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot6
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot6
		slot1.anim._desynced = true
		slot5.swordCast.fx = guardianSwordfall.charge(slot0, slot1)
	end
	guardianSwordfall.updateCast = guardianSwordfallUpdateCast
	local function guardianSwordfallFrameDuration(slot0, slot1, slot2)
		local slot3
		slot3 = slot0.skill

		if not slot3 or not slot3.swordCast or not slot0.anim or slot0.anim.name ~= guardianSwordfall.anim(slot0) then
			return slot1, slot2
		end

		return tonumber(slot3.animationSpeed) or tonumber(guardianSwordfall.runtime(slot0).animationSpeed) or 0.08, 1
	end
	guardianSwordfall.frameDuration = guardianSwordfallFrameDuration
	local function guardianSwordfallRelease(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot13, slot14, slot15, slot16, slot17, slot18, slot19, slot20
		slot6 = guardianSwordfall.runtime(slot1)
		slot7 = slot5.fx

		if not slot7 or not not slot7.finished then
			slot7 = guardianSwordfall.charge(slot0, slot1)
			slot5.fx = slot7
		end

		guardianSwordfall.place(slot0, slot1, slot7)

		slot7.releaseT = slot7.t or 0
		slot7.state = "release"
		slot7.skyY = slot0.area and slot0.area.y and slot0.area.y + 2 or nil

		slot8 = guardianSwordfall.wards(slot0, slot1, slot3, slot4)

		if not slot8[1] then
			slot8[1] = {
				ally = slot1
			}
		end

		slot9 = {
			fall = {},
			broke = {}
		}

		for slot13, slot14 in ipairs(slot8) do
			slot15, slot16, slot17 = guardianSwordfall.spot(slot0, slot14.ally, slot14.enemy, slot7.pixel)
			slot18 = {
				kind = "guardian_sword",
				state = "fall",
				t = -(slot13 - 1) * (tonumber(slot6.stagger) or guardianSwordfall.STAGGER),
				dur = math.huge,
				k = slot13,
				owner = slot1,
				ally = slot14.ally,
				group = slot9,
				style = slot7.style,
				pixel = slot7.pixel,
				sheet = slot6.sheet,
				x = slot15,
				footY = slot16,
				side = slot17,
				hits = {},
				breakHits = {},
				atk = slot2 or 0,
				dmgMul = tonumber(slot6.dmgMul) or 0.6,
				breakDmgMul = tonumber(slot6.breakDmgMul) or 0.4,
				maxHits = math.max(1, math.floor(tonumber(slot6.maxHits) or 2)),
				span = tonumber(slot6.duration) or 5,
				skyY = slot7.skyY
			}
			slot19, slot20 = guardianSwordfallReleaseHelper1().frame(slot18, slot15, slot16, 0)
			slot18.sky = slot7.skyY and math.max(24, math.min(guardianSwordfall.FALL_H, slot20 - slot7.skyY - guardianSwordfall.SKY_MARGIN)) or guardianSwordfall.FALL_H
			slot0.vfx[#slot0.vfx + 1] = slot18
			slot7.swords[slot13] = slot18
		end
	end
	guardianSwordfall.release = guardianSwordfallRelease
	local function guardianSwordfallOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot10
		slot6 = slot1.skill
		slot7 = slot6 and slot6.swordCast

		if not slot7 then
			return
		end

		slot8 = guardianSwordfall.anim(slot1)

		if not guardianSwordfall.canAct(slot1) or not slot1.anim or slot1.anim.name ~= slot8 then
			guardianSwordfall.finish(slot1)

			return
		end

		slot9 = tonumber(slot6.releaseFrame) or tonumber(guardianSwordfall.runtime(slot1).releaseFrame) or 6

		if not slot7.released and slot9 <= (slot1.anim.frame or 1) then
			slot1.anim.t = 0
			slot1.anim.frame = slot9
			slot7.released = true

			guardianSwordfall.release(slot0, slot1, slot3, slot4, slot5, slot7)

			return
		end

		slot10 = slot2 and slot2.animations and slot2.animations[slot8]

		if (slot1.anim.frame or 1) > (slot10 and slot10.frames or 7) then
			guardianSwordfall.finish(slot1)
		end
	end
	guardianSwordfall.onAnimation = guardianSwordfallOnAnimation
	local function guardianSwordfallFadeHelper1(slot0, slot1)
		local slot2, slot6
		slot2 = slot0 and slot0._guardianSwords or {}

		for slot6 = #slot2, 1, -1 do
			if slot2[slot6] == slot1 then
				table.remove(slot2, slot6)
			end
		end
	end
	local function guardianSwordfallFade(slot0, slot1)
		if slot1.state ~= "fall" and slot1.state ~= "guard" then
			return
		end

		slot1.endT = slot1.t or 0
		slot1.state = "fade"

		guardianSwordfallFadeHelper1(slot0, slot1)
	end
	guardianSwordfall.fade = guardianSwordfallFade
	local function guardianSwordfallLandHelper1(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot10, slot11
		slot11 = slot0

		for slot10, slot11 in ipairs(guardianSwordfallReleaseHelper1().touching(slot11, slot1, slot2, slot4, slot1.maxHits)) do
			slot4[slot11.target] = true
			slot6[#slot6 + 1] = slot11

			if slot3 then
				slot3(slot11.target, slot1.atk * slot5, slot1.owner, nil, {
					basicAttack = false,
					guardianSwordfall = true,
					battleSkillDamage = true
				})
			end
		end
	end
	local function guardianSwordfallLand(slot0, slot1, slot2, slot3)
		local slot4, slot6, slot7, slot8
		slot1.landT = guardianSwordfall.landAt()
		slot1.state = "guard"
		slot4 = ipairs
		slot6 = slot0._guardianSwords or {}

		for slot7, slot8 in slot4(slot6) do
			if slot8.ally == slot1.ally then
				guardianSwordfall.fade(slot0, slot8)
			end
		end

		slot0._guardianSwords = slot0._guardianSwords or {}

		table.insert(slot0._guardianSwords, slot1)
		guardianSwordfallLandHelper1(slot0, slot1, slot2, slot3, slot1.group.fall, slot1.dmgMul, slot1.hits)
	end
	guardianSwordfall.land = guardianSwordfallLand
	local function guardianSwordfallTryBlock(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8
		slot6 = slot0 and slot0._guardianSwords
		slot7 = slot6 and slot6[1]

		if not slot7 or (tonumber(slot2) or 0) <= 0 or not moonlitMemory.direct(slot1, slot3, slot4) then
			return false
		end

		if not guardianSwordfall.guard(slot0, slot1) then
			return false
		end

		slot8 = require("src.game.awakening").param(slot7.owner, "W29", "second_block_pct")

		if slot8 > 0 then
			slot7.awakeningBlocks = (slot7.awakeningBlocks or 0) + 1

			if slot7.awakeningBlocks == 1 then
				slot1.blockT = math.max(slot1.blockT or 0, 0.4)

				return true
			end

			slot4.awakeningSwordReduction = slot8 / 100
		end

		slot7.endT = slot7.t or 0
		slot7.state = "break"

		guardianSwordfallFadeHelper1(slot0, slot7)
		guardianSwordfallLandHelper1(slot0, slot7, nil, slot5, slot7.group.broke, slot7.breakDmgMul, slot7.breakHits)

		slot1.blockT = math.max(slot1.blockT or 0, 0.4)
		slot1.hpbarShowT = math.max(slot1.hpbarShowT or 0, 0.6)
		slot1.hitFlash = {
			dur = 0.12,
			t = 0,
			color = {
				0.85,
				0.95,
				1
			}
		}

		return slot8 <= 0
	end
	guardianSwordfall.tryBlock = guardianSwordfallTryBlock
	local function guardianSwordfallTrack(slot0, slot1, slot2, slot3)
		local slot4
		if slot1.finished then
			return
		end

		slot4 = slot1.t or 0

		if slot1.state == "fall" then
			if slot4 >= guardianSwordfall.landAt() - 1e-09 then
				guardianSwordfall.land(slot0, slot1, slot2, slot3)
			end

			return
		end

		if slot1.state == "guard" then
			if not dimensionalDuelCompanionOkHelper1(slot1.ally) or slot4 - (slot1.landT or 0) >= slot1.span - 1e-09 then
				guardianSwordfall.fade(slot0, slot1)
			end

			return
		end

		if (slot1.state == "break" and guardianSwordfall.BREAK or guardianSwordfall.FADE) <= slot4 - (slot1.endT or 0) then
			slot1.finished = true
		end
	end
	guardianSwordfall.track = guardianSwordfallTrack
	local function guardianSwordfallTrackCast(slot0, slot1)
		if dimensionalDuelCompanionOkHelper1(slot1.owner) then
			guardianSwordfall.place(slot0, slot1.owner, slot1)
		end

		if slot1.state == "release" and guardianSwordfall.LINGER <= (slot1.t or 0) - (slot1.releaseT or 0) then
			slot1.finished = true
		end
	end
	guardianSwordfall.trackCast = guardianSwordfallTrackCast
	local function guardianSwordfallEndBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.skill and slot5.skill.kind == "GuardianSwordfall" and slot5.skill.swordCast then
				guardianSwordfall.finish(slot5)
			end
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "guardian_swordfall" or slot5.kind == "guardian_sword" then
				slot5.finished = true
			end
		end

		if slot0 then
			slot0._guardianSwords = nil
		end
	end
	guardianSwordfall.endBattle = guardianSwordfallEndBattle
end

do -- salvationArrow
	salvationArrow = { OUT = 0.08, STAND = 0.15, FORM = 0.16, UP = 0.2, FALL = 0.42, FADE = 0.3 }
	local salvationArrowFLASHES = { 0, 0.15, 0.3, 0.44 }
	salvationArrow.FLASHES = salvationArrowFLASHES
	salvationArrow.canAct = chainSpear.canAct
	local function callOfTheDeadEmptyHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function salvationArrowTrackHelper1(slot0)
		return slot0 < 0 and 0 or slot0 > 1 and 1 or slot0
	end
	local function salvationArrowRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	salvationArrow.runtime = salvationArrowRuntime
	local function salvationArrowAnim(slot0)
		return slot0.skill and slot0.skill.activeAnim or salvationArrow.runtime(slot0).activeAnim or "attack2"
	end
	salvationArrow.anim = salvationArrowAnim
	local function salvationArrowCallAt()
		return salvationArrow.OUT + salvationArrow.UP
	end
	salvationArrow.callAt = salvationArrowCallAt
	local function salvationArrowFallAt()
		return salvationArrow.callAt() + salvationArrow.FORM
	end
	salvationArrow.fallAt = salvationArrowFallAt
	local function salvationArrowLandAt()
		return salvationArrow.fallAt() + salvationArrow.FALL
	end
	salvationArrow.landAt = salvationArrowLandAt
	local function salvationArrowEndAt(slot0)
		return salvationArrow.landAt() + (slot0 and slot0.stand or salvationArrow.STAND) + (slot0 and slot0.fade or salvationArrow.FADE)
	end
	salvationArrow.endAt = salvationArrowEndAt
	local salvationArrowEligibleFlags = { "isSummon", "isShadowMinion", "isGuardianGolem", "isDecoyDummy", "isClone", "isFireSpirit", "isUndyingSoul", "isHusk" }
	local function salvationArrowEligible(slot0)
		local slot1, slot3, slot4, slot5
		if not slot0 or slot0.side ~= "ally" or slot0._salvationRevived or not not slot0._salvation then
			return false
		end

		for slot4, slot5 in ipairs(salvationArrowEligibleFlags) do
			if slot0[slot5] then
				return false
			end
		end

		slot1 = pairs
		slot3 = slot0.imprints or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5 and slot5.id == "self_destruct" then
				return false
			end
		end

		return true
	end
	salvationArrow.eligible = salvationArrowEligible
	local function salvationArrowSaver(slot0, slot1)
		local slot2, slot4, slot5, slot6
		slot2 = ipairs
		slot4 = slot0 and slot0.allies or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6 ~= slot1 and callOfTheDeadEmptyHelper1(slot6) and slot6.skill and slot6.skill.kind == "SalvationArrow" and not slot6._salvationUsed and (not dimensionalDuel.of(slot6) or not dimensionalDuel.separated(slot0, slot6, slot1)) then
				return slot6
			end
		end
	end
	salvationArrow.saver = salvationArrowSaver
	local function salvationArrowIntercept(slot0, slot1, slot2)
		local slot3, slot4
		if not salvationArrow.eligible(slot1) then
			return false
		end

		if not salvationArrow.saver(slot0, slot1) then
			return false
		end

		slot1._salvationRevived = true
		slot3._salvationUsed = true
		slot1._salvation = {
			state = "down",
			owner = slot3,
			hpFrac = tonumber(salvationArrow.runtime(slot3).hpFrac) or 0.4,
			refresh = slot4.refreshSkill == true
		}
		slot1.deathT = nil
		slot1.coolTicks = 999999
		slot1.invuln = true
		slot1.hp = 0
		slot1.dying = true

		if slot2 then
			slot2(slot1)
		end

		slot1._poisonVisualT = nil
		slot1.poison = nil
		slot1.fearT = nil
		slot1._dragonkinBoilingTouched = nil
		slot1.dragonkinBurn = nil
		slot1.doomDragonBurn = nil
		slot1.firebreatherBurn = nil

		if slot1.anim then
			slot1.anim.reverse = nil
			slot1.anim.frame = 1
			slot1.anim.t = 0
			slot1.anim.name = "death"
		end

		slot3.skill.salvation = {
			target = slot1
		}

		return true
	end
	salvationArrow.intercept = salvationArrowIntercept
	local function guardianSwordfallChargeHelper1(slot0)
		return math.max(1, math.floor(require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32 + 0.5))
	end
	local function salvationArrowArrowPoint(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7
		slot2 = salvationArrow.runtime(slot1)
		slot3 = tonumber(slot2.arrowX) or 14
		slot4 = tonumber(slot2.arrowY) or 0
		slot5 = shadowStep.pose(slot0, slot1)

		if slot5.x0 and slot5.dx and slot5.dx ~= 0 then
			return slot5.x0 + slot5.dx * slot3, slot5.y0 + slot5.dy * slot4, math.abs(slot5.dx), slot5.dx < 0 and -1 or 1
		end

		slot6 = guardianSwordfallChargeHelper1(slot0)
		slot7 = (slot1.facing or 1) < 0 and -1 or 1

		return (slot1.x or 0) + (slot3 - 16) * slot6 * slot7, (slot1.y or 0) + (slot4 - 16) * slot6, slot6, slot7
	end
	salvationArrow.arrowPoint = salvationArrowArrowPoint
	local function salvationArrowPlace(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot11, slot12, slot13, slot14
		slot2 = slot1.owner

		if slot2 and slot2.alive and (slot1.state == "charge" or (slot1.t or 0) < salvationArrow.OUT) then
			slot1.ax, slot1.ay, slot1.s, slot1.face = salvationArrow.arrowPoint(slot0, slot2)
		end

		slot3 = slot1.ally

		if slot3 then
			slot4 = slot3.x or 0
			slot5 = nil

			if slot0.entityGroundPoint then
				slot5 = select(2, slot0.entityGroundPoint(slot0, slot3))
			end

			slot9 = nil
			slot6 = slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot3)
			slot8 = require("src.ui.widgets").sprite_anchor.idleFootX(slot6)
			slot7 = require("src.ui.widgets").sprite_anchor
			slot11, slot12, slot13 = slot7.allyTransform(slot0, slot6, require("src.game.projectiles").spellblade_vortex.drawSize(slot0), slot0.ui and slot0.ui.battle)

			if (slot3.facing or 1) < 0 then
				slot8 = (slot6.frameW or 32) - slot8
			end

			slot4 = slot11 + slot8 * slot13
			slot14 = slot6.bounds and slot6.bounds.idle and slot6.bounds.idle[1]

			if slot14 then
				slot9 = slot12 + slot14.y * slot13
			end

			slot1.footY = slot5 or (slot3.y or 0) + 32
			slot1.x = slot4
			slot1.arrowX = slot4
			slot1.topY = slot9 or slot1.footY - 52
		end

		slot1.skyY = slot0.area and slot0.area.y and slot0.area.y + 2 or (slot1.footY or 0) - 200
	end
	salvationArrow.place = salvationArrowPlace
	local function salvationArrowChargeHelper1(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6
		slot4 = slot2.arrowQuad
		slot5 = slot4 and slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1)
		slot6 = slot5 and slot5.animations and slot5.animations[salvationArrow.anim(slot1)]

		if not slot6 or not slot6.y then
			return nil
		end

		return {
			(slot3 - 1) * (slot5.frameW or 32) + slot4[1],
			slot6.y + slot4[2],
			slot4[3],
			slot4[4],
			(tonumber(slot2.arrowX) or slot4[1]) - slot4[1]
		}
	end
	local function salvationArrowCharge(slot0, slot1, slot2)
		local slot3, slot4, slot5
		slot3 = salvationArrow.runtime(slot1)
		slot4 = tonumber(slot3.releaseFrame) or 8
		slot5 = {
			state = "charge",
			t = 0,
			kind = "salvation_arrow",
			dur = math.huge,
			owner = slot1,
			ally = slot2,
			style = slot3.style,
			pixel = guardianSwordfallChargeHelper1(slot0),
			sheet = slot3.sheet,
			body = slot3.bodySheet,
			releaseFrame = slot4,
			bodyQuad = salvationArrowChargeHelper1(slot0, slot1, slot3, slot4),
			stand = tonumber(slot3.stand),
			fade = tonumber(slot3.fade),
			skyMargin = tonumber(slot3.skyMargin)
		}

		salvationArrow.place(slot0, slot5)

		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot5

		return slot5
	end
	salvationArrow.charge = salvationArrowCharge
	local function salvationArrowFinishHelper1(slot0)
		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	local function salvationArrowStop(slot0)
		local slot1
		slot1 = slot0.skill and slot0.skill.salvation

		if slot1 then
			slot1.started = nil

			if slot1.fx then
				slot1.fx.finished = true
				slot1.fx = nil
			end
		end

		if slot0.skill then
			slot0.skill.active = false
			slot0.skill.state = nil
		end

		salvationArrowFinishHelper1(slot0)
	end
	salvationArrow.stop = salvationArrowStop
	local function salvationArrowFinish(slot0)
		local slot1, slot2
		slot1 = slot0.skill
		slot2 = slot1 and slot1.salvation

		if slot2 and slot2.fx and slot2.fx.state == "charge" then
			slot2.fx.finished = true
		end

		if slot1 then
			slot1.active = false
			slot1.state = nil
			slot1.salvation = nil
		end

		salvationArrowFinishHelper1(slot0)
	end
	salvationArrow.finish = salvationArrowFinish
	local function salvationArrowUpdateCast(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7
		slot3 = slot1.skill
		slot4 = slot3 and slot3.salvation

		if not slot4 then
			return
		end

		slot5 = salvationArrow.anim(slot1)

		if slot4.released then
			if slot1.anim and slot1.anim.name == slot5 and salvationArrow.canAct(slot1) then
				slot1._suppressAttack = true
				slot1._casting = true
				slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
				slot1._forceAnim = slot5
			else
				salvationArrow.finish(slot1)
			end

			return
		end

		slot6 = slot4.target
		slot7 = slot6 and slot6._salvation

		if not slot6 or not slot6.alive or not slot7 or slot7.owner ~= slot1 then
			salvationArrow.finish(slot1)

			return
		end

		if not salvationArrow.canAct(slot1) or not slot1.anim then
			if slot4.started then
				salvationArrow.stop(slot1)
			end

			return
		end

		if slot4.started and slot1.anim.name ~= slot5 then
			salvationArrow.stop(slot1)
		end

		if not slot4.started then
			slot4.started = true
			slot3.active = true
			slot3.state = "active"
			slot1.pendingTarget = nil
			slot1.shotPending = false
			slot1._pendingWarriorHit = nil
			slot1.anim.reverse = nil
			slot1.anim.t = 0
			slot1.anim.frame = 1
			slot1.anim.name = slot5
			slot1.anim._desynced = true
			slot4.fx = salvationArrow.charge(slot0, slot1, slot6)
		end

		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot5
	end
	salvationArrow.updateCast = salvationArrowUpdateCast
	local function salvationArrowFrameDuration(slot0, slot1, slot2)
		local slot3, slot4
		slot3 = slot0.skill
		slot4 = slot3 and slot3.salvation

		if not slot4 or (not slot4.started and not slot4.released) or not slot0.anim or slot0.anim.name ~= salvationArrow.anim(slot0) then
			return slot1, slot2
		end

		return tonumber(slot3.animationSpeed) or tonumber(salvationArrow.runtime(slot0).animationSpeed) or 0.08, 1
	end
	salvationArrow.frameDuration = salvationArrowFrameDuration
	local function salvationArrowRelease(slot0, slot1, slot2)
		local slot3, slot4
		slot3 = slot2.fx

		if not slot3 or slot3.finished then
			slot3 = salvationArrow.charge(slot0, slot1, slot2.target)
			slot2.fx = slot3
		end

		slot3.t = 0
		slot3.state = "release"

		salvationArrow.place(slot0, slot3)
		slot4 = slot2.target

		if slot4 and slot4._salvation then
			slot4._salvation.fx = slot3
		end

		if slot4 then
			slot4._salvationFx = slot3
		end
	end
	salvationArrow.release = salvationArrowRelease
	local function salvationArrowOnAnimation(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7
		slot3 = slot1.skill
		slot4 = slot3 and slot3.salvation

		if not slot4 or (not slot4.started and not slot4.released) then
			return
		end

		slot5 = salvationArrow.anim(slot1)

		if not slot1.anim or slot1.anim.name ~= slot5 then
			return
		end

		slot6 = tonumber(slot3.releaseFrame) or tonumber(salvationArrow.runtime(slot1).releaseFrame) or 8

		if not slot4.released and slot6 <= (slot1.anim.frame or 1) then
			slot1.anim.t = 0
			slot1.anim.frame = slot6
			slot4.released = true

			salvationArrow.release(slot0, slot1, slot4)

			return
		end

		slot7 = slot2 and slot2.animations and slot2.animations[slot5]

		if slot4.released and (slot1.anim.frame or 1) > (slot7 and slot7.frames or 11) then
			salvationArrow.finish(slot1)
		end
	end
	salvationArrow.onAnimation = salvationArrowOnAnimation
	local function salvationArrowRevive(slot0, slot1)
		local slot2
		slot2 = slot1 and slot1._salvation

		if not slot2 then
			return false
		end

		slot1._salvation = nil

		if not slot1.alive then
			return false
		end

		slot1.deathT = nil
		slot1.dying = false
		slot1.hp = math.max(1, math.floor((slot1.maxhp or 1) * (slot2.hpFrac or 0.4) + 0.5))
		slot1._forceAnimT = nil
		slot1._forceAnim = nil
		slot1.shotPending = false
		slot1.coolTicks = 0
		slot1.pendingTarget = nil
		slot1.target = nil

		if slot1.anim then
			slot1.anim.reverse = nil
			slot1.anim.frame = 1
			slot1.anim.t = 0
			slot1.anim.name = "idle"
		end

		slot1.invuln = true
		slot1._invulnT = 0.5
		slot1.hpbarShowT = math.max(slot1.hpbarShowT or 0, 1.2)

		if slot2.refresh and salvationArrow.refreshSkill(slot1) and slot2.fx then
			slot2.fx.refreshed = true
		end

		require("src.game.awakening").shield(slot0, slot1, "A24", (slot1.maxhp or 0) * require("src.game.awakening").param(slot2.owner, "A24", "revived_target_maxhp_shield_pct") / 100, nil, slot2.owner)

		return true
	end
	salvationArrow.revive = salvationArrowRevive
	local function salvationArrowRefreshSkill(slot0)
		local slot1, slot2, slot3, slot4
		slot1 = slot0 and slot0.skill
		slot2 = slot0 and slot0.primarySkillDef
		slot3 = tonumber(slot1 and slot1.cd) or 0

		if not slot1 or slot3 <= 0 or slot1.kind == "VictorySignal" or not slot2 or slot2.activationType ~= "active" then
			return false
		end

		slot4 = tonumber(slot1.cdT) or 0
		slot1._initDelayApplied = true

		if slot1.state then
			slot1.activeT = 0
			slot1.active = false
			slot1.state = nil
		end

		slot1.ready = true
		slot1.cdT = slot3

		if slot4 < slot3 then
			require("src.game.awakening").externalCooldown(slot0, slot3 - slot4)
		end

		return true
	end
	salvationArrow.refreshSkill = salvationArrowRefreshSkill
	local function salvationArrowBarFill(slot0)
		return slot0 and slot0._salvationUsed and 0 or 1
	end
	salvationArrow.barFill = salvationArrowBarFill
	local function salvationArrowGiveUp(slot0)
		slot0._salvationFx = nil
		slot0._salvation = nil
		slot0.deathT = 0
		slot0.invuln = nil

		if slot0.anim and slot0.anim.name == "death" then
			slot0.anim.reverse = nil
		end
	end
	salvationArrow.giveUp = salvationArrowGiveUp
	local function salvationArrowUpdateAlly(slot0, slot1)
		local slot2, slot3, slot4
		slot2 = slot1._salvation

		if not slot2 or slot2.fx then
			return
		end

		slot3 = slot2.owner
		slot4 = slot3 and slot3.skill and slot3.skill.salvation

		if not callOfTheDeadEmptyHelper1(slot3) or not slot4 or slot4.target ~= slot1 then
			salvationArrow.giveUp(slot1)
		end
	end
	salvationArrow.updateAlly = salvationArrowUpdateAlly
	local salvationArrowFLASH = {}
	local salvationArrowFLASHHeaven = { 1, 0.95, 0.62 }
	salvationArrowFLASH.heaven = salvationArrowFLASHHeaven
	local salvationArrowFLASHPrism = { 0.9, 0.96, 1 }
	salvationArrowFLASH.prism = salvationArrowFLASHPrism
	local salvationArrowFLASHHeart = { 1, 0.72, 0.86 }
	salvationArrowFLASH.heart = salvationArrowFLASHHeart
	local salvationArrowFLASHWings = { 1, 1, 0.9 }
	salvationArrowFLASH.wings = salvationArrowFLASHWings
	local salvationArrowFLASHSeraphGate = { 1, 0.96, 0.6 }
	salvationArrowFLASH.seraph_gate = salvationArrowFLASHSeraphGate
	local salvationArrowFLASHSeraphWings = { 1, 1, 0.88 }
	salvationArrowFLASH.seraph_wings = salvationArrowFLASHSeraphWings
	local salvationArrowFLASHSeraphAurora = { 0.92, 0.96, 1 }
	salvationArrowFLASH.seraph_aurora = salvationArrowFLASHSeraphAurora
	local salvationArrowFLASHSeraphSeal = { 1, 0.92, 0.55 }
	salvationArrowFLASH.seraph_seal = salvationArrowFLASHSeraphSeal
	salvationArrow.FLASH = salvationArrowFLASH
	local function salvationArrowTrack(slot0, slot1)
		local slot2, slot3, slot4, slot9, slot10
		if slot1.finished then
			return
		end

		if slot1.state == "charge" then
			if not slot1.owner or not slot2.skill or not slot2.skill.salvation or slot3.fx ~= slot1 then
				slot1.finished = true

				return
			end

			salvationArrow.place(slot0, slot1)

			return
		end

		slot2 = slot1.t or 0

		salvationArrow.place(slot0, slot1)

		if slot1.ally and slot3._salvation and slot4.fx == slot1 then
			if salvationArrow.callAt() <= slot2 and slot4.state == "down" then
				slot4.flashed = {}
				slot4.from = slot3.anim and slot3.anim.frame or 4
				slot4.state = "rising"
			end

			if slot4.state == "rising" and slot3.anim then
				slot3.anim.reverse = true
				slot3.anim.name = "death"
				slot9 = 1
				slot10 = slot4.from - math.floor(salvationArrowTrackHelper1((slot2 - salvationArrow.callAt()) / (salvationArrow.landAt() - salvationArrow.callAt())) * slot4.from + 1e-09)
				slot3.anim.frame = math.max(slot9, slot10)

				for slot9, slot10 in ipairs(salvationArrow.FLASHES) do
					if not slot4.flashed[slot9] and slot2 - salvationArrow.callAt() >= slot10 - 1e-09 then
						slot4.flashed[slot9] = true
						slot3.hitFlash = {
							dur = 0.12,
							t = 0,
							color = salvationArrow.FLASH[slot1.style] or salvationArrow.FLASH.heaven
						}
					end
				end
			end

			if slot2 >= salvationArrow.landAt() - 1e-09 then
				salvationArrow.revive(slot0, slot3)
			end
		end

		if salvationArrow.endAt(slot1) <= slot2 then
			slot1.finished = true

			if slot3 and slot3._salvationFx == slot1 then
				slot3._salvationFx = nil
			end
		end
	end
	salvationArrow.track = salvationArrowTrack
	local function salvationArrowEndBattle(slot0)
		local slot1, slot3, slot4, slot5, slot6
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.skill and slot5.skill.kind == "SalvationArrow" and slot5.skill.salvation then
				salvationArrow.finish(slot5)
			end

			if slot5._salvation then
				if not slot6.fx then
					salvationArrow.giveUp(slot5)
				else
					salvationArrow.revive(slot0, slot5)
				end
			end

			slot5._salvationFx = nil
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "salvation_arrow" then
				slot5.finished = true
			end
		end
	end
	salvationArrow.endBattle = salvationArrowEndBattle
end

do -- lanceExtension
	lanceExtension = { SLACK = 4, SPARE = 0.3, HOLD = 1000000000, STEP = 0.08, THRUST = 0.6, HAND = 22, WAIT = 0.5, DEPTH = 10 }
	local function abyssalRayCanActHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 1) > 0 and not slot0._venomMawSwallowed
	end
	lanceExtension.canAct = chainSpear.canAct
	local function lanceExtensionRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	lanceExtension.runtime = lanceExtensionRuntime
	local function lanceExtensionExtended(slot0)
		local slot1
		slot1 = slot0 and slot0.skill

		return slot1 and slot1.kind == "LanceExtension" and slot1.lancePhase == "extended" or false
	end
	lanceExtension.extended = lanceExtensionExtended
	local lanceExtensionSheetCache = {}
	local function lanceExtensionUseSheet(slot0, slot1)
		lanceExtensionSheetCache[slot0] = slot1
	end
	lanceExtension.useSheet = lanceExtensionUseSheet
	local function lanceExtensionSheet(slot0)
		local slot1, slot2
		if not slot0 then
			return nil
		end

		if lanceExtensionSheetCache[slot0] == nil then
			slot1, slot2 = pcall(function ()
				return love.image.newImageData(lanceExtensionSheetCache)
			end)
			lanceExtensionSheetCache[slot0] = slot1 and slot2 or false
		end

		return lanceExtensionSheetCache[slot0] or nil
	end
	lanceExtension.sheet = lanceExtensionSheet
	local function lanceExtensionCompositeHelper1(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot9, slot10, slot11, slot12, slot13
		slot4, slot5 = nil

		for slot9 = 0, slot3 - 1 do
			slot10, slot11, slot12, slot13 = slot0.getPixel(slot0, slot1, slot2 + slot9)

			if slot13 > 0 then
				if slot5 and slot5 < slot9 - 1 then
					return nil
				end

				slot5 = slot9
				slot4 = slot4 or slot9
			end
		end

		return slot4, slot5
	end
	local function lanceExtensionComposite(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18, slot19, slot20, slot21, slot22, slot23, slot24, slot25, slot26, slot27, slot28, slot29, slot30, slot31, slot32, slot33, slot34, slot35, slot36, slot37, slot38, slot39, slot40, slot41, slot42, slot43
		if not slot0 or not slot0.imageData or not slot0.quads or not slot1 or not slot1.riseSheet or not slot1.skillSheet then
			return nil
		end

		slot3 = lanceExtension.sheet(slot1.skillSheet)

		if not lanceExtension.sheet(slot1.riseSheet) or not slot3 then
			return nil
		end

		if slot0._lanceComposite and slot4.riseData == slot2 and slot4.skillData == slot3 then
			return slot4
		end

		slot6 = slot1.activeAnim or "attack2"
		slot6 = slot0.quads[slot1.swingAnim or "attack3"]

		if not slot0.quads[slot6] or not slot6 or not slot5[1] or not slot6[1] then
			return nil
		end

		slot7 = slot0.frameH or 32
		slot8 = slot0.frameW or 32
		slot9 = tonumber(slot1.joinW) or slot2:getHeight()
		slot12 = 2 * math.max(0, (tonumber(slot1.joinX) or 30) + slot9 - slot8) + slot8
		slot13 = tonumber(slot1.riseFrom) or 5
		slot18 = slot2:getWidth() / slot9
		slot14 = {}

		for slot18 = slot13, ({
			riseData = slot2,
			skillData = slot3,
			w = slot12,
			h = slot7,
			pad = slot11,
			join = slot10,
			steps = slot13 - 1 + math.floor(slot18),
			rise = {},
			skill = {},
			swing = {},
			hit = {},
			lift = {}
		}).steps do
			slot14[#slot14 + 1] = {
				slot5[math.min(slot18, #slot5)],
				slot2,
				slot18 - slot13 + 1
			}
			slot4.rise[slot18] = #slot14
		end

		slot15 = ipairs
		slot17 = slot1.swingSkill or {}

		for slot18, slot19 in slot15(slot17) do
			slot14[#slot14 + 1] = {
				slot6[slot19],
				slot3,
				slot18
			}
			slot4.skill[slot18] = #slot14
			slot20 = slot4.swing[slot19] or {
				slot18,
				slot18
			}
			slot20[2] = math.max(slot20[2], slot18)
			slot20[1] = math.min(slot20[1], slot18)
			slot4.swing[slot19] = slot20
		end

		slot15 = love.image.newImageData(slot12 * #slot14, slot7)

		for slot19, slot20 in ipairs(slot14) do
			slot22 = slot20[2]
			slot23 = slot20[3]
			slot24 = (slot19 - 1) * slot12
			slot25, slot26, slot27, slot28 = nil

			if slot20[1] then
				slot25, slot26, slot27, slot32 = slot21:getViewport()
				slot32 = slot32

				for slot32 = 0, math.min(slot32, slot7) - 1 do
					for slot36 = 0, slot27 - 1 do
						slot37, slot38, slot39, slot40 = slot0.imageData:getPixel(slot25 + slot36, slot26 + slot32)

						if slot40 > 0 then
							slot15.setPixel(slot15, slot24 + slot11 + slot36, slot32, slot37, slot38, slot39, slot40)
						end
					end
				end
			end

			slot29 = (slot23 - 1) * slot9
			slot30 = math.min(slot22.getHeight(slot22), slot7)
			slot31 = 0

			if slot1.alignSeam and slot21 and slot10 < slot27 then
				slot32 = nil

				for slot36 = 0, slot9 - 1 do
					if lanceExtensionCompositeHelper1(slot22, slot29 + slot36, 0, slot30) then
						slot32 = slot36

						break
					end
				end

				slot33, slot34 = lanceExtensionCompositeHelper1(slot0.imageData, slot25 + slot10, slot26, math.min(slot28, slot7))
				slot35, slot36 = nil

				if slot32 then
					slot35, slot36 = lanceExtensionCompositeHelper1(slot22, slot29 + slot32, 0, slot30)
				end

				if slot33 and slot35 and slot34 - slot33 == slot36 - slot35 then
					slot31 = slot33 - slot35
				end
			end

			slot4.lift[slot19] = slot31

			for slot35 = 0, slot30 - 1 do
				slot39 = slot9

				for slot39 = 0, math.min(slot39, slot12 - slot11 - slot10) - 1 do
					slot40, slot41, slot42, slot43 = slot22.getPixel(slot22, slot29 + slot39, slot35)

					if slot43 > 0 and slot35 + slot31 >= 0 and slot7 > slot35 + slot31 then
						slot15.setPixel(slot15, slot24 + slot11 + slot10 + slot39, slot35 + slot31, slot40, slot41, slot42, slot43)
					end
				end
			end
		end

		slot16 = {}
		slot17 = ipairs
		slot19 = slot1.swingSkill or {}

		for slot20, slot21 in slot17(slot19) do
			if slot21 == (tonumber(slot1.hitFrame) or 4) then
				slot22 = (slot4.skill[slot20] - 1) * slot12

				for slot26 = 0, slot7 - 1 do
					for slot30 = 0, slot12 - 1 do
						slot31, slot32, slot33, slot34 = slot15.getPixel(slot15, slot22 + slot30, slot26)

						if slot34 > 0 and not slot16[slot26 * slot12 + slot30] then
							slot16[slot26 * slot12 + slot30] = true
							slot4.hit[#slot4.hit + 1] = {
								slot30 - slot11,
								slot26
							}
						end
					end
				end
			end
		end

		slot4.line = {}
		slot17 = tonumber(slot1.handX) or lanceExtension.HAND

		for slot21 = 1, #slot14 do
			slot22 = (slot21 - 1) * slot12
			slot23 = -1
			slot24 = 0
			slot25 = 0

			for slot29 = slot12 - 1, 0, -1 do
				for slot33 = 0, slot7 - 1 do
					slot34, slot35, slot36, slot37 = slot15.getPixel(slot15, slot22 + slot29, slot33)

					if slot37 > 0 then
						slot25 = slot25 + 1
						slot24 = slot24 + slot33
					end
				end

				if slot25 > 0 then
					slot23 = slot29

					break
				end
			end

			slot26 = nil
			slot27 = slot17 + slot11

			for slot31 = slot7 - 1, 0, -1 do
				slot32, slot33, slot34, slot35 = slot15.getPixel(slot15, slot22 + slot27, slot31)

				if slot35 > 0 then
					slot36 = slot31

					while slot36 > 0 and select(4, slot15.getPixel(slot15, slot22 + slot27, slot36 - 1)) > 0 do
						slot36 = slot36 - 1
					end

					slot26 = (slot36 + slot31) * 0.5

					break
				end
			end

			slot4.line[slot21] = {
				x0 = slot17,
				y0 = slot26 or slot25 > 0 and slot24 / slot25 or slot7 * 0.8,
				x1 = slot23 - slot11,
				y1 = slot25 > 0 and slot24 / slot25 or slot7 * 0.8
			}
		end

		slot4.data = slot15
		slot0._lanceComposite = slot4

		return slot4
	end
	lanceExtension.composite = lanceExtensionComposite
	local function lanceExtensionReaches(slot0, slot1, slot2, slot3, slot4)
		if not abyssalRayCanActHelper1(slot2) or slot2.side == slot1.side then
			return false
		end

		if slot3 and not slot3(slot2, slot1, slot0) then
			return false
		end

		if slot0._meleeLaneAligned and not slot0._meleeLaneAligned(slot1, slot2) then
			return false
		end

		return require("src.game.unit_abilities").prism_spear_basic.touches(slot0, slot1, slot2, "lance", (slot4 or 0) * require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32)
	end
	lanceExtension.reaches = lanceExtensionReaches
	local function lanceExtensionUpdateCastHelper1(slot0, slot1)
		return tonumber(slot0.animationSpeed or slot1.animationSpeed) or lanceExtension.STEP
	end
	local function callOfTheDeadUpdateCastHelper1(slot0, slot1)
		slot0._suppressAttack = true
		slot0._casting = true
		slot0._forceAnimT = math.max(0.2, (slot1 or 0) + 0.1)
		slot0._forceAnim = "attack2"
	end
	local function lanceExtensionDropHelper1(slot0)
		slot0._suppressAttack = false
		slot0._casting = false

		if slot0._forceAnim == "attack2" then
			slot0._forceAnimT = 0
			slot0._forceAnim = nil
		end
	end
	local function lanceExtensionDropHelper2(slot0, slot1, slot2, slot3)
		local slot4
		slot4 = slot0.anim
		slot4._desynced = true
		slot4.reverse = nil
		slot4.frame = slot2
		slot4.name = slot1

		if not slot3 then
			slot4.t = 0
		end
	end
	local function lanceExtensionRetractHelper2(slot0, slot1, slot2, slot3, slot4)
		slot0.skill.lanceStep = slot3

		lanceExtensionDropHelper2(slot0, slot2.activeAnim or "attack2", math.max(1, math.min(slot3, #slot1.quads[slot2.activeAnim or "attack2"])), slot4)
	end
	local function lanceExtensionDrop(slot0, slot1)
		local slot2, slot3, slot4
		slot2 = slot0.skill
		slot3 = slot2.lancePhase
		slot2.lanceSwing = nil
		slot2.lanceStep = nil
		slot2.lancePhase = nil

		if slot2.state == "active" then
			slot2.state = nil
		end

		if slot3 == "extend" or slot3 == "retract" then
			lanceExtensionDropHelper1(slot0)
		end

		if slot0.anim and not slot1 and (slot4.name == "attack2" or slot4.name == "attack3") then
			lanceExtensionDropHelper2(slot0, "idle", 1)
		end
	end
	lanceExtension.drop = lanceExtensionDrop
	local function lanceExtensionCast(slot0, slot1, slot2)
		local slot3
		require("src.game.combat").chain_casting.begin(slot0)

		slot3 = require("src.game.combat").chain_casting.reset(slot1)
		slot1.ready = false
		slot1.cdT = slot3
		slot1.lanceLeft = tonumber(slot2.duration or slot1.dur) or 3

		if not slot1.lancePhase then
			slot1.lanceFresh = true
			slot1.state = "active"
		end
	end
	lanceExtension.cast = lanceExtensionCast
	local function lanceExtensionRetract(slot0, slot1, slot2, slot3)
		local slot4
		slot4 = slot0.skill
		slot4.lanceSwing = nil
		slot4.lancePhase = "retract"

		callOfTheDeadUpdateCastHelper1(slot0)
		lanceExtensionRetractHelper2(slot0, slot1, slot2, slot3.steps)
	end
	lanceExtension.retract = lanceExtensionRetract
	local function lanceExtensionUpdateCastHelper2(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12
		slot4 = slot1.skill
		slot5 = lanceExtension.runtime(slot1)
		slot4.cdT = math.min(slot4.cd or 7, (slot4.cdT or 0) + slot2)

		if slot4.cdT >= (slot4.cd or 7) then
			slot4.ready = false
		end

		if (slot4.lanceLeft or 0) > 0 and slot4.lanceFresh then
			slot4.lanceLeft = math.max(0, slot4.lanceLeft - slot2)
		end

		slot6 = slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1)
		slot7 = slot6 and lanceExtension.composite(slot6, slot5)
		slot8 = slot1.anim
		slot9 = slot4.lancePhase

		if not abyssalRayCanActHelper1(slot1) or not slot8 or not slot7 then
			if slot4.lancePhase then
				lanceExtension.drop(slot1)
			end

			slot4.active = nil
			slot4.lanceFresh = nil
			slot4.lanceLeft = nil

			return
		end

		if slot4.lancePhase == "extended" and slot8.name == "walk" then
			lanceExtension.drop(slot1, true)

			slot9 = nil
		end

		if not lanceExtension.canAct(slot1) then
			if slot9 == "extend" or slot9 == "retract" then
				lanceExtension.drop(slot1)
			end

			slot4.lanceFresh = nil
			slot4.active = slot4.lancePhase ~= nil or (slot4.lanceLeft or 0) > 0 or nil

			return
		end

		slot10 = lanceExtensionUpdateCastHelper1(slot4, slot5)

		if slot9 == "extend" or slot9 == "retract" then
			if slot8.name ~= (slot5.activeAnim or "attack2") then
				lanceExtension.drop(slot1, true)

				slot4.active = (slot4.lanceLeft or 0) > 0 or nil

				return
			end

			callOfTheDeadUpdateCastHelper1(slot1, slot2)

			slot11 = math.floor((slot8.t or 0) / slot10 + 1e-09)

			if slot11 < slot7.steps then
				lanceExtensionRetractHelper2(slot1, slot6, slot5, slot9 == "extend" and slot11 + 1 or slot7.steps - slot11, true)
			else
				lanceExtensionDropHelper1(slot1)

				slot4.lanceStep = nil

				if slot9 == "extend" then
					slot4.lanceWait = 0
					slot4.lanceFresh = nil
					slot4.lancePhase = "extended"
					slot4.lanceFullAt = require("src.game.combat").battle_speed.x1Now(slot0)

					if slot4.state == "active" then
						slot4.state = nil
					end

					lanceExtensionDropHelper2(slot1, slot5.swingAnim or "attack3", 1)
				else
					slot4.lancePhase = nil

					lanceExtensionDropHelper2(slot1, "idle", 1)
				end
			end

			slot4.active = true

			return
		end

		if slot9 == "extended" then
			slot11 = slot4.lanceSwing

			if not slot11 and slot8.name == (slot5.swingAnim or "attack3") then
				slot4.lanceSwing = nil
			end

			slot12 = lanceExtension.reaches(slot0, slot1, slot1.target, slot3, 0) or lanceExtension.reaches(slot0, slot1, slot1.target, slot3, lanceExtension.SLACK)
			slot4.lanceWait = (slot11 or slot4.lanceSwing) and 0 or (slot4.lanceWait or 0) + slot2

			if slot4.ready and slot12 then
				lanceExtension.cast(slot1, slot4, slot5)
			end

			if not slot4.lanceSwing then
				lanceExtensionDropHelper2(slot1, slot5.swingAnim or "attack3", 1)

				if (slot4.lanceLeft or 0) <= 0 or not slot12 or lanceExtension.WAIT < slot4.lanceWait then
					lanceExtension.retract(slot1, slot6, slot5, slot7)
				end
			end

			slot4.active = true

			return
		end

		slot11 = (slot4.lanceLeft or 0) > slot7.steps * slot10 + lanceExtension.SPARE

		if (slot4.ready or slot11) and slot8.name ~= "attack" and slot8.name ~= "attack2" and slot8.name ~= "attack3" and not slot1._pendingSpearHit and lanceExtension.reaches(slot0, slot1, slot1.target, slot3, -lanceExtension.SLACK - lanceExtension.DEPTH) then
			if slot4.ready then
				lanceExtension.cast(slot1, slot4, slot5)
			end

			slot4.lanceSwing = nil
			slot4.lancePhase = "extend"

			callOfTheDeadUpdateCastHelper1(slot1, slot2)
			lanceExtensionRetractHelper2(slot1, slot6, slot5, 1)
		end

		slot4.active = slot4.lancePhase ~= nil or (slot4.lanceLeft or 0) > 0 or nil
	end
	local function lanceExtensionUpdateCast(slot0, slot1, slot2, slot3)
		local slot4
		lanceExtensionUpdateCastHelper2(slot0, slot1, slot2, slot3)

		slot4 = slot1.skill

		if slot4.lancePhase ~= slot4.lanceSeen then
			slot4.lanceT = 0
			slot4.lanceSeen = slot4.lancePhase
		else
			slot4.lanceT = (slot4.lanceT or 0) + slot2
		end

		slot4.lanceAge = (slot4.lanceAge or 0) + slot2
	end
	lanceExtension.updateCast = lanceExtensionUpdateCast
	local function lanceExtensionThrust(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18, slot20, slot22, slot23, slot24, slot25, slot26
		slot3 = lanceExtension.runtime(slot1)
		slot4 = slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1)
		slot5 = slot4 and lanceExtension.composite(slot4, slot3)

		if not slot5 then
			return
		end

		slot6 = nil
		slot7 = ipairs
		slot9 = slot3.swingSkill or {}

		for slot10, slot11 in slot7(slot9) do
			if slot11 == (tonumber(slot3.hitFrame) or 4) then
				slot6 = slot5.skill[slot10]

				break
			end
		end

		slot7 = slot6 and slot5.line[slot6]

		if not slot7 then
			return
		end

		slot8 = require("src.game.projectiles").spellblade_vortex
		slot9, slot10 = slot8.spritePoint(slot0, slot1, slot4, 0, 0, false)
		slot11 = slot8.spritePoint(slot0, slot1, slot4, 1, 0, false)
		slot12, slot13 = slot8.spritePoint(slot0, slot1, slot4, slot7.x1 + 0.5, slot7.y1 + 0.5, false)
		slot14, slot15 = slot8.spritePoint(slot0, slot1, slot4, slot7.x0 + 0.5, slot7.y0 + 0.5, false)
		slot17 = slot1.skill
		slot18 = require("src.game.combat").battle_speed.x1Now(slot0)
		slot16 = {
			t = 0,
			kind = "lance_thrust",
			dur = lanceExtension.THRUST,
			style = slot3.style,
			owner = slot1,
			asset = slot4,
			index = slot6,
			x = slot12,
			y = slot13,
			hx = slot14,
			hy = slot15,
			bx = slot9,
			by = slot10,
			dir = slot9 > slot11 and -1 or 1,
			texel = math.max(1, math.abs(slot11 - slot9)),
			hits = {},
			gap = slot18 - (slot17 and math.max(slot17.lanceThrustAt or -9, slot17.lanceFullAt or -9) or -9)
		}

		if slot17 then
			slot17.lanceThrustAt = slot18
		end

		slot20 = ipairs
		slot22 = slot2 or {}

		for slot23, slot24 in slot20(slot22) do
			slot25, slot26 = slot8.targetPoint(slot0, slot24)
			slot16.hits[#slot16.hits + 1] = {
				x = slot25,
				y = slot26,
				first = slot23 == 1
			}
		end

		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot16

		return slot16
	end
	lanceExtension.thrust = lanceExtensionThrust
	local function lanceExtensionBasicAnimation(slot0, slot1)
		local slot2, slot3, slot4
		slot2 = slot0.skill
		slot3 = slot0._pendingSpearHit

		if not lanceExtension.extended(slot0) or not slot3 or not slot3.basicAttack or not not slot3.skillDamage then
			return slot1
		end

		slot3.frameGate = tonumber(lanceExtension.runtime(slot0).hitFrame) or 4
		slot3.lance = true
		slot2.lanceSwing = true

		return slot4.swingAnim or "attack3"
	end
	lanceExtension.basicAnimation = lanceExtensionBasicAnimation
	local function lanceExtensionFrameDuration(slot0, slot1, slot2)
		local slot3, slot4
		slot3 = slot0.skill
		slot4 = slot3 and slot3.lancePhase

		if slot4 == "extend" or slot4 == "retract" or (slot4 == "extended" and not slot3.lanceSwing) then
			return lanceExtension.HOLD, 1
		end

		return slot1, slot2
	end
	lanceExtension.frameDuration = lanceExtensionFrameDuration
	local function lanceExtensionOnAnimation(slot0, slot1, slot2)
		local slot3, slot4, slot6, slot7
		slot3 = slot1.skill
		slot4 = slot1.anim
		slot6 = lanceExtension.runtime(slot1).swingAnim or "attack3"

		if not lanceExtension.extended(slot1) or not slot4 or slot4.name ~= slot6 then
			return
		end

		slot7 = slot2 and slot2.animations and slot2.animations[slot6]

		if (slot4.frame or 1) > (slot7 and slot7.frames or 5) then
			slot4.t = 0
			slot4.frame = 1
			slot3.lanceSwing = nil
		end
	end
	lanceExtension.onAnimation = lanceExtensionOnAnimation
	local function lanceExtensionGuideRange(slot0, slot1)
		return lanceExtension.extended(slot0) and tonumber(lanceExtension.runtime(slot0).range) or slot1
	end
	lanceExtension.guideRange = lanceExtensionGuideRange
	local function lanceExtensionShare(slot0, slot1)
		local slot2
		slot2 = lanceExtension.runtime(slot0)

		if slot1 <= 1 then
			return tonumber(slot2.dmgMul) or 1.3
		end

		return tonumber(slot2.pierceDmgMul) or 0.6
	end
	lanceExtension.share = lanceExtensionShare
	local function lanceExtensionMute(slot0, slot1)
		if slot1 <= 1 then
			return nil
		end

		slot0.imprints = {}

		return {
			slot0.imprints
		}
	end
	lanceExtension.mute = lanceExtensionMute
	local function lanceExtensionUnmute(slot0, slot1)
		if slot1 then
			slot0.imprints = slot1[1]
		end
	end
	lanceExtension.unmute = lanceExtensionUnmute
end

do -- spriteBasicMask
	spriteBasicMask = {}
	local spriteBasicMaskWeakA = setmetatable({}, { __mode = "k" })
	local function spriteBasicMaskReferenceHelper1(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot15, slot19, slot20, slot21, slot22, slot23
		slot3 = slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1)
		slot4 = slot3 and slot3.quads and slot3.quads.attack

		if not slot4 or not slot4[slot2] or not slot3.imageData then
			return nil
		end

		if not spriteBasicMaskWeakA[slot3] then
			spriteBasicMaskWeakA[slot3] = {}
		end

		if not slot6[slot5] then
			slot8, slot9, slot10, slot11 = slot5.getViewport(slot5)
			slot7 = {}

			for slot15 = 0, slot11 - 1 do
				for slot19 = 0, slot10 - 1 do
					slot20, slot21, slot22, slot23 = slot3.imageData:getPixel(slot8 + slot19, slot9 + slot15)

					if slot23 > 0 then
						slot7[#slot7 + 1] = {
							slot19,
							slot15
						}
					end
				end
			end

			slot6[slot5] = slot7
		end

		return slot3, slot7
	end
	local function spriteBasicMaskReferenceHelper2(slot0, slot1, slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9)
		local slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18
		if not slot5 then
			slot5, slot6 = spriteBasicMaskReferenceHelper1(slot0, slot1, slot3)
		end

		if not slot5 then
			return false
		end

		slot10 = require("src.game.projectiles").spellblade_vortex
		slot11 = slot10.targetCover(slot0, slot2)

		if not slot11 or slot11.ux == 0 or slot11.uy == 0 then
			return false
		end

		if slot7 then
			slot12 = slot0:getUnitAssetForEnemy(slot2)
			slot13 = slot12 and slot12.quads and slot12.quads[slot7]
			slot14 = slot13 and slot13[slot8 or 1]

			if not slot14 then
				return false
			end

			slot15, slot16, slot17, slot18 = slot14:getViewport()
			slot11.qh = slot18
			slot11.qw = slot17
			slot11.qy = slot16
			slot11.qx = slot15
		end

		if slot9 then
			slot12 = slot0:getUnitAssetForEnemy(slot2)
			slot11.ox, slot11.oy = slot10.spritePoint(slot0, slot2, slot12, 0, 0, true, true)
			slot13, slot14 = slot10.spritePoint(slot0, slot2, slot12, 1, 1, true, true)
			slot15 = slot13 - slot11.ox
			slot16 = slot14 - slot11.oy
			slot11.uy = slot16
			slot11.ux = slot15
		end

		slot12, slot13 = slot10.spritePoint(slot0, slot1, slot5, 0, 0, false, slot9)
		slot14, slot15 = slot10.spritePoint(slot0, slot1, slot5, 1, 1, false, slot9)

		if not slot9 then
			slot16 = require("src.game.combat").wasteland_camel.seatLift(slot1)
			slot13 = slot13 + slot16
			slot15 = slot15 + slot16
		end

		slot16 = slot14 - slot12
		slot17 = slot15 - slot13

		if slot16 == 0 or slot17 == 0 then
			return false
		end

		slot18 = (slot4 or 0) * (slot16 >= 0 and 1 or -1)
		slot12 = slot12 + slot18

		return true, slot6, slot11, slot12, slot13, slot16, slot17
	end
	local function spriteBasicMaskReferenceHelper3(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot22, slot26, slot27, slot28, slot29, slot30
		for slot9, slot10 in ipairs(slot0) do
			slot12 = (slot2 + (slot10[1] + 1) * slot4 - slot1.ox) / slot1.ux
			slot11 = (slot2 + slot10[1] * slot4 - slot1.ox) / slot1.ux
			slot14 = (slot3 + (slot10[2] + 1) * slot5 - slot1.oy) / slot1.uy
			slot13 = (slot3 + slot10[2] * slot5 - slot1.oy) / slot1.uy
			slot15 = math.max(0, math.floor(math.min(slot11, slot12) + 1e-09))
			slot16 = math.min(slot1.qw - 1, math.ceil(math.max(slot11, slot12) - 1e-09) - 1)
			slot22 = math.min(slot13, slot14) + 1e-09

			for slot22 = math.max(0, math.floor(slot22)), math.min(slot1.qh - 1, math.ceil(math.max(slot13, slot14) - 1e-09) - 1) do
				for slot26 = slot15, slot16 do
					slot27, slot28, slot29, slot30 = slot1.data:getPixel(slot1.qx + slot26, slot1.qy + slot22)

					if slot30 > 0 then
						return true
					end
				end
			end
		end

		return false
	end
	local spriteBasicMaskWeakB = setmetatable({}, { __mode = "k" })
	local function spriteBasicMaskTouchesHelper1(slot0)
		local slot1, slot2, slot3, slot4, slot5, slot9, slot10, slot11, slot12
		if spriteBasicMaskWeakB[slot0] then
			return slot1
		end

		slot1 = {}
		slot2 = 0
		slot3, slot4, slot5 = nil

		for slot9, slot10 in ipairs(slot0) do
			slot11 = slot10[1]
			slot12 = slot10[2]

			if slot3 ~= nil and slot12 == slot3 and slot11 == slot5 + 1 then
				slot5 = slot11
			else
				if slot3 ~= nil then
					slot1[slot2 + 3] = slot5
					slot1[slot2 + 2] = slot4
					slot1[slot2 + 1] = slot3
					slot2 = slot2 + 3
				end

				slot5 = slot11
				slot4 = slot11
				slot3 = slot12
			end
		end

		if slot3 ~= nil then
			slot1[slot2 + 3] = slot5
			slot1[slot2 + 2] = slot4
			slot1[slot2 + 1] = slot3
		end

		spriteBasicMaskWeakB[slot0] = slot1

		return slot1
	end
	local spriteBasicMaskWeakC = setmetatable({}, { __mode = "k" })
	local function spriteBasicMaskTouchesHelper2(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot17, slot18, slot19, slot23, slot24, slot25, slot26, slot27, slot28
		if type(slot0) ~= "userdata" or type(slot1) ~= "number" or type(slot2) ~= "number" or type(slot3) ~= "number" or type(slot4) ~= "number" then
			return nil
		end

		if slot3 < 1 or slot4 < 1 or slot3 >= 1024 or slot4 >= 1024 or slot1 < 0 or slot2 < 0 or slot1 >= 16384 or slot2 >= 16384 or slot1 % 1 ~= 0 or slot2 % 1 ~= 0 or slot3 % 1 ~= 0 or slot4 % 1 ~= 0 then
			return nil
		end

		if not spriteBasicMaskWeakC[slot0] then
			spriteBasicMaskWeakC[slot0] = {}
		end

		if slot5[((slot2 * 16384 + slot1) * 1024 + slot3) * 1024 + slot4] == nil then
			slot7 = false
			slot8, slot9 = slot0.getDimensions(slot0)

			if slot8 >= slot1 + slot3 and slot9 >= slot2 + slot4 then
				slot10, slot11 = pcall(require, "ffi")
				slot7 = (slot10 or {}) and slot11.new("uint16_t[?]", slot4 * (slot3 + 1))
				slot13 = slot10 and slot0.getFFIPointer and slot0.getFormat and slot0:getFormat() == "rgba8" and slot11.cast("const uint8_t*", slot0:getFFIPointer()) or nil

				for slot17 = 0, slot4 - 1 do
					slot18 = 0
					slot7[slot17 * slot12] = 0

					for slot23 = 0, slot3 - 1 do
						slot24 = nil

						if not slot13 then
							slot25, slot26, slot27, slot28 = slot0:getPixel(slot1 + slot23, slot2 + slot17)
							slot24 = slot28 > 0
						else
							slot24 = slot13[((slot2 + slot17) * slot8 + slot1 + slot23) * 4 + 3] > 0
						end

						if slot24 then
							slot18 = slot18 + 1
						end

						slot7[slot19 + slot23 + 1] = slot18
					end
				end
			end

			slot5[slot6] = slot7
		end

		return slot7 or nil
	end
	local function spriteBasicMaskTouchesHelper3(slot0)
		return slot0 == slot0 and slot0 > -1000000000000.0 and slot0 < 1000000000000.0
	end
	local function spriteBasicMaskTouchesHelper4(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18, slot19, slot20, slot24, slot25, slot26, slot27, slot28, slot29, slot33, slot34
		slot7 = slot2.ox
		slot8 = slot2.oy
		slot9 = slot2.ux
		slot10 = slot2.uy
		slot12 = slot2.qh
		slot13 = slot2.qw + 1
		slot14 = math.floor
		slot15 = math.ceil
		slot16 = math.min
		slot17 = math.max
		slot18, slot19, slot20 = nil

		for slot24 = 1, #slot0, 3 do
			if slot0[slot24] ~= slot18 then
				slot18 = slot25
				slot27 = (slot4 + (slot25 + 1) * slot6 - slot8) / slot10
				slot26 = (slot4 + slot25 * slot6 - slot8) / slot10
				slot19 = slot17(0, slot14(slot16(slot26, slot27) + 1e-09))
				slot20 = slot16(slot12 - 1, slot15(slot17(slot26, slot27) - 1e-09) - 1)
			end

			if slot19 <= slot20 then
				slot27 = (slot3 + (slot0[slot24 + 2] + 1) * slot5 - slot7) / slot9
				slot26 = (slot3 + slot0[slot24 + 1] * slot5 - slot7) / slot9

				if slot17(0, slot14(slot16(slot26, slot27) + 1e-09)) <= slot16(slot11 - 1, slot15(slot17(slot26, slot27) - 1e-09) - 1) then
					for slot33 = slot19, slot20 do
						slot34 = slot33 * slot13

						if slot1[slot34 + slot29 + 1] - slot1[slot34 + slot28] > 0 then
							return true
						end
					end
				end
			end
		end

		return false
	end
	local function spriteBasicMaskTouches(slot0, slot1, slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9)
		local slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17
		slot10, slot11, slot12, slot13, slot14, slot15, slot16 = spriteBasicMaskReferenceHelper2(slot0, slot1, slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9)

		if not slot10 then
			return false
		end

		if type(slot11) == "table" and spriteBasicMaskTouchesHelper3(slot13) and spriteBasicMaskTouchesHelper3(slot14) and spriteBasicMaskTouchesHelper3(slot15) and spriteBasicMaskTouchesHelper3(slot16) and spriteBasicMaskTouchesHelper3(slot12.ox) and spriteBasicMaskTouchesHelper3(slot12.oy) and spriteBasicMaskTouchesHelper3(slot12.ux) and spriteBasicMaskTouchesHelper3(slot12.uy) and math.abs(slot15) >= math.abs(slot12.ux) * 0.001 and math.abs(slot16) >= math.abs(slot12.uy) * 0.001 and spriteBasicMaskTouchesHelper2(slot12.data, slot12.qx, slot12.qy, slot12.qw, slot12.qh) then
			spriteBasicMask.byRuns = (spriteBasicMask.byRuns or 0) + 1

			return spriteBasicMaskTouchesHelper4(spriteBasicMaskTouchesHelper1(slot11), slot17, slot12, slot13, slot14, slot15, slot16)
		end

		return spriteBasicMaskReferenceHelper3(slot11, slot12, slot13, slot14, slot15, slot16)
	end
	spriteBasicMask.touches = spriteBasicMaskTouches
	local function spriteBasicMaskReference(slot0, slot1, slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9)
		local slot10, slot11, slot12, slot13, slot14, slot15, slot16
		slot10, slot11, slot12, slot13, slot14, slot15, slot16 = spriteBasicMaskReferenceHelper2(slot0, slot1, slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9)

		if not slot10 then
			return false
		end

		return spriteBasicMaskReferenceHelper3(slot11, slot12, slot13, slot14, slot15, slot16)
	end
	spriteBasicMask.reference = spriteBasicMaskReference
end

do -- prismSpearBasic
	prismSpearBasic = { frame = 4 }
	local function prismSpearBasicLimit(slot0)
		local slot4, slot5, slot6
		if not slot0 or slot0.sym ~= "S" then
			return nil
		end

		for slot4, slot5 in ipairs({
			"subclass",
			"subclassName",
			"subclassKey"
		}) do
			slot6 = slot0[slot5]

			if (slot0.rank or 1) == 2 and (slot6 == "창술사" or slot6 == "Spear Adept" or slot6 == "창술사 (Spear Adept)") then
				return 2
			end

			if (slot0.rank or 1) == 3 and (slot6 == "랜스마스터" or slot6 == "Lance Master" or slot6 == "랜스마스터 (Lance Master)") then
				return 3
			end
		end
	end
	prismSpearBasic.limit = prismSpearBasicLimit
	local function prismSpearBasicTouches(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6
		if slot4 == nil then
			slot4 = require("src.game.awakening").rangeBonus(slot0, slot1, slot2, false)
		end

		if slot3 == "lance" or slot3 == nil and lanceExtension.extended(slot1) then
			if lanceExtension.composite(slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1), lanceExtension.runtime(slot1)) and slot6.hit[1] then
				return spriteBasicMask.touches(slot0, slot1, slot2, prismSpearBasic.frame, slot4, slot5, slot6.hit)
			end

			if slot3 == "lance" then
				return false
			end
		end

		return spriteBasicMask.touches(slot0, slot1, slot2, prismSpearBasic.frame, slot4)
	end
	prismSpearBasic.touches = prismSpearBasicTouches
	local function prismSpearBasicTargets(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot10, slot12, slot13, slot14
		if not prismSpearBasic.limit(slot1) then
			return {}
		end

		if slot5 == "lance" then
			slot6 = tonumber(lanceExtension.runtime(slot1).maxTargets) or slot6
		end

		slot7 = {}
		slot8 = {}
		slot9 = (slot1.facing or 1) < 0 and -1 or 1
		slot10 = ipairs
		slot12 = slot0.enemies or {}

		for slot13, slot14 in slot10(slot12) do
			if not slot8[slot14] and slot14.alive and (not slot3 or slot3(slot14, slot1, slot0)) and ((slot14.x or 0) - (slot1.x or 0)) * slot9 >= 0 and (not slot4 or slot4(slot1, slot14)) and require("src.game.combat").stage6_rift.targetAllowed(slot0, slot1, slot14) and prismSpearBasic.touches(slot0, slot1, slot14, slot5) then
				slot8[slot14] = true
				slot7[#slot7 + 1] = {
					target = slot14,
					distance = math.abs((slot14.x or 0) - (slot1.x or 0)),
					order = slot13
				}
			end
		end

		table.sort(slot7, function (slot0, slot1)
			if slot0.target == prismSpearBasic ~= (slot1.target == prismSpearBasic) then
				return slot0.target == prismSpearBasic
			end

			if slot0.distance ~= slot1.distance then
				return slot0.distance < slot1.distance
			end

			return slot0.order < slot1.order
		end)

		slot10 = {}
		slot14 = slot6

		for slot14 = 1, math.min(slot14, #slot7) do
			slot10[slot14] = slot7[slot14].target
		end

		return slot10
	end
	prismSpearBasic.targets = prismSpearBasicTargets
end

do -- angelBasic
	angelBasic = { contactSlack = 5, frame = 3, minimumGap = 5, gap = 8 }
	local angelBasicLimitFrames = { ["\237\140\140\235\169\184\236\157\152 \236\178\156\236\130\172 (Angel of Ruin)"] = 3, ["Angel of Ruin"] = 3, ["\237\140\140\235\169\184\236\157\152 \236\178\156\236\130\172"] = 3, ["\237\131\128\235\157\189\236\178\156\236\130\172 (Fallen Angel)"] = 2, ["Fallen Angel"] = 2, ["\237\131\128\235\157\189\236\178\156\236\130\172"] = 2 }
	local function angelBasicLimit(slot0)
		if slot0 and slot0.sym == "D" then
			return angelBasicLimitFrames[slot0.subclass] or angelBasicLimitFrames[slot0.subclassName] or angelBasicLimitFrames[slot0.subclassKey]
		end
	end
	angelBasic.limit = angelBasicLimit
	local angelBasicMatchKinds = { ["\235\143\132\235\175\184\235\139\136\236\152\168 (Dominion)"] = true, Dominion = true, ["\235\143\132\235\175\184\235\139\136\236\152\168"] = true, ["\235\140\128\236\178\156\236\130\172 (Archangel)"] = true, Archangel = true, ["\235\140\128\236\178\156\236\130\172"] = true, ["\236\178\156\236\130\172 (Angel)"] = true, Angel = true, ["\236\178\156\236\130\172"] = true }
	local function angelBasicMatches(slot0)
		return slot0 and slot0.sym == "D" and angelBasic.limit(slot0) == nil and (angelBasicMatchKinds[slot0.subclass] or angelBasicMatchKinds[slot0.subclassName] or angelBasicMatchKinds[slot0.subclassKey]) or false
	end
	angelBasic.matches = angelBasicMatches
	local function angelBasicApproachStepHelper1(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot9
		slot3 = slot2 and slot0:getUnitAssetForEnemy(slot1) or slot0:getUnitAssetForAlly(slot1)
		slot4 = slot3 and (slot3.bodyBounds or slot3.bounds and slot3.bounds.idle and slot3.bounds.idle[1])

		if slot4 then
			slot5 = require("src.game.projectiles").spellblade_vortex
			slot6, slot7 = slot5.spritePoint(slot0, slot1, slot3, slot4.x, slot4.y, slot2, true)
			slot8, slot9 = slot5.spritePoint(slot0, slot1, slot3, slot4.x + slot4.w, slot4.y + slot4.h, slot2, true)

			return math.min(slot6, slot8), math.min(slot7, slot9), math.max(slot6, slot8), math.max(slot7, slot9)
		end

		slot5 = slot1._bodyColX or slot1.colX
		slot6 = slot1._bodyColY or slot1.colY
		slot7 = slot1._bodyColW or slot1.colW
		slot8 = slot1._bodyColH or slot1.colH

		if slot5 and slot6 and slot7 and slot8 then
			return slot5, slot6, slot5 + slot7, slot6 + slot8
		end
	end
	local function angelBasicCloseEnough(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10
		if not slot1 or not slot2 then
			return false
		end

		slot3, slot4, slot5, slot6 = angelBasicApproachStepHelper1(slot0, slot1, false)
		slot7, slot8, slot9, slot10 = angelBasicApproachStepHelper1(slot0, slot2, true)

		return slot3 ~= nil and slot7 ~= nil and math.max(slot3, slot7) <= math.min(slot5, slot9) + angelBasic.gap and math.max(slot4, slot8) <= math.min(slot6, slot10)
	end
	angelBasic.closeEnough = angelBasicCloseEnough
	local function angelBasicApproachStep(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10, slot11
		if not angelBasic.matches(slot1) then
			return slot3, slot4
		end

		slot5, slot6, slot7 = angelBasicApproachStepHelper1(slot0, slot1, false)
		slot8, slot9, slot10 = angelBasicApproachStepHelper1(slot0, slot2, true)

		if not slot5 or not slot8 then
			return slot3, slot4
		end

		slot11 = math.max(0, math.max(slot5, slot8) - math.min(slot7, slot10) - angelBasic.minimumGap)

		return math.max(-slot11, math.min(slot11, slot3)), slot4
	end
	angelBasic.approachStep = angelBasicApproachStep
	local function angelBasicSlack(slot0, slot1)
		local slot2, slot3, slot4, slot5
		slot2 = slot0:getUnitAssetForAlly(slot1)

		if not slot2 then
			return angelBasic.contactSlack
		end

		slot3 = require("src.game.projectiles").spellblade_vortex
		slot4 = slot3.spritePoint(slot0, slot1, slot2, 0, 0, false)
		slot5 = slot3.spritePoint(slot0, slot1, slot2, 1, 0, false)

		return angelBasic.contactSlack * math.abs(slot5 - slot4)
	end
	angelBasic.slack = angelBasicSlack
	local function angelBasicTouches(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8
		slot6 = slot1._attackFacing or slot1.facing or 1
		slot6 = slot6 >= 0 and 1 or -1

		if ((slot2.x or 0) - (slot1.x or 0)) * slot6 < 0 then
			return false
		end

		slot7 = slot0.getUnitAssetForEnemy(slot0, slot2)

		if not slot7 or not slot7.imageData then
			return not angelBasic.limit(slot1) and angelBasic.closeEnough(slot0, slot1, slot2)
		end

		return spriteBasicMask.touches(slot0, slot1, slot2, angelBasic.frame, nil, nil, nil, slot3, slot4, slot5) or spriteBasicMask.touches(slot0, slot1, slot2, angelBasic.frame, angelBasic.slack(slot0, slot1), nil, nil, slot3, slot4, slot5)
	end
	angelBasic.touches = angelBasicTouches
	local function angelBasicCanStart(slot0, slot1, slot2)
		local slot3, slot4
		if not angelBasic.closeEnough(slot0, slot1, slot2) then
			return false
		end

		slot3 = slot0.getUnitAssetForEnemy(slot0, slot2)

		if not slot3 or not slot3.imageData then
			return not angelBasic.limit(slot1)
		end

		if not angelBasic.touches(slot0, slot1, slot2, nil, nil, true) then
			return false
		end

		for slot4 in ipairs(slot3.quads and slot3.quads.idle or {}) do
			if not angelBasic.touches(slot0, slot1, slot2, "idle", slot4, true) then
				return false
			end
		end

		return true
	end
	angelBasic.canStart = angelBasicCanStart
	local function angelBasicTargets(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot9, slot10, slot11
		if not (angelBasic.limit(slot1) or angelBasic.matches(slot1) and 1) then
			return {}
		end

		slot5 = {}
		slot6 = {}
		slot7 = ipairs
		slot9 = slot0.enemies or {}

		for slot10, slot11 in slot7(slot9) do
			if not slot6[slot11] and slot11.alive and not slot11.dying and (slot11.hp or 0) > 0 and (not slot3 or slot3(slot11, slot1, slot0)) and require("src.game.combat").stage6_rift.targetAllowed(slot0, slot1, slot11) and angelBasic.touches(slot0, slot1, slot11) then
				slot6[slot11] = true
				slot5[#slot5 + 1] = {
					target = slot11,
					distance = math.abs((slot11.x or 0) - (slot1.x or 0)),
					order = slot10
				}
			end
		end

		table.sort(slot5, function (slot0, slot1)
			if slot0.target == angelBasic ~= (slot1.target == angelBasic) then
				return slot0.target == angelBasic
			end

			if slot0.distance ~= slot1.distance then
				return slot0.distance < slot1.distance
			end

			return slot0.order < slot1.order
		end)

		slot7 = {}
		slot11 = slot4

		for slot11 = 1, math.min(slot11, #slot5) do
			slot7[slot11] = slot5[slot11].target
		end

		return slot7
	end
	angelBasic.targets = angelBasicTargets
end

do -- fallenWings
	fallenWings = { OUT = 0.6, ASPD = 0.4, BURST = 0.9, HALF = 0.5, IN = 0.7 }
	local fallenWingsAngelKinds = { ["\236\178\156\236\130\172 (Angel)"] = true, Angel = true, ["\236\178\156\236\130\172"] = true }
	local function fallenWingsMatches(slot0)
		return type(slot0) == "table" and slot0.side ~= "enemy" and (tonumber(slot0.rank or slot0.star) or 1) == 1 and (fallenWingsAngelKinds[slot0.subclass] or fallenWingsAngelKinds[slot0.subclassKey] or fallenWingsAngelKinds[slot0.subclassName]) == true
	end
	fallenWings.matches = fallenWingsMatches
	local function fallenWingsUpdate(slot0, slot1, slot2)
		local slot3, slot4, slot5
		if not fallenWings.matches(slot1) then
			if rawget(slot1, "_fallenWings") or rawget(slot1, "_fallenWingsASPD") then
				slot1._fallenWingsASPD = nil
				slot1._fallenWings = nil
			end

			return
		end

		slot3 = tonumber(slot1.maxhp) or 0
		slot4 = slot3 > 0 and (tonumber(slot1.hp) or 0) <= slot3 * fallenWings.HALF

		if not slot1._fallenWings then
			slot1._fallenWings = {
				k = 0
			}
		end

		if slot4 and not slot5.on then
			slot5.burstT = 0
		end

		slot5.on = slot4
		slot1._fallenWingsASPD = slot4 and fallenWings.ASPD or nil
		slot5.k = math.max(0, math.min(1, slot5.k + (slot4 and slot2 / fallenWings.IN or -slot2 / fallenWings.OUT)))

		if slot5.burstT then
			slot5.burstT = slot5.burstT + slot2

			if fallenWings.BURST < slot5.burstT then
				slot5.burstT = nil
			end
		end
	end
	fallenWings.update = fallenWingsUpdate
end

do -- heavensJudgment
	heavensJudgment = { LINGER = 2 }
	heavensJudgment.canAct = chainSpear.canAct
	local function bramblePrisonCageableHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0
	end
	local function heavensJudgmentRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	heavensJudgment.runtime = heavensJudgmentRuntime
	local function heavensJudgmentAnim(slot0)
		return slot0.skill and slot0.skill.activeAnim or heavensJudgment.runtime(slot0).activeAnim or "attack2"
	end
	heavensJudgment.anim = heavensJudgmentAnim
	local function heavensJudgmentMatches(slot0)
		return slot0 ~= nil and slot0.skill ~= nil and slot0.skill.kind == "HeavensJudgment"
	end
	heavensJudgment.matches = heavensJudgmentMatches
	local function heavensJudgmentState(slot0)
		local slot1
		slot1 = rawget(slot0, "_heavensJudgment")

		if not slot1 then
			slot1 = {
				stage = 0
			}
			slot0._heavensJudgment = slot1
		end

		return slot1
	end
	heavensJudgment.state = heavensJudgmentState
	local function heavensJudgmentStageFor(slot0, slot1)
		local slot2, slot3
		slot2 = heavensJudgment.state(slot0)
		slot3 = #(heavensJudgment.runtime(slot0).dmgMul or {
			4,
			5.5,
			7
		})

		if slot2.last == slot1 and bramblePrisonCageableHelper1(slot1) then
			return math.min(slot3, (slot2.stage or 0) + 1)
		end

		return 1
	end
	heavensJudgment.stageFor = heavensJudgmentStageFor
	local function heavensJudgmentPick(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot12, slot13, slot14, slot15
		slot3 = slot3 or slot0._awakeningMetric
		slot4 = tonumber(heavensJudgment.runtime(slot1).range) or 150

		slot5 = function(slot0)
			return heavensJudgment and heavensJudgment(bramblePrisonCageableHelper1, slot0) or ((slot0.x or 0) - (bramblePrisonCageableHelper1.x or 0))^2 + ((slot0.y or 0) - (bramblePrisonCageableHelper1.y or 0))^2
		end

		slot6 = function(slot0)
			-- [?] ljd artifact: uvN below are unbound placeholder names for this closure's real upvalues (enclosing-function locals in the original bytecode); the closure is only invoked via cross-module callbacks (e.g. awakening.skillTargets), so the harness cannot observe the captures.
			return heavensJudgment(slot0) and (not bramblePrisonCageableHelper1 or bramblePrisonCageableHelper1(slot0, uv2, uv3)) and (not _G.__slotStage6RiftTargetAllowed or _G.__slotStage6RiftTargetAllowed(uv3, uv2, slot0))
		end

		if heavensJudgment.state(slot1).last and slot6(slot7) and slot5(slot7) <= slot4 * slot4 then
			return slot7
		end

		slot8, slot9 = nil
		slot10 = ipairs
		slot12 = slot0.enemies or {}

		for slot13, slot14 in slot10(slot12) do
			if slot6(slot14) and slot5(slot14) <= slot4 * slot4 and (not slot8 or slot15 < slot9) then
				slot9 = slot15
				slot8 = slot14
			end
		end

		return slot8
	end
	heavensJudgment.pick = heavensJudgmentPick
	local function heavensJudgmentFinish(slot0)
		local slot1
		slot1 = slot0.skill

		if slot1 then
			slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
			slot1.judgeCast = nil
			slot1.active = false
			slot1.state = nil
		end

		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
	end
	heavensJudgment.finish = heavensJudgmentFinish
	local function heavensJudgmentUpdateCastHelper1(slot0, slot1, slot2)
		local slot4
		slot4 = {
			t = 0,
			_spellEchoSeen = false,
			kind = "heavens_judgment",
			dur = math.huge,
			owner = slot1,
			target = slot2,
			style = heavensJudgment.runtime(slot1).style,
			stage = heavensJudgment.stageFor(slot1, slot2),
			seed = math.floor((slot1.x or 0) * 3 + (slot1.y or 0) * 7) % 89
		}
		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot4

		heavensJudgment.place(slot0, slot4)

		return slot4
	end
	local function heavensJudgmentUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8
		slot5 = slot1.skill

		if not heavensJudgment.canAct(slot1) then
			if slot5.judgeCast then
				heavensJudgment.finish(slot1)
			end

			return
		end

		slot6 = heavensJudgment.anim(slot1)

		if slot5.judgeCast then
			if not slot1.anim or slot1.anim.name ~= slot6 then
				heavensJudgment.finish(slot1)

				return
			end

			slot1._suppressAttack = true
			slot1._casting = true
			slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
			slot1._forceAnim = slot6

			return
		end

		slot5.cdT = math.min(slot5.cd or 8, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 8) then
			return
		end

		slot5.ready = true

		if not (slot1.anim and heavensJudgment.pick(slot0, slot1, slot3, slot4)) then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot5.judgeCast = {
			struck = false,
			target = slot7
		}
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingDuelistHit = nil
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot2 + 0.1)
		slot1._forceAnim = slot6
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.frame = 1
		slot1.anim.name = slot6
		slot1.anim._desynced = true
		slot8 = (slot7.x or 0) >= (slot1.x or 0) and 1 or -1
		slot1._attackFacing = slot8
		slot1.facing = slot8
		slot5.judgeCast.fx = heavensJudgmentUpdateCastHelper1(slot0, slot1, slot7)
	end
	heavensJudgment.updateCast = heavensJudgmentUpdateCast
	local function heavensJudgmentFrameDuration(slot0, slot1, slot2)
		local slot3
		slot3 = slot0.skill

		if slot3 and slot3.judgeCast and slot0.anim and slot0.anim.name == heavensJudgment.anim(slot0) then
			return tonumber(slot3.animationSpeed) or tonumber(heavensJudgment.runtime(slot0).animationSpeed) or 0.09, 1
		end

		return slot1, slot2
	end
	heavensJudgment.frameDuration = heavensJudgmentFrameDuration
	local function heavensJudgmentOnAnimation(slot0, slot1, slot2, slot3, slot4, slot5, slot6)
		local slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16
		slot7 = slot1.skill
		slot8 = slot7 and slot7.judgeCast

		if not slot8 then
			return
		end

		slot9 = heavensJudgment.anim(slot1)

		if not heavensJudgment.canAct(slot1) or not slot1.anim or slot1.anim.name ~= slot9 then
			heavensJudgment.finish(slot1)

			return
		end

		slot11 = tonumber(heavensJudgment.runtime(slot1).releaseFrame) or 6

		if not slot8.struck and slot11 <= (slot1.anim.frame or 1) then
			slot1.anim.t = 0
			slot1.anim.frame = slot11
			slot8.struck = true
			slot13 = slot8.fx

			if not bramblePrisonCageableHelper1(slot8.target) or slot4 and not slot4(slot12, slot1, slot0) then
				slot12 = heavensJudgment.pick(slot0, slot1, slot4, slot5)

				if slot13 then
					slot13.target = slot12

					if slot12 then
						slot13.stage = heavensJudgment.stageFor(slot1, slot12)
					end
				end
			end

			if not slot12 then
				if slot13 then
					slot13.releaseT = slot13.t or 0
					slot13.missed = true
				end

				return
			end

			slot14 = heavensJudgment.state(slot1)
			slot14.stage = heavensJudgment.stageFor(slot1, slot12)
			slot14.last = slot12
			slot16 = (slot10.dmgMul or {
				4,
				5.5,
				7
			})[slot15] or 4

			if slot13 then
				slot13.target = slot12
				slot13.releaseT = slot13.t or 0
				slot13.stage = slot15

				heavensJudgment.place(slot0, slot13)
			end

			if slot6 then
				slot6(slot12, (slot3 or 0) * slot16, slot1, nil, {
					battleSkillDamage = true,
					basicAttack = false,
					heavensJudgment = slot15
				})
			end

			require("src.game.awakening").judgmentExtra(slot0, slot1, slot12, slot3)

			return
		end

		slot12 = slot2 and slot2.animations and slot2.animations[slot9]

		if (slot1.anim.frame or 1) > (slot12 and slot12.frames or 9) then
			heavensJudgment.finish(slot1)
		end
	end
	heavensJudgment.onAnimation = heavensJudgmentOnAnimation
	local function heavensJudgmentPlace(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15
		slot2 = slot1.owner

		if bramblePrisonCageableHelper1(slot1.owner) then
			slot3 = require("src.game.unit_abilities").dimensional_duel.pose(slot0, slot2, false)
			slot1.a = {
				x = slot3.footX,
				y = slot3.footY,
				pose = slot3.quad and slot3 or nil,
				frame = slot2.anim and slot2.anim.name == heavensJudgment.anim(slot2) and slot2.anim.frame or nil
			}
			slot4 = require("src.ui.widgets").sprite_anchor.idleMark
			slot5, slot6 = slot4(slot0, slot2, 1)
			slot7, slot8 = slot4(slot0, slot2, 0)

			if slot5 then
				slot1.a.top = slot8
				slot1.a.feet = slot6
				slot1.a.mx = require("src.game.unit_abilities").rupturing_descent.bodyX(slot0, slot2) or slot5
			end
		elseif slot1.a then
			slot1.a.gone = true
		end

		slot3 = slot1.target

		if slot3 and (slot3.alive or not slot1.b) then
			slot4 = slot3.x or 0
			slot5 = (slot3.y or 0) + 16

			if slot0.entityGroundPoint then
				slot4, slot5 = slot0.entityGroundPoint(slot0, slot3)
			end

			slot6 = 20
			slot7 = require("src.game.projectiles").spellblade_vortex

			if slot7.targetCover then
				slot8 = slot7.targetCover(slot0, slot3)
			end

			if slot8 and slot8.half then
				slot6 = slot8.half
			end

			slot9 = slot4
			slot10 = slot5 - slot6

			if slot7.targetPoint then
				slot9 = slot7.targetPoint(slot0, slot3)
			end

			slot1.b = {
				x = slot4,
				half = slot6,
				cx = slot9
			}
			slot11 = require("src.ui.widgets").sprite_anchor.idleMark
			slot12, slot13 = slot11(slot0, slot3, 1)
			slot14, slot15 = slot11(slot0, slot3, 0.5)

			if slot12 then
				slot1.b.cy = slot15
				slot1.b.y = slot13
				slot1.b.cx = slot12
				slot1.b.x = slot12
			end
		end
	end
	heavensJudgment.place = heavensJudgmentPlace
	local function heavensJudgmentTrack(slot0, slot1)
		local slot2, slot3
		slot2 = slot1.t or 0
		slot3 = slot1.owner and slot1.owner.skill

		if not slot1.releaseT and (not slot3 or not slot3.judgeCast or slot3.judgeCast.fx ~= slot1) then
			slot1.missed = true
			slot1.releaseT = slot2
		end

		if not slot1.releaseT or slot2 - slot1.releaseT < 0.5 then
			heavensJudgment.place(slot0, slot1)
		end

		if slot1.releaseT and heavensJudgment.LINGER < slot2 - slot1.releaseT then
			slot1.finished = true
		end
	end
	heavensJudgment.track = heavensJudgmentTrack
	local function heavensJudgmentEndBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if heavensJudgment.matches(slot5) and slot5.skill.judgeCast then
				heavensJudgment.finish(slot5)
			end

			slot5._heavensJudgment = nil
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "heavens_judgment" then
				slot5.finished = true
			end
		end
	end
	heavensJudgment.endBattle = heavensJudgmentEndBattle
end

do -- rupturingDescent
	rupturingDescent = { GAP = 4, ECHO_R = 30, BAND = 9, SWEEP = 0.22, FLAT = 0.42, HEIGHT = 58, ECHO_T = 0.42, REACH = 30, LINGER = 1.9, ECHO_DELAY = 0.14 }
	rupturingDescent.STEPS = { 0.13, 0.52, 0.26, 0.18, 0.18, 0.18, 0.18, 0.09, 0.09, 0.39, 0.16, 0.16 }
	rupturingDescent.T = {}
	local stepTotal = 0
	for i, step in ipairs(rupturingDescent.STEPS) do
		if i == 3 then rupturingDescent.T.rise = stepTotal end
		if i == 4 then rupturingDescent.T.air = stepTotal end
		if i == 8 then rupturingDescent.T.fall = stepTotal end
		if i == 10 then rupturingDescent.T.slam = stepTotal end
		stepTotal = stepTotal + step
	end
	rupturingDescent.T.total = stepTotal
	rupturingDescent.canAct = chainSpear.canAct
	local function corpseSlamImpactHelper1(slot0)
		return slot0 and slot0.alive and not slot0.dying and (slot0.hp or 0) > 0 and not slot0._venomMawSwallowed
	end
	local function rupturingDescentAdvanceHelper2(slot0)
		slot0 = math.max(0, math.min(1, slot0))

		return slot0 * slot0 * (3 - 2 * slot0)
	end
	local function corpseSlamEntryHelper1(slot0)
		return math.max(1, require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32)
	end
	local function rupturingDescentRuntime(slot0)
		return require("src.game.awakening").runtime(slot0)
	end
	rupturingDescent.runtime = rupturingDescentRuntime
	local function rupturingDescentAnim(slot0)
		return slot0.skill and slot0.skill.activeAnim or rupturingDescent.runtime(slot0).activeAnim or "attack2"
	end
	rupturingDescent.anim = rupturingDescentAnim
	local function rupturingDescentMatches(slot0)
		return slot0 ~= nil and slot0.skill ~= nil and slot0.skill.kind == "RupturingDescent"
	end
	rupturingDescent.matches = rupturingDescentMatches
	local function rupturingDescentFrameAt(slot0)
		local slot1, slot5, slot6
		slot1 = 0

		for slot5, slot6 in ipairs(rupturingDescent.STEPS) do
			if slot0 < slot1 + slot6 or slot5 == #rupturingDescent.STEPS then
				return slot5, math.max(0, slot0 - slot1)
			end

			slot1 = slot1 + slot6
		end
	end
	rupturingDescent.frameAt = rupturingDescentFrameAt
	local function rupturingDescentPickHelper1(slot0, slot1)
		if slot0.entityGroundPoint then
			return slot0.entityGroundPoint(slot0, slot1)
		end

		return slot1.x or 0, (slot1.y or 0) + 16
	end
	local function rupturingDescentLanding(slot0, slot1, slot2)
		local slot3, slot5, slot6, slot7, slot8, slot9, slot10, slot11
		if not slot1._bodyColX or not slot1._bodyColW or not slot2._bodyColX or not slot2._bodyColW then
			return slot1.x or 0, slot1.y or 0, (slot2.x or 0) >= (slot1.x or 0) and 1 or -1
		end

		slot3 = require("src.game.combat").separation.bodyDeltaX(slot1, slot2) >= 0 and 1 or -1
		slot6 = slot2.y or slot1.y or 0

		if ((slot1.x or 0) + slot2._bodyColX + slot2._bodyColW * 0.5 - slot3 * ((slot2._bodyColW + slot1._bodyColW) * 0.5 + rupturingDescent.GAP) - (slot1._bodyColX + slot1._bodyColW * 0.5) - (slot1.x or 0)) * slot3 < 0 then
			slot5 = slot1.x or 0
		end

		slot7 = ipairs
		slot9 = slot0.enemies or {}

		for slot10, slot11 in slot7(slot9) do
			if slot11 ~= slot2 and slot11.isCrystalGuardWall and corpseSlamImpactHelper1(slot11) and ((slot11.x or 0) - (slot1.x or 0)) * ((slot11.x or 0) - slot5) <= 0 then
				return nil
			end
		end

		slot7, slot8 = require("src.game.combat").stage6_rift.clampDestinationToLane(slot0, slot1, slot5, slot6)

		if math.abs((slot8 or slot6) - slot6) > 0.5 then
			return nil
		end

		return slot5, slot6, slot3
	end
	rupturingDescent.landing = rupturingDescentLanding
	local function rupturingDescentReaches(slot0, slot1, slot2, slot3, slot4, slot5)
		local slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15, slot16, slot17, slot18
		slot6, slot7 = rupturingDescentPickHelper1(slot0, slot1)
		slot8 = slot4 * rupturingDescent.FLAT
		slot9 = slot7 - slot3

		if slot8 <= 0 or slot8 < math.abs(slot9) then
			return false
		end

		slot10 = slot4 * math.sqrt(1 - (slot9 / slot8)^2)
		slot11 = slot2 - slot10
		slot12 = slot7 - rupturingDescent.BAND * slot5
		slot13 = slot2 + slot10
		slot14 = slot7 + slot5

		if corpseSlam.touches(slot0, slot1, slot11, slot12, slot13, slot14) then
			return true
		end

		slot15 = slot1._bodyColX
		slot16 = slot1._bodyColY
		slot17 = slot1._bodyColW
		slot18 = slot1._bodyColH

		if not slot15 or not slot16 or not slot17 or not slot18 or slot1.isCrystalGuardWall or slot17 <= require("src.game.combat").skill_reach.BODY_HALF * 2 then
			return false
		end

		return slot15 < slot13 and slot11 < slot15 + slot17 and slot16 < slot14 and slot12 < slot16 + slot18
	end
	rupturingDescent.reaches = rupturingDescentReaches
	local function rupturingDescentLandedBeside(slot0, slot1)
		local slot2, slot3
		slot2 = slot0.owner
		slot3 = slot2 and slot2.skill and slot2.skill.descent

		if slot3 == nil then
			return false
		end

		if slot3.fx ~= slot0 then
			return false
		end

		return duelistSkillTargeting.inContact(slot2, slot1)
	end
	rupturingDescent.landedBeside = rupturingDescentLandedBeside
	local function rupturingDescentPick(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot16, slot17, slot18, slot19, slot20, slot21, slot22, slot23, slot24, slot25, slot26, slot28, slot29, slot30, slot31, slot32
		slot3 = slot3 or slot0._awakeningMetric
		slot4 = tonumber(rupturingDescent.runtime(slot1).range) or 110
		slot5 = require("src.game.projectiles").spellblade_vortex.drawSize(slot0) / 32
		slot6, slot7 = rupturingDescentPickHelper1(slot0, slot1)
		slot8 = slot6 - (slot1.x or 0)
		slot9 = slot7 - (slot1.y or 0)
		slot10 = (tonumber(rupturingDescent.runtime(slot1).reach) or rupturingDescent.REACH) * slot5

		slot11 = function(e)
			local dist
			dist = corpseSlamImpactHelper1 and corpseSlamImpactHelper1(slot1, e)

			if dist then
				return dist
			end

			return ((e.x or 0) - (slot1.x or 0))^2 + ((e.y or 0) - (slot1.y or 0))^2
		end

		slot12 = function(e)
			return corpseSlamImpactHelper1(e) and (not slot2 or slot2(e, slot1, slot0)) and (not _G.__slotStage6RiftTargetAllowed or _G.__slotStage6RiftTargetAllowed(slot0, slot1, e))
		end

		slot13 = nil
		slot14 = ipairs
		slot16 = slot0.enemies or {}

		for slot17, slot18 in slot14(slot16) do
			slot19 = nil

			if slot12(slot18) then
				slot19 = slot11(slot18)
			end

			if slot19 and slot19 <= slot4 * slot4 then
				slot20, slot21, slot22 = rupturingDescent.landing(slot0, slot1, slot18)

				if not slot20 then
					slot22 = (slot18.x or 0) >= (slot1.x or 0) and 1 or -1
					slot21 = slot1.y or 0
					slot20 = slot1.x or 0
				end

				slot23 = slot20 + slot8
				slot24 = slot21 + slot9
				slot25 = 0
				slot26 = ipairs
				slot28 = slot0.enemies or {}

				for slot29, slot30 in slot26(slot28) do
					if slot12(slot30) then
						slot31, slot32 = rupturingDescentPickHelper1(slot0, slot30)

						if ((slot31 - slot23) / (slot10 + 10))^2 + ((slot32 - slot24) / (slot10 * rupturingDescent.FLAT + 4))^2 <= 1 then
							slot25 = slot25 + 1
						end
					end
				end

				if not slot13 or slot13.n < slot25 or slot25 == slot13.n and slot19 < slot13.d then
					slot13 = {
						e = slot18,
						d = slot19,
						n = slot25,
						x = slot20,
						y = slot21,
						side = slot22
					}
				end
			end
		end

		if slot13 then
			return slot13.e, slot13.x, slot13.y, slot13.side
		end
	end
	rupturingDescent.pick = rupturingDescentPick
	local function rupturingDescentBodyX(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9
		slot2 = slot0.getUnitAssetForAlly and slot0:getUnitAssetForAlly(slot1)
		slot3 = slot2 and slot2.bodyBounds

		if not slot3 then
			return nil
		end

		slot4 = slot0.ui and slot0.ui.battle
		slot5 = tonumber(slot4 and slot4.allySize32) or 64

		if slot5 <= 0 then
			slot5 = 64
		end

		slot6, slot7, slot8 = require("src.ui.widgets").sprite_anchor.allyTransform(slot1, slot2, slot5, slot4)
		slot9 = slot3.x + slot3.w * 0.5

		if (tonumber(slot1.facing) or 1) < 0 then
			slot9 = (slot2.frameW or 32) - slot9
		end

		return slot6 + slot9 * slot8
	end
	rupturingDescent.bodyX = rupturingDescentBodyX
	local function rupturingDescentAdvanceHelper3(slot0, slot1, slot2)
		local slot3, slot4, slot8, slot9
		slot3 = slot1 - (slot0.x or 0)
		slot4 = slot2 - (slot0.y or 0)

		if slot3 == 0 and slot4 == 0 then
			return
		end

		slot0.y = slot2
		slot0.x = slot1

		for slot8, slot9 in ipairs({
			"colX",
			"_bodyColX"
		}) do
			if slot0[slot9] then
				slot0[slot9] = slot0[slot9] + slot3
			end
		end

		for slot8, slot9 in ipairs({
			"colY",
			"_bodyColY"
		}) do
			if slot0[slot9] then
				slot0[slot9] = slot0[slot9] + slot4
			end
		end
	end
	local function rupturingDescentLiftOff(slot0, slot1)
		local slot2, slot4, slot5, slot6, slot10, slot11
		if rawget(slot1, "_skyborne") then
			return
		end

		slot1._skyborne = {
			skyborne = true
		}
		slot2 = ipairs
		slot4 = slot0.enemies or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6.target == slot1 or slot6.pendingTarget == slot1 then
				for slot10, slot11 in ipairs({
					"shotPending",
					"pendingTarget",
					"_pendingGoblinHit",
					"_pendingOrcHit",
					"_meleeLoop",
					"_pendingHowlHit",
					"_pendingFirebreatherHit",
					"_pendingLizardHunterThrow",
					"_pendingJesterPrankHit"
				}) do
					if slot11 ~= "shotPending" and slot11 == "_meleeLoop" then
						-- Nothing
					end

					slot6[slot11] = nil
				end

				slot6.target = nil
			end
		end

		slot2 = ipairs
		slot4 = slot0.projectiles or {}

		for slot5, slot6 in slot2(slot4) do
			if slot6.target == slot1 and slot6.owner and slot6.owner.side == "enemy" then
				slot6.alive = false
			end
		end
	end
	rupturingDescent.liftOff = rupturingDescentLiftOff
	local function rupturingDescentLand(slot0)
		slot0._skyborne = nil
	end
	rupturingDescent.land = rupturingDescentLand
	local function rupturingDescentAwaited(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if rawget(slot5, "_skyborne") and corpseSlamImpactHelper1(slot5) then
				return true
			end
		end

		return false
	end
	rupturingDescent.awaited = rupturingDescentAwaited
	local function rupturingDescentFinish(slot0)
		local slot1
		slot1 = slot0.skill
		slot0._skyborne = nil

		if slot1 then
			slot1.cdT = require("src.game.combat").chain_casting.reset(slot1)
			slot1.descent = nil
			slot1.active = false
			slot1.state = nil
		end

		slot0._suppressAttack = false
		slot0._casting = false
		slot0._forceAnimT = 0
		slot0._forceAnim = nil
		slot0._shakeX = nil
		slot0._jumpYOffset = nil

		if slot0.anim and slot0.anim.name == rupturingDescent.anim(slot0) then
			slot0.anim.t = 0
			slot0.anim.frame = 1
			slot0.anim.name = "idle"
		end
	end
	rupturingDescent.finish = rupturingDescentFinish
	local function rupturingDescentPlace(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11
		if not corpseSlamImpactHelper1(slot1.owner) then
			if slot1.a then
				slot1.a.gone = true
			end

			return
		end

		slot3 = require("src.ui.widgets").sprite_anchor.idleMark
		slot4, slot5 = slot3(slot0, slot2, 1)
		slot6, slot7 = slot3(slot0, slot2, 0)
		slot8, slot9 = slot3(slot0, slot2, 0.5)

		if not slot4 then
			slot4, slot5 = rupturingDescentPickHelper1(slot0, slot2)
			slot9 = slot5 - 17
			slot7 = slot5 - 34
		end

		slot10 = slot2.skill and slot2.skill.descent
		slot1.a = {
			mx = rupturingDescent.bodyX(slot0, slot2) or slot4,
			feet = slot5,
			top = slot7,
			mid = slot9,
			lift = slot2._jumpYOffset or 0,
			face = slot2.facing or 1,
			frame = slot10 and slot10.fx == slot1 and slot2.anim and slot2.anim.frame or nil,
			ft = slot10 and slot10.fx == slot1 and slot10.ft or nil,
			shake = slot2._shakeX
		}

		if require("src.game.unit_abilities").dimensional_duel.pose(slot0, slot2).quad then
			slot1.a.pose = slot11
		end

		if slot10 and slot10.fx == slot1 then
			slot1.cast = slot10.t
		end
	end
	rupturingDescent.place = rupturingDescentPlace
	local function rupturingDescentEnemyPose(slot0, slot1)
		local slot2, slot3, slot4, slot5, slot6
		slot2 = require("src.game.projectiles").spellblade_vortex.targetCover(slot0, slot1)
		slot3 = slot0.getUnitAssetForEnemy and slot0:getUnitAssetForEnemy(slot1) or slot0.assets and slot0.assets.units and slot0.assets.units[slot1.skin or slot1.kind]

		if not slot2 or not slot3 or not slot3.quads or not slot3.animations then
			return nil
		end

		slot4 = slot1.anim and slot1.anim.name or "idle"

		if not slot3.animations[slot4] then
			slot4 = slot3.animations.walk and "walk" or "idle"
		end

		slot5 = slot3.quads[slot4]
		slot6 = slot5 and slot5[math.max(1, math.min(#slot5, slot1.anim and slot1.anim.frame or 1))]

		if not slot6 then
			return nil
		end

		return {
			asset = slot3,
			quad = slot6,
			x0 = slot2.ox,
			y0 = slot2.oy,
			dx = slot2.ux,
			dy = slot2.uy
		}
	end
	rupturingDescent.enemyPose = rupturingDescentEnemyPose
	local function rupturingDescentUpdateCastHelper1(slot0, slot1, slot2)
		local slot3, slot5, slot6, slot7
		slot3 = {
			t = 0,
			_spellEchoSeen = false,
			kind = "rupturing_descent",
			dur = math.huge,
			owner = slot1,
			target = slot2.target,
			style = rupturingDescent.runtime(slot1).style,
			pixel = corpseSlamEntryHelper1(slot0),
			hits = {},
			echoes = {},
			echoHits = {},
			got = {},
			struck = {},
			seed = math.floor((slot1.x or 0) * 3 + (slot1.y or 0) * 7) % 89,
			ly = slot6 + slot2.ly - (slot1.y or 0),
			lx = slot5 + slot2.lx - (slot1.x or 0),
			echoR = tonumber(slot7.echoReach) or rupturingDescent.ECHO_R,
			reach = tonumber(rupturingDescent.runtime(slot1).reach) or rupturingDescent.REACH,
			swordCell = slot7.swordCell,
			heightCells = tonumber(slot7.height) or rupturingDescent.HEIGHT
		}
		slot5, slot6 = rupturingDescentPickHelper1(slot0, slot1)
		slot3.height = slot3.heightCells * slot3.pixel
		slot0.vfx = slot0.vfx or {}
		slot0.vfx[#slot0.vfx + 1] = slot3
		slot2.fx = slot3

		rupturingDescent.place(slot0, slot3)

		return slot3
	end
	local function rupturingDescentUpdateCast(slot0, slot1, slot2, slot3, slot4)
		local slot5, slot6, slot7, slot8, slot9, slot10
		slot5 = slot1.skill

		if not rupturingDescent.canAct(slot1) then
			if slot5.descent then
				rupturingDescent.finish(slot1)
			end

			return
		end

		if slot5.descent then
			return rupturingDescent.advance(slot0, slot1, slot5.descent, slot2)
		end

		slot5.cdT = math.min(slot5.cd or 8, (slot5.cdT or 0) + slot2)

		if slot5.cdT < (slot5.cd or 8) then
			return
		end

		slot5.ready = true

		if not slot1.anim then
			return
		end

		slot6, slot7, slot8, slot9 = rupturingDescent.pick(slot0, slot1, slot3, slot4)

		if not slot6 then
			return
		end

		require("src.game.combat").chain_casting.begin(slot1)

		slot5.cdT = require("src.game.combat").chain_casting.reset(slot5)
		slot5.ready = false
		slot5.active = true
		slot5.state = "active"
		slot10 = {
			ft = 0,
			t = 0,
			target = slot6,
			sx = slot1.x or 0,
			sy = slot1.y or 0,
			lx = slot7,
			ly = slot8,
			face = slot9
		}
		slot5.descent = slot10
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingDuelistHit = nil

		rupturingDescentUpdateCastHelper1(slot0, slot1, slot10)
		rupturingDescent.advance(slot0, slot1, slot10, 0)
	end
	rupturingDescent.updateCast = rupturingDescentUpdateCast
	local function rupturingDescentAdvance(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot11, slot12, slot13, slot14, slot15
		slot2.t = slot2.t + slot3
		slot4 = rupturingDescent.anim(slot1)
		slot5, slot6 = rupturingDescent.frameAt(slot2.t)
		slot1.anim.frame = slot5
		slot2.ft = slot6
		slot1.anim.reverse = nil
		slot1.anim.t = 0
		slot1.anim.name = slot4
		slot1.anim._desynced = true
		slot1._suppressAttack = true
		slot1._casting = true
		slot1._forceAnimT = math.max(0.2, slot3 + 0.1)
		slot1._forceAnim = slot4
		slot1._attackFacing = slot2.face
		slot1.facing = slot2.face
		slot1.pendingTarget = nil
		slot1.shotPending = false
		slot1._pendingDuelistHit = nil
		slot1._kb = nil
		slot7 = corpseSlamEntryHelper1(slot0)
		slot9 = slot2.sx
		slot10 = slot2.sy
		slot11 = 0
		slot12 = nil
		slot13 = tonumber(rupturingDescent.runtime(slot1).height) or rupturingDescent.HEIGHT
		slot8 = rupturingDescent.T

		if slot2.t < rupturingDescent.T.rise then
			if slot5 == 2 then
				slot12 = (math.floor(slot6 * 22) % 2 == 0 and 1 or -1) * 0.5 * slot7 * rupturingDescentAdvanceHelper2(slot6 / 0.12)
			end
		elseif slot2.t < slot8.air then
			slot14 = (slot2.t - slot8.rise) / (slot8.air - slot8.rise)
			slot15 = rupturingDescentAdvanceHelper2(slot14)
			slot9 = slot2.sx + (slot2.lx - slot2.sx) * slot15
			slot10 = slot2.sy + (slot2.ly - slot2.sy) * slot15
			slot11 = slot13 * slot7 * (1 - (1 - slot14) * (1 - slot14))
		elseif slot2.t < slot8.fall then
			slot10 = slot2.ly
			slot9 = slot2.lx
			slot11 = slot13 * slot7 + math.sin((slot2.t - slot8.air) / (slot8.fall - slot8.air) * math.pi) * slot7
		elseif slot2.t < slot8.slam then
			slot14 = (slot2.t - slot8.fall) / (slot8.slam - slot8.fall)
			slot10 = slot2.ly
			slot9 = slot2.lx
			slot11 = slot13 * slot7 * (1 - slot14 * slot14)
		else
			slot10 = slot2.ly
			slot9 = slot2.lx

			if not slot2.slammed then
				rupturingDescent.slam(slot0, slot1, slot2)
			end
		end

		rupturingDescentAdvanceHelper3(slot1, slot9, slot10)

		if slot8.rise <= slot2.t and slot2.t < slot8.slam then
			rupturingDescent.liftOff(slot0, slot1)
		else
			rupturingDescent.land(slot1)
		end

		slot1._jumpYOffset = slot11 > 0 and slot11 or nil
		slot1._shakeX = slot12

		if slot2.fx then
			rupturingDescent.place(slot0, slot2.fx)
		end

		if slot8.total <= slot2.t then
			rupturingDescent.finish(slot1)
		end
	end
	rupturingDescent.advance = rupturingDescentAdvance
	local function rupturingDescentSlam(slot0, slot1, slot2)
		local slot3, slot4, slot5, slot6
		slot2.slammed = true

		rupturingDescent.land(slot1)
		slot3 = slot2.fx

		if not slot3 then
			return
		end

		slot1._jumpYOffset = nil

		rupturingDescent.place(slot0, slot3)

		slot4 = slot3.t or 0
		slot5 = slot3.a.mx
		slot6 = slot3.a.feet
		slot3.iy = slot6
		slot3.ix = slot5
		slot3.impactAt = slot4
		slot3.atk = slot2.atk or slot1.dmg or 5
	end
	rupturingDescent.slam = rupturingDescentSlam
	local function rupturingDescentFrameDuration(slot0, slot1, slot2)
		local slot3
		slot3 = slot0.skill

		if slot3 and slot3.descent and slot0.anim and slot0.anim.name == rupturingDescent.anim(slot0) then
			return 99, 1
		end

		return slot1, slot2
	end
	rupturingDescent.frameDuration = rupturingDescentFrameDuration
	local function rupturingDescentOnAnimation(slot0, slot1, slot2, slot3)
		local slot4
		slot4 = slot1.skill and slot1.skill.descent

		if slot4 then
			slot4.atk = slot3
		end
	end
	rupturingDescent.onAnimation = rupturingDescentOnAnimation
	local function rupturingDescentEchoHelper1(slot0, slot1, slot2, slot3, slot4, slot5)
		if slot4 then
			slot4(slot2, (slot1.atk or 5) * slot3, slot1.owner, nil, slot5)
		end
	end
	local function rupturingDescentSweep(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot7, slot8, slot9, slot10, slot12, slot13, slot14, slot15, slot16, slot17, slot18, slot19, slot20, slot21, slot22, slot23
		slot4 = (slot1.t or 0) - slot1.impactAt
		slot5 = slot1.owner
		slot6 = tonumber(rupturingDescent.runtime(slot5).maxTargets) or 3

		if rupturingDescent.SWEEP < slot4 or slot6 <= #slot1.hits then
			return
		end

		slot8 = (slot1.reach or rupturingDescent.REACH) * (slot1.pixel or 2) * (1 - (1 - math.min(1, slot4 / rupturingDescent.SWEEP))^2)
		slot9 = {}
		slot10 = ipairs
		slot12 = slot0.enemies or {}

		for slot13, slot14 in slot10(slot12) do
			if not slot1.struck[slot14] and corpseSlamImpactHelper1(slot14) and (not slot2 or slot2(slot14, slot1.owner, slot0)) and (rupturingDescent.reaches(slot0, slot14, slot1.ix, slot1.iy, slot8, slot7) or rupturingDescent.landedBeside(slot1, slot14)) then
				slot15, slot16 = rupturingDescentPickHelper1(slot0, slot14)
				slot9[#slot9 + 1] = {
					e = slot14,
					d = (slot15 - slot1.ix)^2 + ((slot16 - slot1.iy) / rupturingDescent.FLAT)^2
				}
			end
		end

		slot13 = function(slot0, slot1)
			return slot0.d < slot1.d
		end

		table.sort(slot9, slot13)

		for slot13, slot14 in ipairs(slot9) do
			if slot6 <= #slot1.hits then
				break
			end

			slot15 = slot14.e
			slot16, slot17 = rupturingDescentPickHelper1(slot0, slot15)
			slot18 = require("src.ui.widgets").sprite_anchor.idleMark
			slot19, slot20 = slot18(slot0, slot15, 1)
			slot21, slot22 = slot18(slot0, slot15, 0.5)
			slot1.struck[slot15] = true
			slot23 = {
				target = slot15,
				at = slot1.t,
				x = slot19 or slot16,
				y = slot20 or slot17,
				cy = slot22 or slot17 - 16,
				pose = rupturingDescent.enemyPose(slot0, slot15)
			}
			slot1.hits[#slot1.hits + 1] = slot23
			slot1.echoes[#slot1.echoes + 1] = {
				src = slot15,
				at = slot1.t + rupturingDescent.ECHO_DELAY,
				x = slot23.x,
				y = slot23.y,
				cy = slot23.cy,
				got = {}
			}

			rupturingDescentEchoHelper1(slot0, slot1, slot15, tonumber(slot5.dmgMul) or 1.8, slot3, {
				basicAttack = false,
				awakeningDescentSlam = true,
				rupturingDescent = true,
				battleSkillDamage = true
			})
		end
	end
	rupturingDescent.sweep = rupturingDescentSweep
	local function rupturingDescentEcho(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot10, slot11, slot12, slot13, slot17, slot18, slot19
		slot5 = tonumber(rupturingDescent.runtime(slot1.owner).echoMax) or 2
		slot6 = slot1.pixel or 2

		for slot10, slot11 in ipairs(slot1.echoes) do
			if (slot1.t or 0) - slot11.at >= 0 and slot12 <= rupturingDescent.ECHO_T then
				slot13 = (slot1.echoR or rupturingDescent.ECHO_R) * slot6 * (1 - (1 - slot12 / rupturingDescent.ECHO_T)^2)

				for slot17, slot18 in ipairs(slot1.hits) do
					if slot18.target ~= slot11.src and not slot11.got[slot19] and slot5 > (slot1.got[slot19] or 0) and corpseSlamImpactHelper1(slot19) and (not slot2 or slot2(slot19, slot1.owner, slot0)) and rupturingDescent.reaches(slot0, slot19, slot11.x, slot11.y, slot13, slot6) then
						slot11.got[slot19] = true
						slot1.got[slot19] = (slot1.got[slot19] or 0) + 1
						slot1.echoHits[#slot1.echoHits + 1] = {
							target = slot19,
							at = slot1.t,
							from = slot11.src
						}

						rupturingDescentEchoHelper1(slot0, slot1, slot19, tonumber(slot4.echoMul) or 0.6, slot3, {
							basicAttack = false,
							battleSkillDamage = true,
							rupturingEcho = true
						})
					end
				end
			end
		end
	end
	rupturingDescent.echo = rupturingDescentEcho
	local function rupturingDescentTrack(slot0, slot1, slot2, slot3)
		local slot4, slot5, slot6, slot10, slot11
		slot4 = slot1.t or 0
		slot5 = slot1.owner and slot1.owner.skill
		slot6 = slot5 and slot5.descent and slot5.descent.fx == slot1

		if not slot1.impactAt and not slot6 then
			slot1.cutAt = slot1.cutAt or slot4

			if slot1.a then
				slot1.a.lift = 0
			end

			if slot4 - slot1.cutAt > 0.6 then
				slot1.finished = true
			end

			return
		end

		if not slot6 and (not slot1.impactAt or slot4 - slot1.impactAt < 0.6) then
			rupturingDescent.place(slot0, slot1)
		end

		if slot1.impactAt then
			if slot4 - slot1.impactAt < 1.4 then
				for slot10, slot11 in ipairs(slot1.hits) do
					if corpseSlamImpactHelper1(slot11.target) then
						slot11.pose = rupturingDescent.enemyPose(slot0, slot11.target) or slot11.pose
					end
				end
			end

			rupturingDescent.sweep(slot0, slot1, slot2, slot3)
			rupturingDescent.echo(slot0, slot1, slot2, slot3)

			if rupturingDescent.LINGER < slot4 - slot1.impactAt then
				slot1.finished = true
			end
		end
	end
	rupturingDescent.track = rupturingDescentTrack
	local function rupturingDescentEndBattle(slot0)
		local slot1, slot3, slot4, slot5
		slot1 = ipairs
		slot3 = slot0 and slot0.allies or {}

		for slot4, slot5 in slot1(slot3) do
			if rupturingDescent.matches(slot5) and slot5.skill.descent then
				rupturingDescent.finish(slot5)
			end
		end

		slot1 = ipairs
		slot3 = slot0 and slot0.vfx or {}

		for slot4, slot5 in slot1(slot3) do
			if slot5.kind == "rupturing_descent" then
				slot5.finished = true
			end
		end
	end
	rupturingDescent.endBattle = rupturingDescentEndBattle
end

-- registry assembly
local registry = {}
registry.sprite_basic_mask = spriteBasicMask
registry.angel_basic = angelBasic
registry.rupturing_descent = rupturingDescent
registry.fallen_wings = fallenWings
registry.heavens_judgment = heavensJudgment
registry.prism_spear_basic = prismSpearBasic
registry.lance_extension = lanceExtension
registry.guardian_swordfall = guardianSwordfall
registry.salvation_arrow = salvationArrow
registry.flash_slash = flashSlash
registry.reapers_dance = reapersDance
registry.bramble_prison = bramblePrison
registry.dimensional_duel = dimensionalDuel
registry.shrink_ray = shrinkRay
registry.shadow_step = shadowStep
registry.bone_mage_reserve = boneMageReserve
registry.bone_spearman_basic = boneSpearmanBasic
registry.spellblade_vortex = spellbladeVortex
registry.arcane_collapse = arcaneCollapse
registry.ruin_tremor = ruinTremor
registry.arrow_rain = arrowRain
registry.hollow_arrow = hollowArrow
registry.chain_spear = chainSpear
registry.chain_snipe = chainSnipe
registry.rift_arsenal = riftArsenal
registry.spectral_rush = spectralRush
registry.abyssal_ray = abyssalRay
registry.life_siphon = lifeSiphon
registry.moonlit_memory = moonlitMemory
registry.spell_echo = spellEcho
registry.nightmare_flurry = nightmareFlurry
local function passiveBar(slot0)
	local slot1
	if (slot0 and slot0.skill and slot0.skill.kind) == "VictorySignal" then
		return victorySignal.barState(slot0)
	end

	if slot1 == "NightmareFlurry" then
		return true, true, nightmareFlurry.barFill(slot0)
	end

	if slot1 == "FlashSlash" then
		return true, true, flashSlash.barFill(slot0)
	end

	if slot1 == "ShrinkRay" then
		return false, true, shrinkRay.barFill(slot0)
	end

	if slot1 == "SalvationArrow" then
		return true, true, salvationArrow.barFill(slot0)
	end

	if slot1 == "HolyWardAura" or slot1 == "ShadowHarvest" or slot1 == "RuinTremor" then
		return true, true, ruinTremor.barFill(slot0)
	end
end
registry.passive_bar = passiveBar
registry.magnus_basic = magnusBasic
registry.debuffs = debuffs
registry.calculated_luck = calculatedLuck
registry.frost_spike = frostSpike
registry.condemning_strike = condemningStrike
registry.cavalry_attack = cavalryAttack
registry.warrior_attack = warriorAttack
registry.summon_attack = summonAttack
registry.corpse_slam = corpseSlam
registry.call_of_the_dead = callOfTheDead
registry.duelist_attack = duelistAttack
registry.victory_signal = victorySignal
registry.flame_call = flameCall
registry.cleansing_wave = cleansingWave
registry.spear_cyclone = spearCyclone
registry.crushing_counter = crushingCounter
registry.collision_drive = collisionDrive
registry.burst_thrust = burstThrust
registry.timed_keg = timedKeg
registry.suppressive_round = suppressiveRound
registry.combustion_blast = combustionBlast
registry.guardian_oath = guardianOath
registry.flame_eruption = flameEruption
registry.holy_barrier = holyBarrier
registry.shadow_harvest = shadowHarvest
registry.razorscale_elder = razorscaleElder
registry.ferret_courier = ferretCourier
registry.trickster_charm = tricksterCharm
registry.shrink_imprint = shrinkImprint
registry.duelist_skill_targeting = duelistSkillTargeting
return registry
