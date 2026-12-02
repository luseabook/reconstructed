-- src/game/combat.lua
-- Combat support module: unit separation physics, detours, status effects,
-- damage wrapping and the per-item / per-skill effect tables used by battles.
-- Reconstructed from the stripped LuaJIT bytecode of the Slotbound ports;
-- structure and constants follow the bytecode listing.

if jit then
	jit.off(true, true)
end

local M = {}

-- ---------------------------------------------------------------------------
-- Shared unit helpers
-- ---------------------------------------------------------------------------

local function isBossUnit(unit)
	return unit and (unit.isBoss == true or unit.isFinalBoss == true or unit.finalBoss == true)
end

-- Whether a unit can currently be hit / targeted by attacks.
local function isAttackable(unit)
	if not unit or unit.alive == false or unit.dying or unit.isHusk or unit.isSoulSplit or unit._venomMawSwallowed or unit._marshDriveAir or unit._greatswordRiderMarshLeap or unit._starJudgeScaleAirborne or unit._collisionWindup or unit._collisionDrive or unit._collisionDrivePassenger or unit._spaceWizardExchangeMotion or unit._escapeCloakRetreat or unit._tunnelBusy then
		return false
	end

	if require("src.game.combat").pursuit_wedge.isPassThrough(unit) then
		return false
	end

	if unit._entryAttackBlocked then
		return false
	end

	if unit._lizardGuardMarshSeeking == true and unit._stage4MarshActive ~= true then
		return false
	end

	if unit._highDemonDrive and unit._highDemonDrive.airborne then
		return false
	end

	if unit._clawedDemonLeap and unit._clawedDemonLeap.phase == "flight" then
		return false
	end

	if unit._hellEnforcerExecution and unit._hellEnforcerExecution.phase == "leap" then
		return false
	end

	return unit.hp == nil or (tonumber(unit.hp) or 0) > 0
end

-- Collision box of a unit relative to its position, or nil when it has none.
local function bodyBoxOffset(unit)
	if not unit then
		return nil
	end

	local ux = tonumber(unit.x) or 0
	local uy = tonumber(unit.y) or 0
	local colX = tonumber(unit._bodyColX or unit.colX)
	local colY = tonumber(unit._bodyColY or unit.colY)
	local colW = tonumber(unit._bodyColW or unit.colW)
	local colH = tonumber(unit._bodyColH or unit.colH)

	if not colX or not colY or not colW or not colH or colW <= 0 or colH <= 0 then
		return nil
	end

	return {
		offsetX = colX - ux,
		offsetY = colY - uy,
		width = colW,
		height = colH
	}
end

-- Absolute collision rect (left, top, right, bottom) for unit + box offset.
local function bodyRect(unit, box)
	local left = (tonumber(unit.x) or 0) + box.offsetX
	local top = (tonumber(unit.y) or 0) + box.offsetY

	return left, top, left + box.width, top + box.height
end

local function clampValue(value, lo, hi)
	if tonumber(lo) then
		value = math.max(lo, value)
	end

	if tonumber(hi) then
		value = math.min(hi, value)
	end

	return value
end

-- Moves a unit along x by dirX * dist (clamped to the optional bounds) and
-- returns how far it actually moved.
local function applyMoveX(unit, dirX, dist, minBound, maxBound)
	if not unit or M.separation.isPassiveAnchored(unit) or dist <= 0 then
		return 0
	end

	local oldX = tonumber(unit.x) or 0
	local lo = tonumber(minBound) and math.min(minBound, oldX)
	local hi = tonumber(maxBound) and math.max(maxBound, oldX)

	unit.x = clampValue(oldX + dirX * dist, lo, hi)

	return math.abs((tonumber(unit.x) or oldX) - oldX)
end

-- Separation step for one unit: asks separation.passiveStep how far it may
-- go, caps boss units by their remaining push budget, then applies the move.
local function passiveMoveX(unit, dirX, dist, minBound, maxBound, bossBudget, bossBudgetCap, stepArg, overlap, cap, stepTail)
	dist = M.separation.passiveStep(unit, dist, overlap, cap, stepArg, stepTail)

	if isBossUnit(unit) then
		dist = math.min(dist, math.max(0, bossBudgetCap - (tonumber(bossBudget[unit]) or 0)))
	end

	local applied = applyMoveX(unit, dirX, dist, minBound, maxBound)

	if isBossUnit(unit) and applied > 0 then
		bossBudget[unit] = (tonumber(bossBudget[unit]) or 0) + applied
	end

	return applied
end

-- Pushes two overlapping units apart; returns false when they do not need
-- (or cannot get) separation.
local function resolveSeparation(unitA, unitB, boxA, boxB, pushScale, yTol, minBound, maxBound, gap, pushBase, pushPerOverlap, bossShare, bossBudget, bossBudgetCap, stepArg)
	if yTol < math.abs((tonumber(unitA.y) or 0) - (tonumber(unitB.y) or 0)) then
		return false
	end

	local aLeft, aTop, aRight, aBottom = bodyRect(unitA, boxA)
	local bLeft, bTop, bRight, bBottom = bodyRect(unitB, boxB)

	if math.min(aBottom, bBottom) - math.max(aTop, bTop) <= 0 then
		return false
	end

	local overlapX = math.min(aRight, bRight) - math.max(aLeft, bLeft) - gap

	if overlapX <= 0 then
		return false
	end

	local cap = math.max(0, math.min(boxA.width, boxB.width) * 0.5 - gap)
	local anchoredA = M.separation.isPassiveAnchored(unitA, overlapX, cap)
	local anchoredB = M.separation.isPassiveAnchored(unitB, overlapX, cap)

	if anchoredA and anchoredB then
		return false
	end

	local dirSign = (tonumber(unitA.x) or 0) <= (tonumber(unitB.x) or 0) and -1 or 1
	local totalPush = math.min(overlapX, math.max(0, (pushBase + overlapX * pushPerOverlap) * pushScale))

	if totalPush <= 0 then
		return false
	end

	local pushA = totalPush * 0.5
	local pushB = totalPush * 0.5
	local bossA = isBossUnit(unitA)
	local bossB = isBossUnit(unitB)

	if bossA ~= bossB then
		if bossA then
			pushA = totalPush * bossShare
			pushB = totalPush * (1 - bossShare)
		else
			pushA = totalPush * (1 - bossShare)
			pushB = totalPush * bossShare
		end
	end

	if anchoredA then
		pushB = totalPush
		pushA = 0
	end

	if anchoredB then
		pushA = totalPush
		pushB = 0
	end

	local movedA = passiveMoveX(unitA, dirSign, pushA, minBound, maxBound, bossBudget, bossBudgetCap, pushScale, overlapX, cap, stepArg)
	local movedB = passiveMoveX(unitB, -dirSign, pushB, minBound, maxBound, bossBudget, bossBudgetCap, pushScale, overlapX, cap, stepArg)
	local remaining = totalPush - movedA - movedB

	if remaining > 0.0001 then
		movedA = movedA + passiveMoveX(unitA, dirSign, remaining, minBound, maxBound, bossBudget, bossBudgetCap, pushScale, overlapX, cap, stepArg)
		remaining = totalPush - movedA - movedB

		if remaining > 0.0001 then
			passiveMoveX(unitB, -dirSign, remaining, minBound, maxBound, bossBudget, bossBudgetCap, pushScale, overlapX, cap, stepArg)
		end
	end

	return true
end

local function isAlive(unit)
	return unit and unit.alive ~= false and not unit.dying and (unit.hp == nil or (tonumber(unit.hp) or 0) > 0)
end

-- ---------------------------------------------------------------------------
-- Lane / region geometry and detour steering helpers
-- ---------------------------------------------------------------------------

-- Half-width of the lane a unit at x belongs to, for its side.
local function sideHalf(world, x, side)
	if side == "enemy" then
		if world.enemyHalfOf then
			return math.max(1, tonumber(world.enemyHalfOf(x)) or world.enemyHalf)
		end

		return world.enemyHalf
	end

	return world.allyHalf
end

-- Whether point (x, y) lies inside the world's lane band; also returns the
-- band's (possibly collapsed) top and bottom.
local function regionBand(world, halfPos, halfSide, x, y)
	local pad = sideHalf(world, halfPos, halfSide)
	local top = world.top + pad
	local bot = world.bot - pad

	if bot < top then
		top = (world.top + world.bot) * 0.5
		bot = (world.top + world.bot) * 0.5
	end

	return y >= top - 0.01 and y <= bot + 0.01 and (not world.minX or x >= world.minX - 0.01) and (not world.maxX or x <= world.maxX + 0.01), top, bot
end

local function regionPadding(world, posA, sideA, posB, sideB)
	return math.max(sideHalf(world, posA, sideA), sideHalf(world, posB, sideB)) * 1.2 + 4
end

local function clearDetour(unit)
	unit._detour = nil
	unit._detourCool = M.detour.COOLDOWN
end

-- Per-frame detour steering: walks a unit around a blocker that is in its
-- way, tracking progress along the detour segment stored on the unit.
local function updateDetour(bf, world, unit, vs, dt, blend)
	local x0 = unit._detourX0
	local y0 = unit._detourY0
	local x1 = unit._detourX1
	local y1 = unit._detourY1

	unit._detourY1 = nil
	unit._detourX1 = nil

	local dx = (x1 or 0) - (x0 or 0)
	local dy = (y1 or 0) - (y0 or 0)
	local len = math.sqrt(dx * dx + dy * dy)

	if not x0 or not x1 or not unit.anim or unit.anim.name ~= "walk" or not M.detour.eligible(unit) then
		unit._detourProg = 1
		unit._detourHeld = 0
		unit._detourWait = nil
		unit._detour = nil

		return
	end

	unit._detourLen = len

	if len < 0.001 then
		local prog = (unit._detourProg or 1) * (1 - blend)

		unit._detour = nil
		unit._detourProg = prog

		if prog < M.detour.PROGRESS then
			unit._detourHeld = (unit._detourHeld or 0) + dt

			if M.detour.HOLD <= unit._detourHeld then
				unit._detourWait = true
			end
		end

		return
	end

	local ux = dx / len
	local uy = dy / len
	local proj = (((unit.x or 0) - x0) * ux + ((unit.y or 0) - y0) * uy) / len
	local prog = unit._detourProg or 1

	prog = prog + (proj - prog) * blend
	unit._detourProg = prog
	unit._detourCool = math.max(0, (unit._detourCool or 0) - dt)

	local progLow = prog < M.detour.PROGRESS

	if progLow then
		unit._detourHeld = (unit._detourHeld or 0) + dt
	else
		unit._detourWait = nil
		unit._detourHeld = 0
	end

	local d = unit._detour

	if d then
		local blocker = d.blocker

		d.t = d.t + dt

		if not isAlive(blocker) or d.t > M.detour.MAX_T then
			clearDetour(unit)

			return
		end

		local relX = (blocker.x or 0) - (unit.x or 0)
		local relY = (blocker.y or 0) - (unit.y or 0)
		local along = relX * d.dx + relY * d.dy

		if along < -1 then
			unit._detourCool = M.detour.COOLDOWN
			unit._detourHeld = 0
			unit._detour = nil

			return
		end

		if regionPadding(world, unit, vs, blocker, d.vs) * 1.5 < along or ux * d.dx + uy * d.dy < 0.5 then
			unit._detourHeld = 0
			unit._detour = nil

			return
		end

		local sideDist = -(relX * d.px + relY * d.py) * d.side
		local clear = d.clear - sideDist

		if clear > 0 then
			local step = math.min(clear, len * M.detour.SIDE_SPEED) * d.side
			local oldX = unit.x or 0
			local oldY = unit.y or 0
			local newX = oldX + d.px * step
			local newY = oldY + d.py * step
			local inside, bandTop, bandBot = regionBand(world, unit, vs, newX, newY)

			newY = math.max(bandTop, math.min(bandBot, newY))

			if world.minX then
				newX = math.max(math.min(world.minX, oldX), newX)
			end

			if world.maxX then
				newX = math.min(math.max(world.maxX, oldX), newX)
			end

			unit.y = newY
			unit.x = newX

			if sideDist > d.best + 0.5 then
				d.stall = 0
				d.best = sideDist
			else
				d.stall = d.stall + dt
			end

			if math.abs(newX - oldX) + math.abs(newY - oldY) < 0.01 or M.detour.STALL < d.stall then
				local flipSide = sideDist < d.clear * 0.75 and not d.flipped and M.detour.side(bf, world, unit, vs, blocker, d.vs, d.dx, d.dy, -d.side)

				if sideDist >= d.clear * 0.75 then
					d.stall = 0
					d.clear = sideDist
				elseif flipSide then
					d.stall = 0
					d.best = -(relX * d.px + relY * d.py) * flipSide
					d.flipped = true
					d.side = flipSide
				else
					clearDetour(unit)

					if progLow then
						unit._detourRetry = M.detour.RETRY
						unit._detourWait = true
					end
				end
			end
		elseif progLow then
			d.held = (d.held or 0) + dt

			if d.held > M.detour.HOLD * 2 then
				unit._detourCool = 0
				unit._detourHeld = 0
				unit._detour = nil
			end
		else
			d.held = 0
		end

		return
	end

	if unit._detourWait then
		unit._detourRetry = (unit._detourRetry or 0) - dt

		if unit._detourRetry > 0 then
			return
		end
	end

	if unit._detourCool > 0 then
		return
	end

	local heldEnough = M.detour.HOLD <= (unit._detourHeld or 0)
	local blocker, bvs = M.detour.blocker(bf, world, unit, vs, ux, uy)

	if blocker and (heldEnough or bvs ~= vs) then
		local newSide, newClear = M.detour.side(bf, world, unit, vs, blocker, bvs, ux, uy)

		if newSide then
			unit._detour = {
				t = 0,
				stall = 0,
				blocker = blocker,
				vs = bvs,
				side = newSide,
				clear = newClear,
				dx = ux,
				dy = uy,
				px = -uy,
				py = ux,
				best = (((unit.x or 0) - (blocker.x or 0)) * -uy + ((unit.y or 0) - (blocker.y or 0)) * ux) * newSide
			}
			unit._detourWait = nil

			return
		end
	end

	if heldEnough then
		unit._detourWait = true
		unit._detourRetry = M.detour.RETRY
	end
end

-- ---------------------------------------------------------------------------
-- Stage 6 rift grid geometry (191x130 grid, opaque rift band rows 101..107)
-- ---------------------------------------------------------------------------

local RANGED_ENEMY_NAMES = {
	["Hell Witch"] = true,
	Succubus = true,
	["Orc Arch Shaman"] = true,
	["Eye Warlock"] = true,
	Beholder = true,
	["Razorscale Elder"] = true,
	["Dragonkin Shaman"] = true,
	["Lizard Shaman"] = true,
	["Cackle Shaman"] = true,
	["Rascal Imp"] = true,
	["Ember Imp"] = true,
	["Gnoll Archer"] = true,
	Gazer = true,
	Observer = true,
	Firebreather = true,
	["Lizard Hunter"] = true,
	["Orc Berserker"] = true,
	["Orc Axe Raider"] = true,
	["Cave Basilisk"] = true,
	["Venom Maw"] = true
}

local function stageOf(bf)
	if (bf and bf.stage) == 6 then
		return 6
	end

	return math.max(1, math.floor(tonumber(bf and (bf.stage or bf.currentStage or bf.selectedStage) or 1) or 1))
end

local riftGridCache = nil

local function riftGrid()
	if riftGridCache then
		return riftGridCache
	end

	local width = 191
	local height = 130
	local opaque = {}
	local columnMin = {}
	local columnMax = {}

	for row = 101, 108 - 1 do
		for col = 0, width - 1 do
			opaque[row * width + col + 1] = true
		end
	end

	for i = 1, width do
		columnMin[i] = 101
		columnMax[i] = 108 - 1
	end

	riftGridCache = {
		width = width,
		height = height,
		opaque = opaque,
		columnMin = columnMin,
		columnMax = columnMax
	}

	return riftGridCache
end

-- Maps a world point into grid coordinates, or nil, nil for a bad rect.
local function gridPoint(grid, rect, px, py)
	if not grid or not rect or not tonumber(rect.w) or not tonumber(rect.h) or rect.w <= 0 or rect.h <= 0 then
		return nil, nil
	end

	return ((tonumber(px) or 0) - (tonumber(rect.x) or 0)) * grid.width / rect.w, ((tonumber(py) or 0) - (tonumber(rect.y) or 0)) * grid.height / rect.h
end

local function gridOpaque(grid, gx, gy)
	local cx = math.max(0, math.min(grid.width - 1, math.floor(tonumber(gx) or 0)))
	local cy = math.floor(tonumber(gy) or -1)

	if cy < 0 or grid.height <= cy then
		return false
	end

	return grid.opaque[cy * grid.width + cx + 1] == true
end

local function pointOpaque(grid, rect, px, py)
	local gx, gy = gridPoint(grid, rect, px, py)

	if not gx then
		return false
	end

	return gridOpaque(grid, gx, gy)
end

-- Samples the segment for a blocking cell; returns (blocked, last free t).
local function segmentBlocked(grid, rect, x1, y1, x2, y2)
	local gx1, gy1 = gridPoint(grid, rect, x1, y1)
	local gx2, gy2 = gridPoint(grid, rect, x2, y2)

	if not gx1 or not gx2 then
		return false, 1
	end

	local dist = math.max(math.abs(gx2 - gx1), math.abs(gy2 - gy1))
	local steps = math.max(1, math.ceil(dist * 2))
	local prev = 0

	for i = 1, steps do
		local t = i / steps

		if pointOpaque(grid, rect, x1 + (x2 - x1) * t, y1 + (y2 - y1) * t) then
			return true, prev
		end

		prev = t
	end

	return false, 1
end

local function clearRiftSafe(unit)
	unit._stage6RiftSafeX = nil
	unit._stage6RiftSafeY = nil
	unit._stage6RiftSlideSign = nil
end

local function footPointOffset(world, unit, arg)
	local ux = tonumber(unit.x) or 0
	local uy = tonumber(unit.y) or 0
	local fn = world.entityMarshFootPoint or world.entityFootPoint

	if type(fn) ~= "function" then
		return 0, 0
	end

	local fx, fy = fn(world, unit, arg)

	return (tonumber(fx) or ux) - ux, (tonumber(fy) or uy) - uy
end

local function nearestOpenCell(grid, gx, gy)
	local cx = math.max(0, math.min(grid.width - 1, math.floor(tonumber(gx) or 0)))
	local cy = math.max(0, math.min(grid.height - 1, math.floor(tonumber(gy) or 0)))
	local bestX, bestY, bestDist = nil, nil, nil

	for row = 0, grid.height - 1 do
		for col = 0, grid.width - 1 do
			if not gridOpaque(grid, col, row) then
				local dx = col - cx
				local dy = row - cy
				local dist = dx * dx + dy * dy

				if bestDist == nil or dist < bestDist then
					bestDist = dist
					bestY = row
					bestX = col
				end
			end
		end
	end

	return bestX, bestY
end

local function placeEntityAtCell(entity, grid, rect, cellX, cellY, offX, offY, guard)
	if not guard or (guard >= 0 and grid.width > guard) then
		entity.x = (tonumber(rect.x) or 0) + (cellX + 0.5) * rect.w / grid.width - offX
	end

	entity.y = (tonumber(rect.y) or 0) + (cellY + 0.5) * rect.h / grid.height - offY
end

-- Which side of its column's open band a point falls on (-1 above, 1 below).
local function gridLaneSide(grid, rect, px, py)
	local gx, gy = gridPoint(grid, rect, px, py)

	if not gx then
		return nil
	end

	local col = math.max(0, math.min(grid.width - 1, math.floor(gx)))
	local cmin = grid.columnMin[col + 1]
	local cmax = grid.columnMax[col + 1]

	if cmin == nil then
		for d = 1, grid.width - 1 do
			local left = col - d

			if left >= 0 and grid.columnMin[left + 1] ~= nil then
				cmax = grid.columnMax[left + 1]
				cmin = grid.columnMin[left + 1]

				break
			end

			local right = col + d

			if right < grid.width and grid.columnMin[right + 1] ~= nil then
				cmax = grid.columnMax[right + 1]
				cmin = grid.columnMin[right + 1]

				break
			end
		end
	end

	if cmin == nil then
		return nil
	end

	return gy <= (cmin + cmax + 1) * 0.5 and -1 or 1
end

-- Expands (template, count) wave entries into flat spawn lists.
local function expandWaveEntries(out, outStage, entries, stage)
	for _, entry in ipairs(entries or {}) do
		local template = entry and entry[1]

		for _ = 1, math.max(0, math.floor(tonumber(entry and entry[2]) or 0)) do
			out[#out + 1] = template
			outStage[#outStage + 1] = stage
		end
	end
end

local function isCrystalWall(unit)
	return unit and unit.isCrystalGuardWall == true and unit.alive == true and unit.dying ~= true and (tonumber(unit.hp) or 0) > 0
end

-- ---------------------------------------------------------------------------
-- Faction synergy helpers (data from src.data.faction)
-- ---------------------------------------------------------------------------

local function rng01()
	if love and love.math and love.math.random then
		return love.math.random()
	end

	return math.random()
end

local factionData = require("src.data.faction")

-- The unit's effective faction id, or nil when factions are disabled or the
-- faction is locked.
local function unitFactionId(unit)
	if not factionData.isEnabled() then
		return nil
	end

	if type(unit) ~= "table" then
		return nil
	end

	local fid = factionData.normalizeId(unit.faction) or factionData.getForUnit(unit)

	if fid and factionData.isFactionUnlocked and not factionData.isFactionUnlocked(fid) then
		return nil
	end

	return fid
end

local function synergyValue(unit, key)
	if not factionData.isEnabled() then
		return nil
	end

	local syn = unit and unit.factionSynergy
	local entry = syn and syn[key]

	return entry and entry.value or nil
end

local SUMMON_FLAG_FIELDS = {
	"isSummon",
	"isShadowMinion",
	"isGuardianGolem",
	"isDecoyDummy",
	"isClone",
	"isFireSpirit",
	"isUndyingSoul",
	"isHusk"
}

local function isRealAlly(unit)
	if not unit or unit.side ~= "ally" then
		return false
	end

	for _, field in ipairs(SUMMON_FLAG_FIELDS) do
		if unit[field] then
			return false
		end
	end

	return true
end

local function hasSelfDestructImprint(unit)
	for _, imprint in pairs(unit and unit.imprints or {}) do
		if imprint and imprint.id == "self_destruct" then
			return true
		end
	end

	return false
end

-- Applies the pending faction attack-speed bonus to the unit's cooldown,
-- then clears all per-battle faction state fields.
local function resetFactionUnit(unit, applyBonus)
	if type(unit) ~= "table" then
		return
	end

	local bonus = math.max(0, tonumber(unit._factionAspdBonus) or 0)

	if applyBonus ~= false and bonus > 0 and (tonumber(unit.coolTicks) or 0) > 0 and unit.coolTicks < 999999 then
		unit.coolTicks = math.max(1, math.ceil(unit.coolTicks * (1 + bonus)))
	end

	unit._factionForestRecoveryUsed = nil
	unit._factionForestLastHP = nil
	unit._factionForestRecoveryT = nil
	unit._factionShieldHP = nil
	unit._factionShieldMax = nil
	unit._factionShieldHitT = nil
	unit._factionShieldLastHP = nil
	unit._factionAspdBonus = nil
	unit._factionOutlawProcT = nil
	unit._factionTribeMomentumLost = nil
	unit._miracleRise = nil
	unit._miracleHidden = nil
	unit._miracleDown = nil
end

local function percentAmount(base, pct)
	return math.max(1, math.floor(math.max(0, tonumber(base) or 0) * math.max(0, tonumber(pct) or 0) * 0.01 + 0.5))
end

local function pushHealPopup(bf, amt)
	bf.damagePopups = bf.damagePopups or {}

	table.insert(bf.damagePopups, {
		kind = "heal",
		t = 0,
		dur = 0.8,
		amt = amt,
		stackIdx = math.min(1, #bf.damagePopups)
	})

	if #bf.damagePopups > 2 then
		table.remove(bf.damagePopups, 1)
	end
end

local function showHeal(bf, unit, amt)
	unit.hpbarShowT = math.max(unit.hpbarShowT or 0, 1.2)
	unit.healPlus = {
		t = 0,
		dur = 0.72,
		spriteAlpha = 0.9,
		spriteTint = true,
		amount = amt,
		spriteColor = {
			0.32,
			0.95,
			0.42
		}
	}

	pushHealPopup(unit, amt)

	if bf then
		bf.vfxList = bf.vfxList or {}

		table.insert(bf.vfxList, {
			kind = "healing_aura_pop",
			drift = 18,
			t = 0,
			scale = 3.2,
			dur = 0.8,
			target = unit,
			color = {
				0.2,
				0.9,
				0.4
			}
		})
		table.insert(bf.vfxList, {
			scale = 2.4,
			t = -0.15,
			kind = "healing_aura_pop",
			offsetX = 8,
			dur = 0.7,
			drift = 12,
			offsetY = 4,
			target = unit,
			color = {
				0.3,
				0.95,
				0.5
			}
		})
	end
end

local function countUndeadDeath(unit)
	local syn = unit and unit.factionSynergy

	if not syn or not syn.undead or not syn.undead.value then
		return
	end

	syn.deaths = math.min(factionData.getSynergyDef("undead").maxStacks or 10, (syn.deaths or 0) + 1)
end

-- Whether a hit from this enemy unit counts as a direct (non-DoT) hit.
local function isDirectHit(unit, flags)
	if not unit or unit.side ~= "enemy" then
		return false
	end

	if unit.isFirebreatherBurn or unit.isPoison or unit.isDamageOverTime then
		return false
	end

	local f = flags or {}

	return not f.factionAbyssShared and not f.dot and not f.poison and not f.burn and not f.indirect and not f.damageOverTime and f.directDamage ~= false
end

local function synergyClock(unit)
	local syn = unit and unit.factionSynergy

	return tonumber(syn and syn.clock) or 0
end

local function miracleSynergy(unit)
	local syn = unit and unit.factionSynergy

	return syn and syn.celestial and syn.celestial.value and not syn.miracleUsed and unit.mode == "battle" and syn or nil
end

-- ---------------------------------------------------------------------------
-- Shared targeting / eligibility predicates and small data helpers
-- ---------------------------------------------------------------------------

local PENDING_SHOT_FIELDS = {
	"_pendingTwinBolt",
	"_pendingTripleShot",
	"_pendingPrecisionShot",
	"_pendingHeadshot"
}

local function isOathAlly(unit)
	return unit and unit.side == "ally" and unit.alive and not unit.dying and (unit.hp or 0) > 0 and not unit.isSummon and not unit.isShadowMinion and not unit.isFireSpirit and not unit.isUndyingSoul and not unit.isTower and (not unit.sym or not unit.sym:find("ENEMY_", 1, true))
end

local function isShieldAlly(unit)
	return unit and unit.side == "ally" and unit.alive and not unit.dying and (unit.hp or 0) > 0 and not unit.isSummon and not unit.isShadowMinion and not unit.isUndyingSoul and not unit._venomMawSwallowed and not unit._succubusCharm and not unit._wastelandPiperCharm
end

-- Whether two units share a lane (stage 6 splits the field into two lanes).
local function sameLane(bf, a, b)
	if require("src.game.unit_abilities").dimensional_duel.separated(bf, a, b) then
		return false
	end

	if tonumber(bf.stage or bf.currentStage or 1) ~= 6 then
		return true
	end

	local rift = require("src.game.combat").stage6_rift
	local laneA = rift.entityLane(bf, a)
	local laneB = rift.entityLane(bf, b)

	local function waveLaneOf(unit)
		return unit._stage6WaveLane == "upper" and -1 or unit._stage6WaveLane == "lower" and 1 or nil
	end

	laneA = laneA or waveLaneOf(a)
	laneB = laneB or waveLaneOf(b)

	return laneA ~= nil and laneB ~= nil and laneA == laneB
end

local function frontlineArmorPurchase(bf)
	for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
		if purchase.key == "FrontlineArmor" or purchase.id == "06" then
			return purchase
		end
	end
end

local function isFrontlineCandidate(unit)
	return unit and not unit.isSummon and not unit.isShadowMinion and not unit.isFireSpirit and not unit.isUndyingSoul and not unit._watchtowerSeated and not unit._watchtower and not unit.isWoodenWatchtower and (not unit.sym or not unit.sym:find("ENEMY_", 1, true))
end

-- The frontmost candidate on the roster (largest x, then largest y).
local function frontlineTarget(bf)
	local best, bestIdx, bestX, bestY = nil, nil, nil, nil

	for idx, unit in ipairs(bf.rosterUnits or {}) do
		if isFrontlineCandidate(unit) then
			local ux = tonumber(unit.x) or 0
			local uy = tonumber(unit.y) or 0

			if not best or bestX < ux or (ux == bestX and bestY < uy) then
				bestY = uy
				bestX = ux
				bestIdx = idx
				best = unit
			end
		end
	end

	return best, bestIdx
end

local function isAliveLoose(unit)
	return unit and unit.alive ~= false and not unit.dying and (tonumber(unit.hp) or 1) > 0
end

local function subclassValue(map, unit)
	for _, key in ipairs({
		unit and unit.subclassName,
		unit and unit.subclass,
		unit and unit.subclassKey
	}) do
		if key and map[key] then
			return map[key]
		end
	end

	return 0
end

local function isAliveLooseB(unit)
	return unit and unit.alive ~= false and not unit.dying and (tonumber(unit.hp) or 1) > 0
end

-- Per-frame alpha masks ("BODY") for a sprite sheet's idle animation.
local function buildBodyMasks(sheet)
	local imageData = sheet.imageData
	local frames = {}

	for frameIdx, quad in ipairs(sheet.quads.idle) do
		local vx, vy, vw, vh = quad:getViewport()
		local mask = {
			w = vw,
			h = vh
		}

		for row = 0, vh - 1 do
			for col = 0, vw - 1 do
				local _, _, _, alpha = imageData:getPixel(vx + col, vy + row)

				mask[row * vw + col] = alpha > 0
			end
		end

		frames[frameIdx] = mask
	end

	return frames
end

-- Lowest opaque row of the camel sprite's first idle frame (cached).
local function camelFootRow(sheet)
	if sheet._camelFootRow == nil then
		local found = false
		local quad = sheet.imageData and sheet.quads and sheet.quads.idle and sheet.quads.idle[1]

		if quad then
			local vx, vy, vw, vh = quad:getViewport()

			for row = vh - 1, 0, -1 do
				for col = 0, vw - 1 do
					local _, _, _, alpha = sheet.imageData:getPixel(vx + col, vy + row)

					if alpha > 0 then
						found = row

						break
					end
				end

				if found then
					break
				end
			end
		end

		sheet._camelFootRow = found
	end

	return sheet._camelFootRow or nil
end

-- Whether a damage packet is a clean direct hit (no DoT / self-cost flags).
local function isCleanDamage(unit, flags)
	flags = flags or {}

	if unit and (unit.isPoison or unit.isFirebreatherBurn or unit.isDragonkinBurn or unit.isDamageOverTime) then
		return false
	end

	return not flags.dot and not flags.poison and not flags.bleed and not flags.burn and not flags.damageOverTime and not flags.hpCost and not flags.hpLoss and not flags.healthCost and not flags.selfDamage and not flags.battlefieldLock and not flags.factionAbyssShared and not flags.sharedDamage and not flags.damageShared
end

local function isAliveBasic(unit)
	return unit and unit.alive and not unit.dying and (unit.hp or 0) > 0
end

local function isAllyCombatant(unit)
	return unit and unit.side == "ally" and unit.alive and not unit.dying and (unit.hp or 0) > 0 and not unit.isSummon and not unit.isShadowMinion and not unit.isFireSpirit and not unit.isUndyingSoul and not unit.isTower and not unit.isClone and not unit._succubusCharm and not unit._wastelandPiperCharm
end

local function pickCrossfireMember(bf, ranged)
	local best, bestAtk = nil, nil

	for _, unit in ipairs(bf.allies or {}) do
		if bf._crossfireFlare.members[unit] and unit.canBasic and unit.ranged == ranged and isAllyCombatant(unit) and (not best or bestAtk < unit.atk) then
			bestAtk = unit.atk
			best = unit
		end
	end

	return best
end

local function isEnemyTarget(unit)
	return unit and unit.side == "enemy" and unit.alive and not unit.dying and (unit.hp or 0) > 0 and not unit.isUndyingSoul and not unit._venomMawSwallowed and not unit._tricksterCharm
end

local randomOptionData = require("src.data.randomoption")

local function randomOption24(bf)
	for _, opt in ipairs(bf and (bf.randomOptions or bf.randomOption and {
		bf.randomOption
	}) or {}) do
		if tostring(opt.id) == "24" then
			return opt
		end
	end
end

local function hasRandomOption29(bf)
	if bf.randomOptions then
		for _, opt in ipairs(bf.randomOptions) do
			if tostring(opt.id) == "29" then
				return true
			end
		end

		return false
	end

	return bf.randomOption and tostring(bf.randomOption.id) == "29" and true or false
end

local skillData = require("src.data.skill")

local function randomOption30Value(bf)
	for _, opt in ipairs(bf and (bf.randomOptions or bf.randomOption and {
		bf.randomOption
	}) or {}) do
		if tostring(opt.id) == "30" then
			return math.max(0, math.min(0.35, math.abs(tonumber(tostring(opt.variant and opt.variant.value or ""):match("[-+]?%d+%.?%d*")) or 15) / 100))
		end
	end
end

local function isVanguardAlly(unit)
	return unit and unit.side == "ally" and unit.alive and not unit.dying and (unit.hp or 0) > 0 and not unit.isSummon and not unit.isShadowMinion and not unit.isFireSpirit and not unit.isUndyingSoul and (not unit.sym or not unit.sym:find("ENEMY_", 1, true))
end

local function waveTimeAccA(bf)
	return tonumber(bf and bf._waveTimeAcc) or 0
end

local GRADE_LETTERS = {
	S = true,
	H = true,
	D = true,
	W = true,
	A = true,
	M = true
}

local function dustCloakPurchase(bf)
	for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
		if purchase.key == "DustCloak" or tostring(purchase.id) == "07" then
			return purchase
		end
	end
end

local function isDustCloakCandidate(unit)
	return unit and unit.side ~= "enemy" and not unit.isSummon and not unit.isShadowMinion and not unit.isFireSpirit and not unit.isUndyingSoul and not unit.isTower and not unit.isDecoyDummy and (type(unit.sym) ~= "string" or not unit.sym:find("ENEMY_", 1, true))
end

local function stageNumber(bf)
	return math.max(1, math.floor(tonumber(bf and (bf.stage or bf.currentStage or bf.selectedStage) or 1) or 1))
end

local function allyDrawSize(bf)
	return math.max(32, math.floor((tonumber(bf and bf.ui and bf.ui.battle and bf.ui.battle.allySize32) or 32) / 32) * 32)
end

local function stage4PuddleLayout(bf)
	if stageNumber(bf) ~= 4 then
		return nil
	end

	if not bf._stage4PuddleLayout then
		local fn = rawget(_G, "__slotStage4PuddleActiveLayout")

		if type(fn) == "function" then
			pcall(fn, bf)
		end
	end

	return bf._stage4PuddleLayout
end

-- The three placement regions of the healing spring, as {x1, x2, y1, y2}.
local function healingSpringRegions(bf, inset, rowSplit)
	local area = bf.area
	local x0, y0, x1, y1 = bf:getRosterClamp(area)
	local half = math.floor(allyDrawSize(bf) * 0.5)
	local hi = x1 + half
	local lo = x1 - half
	local top = math.max(hi, lo + rowSplit + 1)
	local bot = math.min(y1 + half, y1 + half - rowSplit - 1)

	return {
		{
			x0,
			y0,
			top,
			bot
		},
		{
			area.x + inset + 2,
			area.x + area.w * 0.6,
			top,
			bot
		},
		{
			area.x + inset + 2,
			area.x + area.w * 0.6,
			math.max(lo + rowSplit + 1, hi - rowSplit),
			bot
		}
	}
end

local function healingSpringRegionsFront(bf, inset, rowSplit)
	local area = bf.area
	local regions = healingSpringRegions(bf, inset, rowSplit)
	local top = regions[1][3]
	local bot = regions[1][4]
	local midA = area.x + area.w * 0.34
	local midB = area.x + area.w * 0.66

	table.insert(regions, 1, {
		midA,
		midB,
		regions[3][3],
		bot
	})
	table.insert(regions, 1, {
		midA,
		midB,
		top,
		bot
	})
	table.insert(regions, 1, {
		area.x + area.w * M.healing_spring.FRONT[1],
		area.x + area.w * M.healing_spring.FRONT[2],
		top,
		bot
	})

	return regions
end

local function isSpringTarget(bf, unit)
	return unit and unit.side == "ally" and unit.alive and not unit.dying and (tonumber(unit.hp) or 0) > 0 and not unit.isDecoyDummy and not unit.isTower and not unit.isUndyingSoul and not unit.isGuardianGolem and not unit._venomMawSwallowed and not unit._dimensionalPocket and not unit._marshDriveAir and not unit._spaceCavalryGravityJump and not M.wooden_watchtower.mounted(unit)
end

local function isAliveAfterStored(unit)
	return unit and unit.alive and not unit.dying and (tonumber(unit.hp) or 0) - math.max(0, tonumber(unit._storedDamage) or 0) > 0
end

local function marshFootPoint(bf, unit)
	if bf.entityMarshFootPoint then
		return bf:entityMarshFootPoint(unit, tonumber(bf.ui and bf.ui.battle and bf.ui.battle.allySize32) or 32)
	end

	return tonumber(unit.x) or 0, tonumber(unit.y) or 0
end

local function isChaliceHolder(unit)
	return unit and unit.side == "ally" and unit.alive and not unit.dying and not unit.isDecoyDummy and not unit.isTower and not unit.isGuardianGolem and not unit.isUndyingSoul and (tonumber(unit.maxhp) or 0) > 0
end

-- ---------------------------------------------------------------------------
-- tunnel (item 27): a digger ally burrows under the field and strikes
-- ---------------------------------------------------------------------------

local function tunnelOwned(bf)
	for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
		if purchase.key == "Tunnel" or tostring(purchase.id) == "27" then
			return purchase
		end
	end
end

-- Picks the rightmost targetable enemy (for the tunnel digger's strike).
local function pickTunnelTarget(bf, force)
	local enemyEntry = require("src.game.combat").enemy_entry
	local duel = require("src.game.unit_abilities").dimensional_duel
	local best = nil

	for _, enemy in ipairs(bf.enemies or {}) do
		if isAliveAfterStored(enemy) and not enemy._tricksterCharm and not enemy._venomMawSwallowed and not enemy._shadowConsumed and not enemy.isCrystalGuardWall and not duel.of(enemy) and (force or enemyEntry.canBeTargeted(bf, enemy)) and (not best or (enemy.x or 0) > (best.x or 0)) then
			best = enemy
		end
	end

	return best
end

local function groundPoint(bf, unit)
	if bf.entityGroundPoint then
		local gx, gy = bf:entityGroundPoint(unit)

		if gx and gy then
			return gx, gy
		end
	end

	return unit.x or 0, (unit.y or 0) + 32
end

-- Shifts a unit (and its collision offsets) by (dx, dy).
local function shiftPosition(unit, dx, dy)
	unit.y = (unit.y or 0) + dy
	unit.x = (unit.x or 0) + dx

	for _, field in ipairs({
		"colX",
		"_bodyColX"
	}) do
		if unit[field] then
			unit[field] = unit[field] + dx
		end
	end

	for _, field in ipairs({
		"colY",
		"_bodyColY"
	}) do
		if unit[field] then
			unit[field] = unit[field] + dy
		end
	end
end

local function finishTunnel(unit)
	local state = unit._tunnel

	if unit._tunnel and rawget(unit, "_skyborne") == state.sky then
		unit._skyborne = nil
	end

	unit._tunnelHidden = nil
	unit._tunnelBusy = nil

	if state then
		state.sink.finished = true
		state.phase = "done"
	end
end

M.tunnel = {
	UNDER = 2,
	OUT = 0.4,
	RISE_BEHIND = 25,
	ENTRY = 30,
	WAIT = 2,
	IN = 0.5,
	owned = tunnelOwned,
	eligible = function (unit)
		return unit and unit.side ~= "enemy" and unit.alive and not unit.dying and not unit.isSummon and not unit.isClone and not unit.isMirror and not unit.isShadowMinion and not unit.isFireSpirit and not unit.isUndyingSoul and not unit.isTower and not unit.isWoodenWatchtower and not unit.isDecoyDummy and not unit.isGuardianGolem and not unit.isSoulSplit and (type(unit.sym) ~= "string" or not unit.sym:find("ENEMY_", 1, true)) and not M.wooden_watchtower.mounted(unit) and M.dust_cloak.baseRange(unit) < 100
	end,
	digger = function (bf)
		local best = nil

		for _, ally in ipairs(bf.allies or {}) do
			if M.tunnel.eligible(ally) and not M.wasteland_camel.rides(bf, ally) and (not best or (ally.x or 0) < (best.x or 0)) then
				best = ally
			end
		end

		return best
	end,
	target = function (bf)
		return pickTunnelTarget(bf, false)
	end,
	coming = function (bf)
		if bf._enemySpawnQueue and not bf._enemySpawned then
			return true
		end

		local enemyEntry = require("src.game.combat").enemy_entry

		for _, enemy in ipairs(bf.enemies or {}) do
			if isAliveAfterStored(enemy) and not enemyEntry.canBeTargeted(bf, enemy) then
				return true
			end
		end

		return false
	end,
	destination = function (bf, unit)
		local area = bf.area or {
			x = 0,
			w = 0
		}
		local destX = math.max(tonumber(bf.allyBattleMinX) or (area.x or 0) + 22, math.min(tonumber(bf.allyBattleMaxX) or (area.x or 0) + (area.w or 0) - 22, (unit.x or 0) + M.tunnel.RISE_BEHIND))
		local destY = unit.y or 0

		if bf.getRosterClamp then
			local _, _, clampMinY, clampMaxY = bf:getRosterClamp(area)

			destY = math.max(clampMinY, math.min(clampMaxY, destY))
		end

		return destX, destY
	end,
	beginBattle = function (bf)
		bf._tunnel = nil

		for _, ally in ipairs(bf.allies or {}) do
			if ally._tunnel then
				finishTunnel(ally)
			end

			ally._tunnelStrike = nil
			ally._tunnel = nil
		end

		if not tunnelOwned(bf) then
			return
		end

		local digger = M.tunnel.digger(bf)

		if not digger then
			return
		end

		local gx, gy = groundPoint(bf, digger)
		local state = {
			phase = "dig",
			t = 0,
			unit = digger,
			bf = bf,
			sky = {
				tunnel = true
			},
			from = {
				x = gx,
				footY = gy
			},
			sink = {
				t = 0,
				outT = M.tunnel.OUT,
				inT = M.tunnel.IN
			}
		}

		digger._tunnelBusy = true
		digger._tunnel = state
		digger._skyborne = state.sky
		digger._meleeLoop = false
		digger.shotPending = false
		digger.pendingTarget = nil
		digger.target = nil
		bf._tunnel = state

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "Tunnel", false)
		end
	end,
	busy = function (bf, unit)
		local state = unit and unit._tunnel

		return state ~= nil and state.phase ~= "done" and unit._tunnelBusy == true
	end
}

M.tunnel.protected = M.tunnel.busy

M.tunnel.update = function (bf, dt)
	local state = bf and bf._tunnel

	if not state then
		return
	end

	local unit = state.unit

	if state.phase == "done" then
		state.t = state.t + math.max(0, dt or 0)

		if state.t - (state.riseAt or 0) > 2 then
			bf._tunnel = nil
		end

		return
	end

	if bf.mode ~= "battle" or not unit or not unit.alive or unit.dying or unit._tunnel ~= state then
		if unit and unit._tunnel == state then
			finishTunnel(unit)
		end

		bf._tunnel = nil

		return
	end

	dt = math.max(0, dt or 0)
	state.t = state.t + dt
	unit._meleeLoop = false
	unit.shotPending = false
	unit.pendingTarget = nil
	unit.target = nil

	local shadowStep = require("src.game.unit_abilities").shadow_step

	if state.phase == "dig" then
		state.sink.t = state.t
		state.sink.from = shadowStep.pose(bf, unit)

		if M.tunnel.OUT <= state.t then
			unit._tunnelHidden = true
			state.phase = "under"
		end
	end

	if state.phase == "under" then
		state.sink.t = M.tunnel.OUT

		local hasTarget = M.tunnel.target(bf)
		local anyComing = not hasTarget and M.tunnel.coming(bf)

		if hasTarget then
			state.found = true
		end

		local destTarget = hasTarget

		if not destTarget then
			if state.found or not anyComing then
				destTarget = nil
			else
				destTarget = pickTunnelTarget(bf, true)
			end
		end

		if destTarget then
			local destX, destY = M.tunnel.destination(bf, destTarget)
			local gx, gy = groundPoint(bf, unit)

			state.dest = {
				x = gx + destX - unit.x,
				footY = gy + destY - unit.y,
				cx = destX,
				cy = destY,
				target = destTarget
			}
		end

		if M.tunnel.UNDER <= state.t and (state.found or (anyComing and M.tunnel.ENTRY or M.tunnel.WAIT) <= state.t - M.tunnel.UNDER) then
			if state.found and state.dest then
				shiftPosition(unit, state.dest.cx - unit.x, state.dest.cy - unit.y)

				local laneX, laneY = M.stage6_rift.clampDestinationToLane(bf, unit, unit.x, unit.y)

				shiftPosition(unit, (laneX or unit.x) - unit.x, (laneY or unit.y) - unit.y)
				unit._attackFacing = -1
				unit.facing = -1
			end

			local gx, gy = groundPoint(bf, unit)

			state.dest = {
				x = gx,
				footY = gy,
				cx = unit.x,
				cy = unit.y
			}
			unit._tunnelHidden = nil
			state.riseAt = state.t
			state.phase = "rise"
		end
	end

	if state.phase == "rise" then
		state.sink.t = M.tunnel.OUT + state.t - state.riseAt
		state.sink.to = shadowStep.pose(bf, unit)

		if M.tunnel.IN <= state.t - state.riseAt then
			local itemMod = require("src.game.item")
			local item = itemMod.getById("27") or tunnelOwned(bf) or {}

			unit._tunnelStrike = tonumber(itemMod.levelValue(tunnelOwned(bf) or item, "strikeBonus", item.strikeBonus or 0.8)) or 0.8

			finishTunnel(unit)
		end
	end
end

M.tunnel.damage = function (bf, src, dmg, unit, flags)
	local strike = unit and unit._tunnelStrike

	if not strike or bf.mode ~= "battle" then
		return dmg
	end

	if flags and (flags.itemDamage or flags.fromItem or flags.noProcs or flags.indirect or flags.dot or flags.burn or flags.poison or flags.bleed or flags.damageOverTime or flags.reflected or flags.reflection or flags.imprintDamage or flags.awakeningDamage or flags.directDamage == false) then
		return dmg
	end

	unit._tunnelStrike = nil

	return dmg * (1 + strike)
end

-- ---------------------------------------------------------------------------
-- More shared helpers (item predicates, anchors, DoT scheduling)
-- ---------------------------------------------------------------------------

local function isMagicAlly(unit)
	return unit and unit.side == "ally" and unit.sym == "M" and unit.alive and not unit.dying and (tonumber(unit.hp) or 0) > 0 and not unit.isSummon and not unit.isClone and not unit.isMirror and not unit.isShadowMinion and not unit.isUndyingSoul and not unit._venomMawSwallowed and not unit._dimensionalPocket and not unit._marshDriveAir
end

local function isPanelCandidate(unit)
	return unit and not unit.isSummon and not unit.isClone and not unit.isMirror and not unit.isShadowMinion and not unit.isFireSpirit and not unit.isUndyingSoul and not unit.isTower and not unit.isWoodenWatchtower and not unit.isDecoyDummy and not unit.isGuardianGolem and (type(unit.sym) ~= "string" or not unit.sym:find("ENEMY_", 1, true))
end

local function hasBurningHeart(unit)
	return isPanelCandidate(unit) and unit.side == "ally" and unit.alive and not unit.dying
end

local function heartHpValue(amount)
	return math.max(1, math.floor(math.max(1, tonumber(amount) or 1) * M.burning_heart.HP + 0.5))
end

local ITEM_PANEL_FIELDS = {
	"_itemPanelHover",
	"_itemPanelClickPop",
	"_itemPanelShapeRipple",
	"_itemPanelRipple",
	"_itemPanelCooldown",
	"_itemPanelDrop"
}

local function preciseMarkAnchor(bf, unit)
	if bf.computePreciseMarkAnchor then
		local ok, ax, ay = pcall(bf.computePreciseMarkAnchor, bf, unit)

		if ok and ax then
			return ax, ay
		end
	end

	return unit.x or 0, unit.y or 0
end

local function rustyLevelValue(bf, key, fallback)
	local owned = M.rusty_blade.owned(bf)

	if not owned then
		return 0
	end

	return tonumber(require("src.game.item").levelValue(owned, key, (require("src.game.item").getById("64") or owned)[key] or fallback)) or 0
end

local function isPiperAlly(unit)
	return unit and unit.alive and not unit.dying and unit.side == "ally" and not unit.isSummon and not unit.isClone and not unit.isUndyingSoul and not unit.isShadowMinion and not unit.isFireSpirit and not unit.isTower and not unit.isWoodenWatchtower and not unit.isDecoyDummy and not unit.isGuardianGolem and (type(unit.sym) ~= "string" or not unit.sym:find("ENEMY_", 1, true))
end

local BOOMERANG_HIT_FLAGS = {
	basicAttack = false,
	itemDamage = true,
	noProcs = true,
	fromItem = true,
	ancientBoomerang = true,
	battleSkillDamage = false
}

local function deliverBoomerangHit(hit, target, callback)
	if callback then
		local flags = {}

		for k, v in pairs(BOOMERANG_HIT_FLAGS) do
			flags[k] = v
		end

		callback(target, hit.damage, hit.source, nil, flags)
	end
end

-- Sweeps the boomerang's path segment, registering hits on enemies touched.
local function boomerangSweep(bf, proj, fromX, fromY, seen, onHit)
	local dx = proj.x - fromX
	local dy = proj.y - fromY
	local steps = math.max(1, math.ceil(math.sqrt(dx * dx + dy * dy) / M.ancient_boomerang.STEP))
	local enemyEntry = require("src.game.combat").enemy_entry
	local duel = require("src.game.unit_abilities").dimensional_duel

	for _, enemy in ipairs(bf.enemies or {}) do
		if not seen[enemy] and isAliveAfterStored(enemy) and not enemy._tricksterCharm and not enemy._venomMawSwallowed and (not proj.lane or M.stage6_rift.entityLane(bf, enemy) == proj.lane) and not duel.separated(bf, proj.owner, enemy) and enemyEntry.canBeTargeted(bf, enemy) then
			for i = 1, steps do
				local t = i / steps

				if M.ancient_boomerang.touches(enemy, fromX + dx * t, fromY + dy * t) then
					seen[enemy] = proj.age

					local outT = seen == proj.back and proj.out[enemy]

					if outT and proj.age - outT < M.ancient_boomerang.GAP then
						proj.due[#proj.due + 1] = {
							e = enemy,
							at = outT + M.ancient_boomerang.GAP
						}

						break
					end

					deliverBoomerangHit(proj, enemy, onHit)

					break
				end
			end
		end
	end
end

local function isBossLike(unit)
	return unit.isBoss or unit.isFinalBoss or unit.finalBoss or unit.isMiniBoss
end

local function entrySize(bf)
	return math.max(32, math.floor((tonumber(bf._enemyEntrySize) or tonumber(bf.ui and bf.ui.battle and bf.ui.battle.allySize32) or 64) / 32) * 32)
end

local function marshFootPointSized(bf, unit, size)
	if bf.entityMarshFootPoint then
		return bf:entityMarshFootPoint(unit, size)
	end

	return tonumber(unit.x) or 0, tonumber(unit.y) or 0
end

local function isEnemyAfterStored(unit)
	return unit and unit.side == "enemy" and unit.alive and not unit.dying and (tonumber(unit.hp) or 0) - math.max(0, tonumber(unit._storedDamage) or 0) > 0
end

local function bodyCenter(unit)
	if unit._bodyColX and unit._bodyColW and unit._bodyColY and unit._bodyColH then
		return unit._bodyColX + unit._bodyColW * 0.5, unit._bodyColY + unit._bodyColH * 0.5
	end

	return tonumber(unit.x) or 0, tonumber(unit.y) or 0
end

local function isDemonPactCandidate(unit)
	return unit ~= nil and not unit.isSummon and not unit.isClone and not unit.isMirror and not unit.isShadowMinion and not unit.isFireSpirit and not unit.isUndyingSoul and not unit.isTower and not unit.isWoodenWatchtower and not unit.isDecoyDummy and not unit.isGuardianGolem and not unit.isSoulSplit and not unit.summonOwner and not unit.cloneOwner and (type(unit.sym) ~= "string" or not unit.sym:find("ENEMY_", 1, true))
end

local function hasActiveSkill(unit)
	if not isDemonPactCandidate(unit) then
		return false
	end

	local skill = require("src.data.skill").getSkillsForUnit(unit)[1]
	local runtime = skill and skill.runtime

	return skill ~= nil and skill.activationType == "active" and runtime ~= nil and (tonumber(runtime.cooldown or skill.cooldown) or 0) > 0 and (unit.rank or 1) >= (tonumber(runtime.minRank or skill.minRank) or 3)
end

-- The COUNT highest-attack units, in descending attack order.
local function topTargetsByAtk(units, atkOf)
	local scored = {}

	for idx, unit in ipairs(units) do
		scored[#scored + 1] = {
			u = unit,
			atk = atkOf(unit),
			order = idx
		}
	end

	table.sort(scored, function (a, b)
		if a.atk == b.atk then
			return a.order < b.order
		end

		return b.atk < a.atk
	end)

	local out = {}

	for i = 1, math.min(M.demon_pact.COUNT, #scored) do
		out[i] = scored[i].u
	end

	return out
end

local function subclassTaggedA(unit, map)
	return map and (map[unit.subclass] or map[unit.subclassName] or map[unit.subclassKey])
end

local function magnetBootsOwned(bf)
	for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
		if purchase.key == "MagnetBoots" or tostring(purchase.id) == "79" then
			return purchase
		end
	end
end

M.magnet_boots = {
	owned = magnetBootsOwned,
	multiplier = function (bf)
		local owned = magnetBootsOwned(bf)

		if not owned then
			return 1
		end

		local itemMod = require("src.game.item")

		return math.max(0, math.min(1, 1 - (tonumber(itemMod.levelValue(owned, "knockbackReduction", (itemMod.getById("79") or owned).knockbackReduction or {
			0.4,
			0.6,
			0.8
		})) or 0)))
	end,
	update = function (bf)
		local mult = M.magnet_boots.multiplier(bf)

		for _, ally in ipairs(bf and bf.allies or {}) do
			ally._magnetBoots = mult < 1 and mult or nil
		end
	end
}

M.magnet_boots.beginBattle = M.magnet_boots.update

M.magnet_boots.of = function (unit)
	if not unit or unit.side == "enemy" then
		return 1
	end

	return tonumber(unit._magnetBoots) or 1
end

M.magnet_boots.landing = function (unit, fromX, fromY, toX, toY)
	local mult = M.magnet_boots.of(unit)

	if mult >= 1 or not tonumber(fromX) or not tonumber(fromY) or not tonumber(toX) or not tonumber(toY) then
		return toX, toY
	end

	return fromX + (toX - fromX) * mult, fromY + (toY - fromY) * mult
end

local PRIMAL_MAGE_NAMES = {
	["원시법사"] = true,
	["야생법사"] = true
}

local PENDING_HIT_FIELDS = {
	"_pendingWarriorHit",
	"_pendingMagnusHit",
	"_pendingSpearHit",
	"_pendingCavalryHit",
	"_pendingDuelistHit",
	"_pendingSummonHit"
}

local function subclassTaggedB(unit, map)
	return map and (map[unit.subclass] or map[unit.subclassName] or map[unit.subclassKey])
end

local function isAttackBusy(unit)
	if unit.shotPending then
		return true
	end

	for _, field in ipairs(PENDING_HIT_FIELDS) do
		if unit[field] then
			return true
		end
	end

	local animName = unit.anim and unit.anim.name

	return animName == "attack" or animName == "attack2" or animName == "attack3" or animName == "throw" or animName == "shield" or animName == "skill" or animName == "drink"
end

local function rangeEllipseYScale(bf)
	return math.max(0.1, math.min(1, tonumber(bf and bf.ui and bf.ui.battle and bf.ui.battle.rangeEllipseYScale) or 0.5))
end

local function groundPointRaw(bf, unit)
	if bf.entityGroundPoint then
		return bf:entityGroundPoint(unit)
	end

	return tonumber(unit.x) or 0, tonumber(unit.y) or 0
end

local GALE_HIT_FLAGS = {
	basicAttack = false,
	itemDamage = true,
	galeSword = true,
	noProcs = true,
	singleProjectile = true,
	fromItem = true,
	battleSkillDamage = false
}

local function galeSwingUpdate(bf, unit)
	local swing = unit._galeSwing
	local busy = false

	for _, field in ipairs(PENDING_HIT_FIELDS) do
		if unit[field] then
			busy = true
		end
	end

	if not M.gale_sword.eligible(unit) or not M.gale_sword.free(unit) or busy or unit.shotPending or not unit.anim or unit.anim.name ~= swing.anim or M.gale_sword.engaged(bf, unit) then
		unit._galeSwing = nil
		unit._galeSwordCd = M.gale_sword.RETRY

		return
	end

	if (unit.anim.frame or 1) < swing.frame then
		return
	end

	unit._galeSwing = nil

	local target = swing.target

	if not isAliveAfterStored(target) or not M.gale_sword.rangedAllowed(bf, unit, target) then
		target = M.gale_sword.pick(bf, unit)
	end

	if target then
		M.gale_sword.launch(bf, unit, target)
	end
end

local function smoothstep(x)
	x = math.max(0, math.min(1, x))

	return x * x * (3 - 2 * x)
end

local function isStage6(bf)
	return math.floor(tonumber(bf and (bf.stage or bf.currentStage or bf.selectedStage) or 1) or 1) == 6
end

local function canCrossRift(unit)
	return M.gale_sword.eligible(unit) and M.gale_sword.free(unit) and not unit._marshDriveAir and not unit._shadowWing and not M.wasteland_camel.riding(unit)
end

local function clearRiftSafeWing(unit)
	unit._stage6RiftSlideSign = nil
	unit._stage6RiftSafeY = nil
	unit._stage6RiftSafeX = nil
end

local function startMarshLeap(unit, seg)
	local lookSeg = (M.shadow_wing.LOOKS[seg.look] or M.shadow_wing.LOOKS.dash)[seg.seg]
	local startX = tonumber(unit.x) or 0
	local startY = tonumber(unit.y) or 0
	local landingX = startX
	local landingY = startY

	if lookSeg.move then
		landingX = seg.toX
		landingY = seg.toY
	end

	unit._marshDriveAir = {
		t = 0,
		height = 0,
		shadowWing = true,
		dur = lookSeg.dur,
		startX = startX,
		startY = startY,
		landingX = landingX,
		landingY = landingY
	}
	unit._shadowWingHidden = lookSeg.hidden or nil
end

local function launchShadowWing(bf, unit, lane)
	local toX, toY = M.shadow_wing.landing(bf, unit, lane)

	unit._shadowWing = {
		t = 0,
		phase = "fly",
		seg = 1,
		look = M.shadow_wing.LOOKS[M.shadow_wing.LOOK] and M.shadow_wing.LOOK or "dash",
		bf = bf,
		fromX = unit.x,
		fromY = unit.y,
		toX = toX,
		toY = toY,
		lane = lane
	}

	startMarshLeap(unit, unit._shadowWing)

	unit._posLerp = nil
	unit._kb = nil
	unit.shotPending = false
	unit._meleeLoop = false
	unit._casting = false
	unit._suppressAttack = true
	unit.target = nil
	unit.pendingTarget = nil

	local animName = unit.anim and tostring(unit.anim.name or "") or ""

	if unit.anim and (animName:sub(1, 6) == "attack" or animName == "throw" or animName == "reload") then
		unit.anim.t = 0
		unit.anim.frame = 1
		unit.anim.name = "idle"
	end

	clearRiftSafeWing(unit)
end

local function isCleanDamageB(unit, flags)
	flags = flags or {}

	return not unit.isPoison and not unit.isFirebreatherBurn and not unit.isDragonkinBurn and not unit.isDamageOverTime and not flags.dot and not flags.poison and not flags.bleed and not flags.burn and not flags.damageOverTime and not flags.hpCost and not flags.hpLoss and not flags.selfDamage and not flags.healthCost and not flags.factionAbyssShared and not flags.sharedDamage and not flags.damageShared
end

-- Decoy dummy units fake hp/maxhp/alive through this metatable.
local decoyMetatable = {
	__index = function (unit, key)
		if key == "hp" then
			return unit._decoyHP
		end

		if key == "maxhp" then
			return unit._decoyMaxHP
		end

		if key == "alive" then
			return unit._decoyHP > 0
		end
	end,
	__newindex = function (unit, key, value)
		if key == "hp" then
			rawset(unit, "_decoyHP", math.max(0, math.min(unit._decoyHP, tonumber(value) or 0)))
		elseif key == "alive" then
			if value == false then
				rawset(unit, "_decoyHP", 0)
			end
		elseif key ~= "maxhp" then
			rawset(unit, key, value)
		end
	end
}

-- Builds the tick schedule for a cursed mushroom death-DoT.
local function cursedDotSchedule(unit, dot, kind)
	if type(dot) ~= "table" then
		return
	end

	local clock = unit._cursedMushroomClock or 0
	local dur, delay, interval, dmg = nil, nil, nil, nil

	if kind == "poison" then
		dur = tonumber(dot.dur) or 0
		delay = 0.5 - (tonumber(dot.timer) or 0)
		interval = 0.5
		dmg = math.max(3, math.floor((tonumber(unit._cursedMushroomDeadMaxHP) or 0) * (tonumber(dot.maxHPFrac) or 0.012) * require("src.game.endless").poisonScale(unit) + 0.5))

		if unit._cursedMushroomDeadBoss and _G.__slotModifyBossDamageToEnemy then
			dmg = math.floor(__slotModifyBossDamageToEnemy(unit._cursedMushroomDeadBoss, nil, dmg, nil, unit) + 0.5)
		end
	elseif kind == "bleed" then
		dur = (tonumber(dot.dur) or 0) - (tonumber(dot.t) or 0)
		interval = math.max(0.01, tonumber(dot.tickInterval) or 0.5)
		delay = tonumber(dot.nextTick) or interval
		dmg = tonumber(dot.dmg) or 0
	else
		dur = tonumber(dot.t) or 0
		interval = 1
		delay = 1 - (tonumber(dot.tickT) or 0)
		dmg = tonumber(dot.damage or dot.tickDamage) or 0
	end

	if dur <= 0 or dmg <= 0 then
		return
	end

	delay = math.max(0, delay)

	local ticks = {}

	for i = 1, 1000 do
		local at = clock + delay + (i - 1) * interval

		if at > clock + dur + 1e-07 then
			break
		end

		ticks[#ticks + 1] = {
			at = at,
			damage = dmg
		}
	end

	if #ticks == 0 then
		return
	end

	return {
		next = 1,
		origin = dot,
		kind = kind,
		ticks = ticks,
		expiresAt = clock + dur
	}
end

-- Rescales a DoT schedule's remaining damage by a factor, keeping the
-- cumulative rounding consistent.
local function cursedDotRescale(schedule, factor, now)
	local out = {}
	local cum = 0
	local prev = 0

	for i = schedule.next, #schedule.ticks do
		local tick = schedule.ticks[i]

		if tick.at >= now - 1e-07 and tick.at <= schedule.expiresAt + 1e-07 then
			cum = cum + tick.damage

			local scaled = math.floor(cum * factor + 0.5)

			out[#out + 1] = {
				at = tick.at,
				damage = scaled - prev
			}
			prev = scaled
		end
	end

	if prev <= 0 then
		return
	end

	return {
		next = 1,
		origin = schedule.origin,
		kind = schedule.kind,
		ticks = out,
		expiresAt = schedule.expiresAt
	}
end

local spitecapWeakSet = setmetatable({}, {
	__mode = "k"
})

-- ---------------------------------------------------------------------------
-- Spitecap / antidote / rapid-fire / retaliation / gate helpers
-- ---------------------------------------------------------------------------

local function isSpitecapAlly(unit)
	return unit and unit.side == "ally" and unit.alive and not unit.dying and (unit.hp or 0) > 0 and not unit.isDecoyDummy and not unit.isItemEffect and not unit._itemOwner
end

local function spitecapPurchase(bf)
	for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
		if purchase.key == "Spitecap" then
			return purchase
		end
	end
end

local antidoteWeakSet = setmetatable({}, {
	__mode = "k"
})

local ANTIDOTE_KINDS = {
	"stingerPoison",
	"poison",
	"gazerAtkDown",
	"battleCryAtkDown",
	"chill",
	"observerSlow",
	"guardThrustSlow",
	"heavyKickSlow",
	"shackleArrowSlow",
	"galeBowSlow",
	"shrinkDebuff"
}

local function isSpitecapAllyB(unit)
	return unit and unit.side == "ally" and unit.alive and not unit.dying and (unit.hp or 0) > 0 and not unit.isDecoyDummy and not unit.isItemEffect and not unit._itemOwner
end

local function isArcherAlly(unit)
	return unit and unit.sym == "A" and unit.side == "ally" and unit.alive and not unit.dying and (unit.hp or 0) > 0 and not unit.isSummon and not unit.isClone and not unit.isShadowMinion and not unit.isUndyingSoul and not unit.isItemEffect and not unit.summonOwner and not unit.cloneOwner
end

local function shotReady(unit)
	return unit._twinBoltReady or unit._tripleShotReady or unit._precisionShotReady or unit._headshotReady or unit.skill and unit.skill.ready
end

local BOSS_BUSY_FIELDS = {
	"_bossSkillBusy",
	"_venomMawBusy",
	"_hellEnforcerExecution",
	"_caveDevourCasting",
	"_crescentRaiderFlurryState",
	"_doomDragonCast",
	"_cosmicPressureState",
	"_greatswordRiderMarshLeap",
	"_archRageCasting",
	"_eyeWarlockOrbPending",
	"_archRunePending",
	"_gazerGazeCasting",
	"_beholderGazePending",
	"_curseDollCasting",
	"_huntingCommandCasting",
	"_bloodMoonSlashCasting",
	"_bloodtailStingCasting",
	"_spineCarapaceCasting",
	"_lizardShamanSeedCasting",
	"_dragonkinBoilingCasting",
	"_lizardWarlordRoarCasting",
	"_batSummonCasting",
	"_summonPending",
	"_howlPending",
	"_berserkPending",
	"_berserkAuraPending",
	"_hellWitchSoulCasting"
}

local SHOT_READY_FIELDS = {
	"_twinBoltReady",
	"_tripleShotReady",
	"_precisionShotReady",
	"_headshotReady"
}

local function isAliveHp(unit)
	return unit and unit.alive and not unit.dying and (unit.hp or 0) > 0
end

local function retaliationReady(unit)
	if not isAliveHp(unit) or unit.side ~= "ally" or not unit.skill then
		return false
	end

	local def = skillData.get(unit.skill._skillDataId) or unit.primarySkillDef

	return def and def.activationType == "active" and def.runtime and (tonumber(unit.skill.cd) or 0) > 0 and (unit.rank or 1) >= (tonumber(unit.skill.minRank) or 3)
end

local function isActiveState(state)
	return state and (state.active or state.state == "active" or state.state == "casting" or state.state == "precast" or state.state == "pre")
end

local function anyShotReady(unit)
	for _, field in ipairs(SHOT_READY_FIELDS) do
		if unit[field] then
			return true
		end
	end

	return false
end

local function unitBusy(unit)
	local animName = unit.anim and unit.anim.name

	return unit._casting or unit._forceAnim or unit.shotPending or unit._volleyFollowup or unit._suppressAttack or isActiveState(unit.skill) or animName and animName ~= "idle" and animName ~= "walk"
end

local function isControlled(unit)
	return (unit.stunT or 0) > 0 or (unit.fearT or 0) > 0 or unit._venomMawSwallowed or unit._caveBasiliskPetrified or unit._oathHelmStone or unit._cosmicPressure or unit._wastelandPiperCharm or unit._succubusCharm or unit._marshDriveAir or unit._spaceWizardExchangeMotion or unit._escapeCloakRetreat or unit._hellEnforcerExecutionLock or unit._lizardWarlordSkillBlocked
end

local ANIM_PAIR = {
	"walk",
	"idle"
}

local FACING_PAIR = {
	1,
	-1
}

-- Widest left-edge reach of a unit's sprite over facings/anims/frames.
local function spriteReach(bf, unit, reach, inset)
	local left, _, width = bf:entitySpriteBoundsWorld(unit, reach)
	local best = nil

	if left and width and width > 0 then
		best = left - inset
	end

	local anim = unit.anim
	local savedFacing = unit.facing

	if anim then
		local savedName = anim.name
		local savedFrame = anim.frame

		for _, facing in ipairs(FACING_PAIR) do
			unit.facing = facing

			for _, name in ipairs(ANIM_PAIR) do
				for frame = 1, 16 do
					anim.frame = frame
					anim.name = name
					left, _, width = bf:entitySpriteBoundsWorld(unit, reach)

					if left and width and width > 0 then
						best = math.min(best or math.huge, left - inset)
					end
				end
			end
		end

		unit.facing = savedFacing
		anim.frame = savedFrame
		anim.name = savedName
	end

	return best or -reach * 0.5
end

local BEAST_CAVALRY_NAMES = {
	["Beast Cavalry"] = true,
	["환수기병"] = true,
	["환수기병 (Beast Cavalry)"] = true
}

local function thrustTargetAllowed(bf, attacker, target, pred, extraPred)
	if not target or not pred(target, attacker, bf) or not extraPred(attacker, target) or not M.stage6_rift.targetAllowed(bf, attacker, target) then
		return false
	end

	if tonumber(bf and (bf.stage or bf.currentStage)) == 6 then
		local targetLane = M.stage6_rift.entityLane(bf, target)
		local attackerLane = M.stage6_rift.entityLane(bf, attacker)

		if attackerLane == nil or attackerLane ~= targetLane then
			return false
		end
	end

	return true
end

local function thrustSelect(bf, attacker, anchor, pred, distFn, extraPred)
	local dir = (anchor.x or 0) - (attacker.x or 0) >= 0 and 1 or -1
	local best, bestDist, bestKey = nil, nil, nil

	for _, enemy in ipairs(bf.enemies or {}) do
		if enemy ~= anchor and thrustTargetAllowed(bf, attacker, enemy, pred, extraPred) then
			local ahead = ((enemy.x or 0) - (anchor.x or 0)) * dir
			local key = distFn(attacker, enemy)

			if ahead >= 2 and key <= 25600 and (not best or ahead < bestDist or ahead == bestDist and key < bestKey) then
				bestKey = key
				bestDist = ahead
				best = enemy
			end
		end
	end

	return best
end

local SLOW_LIST_A = {
	{
		"chill",
		0.25
	},
	{
		"heavyKickSlow",
		0.3
	},
	{
		"shackleArrowSlow",
		0.35
	},
	{
		"galeBowSlow",
		0.25
	}
}

local SLOW_LIST_B = {
	{
		"chill",
		0.25
	},
	{
		"guardThrustSlow",
		0.15
	},
	{
		"observerSlow",
		0.2
	}
}

local function slowFactor(unit, list)
	local total = 0

	for _, entry in ipairs(list) do
		local debuff = unit and unit[entry[1]]

		if debuff and (tonumber(debuff.dur) or 0) > 0 then
			total = math.max(total, math.max(0, math.min(0.95, tonumber(debuff.slowFrac) or entry[2])))
		end
	end

	return 1 - total
end

local function isAliveNoCharm(unit)
	return unit and unit.alive and not unit.dying and not unit._wastelandPiperCharm and not unit._tricksterCharm
end

local MOTION_CLEAR_FIELDS = {
	"_posLerp",
	"_collisionWindup",
	"_collisionDrive",
	"_collisionDrivePassenger",
	"_chainSpearDrag",
	"_spaceKnightBashCast",
	"_hellEnforcerExecution",
	"_hellEnforcerExecutionLock",
	"_escapeCloakRetreat",
	"_tunnelBusy",
	"_dimensionalPocket",
	"_venomMawSwallowed",
	"_starJudgeScaleAirborne"
}

local ANIM_PAIR_B = {
	"walk",
	"idle"
}

local SKILL_NAME_MAP = {
	rewind = "skyward_strike",
	panther_fury = "soul_split"
}

-- Fields a soul-split proxy forwards to its body.
local SOUL_PROXY_FIELDS = {
	damageReduction = true,
	preciseMark = true,
	shieldBlockDR = true,
	shieldBlockCharges = true,
	_invulnT = true,
	isBoss = true,
	invuln = true,
	focusFireMult = true,
	armor = true,
	defense = true,
	deadlyBulletVulnerability = true,
	curseOfRot = true,
	maxhp = true
}

-- Soul-split proxy metatable: hp/alive/dying/x/y/side are virtual.
local soulProxyMeta = {
	__index = function (proxy, key)
		if key == "hp" then
			return proxy._soulBody.hp
		end

		if key == "alive" then
			return M.soul_split.living(proxy) == true
		end

		if key == "dying" then
			return not M.soul_split.living(proxy)
		end

		if key == "x" then
			return proxy._soulX
		end

		if key == "y" then
			return proxy._soulY
		end

		if key == "side" then
			return "enemy"
		end

		if key == "_storedDamage" then
			return proxy._soulBody._soulSplitStoredDamage or 0
		end

		if SOUL_PROXY_FIELDS[key] then
			return proxy._soulBody[key]
		end
	end,
	__newindex = function (proxy, key, value)
		if key == "hp" then
			local body = proxy._soulBody

			if M.soul_split.living(proxy) and not body.invuln and (body._invulnT or 0) <= 0 then
				if (tonumber(value) or body.hp) < body.hp then
					M.soul_split.struck(proxy)
				end

				body.hp = math.min(body.hp, tonumber(value) or body.hp)

				local world = proxy._soulWorld

				if body.hp <= 0 and world and world._awakeningDeath then
					world._awakeningDeath(body)
				end
			end
		elseif key == "_storedDamage" then
			proxy._soulBody._soulSplitStoredDamage = math.max(0, tonumber(value) or 0)
			proxy._soulBody._soulSplitStoredSource = proxy._soulBody._soulSplitStoredSource or proxy._soulWorld and proxy._soulWorld.timeStopSource
		elseif key == "alive" then
			if value == false then
				rawset(proxy, "_soulActive", false)
			end
		elseif key ~= "x" and key ~= "y" and key ~= "side" and key ~= "dying" then
			if key == "maxhp" then
				-- no-op: maxhp is read-only through the proxy
			elseif SOUL_PROXY_FIELDS[key] then
				proxy._soulBody[key] = value
			else
				rawset(proxy, key, value)
			end
		end
	end
}

local powerMod = require("src.game.power")

local function isBattleMeterAlly(unit)
	return unit and unit.side == "ally" and not unit.isShadowMinion and not unit.isGuardianGolem and not unit.isDecoyDummy
end

local function tutorialRunning()
	local tutorial = package.loaded["src.ui.tutorial"]

	return type(tutorial) == "table" and type(tutorial.isRunning) == "function" and tutorial.isRunning() == true
end

local function battleActive(bf)
	return type(bf) == "table" and bf.mode == "battle" and bf.wave and bf.wave.active == true and (not bf.victoryPending or bf.victoryPending.active ~= true)
end

local function wipeRushFactor(bf, dt)
	if bf._wipedOut ~= true or bf.sandboxMode or tutorialRunning() then
		bf._wipeRush = nil

		return nil
	end

	if type(bf._wipeRush) ~= "table" then
		bf._wipeRush = {
			held = 0,
			carry = 0
		}
	end

	local rush = bf._wipeRush

	rush.held = rush.held + math.max(0, tonumber(dt) or 0)

	local t = (rush.held - M.battle_speed.RUSH.delay) / M.battle_speed.RUSH.ramp

	if t <= 0 then
		rush.factor = nil

		return nil
	end

	t = math.min(1, t)

	local level = M.battle_speed.level(bf)

	rush.factor = level + (math.max(level, M.battle_speed.RUSH.level) - level) * t * t * (3 - 2 * t)

	return rush.factor
end

local HIT_SEEN_FIELDS = {
	hitShake = "_hitShakeSeen",
	hitFlash = "_hitFlashSeen"
}

local HIT_X1_FIELDS = {
	hitShake = "_hitShakeX1",
	hitFlash = "_hitFlashX1"
}

-- Suppresses duplicate hit-feedback effects within a third of a second.
local function dedupeHitFx(unit, kind, now, dur, pred)
	local seenField = HIT_SEEN_FIELDS[kind]
	local x1Field = HIT_X1_FIELDS[kind]
	local seen = rawget(unit, seenField)
	local fx = unit[kind]

	if not fx or fx == seen or not pred(fx) then
		return
	end

	if rawget(unit, x1Field) and now - rawget(unit, x1Field) < 0.3333333333333333 then
		unit[kind] = seen and (tonumber(seen.t) or 0) < (tonumber(seen.dur) or dur) and seen or nil
		unit[seenField] = unit[kind]
	else
		unit[seenField] = fx
		unit[x1Field] = now
	end
end

local function alwaysTrue()
	return true
end

local function noLifeSapWindup(unit)
	return not unit.lifeSapWindup
end

local GRADE_RANK = {
	normal = 1,
	advanced = 2,
	special = 3,
	rare = 4,
	legendary = 5,
	prism = 6
}

M.mass_absorb = {
	eligible = function (bf, absorber, unit)
		return unit ~= nil and unit ~= absorber and unit.absorbLocked ~= true and not unit.isShadowMinion and not unit.isGuardianGolem and not unit._camelSeated and not unit._camelProxy and not unit.spawnHold
	end,
	gradeRank = function (grade)
		return GRADE_RANK[grade] or 1
	end,
	victims = function (bf, absorber, preferred)
		local out = {}

		if not bf or not absorber then
			return out
		end

		local cx = tonumber(absorber.x) or 0
		local cy = tonumber(absorber.y) or 0
		local found = false

		for _, unit in ipairs(bf.rosterUnits or {}) do
			if M.mass_absorb.eligible(bf, absorber, unit) then
				out[#out + 1] = unit

				if unit == preferred then
					found = true
				end
			end
		end

		if preferred and not found and M.mass_absorb.eligible(bf, absorber, preferred) then
			out[#out + 1] = preferred
		end

		table.sort(out, function (a, b)
			if M.mass_absorb.gradeRank(a.grade) ~= M.mass_absorb.gradeRank(b.grade) then
				return M.mass_absorb.gradeRank(a.grade) < M.mass_absorb.gradeRank(b.grade)
			end

			if (tonumber(a.rank) or 1) ~= (tonumber(b.rank) or 1) then
				return (tonumber(a.rank) or 1) < (tonumber(b.rank) or 1)
			end

			if (tonumber(a.level) or 1) ~= (tonumber(b.level) or 1) then
				return (tonumber(a.level) or 1) < (tonumber(b.level) or 1)
			end

			if (a == preferred) ~= (b == preferred) then
				return a == preferred
			end

			local da = ((tonumber(a.x) or 0) - cx) ^ 2 + ((tonumber(a.y) or 0) - cy) ^ 2
			local db = ((tonumber(b.x) or 0) - cx) ^ 2 + ((tonumber(b.y) or 0) - cy) ^ 2

			if da ~= db then
				return da < db
			end

			return (a.index or 0) < (b.index or 0)
		end)

		return out
	end,
	slotsFull = function (absorber)
		local maxSlots = math.max(1, math.min(5, math.floor(tonumber(absorber and absorber.maxImprintSlots or 1) or 1)))
		local imprints = absorber and absorber.imprints or {}

		for i = 1, maxSlots do
			if imprints[i] == nil then
				return false
			end
		end

		return true
	end,
	count = function (bf)
		local modal = bf and bf.imprintModal

		if not bf or not modal or not modal.active or not modal.absorber or not modal.victim or not bf.absorbMode or bf.mode == "battle" then
			return 0
		end

		if rawget(_G, "Tutorial") and (Tutorial.isRunning and Tutorial.isRunning() or Tutorial.isActive and Tutorial.isActive()) then
			return 0
		end

		if not M.mass_absorb.slotsFull(modal.absorber) then
			return 0
		end

		local n = #M.mass_absorb.victims(bf, modal.absorber, modal.victim)

		return n >= (bf._absorbHold and 1 or 2) and n or 0
	end,
	SPEEDUP = 0.92,
	FASTEST_STEP = 0.28,
	FIRST_STEP = 0.5,
	HOLD_DELAY = 0.45,
	press = function (bf, byPad, byKey)
		if not bf or bf._absorbHold or M.mass_absorb.count(bf) == 0 then
			return false
		end

		bf._absorbHold = {
			taken = 0,
			absorber = bf.imprintModal.absorber,
			wait = M.mass_absorb.HOLD_DELAY,
			step = M.mass_absorb.FIRST_STEP,
			byPad = byPad and not byKey or nil,
			byKey = byKey
		}

		return true
	end
}

local function inRoster(bf, unit)
	for _, rosterUnit in ipairs(bf.rosterUnits or {}) do
		if rosterUnit == unit then
			return true
		end
	end

	return false
end

-- Absorbs the modal's current victim; returns false when none remain.
local function absorbStep(bf, hold)
	local modal = bf.imprintModal
	local absorber = hold.absorber
	local victim = M.mass_absorb.victims(bf, absorber, modal.victim)[1]

	if not victim then
		return false
	end

	local effects = package.loaded["src.ui.effects"]
	local style = effects and effects.mass_absorb and effects.mass_absorb.STYLE or "plain"
	local fancy = style ~= "plain"
	local entry = nil
	local lvBefore = tonumber(absorber.absorbLV) or 0

	if fancy then
		if not bf._massAbsorbFX or bf._massAbsorbFX.hold ~= hold then
			bf._massAbsorbFX = {
				t = 0,
				style = style,
				absorber = absorber,
				units = {},
				hold = hold
			}
		end

		local fx = bf._massAbsorbFX

		entry = M.mass_absorb.capture(bf, victim)
		entry.t0 = fx.t
		fx.units[#fx.units + 1] = entry
	end

	bf.imprintModal = nil
	bf._massAbsorb = {
		absorber = absorber,
		ownLook = fancy,
		pitch = 2 ^ (math.min(7, hold.taken) / 12)
	}
	bf._imprintModalResolve = {
		action = "auto",
		absorber = absorber,
		victim = victim
	}

	bf:dropRoster(victim)

	bf._imprintModalResolve = nil
	bf._massAbsorb = nil

	if entry then
		entry.gain = (tonumber(absorber.absorbLV) or 0) - lvBefore
	end

	hold.taken = hold.taken + 1

	local nextVictim = M.mass_absorb.victims(bf, absorber, nil)[1]

	if not nextVictim then
		return false
	end

	modal.victim = nextVictim
	bf.imprintModal = modal

	return true
end

local function finishHold(bf, hold)
	bf._absorbHold = nil

	if bf._massAbsorbFX and bf._massAbsorbFX.hold == hold then
		bf._massAbsorbFX.ended = true
	end

	if hold.taken > 0 then
		bf.imprintModal = nil
	end
end

M.mass_absorb.update = function (bf, dt, active)
	if not (bf and bf._absorbHold) then
		return
	end

	local hold = bf._absorbHold
	local modal = bf.imprintModal

	if not active or not modal or not modal.active or modal.absorber ~= hold.absorber or not bf.absorbMode or bf.mode == "battle" or not inRoster(bf, hold.absorber) then
		return finishHold(bf, hold)
	end

	local dtN = tonumber(dt) or 0

	if bf._massAbsorbFX and bf._massAbsorbFX.hold == hold then
		bf._massAbsorbFX.t = (bf._massAbsorbFX.t or 0) + dtN
	end

	if hold.absorber.absorbPulse then
		local pulse = hold.absorber.absorbPulse

		pulse.t = (pulse.t or 0) + dtN

		if pulse.t >= (pulse.dur or 0.4) then
			hold.absorber.absorbPulse = nil
		end
	end

	if bf.cameraShake then
		local shake = bf.cameraShake

		shake.t = (shake.t or 0) + dtN

		if shake.t >= (shake.dur or 0.12) then
			bf.cameraShake = nil
		end
	end

	hold.wait = hold.wait - (tonumber(dt) or 0)

	while hold.wait <= 0 do
		if not absorbStep(bf, hold) then
			return finishHold(bf, hold)
		end

		hold.wait = hold.wait + hold.step
		hold.step = math.max(M.mass_absorb.FASTEST_STEP, hold.step * M.mass_absorb.SPEEDUP)
	end
end

M.mass_absorb.VEIL_SECONDS = M.mass_absorb.HOLD_DELAY

M.mass_absorb.easeVeil = function (bf, dt)
	if not (bf and bf.imprintModal) then
		return
	end

	local modal = bf.imprintModal
	local step = (tonumber(dt) or 0) / M.mass_absorb.VEIL_SECONDS

	modal.veilLift = math.max(0, math.min(1, (modal.veilLift or 0) + (bf._absorbHold and step or -step)))
end

M.mass_absorb.veil = function (bf)
	local modal = bf and bf.imprintModal
	local lift = modal and modal.veilLift or 0

	return 1 - lift * lift * (3 - 2 * lift)
end

M.mass_absorb.pulse = function (bf, unit)
	if not (unit and unit.absorbPulse) then
		return nil
	end

	local pulse = unit.absorbPulse
	local factor = 1 + (pulse.amp or 0.06) * math.abs(math.sin(math.pi * (pulse.beats or 1) * math.max(0, math.min(1, (pulse.t or 0) / (pulse.dur or 0.5)))))
	local pose = require("src.game.unit_abilities").shadow_step.pose(bf, unit)

	if not pose.asset or not pose.x0 then
		return factor
	end

	local cx = (pose.frameW or 32) * 0.5
	local cy = (pose.frameH or 32) * 0.5
	local bounds = pose.bodyBounds or pose.bounds and pose.bounds.idle and pose.bounds.idle[1]

	if bounds and bounds.x and bounds.w and bounds.y and bounds.h then
		cy = bounds.y + bounds.h * 0.5
		cx = bounds.x + bounds.w * 0.5
	end

	return factor, pose.x0 + cx * pose.dx, pose.y0 + cy * pose.dy
end

M.mass_absorb.capture = function (bf, unit)
	local pose = require("src.game.unit_abilities").shadow_step.pose(bf, unit)
	local shot = {
		x = unit.x,
		y = unit.y,
		footX = pose.footX,
		footY = pose.footY,
		sym = unit.sym,
		grade = unit.grade,
		asset = pose.asset,
		image = pose.asset and pose.asset.image,
		imageData = pose.asset and pose.asset.imageData,
		quad = pose.quad,
		x0 = pose.x0,
		y0 = pose.y0,
		dx = pose.dx,
		dy = pose.dy
	}

	if shot.quad and shot.x0 then
		local _, _, qw, qh = shot.quad:getViewport()

		shot.cy = shot.y0 + qh * 0.5 * shot.dy
		shot.cx = shot.x0 + qw * 0.5 * shot.dx
	else
		shot.cy = (unit.y or 0) + 14
		shot.cx = unit.x or 0
	end

	return shot
end

-- ---------------------------------------------------------------------------
-- battle_stall debug/description helpers
-- ---------------------------------------------------------------------------

local function isAliveHpB(unit)
	return unit and unit.alive and not unit.dying and (tonumber(unit.hp) or 0) > 0
end

local function rosterPred(unit)
	return isAliveHpB(unit) and unit.rosterIndex ~= nil and not unit.isSummon and not unit.isClone and not unit.isShadowMinion and not unit.isFireSpirit and not unit.isUndyingSoul and not unit.isTower and not unit.isDecoyDummy and not unit.isGuardianGolem and not unit.isWoodenWatchtower and not unit.isItemEffect
end

local function isControlledB(unit)
	return (tonumber(unit.stunT) or 0) > 0 or (tonumber(unit.fearT) or 0) > 0 or unit._caveBasiliskPetrified or unit._oathHelmStone or unit._venomMawSwallowed or unit._succubusCharm or unit._wastelandPiperCharm or unit._cosmicPressure or (tonumber(unit._frostSpikeFreezeT) or 0) > 0
end

local function fmtNum(value)
	return type(value) == "number" and ("%.1f"):format(value) or tostring(value)
end

local function stateSummary(unit)
	local parts = {}

	for key, value in pairs(unit) do
		if type(key) == "string" and (key:sub(1, 1) == "_" or key:match("T$") or key == "shotPending" or key == "pendingTarget" or key == "target") and value ~= nil and value ~= false then
			local valueType = type(value)

			if valueType == "number" then
				if value ~= 0 then
					parts[#parts + 1] = key .. "=" .. fmtNum(value)
				end
			elseif valueType == "boolean" or valueType == "string" then
				parts[#parts + 1] = key .. "=" .. tostring(value)
			elseif valueType == "table" and not key:match("Memo$") and not key:match("Fx$") then
				parts[#parts + 1] = key .. "={" .. (value.kind and tostring(value.kind) or value.phase and tostring(value.phase) or "") .. "}"
			end
		end
	end

	table.sort(parts)

	return table.concat(parts, " ")
end

local function listNames(list, key)
	local out = {}

	for _, entry in pairs(list or {}) do
		if type(entry) == "table" then
			out[#out + 1] = tostring(entry[key] or entry.id or entry.key or "?")
		else
			out[#out + 1] = tostring(entry)
		end
	end

	table.sort(out)

	return table.concat(out, ",")
end

local function describeUnit(unit)
	return ("%s x=%s y=%s hp=%s/%s anim=%s/%s entered=%s %s"):format(tostring(unit.kind or unit.skin), fmtNum(unit.x), fmtNum(unit.y), fmtNum(unit.hp), fmtNum(unit.maxhp), tostring(unit.anim and unit.anim.name), tostring(unit.anim and unit.anim.frame), tostring(unit._enteredBattlefield), stateSummary(unit))
end

local function describeAlly(bf, unit)
	local lines = {
		("%s sym=%s rank=%s grade=%s role=%s x=%s y=%s anim=%s/%s facing=%s"):format(tostring(unit.subclassName or unit.subclass or unit.name or unit.sym), tostring(unit.sym), tostring(unit.rank), tostring(unit.grade), tostring(unit.role), fmtNum(unit.x), fmtNum(unit.y), tostring(unit.anim and unit.anim.name), tostring(unit.anim and unit.anim.frame), tostring(unit.facing)),
		("  range=%s distance=%s speed=%s atk=%s coolTicks=%s dealt=%s skill=%s:%s:%s"):format(fmtNum(M.anchored_stance.range(unit)), fmtNum(unit.distance), fmtNum(unit.speed), fmtNum(unit.dmg), fmtNum(unit.coolTicks), fmtNum(unit._battleDamageDealt), tostring(unit.skill and unit.skill.kind), tostring(unit.skill and unit.skill.state), tostring(unit.skill and unit.skill.ready)),
		"  imprints=" .. listNames(unit.imprints, "id") .. " options=" .. listNames(unit.randomOptions, "id") .. " awakening=" .. listNames(unit.awakening and unit.awakening.selected or nil),
		"  flags: " .. stateSummary(unit)
	}

	if unit.target then
		local target = unit.target
		local dx = (target.x or 0) - (unit.x or 0)
		local dy = (target.y or 0) - (unit.y or 0)

		lines[#lines + 1] = ("  target (center distance %s): %s"):format(fmtNum(math.sqrt(dx * dx + dy * dy)), describeUnit(target))
	else
		lines[#lines + 1] = "  target: none"
	end

	lines[#lines + 1] = ("  globalAggro=%s focusFire=%s detectUnlocked=%s"):format(bf.globalAggroTarget and tostring(bf.globalAggroTarget.kind) or "nil", bf.focusFireTarget and tostring(bf.focusFireTarget.kind) or "nil", tostring(bf.allyDetectUnlocked))

	return table.concat(lines, "\n")
end

local function stallReport(bf, reason, culprit, extra)
	local stall = bf._battleStall

	if M.battle_stall.MAX_REPORTS <= stall.reports then
		return
	end

	stall.reports = stall.reports + 1

	local ok, diag = pcall(require, "src.runtime_diagnostics")

	if not ok or not diag or not diag.recordEvent then
		return
	end

	local items = {}

	for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
		items[#items + 1] = tostring(purchase.id or purchase.key)
	end

	local lines = {
		("%s | version %s stage %s difficulty %s endless %s wave %s battle %.1fs"):format(reason, tostring(require("src.data.constants").VERSION), tostring(bf.stage or bf.currentStage), tostring(bf.difficulty), tostring(type(bf.endless) == "table"), tostring(bf.wave and bf.wave.id), stall.time),
		"items " .. table.concat(items, ",")
	}

	if culprit then
		lines[#lines + 1] = "STALLED " .. describeAlly(bf, culprit)
	end

	for _, line in ipairs(extra or {}) do
		lines[#lines + 1] = line
	end

	for _, ally in ipairs(bf.allies or {}) do
		if ally ~= culprit and isAliveHpB(ally) then
			lines[#lines + 1] = ("ally %s x=%s y=%s anim=%s target=%s dealt=%s"):format(tostring(ally.subclassName or ally.subclass or ally.name or ally.sym), fmtNum(ally.x), fmtNum(ally.y), tostring(ally.anim and ally.anim.name), ally.target and tostring(ally.target.kind) or "nil", fmtNum(ally._battleDamageDealt))
		end
	end

	for _, enemy in ipairs(bf.enemies or {}) do
		if enemy.alive then
			lines[#lines + 1] = "enemy " .. describeUnit(enemy)
		end
	end

	pcall(diag.recordEvent, "BATTLE_STALL", table.concat(lines, "\n"))
end

local function stallWatch(bf, state, dt)
	local pending = M.rockfall.hasPending(bf) or not bf._enemySpawned and bf._enemySpawnQueue
	local count = 0
	local anyEntered = false

	for _, enemy in ipairs(bf.enemies or {}) do
		if isAliveHpB(enemy) then
			count = count + 1

			if enemy._enteredBattlefield then
				anyEntered = true
			end
		end
	end

	if pending or count > 0 then
		state.noFoeT = 0
	else
		state.noFoeT = (state.noFoeT or 0) + dt

		if M.battle_stall.NOFOE_S <= state.noFoeT and not state.noFoeReported then
			local lines, anyHeld = M.battle_stall.holding(bf)

			if anyHeld then
				state.noFoeReported = true

				stallReport(bf, "wave unfinished with no enemy left", nil, lines)
			end
		end
	end

	if count <= 0 or anyEntered or not not pending then
		state.noEntryT = 0
	else
		state.noEntryT = (state.noEntryT or 0) + dt

		if M.battle_stall.NOENTRY_S <= state.noEntryT and not state.noEntryReported then
			state.noEntryReported = true

			stallReport(bf, "no enemy has entered the field", nil, M.battle_stall.holding(bf))
		end
	end
end

local function isHuskBody(unit)
	return unit and not unit.isHusk and not unit.isSoulSplit and (unit.alive or unit._shadowConsumed or unit._shadowConsumedPending) and true or false
end

local function nonEmptyTable(value)
	return type(value) == "table" and #value > 0
end

-- Estimated DoT damage a unit will take within the given time budget
-- (last-stand bookkeeping).
local function dotDamageEstimate(unit, budget)
	local total = 0

	local function ticks(elapsed, dur, interval)
		if (tonumber(dur) or 0) <= 0 then
			return 0
		end

		return math.max(0, math.floor(((tonumber(elapsed) or 0) + math.min(dur, budget)) / interval + 1e-09))
	end

	if type(unit.poison) == "table" then
		local poison = unit.poison

		total = total + ticks(poison.timer, poison.dur, 0.5) * math.max(3, math.floor((tonumber(unit.maxhp) or tonumber(unit.hp) or 100) * (tonumber(poison.maxHPFrac) or 0.012) + 0.5))
	end

	if type(unit.firebreatherBurn) == "table" then
		local burn = unit.firebreatherBurn

		total = total + ticks(burn.tickT, burn.t, 1) * math.max(0, math.floor((tonumber(burn.tickDamage) or (tonumber(burn.sourceAtk) or tonumber(type(burn.source) == "table" and burn.source.dmg) or 0) * 0.4) + 0.5))
	end

	if type(unit._flameEruptionBurn) == "table" then
		local burn = unit._flameEruptionBurn

		total = total + ticks(burn.tickT, burn.t, 1) * math.max(0, tonumber(burn.damage) or 0)
	end

	return total
end

local function isCleanDamageC(unit, flags)
	if unit.isPoison or unit.isFirebreatherBurn or unit.isDamageOverTime then
		return false
	end

	flags = flags or {}

	return not flags.dot and not flags.burn and not flags.burning and not flags.poison and not flags.stingerPoison and not flags.bleed and not flags.damageOverTime and not flags.indirect and not flags.awakeningDamage and not flags.hpCost and not flags.hpLoss and not flags.selfDamage and flags.directDamage ~= false
end

local function hasOverlordUnit(unit)
	if not unit or not unit.alive or unit.isShadowMinion or unit.isUndyingSoul or not not unit.undyingSoulRising then
		return false
	end

	if unit.dying and not unit.reviving and not unit._salvation then
		return false
	end

	for _, imprint in pairs(unit.imprints or {}) do
		if imprint and imprint.id == "overlord" then
			return true
		end
	end

	return false
end

local function isDirectHitB(unit, flags)
	if unit.isPoison or unit.isFirebreatherBurn or unit.isDamageOverTime then
		return false
	end

	flags = flags or {}

	return not flags.dot and not flags.burn and not flags.burning and not flags.poison and not flags.stingerPoison and not flags.bleed and not flags.damageOverTime and not flags.indirect and not flags.awakeningDamage and not flags.hpCost and not flags.hpLoss and not flags.selfDamage and flags.directDamage ~= false
end

-- ---------------------------------------------------------------------------
-- Exports: overtime / shadow_army
-- ---------------------------------------------------------------------------

M.overtime = {
	MAX_MUL = 1000000000,
	HEAL = 0.5,
	RAMP = 0.06,
	START = 60,
	FROM_WAVE = 31,
	applies = function (bf)
		if not bf or bf.mode ~= "battle" then
			return false
		end

		if not require("src.game.endless").isActive(bf) then
			return false
		end

		return M.overtime.FROM_WAVE <= (tonumber(bf.wave and bf.wave.id) or 0)
	end,
	elapsed = function (bf)
		if not M.overtime.applies(bf) then
			return 0
		end

		return math.max(0, (tonumber(bf._waveTimeAcc) or 0) - M.overtime.START)
	end,
	active = function (bf)
		return M.overtime.elapsed(bf) > 0
	end,
	damageMul = function (bf)
		local elapsed = M.overtime.elapsed(bf)

		if elapsed <= 0 then
			return 1
		end

		return math.min(M.overtime.MAX_MUL, (1 + M.overtime.RAMP) ^ elapsed)
	end,
	healMul = function (bf)
		return M.overtime.active(bf) and M.overtime.HEAL or 1
	end,
	unramped = function (bf, amount)
		return (tonumber(amount) or 0) / M.overtime.damageMul(bf)
	end
}

M.shadow_army = {
	hasOverlord = function (bf)
		for _, ally in ipairs(bf and bf.allies or {}) do
			if hasOverlordUnit(ally) then
				return true
			end
		end

		return false
	end,
	update = function (bf, killFn)
		if not bf or bf.mode ~= "battle" or not killFn then
			return
		end

		local minions = nil

		for _, ally in ipairs(bf.allies or {}) do
			if ally.isShadowMinion and ally.alive and not ally.dying then
				minions = minions or {}
				minions[#minions + 1] = ally
			end
		end

		if not minions or M.shadow_army.hasOverlord(bf) then
			return
		end

		for _, minion in ipairs(minions) do
			killFn(minion)
		end
	end
}

M.timeless = {
	LOCKOUT = 2,
	beginBattle = function (bf)
		bf._timelessBattle = (bf._timelessBattle or 0) + 1
		bf._timelessLockUntil = nil
		bf._timelessEndCooldown = nil
	end,
	roll = function (bf, unit, flags, chance)
		if not bf or not unit or (bf.timeStopT or 0) > 0 or not isDirectHitB(unit, flags) then
			return false
		end

		if unit._timelessBattle ~= bf._timelessBattle then
			unit._timelessRollStep = nil
			unit._timelessICD = nil
			unit._timelessBattle = bf._timelessBattle
		end

		local now = waveTimeAccA(bf)

		if now < (unit._timelessICD or 0) or now < (bf._timelessLockUntil or 0) then
			return false
		end

		if bf._geoEpoch ~= nil and unit._timelessRollStep == bf._geoEpoch then
			return false
		end

		unit._timelessRollStep = bf._geoEpoch

		return love.math.random() < (tonumber(chance) or 0)
	end,
	started = function (bf, unit, icd)
		unit._timelessICD = math.huge
		bf._timelessEndCooldown = {
			source = unit,
			icd = icd
		}
	end,
	ended = function (bf)
		local now = waveTimeAccA(bf)
		local cooldown = bf._timelessEndCooldown

		if cooldown and cooldown.source then
			cooldown.source._timelessICD = now + (tonumber(cooldown.icd) or 0)
		end

		bf._timelessEndCooldown = nil
		bf._timelessLockUntil = now + M.timeless.LOCKOUT
	end
}

M.battle_stall = {
	STALL_S = 6,
	MAX_REPORTS = 3,
	MOVE_PX = 3,
	FIELD_S = 15,
	NOENTRY_S = 30,
	NOFOE_S = 8,
	beginBattle = function (bf)
		if bf then
			bf._battleStall = nil
		end
	end,
	holding = function (bf)
		local lines = {}
		local any = false

		for _, enemy in ipairs(bf.enemies or {}) do
			if not enemy.isHusk and not enemy.isSoulSplit and (enemy.alive or enemy._shadowConsumed or enemy._shadowConsumedPending) then
				lines[#lines + 1] = ("held by enemy alive=%s dying=%s %s"):format(tostring(enemy.alive), tostring(enemy.dying), describeUnit(enemy))
				any = true
			end
		end

		for _, fx in ipairs(bf.vfx or {}) do
			if fx.kind == "darkharvest" and (fx.t or 0) < (fx.dur or 0.75) then
				lines[#lines + 1] = ("held by dark harvest t=%s dur=%s"):format(fmtNum(fx.t), fmtNum(fx.dur))
				any = true
			end
		end

		lines[#lines + 1] = ("rockfall=%s spawned=%s queue=%s victoryPending=%s"):format(tostring(M.rockfall.hasPending(bf)), tostring(bf._enemySpawned), tostring(bf._enemySpawnQueue ~= nil), tostring(bf.victoryPending and bf.victoryPending.active))

		return lines, any
	end,
	update = function (bf, dt)
		dt = tonumber(dt) or 0

		if not bf or bf.mode ~= "battle" or bf.sandboxMode or bf.gameOver or dt <= 0 or (tonumber(bf.timeStopT) or 0) > 0 or bf._judgementIntroLockActive then
			return
		end

		if not bf._battleStall then
			bf._battleStall = {
				fieldT = 0,
				time = 0,
				reports = 0,
				units = setmetatable({}, {
					__mode = "k"
				})
			}
		end

		local state = bf._battleStall

		state.time = state.time + dt

		stallWatch(bf, state, dt)

		local enemyHP = 0
		local enemyCount = 0

		for _, enemy in ipairs(bf.enemies or {}) do
			if isAliveHpB(enemy) and not enemy._tricksterCharm then
				enemyCount = enemyCount + 1
				enemyHP = enemyHP + (tonumber(enemy.hp) or 0)

				if enemy._enteredBattlefield then
					state.engaged = true
				end
			end
		end

		if enemyCount == 0 or not state.engaged then
			state.enemyHP = nil
			state.fieldT = 0

			return
		end

		local allyHP = 0

		for _, ally in ipairs(bf.allies or {}) do
			if isAliveHpB(ally) then
				allyHP = allyHP + (tonumber(ally.hp) or 0)
			end

			if rosterPred(ally) then
				local dealt = (tonumber(ally._battleDamageDealt) or 0) + (tonumber(ally._battleHealed) or 0)
				local track = state.units[ally]

				if track and not isControlledB(ally) and track.dealt >= dealt and M.battle_stall.MOVE_PX > math.abs((ally.x or 0) - track.x) + math.abs((ally.y or 0) - track.y) then
					track.t = track.t + dt

					if M.battle_stall.STALL_S <= track.t and not track.reported then
						track.reported = true

						stallReport(bf, "ally stalled", ally)
					end
				else
					track = track or {}
					track.t = 0
					track.dealt = dealt
					track.y = ally.y or 0
					track.x = ally.x or 0
					state.units[ally] = track
				end
			end
		end

		if state.enemyHP == enemyHP and state.allyHP == allyHP then
			state.fieldT = state.fieldT + dt

			if M.battle_stall.FIELD_S <= state.fieldT and not state.fieldReported then
				state.fieldReported = true

				stallReport(bf, "battle stalled (no damage on either side)")
			end
		else
			state.fieldT = 0
		end

		state.allyHP = allyHP
		state.enemyHP = enemyHP
	end
}

M.last_stand = {
	CAP = 3,
	FALL_CAP = 6,
	inFlight = function (bf)
		for _, proj in ipairs(bf.projectiles or {}) do
			if proj.alive and proj.side ~= "enemy" and not proj.ferretCourier and not proj.cosmeticBladeWave then
				return true
			end
		end

		for _, meteor in ipairs(bf.meteors or {}) do
			if meteor.side ~= "enemy" then
				return true
			end
		end

		if nonEmptyTable(bf._skywardAir) or nonEmptyTable(bf._chainQueue) or nonEmptyTable(bf._ricochetStones) or nonEmptyTable(bf._boomerangs) then
			return true
		end

		for _, list in ipairs({
			bf.vfx or {},
			bf.vfxList or {}
		}) do
			for _, fx in ipairs(list) do
				if fx._damagePending and not fx._damageDealt and not fx.finished and (type(fx.owner) ~= "table" or fx.owner.side ~= "enemy") then
					return true
				end
			end
		end

		return (tonumber(bf.timeStopT) or 0) > 0
	end,
	hold = function (bf, state, dt)
		if type(bf) ~= "table" or type(state) ~= "table" then
			return false
		end

		if (tonumber(bf.baseHP) or 0) <= 0 or bf._waveEnemyBreached then
			return false
		end

		if bf._enemySpawnQueue and not bf._enemySpawned or M.rockfall.hasPending(bf) then
			return false
		end

		state.held = (state.held or 0) + math.max(0, tonumber(dt) or 0)

		local count = 0
		local result = true
		local remaining = M.last_stand.CAP - state.held

		for _, enemy in ipairs(bf.enemies or {}) do
			if isHuskBody(enemy) then
				local effHp = (tonumber(enemy.hp) or 0) - math.max(0, tonumber(enemy._storedDamage) or 0)

				if not enemy.dying and effHp > 0 then
					count = count + 1

					if remaining <= 0 or dotDamageEstimate(enemy, remaining) < effHp then
						result = false
					end
				end
			end
		end

		if count == 0 then
			return state.held < M.last_stand.FALL_CAP
		end

		if state.announced or M.last_stand.CAP <= state.held then
			return false
		end

		for _, ally in ipairs(bf.allies or {}) do
			if ally.alive and ally._miracleDown then
				return true
			end
		end

		if M.last_stand.inFlight(bf) then
			return true
		end

		return result
	end
}

M.battle_leftovers = {
	endBattle = function (bf)
		if not bf then
			return
		end

		bf.vfx = bf.vfx or {}

		local all = bf.vfx

		for _, fx in ipairs(bf.vfxList or {}) do
			all[#all + 1] = fx
		end

		bf.vfxList = {}

		for _, fx in ipairs(all) do
			if (tonumber(fx.dur) or 0) >= math.huge then
				fx.finished = true
			end

			fx._lastBattle = true
		end

		bf._venomMawImpacts = nil
		bf._venomMawGlobs = nil
		bf._venomMawPools = nil
		bf._darkLordFearStrikeWaves = nil
	end,
	beginBattle = function (bf)
		if not bf then
			return
		end

		local kept = {}

		for _, fx in ipairs(bf.vfx or {}) do
			if not fx._lastBattle and not fx.finished then
				kept[#kept + 1] = fx
			end
		end

		bf.vfx = kept
	end,
	coolBoilingMarsh = function (bf)
		if not bf then
			return
		end

		for _, list in ipairs({
			bf._stage4PuddleLayout or {},
			bf._stage4TemporaryPuddles or {}
		}) do
			for _, puddle in ipairs(list) do
				if type(puddle) == "table" then
					puddle._dragonkinBoilingAge = nil
					puddle._dragonkinBoilingDur = nil
					puddle._dragonkinBoilingT = nil
					puddle._dragonkinBoilingOwner = nil
					puddle._dragonkinBoilingSerial = nil
				end
			end
		end

		bf._dragonkinBoilingActive = nil
	end
}

local preferredSpeed = 1

M.battle_speed = {
	tripleAllowed = function (bf)
		if type(bf) ~= "table" or type(bf.endless) ~= "table" or bf.sandboxMode then
			return false
		end

		local upgrade = package.loaded["src.ui.upgrade"]

		return type(upgrade) == "table" and type(upgrade.isBattleSpeed3Unlocked) == "function" and upgrade.isBattleSpeed3Unlocked() == true
	end,
	level = function (bf)
		if type(bf) ~= "table" or bf.battleFastForward ~= true then
			return 1
		end

		if tutorialRunning() then
			return 1
		end

		if bf.battleFastForwardLevel == 3 and M.battle_speed.tripleAllowed(bf) then
			return 3
		end

		return 2
	end,
	preferred = function ()
		return preferredSpeed
	end,
	setPreferred = function (value)
		preferredSpeed = (math.floor(tonumber(value) or 1) == 2 or value == 3) and value or 1

		return preferredSpeed
	end,
	restore = function (bf)
		if type(bf) ~= "table" then
			return 1
		end

		bf.battleFastForward = preferredSpeed > 1
		bf.battleFastForwardLevel = preferredSpeed > 1 and preferredSpeed or nil

		return M.battle_speed.level(bf)
	end,
	noteStart = function (bf)
		local level = M.battle_speed.level(bf)

		if level > 1 then
			require("src.game.run_report").noteOn(bf, "speed", level)
		end

		return level
	end,
	multiplier = function (bf)
		if not battleActive(bf) or bf._speedSubStep then
			return 1
		end

		local level = M.battle_speed.level(bf)

		return level == 3 and 1 or level
	end,
	RUSH = {
		ramp = 0.5,
		level = 4,
		delay = 1
	},
	noteWipe = function (bf, wiped, suppressed)
		if type(bf) ~= "table" then
			return
		end

		bf._wipedOut = wiped == true and not suppressed and not bf.suddenDeathWave and not require("src.game.combat").last_stand.inFlight(bf) or nil
	end,
	rushFactor = function (bf)
		local rush = type(bf) == "table" and bf._wipeRush

		return type(rush) == "table" and rush.factor or nil
	end,
	steps = function (bf, dt)
		if type(bf) == "table" and bf._speedSubStep then
			return 1
		end

		if not battleActive(bf) then
			if type(bf) == "table" then
				bf._wipedOut = nil
				bf._wipeRush = nil
			end

			return 1
		end

		local factor = wipeRushFactor(bf, dt)

		if factor then
			local rush = bf._wipeRush

			rush.carry = rush.carry + factor
			local n = math.max(1, math.floor(rush.carry))

			rush.carry = math.max(0, rush.carry - n)
			rush.from = n > 1 and (tonumber(bf._waveTimeAcc) or 0) or nil

			return n
		end

		return M.battle_speed.level(bf) == 3 and 3 or 1
	end,
	rushed = function (bf, arg)
		local rush = type(bf) == "table" and bf._wipeRush

		if type(rush) ~= "table" or not rush.from then
			return
		end

		local from = rush.from

		rush.from = nil

		local elapsed = (tonumber(bf._waveTimeAcc) or 0) - from

		if elapsed > 0 then
			require("src.game.run_report").rush(bf, elapsed, arg)
		end
	end,
	x1Share = function (bf)
		if not battleActive(bf) then
			return 1
		end

		return 1 / math.max(M.battle_speed.level(bf), M.battle_speed.rushFactor(bf) or 1)
	end,
	x1Now = function (bf)
		return type(bf) == "table" and tonumber(bf._x1Clock) or 0
	end,
	calmHits = function (bf)
		if type(bf) ~= "table" then
			return
		end

		local now = M.battle_speed.x1Now(bf)

		for _, list in ipairs({
			bf.allies or {},
			bf.enemies or {}
		}) do
			for _, unit in ipairs(list) do
				dedupeHitFx(unit, "hitFlash", now, 0.16, alwaysTrue)
				dedupeHitFx(unit, "hitShake", now, 0.18, noLifeSapWindup)
			end
		end
	end,
	cycle = function (bf)
		local next = M.battle_speed.level(bf) + 1

		if next > 3 or next == 3 and not M.battle_speed.tripleAllowed(bf) then
			next = 1
		end

		bf.battleFastForward = next > 1
		bf.battleFastForwardLevel = next > 1 and next or nil

		require("src.game.run_report").noteOn(bf, "speed", next)

		preferredSpeed = next

		if type(M.battle_speed.onChoice) == "function" then
			M.battle_speed.onChoice(next)
		end

		return next
	end
}

M.absorb_target = {
	STICKY_PX = 8,
	candidates = function (bf, held, dragSym)
		local out = {}

		if not bf or not held or not dragSym or not bf.areRosterSpritesTouching then
			return out
		end

		local tutorial = rawget(_G, "Tutorial")
		local gated = tutorial and tutorial.isAllowedAbsorbPair and (tutorial.isAbsorbDragStep and tutorial.isAbsorbDragStep() or tutorial.isFreeAbsorbStep and tutorial.isFreeAbsorbStep())
		local symbols = bf.rosterSymbols or {}

		for idx, unit in ipairs(bf.rosterUnits or {}) do
			local sym = symbols[idx]

			if unit and unit ~= held and not unit.isShadowMinion and sym and (not gated or tutorial.isAllowedAbsorbPair(held, unit)) and bf:areRosterSpritesTouching(held, dragSym, unit, sym) then
				out[#out + 1] = {
					ref = unit,
					sym = sym,
					idx = idx
				}
			end
		end

		return out
	end,
	pick = function (bf, held, dragSym, px, py, stickyRef)
		local cands = M.absorb_target.candidates(bf, held, dragSym)

		if #cands == 0 then
			return nil
		end

		py = py or held.y or 0
		px = px or held.x or 0

		local hits = {}
		local sticky, nearest = nil, nil

		for _, cand in ipairs(cands) do
			local hit, hx, hy = false, nil, nil

			if bf.rosterSpriteHit then
				hit, hx, hy = bf:rosterSpriteHit(cand.ref, cand.sym, px, py)
			end

			cand.d = math.sqrt((px - (hx or cand.ref.x or 0)) ^ 2 + (py - (hy or cand.ref.y or 0)) ^ 2)

			if hit then
				hits[#hits + 1] = cand
			end

			if cand.ref == stickyRef then
				sticky = cand
			end

			if not nearest or cand.d < nearest.d then
				nearest = cand
			end
		end

		if #hits > 0 then
			for _, cand in ipairs(hits) do
				if cand == sticky then
					return cand
				end
			end

			table.sort(hits, function (a, b)
				if (a.ref.y or 0) ~= (b.ref.y or 0) then
					return (a.ref.y or 0) < (b.ref.y or 0)
				end

				return b.idx < a.idx
			end)

			return hits[1]
		end

		if sticky and sticky.d - nearest.d < M.absorb_target.STICKY_PX then
			return sticky
		end

		return nearest
	end,
	aim = function (bf, held, dragSym, px, py)
		local aimState = bf._absorbAim
		local picked = M.absorb_target.pick(bf, held, dragSym, px, py, aimState and aimState.held == held and aimState.ref or nil)

		if not aimState then
			aimState = {}
			bf._absorbAim = aimState
		end

		aimState.py = py
		aimState.px = px
		aimState.held = held
		aimState.idx = picked and picked.idx
		aimState.sym = picked and picked.sym
		aimState.ref = picked and picked.ref

		return picked
	end,
	resolve = function (bf, held, dragSym)
		local aimState = bf._absorbAim

		bf._absorbAim = nil

		local px = held.x
		local py = held.y

		if aimState and aimState.held == held then
			if not aimState.ref then
				return nil
			end

			for idx, unit in ipairs(bf.rosterUnits or {}) do
				if unit == aimState.ref then
					return unit, idx
				end
			end

			py = aimState.py
			px = aimState.px
		end

		local picked = M.absorb_target.pick(bf, held, dragSym, px, py)

		if picked then
			return picked.ref, picked.idx
		end

		return nil
	end
}

M.battle_meter = {
	reset = function (unit)
		unit._battleTakenShield = 0
		unit._battleTaken = 0
		unit._battleShieldFrom = nil
		unit._battleShieldSrc = nil
		unit._battleHealedItemBy = nil
		unit._battleHealedItem = 0
		unit._battleHealed = 0
		unit._battleHealTo = nil
		unit._battleHealSrc = nil
		unit._battleKills = 0
	end,
	shielded = function (unit, amount)
		if (tonumber(amount) or 0) > 0 and isBattleMeterAlly(unit) then
			unit._battleTakenShield = (unit._battleTakenShield or 0) + amount
		end
	end,
	shieldFrom = function (unit, amount, srcKey, srcUnit)
		if (tonumber(amount) or 0) <= 0 or not isBattleMeterAlly(unit) then
			return
		end

		if type(srcUnit) == "table" and srcUnit ~= unit then
			local byUnit = unit._battleShieldFrom or {}

			unit._battleShieldFrom = byUnit
			byUnit[srcUnit] = (byUnit[srcUnit] or 0) + amount
		else
			local byKey = unit._battleShieldSrc or {}

			unit._battleShieldSrc = byKey
			srcKey = srcKey or "other"
			byKey[srcKey] = (byKey[srcKey] or 0) + amount
		end
	end,
	hit = function (unit, dmg, dealt)
		local applied = math.min(math.max(0, tonumber(dealt) or 0), math.max(0, tonumber(dmg) or 0))

		if applied > 0 and isBattleMeterAlly(unit) then
			unit._battleTaken = (unit._battleTaken or 0) + applied
		end
	end,
	healed = function (unit, amount, itemId, srcKey, target)
		if (tonumber(amount) or 0) <= 0 or not isBattleMeterAlly(unit) then
			return
		end

		unit._battleHealed = (unit._battleHealed or 0) + amount

		if itemId then
			unit._battleHealedItem = (unit._battleHealedItem or 0) + amount
			unit._battleHealedItemBy = unit._battleHealedItemBy or {}
			unit._battleHealedItemBy[itemId] = (unit._battleHealedItemBy[itemId] or 0) + amount
		end

		local srcName = itemId and "item:" .. tostring(itemId) or srcKey or "skill"
		local bySrc = unit._battleHealSrc or {}

		unit._battleHealSrc = bySrc
		bySrc[srcName] = (bySrc[srcName] or 0) + amount
		target = type(target) == "table" and target or unit

		local byTarget = unit._battleHealTo or {}

		unit._battleHealTo = byTarget
		byTarget[target] = (byTarget[target] or 0) + amount
	end,
	kill = function (bf, victim)
		if victim.isStructure or victim.isTower or victim.isCrystalGuardWall or victim.isHusk then
			return
		end

		local credit = victim._killCredit

		if credit == nil and victim._twinStarHealth then
			credit = victim._twinStarHealth._killCredit
		end

		if not isBattleMeterAlly(credit) then
			return
		end

		credit._battleKills = (credit._battleKills or 0) + 1

		local rosterUnit = credit.rosterIndex and bf.rosterUnits and bf.rosterUnits[credit.rosterIndex] or credit

		rosterUnit.runKills = (rosterUnit.runKills or 0) + 1
	end,
	fill = function (out, unit)
		local function round(value)
			return math.max(0, math.floor((tonumber(value) or 0) + 0.5))
		end

		out.runKills = round((out.unit or unit).runKills)
		out.kills = round(unit._battleKills)
		out.takenShield = round(unit._battleTakenShield)
		out.taken = round(unit._battleTaken)
		out.shieldFrom = unit._battleShieldFrom
		out.shieldSrc = unit._battleShieldSrc
		out.healedItemBy = unit._battleHealedItemBy
		out.healedItem = round(unit._battleHealedItem)
		out.healed = round(unit._battleHealed)
		out.healTo = unit._battleHealTo
		out.healSrc = unit._battleHealSrc

		return out
	end
}

M.shadow_follower = {
	SHOTS = {
		["Lizard Hunter"] = {
			asset = "LizardHunterSpear"
		},
		["Ember Imp"] = {
			asset = "EmberImpProjectile"
		},
		["Rascal Imp"] = {
			asset = "RascalImpProjectile"
		},
		["Space Hunter"] = {
			asset = "SpaceHunterProjectile"
		},
		["Space Wizard"] = {
			asset = "SpaceWizardProjectile"
		},
		["Gnoll Archer"] = {
			asset = "GnollArcherArrow"
		},
		["Cackle Shaman"] = {
			asset = "CackleShamanProjectile",
			speed = 210
		},
		["Lizard Shaman"] = {
			asset = "LizardShamanProjectile",
			animFrames = 6,
			speed = 220
		},
		["Dragonkin Shaman"] = {
			asset = "DragonkinShamanProjectile",
			animFrames = 9,
			speed = 225
		},
		["Razorscale Elder"] = {
			asset = "RazorscaleElderProjectile",
			animFrames = 4,
			speed = 230
		},
		["Orc Arch Shaman"] = {
			asset = "OrcArchShamanAttack",
			speed = 210
		}
	},
	DEFAULT = {
		asset = "ShadowSorcererAttack"
	},
	shotFor = function (kind)
		return M.shadow_follower.SHOTS[tostring(kind or "")] or M.shadow_follower.SHOTS[kind:match("%((.-)%)") or ""] or M.shadow_follower.DEFAULT
	end,
	recruitable = function (unit)
		if type(unit) ~= "table" then
			return false
		end

		if unit.kind == "Wolf" or unit.kind == "늑대" or unit.skin == "Wolf" then
			return false
		end

		if require("src.game.combat").pursuit_wedge.isPassThrough(unit) then
			return false
		end

		return (tonumber(unit._baseDmg or unit.dmg) or 0) > 0
	end,
	baseAttack = function (maxhp, dmg, range)
		range = tonumber(range) or 0

		if (tonumber(dmg) or 0) <= 0 then
			dmg = math.max(5, math.floor((tonumber(maxhp) or 100) * 0.02 + 0.5))
		end

		if range <= 0 then
			range = 45
		end

		return dmg, range
	end,
	release = function (bf, unit, sheet, spawnFn)
		local anim = unit.anim or {}

		if anim.name == "attack" then
			local attack = sheet and sheet.animations and sheet.animations.attack
			local frames = attack and attack.frames or 1

			if (anim.frame or 1) < math.max(1, math.min(frames, math.floor(frames * 0.6 + 0.5))) then
				return
			end
		end

		local target = unit.pendingTarget

		unit.pendingTarget = nil
		unit.shotPending = false

		if not target or not target.alive or target.dying or not spawnFn then
			return
		end

		local sizePx = bf.ui and bf.ui.battle and bf.ui.battle.allySize32 or 64
		local size = math.max(1, math.floor(sizePx / 32 + 0.5))
		local shot = M.shadow_follower.shotFor(unit.kind)

		if not bf.assets or not bf.assets.projectiles or not bf.assets.projectiles[shot.asset] then
			shot = M.shadow_follower.DEFAULT
		end

		local fromX = (unit.x or 0) + ((target.x or 0) >= (unit.x or 0) and 1 or -1) * sizePx * 0.25
		local fromY = (unit.y or 0) - sizePx * 0.06
		local aimX = target.colX and target.colX + (target.colW or 0) * 0.5 or target.x or fromX
		local aimY = target.colY and target.colY + (target.colH or 0) * 0.5 or target.y or fromY
		local before = #(bf.projectiles or {})

		spawnFn(fromX, fromY, aimX, aimY, unit.dmg or 5, size, shot.asset, {
			basicAttack = true,
			side = "ally",
			owner = unit,
			target = target,
			basicAttackTarget = target,
			speed = shot.speed,
			animFrames = shot.animFrames
		})

		if bf.projectiles and bf.projectiles[#bf.projectiles] and before < #bf.projectiles then
			bf.projectiles[#bf.projectiles].shadowTier = unit.shadowTier or "minion"
		end
	end
}

M.area_first_hit = {
	blocks = function (bf, attacker, target, flags, key)
		if not flags.area_damage and not flags.areaDamage and not flags.aoe and not flags.explosion then
			return false
		end

		if type(attacker) ~= "table" or target == nil then
			return true
		end

		local clock = tonumber(bf and bf._battleClock) or 0

		if not attacker._areaFirstHit then
			attacker._areaFirstHit = {}
		end

		local seen = attacker._areaFirstHit
		local entry = seen[key]

		if entry and entry.at == clock then
			return entry.target ~= target
		end

		if not entry then
			seen[key] = {
				at = clock,
				target = target
			}
		else
			entry.target = target
			entry.at = clock
		end

		return false
	end
}

M.volley_echo = {
	capture = function (bf, target, x, y, fromX, fromY, dmg, scale, asset, extra)
		if not bf or not target then
			return nil
		end

		local extraCopy = {}

		for k, v in pairs(extra or {}) do
			extraCopy[k] = v
		end

		extraCopy.overdriveChop = nil
		extraCopy.isBrace = nil
		extraCopy.basicAttack = false
		extraCopy.grenadierTarget = nil
		extraCopy.knockback = nil
		extraCopy.pierce = nil

		return {
			target = target,
			x = x,
			y = y,
			dx = (fromX or 0) - (target.x or 0),
			dy = (fromY or 0) - (target.y or 0),
			dmg = math.max(0, math.floor((tonumber(dmg) or 0) + 0.5)),
			scale = scale,
			asset = asset,
			extra = extraCopy
		}
	end,
	fire = function (unit, fallbackTarget, spawnFn)
		if not (unit and unit._volleyFollowup and unit._volleyEcho) then
			return false
		end

		unit._isVolleyShot = false

		local echo = unit._volleyEcho

		unit._volleyEcho = nil
		unit._volleyFollowup = false

		local target = echo.target

		if not target or not target.alive or not not target.dying then
			target = fallbackTarget
		end

		if not target or not target.alive or target.dying or echo.dmg <= 0 then
			return false
		end

		local extra = {}

		for k, v in pairs(echo.extra) do
			extra[k] = v
		end

		extra.basicAttackTarget = target

		spawnFn(echo.x, echo.y, (target.x or 0) + echo.dx, (target.y or 0) + echo.dy, echo.dmg, echo.scale, echo.asset, extra)

		return true
	end,
	armMelee = function (unit, target, dmg)
		if not unit or not target then
			return
		end

		unit._volleyMelee = {
			target = target,
			dmg = math.max(0, math.floor((tonumber(dmg) or 0) + 0.5))
		}
	end,
	meleeUpdate = function (bf, hitFn)
		local pendingHits = require("src.game.awakening").PENDING_HITS

		for _, ally in ipairs(bf and bf.allies or {}) do
			if ally._volleyMelee then
				local pending = false

				for i = 1, #pendingHits do
					if type(ally[pendingHits[i]]) == "table" then
						pending = true

						break
					end
				end

				if not pending then
					local melee = ally._volleyMelee

					ally._volleyMelee = nil

					local target = melee.target

					if ally.alive and not ally.dying and target and target.alive and not target.dying and melee.dmg > 0 then
						hitFn(target, melee.dmg, ally, nil, {
							basicAttack = false,
							volleyFollowup = true
						})
					end
				end
			end
		end
	end
}

M.meteor = {
	LANDING_Y_OFFSET = 12,
	FALL_DURATION = 1.3,
	BASE_RADIUS = 75,
	params = function (unit)
		if not unit or unit.isUndyingSoul then
			return
		end

		for _, imprint in pairs(unit.imprints or {}) do
			if imprint and imprint.id == "meteor" then
				local levels = require("src.data.constants").imprint.definitions.meteor.levels
				local idx = math.max(1, math.min(#levels, math.floor(tonumber(imprint.level) or 1)))

				return levels[idx].stats.damageMult, 0.1, levels[idx].stats.icd
			end
		end
	end,
	size = function (maxhp)
		if math.max(0, tonumber(maxhp) or 0) < 500 then
			return 50, 2, "small"
		end

		if maxhp < 1000 then
			return M.meteor.BASE_RADIUS, 3, "medium"
		end

		return 100, 4, "large"
	end,
	beginAttack = function (bf, unit)
		if M.meteor.params(unit) then
			unit._meteorAttack = {
				wave = bf._meteorWave or bf
			}
		end
	end,
	onHit = function (bf, attacker, target, dmg, flags, isChain, isTransfer, dealt)
		flags = flags or {}

		if not bf or not attacker or attacker.side ~= "ally" or not attacker.alive or attacker.dying or not M.heavyweight.isRosterUnit(attacker) or attacker.isUndyingSoul or attacker.isFlameSpirit or attacker.isHusk or attacker.isWildBeast or attacker.isMirror or attacker.isWoodenWatchtower or attacker.isSoulSplit or attacker.summonOwner or attacker.cloneOwner or attacker._itemOwner or not target or not target.alive or target.dying or (tonumber(dmg) or 0) <= 0 or flags.basicAttack ~= true or flags.noProcs or isChain or isTransfer or flags.battleSkillDamage or flags.skillDamage or flags.skillAttack or flags.imprintDamage or M.area_first_hit.blocks(bf, attacker, target, flags, "meteor") or flags.indirect or flags.dot or flags.damageOverTime or flags.burn or flags.poison or flags.bleed or flags.itemDamage or flags.fromItem or flags.reflected or flags.reflection or flags.combatExperienceReplay or flags.extraHit or flags.additionalHit or attacker._inChainProcess or attacker._inTransferProcess or attacker._inAnnihilationProcess then
			return
		end

		local proj = flags.projectile

		if proj and (proj._branchingBloomHit or proj.pierce and proj.pierce._primaryHitDone) then
			return
		end

		local damageMult, chance, icd = M.meteor.params(attacker)

		if not damageMult then
			return
		end

		local wave = bf._meteorWave or bf
		local ctx = flags.meteorAttack or proj and proj.meteorAttack or attacker._meteorAttack or proj or flags

		if ctx.wave and ctx.wave ~= wave or ctx._meteorRolled then
			return
		end

		ctx._meteorRolled = true

		local now = tonumber(bf._waveTimeAcc) or 0

		if attacker._meteorWave == wave and now + 1e-09 < (attacker._meteorReadyAt or 0) then
			return
		end

		if chance <= love.math.random() then
			return
		end

		attacker._meteorReadyAt = now + icd
		attacker._meteorWave = wave

		local hpForSize = math.max(0, tonumber(attacker.maxhp) or 0)
		local radius, maxTargets, sizeName = M.meteor.size(hpForSize)
		local atk = math.max(0, tonumber(dealt) or tonumber(attacker.dmg) or 0)

		bf.meteors = bf.meteors or {}
		bf.meteors[#bf.meteors + 1] = {
			t = 0,
			x = target.x,
			y = target.y + M.meteor.LANDING_Y_OFFSET,
			fallDur = M.meteor.FALL_DURATION,
			dmg = math.floor(atk * damageMult + 0.5),
			atk = atk,
			maxhp = hpForSize,
			radius = radius,
			maxTargets = maxTargets,
			size = sizeName,
			source = attacker,
			side = attacker.side,
			crossfireAttack = flags.crossfireAttack == true
		}

		local meteor = bf.meteors[#bf.meteors]
		local render2 = rawget(_G, "Render2") or package.loaded["src.ui.render2"]

		if render2 and render2.addMeteorEffect then
			render2.addMeteorEffect(meteor.x, meteor.y, radius)
		end

		return meteor
	end,
	impact = function (bf, meteor, hitAlly, hitEnemy)
		local targets = {}
		local radius = tonumber(meteor.radius) or M.meteor.BASE_RADIUS

		for idx, unit in ipairs(meteor.side == "ally" and bf.enemies or bf.allies or {}) do
			if unit.alive and not unit.dying and require("src.game.combat").enemy_entry.canBeTargeted(bf, unit) and not require("src.game.unit_abilities").dimensional_duel.separated(bf, meteor.source, unit) then
				local dx = (unit.x or 0) - meteor.x
				local dy = (unit.y or 0) - meteor.y

				if dx * dx + dy * dy <= radius * radius then
					targets[#targets + 1] = {
						unit = unit,
						distance = math.sqrt(dx * dx + dy * dy),
						index = idx
					}
				end
			end
		end

		table.sort(targets, function (a, b)
			if a.distance == b.distance then
				return a.index < b.index
			end

			return a.distance < b.distance
		end)

		for i = 1, math.min(#targets, meteor.maxTargets or 3) do
			local flags = {
				indirect = true,
				skillDamage = false,
				noHitShake = true,
				imprintDamage = true,
				explosion = true,
				areaDamage = true,
				battleSkillDamage = false,
				basicAttack = false,
				noProcs = true,
				meteorDamage = true,
				crossfireAttack = meteor.crossfireAttack
			}

			if meteor.side == "ally" then
				hitAlly(targets[i].unit, meteor.dmg, meteor.source, nil, flags)
			else
				hitEnemy(targets[i].unit, meteor.dmg, meteor.source, flags)
			end
		end
	end,
	update = function (bf, dt, hitAlly, hitEnemy, frozen, frozenPred)
		local kept = {}

		for _, meteor in ipairs(bf.meteors or {}) do
			meteor.t = (meteor.t or 0) + (frozen and (not meteor.source or not frozenPred(meteor.source)) and 0 or dt)

			if (meteor.fallDur or M.meteor.FALL_DURATION) <= meteor.t + 1e-09 then
				M.meteor.impact(bf, meteor, hitAlly, hitEnemy)
			else
				kept[#kept + 1] = meteor
			end
		end

		bf.meteors = kept
	end
}

M.skyward_strike = {
	EXTRA = 3,
	RADIUS = 60,
	HEIGHT = 26,
	REST = 3,
	PEAK = 0.54,
	params = function (unit)
		if not unit or unit.isUndyingSoul then
			return
		end

		for _, imprint in pairs(unit.imprints or {}) do
			if type(imprint) == "table" and imprint.id == "skyward_strike" then
				local stats = require("src.data.constants").imprint.definitions.skyward_strike.levels[math.max(1, math.min(#require("src.data.constants").imprint.definitions.skyward_strike.levels, math.floor(tonumber(imprint.level) or 1)))].stats

				return stats.chance, stats.airDur, stats.damageMult, stats.icd
			end
		end
	end,
	liftable = function (unit)
		return unit ~= nil and not unit.isBoss and not unit.isFinalBoss and not unit.finalBoss and not unit.isCrystalGuardWall and not unit.isStructure and not unit.ccImmune and not unit.controlImmune
	end,
	onHit = function (bf, attacker, target, dmg, flags, isChain, isTransfer, dealt)
		flags = flags or {}

		if not bf or not attacker or not attacker.alive or attacker.dying or not target or target.side ~= "enemy" or not target.alive or target.dying or (tonumber(target.hp) or 0) <= 0 or (tonumber(dmg) or 0) <= 0 or flags.basicAttack ~= true or flags.noProcs or isChain or isTransfer or flags.battleSkillDamage or flags.skillDamage or flags.skillAttack or flags.imprintDamage or M.area_first_hit.blocks(bf, attacker, target, flags, "skyward_strike") or flags.indirect or flags.dot or flags.damageOverTime or flags.burn or flags.poison or flags.bleed or flags.itemDamage or flags.fromItem or flags.reflected or flags.reflection or flags.combatExperienceReplay or attacker._inChainProcess or attacker._inTransferProcess or attacker._inAnnihilationProcess then
			return false
		end

		local proj = flags.projectile

		if proj and proj.pierce and proj.pierce._primaryHitDone then
			return false
		end

		if (tonumber(bf.timeStopT) or 0) > 0 or not M.skyward_strike.liftable(target) then
			return false
		end

		local chance, airDur, damageMult, icd = M.skyward_strike.params(attacker)

		if not chance or rawget(target, "_skyward") then
			return false
		end

		local now = tonumber(bf._waveTimeAcc) or 0
		local wave = bf._skywardWave or bf

		if target._skywardRestWave == wave and now + 1e-09 < (target._skywardRestUntil or 0) then
			return false
		end

		local held = attacker._skywardHeld

		if held and rawget(held, "_skyward") and held.alive and not held.dying then
			return false
		end

		if attacker._skywardWave == wave and now + 1e-09 < (attacker._skywardReadyAt or 0) then
			return false
		end

		if chance <= love.math.random() then
			return false
		end

		attacker._skywardHeld = target
		attacker._skywardReadyAt = now + icd
		attacker._skywardWave = wave

		rawset(target, "_skyward", {
			t = 0,
			dur = airDur,
			x = target.x,
			y = target.y,
			source = attacker,
			wave = wave,
			dmg = math.floor(math.max(0, tonumber(dealt) or tonumber(attacker.dmg) or 0) * damageMult + 0.5)
		})

		target.stunT = math.max(tonumber(target.stunT) or 0, airDur)
		target._posLerp = nil
		target._kb = nil
		target.fearT = nil
		bf._skywardAir = bf._skywardAir or {}

		table.insert(bf._skywardAir, target)

		local state = rawget(target, "_skyward")
		local render2 = rawget(_G, "Render2") or package.loaded["src.ui.render2"]

		if render2 and render2.addSkywardEffect then
			render2.addSkywardEffect(target, state)
		end

		return true
	end,
	arc = function (t)
		if math.max(0, math.min(1, t)) < M.skyward_strike.PEAK then
			local u = 1 - t / M.skyward_strike.PEAK

			return 1 - u * u
		end

		local u = (t - M.skyward_strike.PEAK) / (1 - M.skyward_strike.PEAK)

		return 1 - u * u
	end,
	lift = function (unit, scale)
		if not (unit and rawget(unit, "_skyward")) then
			return 0
		end

		local state = rawget(unit, "_skyward")

		state.drawScale = scale or 1

		return M.skyward_strike.HEIGHT * (scale or 1) * M.skyward_strike.arc((tonumber(state.t) or 0) / math.max(0.05, tonumber(state.dur) or 0.8))
	end,
	land = function (bf, unit, state, hitFn)
		rawset(unit, "_skyward", nil)

		state.landed = true
		unit._skywardRestUntil = (tonumber(bf._waveTimeAcc) or 0) + M.skyward_strike.REST
		unit._skywardRestWave = state.wave

		if state.source and state.source._skywardHeld == unit then
			state.source._skywardHeld = nil
		end

		local others = {}

		for idx, enemy in ipairs(bf.enemies or {}) do
			if enemy ~= unit and enemy.alive and not enemy.dying and (tonumber(enemy.hp) or 0) > 0 and require("src.game.combat").enemy_entry.canBeTargeted(bf, enemy) and not require("src.game.unit_abilities").dimensional_duel.separated(bf, state.source, enemy) then
				local dx = (enemy.x or 0) - state.x
				local dy = (enemy.y or 0) - state.y

				if dx * dx + dy * dy <= M.skyward_strike.RADIUS * M.skyward_strike.RADIUS then
					others[#others + 1] = {
						unit = enemy,
						d = math.sqrt(dx * dx + dy * dy),
						index = idx
					}
				end
			end
		end

		table.sort(others, function (a, b)
			if a.d == b.d then
				return a.index < b.index
			end

			return a.d < b.d
		end)

		local hits = {
			unit
		}

		for i = 1, math.min(#others, M.skyward_strike.EXTRA) do
			hits[#hits + 1] = others[i].unit
		end

		state.hits = #hits

		for _, hitUnit in ipairs(hits) do
			hitFn(hitUnit, state.dmg, state.source, nil, {
				basicAttack = false,
				skillDamage = false,
				skywardDamage = true,
				imprintDamage = true,
				indirect = true,
				areaDamage = true,
				noProcs = true,
				battleSkillDamage = false
			})
		end
	end,
	update = function (bf, dt, hitFn, frozen)
		if not bf or not bf._skywardAir or #bf._skywardAir == 0 then
			return
		end

		local air = bf._skywardAir
		local kept = {}

		for _, unit in ipairs(air) do
			local state = rawget(unit, "_skyward")

			if state then
				if unit.alive and not unit.dying and (tonumber(unit.hp) or 0) > 0 then
					unit.y = state.y
					unit.x = state.x
					unit._chainSpearDrag = nil
					unit._posLerp = nil
					unit._kb = nil

					if not frozen then
						state.t = state.t + (dt or 0)
					end

					if state.dur <= state.t + 1e-09 then
						M.skyward_strike.land(bf, unit, state, hitFn)
					else
						kept[#kept + 1] = unit
					end
				else
					state.cancelled = true

					rawset(unit, "_skyward", nil)

					if state.source and state.source._skywardHeld == unit then
						state.source._skywardHeld = nil
					end
				end
			end
		end

		bf._skywardAir = kept
	end
}

M.battle_results = {
	isRosterUnit = function (unit)
		return M.heavyweight.isRosterUnit(unit) and not unit.isUndyingSoul and not unit.isFlameSpirit and not unit.isHusk and not unit.isWildBeast and not unit.isMirror and not unit.isWoodenWatchtower and not unit.isSoulSplit and not unit.summonOwner and not unit.cloneOwner and not unit._itemOwner and not unit._waveSpawnEnemy and not unit._tricksterCharm and not unit._tricksterCharmControlled and unit.side ~= "enemy"
	end,
	bestUnit = function (bf)
		local best = nil
		local bestScore = -1

		for _, unit in ipairs(bf and bf.rosterUnits or {}) do
			if M.battle_results.isRosterUnit(unit) then
				local stats = unit.stats or {}
				local score = powerMod.powerSimple(stats.hp or 0, stats.atk or 0, stats.aspd or 0)

				if bestScore < score then
					bestScore = score
					best = unit
				end
			end
		end

		return best
	end
}

M.soul_split = {
	migrate = function (imprint)
		if not (imprint and SKILL_NAME_MAP[imprint.id]) then
			return imprint
		end

		local def = require("src.data.constants").imprint.definitions[SKILL_NAME_MAP[imprint.id]]

		imprint.id = def.id
		imprint.level = math.max(1, math.min(5, math.floor(tonumber(imprint.level) or 1)))

		for _, field in ipairs({
			"name",
			"tag",
			"condition",
			"shortDesc",
			"icon"
		}) do
			imprint[field] = def[field]
		end

		imprint.shortIcon = def.shortIcon
		imprint.maxLevel = 5
		imprint.stats = def.levels[imprint.level].stats
		imprint.desc = def.levels[imprint.level].desc

		return imprint
	end,
	migrateUnit = function (unit)
		for _, imprint in pairs(unit and unit.imprints or {}) do
			M.soul_split.migrate(imprint)
		end
	end,
	struck = function (proxy)
		local body = proxy._soulBody
		local flash = body and rawget(body, "hitFlash")
		local shake = body and rawget(body, "hitShake")

		rawset(proxy, "_soulFlash", {
			t = 0,
			dur = flash and flash.dur or 0.16,
			color = flash and flash.color
		})
		rawset(proxy, "_soulShake", {
			t = 0,
			dur = shake and shake.dur or 0.18,
			amp = shake and shake.amp or 4
		})
		rawset(proxy, "_soulHitAt", proxy._soulAge)
		rawset(proxy, "_soulHits", (rawget(proxy, "_soulHits") or 0) + 1)
	end,
	living = function (proxy)
		local body = proxy and proxy._soulBody

		return body and proxy._soulActive and (proxy._soulRemaining or 0) > 0 and body.alive and not body.dying and (body.hp or 0) > 0
	end
}

M.soul_split.onHit = function (bf, attacker, target, dmg, flags, isChain, isTransfer)
	flags = flags or {}

	if not attacker or attacker.side ~= "ally" or attacker.isUndyingSoul or not attacker.alive or attacker.dying or not target or target.side ~= "enemy" or target.isSoulSplit or not target.alive or target.dying or (target.hp or 0) <= 0 or (tonumber(dmg) or 0) <= 0 or flags.basicAttack ~= true or flags.noProcs or flags.soulSplitDamage or isChain or isTransfer or flags.skillDamage or flags.battleSkillDamage or flags.skillAttack or flags.imprintDamage or flags.indirect or M.area_first_hit.blocks(bf, attacker, target, flags, "soul_split") or flags.dot or flags.damageOverTime or flags.reflected or flags.reflection or flags.itemDamage or flags.fromItem or flags.combatExperienceReplay or attacker._inChainProcess or attacker._inTransferProcess or attacker._inAnnihilationProcess then
		return
	end

	if flags.projectile and flags.projectile.pierce and flags.projectile.pierce._primaryHitDone then
		return
	end

	if target._splitSoul and M.soul_split.living(target._splitSoul) then
		return
	end

	M.soul_split.migrateUnit(attacker)

	local stats = nil

	for _, imprint in pairs(attacker.imprints or {}) do
		if imprint.id == "soul_split" then
			stats = require("src.data.constants").imprint.definitions.soul_split.levels[math.max(1, math.min(5, math.floor(tonumber(imprint.level) or 1)))].stats

			break
		end
	end

	if not stats then
		return
	end

	local now = tonumber(bf._waveTimeAcc) or 0
	local wave = bf._soulSplitWave or bf

	if attacker._soulSplitWave == wave and now + 1e-09 < (attacker._soulSplitReadyAt or 0) then
		return
	end

	local width = target._bodyColW or target.colW or 20
	local facing = tonumber(target.facing) or (attacker.x or 0) < (target.x or 0) and -1 or 1
	local spawnX = (target.x or 0) - (facing < 0 and -1 or 1) * (width + 8)
	local spawnY = target.y or 0

	if bf.area then
		local area = bf.area

		spawnX = math.max((area.x or 0) + width / 2 + 4, math.min((area.x or 0) + (area.w or 640) - width / 2 - 4, spawnX))
	end

	local skinKey = "__soul_split_" .. tostring(target.skin or target.kind or "")

	if bf.assets and bf.assets.units then
		bf.assets.units[skinKey] = bf.assets.units[target.skin]
	end

	local proxy = setmetatable({
		kind = "Soul Split",
		isSummon = true,
		_entryAttackBlocked = false,
		dmg = 0,
		spawnRamp = 0.2,
		spawnT = 1,
		_enteredBattlefield = true,
		speed = 0,
		_soulActive = true,
		coolTicks = 999999,
		_soulAge = 0,
		isSoulSplit = true,
		_soulBody = target,
		_soulWorld = bf,
		_soulRemaining = stats.duration,
		_soulDuration = stats.duration,
		_soulX = spawnX,
		_soulY = spawnY,
		skin = skinKey,
		facing = facing,
		anim = {
			name = "idle",
			t = 0,
			frame = 1
		},
		imprints = {},
		scale = target.scale,
		size = target.size
	}, soulProxyMeta)

	for _, prefix in ipairs({
		"col",
		"_bodyCol"
	}) do
		proxy[prefix .. "X"] = (target[prefix .. "X"] or (target.x or 0) - width / 2) + spawnX - (target.x or 0)
		proxy[prefix .. "Y"] = target[prefix .. "Y"] or spawnY - 16
		proxy[prefix .. "W"] = target[prefix .. "W"] or width
		proxy[prefix .. "H"] = target[prefix .. "H"] or 24
	end

	target._splitSoul = proxy
	bf.enemies[#bf.enemies + 1] = proxy
	attacker._soulSplitReadyAt = now + stats.icd
	attacker._soulSplitWave = wave

	return proxy
end

M.soul_split.update = function (bf, dt)
	local enemies = bf.enemies or {}

	for i = #enemies, 1, -1 do
		local entry = bf.enemies[i]

		if entry.isSoulSplit then
			entry._soulAge = entry._soulAge + dt
			entry._soulRemaining = entry._soulRemaining - dt

			for _, field in ipairs({
				"_soulFlash",
				"_soulShake"
			}) do
				local fx = rawget(entry, field)

				if fx then
					fx.t = fx.t + dt

					if fx.dur <= fx.t then
						rawset(entry, field, nil)
					end
				end
			end

			if not M.soul_split.living(entry) then
				entry._soulActive = false

				if entry._soulBody._splitSoul == entry then
					entry._soulBody._splitSoul = nil
				end

				table.remove(bf.enemies, i)
			end
		end
	end
end

M.soul_split.wrapDamage = function (bf, hitFn)
	return function (unit, dmg, source, extra, flags)
		if not unit or not unit.isSoulSplit then
			return hitFn(unit, dmg, source, extra, flags)
		end

		if not M.soul_split.living(unit) then
			return 0
		end

		local flagsCopy = {}

		for k, v in pairs(flags or {}) do
			flagsCopy[k] = v
		end

		flagsCopy.soulSplitDamage = true
		flagsCopy.noProcs = true

		local result = hitFn(unit._soulBody, dmg, source, nil, flagsCopy)

		if (tonumber(result) or 0) > 0 then
			M.soul_split.struck(unit)
		end

		return result
	end
end

M.earthquake = {
	params = function (unit)
		if not unit or unit.isUndyingSoul then
			return
		end

		for _, imprint in pairs(unit.imprints or {}) do
			if imprint and imprint.id == "earthquake" then
				local stats = imprint.stats

				if imprint.level then
					local levels = require("src.data.constants").imprint.definitions.earthquake.levels

					stats = levels[math.max(1, math.min(#levels, math.floor(tonumber(imprint.level) or 1)))].stats
				end

				stats = stats or {}

				return tonumber(stats.damageMult) or 1.5, 0.12, tonumber(stats.icd) or 7, tonumber(stats.stunDur) or 0.8
			end
		end
	end,
	onHit = function (bf, attacker, target, dmg, flags, isChain, isTransfer)
		flags = flags or {}

		if not bf or not attacker or not attacker.alive or attacker.dying or not target or not target.alive or target.dying or (tonumber(target.hp) or 0) <= 0 or (tonumber(dmg) or 0) <= 0 or flags.basicAttack ~= true or isChain or isTransfer or flags.battleSkillDamage or flags.skillDamage or flags.skillAttack or flags.imprintDamage or M.area_first_hit.blocks(bf, attacker, target, flags, "earthquake") or flags.indirect or flags.dot or flags.damageOverTime or flags.burn or flags.poison or flags.bleed or flags.itemDamage or flags.fromItem or flags.reflected or flags.reflection or flags.combatExperienceReplay or attacker._inChainProcess or attacker._inTransferProcess or attacker._inAnnihilationProcess then
			return
		end

		local proj = flags.projectile

		if proj and proj.pierce and proj.pierce._primaryHitDone then
			return
		end

		local damageMult, chance, icd, stunDur = M.earthquake.params(attacker)

		if not damageMult then
			return
		end

		local now = tonumber(bf._waveTimeAcc) or 0

		if attacker._earthquakeWave == (bf._earthquakeWave or bf) and now + 1e-09 < (attacker._earthquakeReadyAt or 0) then
			return
		end

		if chance <= love.math.random() then
			return
		end

		attacker._earthquakeReadyAt = now + icd
		attacker._earthquakeWave = bf._earthquakeWave or bf

		return damageMult, stunDur
	end,
	stunDuration = function (target, base, bonus)
		return ((tonumber(base) or 0) + (tonumber(bonus) or 0)) * (target and target.isBoss and 0.5 or 1)
	end
}

M.execute = {
	params = function (unit)
		if not unit or unit.isUndyingSoul then
			return
		end

		for _, imprint in pairs(unit.imprints or {}) do
			if imprint and imprint.id == "execute" then
				local stats = imprint.stats

				if imprint.level then
					local levels = require("src.data.constants").imprint.definitions.execute.levels

					stats = levels[math.max(1, math.min(#levels, math.floor(tonumber(imprint.level) or 1)))].stats
				end

				return tonumber(stats and stats.threshold) or 0.1, tonumber(stats and stats.icd) or 1.5
			end
		end
	end,
	damage = function (bf, attacker, target, dmg, flags, isChain, isTransfer)
		flags = flags or {}

		if not bf or not attacker or not target or not target.alive or target.dying or target.isBoss or (tonumber(target.hp) or 0) <= 0 or (tonumber(target.maxhp) or 0) <= 0 or (tonumber(dmg) or 0) <= 0 or flags.basicAttack ~= true or isChain or isTransfer or flags.battleSkillDamage or flags.skillDamage or flags.skillAttack or flags.imprintDamage or M.area_first_hit.blocks(bf, attacker, target, flags, "execute") or flags.indirect or flags.dot or flags.damageOverTime or flags.burn or flags.poison or flags.bleed or flags.itemDamage or flags.fromItem or flags.reflected or flags.reflection or flags.combatExperienceReplay or attacker._inChainProcess or attacker._inTransferProcess or attacker._inAnnihilationProcess then
			return 0
		end

		local proj = flags.projectile

		if proj and proj.pierce and proj.pierce._primaryHitDone then
			return 0
		end

		local threshold = M.execute.params(attacker)

		if not threshold then
			return 0
		end

		local now = tonumber(bf._waveTimeAcc) or 0

		if attacker._executeWave == (bf._executeWave or bf) and now + 1e-09 < (attacker._executeReadyAt or 0) then
			return 0
		end

		if threshold < target.hp / target.maxhp then
			return 0
		end

		return target.hp
	end,
	onSuccess = function (bf, unit)
		local _, icd = M.execute.params(unit)

		unit._executeWave = bf._executeWave or bf
		unit._executeReadyAt = (tonumber(bf._waveTimeAcc) or 0) + (icd or 1.5)
	end
}

M.overdrive = {
	boost = function (unit)
		for _, imprint in pairs(unit and unit.imprints or {}) do
			if imprint and imprint.id == "overdrive" then
				local stats = imprint.stats

				if imprint.level then
					local levels = require("src.data.constants").imprint.definitions.overdrive.levels

					stats = levels[math.max(1, math.min(#levels, math.floor(tonumber(imprint.level) or 1)))].stats
				end

				return tonumber(stats and stats.killDamageBoost) or 1
			end
		end

		return 1
	end
}

M.enlarge = {
	stats = function (imprint)
		local levels = require("src.data.constants").imprint.definitions.enlarge.levels

		if imprint and imprint.level then
			return levels[math.max(1, math.min(#levels, math.floor(tonumber(imprint.level) or 1)))].stats
		end

		return imprint and imprint.stats or levels[1].stats
	end
}

M.slow_effects = {
	movementMultiplier = function (unit)
		local mult = slowFactor(unit, SLOW_LIST_A)

		if mult < 1 and unit and unit.side == "ally" then
			local relief = require("src.game.awakening").slowRelief(unit)

			if relief > 0 then
				mult = 1 - (1 - mult) * (1 - relief)
			end
		end

		return mult
	end,
	attackMultiplier = function (unit)
		local mult = slowFactor(unit, SLOW_LIST_B)

		if unit and unit.shrinkDebuff and (tonumber(unit.shrinkDebuff.dur) or 0) > 0 then
			mult = math.min(mult, require("src.game.unit_abilities").shrink_imprint.getAttackSpeedMultiplier(unit))
		end

		return mult
	end,
	apply = function (unit, key, frac, dur)
		local existing = unit[key]

		unit[key] = {
			slowFrac = math.max(existing and (tonumber(existing.dur) or 0) > 0 and (tonumber(existing.slowFrac) or 0) or 0, math.max(0, math.min(0.95, tonumber(frac) or 0))),
			dur = math.max(0, tonumber(dur) or 0)
		}

		return unit[key]
	end
}

M.chill = {
	params = function (unit, target)
		if not unit or unit.isUndyingSoul then
			return
		end

		local best = nil

		for _, imprint in pairs(unit.imprints or {}) do
			if imprint and imprint.id == "chill" then
				local stats = imprint.stats

				if imprint.level then
					local levels = require("src.data.constants").imprint.definitions.chill.levels

					stats = levels[math.max(1, math.min(#levels, math.floor(tonumber(imprint.level) or 1)))].stats
				end

				local frac = tonumber(stats and stats.slowFrac) or 0.25

				if target and target.isBoss then
					frac = tonumber(stats and stats.bossSlowFrac) or frac * 0.5
				end

				best = math.max(best or 0, frac)
			end
		end

		return best, 2
	end,
	apply = function (unit, target)
		if not target or not target.alive or target.dying or (tonumber(target.hp) or 0) <= 0 then
			return false
		end

		local frac, dur = M.chill.params(unit, target)

		if not frac then
			return false
		end

		M.slow_effects.apply(target, "chill", frac, dur)

		return true
	end
}

M.shared_aggro = {
	rule = "deeper",
	MARGIN = 24,
	attacked = function (bf, enemy)
		if not bf or not enemy or not enemy.alive or enemy.dying or enemy._wastelandPiperCharm then
			return false
		end

		bf.allyDetectUnlocked = true

		if bf.globalAggroTarget == enemy then
			return true
		end

		local current = bf.globalAggroTarget

		if M.shared_aggro.rule ~= "every" and isAliveNoCharm(current) and (tonumber(enemy.x) or 0) >= (tonumber(current.x) or 0) - M.shared_aggro.MARGIN then
			return false
		end

		bf.globalAggroTarget = enemy

		return true
	end
}

M.fear = {
	params = function (unit)
		if not unit or unit.isUndyingSoul then
			return
		end

		for _, imprint in pairs(unit.imprints or {}) do
			if imprint and imprint.id == "fear" then
				local stats = imprint.stats

				if imprint.level then
					local levels = require("src.data.constants").imprint.definitions.fear.levels

					stats = levels[math.max(1, math.min(#levels, math.floor(tonumber(imprint.level) or 1)))].stats
				end

				stats = stats or {}

				return tonumber(stats.chance) or 0.15, tonumber(stats.duration) or 0.8, tonumber(stats.icd) or 3
			end
		end
	end,
	onHit = function (bf, attacker, target, dmg, flags, isChain, isTransfer)
		flags = flags or {}

		if not bf or not attacker or not target or not target.alive or target.dying or (tonumber(target.hp) or 0) <= 0 or (tonumber(dmg) or 0) <= 0 or flags.basicAttack ~= true or isChain or isTransfer or flags.battleSkillDamage or flags.skillDamage or flags.skillAttack or flags.imprintDamage or M.area_first_hit.blocks(bf, attacker, target, flags, "fear") or flags.indirect or flags.dot or flags.damageOverTime or flags.burn or flags.poison or flags.bleed or flags.itemDamage or flags.fromItem or flags.reflected or flags.reflection or flags.combatExperienceReplay or attacker._inChainProcess or attacker._inTransferProcess or attacker._inAnnihilationProcess then
			return false
		end

		local proj = flags.projectile

		if proj and proj.pierce and proj.pierce._primaryHitDone then
			return false
		end

		if M.fear.held(target) then
			return false
		end

		local chance, duration, icd = M.fear.params(attacker)

		if not chance then
			return false
		end

		local now = tonumber(bf._waveTimeAcc) or 0

		if attacker._fearWave == (bf._fearWave or bf) and now + 1e-09 < (attacker._fearReadyAt or 0) then
			return false
		end

		if chance <= love.math.random() then
			return false
		end

		target.fearT = math.max(tonumber(target.fearT) or 0, duration * (target.isBoss and 0.5 or 1))
		attacker._fearReadyAt = now + icd
		attacker._fearWave = bf._fearWave or bf

		return true
	end,
	held = function (unit)
		if not unit then
			return false
		end

		if M.stage6_rift.isFlying(unit) then
			return true
		end

		for _, field in ipairs(MOTION_CLEAR_FIELDS) do
			if unit[field] then
				return true
			end
		end

		return unit.side ~= "ally" and require("src.game.bossSkill").isCasting(unit)
	end,
	release = function (unit)
		if (tonumber(unit and unit.fearT) or 0) > 0 and M.fear.held(unit) then
			unit.fearT = nil

			return true
		end

		return false
	end,
	fleeStep = function (want, room)
		return math.max(0, math.min(tonumber(want) or 0, tonumber(room) or math.huge))
	end,
	rightRoom = function (bf, unit, reach, limit)
		if not bf or not unit or not unit._enteredBattlefield or not tonumber(limit) or not bf.entitySpriteBoundsWorld then
			return math.huge
		end

		local right = (tonumber(unit.x) or 0) + (tonumber(reach) or 32) * 0.5
		local found = false
		local anim = unit.anim
		local savedName = anim and anim.name
		local savedFrame = anim and anim.frame

		for _, name in ipairs(ANIM_PAIR_B) do
			for frame = 1, 16 do
				if anim then
					anim.frame = frame
					anim.name = name
				end

				local left, _, width = bf:entitySpriteBoundsWorld(unit, reach)

				if left and width and width > 0 then
					right = found and math.max(right, left + width) or left + width
					found = true
				end

				if not anim then
					break
				end
			end
		end

		if anim then
			anim.frame = savedFrame
			anim.name = savedName
		end

		return limit - right
	end
}

local BLAST_RADIUS = 70

M.self_destruct = {
	damage = function (unit)
		if not unit or unit.isClone then
			return 0
		end

		local frac = 0.25

		for _, imprint in pairs(unit.imprints or {}) do
			if imprint and imprint.id == "self_destruct" then
				local stats = imprint.stats

				if imprint.level then
					local levels = require("src.data.constants").imprint.definitions.self_destruct.levels

					stats = levels[math.max(1, math.min(#levels, math.floor(tonumber(imprint.level) or 1)))].stats
				end

				frac = tonumber(stats and stats.hpDamageFrac) or frac

				break
			end
		end

		return math.max(0, tonumber(unit.maxhp) or 0) * math.max(0, frac)
	end,
	stun = function (target, source)
		if not target or not target.alive or not not target.dying then
			return
		end

		local dur = 1

		for _, imprint in pairs(source and source.imprints or {}) do
			if imprint and imprint.id == "self_destruct" then
				local levels = require("src.data.constants").imprint.definitions.self_destruct.levels
				local entry = levels[math.max(1, math.min(#levels, math.floor(tonumber(imprint.level) or 1)))]

				dur = tonumber(entry and entry.stats and entry.stats.stunDur) or dur

				break
			end
		end

		target.stunT = math.max(tonumber(target.stunT) or 0, dur)
	end,
	detonate = function (bf, unit, dmg, ctx)
		local gx, gy = bf:entityGroundPoint(unit)
		local fxMod = require("src.ui.effects").self_destruct

		if fxMod.STYLE == "plain" then
			local cx = unit.x + (unit._visCenterXOff or 0)
			local cy = unit.y + (unit._visCenterYOff or 0)

			for _, foe in ipairs(bf[ctx.foes] or {}) do
				if foe.alive and not foe.dying then
					local dx = foe.x - cx
					local dy = foe.y - cy

					if dx * dx + dy * dy <= BLAST_RADIUS * BLAST_RADIUS then
						ctx.hurt(foe)
					end
				end
			end

			if _G.Render2 and _G.Render2.addExplosionEffect then
				_G.Render2.addExplosionEffect(unit.x, ctx.anchorY, BLAST_RADIUS, gy)
			end

			return nil
		end

		local lookDur = fxMod.duration(fxMod.STYLE)
		local blast = {
			t = 0,
			kind = "self_destruct_blast",
			look = fxMod.STYLE,
			x = gx,
			y = ctx.anchorY,
			footY = gy,
			lookDur = lookDur,
			dur = lookDur / math.max(0.1, tonumber(require("src.game.combat").battle_speed.x1Share(bf)) or 1),
			radius = BLAST_RADIUS,
			dmg = dmg,
			owner = unit,
			foes = ctx.foes,
			hurt = ctx.hurt,
			hitTargets = {}
		}

		bf.vfx = bf.vfx or {}
		bf.vfx[#bf.vfx + 1] = blast

		M.self_destruct.update(bf, blast)

		return blast
	end,
	update = function (bf, blast)
		if blast.finished then
			return
		end

		if (blast.t or 0) >= (blast.dur or 0) then
			blast.finished = true

			return
		end

		local fxMod = require("src.ui.effects").self_destruct
		local rects = {}
		local minX, minY, maxX, maxY = nil, nil, nil, nil

		fxMod.forEachFireRect({
			x = blast.x,
			y = blast.y,
			footY = blast.footY,
			t = fxMod.blastTime(blast),
			radius = blast.radius
		}, blast.look, function (x1, y1, x2, y2)
			rects[#rects + 1] = {
				x1,
				y1,
				x2,
				y2
			}
			minX = math.min(minX or x1, x1)
			minY = math.min(minY or y1, y1)
			maxX = math.max(maxX or x2, x2)
			maxY = math.max(maxY or y2, y2)
		end)

		if #rects == 0 then
			return
		end

		local imp = require("src.game.projectiles").imp_explosion
		local foesAreEnemies = blast.foes == "enemies"

		for _, foe in ipairs(bf[blast.foes] or {}) do
			if foe and foe.alive and not foe.dying and not blast.hitTargets[foe] then
				local foeLeft = foe.colX and foe.colX + imp.getVisualOffsetX(foe) or (foe.x or 0) - 8
				local foeTop = foe.colY or (foe.y or 0) - 12
				local foeRight = foeLeft + (foe.colW or 16)
				local foeBottom = foeTop + (foe.colH or 24)

				if foeRight > minX and maxX > foeLeft and foeBottom > minY and maxY > foeTop then
					local mask = imp.targetMask(foe, not foesAreEnemies and bf.getUnitAssetForAlly and bf:getUnitAssetForAlly(foe) or bf.getUnitAssetForEnemy and bf:getUnitAssetForEnemy(foe))
					local contact = false

					for _, rect in ipairs(rects) do
						if not mask and foeRight > rect[1] and rect[3] > foeLeft and foeBottom > rect[2] and rect[4] > foeTop or imp.maskContact(mask, rect[1], rect[2], rect[3], rect[4]) then
							contact = true

							break
						end
					end

					if contact then
						blast.hitTargets[foe] = true

						blast.hurt(foe)
					end
				end
			end
		end
	end
}

M.lifesteal = {
	rate = function (imprint)
		local stats = imprint and imprint.stats

		if imprint and imprint.level then
			local levels = require("src.data.constants").imprint.definitions.lifesteal.levels

			stats = levels[math.max(1, math.min(#levels, math.floor(tonumber(imprint.level) or 1)))].stats
		end

		return math.max(0, tonumber(stats and stats.stealFrac) or 0)
	end,
	healAmount = function (bf, healer, dealt, flags, isChain, isTransfer)
		flags = flags or {}

		local proj = flags.projectile

		return math.floor(math.max(0, tonumber(dealt) or 0) / math.max(1, tonumber(bf and bf._randomOptionBattleFervorMul) or 1) * M.lifesteal.rate(healer) * ((isChain or isTransfer or flags.basicAttack ~= true or flags.imprintDamage or flags.area_damage or flags.areaDamage or flags.aoe or flags.explosion or bf and (bf._inChainProcess or bf._inTransferProcess or bf._inAnnihilationProcess) or proj and proj.pierce and proj.pierce._primaryHitDone) and 0.3333333333333333 or 1) + 0.5)
	end
}

M.status_effects = {
	blindMiss = function (unit, flags)
		if not unit or (unit.blindT or 0) <= 0 then
			return false
		end

		flags = flags or {}

		return not flags.dot and not flags.burn and not flags.poison and not flags.bleed and not flags.damageOverTime and flags.directDamage ~= false and not flags.resolvedDamage and not flags.combatExperienceReplay and not flags.selfDamage and not flags.hpCost and not flags.hpLoss
	end
}

M.dreambound_flesh = {
	matches = function (unit)
		if not unit or unit.side ~= "ally" or unit.sym ~= "H" or tonumber(unit.rank or unit.star or 1) ~= 1 or unit.isSummon or unit.isShadowMinion or unit.isUndyingSoul then
			return false
		end

		for _, field in ipairs({
			"subclass",
			"subclassName",
			"subclassKey"
		}) do
			if BEAST_CAVALRY_NAMES[unit[field]] then
				return true
			end
		end

		return false
	end,
	direct = function (unit, source, flags)
		flags = flags or {}

		if source == unit or source and (source.isPoison or source.isFirebreatherBurn or source.isDragonkinBurn or source.isDamageOverTime or source.isReflection or source.reflected) then
			return false
		end

		return not flags.dot and not flags.poison and not flags.burn and not flags.bleed and not flags.damageOverTime and not flags.selfDamage and not flags.hpCost and not flags.hpLoss and not flags.healthCost and not flags.indirect and flags.directDamage ~= false and not flags.reflected and not flags.reflection and not flags.resolvedDamage and not flags.combatExperienceReplay and not flags.factionAbyssShared and not flags.sharedDamage and not flags.damageShared
	end,
	split = function (bf, unit, amount, source, flags)
		if not bf or bf.mode ~= "battle" or not M.dreambound_flesh.matches(unit) or not unit.alive or unit.dying or (unit.hp or 0) <= 0 or (amount or 0) <= 0 or not M.dreambound_flesh.direct(unit, source, flags) then
			return amount
		end

		local half = amount * 0.5

		bf._dreamboundFlesh = bf._dreamboundFlesh or {}

		table.insert(bf._dreamboundFlesh, {
			unit = unit,
			amount = half,
			due = (bf._dreamboundFleshTime or 0) + 2
		})

		return half
	end,
	clear = function (bf)
		if bf then
			bf._dreamboundFleshTime = nil
			bf._dreamboundFlesh = nil
		end
	end,
	update = function (bf, dt, onDeath)
		if not bf then
			return
		end

		if bf.mode ~= "battle" then
			M.dreambound_flesh.clear(bf)

			return
		end

		bf._dreamboundFleshTime = (bf._dreamboundFleshTime or 0) + math.max(0, tonumber(dt) or 0)

		if not bf._dreamboundFlesh then
			return
		end

		local list = bf._dreamboundFlesh
		local now = bf._dreamboundFleshTime
		local i = 1

		while i <= #list do
			local entry = list[i]
			local unit = entry.unit

			if not unit or not unit.alive or unit.dying or (unit.hp or 0) <= 0 then
				table.remove(list, i)
			elseif entry.due <= now + 1e-09 then
				table.remove(list, i)

				require("src.game.combat").battle_meter.hit(unit, unit.hp, entry.amount)

				unit.hp = (unit.hp or 0) - entry.amount
				unit._factionForestLastHP = unit.hp
				unit._factionShieldLastHP = unit.hp

				if unit._escapeCloakLastHP ~= nil then
					unit._escapeCloakLastHP = unit.hp
				end

				if unit._holyGuardLastHP ~= nil then
					unit._holyGuardLastHP = unit.hp
				end

				if unit._holyBarrierShield then
					unit._holyBarrierShield.lastHP = unit.hp
				end

				require("src.game.unit_abilities").guardian_oath.recordHP(unit)

				if unit.hp <= 0 and onDeath then
					onDeath(unit)
				end
			else
				i = i + 1
			end
		end

		if #list == 0 then
			bf._dreamboundFlesh = nil
		end
	end
}

M.enemy_entry = {
	canBeTargeted = function (bf, enemy)
		if not enemy or enemy.side == "ally" or enemy.awakeningPoint then
			return true
		end

		if enemy._enteredBattlefield then
			return true
		end

		if enemy.side ~= "enemy" and not enemy.kind and enemy._entryAttackBlocked == nil then
			return true
		end

		local area = bf and bf.area

		if not bf or not area or not area.w or area.w <= 0 then
			return not enemy._entryAttackBlocked
		end

		local ui = bf.ui or {}
		local edge = (area.x or 0) + area.w - math.floor(12 * (ui.scale or 1))
		local size = math.max(32, math.floor(math.max(32, bf._enemyEntrySize or ui.battle and ui.battle.allySize32 or 32) / 32) * 32)
		local probe = (enemy.x or 0) + size * 0.5

		if bf.entitySpriteBoundsWorld then
			local left, _, width = bf:entitySpriteBoundsWorld(enemy, size)

			if left and width and width > 0 then
				probe = left + width
			end
		end

		if edge >= probe then
			enemy._entryAttackBlocked = false
			enemy._enteredBattlefield = true

			return true
		end

		enemy._entryAttackBlocked = true

		return false
	end,
	clearSpawn = function (bf, unit, reach, limit)
		if not bf or not unit or not tonumber(limit) or not bf.entitySpriteBoundsWorld then
			return 0
		end

		local anim = unit.anim
		local savedName = anim and anim.name
		local savedFrame = anim and anim.frame
		local best = -math.huge

		for _, name in ipairs({
			"walk",
			"idle"
		}) do
			for frame = 1, 16 do
				if anim then
					anim.frame = frame
					anim.name = name
				end

				local left, _, width = bf:entitySpriteBoundsWorld(unit, reach)

				if left and width and width > 0 then
					best = math.max(best, limit - left)
				end

				if not anim then
					break
				end
			end
		end

		if anim then
			anim.frame = savedFrame
			anim.name = savedName
		end

		if best <= -1 then
			return 0
		end

		local shift = best + 1

		unit.x = (tonumber(unit.x) or 0) + shift

		for _, field in ipairs({
			"baseX",
			"_stage6RiftSafeX",
			"_stage6RiftPlacementSafeX"
		}) do
			if tonumber(unit[field]) then
				unit[field] = unit[field] + shift
			end
		end

		return shift
	end,
	walk = function (bf, unit, dt, speedMul, kbOverride, clearStun)
		unit.target = nil
		unit.shotPending = false
		unit.pendingTarget = nil
		unit._meleeLoop = false
		unit._pendingGoblinHit = nil
		unit._pendingOrcHit = nil
		unit._pendingHowlHit = nil
		unit._eyeWarlockOrbPending = nil
		unit._eyeWarlockOrbTarget = nil

		local speed = (unit.speed or 30) * (speedMul or 1)

		if _G.__slotStage4MarshMoveSpeed then
			speed = __slotStage4MarshMoveSpeed(unit, speed)
		end

		speed = speed * require("src.game.awakening").speed(bf, unit) * require("src.game.combat").slow_effects.movementMultiplier(unit)

		if clearStun or (unit.stunT or 0) > 0 then
			unit.stunT = nil
			unit._stunIdleApplied = nil
			unit._suppressAttack = nil
		end

		local move = not (kbOverride or unit._kb or (unit._ankleTrapT or 0) > 0 or (unit._gateNetT or 0) > 0) and math.max(0, speed * (dt or 0)) or 0

		unit.x = (unit.x or 0) - move
		unit.facing = -1

		if unit.anim and not unit.dying and unit.anim.name ~= (move > 0 and "walk" or "idle") then
			unit.anim.name = move > 0 and "walk" or "idle"
			unit.anim.frame = 1
			unit.anim.t = 0
			unit.anim.reverse = nil
		end
	end
}

M.enemy_entry.animate = function (unit, sheet, dt)
	if not unit.anim or not sheet or not sheet.animations or unit.dying or (unit._frostSpikeFreezeT or 0) > 0 then
		return
	end

	local want = unit.anim.name == "walk" and "walk" or "idle"

	if not sheet.animations[want] then
		want = sheet.animations.walk and "walk" or "idle"
	end

	if not sheet.animations[want] then
		return
	end

	if unit.anim.name ~= want then
		unit.anim.name = want
		unit.anim.frame = 1
		unit.anim.t = 0
		unit.anim.reverse = nil
	end

	local def = sheet.animations[want]
	local frameDur = math.max(0.001, def.speed or 0.12)

	if not unit.anim._desynced then
		unit.anim.frame = love.math.random(1, math.max(1, def.frames or 1))
		unit.anim.t = love.math.random() * frameDur * 0.9
		unit.anim._desynced = true
	end

	unit.anim.t = (unit.anim.t or 0) + math.max(0, dt or 0)

	local steps = math.floor(unit.anim.t / frameDur)

	unit.anim.t = unit.anim.t - steps * frameDur
	unit.anim.frame = ((unit.anim.frame or 1) - 1 + steps) % math.max(1, def.frames or 1) + 1
end

M.gate_line = {
	left = function (bf)
		if not bf or not bf.area or not bf.area.x then
			return nil
		end

		return bf.area.x + math.floor(12 * ((bf.ui or {}).scale or 1))
	end,
	ownFrom = function (unit)
		if unit then
			unit._gateOwnFromX = tonumber(unit.x)
		end
	end,
	hold = function (bf, unit)
		local x = unit and tonumber(unit.x)

		if not bf or not x then
			return
		end

		local ownFrom = tonumber(unit._gateOwnFromX)

		unit._gateOwnFromX = nil

		local left = M.gate_line.left(bf)
		local back = ownFrom and math.max(0, left - x) or 0 -- [?]
		local gateX = tonumber(unit._gateX) or x

		unit._gateX = x

		if unit._dimensionalPocket or x >= gateX - back then
			return
		end

		if not left or not bf.entitySpriteBoundsWorld then
			return
		end

		local size = tonumber(bf._enemyEntrySize) or 32
		local asset = bf.getUnitAssetForEnemy and bf:getUnitAssetForEnemy(unit)
		local frameW = tonumber(asset and asset.frameW)

		if frameW and left <= x - frameW * math.max(1, math.floor(size / 32 + 0.5)) * 0.5 then
			return
		end

		local target = math.min(left - spriteReach(bf, unit, size, x), gateX) - back

		if x < target then
			unit._gateX = target
			unit.x = target

			if unit._kb and (tonumber(unit._kb.vx) or 0) < 0 then
				unit._kb.vx = 0
			end
		end
	end
}

M.anchored_stance = {
	has = function (unit)
		if not unit or unit.side and unit.side ~= "ally" or unit.isItemEffect or unit.isGuardianGolem or unit.isHusk or not hasRandomOption29(unit) then
			return false
		end

		return require("src.data.randomoption").canBasicAttack(unit) and true or false
	end,
	bonus = function (unit)
		return M.anchored_stance.has(unit) and 40 or 0
	end,
	range = function (unit)
		local range = (tonumber(unit and (unit.distance or unit.stats and unit.stats.distance)) or 50) + M.anchored_stance.bonus(unit)

		if unit and unit._awakeningBattle then
			return require("src.game.awakening").basicRange(unit._awakeningBattle, unit, unit.pendingTarget or unit._awakening and unit._awakening.target, range, false)
		end

		return range
	end,
	active = function (bf, unit)
		return bf and bf.mode == "battle" and M.anchored_stance.has(unit)
	end,
	applyStatPreview = function (unit, owner)
		if unit then
			unit.distance = (unit.distance or 0) + M.anchored_stance.bonus(owner)
		end
	end,
	skillTargetAllowed = function (unit, target, distFn, rangeOverride)
		if not M.anchored_stance.has(unit) then
			return true
		end

		if not target then
			return false
		end

		return distFn(unit, target) <= ((rangeOverride or unit.skill and unit.skill.range or unit.distance or 50) + 1) ^ 2
	end,
	hasSkillTarget = function (bf, unit, predFn, distFn, rangeOverride)
		if not M.anchored_stance.has(unit) then
			return true
		end

		for _, enemy in ipairs(bf.enemies or {}) do
			if predFn(enemy, unit, bf) and M.anchored_stance.skillTargetAllowed(unit, enemy, distFn, rangeOverride) then
				return true
			end
		end

		return false
	end,
	reachable = function (bf, unit, current, candidates, predFn, pickFn)
		if not M.anchored_stance.active(bf, unit) then
			return current
		end

		if current and predFn(current) then
			return current
		end

		local pool = {}

		for _, cand in ipairs(candidates or {}) do
			if cand ~= current and predFn(cand) then
				pool[#pool + 1] = cand
			end
		end

		if #pool == 0 then
			return current
		end

		return pickFn(pool) or current
	end
}

M.ranged_footing = {
	MARGIN = 6,
	applies = function (unit)
		return require("src.game.projectiles").gunslinger_bullet.isWarlock(unit)
	end,
	canAttack = function (unit)
		if not M.ranged_footing.applies(unit) then
			return true
		end

		return not unit.anim or unit.anim.name ~= "walk"
	end,
	reach = function (unit, range)
		if not M.ranged_footing.applies(unit) then
			return range
		end

		if unit._footingHold then
			return math.huge
		end

		if unit.anim and unit.anim.name == "walk" then
			return math.max(1, range - M.ranged_footing.MARGIN)
		end

		return range
	end
}

M.chain_casting = {
	begin = function (unit)
		require("src.game.awakening").skillBegin(unit)
		require("src.game.unit_abilities").rift_arsenal.allyCast(unit)
		require("src.game.unit_abilities").spell_echo.allyCast(unit)
		require("src.game.combat").drowned_scepter.onCast(unit and unit._awakeningBattle, unit)
		require("src.game.combat").demon_pact.onCast(unit and unit._awakeningBattle, unit)

		local option = randomOption30Value(unit)
		local ratio = require("src.game.combat").reapers_hourglass.ratio(unit and unit._awakeningBattle)
		local skill = unit and unit.skill

		if not unit or not unit.skill or not option and not ratio or not M.combat_experience.directSource(nil, unit) or not skillData.isAttackSkillKind(skill.kind) then
			return
		end

		if skill._chainCast and (skill.state == "active" or skill.state == "casting" or skill.state == "precast") then
			return skill._chainCast
		end

		skill._chainCast = {
			used = false,
			owner = unit,
			skill = skill
		}
		skill._chainResetCredit = nil

		if option then
			skill.cdT = 0
		end

		return skill._chainCast
	end,
	capture = function (unit)
		return unit and unit.skill and unit.skill._chainCast or false
	end,
	reset = function (skill)
		local credit = skill and skill._chainResetCredit or 0
		local chain = skill and skill._chainCast
		local amount = 0

		if skill and chain and chain.hourglassPending then
			amount = chain.hourglassPending
			chain.hourglassPending = nil
		elseif chain and chain.hourglassDirect and (tonumber(skill.cdT) or 0) < (tonumber(skill.cd) or 0) then
			amount = chain.hourglassDirect
			chain.hourglassDirect = nil
		end

		if amount > 0 then
			credit = math.min(math.max(credit, tonumber(skill.cd) or 0), credit + amount)
		end

		return credit
	end,
	recordDamage = function (bf, target, dmg, source, flags, isTransfer)
		if not target or target.side ~= "enemy" or target.dying or (dmg or 0) <= 0 or target._chainCastingLethal ~= nil or flags and flags.combatExperienceReplay then
			return
		end

		local effHp = (target.hp or 0) - ((bf.timeStopT or 0) > 0 and (target._storedDamage or 0) or 0)

		if effHp <= 0 or dmg < effHp then
			return
		end

		target._chainCastingLethal = false

		if isTransfer or not flags or not flags.battleSkillDamage and not flags.skillDamage and not flags.skillAttack or flags.basicAttack or flags.itemDamage or flags.fromItem or flags.imprintDamage or flags.indirect or flags.reflected or flags.reflection then
			return
		end

		if not M.combat_experience.directSource(bf, source, flags) or source._inChainProcess or source._inTransferProcess then
			return
		end

		local chain = nil

		if flags.chainCast == nil and not flags.dot and not flags.burn and not flags.bleed and not flags.poison then
			chain = M.chain_casting.capture(source)
		end

		if chain and chain.owner == source then
			target._chainCastingLethal = chain
			target._chainCastingDirect = not flags.dot and not flags.burn and not flags.bleed and not flags.poison and not flags.damageOverTime
		end
	end,
	onDeath = function (enemy)
		if not enemy or enemy.side ~= "enemy" or enemy._chainCastingDeathHandled then
			return
		end

		enemy._chainCastingDeathHandled = true

		local chain = enemy._chainCastingLethal

		if not chain then
			return
		end

		local owner = chain.owner
		local skill = chain.skill

		if not owner or owner.skill ~= skill then
			return
		end

		if not chain.hourglass and enemy._chainCastingDirect and require("src.game.combat").reapers_hourglass.refund(owner._awakeningBattle, owner, skill, chain) > 0 then
			chain.hourglass = true
		end

		if chain.used then
			return
		end

		if not randomOption30Value(owner) then
			return
		end

		chain.used = true

		local remaining = math.max(0, math.max(0, tonumber(skill.cd) or 0) - (tonumber(skill.cdT) or 0))

		if remaining <= 0 then
			return
		end

		local amount = require("src.game.combat").reapers_hourglass.ratio(owner._awakeningBattle) * remaining -- [?]

		skill.cdT = (tonumber(skill.cdT) or 0) + amount

		require("src.game.awakening").externalCooldown(owner, amount)

		skill._chainResetCredit = (skill._chainResetCredit or 0) + amount
	end
}

M.opportunity_strikes = {
	hasDebuff = function (bf, target)
		return require("src.game.unit_abilities").debuffs.has(target)
	end,
	basicDamage = function (bf, target, dmg, source, flags)
		if not target or target.side ~= "enemy" or not flags or flags.basicAttack ~= true or flags.battleSkillDamage or flags.skillDamage or flags.skillAttack or flags.skillBig or flags.dot or flags.poison or flags.burn or flags.bleed or flags.damageOverTime or flags.indirect or flags.imprintDamage or flags.reflected or flags.reflection or flags.combatExperienceReplay then
			return dmg
		end

		if not M.combat_experience.directSource(bf, source, flags) or source._itemOwner or source.isFlameSpirit or source.isHusk or not require("src.data.randomoption").canBasicAttack(source) then
			return dmg
		end

		for _, option in ipairs(source.randomOptions or source.randomOption and {
			source.randomOption
		} or {}) do
			if tostring(option.id) == "27" then
				local pct = tonumber(tostring(option.variant and option.variant.value or ""):match("([%d%.]+)"))

				if pct and M.opportunity_strikes.hasDebuff(bf, target) then
					return dmg * (1 + pct / 100)
				end

				break
			end
		end

		return dmg
	end
}

M.combat_experience = {
	directSource = function (bf, source, flags)
		if bf and bf._combatExperienceContext and bf._combatExperienceContext.excluded then
			return nil
		end

		if flags and flags.combatExperienceSource ~= nil then
			source = flags.combatExperienceSource
		end

		if not source or source.side ~= "ally" or source.isItemEffect or source.isSummon or source.isClone or source.isShadowMinion or source.isUndyingSoul or source.isFireSpirit or source.isTower or source.isDecoyDummy or source.isGuardianGolem or flags and (flags.itemDamage or flags.fromItem) then
			return nil
		end

		return source
	end,
	basicDamage = function (bf, source, dmg, flags)
		if not flags or flags.basicAttack ~= true or flags.battleSkillDamage or flags.skillDamage or flags.skillAttack or flags.skillBig or flags.dot or flags.combatExperienceReplay then
			return dmg
		end

		local resolved = M.combat_experience.directSource(bf, source, flags)

		if not randomOption24(resolved) then
			return dmg
		end

		return dmg * (1 + randomOptionData.getCombatExperienceProgress(resolved) * 0.01)
	end,
	recordDamage = function (bf, target, dmg, source, flags)
		M.bounty.recordDamage(bf, target, dmg, source, flags)

		if not target or target.side ~= "enemy" or target.dying or (dmg or 0) <= 0 or flags and flags.combatExperienceReplay or target._combatExperienceKiller ~= nil then
			return
		end

		local effHp = (target.hp or 0) - ((bf.timeStopT or 0) > 0 and (target._storedDamage or 0) or 0)

		if effHp > 0 and effHp <= dmg then
			target._combatExperienceKiller = M.combat_experience.directSource(bf, source, flags) or false
		end
	end,
	onDeath = function (bf, enemy)
		M.bounty.onDeath(bf, enemy)

		if not enemy or enemy.side ~= "enemy" then
			return
		end

		local identity = enemy._greatswordDismountParent or enemy

		if identity._combatExperienceDeathCounted then
			return
		end

		identity._combatExperienceDeathCounted = true

		if not identity._waveSpawnEnemy or enemy.isSummon or enemy.isClone or enemy.isHusk or enemy.isStructure or enemy.isTower or enemy.isCrystalGuardWall or enemy._batMatronSummon then
			return
		end

		local killer = enemy._combatExperienceKiller or nil

		if not randomOption24(killer) then
			return
		end

		local _, _, kills = randomOptionData.getCombatExperienceProgress(killer)

		killer.combatExperienceKills = kills + 1

		local rosterUnit = killer.rosterIndex and bf.rosterUnits and bf.rosterUnits[killer.rosterIndex]

		if randomOption24(rosterUnit) then
			rosterUnit.combatExperienceKills = killer.combatExperienceKills
		end

		local meta = killer.rosterIndex and bf.rosterSpawnMeta and bf.rosterSpawnMeta[killer.rosterIndex]

		if randomOption24(meta) then
			meta.combatExperienceKills = killer.combatExperienceKills
		end
	end,
	wrapDamage = function (bf, hitFn)
		return function (unit, dmg, source, extra, flags)
			bf._combatExperienceContext = {
				source = source,
				excluded = not M.combat_experience.directSource(bf, source, flags),
				bountySource = M.bounty.source(bf, source, flags) or false
			}

			return hitFn(unit, dmg, source, extra, flags)
		end
	end
}

M.bounty = {
	source = function (bf, source, flags)
		if flags and flags.bountySource ~= nil then
			source = flags.bountySource
		end

		if flags and (flags.itemDamage or flags.fromItem) or bf and bf._combatExperienceContext and bf._combatExperienceContext.bountySource == false then
			return nil
		end

		local seen = {}

		while type(source) == "table" and not seen[source] do
			seen[source] = true

			if source.side ~= "ally" or source.isItemEffect or source.isGuardianGolem or source.isTower or source.isDecoyDummy or source.isStructure then
				return nil
			end

			if source.isSummon or source.isClone or source.isFireSpirit or source.isShadowMinion then
				source = source.master or source.summonOwner or source.cloneOwner
			else
				return source
			end
		end
	end,
	killCredit = function (bf, source, flags)
		if flags and flags.bountySource ~= nil then
			source = flags.bountySource
		end

		local seen = {}

		while type(source) == "table" and not seen[source] do
			seen[source] = true

			if source.side ~= "ally" or source.isGuardianGolem or source.isTower or source.isDecoyDummy or source.isStructure then
				return nil
			end

			if source.isItemEffect then
				source = source._itemOwner
			elseif source.isSummon or source.isClone or source.isFireSpirit or source.isShadowMinion then
				source = source.master or source.summonOwner or source.cloneOwner
			else
				return source
			end
		end
	end,
	recordDamage = function (bf, target, dmg, source, flags)
		if not target or target.side ~= "enemy" or target.dying or (dmg or 0) <= 0 or flags and flags.combatExperienceReplay or target._bountyKiller ~= nil then
			return
		end

		local effHp = (target.hp or 0) - ((bf.timeStopT or 0) > 0 and (target._storedDamage or 0) or 0)

		if effHp > 0 and effHp <= dmg then
			target._bountyKiller = M.bounty.source(bf, source, flags) or false
			target._killCredit = M.bounty.killCredit(bf, source, flags) or false

			if target._twinStarHealth and target._twinStarHealth._bountyKiller == nil then
				target._twinStarHealth._bountyKiller = target._bountyKiller
				target._twinStarHealth._killCredit = target._killCredit
			end
		end
	end,
	onDeath = function (bf, enemy)
		if not enemy or enemy.side ~= "enemy" or (enemy.hp or 0) > 0 then
			return
		end

		local identity = enemy._bountyIdentity or enemy._greatswordDismountParent or enemy

		if identity._bountyDeathCounted then
			return
		end

		identity._bountyDeathCounted = true

		require("src.game.combat").battle_meter.kill(bf, enemy)

		if not identity._waveSpawnEnemy or enemy.isSummon or enemy.isClone or enemy.isHusk or enemy.isStructure or enemy.isTower or enemy.isCrystalGuardWall or enemy._batMatronSummon then
			return
		end

		local killer = enemy._bountyKiller

		if killer == nil and enemy._twinStarHealth then
			killer = enemy._twinStarHealth._bountyKiller
		end

		if not killer then
			return
		end

		for _, option in ipairs(killer.randomOptions or killer.randomOption and {
			killer.randomOption
		} or {}) do
			if tostring(option.id) == "31" then
				local amount = math.max(5, math.min(9, tonumber(tostring(option.variant and option.variant.value or "+5"):match("%d+")) or 5))

				if type(bf.onCoinEvent) == "function" then
					bf.onCoinEvent({
						kind = "bounty",
						amount = amount,
						x = enemy.x,
						y = enemy.y,
						source = killer
					})
				end

				return amount
			end
		end
	end
}

M.heavyweight = {
	has = function (unit, id)
		for _, option in ipairs(unit and (unit.randomOptions or unit.randomOption and {
			unit.randomOption
		}) or {}) do
			if tostring(option.id) == id then
				return true
			end
		end

		return false
	end,
	isRosterUnit = function (unit)
		local sym = unit and unit.sym

		return unit ~= nil and not unit.isShadowMinion and not unit.isSummon and not unit.isClone and not unit.isFireSpirit and not unit.isTower and not unit.isDecoyDummy and not unit.isGuardianGolem and not unit.isItemEffect and (type(sym) ~= "string" or sym:find("ENEMY_") ~= 1)
	end,
	slotCost = function (unit)
		if not M.heavyweight.isRosterUnit(unit) then
			return 0
		end

		if M.heavyweight.has(unit, "32") then
			return 2
		end

		if M.heavyweight.has(unit, "14") then
			return 0
		end

		return 1
	end,
	count = function (list, rosterOnly)
		local total = 0

		for _, unit in ipairs(list or {}) do
			total = total + (rosterOnly and (M.heavyweight.isRosterUnit(unit) and 1 or 0) or M.heavyweight.slotCost(unit))
		end

		return total
	end,
	canAcquire = function (bf, unit)
		if not bf or not M.heavyweight.isRosterUnit(unit) or M.heavyweight.has(unit, "14") or M.heavyweight.has(unit, "32") then
			return false
		end

		local found = false

		for _, rosterUnit in ipairs(bf.rosterUnits or {}) do
			if rosterUnit == unit then
				found = true

				break
			end
		end

		if not found then
			return false
		end

		local upgrade = require("src.ui.upgrade")

		return 5 + (upgrade.getMaxUnitBonus and upgrade.getMaxUnitBonus() or 0) >= M.heavyweight.count(bf.rosterUnits) + 2 - M.heavyweight.slotCost(unit)
	end,
	choiceAllowed = function (bf, unit, ctx)
		if not (ctx and ctx.randomOption) then
			return true
		end

		local option = ctx.randomOption

		if tostring(option.id) == "32" then
			return M.heavyweight.canAcquire(bf, unit)
		end

		if tostring(option.id) == "14" then
			return not M.heavyweight.has(unit, "32")
		end

		return true
	end
}

M.predatory_instinct = {
	has = function (unit)
		if not require("src.data.randomoption").canBasicAttack(unit) or unit.side ~= "ally" then
			return false
		end

		for _, option in ipairs(unit.randomOptions or unit.randomOption and {
			unit.randomOption
		} or {}) do
			if tostring(option.id) == "25" then
				return true
			end
		end

		return false
	end,
	choose = function (attacker, candidates, state, distFn)
		local function pick(allowVisited, allowLast)
			local best, bestHp, bestDist = nil, nil, nil

			for _, enemy in ipairs(candidates) do
				if (allowLast or not state or enemy ~= state.last) and (allowVisited or not state or not state.visited[enemy]) then
					local hp = tonumber(enemy.hp) or math.huge
					local dist = distFn and distFn(attacker, enemy) or ((enemy.x or 0) - (attacker.x or 0)) ^ 2 + ((enemy.y or 0) - (attacker.y or 0)) ^ 2

					if not best or hp < bestHp or hp == bestHp and dist < bestDist then
						bestDist = dist
						bestHp = hp
						best = enemy
					end
				end
			end

			return best
		end

		return pick(false, false) or pick(true, false) or pick(true, true)
	end,
	select = function (bf, attacker, predFn, target, distFn)
		if not M.predatory_instinct.has(attacker) then
			return nil
		end

		if target then
			return predFn(target) and target or nil
		end

		local pool = {}

		for _, enemy in ipairs(bf.enemies or {}) do
			if predFn(enemy) then
				pool[#pool + 1] = enemy
			end
		end

		return M.predatory_instinct.choose(attacker, pool, attacker.role == "archer" and attacker._scatterScope or nil, distFn)
	end
}

M.rapid_fire_manual = {
	clear = function (bf)
		bf._rapidFireManual = nil
	end,
	beginBattle = function (bf)
		M.rapid_fire_manual.clear(bf)

		for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "RapidFireManual" then
				local itemDef = require("src.game.item").getById("38")

				bf._rapidFireManual = {
					members = {},
					bonus = require("src.game.item").levelValue(purchase, "attackSpeedBonus", itemDef.attackSpeedBonus),
					burst = itemDef.burstDuration,
					reload = itemDef.reloadDuration
				}

				local manual = bf._rapidFireManual

				for _, ally in ipairs(bf.allies or {}) do
					if isArcherAlly(ally) then
						manual.members[ally] = {}
					end
				end

				return
			end
		end
	end,
	state = function (bf, unit)
		local manual = bf and bf.mode == "battle" and bf._rapidFireManual

		if not manual or not manual.members[unit] or not isArcherAlly(unit) then
			return
		end

		local entry = manual.members[unit]

		if entry.startedAt == nil then
			return entry, "ready", manual.burst
		end

		local phase = (math.max(0, (bf._waveTimeAcc or 0) - entry.startedAt) + 1e-08) % (manual.burst + manual.reload)

		if phase < manual.burst then
			return entry, "burst", manual.burst - phase
		end

		return entry, "reload", manual.burst + manual.reload - phase
	end,
	canStart = function (bf, unit)
		local _, phase = M.rapid_fire_manual.state(bf, unit)

		return phase ~= "reload" or not not shotReady(unit)
	end,
	startAttack = function (bf, unit)
		local entry = M.rapid_fire_manual.state(bf, unit)

		if not entry then
			return
		end

		entry.basicMotion = not shotReady(unit)

		if not entry.basicMotion then
			return
		end

		entry.lastBasicAttackAt = bf._waveTimeAcc or 0

		if entry.startedAt == nil then
			entry.startedAt = entry.lastBasicAttackAt

			if _G.__slotTriggerItemPanelEffect then
				__slotTriggerItemPanelEffect(bf, "RapidFireManual", true)
			end
		end
	end,
	bonus = function (bf, unit)
		local _, phase = M.rapid_fire_manual.state(bf, unit)

		return phase == "burst" and bf._rapidFireManual.bonus or 0
	end,
	attackBonus = function (bf, unit)
		local entry = M.rapid_fire_manual.state(bf, unit)

		if not entry or not entry.basicMotion or shotReady(unit) or unit._casting or unit._forceAnim or unit.skill and (unit.skill.state == "active" or unit.skill.state == "casting" or unit.skill.state == "precast") then
			return 0
		end

		return M.rapid_fire_manual.bonus(bf, unit)
	end,
	animationMultiplier = function (bf, unit)
		local animName = unit.anim and unit.anim.name

		if animName ~= "attack" and animName ~= "attack2" and animName ~= "throw" and animName ~= "reload" then
			return 1
		end

		return 1 + M.rapid_fire_manual.attackBonus(bf, unit)
	end,
	applyStatPreview = function (stats, unit, bf)
		local bonus = M.rapid_fire_manual.bonus(bf, unit)

		if bonus > 0 then
			stats.aspd = (stats.aspd or 0) * (1 + bonus)
			stats.aspdBuffActive = true
		end
	end
}

M.retaliation_sigil = {
	clear = function (bf)
		local sig = bf._retaliationSigil

		for unit, entry in pairs(sig and sig.members or {}) do
			if entry.cast and unit.skill == entry.cast.extra then
				unit.skill = entry.cast.original
			end
		end

		bf._retaliationSigil = nil
	end,
	bind = function (bf)
		if not bf._retaliationSigil then
			return
		end

		local sig = bf._retaliationSigil

		for _, ally in ipairs(bf.allies or {}) do
			if isAliveHp(ally) and not sig.members[ally] then
				sig.members[ally] = {
					pending = 0,
					atk = tonumber(ally.dmg) or 0
				}
			end
		end
	end,
	beginBattle = function (bf)
		M.retaliation_sigil.clear(bf)

		for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "RetaliationSigil" then
				bf._retaliationSigil = {
					readyAt = 0,
					members = {},
					enemies = setmetatable({}, {
						__mode = "k"
					}),
					item = purchase
				}

				M.retaliation_sigil.bind(bf)

				return
			end
		end
	end,
	onEnemySkill = function (bf, enemy)
		require("src.game.awakening").enemySkillBegin(bf, enemy)

		local sig = bf._retaliationSigil

		if not sig or bf.mode ~= "battle" or not isAliveHp(enemy) or enemy.side ~= "enemy" or enemy._tricksterCharm or enemy.isCrystalGuardWall then
			return false
		end

		local now = bf._waveTimeAcc or 0

		if now + 1e-09 < sig.readyAt then
			return false
		end

		M.retaliation_sigil.bind(bf)

		local bestUnit, bestEntry = nil, nil

		for _, ally in ipairs(bf.allies or {}) do
			local entry = sig.members[ally]

			if retaliationReady(ally) and entry and (not bestEntry or bestEntry.atk < entry.atk) then
				bestEntry = entry
				bestUnit = ally
			end
		end

		if not bestUnit then
			return false
		end

		bestEntry.pending = bestEntry.pending + 1
		sig.readyAt = now + require("src.game.item").levelValue(sig.item, "triggerCooldown", require("src.game.item").getById("60").triggerCooldown)

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "RetaliationSigil", true)
		end

		return true
	end,
	observeEnemy = function (bf, enemy)
		local sig = bf._retaliationSigil

		if not sig and not bf._awakening then
			return
		end

		local states = sig and sig.enemies[enemy] or enemy._awakeningCastStates or {}

		if sig then
			sig.enemies[enemy] = states
		else
			enemy._awakeningCastStates = states
		end

		local changed = false

		for _, field in ipairs(BOSS_BUSY_FIELDS) do
			local now = not not enemy[field]

			if now and not states[field] then
				changed = true
			end

			states[field] = now
		end

		local biting = (enemy._wastelandBiteWindupT or 0) > 0

		if biting and not states.biting then
			changed = true
		end

		states.biting = biting

		if changed then
			M.retaliation_sigil.onEnemySkill(bf, enemy)
		end
	end,
	enemyCasting = function (unit)
		for _, field in ipairs(BOSS_BUSY_FIELDS) do
			if unit[field] then
				return true
			end
		end

		return (unit._wastelandBiteWindupT or 0) > 0
	end,
	hasPending = function (bf, unit)
		local sig = bf._retaliationSigil
		local entry = sig and sig.members[unit]

		return entry and entry.pending > 0 or false
	end,
	originalSkill = function (bf, unit)
		local sig = bf and bf._retaliationSigil
		local entry = sig and sig.members[unit]

		return entry and entry.cast and entry.cast.original
	end,
	barFill = function (bf, unit, fallback)
		local original = M.retaliation_sigil.originalSkill(bf, unit)

		if not original then
			return fallback
		end

		return original.ready and 1 or math.max(0, math.min(1, (original.cdT or 0) / math.max(0.001, original.cd or 4)))
	end,
	blocksBasic = function (bf, unit)
		local sig = bf._retaliationSigil
		local entry = sig and sig.members[unit]

		return entry and (entry.pending > 0 or entry.cast and entry.cast.started) and not isActiveState(unit.skill) and (not unit.skill or not unit.skill.ready) and not anyShotReady(unit)
	end,
	beforeSkill = function (bf, unit, dt)
		local sig = bf._retaliationSigil
		local entry = sig and sig.members[unit]

		if not sig or not entry or dt <= 0 then
			return unit.skill
		end

		local original = unit.skill

		if not entry.cast and entry.pending > 0 and retaliationReady(unit) and not unitBusy(unit) and not isControlled(unit) and not anyShotReady(unit) then
			local extra = {}

			for k, v in pairs(unit.skill) do
				extra[k] = v
			end

			extra.state = nil
			extra.active = false
			extra.ready = false
			extra.activeT = 0
			extra.castT = 0
			extra.preT = 0
			extra.summoned = nil
			extra._forceFireOnce = nil
			extra._initDelayApplied = true
			extra.cdT = extra.cd
			entry.cast = {
				original = original,
				extra = extra
			}
			entry.pending = entry.pending - 1
			unit.skill = extra
			unit.coolTicks = 0
		end

		if entry.cast and unit.skill == entry.cast.extra then
			local cast = entry.cast

			cast.original.cdT = math.min(cast.original.cd, (cast.original.cdT or 0) + dt)

			if cast.started and not cast.extra.ready then
				cast.extra.cdT = -1000000
			end
		end

		return unit.skill
	end,
	finishFrame = function (bf)
		if not bf._retaliationSigil or bf.mode ~= "battle" then
			return
		end

		local sig = bf._retaliationSigil

		for _, enemy in ipairs(bf.enemies or {}) do
			M.retaliation_sigil.observeEnemy(bf, enemy)
		end

		for unit, entry in pairs(sig.members) do
			if entry.cast then
				local cast = entry.cast

				if unit.skill == cast.extra then
					local skill = unit.skill

					cast.started = cast.started or (skill.cdT or 0) < skill.cd or isActiveState(skill) or skill.ready or anyShotReady(unit)

					if not isAliveHp(unit) or cast.started and not unitBusy(unit) and not skill.ready and not anyShotReady(unit) then
						unit.skill = cast.original
						entry.cast = nil
					end
				else
					entry.cast = nil
				end
			end

			if not isAliveHp(unit) then
				entry.pending = 0
			end
		end
	end
}

M.antidote_fruit = {
	clear = function (bf)
		for unit, entry in pairs(antidoteWeakSet) do
			if entry.bf == bf then
				antidoteWeakSet[unit] = nil
			end
		end
	end,
	bind = function (bf)
		for _, ally in ipairs(bf.allies or {}) do
			if isSpitecapAlly(ally) then
				if not antidoteWeakSet[ally] or antidoteWeakSet[ally].bf ~= bf then
					antidoteWeakSet[ally] = {
						bf = bf
					}
				end
			else
				antidoteWeakSet[ally] = nil
			end
		end
	end,
	beginBattle = function (bf)
		M.antidote_fruit.clear(bf)
		M.antidote_fruit.bind(bf)
	end,
	onDebuff = function (unit, bf)
		if not isSpitecapAlly(unit) then
			return false
		end

		local entry = antidoteWeakSet[unit]

		if not bf and (not entry or not entry.bf) or bf.mode ~= "battle" then
			return false
		end

		local purchase = nil

		for _, bought in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if bought.key == "AntidoteFruit" then
				purchase = bought

				break
			end
		end

		if not purchase then
			return false
		end

		if not entry or entry.bf ~= bf then
			antidoteWeakSet[unit] = {
				bf = bf
			}
			entry = antidoteWeakSet[unit]
		end

		if (bf._waveTimeAcc or 0) + 1e-09 < (entry.readyAt or 0) then
			return false
		end

		local cleansed = false

		for _, kind in ipairs(ANTIDOTE_KINDS) do
			local debuff = unit[kind]

			if type(debuff) == "table" and (tonumber(debuff.dur) or 0) > 0 then
				require("src.game.unit_abilities").cleansing_wave.cleanseOne(unit, kind)

				cleansed = true
			end
		end

		if require("src.game.enemy_skills").starlight_paladin.cleanseCombatStats(unit) then
			cleansed = true
		end

		if not cleansed then
			return false
		end

		entry.readyAt = (bf._waveTimeAcc or 0) + require("src.game.item").levelValue(purchase, "triggerCooldown", require("src.game.item").getById("59").triggerCooldown)
		unit.poisonHitFlash = nil

		require("src.ui.effects").healing_feedback.cleanse(unit)

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "AntidoteFruit", false)
		end

		return true
	end
}

M.spitecap = {
	clear = function (bf)
		for unit, entry in pairs(spitecapWeakSet) do
			if entry.bf == bf then
				spitecapWeakSet[unit] = nil
			end
		end
	end,
	bind = function (bf)
		for _, ally in ipairs(bf.allies or {}) do
			if not isSpitecapAllyB(ally) then
				spitecapWeakSet[ally] = nil
			elseif not spitecapWeakSet[ally] or spitecapWeakSet[ally].bf ~= bf then
				spitecapWeakSet[ally] = {
					bf = bf
				}
			end
		end
	end,
	beginBattle = function (bf)
		M.spitecap.clear(bf)
		M.spitecap.bind(bf)
	end,
	onDebuff = function (unit, bf, kind)
		if not isSpitecapAllyB(unit) or not require("src.game.unit_abilities").debuffs.isActive(unit, kind) then
			return false
		end

		local entry = spitecapWeakSet[unit]

		if not bf and (not entry or not entry.bf) or bf.mode ~= "battle" then
			return false
		end

		if not entry or entry.bf ~= bf then
			spitecapWeakSet[unit] = {
				bf = bf
			}
			entry = spitecapWeakSet[unit]
		end

		local purchase = spitecapPurchase(bf)

		if not purchase then
			entry.bonus = nil

			return false
		end

		if (bf._waveTimeAcc or 0) + 1e-09 < (entry.readyAt or 0) then
			return false
		end

		local itemDef = require("src.game.item").getById("56")

		entry.bonus = require("src.game.item").levelValue(purchase, "basicAttackBonus", itemDef.basicAttackBonus)
		entry.readyAt = (bf._waveTimeAcc or 0) + itemDef.triggerCooldown

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "Spitecap", false)
		end

		return true
	end,
	consume = function (bf, unit, dmg)
		local entry = spitecapWeakSet[unit]

		if not entry or entry.bf ~= bf or bf.mode ~= "battle" or not isSpitecapAllyB(unit) then
			return 0
		end

		local bonus = entry.bonus

		entry.bonus = nil

		if not bonus or not spitecapPurchase(bf) then
			return 0
		end

		return math.max(0, tonumber(dmg) or 0) * bonus
	end
}

M.pursuit_wedge = {
	isPassThrough = function (unit)
		return unit and (unit.passThrough == true or unit.kind == "Eye Bat" or unit.kind == "눈알박쥐" or unit.kind == "눈알박쥐 (Eye Bat)" or unit.skin == "Eye Bat") or false
	end,
	eligible = function (bf, enemy)
		if not bf or bf.mode ~= "battle" or not enemy or enemy.side ~= "enemy" or not enemy.alive or enemy.dying or (enemy.hp or 0) - math.max(0, enemy._storedDamage or 0) <= 0 or not M.pursuit_wedge.isPassThrough(enemy) then
			return false
		end

		if enemy.target and enemy.target.alive and not enemy.target.dying then
			return false
		end

		if enemy._tricksterCharm or enemy._kb or enemy._posLerp or (enemy.speed or 0) <= 0 or (enemy.stunT or 0) > 0 or (enemy.bindingT or 0) > 0 or (enemy.fearT or 0) > 0 or (enemy._ankleTrapT or 0) > 0 or (enemy._gateNetT or 0) > 0 then
			return false
		end

		return not M.decoy_dummy.target(bf, enemy)
	end,
	bonus = function (bf, unit)
		if not unit or not unit.alive or unit.dying or unit.side ~= "ally" or unit.target ~= unit._pursuitWedgeSelection or not M.pursuit_wedge.eligible(bf, unit._pursuitWedgeTarget) then
			return 0
		end

		for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "PursuitWedge" then
				return require("src.game.item").levelValue(purchase, "attackSpeedBonus", require("src.game.item").getById("55").attackSpeedBonus)
			end
		end

		return 0
	end,
	reset = function (unit)
		unit._pursuitWedgeSelection = nil
		unit._pursuitWedgeTarget = nil
	end,
	advance = function (bf, unit, target, amount)
		unit._pursuitWedgeSelection = unit.target
		unit._pursuitWedgeTarget = target

		local bonus = M.pursuit_wedge.bonus(bf, unit)

		if bonus > 0 and amount > 0 then
			unit.coolTicks = math.max(0, (unit.coolTicks or 0) - amount * bonus)
		end
	end,
	applyStatPreview = function (stats, unit, bf)
		local bonus = M.pursuit_wedge.bonus(bf, unit)

		if bonus > 0 then
			stats.aspd = (stats.aspd or 0) * (1 + bonus)
			stats.aspdBuffActive = true
			stats.pursuitWedgeActive = true
		end
	end
}

M.guardian_golem = {
	name = "수호 골렘",
	owned = function (bf)
		for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "GuardianGolem" then
				return true
			end
		end

		return false
	end,
	stats = function (units, useStats)
		local hps = {}
		local atks = {}

		for _, unit in ipairs(units or {}) do
			if (useStats or unit.alive and not unit.dying and unit.side == "ally") and not unit.isSummon and not unit.isClone and not unit.isUndyingSoul and not unit.isShadowMinion and not unit.isGuardianGolem then
				local stats = useStats and unit.stats or nil

				hps[#hps + 1] = stats and stats.hp or unit.maxhp or unit.hp or 0
				atks[#atks + 1] = stats and stats.atk or unit.dmg or 0
			end
		end

		if #hps == 0 then
			return 1, 1
		end

		table.sort(hps, function (a, b)
			return b < a
		end)
		table.sort(atks, function (a, b)
			return b < a
		end)

		local top = math.min(3, #hps)
		local sumHp = 0
		local sumAtk = 0

		for i = 1, top do
			sumHp = sumHp + hps[i]
			sumAtk = sumAtk + atks[i]
		end

		return math.max(1, math.floor(sumHp / top * 0.9 + 0.5)), math.max(1, math.floor(sumAtk / top * 0.4 + 0.5))
	end,
	preparation = function (bf, dt, placement)
		if not M.guardian_golem.owned(bf) then
			bf._guardianGolemPreview = nil

			M.separation.setPlacementSummon(bf, "GuardianGolem", nil)

			return
		end

		if bf.mode == "battle" then
			return
		end

		if not placement and not bf.area or not bf.getRosterClamp then
			return
		end

		local minX, maxX, minY, maxY = bf:getRosterClamp(placement)

		if not bf._guardianGolemPreview then
			bf._guardianGolemPreview = {
				isGuardianGolem = true,
				rank = 1,
				kind = "GuardianGolem",
				speed = 25,
				star = 1,
				isSummon = true,
				atkTicks = 72,
				_spawnTime = 0,
				facing = 1,
				side = "ally",
				skin = "GuardianGolem",
				atkPeriod = 1.2,
				distance = 50,
				alive = true,
				role = "warrior",
				sym = M.guardian_golem.name,
				name = M.guardian_golem.name,
				nameKo = M.guardian_golem.name,
				anim = {
					name = "idle",
					t = 0,
					frame = 1
				},
				_groundFraction = love and love.math and love.math.random() or math.random()
			}
		end

		local preview = bf._guardianGolemPreview

		M.separation.setPlacementSummon(bf, "GuardianGolem", preview)

		preview.x = math.max(minX, math.min(maxX, preview.x or maxX))
		preview.y = math.max(minY, math.min(maxY, preview.y or minY + (maxY - minY) * preview._groundFraction))

		local hp, atk = M.guardian_golem.stats(bf.rosterUnits, true)

		preview.dmg = atk or 1
		preview.maxhp = hp or 1
		preview.hp = hp or 1
		preview.stats = {
			hp = preview.maxhp,
			atk = preview.dmg,
			aspd = 1 / preview.atkPeriod,
			distance = preview.distance
		}
		dt = math.max(0, dt or 0)

		if preview.lift then
			local lift = preview.lift

			lift.t = (lift.t or 0) + dt

			if not preview._held then
				if lift.state ~= "dropping" then
					lift.state = "dropping"
					lift.t = 0
					lift.startOffset = lift.offset
				end

				local k = math.min(1, lift.t / 0.08)

				lift.offset = (lift.startOffset or 5) * (1 - k)

				if k >= 1 then
					preview.lift = nil
				end
			elseif lift.state ~= "rising" then
				lift.offset = 5 + 1.5 * math.sin(lift.t * math.pi * 4)
			else
				local k = math.min(1, lift.t / 0.2)

				lift.offset = 5 * (1 - (1 - k) ^ 2)

				if k >= 1 then
					lift.state = "held"
					lift.t = 0
				end
			end

			local frac = math.max(0, math.min(1, (lift.offset or 0) / 5))

			lift.shadowScaleMul = 1 - 0.1 * frac
			lift.shadowAlphaMul = 1 - 0.2 * frac
		end

		preview.anim.t = preview.anim.t + dt

		while preview.anim.t >= 0.15 do
			preview.anim.t = preview.anim.t - 0.15
			preview.anim.frame = preview.anim.frame % 4 + 1
		end

		preview._spawnTime = math.min(0.8, preview._spawnTime + dt)

		if preview._spawnTime < 0.8 then
			local vfx = preview.spawnVFX or {
				dur = {
					0.2,
					0.35,
					0.25
				},
				tint = {
					0.55,
					0.75,
					0.45
				}
			}

			if preview._spawnTime < 0.2 then
				vfx.t = preview._spawnTime
				vfx.phase = 1
			elseif preview._spawnTime < 0.55 then
				vfx.t = preview._spawnTime - 0.2
				vfx.phase = 2
			else
				vfx.t = preview._spawnTime - 0.55
				vfx.phase = 3
			end

			preview.spawnVFX = vfx
		else
			preview.spawnVFX = nil
		end

		return preview
	end,
	clear = function (bf)
		local allies = bf.allies or {}

		for i = #allies, 1, -1 do
			if bf.allies[i].isGuardianGolem then
				table.remove(bf.allies, i)
			end
		end

		bf._guardianGolem = nil
	end,
	beginBattle = function (bf)
		M.guardian_golem.clear(bf)

		if not M.guardian_golem.owned(bf) then
			return
		end

		local hp, atk = M.guardian_golem.stats(bf.allies, false)
		local minX, maxX, minY, maxY = bf:getRosterClamp(bf.area or {
			h = 520,
			y = 0,
			x = 0,
			w = 760
		})
		local y = minY + (love and love.math and love.math.random() or math.random()) * (maxY - minY)
		local x = maxX
		local preview = bf._guardianGolemPreview

		if preview then
			x = math.max(minX, math.min(maxX, preview.x))
			y = math.max(minY, math.min(maxY, preview.y))
			preview._held = false
			preview.lift = nil
		end

		local golem = {
			kind = "GuardianGolem",
			dying = false,
			atkTicks = 72,
			star = 1,
			isSummon = true,
			rank = 1,
			side = "ally",
			spawnRamp = 0.15,
			spawnGrace = 0.25,
			spawnT = 0,
			skin = "GuardianGolem",
			atkPeriod = 1.2,
			role = "warrior",
			isGuardianGolem = true,
			hpbarShowT = 0,
			facing = 1,
			speed = 25,
			distance = 50,
			alive = true,
			coolTicks = 0,
			sym = M.guardian_golem.name,
			name = M.guardian_golem.name,
			nameKo = M.guardian_golem.name,
			x = x,
			y = y,
			baseX = x,
			baseY = y,
			hp = hp,
			maxhp = hp,
			dmg = atk,
			anim = {
				name = "idle",
				_desynced = true,
				t = 0,
				frame = 1
			},
			imprints = {},
			spawnVFX = {
				phase = 1,
				t = 0,
				dur = {
					0.2,
					0.35,
					0.25
				},
				tint = {
					0.55,
					0.75,
					0.45
				}
			}
		}

		if preview then
			golem.spawnVFX = nil
			golem.anim.t = preview.anim.t
			golem.anim.frame = preview.anim.frame
		end

		bf._guardianGolem = golem
		bf.allies[#bf.allies + 1] = golem
	end,
	share = function (bf, unit, amount)
		local golem = bf and bf._guardianGolem

		if not bf or bf.mode ~= "battle" or not golem or not golem.alive or golem.dying or golem.hp <= 0 or not unit or unit.side ~= "ally" or unit == golem or not not unit.isDecoyDummy then
			return
		end

		if require("src.game.unit_abilities").dimensional_duel.separated(bf, unit, golem) then
			return
		end

		local frac = 0.3

		for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "GuardianGolem" then
				frac = require("src.game.item").levelValue(purchase, "healShare", purchase.healShare or 0.3)

				break
			end
		end

		local shared = math.min(golem.maxhp - golem.hp, math.max(0, amount or 0) * frac)

		if shared <= 0 then
			return
		end

		golem.hp = golem.hp + shared

		require("src.ui.effects").healing_feedback.apply(golem, shared)
		require("src.ui.effects").healing_feedback.healerPlus(bf, golem)
	end,
	heal = function (bf, unit, amount, source, ctx, meterUnit, itemId, srcKey)
		if not unit or unit.isGuardianGolem then
			return 0
		end

		if source and require("src.game.unit_abilities").dimensional_duel.separated(bf, source, unit) then
			return 0
		end

		local before = unit.hp or 0

		if unit.side == "enemy" then
			amount = require("src.game.combat").spiked_buckler.enemyHeal(unit, amount)
		end

		amount = math.max(0, amount or 0) * require("src.game.combat").faction.healMultiplier(bf, unit)

		if unit.side == "ally" then
			amount = amount * require("src.game.endless").healMultiplier(unit)
		end

		unit.hp = math.min(unit.maxhp or before, before + amount * require("src.game.combat").overtime.healMul(bf))

		local healed = math.max(0, unit.hp - before)

		if meterUnit or itemId then
			require("src.game.combat").battle_meter.healed(meterUnit or unit, healed, itemId, srcKey, unit)
		end

		M.guardian_golem.share(bf, unit, healed)

		if amount - healed > 0 then
			local _, overflow = require("src.game.combat").overflowing_chalice.onOverflow(bf, unit, amount - healed)

			if ctx then
				ctx.overflowUsed = (ctx.overflowUsed or 0) + (overflow or 0)
			end
		end

		return healed
	end,
	beginDeath = function (bf, unit)
		if not unit or not unit.isGuardianGolem then
			return false
		end

		if not unit.dying then
			unit.hp = 0
			unit.dying = true
			unit.deathT = 0
			unit.coolTicks = 999999
			unit.target = nil
			unit.pendingTarget = nil
			unit.shotPending = false
			unit._guardianHit = nil
			unit._forceAnim = nil
			unit._meleeLoop = false
			unit.reviving = nil
			unit._kb = nil
			unit.anim = {
				name = "death",
				_desynced = true,
				t = 0,
				frame = 1
			}
		end

		return true
	end,
	onAnimation = function (bf, unit, canHitFn, hitFn)
		if not unit._guardianHit then
			return
		end

		if unit.dying or not unit.alive or not unit.anim or unit.anim.name ~= "attack" then
			unit._guardianHit = nil

			return
		end

		if unit.anim.frame >= 3 then
			local hit = unit._guardianHit

			unit._guardianHit = nil

			if canHitFn(hit.target, unit, bf) then
				hitFn(hit.target, hit.dmg, unit, nil, {
					basicAttack = true
				})
			end
		end
	end
}

M.hunting_mask = {
	beginBattle = function (bf)
		bf._huntingMask = nil

		local purchase = nil

		for _, bought in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if bought.key == "HuntingMask" then
				purchase = bought

				break
			end
		end

		if not purchase then
			return
		end

		local owner = nil

		for _, ally in ipairs(bf.allies or {}) do
			if ally.alive and not ally.dying and ally.side == "ally" and not ally.isSummon and not ally.isClone and not ally.isUndyingSoul and not ally.isShadowMinion and not ally.isFireSpirit and not ally.isTower and not ally.isDecoyDummy and (not owner or (ally.dmg or 0) > (owner.dmg or 0)) then
				owner = ally
			end
		end

		if owner then
			bf._huntingMask = {
				owner = owner,
				bonus = require("src.game.item").levelValue(purchase, "damageBonus", require("src.game.item").getById("53").damageBonus)
			}

			if _G.__slotTriggerItemPanelEffect then
				__slotTriggerItemPanelEffect(bf, "HuntingMask", false)
			end
		end
	end,
	select = function (bf, owner, candidates, predFn, distFn, filterFn)
		local mask = bf._huntingMask

		if not mask or mask.owner ~= owner then
			return
		end

		local best, bestDist = nil, nil

		if owner.alive and not owner.dying then
			local range = math.max(0, owner.distance or 50)

			for _, enemy in ipairs(candidates or {}) do
				if predFn(enemy, owner, bf) then
					local dist = distFn(owner, enemy)

					if (not filterFn or filterFn(enemy, dist)) and dist <= range * range and (not best or (enemy.maxhp or 0) > (best.maxhp or 0) or (enemy.maxhp or 0) == (best.maxhp or 0) and dist < bestDist) then
						bestDist = dist
						best = enemy
					end
				end
			end
		end

		mask.target = best

		return best, bestDist and math.sqrt(bestDist) or math.huge
	end,
	damage = function (bf, target, dmg, source, flags)
		local mask = bf._huntingMask

		if bf.mode ~= "battle" or not mask or source ~= mask.owner or target ~= mask.target or flags and (flags.itemDamage or flags.fromItem) or source and source.isItemEffect then
			return dmg
		end

		return dmg * (1 + (mask.bonus or require("src.game.item").getById("53").damageBonus))
	end
}

M.decoy_dummy = {
	clear = function (bf)
		if bf._decoyDummy then
			local dummy = bf._decoyDummy

			dummy.hp = 0

			M.decoy_dummy.destroy(bf, dummy)
		end

		local allies = bf.allies or {}

		for i = #allies, 1, -1 do
			if bf.allies[i].isDecoyDummy then
				table.remove(bf.allies, i)
			end
		end

		bf._decoyDummy = nil
	end,
	beginBattle = function (bf)
		M.decoy_dummy.clear(bf)

		local purchase = nil

		for _, bought in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if bought.key == "DecoyDummy" then
				purchase = bought

				break
			end
		end

		if not purchase then
			return
		end

		local maxHp = 0

		for _, ally in ipairs(bf.allies or {}) do
			if ally.alive and not ally.dying and not ally.isSummon and not ally.isClone and not ally.isUndyingSoul then
				maxHp = math.max(maxHp, ally.maxhp or ally.hp or 0)
			end
		end

		if maxHp <= 0 then
			return
		end

		local hp = math.max(1, math.floor(maxHp * require("src.game.item").levelValue(purchase, "hpRatio", require("src.game.item").getById("51").hpRatio) + 0.5))
		local size = bf.ui and bf.ui.battle and bf.ui.battle.allySize32 or 64
		local area = bf.area or {
			h = 520,
			y = 0,
			x = 0,
			w = 760
		}
		local x = area.x + math.floor(area.w * 0.46 + 0.5)
		local top = area.y + size * 0.5
		local bottom = area.y + area.h - size * 0.5

		if bf.getRosterClamp then
			local _, c2, c3, c4 = bf:getRosterClamp(area)

			x = c2 or x
			bottom = c4 or bottom
			top = c3 or top
		end

		x = math.min(x + size * 1.375, area.x + area.w - size * 0.5)

		local y = top + (love and love.math and love.math.random() or math.random()) * math.max(0, bottom - top)
		local dummy = setmetatable({
			kind = "DecoyDummy",
			rank = 1,
			isSummon = true,
			side = "ally",
			star = 1,
			_suppressAttack = true,
			facing = 1,
			dmg = 0,
			_decoySpawnT = 0,
			atkTicks = 999999,
			sym = "DECOY",
			hpbarShowT = 999999,
			coolTicks = 999999,
			isDecoyDummy = true,
			skin = "DecoyDummy",
			speed = 0,
			distance = 0,
			_decoyHP = hp,
			_decoyMaxHP = hp,
			x = x,
			y = y,
			_decoyX = x,
			_decoyY = y,
			anim = {
				name = "idle",
				t = 0,
				frame = 1
			},
			spawnVFX = {
				phase = 1,
				t = 0,
				dur = {
					0.2,
					0.35,
					0.25
				},
				tint = {
					0.75,
					0.55,
					0.32
				}
			}
		}, decoyMetatable)

		bf._decoyDummy = dummy
		bf.allies[#bf.allies + 1] = dummy

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "DecoyDummy", false)
		end
	end,
	canTarget = function (enemy)
		return not enemy or enemy.side ~= "enemy" or not enemy._decoyEntryBlocked
	end,
	target = function (bf, enemy)
		local dummy = bf._decoyDummy

		if not bf or not dummy or not dummy.alive or dummy.dying or not enemy or enemy.side ~= "enemy" or enemy._tricksterCharm then
			return
		end

		if not M.decoy_dummy.canTarget(enemy) then
			return
		end

		if _G.__slotStage6RiftTargetAllowed and not __slotStage6RiftTargetAllowed(bf, enemy, dummy) then
			return
		end

		return dummy
	end,
	destroy = function (bf, dummy)
		if not dummy or not dummy.isDecoyDummy then
			return false
		end

		if not dummy._decoyDestroyed then
			dummy._decoyDestroyed = true
			dummy._decoyVanishT = 0
			dummy.spawnVFX = {
				phase = 3,
				t = 0.25,
				dur = {
					0.2,
					0.35,
					0.25
				},
				tint = {
					0.75,
					0.55,
					0.32
				}
			}
		end

		dummy.hp = 0
		dummy.dying = false

		for _, enemy in ipairs(bf.enemies or {}) do
			if enemy.target == dummy then
				enemy.target = nil
			end

			if enemy.pendingTarget == dummy then
				enemy.pendingTarget = nil
				enemy.shotPending = false
			end
		end

		return true
	end,
	damage = function (bf, dummy, dmg, onHit, attacker)
		if not dummy or not dummy.isDecoyDummy then
			return false
		end

		if not dummy.alive then
			return true
		end

		local applied = math.min(dummy.hp, math.max(0, tonumber(dmg) or 0))

		dummy.hp = dummy.hp - applied

		if applied > 0 then
			bf.allyDetectUnlocked = true

			if attacker and attacker.side == "enemy" and attacker.alive and not attacker.dying and not attacker._wastelandPiperCharm and not attacker._tricksterCharm then
				require("src.game.combat").shared_aggro.attacked(bf, attacker)
			end

			local uiBattle = bf.ui and bf.ui.battle or {}
			local shake = uiBattle.hitShake or {}

			dummy.hitFlash = {
				t = 0,
				dur = uiBattle.hitFlashDur or 0.16
			}
			dummy.hitShake = {
				t = 0,
				dur = shake.dur or 0.18,
				amp = shake.ampPx or 4
			}

			if onHit then
				onHit()
			end

			dummy.damagePopups = dummy.damagePopups or {}
			dummy.damagePopups[#dummy.damagePopups + 1] = {
				stackIdx = 0,
				dur = 0.7,
				t = 0,
				amt = applied
			}

			if #dummy.damagePopups > 2 then
				table.remove(dummy.damagePopups, 1)
			end
		end

		if dummy.hp <= 0 then
			M.decoy_dummy.destroy(bf, dummy)
		end

		return true
	end
}

M.decoy_dummy.update = function (bf, dt)
	if not bf._decoyDummy then
		return
	end

	if bf.mode ~= "battle" then
		M.decoy_dummy.clear(bf)

		return
	end

	dt = math.max(0, dt or 0)

	local dummy = bf._decoyDummy

	for _, field in ipairs({
		"hitFlash",
		"hitShake"
	}) do
		local fx = dummy[field]

		if fx then
			fx.t = fx.t + dt

			if fx.dur <= fx.t then
				dummy[field] = nil
			end
		end
	end

	if not dummy.alive then
		M.decoy_dummy.destroy(bf, dummy)
	end

	if dummy._decoyVanishT then
		dummy._decoyVanishT = dummy._decoyVanishT + dt

		if 0.8 - dummy._decoyVanishT <= 0 then
			dummy._decoyVanishT = nil
			dummy.spawnVFX = nil

			return
		end
	elseif dummy._decoyDestroyed then
		return
	else
		dummy._decoySpawnT = math.min(0.8, (dummy._decoySpawnT or 0) + dt)

		local spawnT = dummy._decoySpawnT

		if spawnT < 0.8 then
			local vfx = dummy.spawnVFX or {
				dur = {
					0.2,
					0.35,
					0.25
				},
				tint = {
					0.75,
					0.55,
					0.32
				}
			}

			if spawnT < 0.2 then
				vfx.t = spawnT
				vfx.phase = 1
			elseif spawnT < 0.55 then
				vfx.t = spawnT - 0.2
				vfx.phase = 2
			else
				vfx.t = spawnT - 0.55
				vfx.phase = 3
			end

			dummy.spawnVFX = vfx
		elseif dummy.alive then
			dummy.spawnVFX = nil
		end
	end

	dummy.y = dummy._decoyY
	dummy.x = dummy._decoyX
	dummy._kb = nil
	dummy.shotPending = false
	dummy.pendingTarget = nil
	dummy.target = nil
	dummy._suppressAttack = true
	dummy.anim.name = "idle"
	dummy.anim.t = (dummy.anim.t or 0) + math.max(0, dt or 0)

	while dummy.anim.t >= 0.15 do
		dummy.anim.t = dummy.anim.t - 0.15
		dummy.anim.frame = dummy.anim.frame % 4 + 1
	end
end

M.cursed_mushroom = {
	clear = function (bf)
		bf._cursedMushroomClock = 0
		bf._cursedMushroomActive = {}
	end,
	ratio = function (bf)
		for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "CursedMushroom" or tostring(purchase.id or "") == "08" then
				return require("src.game.item").levelValue(purchase, "transferRatio", require("src.game.item").getById("08").transferRatio or {
					0.6,
					0.8,
					1
				}), purchase.transferRadius or 70
			end
		end
	end,
	onDeath = function (bf, dead)
		if not bf or not dead or dead.side ~= "enemy" then
			return
		end

		local ratio, radius = M.cursed_mushroom.ratio(bf)

		if not ratio then
			return
		end

		local clock = bf._cursedMushroomClock or 0
		local target, bestDist = nil, nil

		for _, enemy in ipairs(bf.enemies or {}) do
			if enemy ~= dead and enemy.alive and not enemy.dying and (enemy.hp or 0) > 0 and not enemy.isHusk then
				local dx = (enemy.x or 0) - (dead.x or 0)
				local dy = (enemy.y or 0) - (dead.y or 0)
				local dist = dx * dx + dy * dy

				if dist <= radius * radius and (not bestDist or dist < bestDist) then
					bestDist = dist
					target = enemy
				end
			end
		end

		bf._cursedMushroomActive = bf._cursedMushroomActive or {}

		local active = bf._cursedMushroomActive
		local schedules = {}

		bf._cursedMushroomDeadMaxHP = dead.maxhp
		bf._cursedMushroomDeadBoss = dead.isBoss and dead or nil

		for _, entry in ipairs({
			{
				dead.poison,
				"poison"
			},
			{
				dead._bleed,
				"bleed"
			},
			{
				dead._rustyBleed,
				"bleed"
			},
			{
				dead._flameEruptionBurn,
				"burn"
			},
			{
				dead.firebreatherBurn,
				"burn"
			}
		}) do
			local schedule = cursedDotSchedule(bf, entry[1], entry[2])

			if schedule then
				schedules[#schedules + 1] = schedule
			end
		end

		bf._cursedMushroomDeadBoss = nil
		bf._cursedMushroomDeadMaxHP = nil

		for _, schedule in ipairs(dead._cursedMushroomDots or {}) do
			if active[schedule.origin] == dead then
				active[schedule.origin] = nil
				schedules[#schedules + 1] = schedule
			end
		end

		dead._cursedMushroomDots = nil

		if not target then
			return
		end

		local transferred = false

		for _, schedule in ipairs(schedules) do
			if not active[schedule.origin] then
				local passed = cursedDotRescale(schedule, schedule.passedOn and math.min(ratio, 1) or ratio, clock)

				if passed then
					passed.passedOn = true
					target._cursedMushroomDots = target._cursedMushroomDots or {}
					target._cursedMushroomDots[#target._cursedMushroomDots + 1] = passed
					active[passed.origin] = target
					transferred = true
				end
			end
		end

		if transferred and _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "CursedMushroom", false)
		end
	end,
	update = function (bf, dt, hitFn)
		bf._cursedMushroomClock = (bf._cursedMushroomClock or 0) + math.max(0, tonumber(dt) or 0)

		local clock = bf._cursedMushroomClock
		local active = bf._cursedMushroomActive or {}

		for _, enemy in ipairs(bf.enemies or {}) do
			if enemy._cursedMushroomDots then
				local dots = enemy._cursedMushroomDots

				for i = #dots, 1, -1 do
					local schedule = dots[i]

					while enemy.alive and not enemy.dying and active[schedule.origin] == enemy and schedule.next <= #schedule.ticks and schedule.ticks[schedule.next].at <= clock + 1e-07 do
						local tick = schedule.ticks[schedule.next]

						schedule.next = schedule.next + 1

						if tick.damage > 0 then
							hitFn(enemy, tick.damage, nil, nil, {
								battleSkillDamage = true,
								dot = true,
								[schedule.kind] = true
							})

							if schedule.kind == "poison" then
								enemy.poisonHitFlash = {
									t = 0,
									dur = 0.32
								}
							elseif schedule.kind == "bleed" then
								enemy.bleedHitFlash = {
									t = 0,
									dur = 0.32
								}
							end
						end
					end

					if active[schedule.origin] == enemy and (schedule.next > #schedule.ticks or clock >= schedule.expiresAt - 1e-07) then
						active[schedule.origin] = nil

						table.remove(dots, i)
					end
				end

				if #dots == 0 then
					enemy._cursedMushroomDots = nil
				end
			end
		end
	end
}

M.branching_bloom = {
	ratio = function (bf, unit, skillId)
		if not bf or bf.mode ~= "battle" or not unit or unit.side ~= "ally" or unit.isSummon or unit.isClone or unit.isShadowMinion or unit.isFireSpirit or unit.isFlameSpirit or unit.isHusk or unit.isUndyingSoul or unit._itemOwner then
			return 0
		end

		local def = skillId and require("src.data.skill").definitions[skillId] or unit.primarySkillDef or unit.skill and require("src.data.skill").definitions[unit.skill._skillDataId]

		if not def then
			return 0
		end

		local category = def.category or ""
		local runtime = def.runtime or {} -- [?]
		local effects = def.effects or {}

		if (tonumber(def.maxTargets or runtime.maxTargets) or 0) < 2 or not (def.target or ""):find("enemy", 1, true) or not category:find("attack", 1, true) and not category:find("aoe", 1, true) or category:find("summon", 1, true) or category:find("heal", 1, true) or effects.shieldMaxHpRatio or effects.shieldDuration or runtime.shieldMaxHpRatio then
			return 0
		end

		for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "BranchingBloom" then
				return require("src.game.item").levelValue(purchase, "extraTargetDamageRatio", require("src.game.item").getById("52").extraTargetDamageRatio)
			end
		end

		return 0
	end,
	limit = function (bf, unit, count, skillId)
		return count + (M.branching_bloom.ratio(bf, unit, skillId) > 0 and 1 or 0)
	end,
	extra = function (bf, unit, count, baseCount, target, dmg, hitFn, skillId)
		if count <= (baseCount or 1) then
			return false
		end

		local ratio = M.branching_bloom.ratio(bf, unit, skillId)

		if ratio > 0 and count == baseCount + 1 and target and target.alive and not target.dying then
			hitFn(target, math.max(0, (tonumber(dmg) or 0) * ratio), {
				side = "ally",
				alive = unit.alive,
				x = unit.x,
				y = unit.y,
				dmg = unit.dmg,
				_itemOwner = unit,
				stage6Lane = unit.stage6Lane
			}, nil, {
				basicAttack = false,
				itemDamage = true,
				branchingBloom = true,
				itemKey = "BranchingBloom",
				battleSkillDamage = true
			})

			if _G.__slotTriggerItemPanelEffect then
				__slotTriggerItemPanelEffect(bf, "BranchingBloom", false)
			end
		end

		return true
	end,
	prepareProjectile = function (bf, proj)
		if proj._bloomPrepared then
			return
		end

		proj._bloomPrepared = true

		if not proj.battleSkillDamage or proj.basicAttack or M.branching_bloom.ratio(bf, proj.owner) <= 0 then
			return
		end

		if proj.pierce then
			proj._bloomBase = (proj.pierce.additionalHits or 0) + 1
			proj.pierce.additionalHits = (proj.pierce.additionalHits or 0) + 1
		elseif proj.asset == "PiercingThrustProjectile" then
			proj._bloomBase = 2
			proj.pierce = {
				additionalHits = 1
			}
		elseif proj.asset == "ElfKnightSword" or proj.asset == "BladeWave" or proj.asset == "StormBlade" then
			proj._bloomBase = proj.maxTargets or 2
			proj.maxTargets = proj._bloomBase + 1
		end

		if proj._bloomBase then
			proj.hitTargets = proj.hitTargets or {}
		end
	end
}

M.branching_bloom.projectileExtra = function (bf, proj, target, dmg, hitFn)
	proj._branchingBloomHit = false

	if proj._bloomVolleyBonus then
		proj._branchingBloomHit = true

		if not proj._bloomVolleySpent and target == proj.targetOnly then
			proj._bloomVolleySpent = true

			M.branching_bloom.extra(bf, proj.owner, 2, 1, target, dmg, hitFn)
		end

		return true
	end

	if not proj._bloomBase then
		return false
	end

	local count = 1

	for other in pairs(proj.hitTargets or {}) do
		if other ~= target then
			count = count + 1
		end
	end

	proj._branchingBloomHit = M.branching_bloom.extra(bf, proj.owner, count, proj._bloomBase, target, dmg, hitFn)

	return proj._branchingBloomHit
end

M.branching_bloom.volley = function (bf, owner, firstIdx, lastIdx, predFn)
	if M.branching_bloom.ratio(bf, owner) <= 0 then
		return
	end

	local template = bf.projectiles[firstIdx]

	if not template then
		return
	end

	local candidates = {}
	local facing = owner._attackFacing or owner.facing or 1

	for index, enemy in ipairs(bf.enemies or {}) do
		if enemy.alive and not enemy.dying and (not predFn or predFn(enemy, owner, bf)) then
			local dx = (enemy.x or 0) - (owner.x or 0)
			local dy = (enemy.y or 0) - (owner.y or 0)
			local dist = dx * dx + dy * dy

			if dist <= 22500 and dx * facing >= 0 and (dist < 0.001 or math.cos(math.pi * 0.3) <= dx * facing / math.sqrt(dist)) then
				candidates[#candidates + 1] = {
					enemy = enemy,
					d2 = dist,
					index = index
				}
			end
		end
	end

	table.sort(candidates, function (a, b)
		if a.d2 == b.d2 then
			return a.index < b.index
		end

		return a.d2 < b.d2
	end)

	local entry = candidates[lastIdx - firstIdx + 2]
	local target = entry and entry.enemy -- [?]
	local speed = math.sqrt((template.vx or 0) ^ 2 + (template.vy or 0) ^ 2)
	local rot = template.rot or 0

	for i = firstIdx, lastIdx do
		local proj = bf.projectiles[i]

		proj._bloomReservedTarget = target

		if math.sin(proj.rot or 0) < math.sin(rot) then
			rot = proj.rot or 0
		end
	end

	rot = rot - facing * math.pi / 12

	local bonus = {
		_bloomPrepared = true,
		alive = true,
		frame = 1,
		animT = 0,
		maxTargets = 1,
		side = "ally",
		_bloomVolleyBonus = true,
		battleSkillDamage = true,
		basicAttack = false,
		kind = template.kind,
		asset = template.asset,
		x = template.x,
		y = template.y,
		vx = math.cos(rot) * speed,
		vy = math.sin(rot) * speed,
		rot = rot,
		scale = template.scale,
		owner = owner,
		dmg = template.dmg,
		hitTargets = {},
		life = template.life or 2,
		targetOnly = target,
		visualOnly = not target
	}

	if target then
		bonus._bloomFlight = {
			t = 0,
			x = template.x,
			y = template.y,
			dur = math.max(0.12, math.sqrt(((target.colX and target.colX + (target.colW or 0) * 0.5 or target.x) - template.x) ^ 2 + ((target.colY and target.colY + (target.colH or 0) * 0.5 or target.y) - template.y) ^ 2) / math.max(1, speed)),
			face = facing
		}
	end

	bf.projectiles[#bf.projectiles + 1] = bonus

	return bonus
end

M.branching_bloom.updateVolleyProjectile = function (bf, proj, dt, predFn)
	if not proj._bloomFlight or not proj.alive or dt <= 0 then
		return
	end

	local flight = proj._bloomFlight
	local target = proj.targetOnly

	if not target or not target.alive or target.dying or not predFn(target, proj.owner, bf) then
		proj._bloomFlight = nil
		proj.visualOnly = true

		return
	end

	flight.t = math.min(flight.dur, flight.t + dt)

	local k = flight.t / flight.dur

	proj.vy = (flight.y + ((target.colY and target.colY + (target.colH or 0) * 0.5 or target.y) - flight.y) * k - math.sin(math.pi * k) * 16 - proj.y) / dt
	proj.vx = (flight.x + ((target.colX and target.colX + (target.colW or 0) * 0.5 or target.x) - flight.x) * k - proj.x) / dt

	if math.abs(proj.vx) + math.abs(proj.vy) > 0.001 then
		proj.rot = math.atan2(proj.vy, proj.vx)
	end
end

M.branching_bloom.nearby = function (bf, unit, hitSet, dmg, predFn, hitFn, radius)
	if M.branching_bloom.ratio(bf, unit) <= 0 then
		return
	end

	local best, bestDist = nil, math.huge

	for _, enemy in ipairs(bf.enemies or {}) do
		if not hitSet[enemy] and predFn(enemy, unit, bf) then
			local dx = (enemy.x or 0) - (unit.x or 0)
			local dy = (enemy.y or 0) - (unit.y or 0)
			local dist = dx * dx + dy * dy

			if dist <= radius * radius and dist < bestDist then
				bestDist = dist
				best = enemy
			end
		end
	end

	if best then
		M.branching_bloom.extra(bf, unit, 2, 1, best, dmg, hitFn)
	end
end

M.escape_cloak = {
	clear = function (bf)
		bf._escapeCloak = nil

		for _, ally in ipairs(bf.allies or {}) do
			ally._escapeCloakLastHP = nil
			ally._escapeCloakUsed = nil
			ally._escapeCloakRetreat = nil
			ally._escapeCloakFx = nil
			ally._escapeCloakShield = nil
		end
	end,
	beginBattle = function (bf)
		M.escape_cloak.clear(bf)

		for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "EscapeCloak" then
				local def = require("src.game.item").getById("50")

				bf._escapeCloak = {
					ratio = require("src.game.item").levelValue(purchase, "shieldMaxHpRatio", def.shieldMaxHpRatio),
					threshold = def.hpThreshold,
					distance = def.retreatDistance,
					duration = def.retreatDuration
				}

				break
			end
		end

		for _, ally in ipairs(bf.allies or {}) do
			ally._escapeCloakLastHP = ally.hp
		end
	end,
	hasShield = function (unit)
		return unit and unit._escapeCloakShield ~= nil and unit._escapeCloakShield.hp > 0
	end,
	tryTrigger = function (bf, unit, prevHp, flags)
		if not unit or unit.isDecoyDummy then
			return false
		end

		local hp = tonumber(unit.hp) or 0
		local maxhp = tonumber(unit.maxhp) or 0

		unit._escapeCloakLastHP = hp

		local cfg = bf and bf._escapeCloak

		if not bf or not cfg or bf.mode ~= "battle" or bf.gameOver or unit.side ~= "ally" or not unit.alive or unit.dying or unit._escapeCloakUsed or unit._oathHelmStone or unit.isTower or hp <= 0 or maxhp <= 0 or hp > maxhp * cfg.threshold or (tonumber(prevHp) or hp) <= hp or flags and (flags.hpCost or flags.hpLoss or flags.selfDamage) then
			return false
		end

		unit._escapeCloakUsed = true

		local shieldHp = maxhp * cfg.ratio

		unit._escapeCloakShield = {
			t = 1,
			hp = shieldHp,
			max = shieldHp
		}

		require("src.game.combat").shield_break.register(bf, unit._escapeCloakShield, "EscapeCloak")

		unit._escapeCloakFx = require("src.ui.effects").holy_barrier.newSturdyShieldFX()
		unit.hpbarShowT = math.max(unit.hpbarShowT or 0, 2)

		if not unit._dimensionalPocket then
			unit._escapeCloakRetreat = {
				t = 0,
				distance = cfg.distance,
				duration = cfg.duration,
				facing = unit.facing or 1
			}
		end

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "EscapeCloak", false)
		end

		return true
	end,
	absorb = function (unit, dmg, flags, bf, extra)
		local amount = math.max(0, tonumber(dmg) or 0)

		if not M.escape_cloak.hasShield(unit) or flags and (flags.hpCost or flags.hpLoss or flags.selfDamage) then
			return amount
		end

		local shield = unit._escapeCloakShield
		local absorbed = math.min(amount, shield.hp)

		shield.hp = shield.hp - absorbed

		if absorbed > 0 then
			require("src.game.combat").battle_meter.shieldFrom(unit, absorbed, "item:EscapeCloak")

			unit._factionShieldHitT = 0.35

			require("src.ui.effects").holy_barrier.hit(unit, false, "_escapeCloakFx")
		end

		if shield.hp <= 0 then
			unit._escapeCloakShield = nil

			require("src.game.combat").shield_break.depleted(bf, unit, shield, "EscapeCloak", absorbed, extra, flags)
		end

		return amount - absorbed
	end,
	observe = function (bf, unit)
		return M.escape_cloak.tryTrigger(bf, unit, unit._escapeCloakLastHP)
	end,
	update = function (bf)
		for _, ally in ipairs(bf.allies or {}) do
			if bf.mode ~= "battle" or not ally.alive or ally.dying then
				ally._escapeCloakRetreat = nil
				ally._escapeCloakFx = nil
				ally._escapeCloakShield = nil
			end
		end
	end,
	retreat = function (bf, unit, dt, minX)
		if not unit._escapeCloakRetreat or bf._judgementIntroLockActive or (dt or 0) <= 0 then
			return
		end

		if unit._spaceWizardExchangeMotion or unit._marshDriveAir or unit._cosmicPressure or unit._caveBasiliskPetrified or unit._oathHelmStone or unit._hellEnforcerExecutionLock or unit._collisionDrive or unit._collisionDrivePassenger or unit._collisionWindup or unit._starJudgeScaleAirborne or unit._venomMawSwallowed then
			return
		end

		local state = unit._escapeCloakRetreat

		if not state.fromX then
			state.y = unit.y or 0
			state.fromX = unit.x or 0
			state.toX = math.min(state.fromX, math.max(tonumber(minX) or state.fromX, state.fromX - state.distance))

			require("src.game.bossSkill").cancelStoneActions(unit)

			unit._forceAnimT = nil
			unit._forceAnim = nil

			if unit.anim then
				unit.anim.t = 0
				unit.anim.frame = 1
				unit.anim.name = "walk"
			end
		end

		unit._posLerp = nil
		unit._kb = nil
		unit.shotPending = false
		unit.pendingTarget = nil
		unit.target = nil
		unit._suppressAttack = true
		state.t = math.min(state.duration, state.t + math.max(0, dt or 0))

		local k = state.t / state.duration

		unit.x = state.fromX + (state.toX - state.fromX) * k * k * (3 - 2 * k)
		unit.facing = state.facing
		unit.y = state.y

		if state.duration <= state.t then
			unit._escapeCloakRetreat = nil
			unit._suppressAttack = nil
		end
	end
}

local function camelDrawSize(bf)
	return math.max(32, math.floor((tonumber(bf and bf.ui and bf.ui.battle and bf.ui.battle.allySize32) or 64) / 32) * 32)
end

M.dust_cloak = {
	baseRange = function (unit)
		if not unit then
			return 0
		end

		local range = tonumber(unit.distance or unit.stats and unit.stats.distance) or 0

		if M.wooden_watchtower.mounted(unit) then
			range = range - (tonumber(unit._watchtower and unit._watchtower.range) or 100)
		end

		return range / math.max(0.01, tonumber(unit._randomOptionRangeMul) or 1)
	end,
	beginBattle = function (bf)
		for _, ally in ipairs(bf.allies or {}) do
			ally._dustCloakAction = nil
			ally._dustCloakLeft = nil
		end

		local purchase = dustCloakPurchase(bf)

		if not purchase then
			return
		end

		local itemMod = require("src.game.item")
		local def = itemMod.getById("07") or purchase
		local blocks = math.floor(tonumber(itemMod.levelValue(purchase, "blocks", def.blocks or {
			1,
			2,
			3
		})) or 0)
		local threshold = tonumber(def.rangeThreshold) or 100

		if blocks <= 0 then
			return
		end

		for _, ally in ipairs(bf.allies or {}) do
			if isDustCloakCandidate(ally) and ally.alive and not ally.dying and threshold <= M.dust_cloak.baseRange(ally) then
				ally._dustCloakLeft = blocks
			end
		end
	end,
	blocks = function (bf, unit, dmg, attacker, flags)
		if not unit or not unit._dustCloakLeft or not bf or bf.mode ~= "battle" or not flags or (tonumber(dmg) or 0) <= 0 then
			return false
		end

		local proj = flags.projectile

		if type(proj) ~= "table" or proj.side ~= "enemy" or flags.basicAttack ~= true then
			return false
		end

		if not attacker or attacker.side ~= "enemy" or attacker._tricksterCharm then
			return false
		end

		if flags.area_damage or flags.skillDamage or flags.battleSkillDamage or flags.skillBig or flags.forceSkillBig or flags.reflected or flags.reflection or flags.dot or flags.burn or flags.poison or flags.bleed or flags.damageOverTime or flags.indirect or flags.directDamage == false then
			return false
		end

		local left = unit._dustCloakLeft
		local action = proj.basicAction or proj

		if unit._dustCloakAction ~= action then
			if left <= 0 then
				return false
			end

			unit._dustCloakAction = action
			unit._dustCloakLeft = left - 1

			if _G.__slotTriggerItemPanelEffect then
				__slotTriggerItemPanelEffect(bf, "DustCloak", false)
			end
		end

		proj._dustCloakBlocked = unit
		unit.blockT = math.max(unit.blockT or 0, 0.4)
		unit.hpbarShowT = math.max(unit.hpbarShowT or 0, 0.6)
		unit.hitFlash = {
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
}

M.healing_spring = {
	RADIUS = 30,
	MARGIN = 4,
	LAYOUT = 2,
	FRONT = {
		0.44,
		0.56
	},
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "HealingSpring" or tostring(purchase.id) == "11" then
				return purchase
			end
		end
	end,
	radii = function (bf)
		return M.healing_spring.RADIUS, M.healing_spring.RADIUS * math.max(0.1, math.min(1, tonumber(bf and bf.ui and bf.ui.battle and bf.ui.battle.rangeEllipseYScale) or 0.5))
	end,
	blocked = function (bf, x, y)
		local rx, ry = M.healing_spring.radii(bf)

		return M.healing_spring.groundBlocked(bf, x, y, rx, ry, M.healing_spring.MARGIN) or M.healing_spring.overlaps(bf, x, y, M.healing_spring.RADIUS, require("src.game.combat").magic_circle.peek(bf), M.healing_spring.MARGIN)
	end,
	overlaps = function (bf, x, y, r, circle, margin)
		if not circle then
			return false
		end

		local dx = x - circle.x
		local dy = (y - circle.y) / math.max(0.1, math.min(1, tonumber(bf and bf.ui and bf.ui.battle and bf.ui.battle.rangeEllipseYScale) or 0.5))
		local reach = r + circle.r + (margin or 0)

		return dx * dx + dy * dy < reach * reach
	end,
	peek = function (bf)
		local item = M.healing_spring.owned(bf)
		local area = bf and bf.area
		local springX = item and tonumber(item.springX)
		local springY = item and tonumber(item.springY)

		if not item or not springX or not springY or not area then
			return nil
		end

		return {
			x = area.x + springX,
			y = area.y + springY,
			r = M.healing_spring.RADIUS
		}
	end,
	groundBlocked = function (bf, x, y, rx, ry, margin)
		if not (bf and bf.area) then
			return true
		end

		margin = margin or 0

		local area = bf.area

		if x - rx < area.x + 2 or x + rx > area.x + area.w - 2 then
			return true
		end

		local rect = M.stage6_rift.blockedRect(bf, area)

		if rect and rect.y < y + ry + margin and y - ry - margin < rect.y + rect.h then
			return true
		end

		local layout = stage4PuddleLayout(bf)

		if layout then
			local cellW = area.w / 190
			local cellH = area.h / 130
			local reachX = rx + margin
			local reachY = ry + margin

			for _, column in ipairs(layout) do
				for _, row in ipairs(column.rows or {}) do
					local rowTop = area.y + row.y * cellH
					local dyNorm = (math.max(rowTop, math.min(rowTop + cellH, y)) - y) / reachY

					if dyNorm * dyNorm < 1 then
						local span = reachX * math.sqrt(1 - dyNorm * dyNorm)
						local left = area.x + (column.cx + (row.shift or 0) - row.half) * cellW

						if area.x + (column.cx + (row.shift or 0) + row.half + 1) * cellW > x - span and left < x + span then
							return true
						end
					end
				end
			end
		end

		return false
	end,
	pick = function (bf, rx, ry, blockedFn, regions)
		local randomFn = love and love.math and love.math.random or math.random
		regions = regions or healingSpringRegions(bf, rx, ry)

		for _, region in ipairs(regions) do
			local x1, x2, y1, y2 = region[1], region[2], region[3], region[4]

			if x1 <= x2 and y1 <= y2 then
				for _ = 1, 160 do
					local px = x1 + (x2 - x1) * randomFn()
					local py = y1 + (y2 - y1) * randomFn()

					if not blockedFn(bf, px, py) then
						return px, py
					end
				end

				local points = {}

				for py = math.floor(y1), math.floor(y2), 2 do
					for px = math.floor(x1), math.floor(x2), 2 do
						if not blockedFn(bf, px, py) then
							points[#points + 1] = {
								px,
								py
							}
						end
					end
				end

				if #points > 0 then
					local point = points[math.floor(randomFn() * #points) + 1] or points[1]

					return point[1], point[2]
				end
			end
		end
	end,
	spot = function (bf)
		local item = M.healing_spring.owned(bf)
		local area = bf and bf.area

		if not item or not area or not area.w or area.w <= 0 or not bf.getRosterClamp then
			return nil
		end

		local rx, ry = M.healing_spring.radii(bf)
		local stage = stageNumber(bf)
		local terrain = stage == 4 and stage4PuddleLayout(bf) or stage
		local springX = tonumber(item.springX)
		local springY = tonumber(item.springY)
		local checked = bf._healingSpringChecked

		if not springX or not springY or not checked or checked.item ~= item or checked.terrain ~= terrain or checked.x ~= springX or checked.y ~= springY then
			if not springX or not springY or item.springLayout ~= M.healing_spring.LAYOUT or M.healing_spring.blocked(bf, area.x + springX, area.y + springY) then
				local px, py = M.healing_spring.pick(bf, rx, ry, M.healing_spring.blocked, healingSpringRegionsFront(bf, rx, ry))

				if not px then
					return nil
				end

				item.springX = math.floor((px - area.x) / 2) * 2 + 1
				item.springY = math.floor((py - area.y) / 2) * 2 + 1
				item.springLayout = M.healing_spring.LAYOUT
				springY = item.springY
				springX = item.springX
				bf._healingSpringBornAt = love and love.timer and love.timer.getTime and love.timer.getTime() or 0
			end

			bf._healingSpringChecked = {
				item = item,
				terrain = terrain,
				x = springX,
				y = springY
			}
		end

		return {
			x = area.x + springX,
			y = area.y + springY,
			rx = rx,
			ry = ry,
			item = item
		}
	end,
	contains = function (bf, unit, spotArg)
		local spot = spotArg or M.healing_spring.spot(bf)

		if not spot or not unit then
			return false
		end

		local footX, footY = nil, nil

		if not bf.entityMarshFootPoint then
			footX = tonumber(unit.x) or 0
			footY = (tonumber(unit.y) or 0) + camelDrawSize(bf) * 0.5
		else
			footX, footY = bf:entityMarshFootPoint(unit, camelDrawSize(bf))
		end

		local dx = (footX - spot.x) / spot.rx
		local dy = (footY - spot.y) / spot.ry

		return dx * dx + dy * dy <= 1
	end,
	beginBattle = function (bf)
		bf._healingSpringFirst = nil
		bf._healingSpringPulseAt = nil
		bf._healingSpringT = 0

		M.healing_spring.spot(bf)
	end,
	update = function (bf, dt)
		if not bf or bf.mode ~= "battle" or bf.gameOver or (dt or 0) <= 0 then
			return
		end

		local spot = M.healing_spring.spot(bf)

		if not spot then
			return
		end

		bf._healingSpringT = (bf._healingSpringT or 0) + dt

		while bf._healingSpringT >= 1 do
			bf._healingSpringT = bf._healingSpringT - 1

			M.healing_spring.tick(bf, spot)
		end
	end,
	tick = function (bf, spotArg)
		local spot = spotArg or M.healing_spring.spot(bf)

		if not spot then
			return 0
		end

		local frac = tonumber(require("src.game.item").levelValue(spot.item, "healPerSecond", (require("src.game.item").getById("11") or spot.item).healPerSecond or {
			0.015,
			0.025
		})) or 0
		local healed = 0

		for _, ally in ipairs(bf.allies or {}) do
			if isSpringTarget(bf, ally) and M.healing_spring.contains(bf, ally, spot) then
				local amount = math.max(1, math.floor((tonumber(ally.maxhp) or 0) * frac + 0.5))

				if require("src.game.combat").guardian_golem.heal(bf, ally, amount, nil, nil, nil, "HealingSpring") > 0 then
					healed = healed + amount

					require("src.ui.effects").healing_feedback.apply(ally, amount)
				end
			end
		end

		if healed > 0 then
			bf._healingSpringPulseAt = love and love.timer and love.timer.getTime and love.timer.getTime() or 0

			if not bf._healingSpringFirst and _G.__slotTriggerItemPanelEffect then
				bf._healingSpringFirst = true

				__slotTriggerItemPanelEffect(bf, "HealingSpring", true)
			end
		end

		return healed
	end
}

M.ricochet_stone = {
	COOLDOWN = 1.5,
	SPEED = 200,
	RADIUS = 70,
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "RicochetStone" or tostring(purchase.id) == "17" then
				return purchase
			end
		end
	end,
	bodyPoint = function (bf, unit)
		if unit.colX and unit.colY and unit.colW and unit.colH then
			return unit.colX + unit.colW * 0.5, unit.colY + unit.colH * 0.5
		end

		return tonumber(unit.x) or 0, tonumber(unit.y) or 0
	end,
	beginBattle = function (bf)
		bf._ricochetClock = 0
		bf._ricochetStones = {}

		for _, ally in ipairs(bf.allies or {}) do
			ally._ricochetReadyAt = nil
		end
	end,
	target = function (bf, from)
		local yScale = math.max(0.1, math.min(1, tonumber(bf.ui and bf.ui.battle and bf.ui.battle.rangeEllipseYScale) or 0.5))
		local fromX, fromY = M.ricochet_stone.bodyPoint(bf, from)
		local lane = M.stage6_rift.entityLane(bf, from)
		local best, bestDist = nil, nil

		for _, enemy in ipairs(bf.enemies or {}) do
			if enemy ~= from and isAliveAfterStored(enemy) and not enemy._tricksterCharm and not enemy._venomMawSwallowed and (not lane or M.stage6_rift.entityLane(bf, enemy) == lane) and not require("src.game.unit_abilities").dimensional_duel.separated(bf, from, enemy) and M.enemy_entry.canBeTargeted(bf, enemy) then
				local ex, ey = M.ricochet_stone.bodyPoint(bf, enemy)
				local dx = ex - fromX
				local dy = (ey - fromY) / yScale
				local dist = dx * dx + dy * dy

				if dist <= M.ricochet_stone.RADIUS * M.ricochet_stone.RADIUS and (not bestDist or dist < bestDist) then
					bestDist = dist
					best = enemy
				end
			end
		end

		return best
	end,
	onKill = function (bf, owner, victim, overkill, flags, extra)
		local purchase = M.ricochet_stone.owned(bf)

		if not purchase or bf.mode ~= "battle" or not owner or owner.side ~= "ally" or not victim then
			return nil
		end

		if (flags or {}).basicAttack ~= true and not extra then
			return nil
		end

		if flags.ricochetStone or flags.itemDamage or flags.noProcs or flags.indirect or flags.directDamage == false or flags.dot or flags.poison or flags.burn or flags.bleed or flags.damageOverTime or flags.reflected or flags.reflection or flags.imprintDamage or owner._inChainProcess then
			return nil
		end

		local excess = math.min(math.max(0, tonumber(overkill) or 0), math.max(0, -(tonumber(victim.hp) or 0)))

		if excess <= 0 then
			return nil
		end

		local clock = bf._ricochetClock or 0

		if clock < (owner._ricochetReadyAt or 0) then
			return nil
		end

		local itemMod = require("src.game.item")
		local def = itemMod.getById("17") or purchase
		local damage = math.floor(math.min(excess * (tonumber(itemMod.levelValue(purchase, "overkillRatio", def.overkillRatio or {
			0.5,
			0.8
		})) or 0), (tonumber(owner.dmg) or 0) * (tonumber(owner._dmgBuffMul) or 1) * (tonumber(itemMod.levelValue(purchase, "atkCap", def.atkCap or {
			1.2,
			2
		})) or 0)) + 0.5)

		if damage < 1 then
			return nil
		end

		local target = M.ricochet_stone.target(bf, victim)

		if not target then
			return nil
		end

		owner._ricochetReadyAt = clock + M.ricochet_stone.COOLDOWN

		local sx, sy = M.ricochet_stone.bodyPoint(bf, victim)
		local tx, ty = M.ricochet_stone.bodyPoint(bf, target)

		bf._ricochetStones = bf._ricochetStones or {}

		local stone = {
			t = 0,
			owner = owner,
			target = target,
			damage = damage,
			sx = sx,
			sy = sy,
			x = sx,
			y = sy,
			tx = tx,
			ty = ty,
			dur = math.max(0.18, math.sqrt((tx - sx) ^ 2 + (ty - sy) ^ 2) / M.ricochet_stone.SPEED),
			seed = (#bf._ricochetStones + 1) * 7 + math.floor(sx)
		}

		table.insert(bf._ricochetStones, stone)

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "RicochetStone", false)
		end

		return stone
	end,
	update = function (bf, dt, hitFn)
		if not (bf and bf._ricochetStones) then
			return
		end

		if bf.mode ~= "battle" then
			bf._ricochetStones = {}

			return
		end

		bf._ricochetClock = (bf._ricochetClock or 0) + math.max(0, tonumber(dt) or 0)

		local stones = bf._ricochetStones
		local kept = {}

		for _, stone in ipairs(stones) do
			if not stone.landedT then
				stone.t = stone.t + dt

				local targetValid = isAliveAfterStored(stone.target)

				if targetValid then
					stone.tx, stone.ty = M.ricochet_stone.bodyPoint(bf, stone.target)
				end

				local k = math.min(1, stone.t / stone.dur)

				stone.x = stone.sx + ((stone.tx or stone.sx) - stone.sx) * k
				stone.y = stone.sy + ((stone.ty or stone.sy) - stone.sy) * k

				if k >= 1 then
					if targetValid and hitFn then
						hitFn(stone.target, stone.damage, stone.owner, nil, {
							basicAttack = false,
							itemDamage = true,
							itemKey = "RicochetStone",
							ricochetStone = true,
							battleSkillDamage = false
						})

						stone.hit = true
					end

					stone.landedT = 0
				end

				kept[#kept + 1] = stone
			else
				stone.landedT = stone.landedT + dt

				if stone.landedT < 0.45 then
					kept[#kept + 1] = stone
				end
			end
		end

		bf._ricochetStones = kept
	end
}

M.overflowing_chalice = {
	CAP = 0.15,
	DURATION = 5,
	HOLD = 2,
	RATE = 0.08,
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "OverflowingChalice" or tostring(purchase.id) == "23" then
				return purchase
			end
		end
	end,
	hasShield = function (unit)
		return unit ~= nil and unit._chaliceShield ~= nil and unit._chaliceShield.hp > 0
	end,
	beginBattle = function (bf)
		for _, ally in ipairs(bf.allies or {}) do
			ally._chaliceHurtUntil = nil
			ally._chaliceBudget = nil
			ally._chaliceShield = nil
		end
	end,
	held = function (bf, unit)
		local now = waveTimeAccA(bf)

		return unit._chaliceHurtUntil ~= nil and now < unit._chaliceHurtUntil and unit._chaliceHurtUntil - now <= M.overflowing_chalice.HOLD
	end,
	onOverflow = function (bf, unit, amount)
		amount = tonumber(amount) or 0

		local purchase = M.overflowing_chalice.owned(bf)

		if not purchase or bf.mode ~= "battle" or amount <= 0 or not isChaliceHolder(unit) then
			return 0
		end

		local itemMod = require("src.game.item")
		local ratio = tonumber(itemMod.levelValue(purchase, "overflowRatio", (itemMod.getById("23") or purchase).overflowRatio or 0.75)) or 0
		local maxhp = tonumber(unit.maxhp) or 0
		local shield = unit._chaliceShield
		local budget = unit._chaliceBudget

		if budget == nil then
			budget = maxhp * M.overflowing_chalice.RATE
		end

		local converted = math.min(amount * ratio, budget, maxhp * M.overflowing_chalice.CAP - (shield and shield.hp or 0))

		if shield then
			shield.t = M.overflowing_chalice.DURATION
		end

		if converted <= 0 or M.overflowing_chalice.held(bf, unit) then
			return 0
		end

		unit._chaliceBudget = budget - converted

		if not shield then
			shield = {
				hp = 0,
				max = 0,
				t = M.overflowing_chalice.DURATION
			}

			require("src.game.combat").shield_break.register(bf, shield, "Chalice")

			unit._chaliceShield = shield

			if not unit._chaliceFx then
				unit._chaliceFx = require("src.ui.effects").holy_barrier.newSturdyShieldFX()
			end
		end

		shield.hp = shield.hp + converted
		shield.max = math.max(shield.max, shield.hp)
		shield.t = M.overflowing_chalice.DURATION
		unit.hpbarShowT = math.max(unit.hpbarShowT or 0, 1.2)

		return converted, ratio > 0 and math.min(amount, converted / ratio) or 0
	end,
	update = function (bf, dt)
		dt = math.max(0, tonumber(dt) or 0)

		for _, ally in ipairs(bf and bf.allies or {}) do
			if ally._chaliceShield or ally._chaliceBudget then
				if bf.mode ~= "battle" or not ally.alive or ally.dying then
					ally._chaliceBudget = nil
					ally._chaliceShield = nil
				else
					local maxhp = tonumber(ally.maxhp) or 0

					if ally._chaliceBudget then
						ally._chaliceBudget = math.min(maxhp * M.overflowing_chalice.RATE, ally._chaliceBudget + maxhp * M.overflowing_chalice.RATE * dt)
					end

					if ally._chaliceShield then
						local shield = ally._chaliceShield

						shield.t = shield.t - dt

						if shield.t <= 0 or shield.hp <= 0 then
							ally._chaliceShield = nil
						end
					end
				end
			end
		end
	end,
	markHurt = function (bf, unit, dmg, flags)
		if flags and (flags.hpCost or flags.hpLoss or flags.selfDamage) then
			return
		end

		if (tonumber(dmg) or 0) > 0 and unit and bf and M.overflowing_chalice.owned(bf) then
			unit._chaliceHurtUntil = waveTimeAccA(bf) + M.overflowing_chalice.HOLD
		end
	end,
	absorb = function (unit, dmg, flags, bf, extra)
		local amount = math.max(0, tonumber(dmg) or 0)

		if flags and (flags.hpCost or flags.hpLoss or flags.selfDamage) then
			return amount
		end

		M.overflowing_chalice.markHurt(bf, unit, amount, flags)

		if not M.overflowing_chalice.hasShield(unit) then
			return amount
		end

		local shield = unit._chaliceShield
		local absorbed = math.min(amount, shield.hp)

		shield.hp = shield.hp - absorbed

		if absorbed > 0 then
			require("src.game.combat").battle_meter.shieldFrom(unit, absorbed, "item:OverflowingChalice")

			unit._factionShieldHitT = 0.35

			require("src.ui.effects").holy_barrier.hit(unit, false, "_chaliceFx")
		end

		if shield.hp <= 0 then
			unit._chaliceShield = nil

			require("src.game.combat").shield_break.depleted(bf, unit, shield, "Chalice", absorbed, extra, flags)
		end

		return amount - absorbed
	end
}

M.guardian_totem = {
	INTERVAL = 2,
	LIFT = 8,
	UP = 10,
	HEIGHT = 34,
	FOOT_RY = 4,
	FOOT_RX = 10,
	OFFSET = 22,
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "GuardianTotem" or tostring(purchase.id) == "24" then
				return purchase
			end
		end
	end,
	spot = function (bf, areaArg)
		local area = areaArg or bf and bf.area
		local item = M.guardian_totem.owned(bf)

		if not item or not area or not area.w or area.w <= 0 or not bf.getRosterClamp then
			return nil
		end

		local stage = math.max(1, math.floor(tonumber(bf.stage or bf.currentStage or bf.selectedStage or 1) or 1))
		local cached = bf._guardianTotemSpot

		if cached and cached.item == item and cached.stage == stage and cached.puddles == bf._stage4PuddleLayout and cached.ax == area.x and cached.ay == area.y and cached.aw == area.w and cached.ah == area.h then
			return cached
		end

		local minX, maxX, minY, maxY = bf:getRosterClamp(area)
		local half = math.floor(allyDrawSize(bf) * 0.5)
		local low = minY + half
		local high = maxY + half
		local x = area.x + M.guardian_totem.OFFSET
		local top = low - M.guardian_totem.UP
		local bottom = high -- [?]
		local rect = M.stage6_rift.blockedRect(bf, area)
		local center = math.floor((low - 2 + M.guardian_totem.HEIGHT + high + 4) * 0.5 + 0.5) - M.guardian_totem.LIFT
		local footY = math.max(low, math.min(high, center))

		for offset = 0, high - low, 2 do
			local found = nil

			for _, cand in ipairs({
				center + offset,
				center - offset
			}) do
				if low <= cand and cand <= high and not found and (not rect or rect.y >= cand + 8 or cand - M.guardian_totem.HEIGHT >= rect.y + rect.h) and not M.healing_spring.groundBlocked(bf, x, cand, M.guardian_totem.FOOT_RX, M.guardian_totem.FOOT_RY, 2) then
					found = cand
				end
			end

			if found then
				footY = found

				break
			end
		end

		local spot = {
			x = x,
			footY = footY,
			top = top,
			bottom = bottom,
			rift = rect,
			item = item,
			stage = stage,
			puddles = bf._stage4PuddleLayout,
			ax = area.x,
			ay = area.y,
			aw = area.w,
			ah = area.h
		}

		bf._guardianTotemSpot = spot

		return spot
	end,
	touches = function (unit, spot)
		local colX = unit._bodyColX
		local colW = unit._bodyColW

		if not colX or not colW then
			colW = unit.colW
			colX = unit.colX
		end

		if not colX or not colW then
			colW = 16
			colX = (tonumber(unit.x) or 0) - 8
		end

		return colX <= spot.x + 1 and colX + colW >= spot.x - 1
	end,
	strongest = function (bf)
		local best = nil

		for _, ally in ipairs(bf.allies or {}) do
			if ally.alive and not ally.dying and not ally.isDecoyDummy and not ally.isTower and not ally.isWoodenWatchtower and not ally.isGuardianGolem and not ally.isUndyingSoul and not ally.isMirror then
				local power = (tonumber(ally.dmg) or 0) * (tonumber(ally._dmgBuffMul) or 1)

				if not best or best < power then
					best = power
				end
			end
		end

		return best or bf._guardianTotemAtk or 0
	end,
	beginBattle = function (bf)
		bf._guardianTotemHits = {}
		bf._guardianTotemClock = 0
		bf._guardianTotemReady = setmetatable({}, {
			__mode = "k"
		})
		bf._guardianTotemAtk = nil
		bf._guardianTotemAtk = M.guardian_totem.owned(bf) and M.guardian_totem.strongest(bf) or nil

		M.guardian_totem.spot(bf)
	end,
	update = function (bf, dt, hitFn)
		dt = math.max(0, tonumber(dt) or 0)

		if bf and bf._guardianTotemHits then
			local hits = bf._guardianTotemHits
			local kept = {}

			for _, hit in ipairs(hits) do
				hit.t = hit.t + dt

				if hit.t < 0.6 then
					kept[#kept + 1] = hit
				end
			end

			bf._guardianTotemHits = kept
		end

		if not bf or bf.mode ~= "battle" or bf.gameOver or dt <= 0 or not hitFn then
			return
		end

		local spot = M.guardian_totem.spot(bf)

		if not spot then
			return
		end

		bf._guardianTotemClock = (bf._guardianTotemClock or 0) + dt
		bf._guardianTotemReady = bf._guardianTotemReady or setmetatable({}, {
			__mode = "k"
		})
		bf._guardianTotemHits = bf._guardianTotemHits or {}

		local damage = math.floor(M.guardian_totem.strongest(bf) * (tonumber(require("src.game.item").levelValue(spot.item, "atkRatio", (require("src.game.item").getById("24") or spot.item).atkRatio or 0.8)) or 0) + 0.5)

		if damage < 1 then
			return
		end

		local clock = bf._guardianTotemClock
		local enemyEntry = require("src.game.combat").enemy_entry
		local duel = require("src.game.unit_abilities").dimensional_duel

		if not bf._guardianTotemSource then
			bf._guardianTotemSource = {
				isItemEffect = true,
				side = "ally",
				itemKey = "GuardianTotem"
			}
		end

		local source = bf._guardianTotemSource

		source.y = spot.footY
		source.x = spot.x

		local anyHit = false

		for _, enemy in ipairs(bf.enemies or {}) do
			if isAliveAfterStored(enemy) and not enemy._tricksterCharm and not enemy._venomMawSwallowed and not enemy._shadowConsumed and clock >= (bf._guardianTotemReady[enemy] or -1) and not duel.of(enemy) and enemyEntry.canBeTargeted(bf, enemy) and M.guardian_totem.touches(enemy, spot) then
				bf._guardianTotemReady[enemy] = clock + M.guardian_totem.INTERVAL

				hitFn(enemy, damage, source, nil, {
					basicAttack = false,
					itemDamage = true,
					guardianTotem = true,
					fromItem = true,
					battleSkillDamage = false
				})

				local hitY = (tonumber(enemy.y) or spot.footY) + 32

				if bf.entityMarshFootPoint then
					local _, footY = bf:entityMarshFootPoint(enemy, tonumber(bf.ui and bf.ui.battle and bf.ui.battle.allySize32) or 32)

					hitY = footY or hitY
				end

				table.insert(bf._guardianTotemHits, {
					t = 0,
					x = spot.x,
					y = math.max(spot.top + 8, math.min(spot.bottom - 2, hitY)),
					seed = #bf._guardianTotemHits + math.floor(clock * 7)
				})

				anyHit = true
			end
		end

		if anyHit and _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "GuardianTotem", false)
		end
	end
}

M.reapers_hourglass = {
	RATIO = 0.3,
	ICD = 8,
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "ReapersHourglass" or tostring(purchase.id) == "28" then
				return purchase
			end
		end
	end,
	ratio = function (bf)
		local purchase = M.reapers_hourglass.owned(bf)

		if not purchase then
			return nil
		end

		return tonumber(require("src.game.item").levelValue(purchase, "refundRatio", (require("src.game.item").getById("28") or purchase).refundRatio or M.reapers_hourglass.RATIO)) or M.reapers_hourglass.RATIO
	end,
	beginBattle = function (bf)
		for _, ally in ipairs(bf.allies or {}) do
			ally._hourglassAt = nil
		end
	end,
	refund = function (bf, unit, skill, out)
		local ratio = M.reapers_hourglass.ratio(bf)

		if not ratio or not unit or not skill or bf.mode ~= "battle" then
			return 0
		end

		local now = tonumber(bf._waveTimeAcc) or 0
		local last = unit._hourglassAt

		if last and last <= now and now - last < M.reapers_hourglass.ICD - 1e-09 then
			return 0
		end

		local cd = math.max(0, tonumber(skill.cd) or 0)

		if cd <= 0 then
			return 0
		end

		local amount = cd * ratio
		local cdT = tonumber(skill.cdT) or 0

		if cd > cdT then
			skill.cdT = cdT + math.min(amount, cd - cdT)

			if out then
				out.hourglassDirect = amount
			end
		elseif out then
			out.hourglassPending = amount
		else
			return 0
		end

		require("src.game.awakening").externalCooldown(unit, amount)

		unit._hourglassAt = now
		unit.hpbarShowT = math.max(unit.hpbarShowT or 0, 1.2)

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "ReapersHourglass", false)
		end

		return amount
	end
}

M.magic_circle = {
	RADIUS = 28,
	MARGIN = 4,
	HURT = 0.1,
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "MagicCircle" or tostring(purchase.id) == "40" then
				return purchase
			end
		end
	end,
	radii = function (bf)
		return M.magic_circle.RADIUS, M.magic_circle.RADIUS * math.max(0.1, math.min(1, tonumber(bf and bf.ui and bf.ui.battle and bf.ui.battle.rangeEllipseYScale) or 0.5))
	end,
	peek = function (bf)
		local item = M.magic_circle.owned(bf)
		local area = bf and bf.area
		local circleX = item and tonumber(item.circleX)
		local circleY = item and tonumber(item.circleY)

		if not item or not circleX or not circleY or not area then
			return nil
		end

		return {
			x = area.x + circleX,
			y = area.y + circleY,
			r = M.magic_circle.RADIUS
		}
	end,
	blocked = function (bf, x, y)
		local rx, ry = M.magic_circle.radii(bf)

		return M.healing_spring.groundBlocked(bf, x, y, rx, ry, M.magic_circle.MARGIN) or M.healing_spring.overlaps(bf, x, y, M.magic_circle.RADIUS, M.healing_spring.peek(bf), M.magic_circle.MARGIN)
	end,
	spot = function (bf)
		local item = M.magic_circle.owned(bf)
		local area = bf and bf.area

		if not item or not area or not area.w or area.w <= 0 or not bf.getRosterClamp then
			return nil
		end

		local rx, ry = M.magic_circle.radii(bf)
		local stage = stageNumber(bf)

		if stage == 4 and not bf._stage4PuddleLayout and type(rawget(_G, "__slotStage4PuddleActiveLayout")) == "function" then
			pcall(rawget(_G, "__slotStage4PuddleActiveLayout"), bf)
		end

		local terrain = stage == 4 and bf._stage4PuddleLayout or stage
		local circleX = tonumber(item.circleX)
		local circleY = tonumber(item.circleY)
		local checked = bf._magicCircleChecked

		if not circleX or not circleY or not checked or checked.item ~= item or checked.terrain ~= terrain or checked.x ~= circleX or checked.y ~= circleY then
			if not circleX or not circleY or M.magic_circle.blocked(bf, area.x + circleX, area.y + circleY) then
				local px, py = M.healing_spring.pick(bf, rx, ry, M.magic_circle.blocked)

				if not px then
					return nil
				end

				item.circleX = math.floor((px - area.x) / 2) * 2 + 1
				item.circleY = math.floor((py - area.y) / 2) * 2 + 1
				circleY = item.circleY
				circleX = item.circleX
				bf._magicCircleBornAt = love and love.timer and love.timer.getTime and love.timer.getTime() or 0
			end

			bf._magicCircleChecked = {
				item = item,
				terrain = terrain,
				x = circleX,
				y = circleY
			}
		end

		return {
			x = area.x + circleX,
			y = area.y + circleY,
			rx = rx,
			ry = ry,
			item = item
		}
	end,
	inside = function (bf, unit, spotArg)
		if not bf or bf.mode ~= "battle" or not isMagicAlly(unit) then
			return false
		end

		local spot = spotArg or M.magic_circle.spot(bf)

		return spot ~= nil and M.healing_spring.contains(bf, unit, spot)
	end,
	cut = function (bf)
		local purchase = M.magic_circle.owned(bf)

		if not purchase then
			return 0
		end

		return tonumber(require("src.game.item").levelValue(purchase, "cooldownCut", (require("src.game.item").getById("40") or purchase).cooldownCut or {
			0.2,
			0.3
		})) or 0
	end,
	beginBattle = function (bf)
		bf._magicCircleOn = nil

		for _, ally in ipairs(bf.allies or {}) do
			ally._magicCircleOn = nil
		end

		M.magic_circle.spot(bf)
	end,
	update = function (bf, dt)
		if not bf or bf.mode ~= "battle" or not not bf.gameOver then
			return
		end

		local spot = M.magic_circle.spot(bf)

		if not spot then
			return
		end

		local cut = M.magic_circle.cut(bf)
		local mulFn = rawget(_G, "__slotGetSkillCooldownMul")
		local anyOn = false

		for _, ally in ipairs(bf.allies or {}) do
			ally._magicCircleOn = M.magic_circle.inside(bf, ally, spot) or nil

			if ally._magicCircleOn then
				anyOn = true

				local skill = ally.skill
				local cd = skill and tonumber(skill.cd) or 0
				local cdT = skill and tonumber(skill.cdT) or 0

				if (dt or 0) > 0 and cd > 0 and cdT < cd and not skill.active and skill.state ~= "active" and skill.state ~= "casting" and skill.state ~= "precast" then
					local m = 1 - (mulFn and mulFn(ally) or 1)

					skill.cdT = math.min(cd, cdT + dt * ((1 - m) / math.max(0.05, 1 - m - cut) - 1))
				end
			end
		end

		bf._magicCircleOn = anyOn or nil
	end,
	damageTaken = function (bf, unit, dmg)
		if M.magic_circle.inside(bf, unit) then
			return dmg * (1 + M.magic_circle.HURT)
		end

		return dmg
	end
}

M.burning_heart = {
	HP = 0.8,
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "BurningHeart" or tostring(purchase.id) == "48" then
				return purchase
			end
		end
	end,
	bonus = function (bf)
		local purchase = M.burning_heart.owned(bf)

		if not purchase then
			return 0
		end

		return tonumber(require("src.game.item").levelValue(purchase, "basicAttackBonus", (require("src.game.item").getById("48") or purchase).basicAttackBonus or 0.5)) or 0
	end,
	beginBattle = function (bf)
		if not M.burning_heart.owned(bf) then
			return
		end

		for _, ally in ipairs(bf.allies or {}) do
			if hasBurningHeart(ally) then
				local oldMax = math.max(1, tonumber(ally.maxhp or ally.hp) or 1)
				local newMax = heartHpValue(oldMax)

				ally.maxhp = newMax
				ally.hp = math.max(1, math.min(newMax, math.floor((tonumber(ally.hp) or oldMax) * newMax / oldMax + 0.5)))
			end
		end
	end,
	applyStatPreview = function (stats, unit, bf, uiArg)
		if not stats or not unit or bf and bf.mode == "battle" or not isPanelCandidate(unit) then
			return
		end

		if not M.burning_heart.owned(uiArg and {
			ui = uiArg
		} or bf or {
			ui = rawget(_G, "ui")
		}) then
			return
		end

		local value = heartHpValue(stats.hpMax or stats.hp)

		stats.hp = value
		stats.hpMax = value
		stats.burningHeartActive = true
	end
}

local PEDDLER_CLEAN_FIELDS = ITEM_PANEL_FIELDS

M.peddlers_pack = {
	COUNT = 2,
	EXCLUDE = {
		["11"] = true,
		["29"] = true,
		["80"] = true,
		["40"] = true
	},
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if not purchase._peddler and (purchase.key == "PeddlersPack" or tostring(purchase.id) == "45") then
				return purchase
			end
		end
	end,
	count = function (bf)
		local purchase = M.peddlers_pack.owned(bf)

		if not purchase then
			return 0
		end

		return math.max(0, math.floor(tonumber(require("src.game.item").levelValue(purchase, "drawCount", (require("src.game.item").getById("45") or purchase).drawCount or M.peddlers_pack.COUNT)) or M.peddlers_pack.COUNT))
	end,
	candidates = function (bf)
		local itemMod = require("src.game.item")
		local purchased = bf and bf.ui and bf.ui._itemPurchased or {}
		local stage = bf and (bf.stage or bf.currentStage)
		local list = {}

		for _, def in ipairs(itemMod.getAll()) do
			if def.rarity ~= "L" and not M.peddlers_pack.EXCLUDE[tostring(def.id)] and itemMod.isAvailableForStage(def, stage) and not itemMod.owns(purchased, def) then
				list[#list + 1] = def
			end
		end

		return list
	end,
	draw = function (bf, count, wave, rngFn)
		rngFn = rngFn or love.math.random

		local weights = require("src.game.item").weightsForWave(wave)
		local wC = tonumber(weights.C) or 0
		local wU = tonumber(weights.U) or 0
		local wR = tonumber(weights.R) or 0
		local pool = M.peddlers_pack.candidates(bf)
		local drawn = {}

		for _ = 1, count do
			local byRarity = {
				C = {},
				U = {},
				R = {}
			}

			for _, def in ipairs(pool) do
				if byRarity[def.rarity] then
					table.insert(byRarity[def.rarity], def)
				end
			end

			local roll = rngFn() * math.max(1e-09, wC + wU + wR)
			local rarity = "R"

			if roll < wC then
				rarity = "C"
			elseif roll < wC + wU then
				rarity = "U"
			end

			local group = byRarity[rarity]

			if #group == 0 then
				for _, fallback in ipairs({
					"C",
					"U",
					"R"
				}) do
					if #byRarity[fallback] > 0 then
						group = byRarity[fallback]

						break
					end
				end
			end

			if #group == 0 then
				break
			end

			local picked = group[rngFn(1, #group)]

			drawn[#drawn + 1] = picked

			for i = #pool, 1, -1 do
				if pool[i] == picked then
					table.remove(pool, i)
				end
			end
		end

		return drawn
	end,
	endBattle = function (bf)
		local ui = bf and bf.ui

		if type(ui and ui._itemPurchased) == "table" then
			local purchased = ui._itemPurchased

			for i = #purchased, 1, -1 do
				local entry = purchased[i]

				if type(entry) == "table" and entry._peddler then
					table.remove(purchased, i)

					for _, field in ipairs(PEDDLER_CLEAN_FIELDS) do
						if type(ui[field]) == "table" then
							ui[field][entry] = nil
						end
					end

					if ui._itemHoverDef == entry then
						ui._itemHoverDef = nil
					end

					if ui._itemHoverDefLast == entry then
						ui._itemHoverDefLast = nil
					end
				end
			end
		end

		if bf then
			bf._peddlersPack = nil
		end
	end,
	beginBattle = function (bf)
		M.peddlers_pack.endBattle(bf)

		if not M.peddlers_pack.owned(bf) then
			return
		end

		require("src.game.combat").faction.prepareGear(bf)

		local count = M.peddlers_pack.count(bf)

		if count <= 0 then
			return
		end

		local drawn = M.peddlers_pack.draw(bf, count, bf.wave and bf.wave.id or 1)

		if #drawn == 0 then
			return
		end

		local purchased = bf.ui._itemPurchased

		bf._peddlersPack = {
			items = {},
			bornAt = love.timer and love.timer.getTime() or 0
		}

		for _, def in ipairs(drawn) do
			local copy = {}

			for key, value in pairs(def) do
				copy[key] = value
			end

			copy._peddler = true
			copy.level = 1
			copy._peddlerIndex = #bf._peddlersPack.items + 1
			copy._peddlerBorn = bf._peddlersPack.bornAt

			if copy.updateEffectString then
				pcall(copy.updateEffectString, copy)
			end

			purchased[#purchased + 1] = copy

			table.insert(bf._peddlersPack.items, copy)
		end

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "PeddlersPack", true)
		end
	end,
	kept = function (list)
		local kept = {}

		for _, entry in ipairs(type(list) == "table" and list or {}) do
			if type(entry) ~= "table" or not entry._peddler then
				kept[#kept + 1] = entry
			end
		end

		return kept
	end
}

M.rusty_blade = {
	TICK = 1,
	DUR = 3,
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "RustyBlade" or tostring(purchase.id) == "61" then
				return purchase
			end
		end
	end,
	ratio = function (bf)
		local purchase = M.rusty_blade.owned(bf)

		if not purchase then
			return 0
		end

		return tonumber(require("src.game.item").levelValue(purchase, "bleedRatio", (require("src.game.item").getById("61") or purchase).bleedRatio or {
			0.2,
			0.3,
			0.4
		})) or 0
	end,
	beginBattle = function (bf)
		bf._rustyBladeCut = setmetatable({}, {
			__mode = "k"
		})
	end,
	onHit = function (bf, target, attacker, dmg, flags)
		if not bf or bf.mode ~= "battle" or not target or target.side ~= "enemy" or not target.alive or target.dying or not attacker or not flags or flags.basicAttack ~= true or flags.imprintDamage or flags.battleSkillDamage or flags.skillDamage or flags.dot or flags.itemDamage or flags.fromItem or (tonumber(dmg) or 0) <= 0 then
			return false
		end

		if attacker.target ~= nil and attacker.target ~= target then
			return false
		end

		if not M.tunnel.eligible(attacker) then
			return false
		end

		if not bf._rustyBladeCut then
			bf._rustyBladeCut = setmetatable({}, {
				__mode = "k"
			})
		end

		local cut = bf._rustyBladeCut

		if cut[target] then
			return false
		end

		local ratio = M.rusty_blade.ratio(bf)

		if ratio <= 0 then
			return false
		end

		cut[target] = true
		target._rustyBleed = {
			t = 0,
			dmg = math.max(1, math.floor((tonumber(attacker.dmg) or 0) * ratio + 0.5)),
			dur = M.rusty_blade.DUR,
			tickInterval = M.rusty_blade.TICK,
			nextTick = M.rusty_blade.TICK,
			source = {
				isItemEffect = true,
				side = "ally",
				itemKey = "RustyBlade",
				_itemOwner = attacker
			}
		}

		if _G.Render2 and _G.Render2.addBleedSlashEffect then
			_G.Render2.addBleedSlashEffect(preciseMarkAnchor(bf, target))
		end

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "RustyBlade", false)
		end

		return true
	end,
	update = function (bf, dt, hitFn)
		if not bf or bf.mode ~= "battle" then
			return
		end

		dt = math.max(0, tonumber(dt) or 0)

		for _, enemy in ipairs(bf.enemies or {}) do
			if enemy._rustyBleed then
				if enemy.alive and not enemy.dying and (enemy.hp or 0) > 0 then
					local bleed = enemy._rustyBleed

					bleed.t = bleed.t + dt

					local total = math.floor(bleed.dur / bleed.tickInterval + 0.5)
					local due = math.min(total, math.floor((bleed.t + 1e-06) / bleed.tickInterval))

					while due > (bleed.done or 0) do
						bleed.done = (bleed.done or 0) + 1

						hitFn(enemy, bleed.dmg, bleed.source, nil, {
							basicAttack = false,
							itemDamage = true,
							battleSkillDamage = false,
							rustyBlade = true,
							bleed = true,
							fromItem = true,
							dot = true
						})

						if _G.Render2 and _G.Render2.addBleedTickEffect then
							_G.Render2.addBleedTickEffect(preciseMarkAnchor(bf, enemy))
						end

						enemy.bleedHitFlash = {
							t = 0,
							dur = 0.32
						}
						enemy.hpbarShowT = 2

						if not enemy.alive or (enemy.hp or 0) <= 0 then
							break
						end
					end

					bleed.nextTick = ((bleed.done or 0) + 1) * bleed.tickInterval - bleed.t

					if total <= (bleed.done or 0) then
						enemy._rustyBleed = nil
					end
				else
					enemy._rustyBleed = nil
				end
			end
		end
	end
}

M.spiked_buckler = {
	DUR = 3,
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "SpikedBuckler" or tostring(purchase.id) == "64" then
				return purchase
			end
		end
	end,
	melee = function (unit)
		return unit and unit.side == "ally" and not unit.isTower and not unit.isWoodenWatchtower and not unit.isDecoyDummy and not unit.isGuardianGolem and (type(unit.sym) ~= "string" or not unit.sym:find("ENEMY_", 1, true)) and M.dust_cloak.baseRange(unit) < 100
	end,
	bonus = function (bf, unit)
		if not M.spiked_buckler.melee(unit) then
			return 0
		end

		return rustyLevelValue(bf, "basicAttackBonus", {
			0.08,
			0.12
		})
	end,
	cut = function (bf)
		return rustyLevelValue(bf, "healCut", {
			0.3,
			0.5
		})
	end,
	onHit = function (bf, target, attacker, dmg, flags)
		if not bf or bf.mode ~= "battle" or not target or target.side ~= "enemy" or not target.alive or target.dying or not attacker or not flags or flags.basicAttack ~= true or flags.imprintDamage or flags.battleSkillDamage or flags.skillDamage or flags.dot or flags.itemDamage or flags.fromItem or (tonumber(dmg) or 0) <= 0 then
			return false
		end

		if attacker.target ~= nil and attacker.target ~= target then
			return false
		end

		if not M.spiked_buckler.melee(attacker) then
			return false
		end

		local cut = M.spiked_buckler.cut(bf)

		if cut <= 0 then
			return false
		end

		target._bucklerCut = {
			ratio = cut,
			t = M.spiked_buckler.DUR
		}

		return true
	end,
	update = function (bf, dt)
		dt = math.max(0, tonumber(dt) or 0)

		for _, enemy in ipairs(bf and bf.enemies or {}) do
			if enemy._bucklerCut then
				local cut = enemy._bucklerCut

				cut.t = cut.t - dt

				if cut.t <= 0 then
					enemy._bucklerCut = nil
				end
			end
		end
	end,
	healMul = function (unit)
		if unit and unit._bucklerCut and unit._bucklerCut.t > 0 then
			return math.max(0, 1 - unit._bucklerCut.ratio)
		end

		return 1
	end,
	enemyHeal = function (unit, amount)
		if M.spiked_buckler.healMul(unit) >= 1 then
			return amount
		end

		return math.max(0, math.floor((tonumber(amount) or 0) * M.spiked_buckler.healMul(unit) + 0.5))
	end
}

M.piper_mask = {
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "BrokenPiperMask" or tostring(purchase.id) == "65" then
				return purchase
			end
		end
	end,
	wearer = function (bf)
		return bf and bf._piperMask and bf._piperMask.owner
	end,
	beginBattle = function (bf)
		bf._piperMask = nil

		for _, ally in ipairs(bf.allies or {}) do
			ally._piperMask = nil
		end

		local purchase = M.piper_mask.owned(bf)

		if not purchase then
			return
		end

		local owner = nil

		for _, ally in ipairs(bf.allies or {}) do
			if isPiperAlly(ally) and (not owner or (tonumber(ally.dmg) or 0) > (tonumber(owner.dmg) or 0)) then
				owner = ally
			end
		end

		if not owner then
			return
		end

		local base = math.max(1, tonumber(owner.maxhp or owner.hp) or 1)
		local newMax = math.max(1, math.floor(base * (1 + (tonumber(require("src.game.item").levelValue(purchase, "maxHpBonus", (require("src.game.item").getById("65") or purchase).maxHpBonus or 0.2)) or 0.2)) + 0.5))

		owner.maxhp = newMax
		owner.hp = math.min(newMax, (tonumber(owner.hp) or base) + newMax - base)
		owner._piperMask = {
			intact = true
		}
		bf._piperMask = {
			owner = owner
		}
	end,
	guard = function (unit)
		if not unit or not unit._piperMask or not unit._piperMask.intact then
			return false
		end

		local mask = unit._piperMask
		local lifted = nil

		if unit._wastelandPiperCharm then
			require("src.game.bossSkill").releaseWastelandPiperCharm(unit)

			lifted = "charm"
		end

		if unit._succubusCharm then
			require("src.game.enemy_skills").succubus.releaseCharm(unit)

			lifted = "charm"
		end

		if unit._caveBasiliskPetrified then
			require("src.game.bossSkill").releaseCaveBasiliskPetrify(unit, false)

			lifted = "petrify"
		end

		if (tonumber(unit.fearT) or 0) > 0 then
			unit.fearT = nil
			lifted = "fear"
		end

		if not lifted then
			return false
		end

		mask.lifted = lifted
		mask.intact = false

		require("src.ui.effects").healing_feedback.cleanse(unit)

		return true
	end,
	update = function (bf)
		local state = bf and bf._piperMask
		local owner = state and state.owner

		if not (owner and owner._piperMask) then
			return
		end

		local mask = owner._piperMask

		if mask.intact and owner.alive and not owner.dying then
			M.piper_mask.guard(owner)
		end

		if mask.lifted and not state.shown then
			state.shown = true

			if _G.__slotTriggerItemPanelEffect then
				__slotTriggerItemPanelEffect(bf, "BrokenPiperMask", true)
			end
		end
	end
}

M.hardening_powder = {
	FADE = 0.4,
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "HardeningPowder" or tostring(purchase.id) == "67" then
				return purchase
			end
		end
	end,
	duration = function (bf)
		local purchase = M.hardening_powder.owned(bf)

		if not purchase then
			return 0
		end

		return tonumber(require("src.game.item").levelValue(purchase, "hardenDuration", (require("src.game.item").getById("67") or purchase).hardenDuration or {
			4,
			6,
			8
		})) or 0
	end,
	beginBattle = function (bf)
		bf._hardeningPowder = nil

		for _, ally in ipairs(bf.allies or {}) do
			ally._stage4MarshHardened = nil
		end

		if not M.hardening_powder.owned(bf) then
			return
		end

		bf._hardeningPowder = {
			dur = M.hardening_powder.duration(bf),
			used = setmetatable({}, {
				__mode = "k"
			}),
			hard = setmetatable({}, {
				__mode = "k"
			})
		}
	end,
	state = function (bf, puddle)
		local state = bf and bf._hardeningPowder

		return state and state.hard[puddle]
	end,
	isHard = function (bf, puddle)
		local state = M.hardening_powder.state(bf, puddle)

		return state ~= nil and state.left > 0
	end,
	touch = function (bf, unit, arg, flag)
		if not bf or not bf._hardeningPowder or not flag or not unit then
			if unit then
				unit._stage4MarshHardened = nil
			end

			return
		end

		local state = bf._hardeningPowder
		local anyHard = false
		local anySoft = false
		local eligible = unit.side == "ally" and unit.alive ~= false and not unit.dying

		for _, puddle in ipairs(__slotGetStage4ActivePuddles(bf)) do
			if __slotIsEntityInsideStage4SpecificPuddle(bf, puddle, unit, arg) then
				if eligible and state.dur > 0 and not state.used[puddle] then
					state.used[puddle] = true
					state.hard[puddle] = {
						left = state.dur,
						dur = state.dur,
						at = love.timer and love.timer.getTime() or 0,
						x = unit.x,
						y = unit.y
					}

					if _G.__slotTriggerItemPanelEffect then
						__slotTriggerItemPanelEffect(bf, "HardeningPowder", false)
					end
				end

				if not M.hardening_powder.isHard(bf, puddle) then
					anySoft = true
				else
					anyHard = true
				end
			end
		end

		unit._stage4MarshHardened = anyHard and not anySoft or nil
	end,
	update = function (bf, dt)
		if not (bf and bf._hardeningPowder) then
			return
		end

		dt = math.max(0, tonumber(dt) or 0)

		local state = bf._hardeningPowder

		for puddle, entry in pairs(state.hard) do
			entry.left = entry.left - dt

			if entry.left <= -M.hardening_powder.FADE then
				state.hard[puddle] = nil
			end
		end
	end
}

M.mud_armor = {
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "MudArmor" or tostring(purchase.id) == "68" then
				return purchase
			end
		end
	end,
	ratio = function (bf)
		local purchase = M.mud_armor.owned(bf)

		if not purchase then
			return 0
		end

		return math.max(0, math.min(1, tonumber(require("src.game.item").levelValue(purchase, "marshDamageReduction", (require("src.game.item").getById("68") or purchase).marshDamageReduction or {
			0.15,
			0.2,
			0.25
		})) or 0))
	end,
	reduction = function (bf, unit, source, flags)
		if not bf or bf.mode ~= "battle" or not unit or unit.side ~= "ally" or not unit._stage4MarshActive or unit.alive == false or not not unit.dying then
			return 0
		end

		if not M.frontline_armor.direct(source, flags) then
			return 0
		end

		return M.mud_armor.ratio(bf)
	end
}

M.ancient_boomerang = {
	RADIUS = 6,
	SPEED = 230,
	GAP = 0.34,
	CATCH = 0.25,
	STEP = 4,
	EVERY = 5,
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "AncientBoomerang" or tostring(purchase.id) == "70" then
				return purchase
			end
		end
	end,
	ratio = function (bf)
		local purchase = M.ancient_boomerang.owned(bf)

		if not purchase then
			return 0
		end

		return tonumber(require("src.game.item").levelValue(purchase, "atkRatio", (require("src.game.item").getById("70") or purchase).atkRatio or {
			0.5,
			0.8
		})) or 0
	end,
	eligible = function (unit)
		return unit ~= nil and unit.side ~= "enemy" and unit.alive ~= false and not unit.dying and not unit.isSummon and not unit.isClone and not unit.isMirror and not unit.isShadowMinion and not unit.isFireSpirit and not unit.isUndyingSoul and not unit.isTower and not unit.isWoodenWatchtower and not unit.isDecoyDummy and not unit.isGuardianGolem and not unit.isSoulSplit and not unit.summonOwner and not unit.cloneOwner and (type(unit.sym) ~= "string" or not unit.sym:find("ENEMY_", 1, true)) and M.dust_cloak.baseRange(unit) >= 100
	end,
	bodyPoint = function (unit)
		if unit._bodyColX and unit._bodyColW and unit._bodyColY and unit._bodyColH then
			return unit._bodyColX + unit._bodyColW * 0.5, unit._bodyColY + unit._bodyColH * 0.5
		end

		if unit.colX and unit.colY and unit.colW and unit.colH then
			return unit.colX + unit.colW * 0.5, unit.colY + unit.colH * 0.5
		end

		return tonumber(unit.x) or 0, tonumber(unit.y) or 0
	end
}

M.ancient_boomerang.touches = function (unit, px, py)
	local colX = unit._bodyColX
	local colY = unit._bodyColY
	local colW = unit._bodyColW
	local colH = unit._bodyColH

	if not colX or not colY or not colW or not colH then
		colH = unit.colH
		colW = unit.colW
		colY = unit.colY
		colX = unit.colX
	end

	if not colX or not colY or not colW or not colH then
		colH = 32
		colW = 20
		colY = (tonumber(unit.y) or 0) - 16
		colX = (tonumber(unit.x) or 0) - 10
	end

	return px >= colX - M.ancient_boomerang.RADIUS and px <= colX + colW + M.ancient_boomerang.RADIUS and py >= colY - M.ancient_boomerang.RADIUS and py <= colY + colH + M.ancient_boomerang.RADIUS
end

M.ancient_boomerang.beginBattle = function (bf)
	bf._boomerangs = {}

	for _, ally in ipairs(bf.allies or {}) do
		ally._boomerangCount = nil
	end
end

M.ancient_boomerang.onRelease = function (bf, owner, target, dmg)
	if not bf or bf.mode ~= "battle" or not target or not M.ancient_boomerang.owned(bf) or not M.ancient_boomerang.eligible(owner) then
		return nil
	end

	owner._boomerangCount = (owner._boomerangCount or 0) + 1

	if owner._boomerangCount < M.ancient_boomerang.EVERY then
		return nil
	end

	owner._boomerangCount = 0

	local sx, sy = M.ancient_boomerang.bodyPoint(owner)
	local tx, ty = M.ancient_boomerang.bodyPoint(target)
	local proj = {
		age = 0,
		phase = "out",
		t = 0,
		owner = owner,
		damage = math.max(1, math.floor((tonumber(dmg) or (tonumber(owner.dmg) or 0) * (tonumber(owner._dmgBuffMul) or 1)) * M.ancient_boomerang.ratio(bf) + 0.5)),
		sx = sx,
		sy = sy,
		x = sx,
		y = sy,
		tx = tx,
		ty = ty,
		homeX = sx,
		homeY = sy,
		outDur = math.max(0.2, math.sqrt((tx - sx) ^ 2 + (ty - sy) ^ 2) / M.ancient_boomerang.SPEED),
		facing = sx <= tx and 1 or -1,
		lane = M.stage6_rift.entityLane(bf, owner),
		out = {},
		back = {},
		due = {},
		seed = #(bf._boomerangs or {}) * 7 + math.floor(sx),
		source = {
			isItemEffect = true,
			itemKey = "AncientBoomerang",
			side = "ally",
			_itemOwner = owner,
			dmg = owner.dmg,
			x = owner.x,
			y = owner.y
		}
	}

	bf._boomerangs = bf._boomerangs or {}

	table.insert(bf._boomerangs, proj)

	return proj
end

M.ancient_boomerang.update = function (bf, dt, hitFn)
	if not (bf and bf._boomerangs) then
		return
	end

	if bf.mode ~= "battle" then
		bf._boomerangs = {}

		return
	end

	dt = math.max(0, tonumber(dt) or 0)

	local projs = bf._boomerangs
	local kept = {}

	for _, proj in ipairs(projs) do
		proj.age = proj.age + dt

		if proj.owner and proj.owner.alive and not proj.owner.dying then
			proj.homeX, proj.homeY = M.ancient_boomerang.bodyPoint(proj.owner)
		end

		for i = #proj.due, 1, -1 do
			local entry = proj.due[i]

			if entry.at <= proj.age + 1e-09 then
				table.remove(proj.due, i)

				if isAliveAfterStored(entry.e) then
					deliverBoomerangHit(proj, entry.e, hitFn)
				end
			end
		end

		if proj.phase ~= "caught" then
			local prevX = proj.x
			local prevY = proj.y

			proj.t = proj.t + dt

			if proj.phase == "out" then
				local k = math.min(1, proj.t / proj.outDur)
				local ease = math.sin(k * math.pi * 0.5)

				proj.y = proj.sy + (proj.ty - proj.sy) * ease
				proj.x = proj.sx + (proj.tx - proj.sx) * ease

				boomerangSweep(bf, proj, prevX, prevY, proj.out, hitFn)

				if k >= 1 then
					proj.t = 0
					proj.phase = "back"
					proj.backDur = math.max(0.2, math.sqrt((proj.homeX - proj.tx) ^ 2 + (proj.homeY - proj.ty) ^ 2) / M.ancient_boomerang.SPEED)
				end
			else
				local k = math.min(1, proj.t / proj.backDur)
				local ease = 1 - math.cos(k * math.pi * 0.5)

				proj.y = proj.ty + (proj.homeY - proj.ty) * ease
				proj.x = proj.tx + (proj.homeX - proj.tx) * ease

				boomerangSweep(bf, proj, prevX, prevY, proj.back, hitFn)

				if k >= 1 then
					proj.t = 0
					proj.phase = "caught"
				end
			end

			kept[#kept + 1] = proj
		else
			proj.t = proj.t + dt
			proj.y = proj.homeY
			proj.x = proj.homeX

			if proj.t < M.ancient_boomerang.CATCH or proj.due[1] then
				kept[#kept + 1] = proj
			end
		end
	end

	bf._boomerangs = kept
end

M.drowned_scepter = {
	COOLDOWN = 8,
	COUNT = 2,
	IMMUNE = 4,
	RISE = 0.3,
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "DrownedScepter" or tostring(purchase.id) == "72" then
				return purchase
			end
		end
	end,
	duration = function (bf)
		local purchase = M.drowned_scepter.owned(bf)

		if not purchase then
			return 0
		end

		return tonumber(require("src.game.item").levelValue(purchase, "holdDuration", (require("src.game.item").getById("72") or purchase).holdDuration or 1)) or 0
	end,
	beginBattle = function (bf)
		bf._drownedScepter = nil

		for _, enemy in ipairs(bf.enemies or {}) do
			enemy._drownedHold = nil
		end

		if not M.drowned_scepter.owned(bf) then
			return
		end

		bf._drownedScepter = {
			readyAt = 0,
			clock = 0,
			free = setmetatable({}, {
				__mode = "k"
			}),
			casts = {}
		}
	end,
	caster = function (unit)
		return unit ~= nil and unit.side == "ally" and unit.alive ~= false and not unit.dying and (tonumber(unit.hp) or 1) > 0 and not unit.isSummon and not unit.isClone and not unit.isMirror and not unit.isShadowMinion and not unit.isFireSpirit and not unit.isUndyingSoul and not unit.isTower and not unit.isWoodenWatchtower and not unit.isDecoyDummy and not unit.isGuardianGolem and not unit.isSoulSplit and not unit.summonOwner and not unit.cloneOwner and (type(unit.sym) ~= "string" or not unit.sym:find("ENEMY_", 1, true))
	end,
	busy = function (unit)
		local animName = unit.anim and unit.anim.name

		return unit._bossSkillBusy or unit._venomMawBusy or unit._spineCarapaceCasting or unit._huntingCommandCasting or unit._fireBreathReady or unit._lizardBruteMarshDriveReady or unit._berserkPending or unit._casting or unit.skill and (unit.skill.state == "casting" or unit.skill.state == "active" or unit.skill.state == "precast") or animName == "attack2" or animName == "attack3" or animName == "cast" or animName == "skill"
	end,
	onCast = function (bf, caster)
		if not bf or not bf._drownedScepter or bf.mode ~= "battle" or not M.drowned_scepter.caster(caster) or not caster._stage4MarshActive then
			return nil
		end

		local state = bf._drownedScepter
		local def = caster.primarySkillDef

		if def and def.activationType and def.activationType ~= "active" then
			return nil
		end

		if state.clock + 1e-09 < state.readyAt then
			return nil
		end

		local size = entrySize(bf)
		local puddles = {}

		for _, puddle in ipairs(__slotGetStage4ActivePuddles(bf)) do
			if __slotIsEntityInsideStage4SpecificPuddle(bf, puddle, caster, size) then
				puddles[#puddles + 1] = puddle
			end
		end

		if not puddles[1] then
			return nil
		end

		local yScale = math.max(0.1, math.min(1, tonumber(bf.ui and bf.ui.battle and bf.ui.battle.rangeEllipseYScale) or 0.5))
		local casterX, casterY = marshFootPointSized(bf, caster, size)
		local enemyEntry = require("src.game.combat").enemy_entry
		local duel = require("src.game.unit_abilities").dimensional_duel
		local candidates = {}

		for _, enemy in ipairs(bf.enemies or {}) do
			if isAliveAfterStored(enemy) and not isBossLike(enemy) and not M.drowned_scepter.busy(enemy) and not enemy._tricksterCharm and not enemy._venomMawSwallowed and (state.free[enemy] or 0) <= state.clock + 1e-09 and enemyEntry.canBeTargeted(bf, enemy) and not duel.separated(bf, caster, enemy) then
				for _, puddle in ipairs(puddles) do
					if __slotIsEntityInsideStage4SpecificPuddle(bf, puddle, enemy, size) then
						local ex, ey = marshFootPointSized(bf, enemy, size)

						candidates[#candidates + 1] = {
							e = enemy,
							d = (ex - casterX) ^ 2 + ((ey - casterY) / yScale) ^ 2,
							x = ex,
							y = ey,
							order = #candidates
						}

						break
					end
				end
			end
		end

		if not candidates[1] then
			return nil
		end

		table.sort(candidates, function (a, b)
			if a.d == b.d then
				return a.order < b.order
			end

			return a.d < b.d
		end)

		local dur = M.drowned_scepter.duration(bf)
		local targets = {}

		for i = 1, math.min(M.drowned_scepter.COUNT, #candidates) do
			local entry = candidates[i]
			local enemy = entry.e

			enemy.stunT = math.max(tonumber(enemy.stunT) or 0, dur)
			enemy._drownedHold = {
				t = 0,
				dur = dur
			}
			state.free[enemy] = state.clock + dur + M.drowned_scepter.IMMUNE
			targets[#targets + 1] = {
				e = enemy,
				x = entry.x,
				y = entry.y
			}
		end

		state.readyAt = state.clock + M.drowned_scepter.COOLDOWN
		state.casts[#state.casts + 1] = {
			t = 0,
			x = casterX,
			y = casterY,
			targets = targets,
			seed = math.floor(casterX * 7 + casterY)
		}

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "DrownedScepter", false)
		end

		return targets
	end,
	update = function (bf, dt)
		if not (bf and bf._drownedScepter) then
			return
		end

		local state = bf._drownedScepter

		state.clock = state.clock + math.max(0, tonumber(dt) or 0)

		for _, enemy in ipairs(bf.enemies or {}) do
			if enemy._drownedHold then
				local hold = enemy._drownedHold

				hold.t = hold.t + dt

				if hold.t >= hold.dur + M.drowned_scepter.RISE or not enemy.alive or enemy.dying then
					enemy._drownedHold = nil
				end
			end
		end

		local kept = {}

		for _, cast in ipairs(state.casts) do
			cast.t = cast.t + dt

			if cast.t < 1.2 then
				kept[#kept + 1] = cast
			end
		end

		state.casts = kept
	end
}

M.drowned_scepter.held = function (unit)
	local hold = unit and unit._drownedHold

	return hold ~= nil and hold.t < hold.dur
end

M.brimstone_gust = {
	FADE = 0.6,
	DIST = 40,
	DUR = 0.3,
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "BrimstoneGust" or tostring(purchase.id) == "75" then
				return purchase
			end
		end
	end,
	ratio = function (bf)
		local purchase = M.brimstone_gust.owned(bf)

		if not purchase then
			return 0
		end

		return tonumber(require("src.game.item").levelValue(purchase, "hpThreshold", (require("src.game.item").getById("75") or purchase).hpThreshold or {
			0.3,
			0.4
		})) or 0
	end,
	beginBattle = function (bf)
		bf._brimstoneGust = nil

		if not M.brimstone_gust.owned(bf) then
			return
		end

		bf._brimstoneGust = {
			done = setmetatable({}, {
				__mode = "k"
			}),
			gusts = {}
		}
	end,
	free = function (bf, enemy)
		return not enemy._kb and not enemy._collisionDrive and not enemy._collisionDrivePassenger and not enemy._chainSpearDrag and not enemy._posLerp and not enemy._venomMawSwallowed and not rawget(enemy, "_dimensionalDuel") and not enemy._greatswordRiderMarshLeap and require("src.game.combat").enemy_entry.canBeTargeted(bf, enemy)
	end,
	push = function (bf, enemy)
		local state = bf._brimstoneGust

		state.done[enemy] = true
		enemy._kb = {
			brimstone = true,
			dirY = 0,
			t = 0,
			waveHop = true,
			height = 0,
			dirX = 1,
			dur = M.brimstone_gust.DUR,
			dist = M.brimstone_gust.DIST
		}
		enemy.stunT = math.max(tonumber(enemy.stunT) or 0, M.brimstone_gust.DUR)
		enemy._brimstoneGust = {
			t = 0
		}

		local x, y = bodyCenter(enemy)

		state.gusts[#state.gusts + 1] = {
			t = 0,
			e = enemy,
			x = x,
			y = y,
			seed = math.floor(x * 7 + y * 3)
		}
	end,
	update = function (bf, dt)
		if not (bf and bf._brimstoneGust) then
			return
		end

		local state = bf._brimstoneGust

		if bf.mode ~= "battle" then
			state.gusts = {}

			return
		end

		dt = math.max(0, tonumber(dt) or 0)

		local ratio = M.brimstone_gust.ratio(bf)
		local pushable = require("src.game.unit_abilities").arrow_rain.pushable

		for _, enemy in ipairs(bf.enemies or {}) do
			if not state.done[enemy] and isAliveAfterStored(enemy) and pushable(enemy) then
				local maxhp = tonumber(enemy.maxhp) or 0
				local effHp = (tonumber(enemy.hp) or 0) - math.max(0, tonumber(enemy._storedDamage) or 0)

				if maxhp > 0 and effHp <= maxhp * ratio + 1e-09 and M.brimstone_gust.free(bf, enemy) then
					M.brimstone_gust.push(bf, enemy)
				end
			end
		end

		local kept = {}

		for _, gust in ipairs(state.gusts) do
			gust.t = gust.t + dt

			if gust.e._brimstoneGust then
				gust.e._brimstoneGust.t = gust.t

				if M.brimstone_gust.DUR <= gust.t then
					gust.e._brimstoneGust = nil
				end
			end

			if gust.t < M.brimstone_gust.FADE then
				kept[#kept + 1] = gust
			end
		end

		state.gusts = kept
	end,
	pushing = function (unit)
		local gust = unit and unit._brimstoneGust

		return gust ~= nil and gust.t < M.brimstone_gust.DUR
	end
}

M.demon_pact = {
	COUNT = 2,
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "DemonPact" or tostring(purchase.id) == "76" then
				return purchase
			end
		end
	end,
	ratio = function (bf)
		local purchase = M.demon_pact.owned(bf)

		if not purchase then
			return 0
		end

		return tonumber(require("src.game.item").levelValue(purchase, "hpCost", (require("src.game.item").getById("76") or purchase).hpCost or {
			0.15,
			0.1
		})) or 0
	end,
	eligible = function (unit)
		if not isDemonPactCandidate(unit) or unit.side ~= "ally" or unit.alive == false or unit.dying or not unit.skill then
			return false
		end

		local def = require("src.data.skill").get(unit.skill._skillDataId) or unit.primarySkillDef

		return def ~= nil and def.activationType == "active" and def.runtime ~= nil and (tonumber(unit.skill.cd) or 0) > 0 and (unit.rank or 1) >= (tonumber(unit.skill.minRank) or 3)
	end,
	targets = function (bf)
		if not bf or not M.demon_pact.owned(bf) then
			return {}
		end

		if bf.mode == "battle" then
			return bf._demonPact and bf._demonPact.units or {}
		end

		local list = {}

		for _, unit in ipairs(bf.rosterUnits or {}) do
			if hasActiveSkill(unit) then
				list[#list + 1] = unit
			end
		end

		return topTargetsByAtk(list, function (unit)
			return tonumber(unit.stats and unit.stats.atk or unit.atk or unit.dmg) or 0
		end)
	end,
	spent = function (unit)
		local state = unit and unit._demonPact

		return state ~= nil and (state.paid or state.void) or false
	end,
	beginBattle = function (bf)
		for _, ally in ipairs(bf.allies or {}) do
			ally._demonPact = nil
		end

		bf._demonPact = nil

		if not M.demon_pact.owned(bf) then
			return
		end

		local list = {}

		for _, ally in ipairs(bf.allies or {}) do
			if M.demon_pact.eligible(ally) then
				list[#list + 1] = ally
			end
		end

		local units = topTargetsByAtk(list, function (unit)
			return tonumber(unit.dmg) or 0
		end)

		bf._demonPact = {
			units = units
		}

		for _, unit in ipairs(units) do
			unit._demonPact = {
				paid = false
			}
			unit.skill.cdT = math.max(tonumber(unit.skill.cdT) or 0, tonumber(unit.skill.cd) or 0)
			unit.skill._initDelayApplied = true
		end
	end,
	update = function (bf)
		if not (bf and bf._demonPact) then
			return
		end

		for _, unit in ipairs(bf._demonPact.units) do
			local state = unit._demonPact

			if state and not state.paid and (not unit.alive or unit.dying or (tonumber(unit.hp) or 0) <= 0) then
				state.void = true
			end
		end
	end,
	onCast = function (bf, unit)
		if not unit or not unit._demonPact then
			return 0
		end

		local state = unit._demonPact

		if state.paid or state.void or not bf or bf.mode ~= "battle" then
			return 0
		end

		state.paid = true

		local hp = tonumber(unit.hp) or 0
		local cost = math.min(math.max(0, hp - 1), math.floor(hp * M.demon_pact.ratio(bf) + 0.5))

		if cost <= 0 then
			return 0
		end

		unit.hp = hp - cost
		unit.hpbarShowT = 2
		unit.damagePopups = unit.damagePopups or {}

		table.insert(unit.damagePopups, {
			dur = 0.7,
			t = 0,
			amt = cost,
			stackIdx = math.min(1, #unit.damagePopups)
		})

		if #unit.damagePopups > 2 then
			table.remove(unit.damagePopups, 1)
		end

		state.amount = cost

		return cost
	end
}

M.blast_shield = {
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "BlastShield" or tostring(purchase.id) == "78" then
				return purchase
			end
		end
	end,
	multipliers = function (bf)
		local purchase = M.blast_shield.owned(bf)

		if not purchase then
			return 1, 1
		end

		local itemMod = require("src.game.item")
		local def = itemMod.getById("78") or purchase

		return math.max(0, 1 - (tonumber(itemMod.levelValue(purchase, "allyCut", def.allyCut or 0.25)) or 0)), 1 + math.max(0, tonumber(itemMod.levelValue(purchase, "enemyBonus", def.enemyBonus or 0.25)) or 0)
	end,
	tag = function (bf, flags)
		if flags then
			flags.allyMul, flags.enemyMul = M.blast_shield.multipliers(bf)
		end

		return flags
	end
}

local function swingFrameLookup(unit, map)
	if not map then
		return nil
	end

	return map[unit.subclass] or map[unit.subclassName] or map[unit.subclassKey]
end

local GALE_EXCLUDE = PRIMAL_MAGE_NAMES

M.gale_sword = {
	RADIUS = 150,
	SPEED = 320,
	EVERY = 4,
	RETRY = 0.1,
	FADE = 0.25,
	BLADE = 8,
	LIFE = 2,
	SWING = {
		W = {
			anim = "attack",
			frame = 3,
			attack2 = {
				["엘프병사"] = true,
				["바그"] = true,
				["사수 병사"] = true,
				["엘프기사"] = true
			},
			frames = {
				["염투사"] = 4,
				["철퇴병"] = 4,
				["엘프기사"] = 4
			}
		},
		S = {
			anim = "attack",
			frame = 4,
			frames = {
				Revenant = 3,
				["레버넌트"] = 3,
				["보병"] = 5,
				["나이트메어"] = 3,
				["망령병"] = 3,
				["처형자"] = 3,
				["글래디에이터"] = 4,
				["투기 창병"] = 4,
				["스파르타"] = 3,
				["고대 창병"] = 4,
				["창투사"] = 5,
				["소울 리퍼"] = 5,
				["약탈자"] = 3,
				["무법자"] = 4,
				["엘프창병"] = 5,
				["하이 엘프 보병"] = 5,
				["엘프 보병"] = 5,
				["레버넌트 (Revenant)"] = 3,
				SpearRevenant = 3,
				["처형자 (Executioner)"] = 3,
				Executioner = 3,
				["망령병 (Wraith Spearman)"] = 3,
				["Wraith Spearman"] = 3,
				["흑위병 (Black Guard)"] = 3,
				["Black Guard"] = 3,
				["흑위병"] = 3,
				["백골 창병 (Bone Spearman)"] = 3,
				["Bone Spearman"] = 3,
				["백골 창병"] = 3
			}
		},
		H = {
			anim = "attack",
			frame = 4,
			frames = {
				["그리즐"] = 2,
				["워베어"] = 2,
				Urgan = 2,
				["우르간"] = 2,
				MiniHorseMan03_hp02 = 2,
				["성기병"] = 2,
				["Death Lord"] = 5,
				["데스 로드"] = 5,
				["Death Knight"] = 5,
				["데스 나이트"] = 5,
				["해골 중기병"] = 5
			}
		},
		D = {
			ranked = 6,
			anim = "attack",
			frame = 3,
			frames = {
				["루시엘"] = 3,
				["글룸"] = 4,
				["빙결여제 (Frost Empress)"] = 4,
				RarePaladin = 3,
				["우드워든 (Wood Warden)"] = 4,
				["우드워든"] = 4,
				["장군"] = 4,
				["베테랑"] = 4,
				["Frost Empress"] = 4,
				["서리칼날 (Frostblade)"] = 4,
				Frostblade = 4,
				["서리칼날"] = 4,
				["심판관 (Arbiter)"] = 3,
				Arbiter = 3,
				["심판관"] = 3,
				["팔라딘 (Paladin)"] = 3,
				Paladin = 3,
				["팔라딘"] = 3,
				["글로리"] = 3,
				["검성제"] = 3,
				["성황"] = 3,
				["망령"] = 4,
				["암흑장군"] = 3,
				["검황"] = 7,
				["해적왕"] = 3,
				["프랑켄슈타인"] = 5,
				["엔트로드"] = 4,
				["빅터"] = 3,
				["엔트"] = 3,
				["수호자 (Guardian)"] = 4,
				Guardian = 4,
				["수호자"] = 4,
				["빙결여제"] = 4
			}
		}
	},
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "GaleSword" or tostring(purchase.id) == "82" then
				return purchase
			end
		end
	end,
	ratio = function (bf)
		local purchase = M.gale_sword.owned(bf)

		if not purchase then
			return 0
		end

		return tonumber(require("src.game.item").levelValue(purchase, "atkRatio", (require("src.game.item").getById("82") or purchase).atkRatio or {
			0.9,
			1.4
		})) or 0
	end,
	eligible = function (unit)
		return unit ~= nil and unit.side == "ally" and M.gale_sword.SWING[unit.sym] ~= nil and unit.alive ~= false and not unit.dying and (tonumber(unit.hp) or 1) > 0 and not unit.isSummon and not unit.isClone and not unit.isMirror and not unit.isShadowMinion and not unit.isFireSpirit and not unit.isUndyingSoul and not unit.isTower and not unit.isWoodenWatchtower and not unit.isDecoyDummy and not unit.isGuardianGolem and not unit.isSoulSplit and not unit.summonOwner and not unit.cloneOwner and not swingFrameLookup(unit, GALE_EXCLUDE) and M.dust_cloak.baseRange(unit) < 100
	end,
	free = function (unit)
		return (tonumber(unit.stunT) or 0) <= 0 and (tonumber(unit.fearT) or 0) <= 0 and (tonumber(unit.freezeT) or 0) <= 0 and (tonumber(unit._frostSpikeFreezeT) or 0) <= 0 and not unit._venomMawSwallowed and not unit._venomMawTransition and not unit._petrified and not unit._caveBasiliskPetrified and not unit._oathHelmStone and not unit._succubusCharm and not unit._wastelandPiperCharm and not unit._spaceWizardExchangeMotion and not unit._escapeCloakRetreat and not unit._marshDriveAir and not unit._hellEnforcerExecutionLock and not unit._cosmicPressure and not unit._starJudgeScaleAirborne and not unit._tunnelBusy and not unit._tunnelHidden and not unit._casting and not unit.reviving
	end,
	swing = function (bf, unit)
		local abilities = require("src.game.unit_abilities")
		local cfg = M.gale_sword.SWING[unit.sym] or M.gale_sword.SWING.W
		local anim = cfg.anim
		local frame = nil

		if unit.sym == "W" then
			if swingFrameLookup(unit, cfg.attack2) then
				anim = "attack2"
			end

			if not abilities.magnus_basic.matches(unit) then
				frame = swingFrameLookup(unit, cfg.frames) or abilities.warrior_attack.hitFrame(unit) or cfg.frame
			else
				local asset = bf and bf.getUnitAssetForAlly and bf:getUnitAssetForAlly(unit)
				local best = -math.huge

				frame = 3

				local bounds = asset and asset.bounds and asset.bounds.attack or {}

				for i = 3, #bounds do
					local entry = bounds[i]

					if entry and best < entry.x + entry.w then
						best = entry.x + entry.w
						frame = i
					end
				end
			end
		elseif unit.sym == "S" then
			if abilities.lance_extension.extended(unit) then
				local runtime = abilities.lance_extension.runtime(unit) or {}

				frame = tonumber(runtime.hitFrame) or 4
				anim = runtime.swingAnim or "attack3"
			else
				frame = swingFrameLookup(unit, cfg.frames) or cfg.frame
			end
		elseif unit.sym == "H" then
			frame = abilities.cavalry_attack.hitFrame(unit) or swingFrameLookup(unit, cfg.frames) or cfg.frame
		else
			local rank = tonumber(unit.rank or unit.star) or 1

			frame = abilities.duelist_attack.hitFrame(unit) or swingFrameLookup(unit, cfg.frames) or rank == 4 and 3 or rank >= 2 and cfg.ranked or cfg.frame
		end

		local asset = bf and bf.getUnitAssetForAlly and bf:getUnitAssetForAlly(unit)

		if asset and asset.animations and asset.animations[anim] and tonumber(asset.animations[anim].frames) then
			frame = math.min(frame, asset.animations[anim].frames)
		end

		return anim, frame
	end,
	inReach = function (bf, a, b)
		if not M.stage6_rift.targetAllowed(bf, a, b) then
			return false
		end

		if a._bodyColX and b._bodyColX and a._bodyColY and b._bodyColY and a._bodyColX <= b._bodyColX + (b._bodyColW or 0) and b._bodyColX <= a._bodyColX + (a._bodyColW or 0) and a._bodyColY <= b._bodyColY + (b._bodyColH or 0) and b._bodyColY <= a._bodyColY + (a._bodyColH or 0) then
			return true
		end

		local ax, ay = groundPointRaw(bf, a)
		local bx, by = groundPointRaw(bf, b)
		local dx = bx - ax
		local dy = (by - ay) / rangeEllipseYScale(bf)
		local range = math.max(0, tonumber(a.distance) or 0)

		return dx * dx + dy * dy <= range * range
	end,
	rangedAllowed = function (bf, attacker, target)
		local saved = attacker.ranged

		attacker.ranged = true

		local ok, result = pcall(M.stage6_rift.targetAllowed, bf, attacker, target)

		attacker.ranged = saved

		return ok and result or false
	end,
	engaged = function (bf, unit)
		for _, enemy in ipairs(bf.enemies or {}) do
			if isAliveAfterStored(enemy) and not enemy._tricksterCharm and M.gale_sword.inReach(bf, unit, enemy) then
				return true
			end
		end

		return false
	end,
	pick = function (bf, unit)
		local yScale = rangeEllipseYScale(bf)
		local ux, uy = groundPointRaw(bf, unit)
		local best, bestDist = nil, nil

		for _, enemy in ipairs(bf.enemies or {}) do
			if isAliveAfterStored(enemy) and not enemy._tricksterCharm and not enemy._venomMawSwallowed and M.gale_sword.rangedAllowed(bf, unit, enemy) then
				local ex, ey = groundPointRaw(bf, enemy)
				local dx = ex - ux
				local dy = (ey - uy) / yScale
				local dist = dx * dx + dy * dy

				if dist <= M.gale_sword.RADIUS * M.gale_sword.RADIUS and (not bestDist or dist < bestDist) then
					bestDist = dist
					best = enemy
				end
			end
		end

		return best
	end,
	target = function (bf, unit)
		if M.gale_sword.engaged(bf, unit) then
			return nil
		end

		return M.gale_sword.pick(bf, unit)
	end,
	beginBattle = function (bf)
		bf._galeSword = nil

		for _, ally in ipairs(bf.allies or {}) do
			ally._galeSwing = nil
			ally._galeSwordCd = nil
		end

		if not M.gale_sword.owned(bf) then
			return
		end

		bf._galeSword = {
			serial = 0,
			slashes = {}
		}
	end,
	beginSwing = function (bf, unit, target)
		local anim, frame = M.gale_sword.swing(bf, unit)

		unit._galeSwing = {
			target = target,
			anim = anim,
			frame = frame
		}
		unit.anim = unit.anim or {}
		unit.anim.reverse = nil
		unit.anim.t = unit.animAttackOffset or 0
		unit.anim.frame = 1
		unit.anim.name = anim
		unit.anim._desynced = true
		unit._attackFacing = M.ancient_boomerang.bodyPoint(unit) <= M.ancient_boomerang.bodyPoint(target) and 1 or -1
		unit.facing = unit._attackFacing

		return unit._galeSwing
	end,
	launch = function (bf, owner, target)
		if not bf._galeSword then
			return nil
		end

		local state = bf._galeSword
		local buff = tonumber(owner._dmgBuffMul) or 1
		local sx, sy = M.ancient_boomerang.bodyPoint(owner)

		sx = sx + ((owner._attackFacing or owner.facing or 1) < 0 and -M.gale_sword.BLADE or M.gale_sword.BLADE)

		local tx, ty = M.ancient_boomerang.bodyPoint(target)
		local dist = math.sqrt((tx - sx) ^ 2 + (ty - sy) ^ 2)

		state.serial = state.serial + 1

		local slash = {
			t = 0,
			owner = owner,
			target = target,
			damage = math.max(1, math.floor((tonumber(owner.dmg) or 0) * buff * M.gale_sword.ratio(bf) + 0.5)),
			sx = sx,
			sy = sy,
			x = sx,
			y = sy,
			tx = tx,
			ty = ty,
			dirX = dist > 1e-06 and (tx - sx) / dist or 1,
			dirY = dist > 1e-06 and (ty - sy) / dist or 0,
			seed = state.serial * 7 + math.floor(sx),
			source = {
				ranged = true,
				isItemEffect = true,
				itemKey = "GaleSword",
				side = "ally",
				_itemOwner = owner,
				dmg = owner.dmg,
				x = owner.x,
				y = owner.y
			}
		}

		state.slashes[#state.slashes + 1] = slash

		return slash
	end,
	update = function (bf, dt, hitFn)
		if not (bf and bf._galeSword) then
			return
		end

		local state = bf._galeSword

		if bf.mode ~= "battle" then
			state.slashes = {}

			for _, ally in ipairs(bf.allies or {}) do
				ally._galeSwing = nil
			end

			return
		end

		dt = math.max(0, tonumber(dt) or 0)

		local kept = {}

		for _, slash in ipairs(state.slashes) do
			slash.t = slash.t + dt

			if slash.hitT then
				slash.hitT = slash.hitT + dt

				if slash.hitT < M.gale_sword.FADE then
					kept[#kept + 1] = slash
				end
			else
				if isAliveAfterStored(slash.target) then
					slash.tx, slash.ty = M.ancient_boomerang.bodyPoint(slash.target)
				end

				local dx = slash.tx - slash.x
				local dy = slash.ty - slash.y
				local dist = math.sqrt(dx * dx + dy * dy)

				if dist > 1e-06 then
					slash.dirY = dy / dist
					slash.dirX = dx / dist
				end

				if dist > M.gale_sword.SPEED * dt and M.gale_sword.LIFE > slash.t then
					slash.y = slash.y + dy / dist * M.gale_sword.SPEED * dt
					slash.x = slash.x + dx / dist * M.gale_sword.SPEED * dt
				else
					slash.hitT = 0
					slash.y = slash.ty
					slash.x = slash.tx

					if isAliveAfterStored(slash.target) and hitFn and slash.t < M.gale_sword.LIFE then
						local flags = {}

						for key, value in pairs(GALE_HIT_FLAGS) do
							flags[key] = value
						end

						hitFn(slash.target, slash.damage, slash.source, nil, flags)

						slash.hit = true
					end
				end

				kept[#kept + 1] = slash
			end
		end

		state.slashes = kept

		if dt <= 0 then
			return
		end

		local purchase = M.gale_sword.owned(bf)

		for _, ally in ipairs(bf.allies or {}) do
			if ally._galeSwing then
				galeSwingUpdate(bf, ally)
			elseif purchase and M.gale_sword.eligible(ally) then
				ally._galeSwordCd = math.max(0, (tonumber(ally._galeSwordCd) or M.gale_sword.EVERY) - dt)

				if ally._galeSwordCd <= 0 and M.gale_sword.free(ally) and not isAttackBusy(ally) then
					local target = M.gale_sword.target(bf, ally)

					ally._galeSwordCd = target and M.gale_sword.beginSwing(bf, ally, target) and M.gale_sword.EVERY or M.gale_sword.RETRY
				end
			end
		end
	end
}

M.shadow_wing = {
	LAND = 0.4,
	WARN = 1,
	LOOK = "sink",
	LOOKS = {
		sink = {
			{
				sink = "down",
				dur = 0.3
			},
			{
				hidden = true,
				dur = 0.5,
				move = true
			},
			{
				sink = "up",
				dur = 0.32
			}
		}
	},
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "ShadowWing" or tostring(purchase.id) == "83" then
				return purchase
			end
		end
	end,
	count = function (bf)
		local purchase = M.shadow_wing.owned(bf)

		if not purchase then
			return 0
		end

		return math.max(1, math.floor(tonumber(require("src.game.item").levelValue(purchase, "crossCount", (require("src.game.item").getById("83") or purchase).crossCount or 2)) or 2))
	end,
	enemyLanes = function (bf)
		local lanes = {
			[-1] = false,
			[1] = false
		}
		local twinStar = require("src.game.enemy_skills").twin_star_lords

		for _, enemy in ipairs(bf.enemies or {}) do
			if enemy.alive and not enemy.dying and (tonumber(enemy.hp) or 0) > 0 and not enemy._tricksterCharm and not enemy.isCrystalGuardWall then
				local lane = M.stage6_rift.entityLane(bf, enemy)

				if lane == nil or enemy._stage6CrossLane or enemy.starJudgeProjectile or enemy.riftCenterLane or twinStar.matches(enemy) then
					lanes[1] = true
					lanes[-1] = true
				else
					lanes[lane] = true
				end
			end
		end

		return lanes
	end,
	crossers = function (bf, lane)
		local list = {}

		for _, ally in ipairs(bf.allies or {}) do
			if canCrossRift(ally) and M.stage6_rift.entityLane(bf, ally) == lane then
				list[#list + 1] = ally
			end
		end

		table.sort(list, function (a, b)
			return (a.x or 0) > (b.x or 0)
		end)

		for i = #list, M.shadow_wing.count(bf) + 1, -1 do
			list[i] = nil
		end

		return list
	end,
	landing = function (bf, unit, lane)
		local x = tonumber(unit.x) or 0
		local _, cy1 = M.stage6_rift.clampGroundPointToLane(bf, -1, x, 1000000000)
		local _, cy2 = M.stage6_rift.clampGroundPointToLane(bf, 1, x, -1000000000)
		local foot = tonumber(unit.y) or 0

		if bf.entityMarshFootPoint then
			_, foot = bf:entityMarshFootPoint(unit)
		end

		local probe = {
			side = "ally",
			x = x,
			y = (lane > 0 and cy1 - (foot - cy2) or cy2 + cy1 - foot) - (foot - (tonumber(unit.y) or 0))
		}
		local step = lane > 0 and -1 or 1

		for _ = 1, 40 do
			if M.stage6_rift.entityLane(bf, probe) == -lane and not M.stage6_rift.entityStandingOnRift(bf, probe) then
				break
			end

			probe.y = probe.y + step
		end

		local area = bf.area

		if area and tonumber(area.y) then
			probe.y = math.max(area.y, math.min(area.y + (area.h or 0), probe.y))
		end

		return x, probe.y
	end,
	beginBattle = function (bf)
		bf._shadowWing = nil

		for _, ally in ipairs(bf.allies or {}) do
			ally._shadowWingHidden = nil
			ally._shadowWing = nil
		end

		if not M.shadow_wing.owned(bf) then
			return
		end

		bf._shadowWing = {
			seen = {
				[-1] = false,
				[1] = false
			}
		}
	end,
	sinkK = function (unit)
		if not unit or not unit._shadowWing or unit._shadowWing.phase ~= "fly" then
			return 0
		end

		local state = unit._shadowWing
		local air = unit._marshDriveAir
		local seg = (M.shadow_wing.LOOKS[state.look] or {})[state.seg]

		if not seg or not air or not air.shadowWing then
			return 0
		end

		local k = math.max(0, math.min(1, (tonumber(air.t) or 0) / math.max(0.01, tonumber(air.dur) or 1)))

		if seg.sink == "down" then
			return smoothstep(k)
		end

		if seg.sink == "up" then
			return 1 - smoothstep(k)
		end

		return seg.hidden and state.look == "sink" and 1 or 0
	end,
	update = function (bf, dt)
		if not bf or not bf._shadowWing or bf.mode ~= "battle" or not isStage6(bf) then
			return
		end

		dt = math.max(0, tonumber(dt) or 0)

		local state = bf._shadowWing

		for _, ally in ipairs(bf.allies or {}) do
			if ally._shadowWing then
				local wing = ally._shadowWing

				wing.t = wing.t + dt

				if wing.phase == "fly" then
					local air = ally._marshDriveAir

					clearRiftSafeWing(ally)

					if not ally.alive or not not ally.dying then
						ally._shadowWingHidden = nil
						ally._shadowWing = nil
					elseif air and air.shadowWing and air.landed and wing.seg < #(M.shadow_wing.LOOKS[wing.look] or M.shadow_wing.LOOKS.dash) then
						wing.seg = wing.seg + 1

						startMarshLeap(ally, wing)
					elseif not air or air.landed or not air.shadowWing then
						ally._shadowWingHidden = nil
						ally._shadowWing = {
							t = 0,
							phase = "land",
							x = ally.x,
							y = ally.y,
							lane = wing.lane,
							look = wing.look,
							flightT = wing.t,
							fromX = wing.fromX,
							fromY = wing.fromY,
							toX = wing.toX,
							toY = wing.toY,
							bf = bf
						}
						ally.pendingTarget = nil
						ally.target = nil
					end
				elseif wing.phase == "land" and M.shadow_wing.LAND <= wing.t then
					ally._shadowWing = nil
				end
			end
		end

		local lanes = M.shadow_wing.enemyLanes(bf)

		for _, lane in ipairs({
			-1,
			1
		}) do
			if lanes[lane] then
				state.seen[lane] = true
			end
		end

		if state.warn then
			local warn = state.warn

			warn.t = warn.t + dt

			local units = {}

			for _, unit in ipairs(warn.units) do
				if unit._shadowWing and unit._shadowWing.phase == "warn" and unit.alive and not unit.dying and M.gale_sword.free(unit) then
					units[#units + 1] = unit
					unit._shadowWing.t = warn.t
				elseif unit._shadowWing and unit._shadowWing.phase == "warn" then
					unit._shadowWing = nil
				end
			end

			warn.units = units

			if lanes[warn.lane] or not units[1] then
				for _, unit in ipairs(units) do
					unit._shadowWing = nil
				end

				state.warn = nil
			elseif M.shadow_wing.WARN <= warn.t then
				for _, unit in ipairs(units) do
					launchShadowWing(bf, unit, warn.lane)
				end

				state.done = true
				state.warn = nil
			end

			return
		end

		if state.done then
			return
		end

		for _, lane in ipairs({
			-1,
			1
		}) do
			if state.seen[lane] and not lanes[lane] and lanes[-lane] then
				local crossers = M.shadow_wing.crossers(bf, lane)

				if crossers[1] then
					for _, unit in ipairs(crossers) do
						unit._shadowWing = {
							phase = "warn",
							t = 0,
							lane = lane
						}
					end

					state.warn = {
						t = 0,
						lane = lane,
						units = crossers
					}

					return
				end
			end
		end
	end
}

M.rift_star = {
	owned = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "RiftStar" or tostring(purchase.id) == "84" then
				return purchase
			end
		end
	end,
	ratios = function (bf)
		local purchase = M.rift_star.owned(bf)

		if not purchase then
			return 0, 0
		end

		local itemMod = require("src.game.item")
		local def = itemMod.getById("84") or purchase

		return math.max(0, math.min(1, tonumber(itemMod.levelValue(purchase, "allyCut", def.allyCut or 0.25)) or 0)), math.max(0, tonumber(itemMod.levelValue(purchase, "enemyBonus", def.enemyBonus or 0.25)) or 0)
	end,
	leftOut = function (unit)
		return unit.isBoss == true or unit.isFinalBoss == true or unit.finalBoss == true or unit._stage6CrossLane == true or unit.starJudgeProjectile or unit.riftCenterLane or unit._starJudgeScaleAirborne or require("src.game.enemy_skills").twin_star_lords.matches(unit)
	end,
	across = function (bf, a, b)
		if not a or not b or not tonumber(a.x) or not tonumber(b.x) or M.rift_star.leftOut(b) then
			return false
		end

		if a._stage6CrossLane == true or M.stage6_rift.entityStandingOnRift(bf, a) then
			return M.stage6_rift.entityLane(bf, b) ~= nil
		end

		local laneA = M.stage6_rift.entityLane(bf, a)
		local laneB = M.stage6_rift.entityLane(bf, b)

		return laneA ~= nil and laneB ~= nil and laneA ~= laneB
	end,
	reduction = function (bf, target, source, flags)
		if not target or target.side ~= "ally" or not source or source.side ~= "enemy" then
			return 0
		end

		local cut = M.rift_star.ratios(bf)

		if cut <= 0 or not isCleanDamageB(source, flags) or not M.rift_star.across(bf, target, source) then
			return 0
		end

		return cut
	end,
	damage = function (bf, target, dmg, source, flags)
		if not target or target.side ~= "enemy" or not source or source.side ~= "ally" then
			return dmg
		end

		local _, bonus = M.rift_star.ratios(bf)

		if bonus <= 0 or not isCleanDamageB(source, flags) or not M.rift_star.across(bf, source, target) then
			return dmg
		end

		return (tonumber(dmg) or 0) * (1 + bonus)
	end
}

M.rockfall = {
	beginBattle = function (bf)
		bf._rockfall = nil

		for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "Rockfall" then
				local def = require("src.game.item").getById("49")

				bf._rockfall = {
					applied = false,
					count = require("src.game.item").levelValue(purchase, "delayedEnemyCount", def.delayedEnemyCount),
					duration = def.spawnDelaySec,
					minimum = def.minimumEnemyCount
				}

				break
			end
		end
	end,
	applyOpening = function (bf)
		local state = bf._rockfall

		if not state or state.applied or bf.mode ~= "battle" then
			return
		end

		state.applied = true

		local total = 0
		local candidates = {}

		for index, enemy in ipairs(bf.enemies or {}) do
			if enemy._waveSpawnEnemy and enemy.alive and not enemy.dying and not enemy.isSummon and not enemy.isHusk then
				total = total + 1

				if not enemy.isBoss and not enemy.isFinalBoss and not enemy.finalBoss then
					candidates[#candidates + 1] = {
						enemy = enemy,
						index = index
					}
				end
			end
		end

		if total < state.minimum or #candidates == 0 then
			return
		end

		table.sort(candidates, function (a, b)
			if (a.enemy.x or 0) == (b.enemy.x or 0) then
				return a.index < b.index
			end

			return (a.enemy.x or 0) < (b.enemy.x or 0)
		end)

		local chosen = {}

		for i = 1, math.min(state.count, #candidates) do
			chosen[candidates[i].enemy] = true
		end

		state.remaining = state.duration
		state.pending = {}

		for _, enemy in ipairs(bf.enemies) do
			if chosen[enemy] then
				state.pending[#state.pending + 1] = {
					enemy = enemy,
					x = enemy.x,
					y = enemy.y
				}
			end
		end

		for i = #bf.enemies, 1, -1 do
			if chosen[bf.enemies[i]] then
				table.remove(bf.enemies, i)
			end
		end

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "Rockfall", true)
		end
	end,
	hasPending = function (bf)
		return bf._rockfall ~= nil and bf._rockfall.pending ~= nil and #bf._rockfall.pending > 0
	end,
	update = function (bf, dt)
		if not M.rockfall.hasPending(bf) or bf.mode ~= "battle" or bf.gameOver or bf._judgementIntroLockActive then
			return
		end

		local state = bf._rockfall

		state.remaining = state.remaining - math.max(0, tonumber(dt) or 0)

		if state.remaining > 1e-09 then
			return
		end

		for _, entry in ipairs(state.pending) do
			entry.enemy.y = entry.y
			entry.enemy.x = entry.x
			bf.enemies[#bf.enemies + 1] = entry.enemy
		end

		state.pending = nil
	end
}

local NECKLACE_SYMS = {A = true, D = true, H = true, M = true, S = true, W = true}

M.necklace_of_unity = {
	engaged = function (bf, unit, target)
		if not unit or not NECKLACE_SYMS[unit.sym] or unit.side ~= "ally" or not unit.alive or unit.dying or (unit.hp or 0) <= 0 then
			return false
		end

		if unit.isSummon or unit.isClone or unit.isShadowMinion or unit.isFireSpirit or unit.isFlameSpirit or unit.isHusk or unit.isUndyingSoul or unit.isTower or unit.summonOwner or unit.cloneOwner or unit._suppressAttack or unit._succubusCharm or unit._wastelandPiperCharm or unit._oathHelmStone or unit._caveBasiliskPetrified or unit._venomMawSwallowed or unit._venomMawTransition or unit._cosmicPressure or unit._starJudgeScaleAirborne or (unit.stunT or 0) > 0 or (unit.fearT or 0) > 0 or (unit._frostSpikeFreezeT or 0) > 0 then
			return false
		end

		if (unit.pendingTarget or unit.target) ~= target then
			return false
		end

		if not M.stage6_rift.targetAllowed(bf, unit, target) then
			return false
		end

		if unit._bodyColX and target._bodyColX and unit._bodyColX <= target._bodyColX + (target._bodyColW or 0) and target._bodyColX <= unit._bodyColX + (unit._bodyColW or 0) and unit._bodyColY <= target._bodyColY + (target._bodyColH or 0) and target._bodyColY <= unit._bodyColY + (unit._bodyColH or 0) then
			return true
		end

		local ax = unit.x or 0
		local ay = unit.y or 0
		local bx = target.x or 0
		local by = target.y or 0

		if bf.entityGroundPoint then
			ax, ay = bf:entityGroundPoint(unit)
			bx, by = bf:entityGroundPoint(target)
		end

		local dx = bx - ax
		local dy = (by - ay) / math.max(0.1, math.min(1, tonumber(bf.ui and bf.ui.battle and bf.ui.battle.rangeEllipseYScale) or 0.5))
		local range = math.max(0, tonumber(unit.distance) or 0)

		return dx * dx + dy * dy <= range * range
	end,
	bonus = function (bf, target)
		if not bf or bf.mode ~= "battle" or bf.gameOver or not target or not target.alive or target.dying or (target.hp or 0) <= 0 then
			return 0, 0
		end

		local purchase = nil

		for _, bought in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if bought.key == "NecklaceOfUnity" then
				purchase = bought

				break
			end
		end

		if not purchase then
			return 0, 0
		end

		local seen = {}
		local count = 0

		for _, ally in ipairs(bf.allies or {}) do
			if not seen[ally.sym] and M.necklace_of_unity.engaged(bf, ally, target) then
				count = count + 1
				seen[ally.sym] = true
			end
		end

		return math.max(0, math.min(3, count - 1)) * require("src.game.item").levelValue(purchase, "damagePerType", purchase.damagePerType or 0.08), count
	end,
	modifyDamage = function (bf, target, dmg)
		return (tonumber(dmg) or 0) * (1 + M.necklace_of_unity.bonus(bf, target))
	end
}

M.wave_push = {
	WINDOW = 2,
	SKILLS = {
		triple_tide = true,
		wild_stampede = true
	},
	limited = function (unit)
		local skill = unit and unit.skill

		return skill ~= nil and M.wave_push.SKILLS[skill._skillDataId] == true
	end,
	take = function (bf, unit, enemy)
		if not enemy or not M.wave_push.limited(unit) then
			return true
		end

		local now = waveTimeAccA(bf)

		if now < (tonumber(enemy._wavePushUntil) or -math.huge) then
			return false
		end

		enemy._wavePushUntil = now + M.wave_push.WINDOW

		return true
	end
}

do

local watchtowerImageData = nil

local function getWatchtowerImageData()
	if not watchtowerImageData then
		watchtowerImageData = love.image.newImageData("src/sprites/background/mainbackground/Watchtower.png")
	end

	return watchtowerImageData
end

M.wooden_watchtower = {
	key = "WoodenWatchtower",
	seatMarker = {
		x = 24.5,
		y = 48
	},
	item = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == M.wooden_watchtower.key then
				return purchase
			end
		end
	end,
	eligible = function (unit)
		if not unit or unit.isSummon or unit.isClone or unit.isShadowMinion or unit.isFireSpirit or unit.isUndyingSoul or unit.isTower then
			return false
		end

		if require("src.game.unit_abilities").cavalry_attack.isRanged(unit) then
			return true
		end

		local role = unit.role or unit.stats and unit.stats.role or unit.base and unit.base.role

		if role then
			return role == "archer" or role == "mage" or role == "ranged"
		end

		local sub = unit.subclass or unit.subclassName or unit.subclassKey

		return (unit.sym == "A" or sub == "M" or sub == "Joker" or sub == "J") and require("src.game.combat").dust_cloak.baseRange(unit) >= 100
	end,
	mounted = function (unit)
		local tower = unit and unit._watchtower

		return unit and unit._watchtower and tower.owner == unit and not tower.destroyed and (tower.hp or 0) > 0 or false
	end,
	rect = function (bf, areaArg)
		local area = areaArg or bf and bf.area

		if not M.wooden_watchtower.item(bf) or not area then
			return
		end

		local scale = math.max(1, math.floor((tonumber(bf.ui and bf.ui.battle and bf.ui.battle.allySize32) or 64) / 32))
		local minX, maxX, minY, maxY = nil, nil, nil, nil

		if bf.getRosterClamp then
			minX, maxX, minY, maxY = bf:getRosterClamp(area)
		end

		maxY = maxY or area.y + area.h * 0.85

		local cx = math.floor(math.max(minX, math.min(math.max(math.max(area.x + 26 * scale, minX or area.x), math.min(area.x + area.w - 26 * scale, maxX or area.x + area.w)), area.x + area.w * 0.2)) + 0.5) -- [?]
		local footY = math.floor((minY or area.y + area.h * 0.5) + 12 * scale + 0.5)
		local centerY = footY - 12 * scale

		if M.stage6_rift.blocksWorldPoint(bf, cx, footY) then
			cx, footY = M.placement_area.clampPoint(bf, cx, footY, 0, 0)
			centerY = footY - 12 * scale
		end

		return {
			x = cx - 25 * scale,
			y = footY - 70 * scale,
			w = 50 * scale,
			h = 70 * scale,
			cx = cx,
			footY = footY,
			centerY = centerY,
			scale = scale,
			minX = minX,
			maxX = maxX,
			minY = minY,
			maxY = maxY
		}
	end,
	contains = function (bf, px, py, area)
		local rect = M.wooden_watchtower.rect(bf, area)

		return rect and rect.x <= px and px <= rect.x + rect.w and py >= rect.y + 10 * rect.scale and py < rect.y + rect.h * 0.6 or false
	end,
	visualY = function (unit, y)
		return (y or unit and unit.y or 0) - (unit and unit._watchtowerSeatLift or 0) - (unit and unit._held and unit.lift and math.floor((unit.lift.offset or 0) + 0.5) or 0)
	end,
	canBoard = function (bf, unit)
		if not bf or bf.mode == "battle" or not M.wooden_watchtower.item(bf) or not M.wooden_watchtower.eligible(unit) then
			return false
		end

		local found = false

		for _, rosterUnit in ipairs(bf.rosterUnits or {}) do
			if rosterUnit == unit then
				found = true
			end

			if rosterUnit ~= unit and rosterUnit._watchtowerSeated then
				return false
			end
		end

		return found
	end,
	frameBox = function (bf, unit, asset, px, py, size)
		local oldX, oldY = unit.x, unit.y -- [?]

		unit.y = py
		unit.x = px

		local a, b, c = require("src.ui.widgets").sprite_anchor.allyTransform(unit, asset, size, bf and bf.ui and bf.ui.battle)

		unit.y = oldY
		unit.x = oldX

		return a, b, c
	end,
	dragRegion = function (bf, unit, px, py, area)
		if not M.wooden_watchtower.canBoard(bf, unit) then
			return false
		end

		local rect = M.wooden_watchtower.rect(bf, area)

		if not rect then
			return false
		end

		local vy = M.wooden_watchtower.visualY(unit, py)
		local left, top, w, h = nil, nil, nil, nil
		local asset = bf.getUnitAssetForAlly and bf:getUnitAssetForAlly(unit)

		if not asset then
			w = 32 * rect.scale
			h = 32 * rect.scale
			top = vy - 16 * rect.scale
			left = px - 16 * rect.scale
		else
			local factor

			left, top, factor = M.wooden_watchtower.frameBox(bf, unit, asset, px, vy, 32 * rect.scale)
			h = (asset.frameH or 32) * factor
			w = (asset.frameW or 32) * factor
		end

		return rect.x <= left + w and left <= rect.x + rect.w and rect.y <= top + h and top <= rect.footY
	end,
	overlaps = function (bf, unit, px, py, area)
		if not unit then
			return false
		end

		if not M.wooden_watchtower.dragRegion(bf, unit, px or unit.x or 0, py or unit.y or 0, area) then
			return false
		end

		local rect = M.wooden_watchtower.rect(bf, area)
		local asset = bf.getUnitAssetForAlly and bf:getUnitAssetForAlly(unit)
		local animName = unit.anim and unit.anim.name or "idle"
		local quad = nil

		if asset and asset.quads and asset.quads[animName] and asset.quads[animName][unit.anim and unit.anim.frame or 1] then
			quad = asset.quads[animName][unit.anim and unit.anim.frame or 1]
		elseif asset and asset.quads and asset.quads.idle then
			quad = asset.quads.idle[1]
		end

		if not quad or not asset.imageData then
			return M.wooden_watchtower.contains(bf, px, M.wooden_watchtower.visualY(unit, py), area)
		end

		local img = getWatchtowerImageData()
		local vx, vy, vw, vh = quad:getViewport()
		local fx, fy, fs = M.wooden_watchtower.frameBox(bf, unit, asset, px, M.wooden_watchtower.visualY(unit, py), 32 * rect.scale)
		local left = math.max(fx, rect.x)
		local right = math.min(fx + vw * fs, rect.x + rect.w)
		local bottom = rect.h * 0.6

		for py2 = math.max(fy, rect.y), math.min(fy + vh * fs, rect.y + bottom) - 1 do
			for px2 = left, right - 1 do
				local _, _, _, towerAlpha = img:getPixel(math.floor((px2 - rect.x) / rect.scale), math.floor((py2 - rect.y) / rect.scale))

				if towerAlpha > 0.01 then
					local col = math.floor((px2 - fx) / fs)
					local row = math.floor((py2 - fy) / fs)

					if (unit.facing or 1) < 0 then
						col = vw - 1 - col
					end

					local _, _, _, alpha = asset.imageData:getPixel(vx + col, vy + row)

					if alpha > 0.01 then
						return true
					end
				end
			end
		end

		return false
	end,
	unboard = function (bf, unit)
		if not bf or bf.mode == "battle" or not unit then
			return false
		end

		unit._watchtowerSeatLift = nil
		unit._watchtowerSeated = nil

		return true
	end,
	board = function (bf, unit, px, py, area)
		if not M.wooden_watchtower.canBoard(bf, unit) then
			return false
		end

		local asset = bf.getUnitAssetForAlly and bf:getUnitAssetForAlly(unit)

		if asset and asset.imageData then
			if not M.wooden_watchtower.overlaps(bf, unit, nil, nil, area) then
				return false
			end
		elseif not M.wooden_watchtower.contains(bf, px, py, area) then
			return false
		end

		unit._watchtowerSeated = true
		unit.lift = nil
		unit._held = false

		M.wooden_watchtower.update(bf, 0, area)

		return true
	end,
	footOffset = function (bf, unit, asset, size)
		local anchor = require("src.ui.widgets").sprite_anchor
		local footX = anchor.idleFootX(asset)

		if not anchor.idleFootScan(asset) or not footX then
			return nil
		end

		local fx, fy, fs = M.wooden_watchtower.frameBox(bf, unit, asset, 0, 0, size)

		if (tonumber(unit.facing) or 1) < 0 then
			footX = (tonumber(asset.frameW) or 32) - footX
		end

		return fx + footX * fs, fy + (anchor.row + 1) * fs
	end,
	anchor = function (bf, unit, rect)
		if not unit or not rect then
			return
		end

		local offX = 0
		local lift = rect.scale * 32 * 0.375
		local size = 32 * rect.scale -- [?]
		local fx, fy = nil, nil
		local asset = bf.getUnitAssetForAlly and bf:getUnitAssetForAlly(unit)

		if asset then
			fx, fy = M.wooden_watchtower.footOffset(bf, unit, asset, size)
		end

		if fx then
			lift = fy
			offX = fx
		elseif bf.entitySpriteBoundsWorld then
			local bx, by, bw, bh = bf:entitySpriteBoundsWorld(unit, size, true)

			if bx and by and bw and bh then
				lift = by + bh - (unit.y or 0)
				offX = bx + bw * 0.5 - (unit.x or 0)
			end
		end

		unit.x = math.floor(rect.x + M.wooden_watchtower.seatMarker.x * rect.scale - offX + 0.5)
		unit.y = math.floor(rect.footY - lift + 0.5)
		unit._watchtowerSeatLift = rect.footY - (rect.y + M.wooden_watchtower.seatMarker.y * rect.scale)

		if M.wooden_watchtower.mounted(unit) then
			unit._watchtower.rect = rect
		end

		unit._stage6RiftPlacementSafeY = nil
		unit._stage6RiftPlacementSafeX = nil
		unit._posLerp = nil
		unit._kb = nil

		if unit.promoteVis then
			unit.promoteVis.prevY = unit.y
			unit.promoteVis.prevX = unit.x
		end
	end,
	attackPoint = function (unit)
		if not (M.wooden_watchtower.mounted(unit) and unit._watchtower.rect) then
			return
		end

		local rect = unit._watchtower.rect
		local img = getWatchtowerImageData()
		local bestX, bestY, bestDist = nil, nil, nil
		local maxRow = img:getHeight() * 0.9

		for row = 0, math.floor(maxRow) - 1 do
			for col = 0, img:getWidth() - 1 do
				local _, _, _, alpha = img:getPixel(col, row)

				if alpha > 0.05 then
					local dist = (col + 0.5 - M.wooden_watchtower.seatMarker.x) ^ 2 + (row + 0.5 - M.wooden_watchtower.seatMarker.y) ^ 2

					if not bestDist or dist < bestDist then
						bestDist = dist
						bestY = row
						bestX = col
					end
				end
			end
		end

		if bestX then
			return rect.x + (bestX + 0.5) * rect.scale, rect.y + (bestY + 0.5) * rect.scale
		end
	end,
	updateCollider = function (bf, unit, area)
		local rect = M.wooden_watchtower.rect(bf, area)

		if not rect then
			return
		end

		unit.colH = 53 * rect.scale
		unit.colW = 44 * rect.scale
		unit.colY = rect.y + 10 * rect.scale
		unit.colX = rect.x + 3 * rect.scale
		unit._bodyColY = rect.y + 40 * rect.scale
		unit._bodyColX = rect.x + 3 * rect.scale
		unit._bodyColH = 23 * rect.scale
		unit._bodyColW = 44 * rect.scale
		unit._visWidth = unit._bodyColW
		unit._visCenterYOff = rect.footY - 20 * rect.scale - unit.y
		unit._visCenterXOff = rect.cx - unit.x
	end,
	projectileHit = function (proj, asset, unit)
		if not (unit and unit._watchtower and unit._watchtower.rect) then
			return false
		end

		local rect = unit._watchtower.rect
		local img = getWatchtowerImageData()
		local quad = asset and asset.quads and asset.quads[proj.frame or 1]

		if not asset or not asset.imageData or not quad then
			local px = math.floor(((proj.x or 0) - rect.x) / rect.scale)
			local py = math.floor(((proj.y or 0) - rect.y) / rect.scale)

			if px < 0 or py < 0 or img:getWidth() <= px or math.floor(img:getHeight() * 0.9) <= py then
				return false
			end

			local _, _, _, alpha = img:getPixel(px, py)

			return alpha > 0.05
		end

		local vx, vy, vw, vh = quad:getViewport()
		local pscale = tonumber(proj.scale) or 2
		local cos = math.cos(proj.rot or 0)
		local sin = math.sin(proj.rot or 0)

		for row = 0, vh - 1 do
			for col = 0, vw - 1 do
				local _, _, _, alpha = asset.imageData:getPixel(vx + col, vy + row)

				if alpha > 0.05 then
					local ox = (col + 0.5 - vw * 0.5) * pscale
					local oy = (row + 0.5 - vh * 0.5) * pscale
					local wx = math.floor(((proj.x or 0) + ox * cos - oy * sin - rect.x) / rect.scale)
					local wy = math.floor(((proj.y or 0) + ox * sin + oy * cos - rect.y) / rect.scale)

					if wx >= 0 and wy >= 0 and wx < img:getWidth() and wy < math.floor(img:getHeight() * 0.9) then
						local _, _, _, towerAlpha = img:getPixel(wx, wy)

						if towerAlpha > 0.05 then
							return true, (proj.x or 0) + ox * cos - oy * sin, (proj.y or 0) + ox * sin + oy * cos -- [?]
						end
					end
				end
			end
		end

		return false
	end,
	laserHit = function (laser, unit)
		if not (unit and unit._watchtower and unit._watchtower.rect) then
			return
		end

		local rect = unit._watchtower.rect
		local img = getWatchtowerImageData()
		local startX = laser.startX or laser.x or 0
		local startY = laser.startY or laser.y or 0
		local dx = (laser.x or startX) - startX
		local dy = (laser.y or startY) - startY
		local len = math.sqrt(dx * dx + dy * dy)

		if len < 0.001 then
			return
		end

		for t = math.max(0, laser.minHitTravel or 0), len do
			local wx = math.floor((startX + dx * t / len - rect.x) / rect.scale)
			local wy = math.floor((startY + dy * t / len - rect.y) / rect.scale)

			if wx >= 0 and wy >= 0 and wx < img:getWidth() and wy < math.floor(img:getHeight() * 0.9) then
				local _, _, _, alpha = img:getPixel(wx, wy)

				if alpha > 0.05 then
					return startX + dx * t / len, startY + dy * t / len -- [?]
				end
			end
		end
	end,
	beginBattle = function (bf)
		bf._woodenWatchtower = nil

		if not M.wooden_watchtower.item(bf) then
			return
		end

		local tower = {
			maxhp = 0,
			hp = 0,
			destroyed = false,
			ui = bf.ui
		}

		bf._woodenWatchtower = tower

		for _, ally in ipairs(bf.allies or {}) do
			local rosterUnit = bf.rosterUnits and bf.rosterUnits[ally.rosterIndex]

			if rosterUnit and rosterUnit._watchtowerSeated and M.wooden_watchtower.eligible(ally) and isAliveLoose(ally) then
				local item = M.wooden_watchtower.item(bf)

				tower.owner = ally
				tower.hp = math.max(1, (tonumber(ally.maxhp) or 1) * 0.6)
				tower.maxhp = tower.hp
				tower.range = require("src.game.item").levelValue(item, "rangeBonus", item.rangeBonus or 100)
				ally._watchtower = tower
				ally.distance = (tonumber(ally.distance) or 50) + tower.range

				M.wooden_watchtower.anchor(bf, ally, M.wooden_watchtower.rect(bf))

				break
			end
		end
	end,
	destroy = function (unit, silent)
		if not M.wooden_watchtower.mounted(unit) then
			return false
		end

		local tower = unit._watchtower

		tower.breakT = 0.4
		tower.hp = 0
		tower.destroyed = true

		if not silent then
			require("src.audio.procedural_audio").playWatchtowerCollapse(tower.ui)
		end

		local range = tower.range or 100

		unit.distance = math.max(0, (tonumber(unit.distance) or range) - range)
		unit._watchtower = nil
		unit._watchtowerSeatLift = nil

		return true
	end,
	absorb = function (unit, dmg, attacker, flags)
		local amount = math.max(0, tonumber(dmg) or 0)

		if not M.wooden_watchtower.mounted(unit) or attacker == unit or flags and (flags.hpCost or flags.hpLoss or flags.healthCost or flags.selfDamage or flags.battlefieldLock) then
			return amount, 0
		end

		local tower = unit._watchtower
		local absorbed = math.min(amount, tower.hp)

		if absorbed > 0 then
			tower.hitT = 0.18
		end

		if tower.hp > absorbed then
			tower.hp = tower.hp - absorbed
		else
			M.wooden_watchtower.destroy(unit)
		end

		return amount - absorbed, absorbed
	end,
	specialTarget = function (unit, cause)
		if not M.wooden_watchtower.mounted(unit) then
			return false
		end

		unit._watchtower.lastCause = cause

		return M.wooden_watchtower.destroy(unit)
	end,
	targets = function (enemy, candidates, predFn, bf)
		if not enemy or enemy.side ~= "enemy" then
			return candidates
		end

		if not require("src.game.combat").decoy_dummy.canTarget(enemy) then
			local filtered = nil

			for i, cand in ipairs(candidates or {}) do
				if cand.isDecoyDummy then
					if not filtered then
						filtered = {}

						for j = 1, i - 1 do
							filtered[#filtered + 1] = candidates[j]
						end
					end
				elseif filtered then
					filtered[#filtered + 1] = cand
				end
			end

			candidates = filtered or candidates
		end

		local dummy = require("src.game.combat").decoy_dummy.target(bf, enemy)

		if dummy and (not predFn or predFn(dummy)) then
			return {
				dummy
			}
		end

		local anyMounted = false

		for _, cand in ipairs(candidates or {}) do
			if M.wooden_watchtower.mounted(cand) then
				anyMounted = true

				break
			end
		end

		if not anyMounted then
			return candidates
		end

		local mountedList = {}
		local unmountedList = {}

		for _, cand in ipairs(candidates or {}) do
			if isAliveLoose(cand) and not cand.isUndyingSoul and not cand._venomMawSwallowed and not cand._wastelandPiperCharm and (not predFn or predFn(cand)) then
				local list = M.wooden_watchtower.mounted(cand) and mountedList or unmountedList

				list[#list + 1] = cand
			end
		end

		for _, ally in ipairs(bf and bf.allies or candidates or {}) do
			if isAliveLoose(ally) and not M.wooden_watchtower.mounted(ally) and not ally.isUndyingSoul and not ally._venomMawSwallowed and not ally._wastelandPiperCharm and (not ally.isDecoyDummy or require("src.game.combat").decoy_dummy.canTarget(enemy)) then
				return unmountedList
			end
		end

		return mountedList
	end,
	update = function (bf, dt, area)
		if not bf then
			return
		end

		local rect = M.wooden_watchtower.rect(bf, area)

		if bf.mode ~= "battle" then
			for _, rosterUnit in ipairs(bf.rosterUnits or {}) do
				if rosterUnit._watchtowerSeated then
					if rect and M.wooden_watchtower.eligible(rosterUnit) and not rosterUnit._held then
						M.wooden_watchtower.anchor(bf, rosterUnit, rect)
					elseif not rect or not M.wooden_watchtower.eligible(rosterUnit) then
						M.wooden_watchtower.unboard(bf, rosterUnit)
					end
				else
					rosterUnit._watchtowerSeatLift = nil
				end
			end
		else
			if not bf._woodenWatchtower then
				return
			end

			local tower = bf._woodenWatchtower

			tower.hitT = math.max(0, (tower.hitT or 0) - dt)
			tower.breakT = math.max(0, (tower.breakT or 0) - dt)

			if tower.owner and M.wooden_watchtower.mounted(tower.owner) then
				for _, enemy in ipairs(bf.enemies or {}) do
					if enemy.pendingTarget == tower.owner and #M.wooden_watchtower.targets(enemy, {
						tower.owner
					}, nil, bf) == 0 then
						enemy.shotPending = false
						enemy.pendingTarget = nil
					end
				end

				if not isAliveLoose(tower.owner) then
					M.wooden_watchtower.destroy(tower.owner)
				elseif rect then
					M.wooden_watchtower.anchor(bf, tower.owner, rect)
				end
			end
		end
	end,
	endBattle = function (bf)
		if bf._woodenWatchtower and bf._woodenWatchtower.owner then
			M.wooden_watchtower.destroy(bf._woodenWatchtower.owner, true)
		end

		bf._woodenWatchtower = nil
	end,
	applyStatPreview = function (stats, unit, bf)
		if stats and unit and unit._watchtowerSeated and M.wooden_watchtower.item(bf) and bf.mode ~= "battle" then
			stats.distance = (stats.distance or 0) + require("src.game.item").levelValue(M.wooden_watchtower.item(bf), "rangeBonus", M.wooden_watchtower.item(bf).rangeBonus or 100)
		end
	end
}

end

do

local function subclassLookup(map, unit)
	for _, key in ipairs({
		unit and unit.subclassName,
		unit and unit.subclass,
		unit and unit.subclassKey
	}) do
		if key and map[key] then
			return map[key]
		end
	end

	return 0 -- [?]
end

local camelSheetCache = nil
local camelGeoCache = {}

M.wasteland_camel = {
	KEY = "WastelandCamel",
	HOP = 0.25,
	LEG = 4,
	FRAME = 32,
	SHEET = "src/sprites/units/Summons/Camel.png",
	SEAT_SHIFT = {
		["운디네"] = 2,
		["수정술사"] = 2,
		["대사제"] = 2,
		["치유술사"] = 1,
		["랜스마스터"] = 2,
		["발키리"] = 2,
		["랜서"] = 2,
		["망령병"] = 2,
		["처형자"] = 2,
		["글래디에이터"] = 2,
		["투기 창병"] = 2,
		["스파르타"] = 2,
		["고대 창병"] = 2,
		["창투사"] = 1,
		["이클립스"] = 2,
		["은빛사수"] = 2,
		["레이븐"] = 2,
		["철퇴병"] = 1,
		["심연술사"] = -1,
		["빙결여제"] = 2,
		["워록"] = 1,
		["흑마법사"] = 1,
		["샐러맨더"] = 2
	},
	SEAT_DROP = {
		["도미니온"] = 3,
		["세라프"] = 3,
		["파멸의 천사"] = 3
	},
	seatDrop = function (unit)
		return subclassLookup(M.wasteland_camel.SEAT_DROP, unit)
	end,
	seatShift = function (unit)
		for _, key in ipairs({
			unit and unit.subclassName,
			unit and unit.subclass,
			unit and unit.subclassKey
		}) do
			if key and M.wasteland_camel.SEAT_SHIFT[key] then
				return M.wasteland_camel.SEAT_SHIFT[key]
			end
		end

		return 0
	end,
	ANIMS = {
		idle = {
			loop = true,
			row = 1,
			speed = 0.19,
			frames = 4
		},
		walk = {
			loop = true,
			row = 2,
			speed = 0.13,
			frames = 5
		},
		death = {
			row = 3,
			speed = 0.19,
			frames = 4
		}
	},
	sheetData = function ()
		if camelSheetCache == nil then
			camelSheetCache = false

			local ok, data = pcall(love.image.newImageData, M.wasteland_camel.SHEET)

			if not ok then
				ok, data = pcall(function ()
					local file = assert(io.open(assert(package.searchpath("src.game.combat", package.path)):gsub("src.game.combat%.lua$", "") .. M.wasteland_camel.SHEET, "rb"))
					local bytes = file:read("*a")

					file:close()

					return love.image.newImageData(love.filesystem.newFileData(bytes, "Camel.png"))
				end)
			end

			if ok then
				camelSheetCache = data
			end
		end

		return camelSheetCache or nil
	end,
	item = function (bf)
		for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == M.wasteland_camel.KEY or tostring(purchase.id) == "66" then
				return purchase
			end
		end
	end,
	values = function (bf)
		local purchase = M.wasteland_camel.item(bf)

		if not purchase then
			return 0, 0, 0
		end

		local itemMod = require("src.game.item")
		local def = itemMod.getById("66") or purchase

		return math.max(0, tonumber(itemMod.levelValue(purchase, "speedBonus", def.speedBonus or 0.6)) or 0.6), math.max(0, tonumber(itemMod.levelValue(purchase, "atkBonus", def.atkBonus or 0.25)) or 0.25), math.max(0.01, tonumber(itemMod.levelValue(purchase, "camelHpRatio", def.camelHpRatio or 1)) or 1)
	end,
	eligible = function (unit)
		if not unit or unit.side == "enemy" or unit.isSummon or unit.isClone or unit.isMirror or unit.isShadowMinion or unit.isFireSpirit or unit.isUndyingSoul or unit.isTower or unit.isWoodenWatchtower or unit.isDecoyDummy or unit.isGuardianGolem or unit.isSoulSplit or unit._watchtowerSeated or unit._camelProxy then
			return false
		end

		if type(unit.sym) == "string" and unit.sym:find("ENEMY_", 1, true) == 1 then
			return false
		end

		return unit.sym ~= "H" and unit.role ~= "cavalry"
	end,
	riding = function (unit)
		local camel = unit and unit._camel

		return camel and camel.owner == unit and not camel.down or false
	end,
	seatLift = function (unit)
		return M.wasteland_camel.riding(unit) and (tonumber(unit._watchtowerSeatLift) or 0) or 0
	end,
	rides = function (bf, unit)
		if M.wasteland_camel.riding(unit) then
			return true
		end

		local rosterUnit = unit and bf and bf.rosterUnits and unit.rosterIndex and bf.rosterUnits[unit.rosterIndex]

		return (unit and unit._camelSeated or rosterUnit and rosterUnit._camelSeated) and M.wasteland_camel.item(bf) ~= nil or false
	end,
	drawSize = camelDrawSize,
	frameGeometry = function (animName, frame)
		local key = (M.wasteland_camel.ANIMS[animName] and animName or "idle") .. math.max(1, math.min((M.wasteland_camel.ANIMS[animName] or M.wasteland_camel.ANIMS.idle).frames, math.floor(tonumber(frame) or 1)))

		if camelGeoCache[key] then
			return camelGeoCache[key]
		end

		local def = M.wasteland_camel.ANIMS[animName] or M.wasteland_camel.ANIMS.idle
		local geo = {
			frontL = 14,
			right = 28,
			left = 6,
			ground = 31,
			frontR = 19,
			top = 15,
			seatRow = 19,
			seatX = 14,
			anim = animName,
			frame = frame,
			row = def.row
		}
		local sheet = love and love.image and M.wasteland_camel.sheetData()

		if sheet then
			local size = M.wasteland_camel.FRAME
			local frameX = (frame - 1) * size
			local frameY = (def.row - 1) * size
			local tops = {}
			local minRow = size
			local maxCol = -1
			local minCol = size
			local maxRow = -1

			for col = 0, size - 1 do
				for row = 0, size - 1 do
					local _, _, _, alpha = sheet:getPixel(frameX + col, frameY + row)

					if alpha > 0.05 then
						if not tops[col] then
							tops[col] = row
						end

						minRow = math.min(minRow, row)
						maxCol = math.max(maxCol, col)
						minCol = math.min(minCol, col)
						maxRow = math.max(maxRow, row)
					end
				end
			end

			local plateaus = {}
			local col = 0

			while size > col do
				if tops[col] then
					local runEnd = col

					while size > runEnd + 1 and tops[runEnd + 1] == tops[col] do
						runEnd = runEnd + 1
					end

					local nextTop = tops[runEnd + 1]

					if tops[col - 1] and nextTop and tops[col] < tops[col - 1] and tops[col] < nextTop then
						plateaus[#plateaus + 1] = {
							a = col,
							b = runEnd
						}
					end

					col = runEnd + 1
				else
					col = col + 1
				end
			end

			local second = plateaus[2]

			if plateaus[1] and second then
				local seatRow = -1
				local seatFirst, seatLast = nil, nil

				for c = plateaus[1].b + 1, second.a - 1 do
					if tops[c] and seatRow < tops[c] then
						seatLast = c
						seatFirst = c
						seatRow = tops[c]
					elseif tops[c] and tops[c] == seatRow then
						seatLast = c
					end
				end

				if seatFirst then
					local frontR = second.b

					while size > frontR + 1 and tops[frontR + 1] and tops[frontR] <= tops[frontR + 1] do
						frontR = frontR + 1
					end

					geo.frontR = frontR
					geo.frontL = seatLast
					geo.seatRow = seatRow
					geo.seatX = (seatFirst + seatLast + 1) * 0.5
				end
			end

			if maxRow >= 0 then
				geo.top = minRow
				geo.right = maxCol
				geo.left = minCol
				geo.ground = maxRow + 1
			end
		end

		camelGeoCache[key] = geo

		return geo
	end,
	riderLegs = function (asset, centreHint)
		if not (asset and asset.imageData and asset.quads and asset.quads.idle and asset.quads.idle[1]) then
			return nil
		end

		asset._camelLegs = asset._camelLegs or {}

		local key = math.floor((tonumber(centreHint) or -1) + 0.5)

		if asset._camelLegs[key] ~= nil then
			return asset._camelLegs[key] or nil
		end

		local quad = asset.quads.idle[1]
		local vx, vy, vw, vh = quad:getViewport()
		local imageData = asset.imageData

		local function pixelAt(cx, cy)
			if cx < 0 or cy < 0 or vw <= cx or vh <= cy then
				return false
			end

			local _, _, _, alpha = imageData:getPixel(vx + cx, vy + cy)

			return alpha > 0
		end

		local bottom, top = nil, nil

		for row = vh - 1, 0, -1 do
			for col = 0, vw - 1 do
				if pixelAt(col, row) then
					bottom = bottom or row
					top = row

					break
				end
			end
		end

		if not bottom then
			asset._camelLegs[key] = false

			return nil
		end

		local centre = nil

		if key < 0 then
			local left, right = nil, nil

			for col = 0, vw - 1 do
				if pixelAt(col, bottom) then
					left = left or col
					right = col
				end
			end

			centre = math.floor((left + right) * 0.5 + 0.5)
		else
			centre = key
		end

		local function hasGap(row)
			for dx = centre - 2, centre + 2 do
				if not pixelAt(dx, row) then
					local leftFound = false
					local rightFound = false

					for step = 1, 6 do
						if pixelAt(dx - step, row) then
							leftFound = true
						end

						if pixelAt(dx + step, row) then
							rightFound = true
						end
					end

					if leftFound and rightFound then
						return true
					end
				end
			end

			return false
		end

		local len = 0

		for row = bottom, math.max(top, bottom - 20), -1 do
			if not hasGap(row) then
				break
			end

			len = bottom - row + 1
		end

		local cols = {}

		for row = bottom - math.max(M.wasteland_camel.LEG, math.min(len, math.floor((bottom - top + 1) * 0.45))) + 1, bottom do
			for col = 0, vw - 1 do
				if pixelAt(col, row) then
					cols[col] = true
				end
			end
		end

		local result = {
			bottom = bottom,
			len = len,
			cols = cols,
			w = vw,
			centre = centre
		}

		asset._camelLegs[key] = result

		return result
	end,
	BODY = {
		3,
		4,
		5,
		6
	},
	FLOATING = {
		S = {
			["레버넌트 (Revenant)"] = true,
			Revenant = true,
			["레버넌트"] = true
		}
	},
	floats = function (unit)
		if not (unit and M.wasteland_camel.FLOATING[unit.sym]) then
			return false
		end

		local set = M.wasteland_camel.FLOATING[unit.sym]

		for _, key in ipairs({
			unit.subclassName,
			unit.subclass,
			unit.subclassKey
		}) do
			if key and set[key] then
				return true
			end
		end

		return false
	end,
	torsoBob = function (asset, masks)
		masks = masks or buildBodyMasks(asset)

		local base = masks[1]
		local footX = require("src.ui.widgets").sprite_anchor.idleFootX(asset) or base.w * 0.5
		local colMin = math.max(0, math.floor(footX - 4))
		local colMax = math.min(base.w - 1, math.floor(footX + 3))
		local shifts = {}
		local any = false

		for i, mask in ipairs(masks) do
			local bestShift, bestCount = nil, nil

			for shift = -5, 5 do
				local count = 0

				for row = math.max(0, -shift), math.min(mask.h, base.h - shift) - 1 do
					for col = colMin, colMax do
						if mask[row * mask.w + col] and base[(row + shift) * base.w + col] then
							count = count + 1
						end
					end
				end

				if not bestCount or bestCount < count or count == bestCount and math.abs(shift) < math.abs(bestShift) then
					bestCount = count
					bestShift = shift
				end
			end

			shifts[i] = -bestShift

			if bestShift ~= 0 then
				any = true
			end
		end

		return any and shifts or false
	end,
	riderBob = function (asset, isFloat)
		if not asset or not asset.imageData or not asset.quads or not asset.quads.idle or not (asset.quads.idle[1] and asset.quads.idle[2]) then
			return false
		end

		if isFloat then
			if asset._camelBobFloat == nil then
				asset._camelBobFloat = M.wasteland_camel.torsoBob(asset)
			end

			return asset._camelBobFloat
		end

		if asset._camelBob ~= nil then
			return asset._camelBob
		end

		local masks = buildBodyMasks(asset)

		local function lowestRow(mask, need)
			for row = mask.h - 1, 0, -1 do
				local count = 0

				for col = 0, mask.w - 1 do
					if mask[row * mask.w + col] then
						count = count + 1
					end
				end

				if need <= count then
					return row
				end
			end

			return -1
		end

		local differs = false

		for _, need in ipairs(M.wasteland_camel.BODY) do
			local first = lowestRow(masks[1], need)

			for i = 2, #masks do
				if lowestRow(masks[i], need) ~= first then
					differs = true
				end
			end
		end

		asset._camelBob = differs and M.wasteland_camel.torsoBob(asset, masks) or false

		return asset._camelBob
	end,
	riderBobOf = function (bf, unit)
		local asset = bf and bf.getUnitAssetForAlly and bf:getUnitAssetForAlly(unit)

		return asset and M.wasteland_camel.riderBob(asset, M.wasteland_camel.floats(unit)) or false
	end,
	bobLift = function (bf, unit, scale)
		if not unit or not unit.anim or unit.anim.name ~= "idle" then
			return 0
		end

		local bob = M.wasteland_camel.riderBobOf(bf, unit)
		local lift = bob and bob[unit.anim.frame or 1]

		if not lift or lift == 0 then
			return 0
		end

		return math.floor(lift * (tonumber(scale) or 1) + 0.5)
	end,
	frameOf = function (state)
		local name = state and M.wasteland_camel.ANIMS[state.anim] and state.anim or "idle"
		local def = M.wasteland_camel.ANIMS[name]
		local idx = math.floor((tonumber(state and state.t) or 0) / def.speed) + 1

		return name, (def.loop or math.min(def.frames, idx)) and (idx - 1) % def.frames + 1
	end,
	riderFrame = function (bf, unit, asset, size)
		local x, y, sx, sy = require("src.ui.widgets").sprite_anchor.allyTransform(unit, asset, size or allyDrawSize(bf), bf and bf.ui and bf.ui.battle)

		if (unit.facing or 1) < 0 then
			return x + (tonumber(asset.frameW) or 32) * sx, y, -sx, sy
		end

		return x, y, sx, sy
	end,
	pose = function (bf, unit, animName, frame, size)
		size = size or allyDrawSize(bf)

		local scale = math.max(1, math.floor(size / 32 + 0.5))
		local px = unit.x or 0
		local py = (unit.y or 0) + math.floor(size * 0.5) - scale
		local riderScale = scale
		local leg = M.wasteland_camel.LEG
		local asset = bf and bf.getUnitAssetForAlly and bf:getUnitAssetForAlly(unit)

		if asset then
			local rx, ry, rsx, rsy = M.wasteland_camel.riderFrame(bf, unit, asset, size)
			local footRow = camelFootRow(asset)
			local footX = require("src.ui.widgets").sprite_anchor.idleFootX(asset)

			if footX then
				px = rx + footX * rsx
			end

			px = px + M.wasteland_camel.seatShift(unit) * scale * ((unit.facing or 1) < 0 and -1 or 1)

			if footRow then
				py = ry + (footRow + 1) * rsy
			end

			riderScale = math.abs(rsy)

			local legs = M.wasteland_camel.riderLegs(asset, footX)

			if legs then
				leg = legs.len
			end
		end

		local geo = M.wasteland_camel.frameGeometry(animName, frame)

		return {
			x = math.floor(px + 0.5),
			y = math.floor(py + 0.5),
			scale = scale,
			riderScale = riderScale,
			geo = geo,
			rest = M.wasteland_camel.frameGeometry("idle", 1),
			facing = (unit.facing or 1) < 0 and -1 or 1,
			leg = leg,
			lift = math.max(0, (geo.ground - geo.seatRow) * scale - leg * riderScale - M.wasteland_camel.seatDrop(unit) * scale)
		}
	end,
	groundOfProxy = function (bf, pos)
		local scale = math.max(1, math.floor(allyDrawSize(bf) / 32 + 0.5))
		local rest = M.wasteland_camel.frameGeometry("idle", 1)

		return pos.x + (rest.seatX - 16) * scale, pos.y + (rest.ground - 16) * scale
	end,
	proxyOfGround = function (bf, gx, gy)
		local scale = math.max(1, math.floor(allyDrawSize(bf) / 32 + 0.5))
		local rest = M.wasteland_camel.frameGeometry("idle", 1)

		return gx - (rest.seatX - 16) * scale, gy - (rest.ground - 16) * scale
	end,
	proxy = function (bf, areaArg)
		local area = areaArg or bf and bf.area
		local item = M.wasteland_camel.item(bf)

		if not item or not area or not area.w or area.w <= 0 then
			return nil
		end

		if not bf._camelProxy then
			bf._camelProxy = {
				_camelProxy = true
			}
		end

		local proxy = bf._camelProxy

		if not proxy._held then
			local camelY = tonumber(item.camelY)

			if not tonumber(item.camelX) or not camelY then
				local minX = area.x + 60
				local maxX = area.x + area.w * 0.45
				local minY = area.y + area.h * 0.45
				local maxY = area.y + area.h * 0.8

				if bf.getRosterClamp then
					minX, maxX, minY, maxY = bf:getRosterClamp(area)
				end

				local best, bestScore = nil, nil

				for i = 0, 8 do
					for j = 0, 4 do
						local gx, gy = M.wasteland_camel.groundOfProxy(bf, {
							x = minX + (maxX - minX) * (0.85 - i * 0.09),
							y = minY + (maxY - minY) * (0.5 + (j % 2 == 0 and 1 or -1) * math.floor((j + 1) / 2) * 0.2)
						})

						if not M.stage6_rift.blocksWorldPoint(bf, gx, gy) then
							local nearest = math.huge

							for _, rosterUnit in ipairs(bf.rosterUnits or {}) do
								nearest = math.min(nearest, ((rosterUnit.x or 0) - gx) ^ 2 + ((rosterUnit.y or 0) - gy) ^ 2)
							end

							if not bestScore or nearest > bestScore + 1 then
								bestScore = nearest
								best = {
									gx,
									gy
								}
							end

							if nearest > 2304 then
								break
							end
						end
					end

					if bestScore and bestScore > 2304 then
						break
					end
				end

				best = best or {
					(minX + maxX) * 0.5,
					(minY + maxY) * 0.5
				}
				item.camelY = math.floor(best[2] - area.y + 0.5)
				item.camelX = math.floor(best[1] - area.x + 0.5)
				camelY = item.camelY
			end

			proxy.y = area.y + camelY
			proxy.x = area.x + item.camelX
		end

		return proxy
	end,
	rider = function (bf)
		local found = nil

		for _, rosterUnit in ipairs(bf and bf.rosterUnits or {}) do
			if rosterUnit._camelSeated then
				if not found and M.wasteland_camel.eligible(rosterUnit) then
					found = rosterUnit
				else
					rosterUnit._camelSeated = nil
				end
			end
		end

		return found
	end,
	canBoard = function (bf, unit)
		if not bf or bf.mode == "battle" or not M.wasteland_camel.item(bf) or not M.wasteland_camel.eligible(unit) then
			return false
		end

		for _, rosterUnit in ipairs(bf.rosterUnits or {}) do
			if rosterUnit == unit then
				return true
			end
		end

		return false
	end,
	absorbs = function (bf, unit)
		if not bf.absorbMode or not bf.areRosterSpritesTouching then
			return false
		end

		if unit.absorbLocked == true or unit.isShadowMinion or unit.isGuardianGolem then
			return false
		end

		local symbols = bf.rosterSymbols or {}
		local sym = unit.sym or symbols[unit.index or 1]

		for i, other in ipairs(bf.rosterUnits or {}) do
			if other ~= unit and not other.isShadowMinion and sym and symbols[i] and bf:areRosterSpritesTouching(unit, sym, other, symbols[i]) then
				return true
			end
		end

		return false
	end,
	seat = function (bf, unit, px, py)
		local pose = M.wasteland_camel.pose(bf, unit, "idle", 1)

		unit.y = (unit.y or 0) + py - pose.y
		unit.x = (unit.x or 0) + px - pose.x
		unit._camelSeated = true
		unit._stage6RiftPlacementSafeY = nil
		unit._stage6RiftPlacementSafeX = nil
		unit._posLerp = nil
		unit._kb = nil

		if unit.promoteVis then
			unit.promoteVis.prevY = unit.y
			unit.promoteVis.prevX = unit.x
		end

		unit._watchtowerSeatLift = M.wasteland_camel.pose(bf, unit, "idle", 1).lift
	end,
	over = function (bf, unit, area)
		if not M.wasteland_camel.canBoard(bf, unit) or M.wasteland_camel.absorbs(bf, unit) then
			return false
		end

		if M.wasteland_camel.rider(bf) then
			return false
		end

		local proxy = M.wasteland_camel.proxy(bf, area)

		if not proxy then
			return false
		end

		local gx, gy = M.wasteland_camel.groundOfProxy(bf, proxy)
		local scale = math.max(1, math.floor(allyDrawSize(bf) / 32 + 0.5))
		local geo = M.wasteland_camel.frameGeometry("idle", 1)
		local pose = M.wasteland_camel.pose(bf, unit, "idle", 1)

		return gx + (geo.left - geo.seatX - 2) * scale <= pose.x and pose.x <= gx + (geo.right + 1 - geo.seatX + 2) * scale and gy - (geo.ground - geo.top + 6) * scale <= pose.y and pose.y <= gy + 4 * scale
	end,
	board = function (bf, unit, area)
		if not M.wasteland_camel.over(bf, unit, area) then
			return false
		end

		local gx, gy = M.wasteland_camel.groundOfProxy(bf, M.wasteland_camel.proxy(bf, area))

		M.wasteland_camel.seat(bf, unit, gx, gy)

		unit.lift = nil
		unit._held = false

		return true
	end,
	pickUp = function (bf, unit)
		if not unit or not unit._camelSeated or unit._camelCarry or bf and bf.mode == "battle" then
			return false
		end

		local pose = M.wasteland_camel.pose(bf, unit, "idle", 1)
		local proxy = M.wasteland_camel.proxy(bf)

		if proxy then
			proxy.x, proxy.y = M.wasteland_camel.proxyOfGround(bf, pose.x, pose.y)

			local item = M.wasteland_camel.item(bf)

			if bf.area and item then
				item.camelY = math.floor(proxy.y - bf.area.y + 0.5)
				item.camelX = math.floor(proxy.x - bf.area.x + 0.5)
			end
		end

		unit.y = (unit.y or 0) - (unit._watchtowerSeatLift or 0)
		unit._watchtowerSeatLift = nil
		unit._camelSeated = nil

		return true
	end,
	beginBattle = function (bf)
		bf._wastelandCamel = nil

		if not M.wasteland_camel.item(bf) then
			return
		end

		local speedBonus, atkBonus, hpRatio = M.wasteland_camel.values(bf)
		local camel = {
			hitT = 0,
			anim = "idle",
			t = 0,
			bf = bf
		}

		for _, ally in ipairs(bf.allies or {}) do
			local rosterUnit = bf.rosterUnits and ally.rosterIndex and bf.rosterUnits[ally.rosterIndex]

			if rosterUnit and rosterUnit._camelSeated and M.wasteland_camel.eligible(ally) and isAliveLoose(ally) then
				camel.owner = ally
				camel.hp = math.max(1, math.floor((tonumber(ally.maxhp) or tonumber(ally.hp) or 1) * hpRatio + 0.5))
				camel.atkBonus = atkBonus
				camel.speedBonus = speedBonus
				camel.maxhp = camel.hp
				ally._camel = camel
				ally.speed = (tonumber(ally.speed) or 30) * (1 + speedBonus)

				if ally.stats then
					ally.stats.speed = ally.speed
				end

				ally.dmg = (tonumber(ally.dmg) or 0) * (1 + atkBonus)
				ally._watchtowerSeatLift = M.wasteland_camel.pose(bf, ally, "idle", 1).lift

				break
			end
		end

		if not camel.owner then
			local proxy = M.wasteland_camel.proxy(bf)

			if not proxy then
				return
			end

			camel.x, camel.y = M.wasteland_camel.groundOfProxy(bf, proxy)
			camel.empty = true
		end

		bf._wastelandCamel = camel
	end,
	dismount = function (unit, cause)
		if not M.wasteland_camel.riding(unit) then
			return false
		end

		local camel = unit._camel
		local pose = M.wasteland_camel.pose(camel.bf, unit, M.wasteland_camel.frameOf(camel))

		camel.t = 0
		camel.anim = "death"
		camel.cause = cause
		camel.down = true
		camel.facing = pose.facing
		camel.y = pose.y
		camel.x = pose.x
		camel.hopLift = unit._watchtowerSeatLift or pose.lift
		camel.hop = M.wasteland_camel.HOP

		local speedDiv = 1 + (camel.speedBonus or 0)
		local atkDiv = 1 + (camel.atkBonus or 0)

		if (tonumber(unit.speed) or 0) > 0 then
			unit.speed = unit.speed / speedDiv
		end

		if unit._origSpeed then
			unit._origSpeed = unit._origSpeed / speedDiv
		end

		if unit.stats and unit.stats.speed then
			unit.stats.speed = unit.speed
		end

		unit.dmg = (tonumber(unit.dmg) or 0) / atkDiv

		if unit._battleCryBaseDmg then
			unit._battleCryBaseDmg = unit._battleCryBaseDmg / atkDiv
		end

		if unit._berserkAxeBaseDmg then
			unit._berserkAxeBaseDmg = unit._berserkAxeBaseDmg / atkDiv
		end

		unit._camel = nil

		return true
	end,
	absorb = function (unit, dmg, attacker, flags)
		local amount = math.max(0, tonumber(dmg) or 0)

		if amount <= 0 or not M.wasteland_camel.riding(unit) or attacker == unit or not isCleanDamage(attacker, flags) then
			return amount, 0
		end

		local camel = unit._camel
		local absorbed = math.min(amount, camel.hp)

		if absorbed > 0 then
			camel.hitT = 0.18
		end

		if camel.hp <= absorbed then
			camel.hp = 0

			M.wasteland_camel.dismount(unit, "fallen")
		else
			camel.hp = camel.hp - absorbed
		end

		return amount - absorbed, absorbed
	end,
	update = function (bf, dt, area)
		if not bf then
			return
		end

		M.wasteland_camel.bf = bf

		if bf.mode ~= "battle" then
			if not M.wasteland_camel.item(bf) then
				for _, rosterUnit in ipairs(bf.rosterUnits or {}) do
					if rosterUnit._camelSeated then
						rosterUnit._watchtowerSeatLift = nil
						rosterUnit._camelSeated = nil
					end
				end

				bf._camelProxy = nil

				return
			end

			bf._camelPrepT = (bf._camelPrepT or 0) + (dt or 0)

			local proxy = M.wasteland_camel.proxy(bf, area)
			local rider = M.wasteland_camel.rider(bf)

			if rider then
				if rider._camelCarry and not rider._held then
					rider._camelCarry = nil
				end

				rider._watchtowerSeatLift = M.wasteland_camel.pose(bf, rider, "idle", 1).lift

				if proxy and not rider._held then
					local pose = M.wasteland_camel.pose(bf, rider, "idle", 1)

					proxy.x, proxy.y = M.wasteland_camel.proxyOfGround(bf, pose.x, pose.y)

					local item = M.wasteland_camel.item(bf)
					local base = area or bf.area

					if base then
						item.camelY = math.floor(proxy.y - base.y + 0.5)
						item.camelX = math.floor(proxy.x - base.x + 0.5)
					end
				end
			elseif proxy and proxy._held then
				local item = M.wasteland_camel.item(bf)
				local base = area or bf.area

				if base then
					item.camelY = math.floor(proxy.y - base.y + 0.5)
					item.camelX = math.floor(proxy.x - base.x + 0.5)
				end
			end
		else
			if not bf._wastelandCamel then
				return
			end

			local camel = bf._wastelandCamel

			camel.t = camel.t + dt
			camel.hitT = math.max(0, (camel.hitT or 0) - dt)

			local owner = camel.owner

			if camel.down then
				camel.downT = (camel.downT or 0) + dt

				if owner and (camel.hop or 0) > 0 then
					camel.hop = math.max(0, camel.hop - dt)

					local k = camel.hop / M.wasteland_camel.HOP
					local lift = (camel.hopLift or 0) * k * k

					owner._watchtowerSeatLift = lift > 0.5 and lift or nil
				end

				return
			end

			if camel.empty then
				return
			end

			if not isAliveLoose(owner) or owner._venomMawSwallowed then
				M.wasteland_camel.dismount(owner, "rider")

				return
			end

			local animName = owner.anim and owner.anim.name == "walk" and "walk" or "idle"

			if animName ~= camel.anim then
				camel.t = 0
				camel.anim = animName
			end

			owner._watchtowerSeatLift = M.wasteland_camel.pose(bf, owner, M.wasteland_camel.frameOf(camel)).lift
		end
	end,
	endBattle = function (bf)
		if bf and bf._wastelandCamel and bf._wastelandCamel.owner then
			bf._wastelandCamel.owner._camel = nil
			bf._wastelandCamel.owner._watchtowerSeatLift = nil
		end

		if bf then
			bf._wastelandCamel = nil
		end
	end,
	applyStatPreview = function (stats, unit, bf)
		if not stats or not unit or not unit._camelSeated or not bf or bf.mode == "battle" or not M.wasteland_camel.item(bf) or not M.wasteland_camel.eligible(unit) then
			return
		end

		local speedBonus, atkBonus = M.wasteland_camel.values(bf)

		if stats.atk then
			stats.atk = stats.atk * (1 + atkBonus)
		end

		if stats.speed then
			stats.speed = stats.speed * (1 + speedBonus)
		end
	end
}

end

M.crown_of_blades = {
	attackTiming = {
		hitTime = 0.18,
		cutStart = 0.14,
		duration = 0.6,
		returnStart = 0.28,
		cutEnd = 0.22
	},
	beginBattle = function (bf)
		bf._crownOfBlades = nil

		local purchase = nil

		for _, bought in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if bought.key == "CrownOfBlades" then
				purchase = bought

				break
			end
		end

		if not purchase then
			return
		end

		local owner, bestLevel = nil, nil

		for _, ally in ipairs(bf.allies or {}) do
			if isAliveHp(ally) and ally.side == "ally" and not ally.isSummon and not ally.isShadowMinion and not ally.isFireSpirit and not ally.isUndyingSoul and not ally.isTower and not ally.isClone then -- [?]
				local rosterUnit = bf.rosterUnits and bf.rosterUnits[ally.rosterIndex]
				local level = tonumber(ally.absorbLV or rosterUnit and rosterUnit.absorbLV) or 1

				if not owner or bestLevel < level then
					bestLevel = level
					owner = ally
				end
			end
		end

		if owner then
			bf._crownOfBlades = {
				spawnTime = 0,
				time = 0,
				owner = owner,
				bladeDamage = require("src.game.item").levelValue(purchase, "bladeDamage", purchase.bladeDamage or 0.3),
				blades = {
					{
						cooldown = 1.5
					},
					{
						cooldown = 1.65
					}
				},
				source = {
					isItemEffect = true,
					side = "ally",
					itemKey = "CrownOfBlades",
					_itemOwner = owner
				}
			}

			if _G.__slotTriggerItemPanelEffect then
				__slotTriggerItemPanelEffect(bf, "CrownOfBlades", true)
			end
		end
	end,
	canAct = function (bf, owner)
		return isAliveHp(owner) and bf.mode == "battle" and not bf.gameOver and not bf._judgementIntroLockActive and (bf.timeStopT or 0) <= 0 and not owner._suppressAttack and not owner._oathHelmStone and not owner._caveBasiliskPetrified and not owner._venomMawSwallowed and not owner._venomMawTransition and not owner._succubusCharm and not owner._wastelandPiperCharm and (owner.stunT or 0) <= 0 and (owner.fearT or 0) <= 0 and (owner._frostSpikeFreezeT or 0) <= 0 and not owner._starJudgeScaleAirborne -- [?]
	end,
	update = function (bf, dt, targetPred, validFn, distFn, hitFn)
		if not bf._crownOfBlades or bf.mode ~= "battle" or bf.gameOver then
			return
		end

		local state = bf._crownOfBlades

		if not isAliveHp(state.owner) then -- [?]
			bf._crownOfBlades = nil

			return
		end

		if (bf.timeStopT or 0) <= 0 then
			state.spawnTime = math.min(0.9, (state.spawnTime or 0) + math.max(0, dt or 0))
		end

		if not M.crown_of_blades.canAct(bf, state.owner) then
			return
		end

		if math.max(0, dt or 0) <= 0 then
			return
		end

		state.time = state.time + dt

		local owner = state.owner

		local function targetValid(enemy)
			return enemy and enemy.side == "enemy" and targetPred(enemy, owner, bf) and validFn(owner, enemy) and distFn(owner, enemy) <= 4225
		end

		local function pickTarget(exclude)
			local best, bestDist, first = nil, nil, nil

			for _, enemy in ipairs(bf.enemies or {}) do
				if targetValid(enemy) then
					first = first or enemy

					local dist = distFn(owner, enemy)

					if enemy ~= exclude and (not best or dist < bestDist) then
						bestDist = dist
						best = enemy
					end
				end
			end

			return best or first
		end

		for i, blade in ipairs(state.blades) do
			blade.cooldown = math.max(0, blade.cooldown - dt)

			if blade.attack then
				local attack = blade.attack

				attack.t = attack.t + dt

				if not attack.hit and targetValid(attack.target) then
					attack.y = attack.target.y
					attack.x = attack.target.x
				end

				if not attack.hit and M.crown_of_blades.attackTiming.hitTime <= attack.t then
					attack.hit = true

					if targetValid(attack.target) then
						state.source.y = owner.y
						state.source.x = owner.x

						hitFn(attack.target, math.max(0, (owner.dmg or 0) * (owner._dmgBuffMul or 1) * (owner._forestDmgMul or 1)) * (state.bladeDamage or 0.3), state.source, nil, {
							basicAttack = false,
							itemDamage = true,
							battleSkillDamage = false
						})
					end
				end

				if M.crown_of_blades.attackTiming.duration <= attack.t then
					blade.attack = nil
				end
			end

			if not blade.attack and blade.cooldown <= 0 then
				local other = state.blades[3 - i]
				local target = pickTarget(other.attack and other.attack.target or blade.lastTarget)

				if target then
					blade.attack = {
						t = 0,
						target = target,
						x = target.x,
						y = target.y
					}
					blade.cooldown = 1.5
					blade.lastTarget = target
				end
			end
		end
	end
}

M.crossfire_flare = {
	beginBattle = function (bf)
		bf._crossfireDamageContext = nil
		bf._crossfireFlare = nil

		for _, ally in ipairs(bf.allies or {}) do
			ally._crossfireAttackMotion = nil
		end

		for _, enemy in ipairs(bf.enemies or {}) do
			enemy._crossfireDirectCredit = nil
			enemy._crossfireDeferred = nil
			enemy._crossfireKillCounted = nil
		end

		local interval = nil

		for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "CrossfireFlare" then
				interval = math.min(interval or math.huge, require("src.game.item").levelValue(purchase, "triggerInterval", purchase.triggerInterval or {
					4,
					3
				}))
			end
		end

		if not interval then
			return
		end

		local state = {
			readyAt = 0,
			interval = interval,
			members = {}
		}

		bf._crossfireFlare = state

		for _, ally in ipairs(bf.allies or {}) do
			if isAllyCombatant(ally) then
				state.members[ally] = {
					ranged = ally.role == "archer" or ally.role == "mage" or (ally.distance or 0) >= 70,
					atk = tonumber(ally.dmg) or 0,
					canBasic = not ally.skill or ally.skill.kind ~= "SavageTusk" and ally.skill.kind ~= "MountainRoar"
				}
			end
		end
	end,
	onDeath = function (bf, dead)
		local state = bf._crossfireFlare
		local ctx = dead and dead._crossfireDirectCredit or bf._crossfireDamageContext

		if not state or bf.mode ~= "battle" or bf.gameOver or not ctx or ctx.blocked or not dead or dead.side ~= "enemy" or (dead.hp or 1) > 0 or dead._crossfireKillCounted then
			return
		end

		dead._crossfireKillCounted = true

		local member = state.members[ctx.source]

		if not member or ctx.source._succubusCharm or ctx.source._wastelandPiperCharm or state.pending or (bf._waveTimeAcc or 0) + 1e-09 < state.readyAt then
			return
		end

		local picked = pickCrossfireMember(bf, not member.ranged)

		if picked then
			state.pending = {
				unit = picked,
				ranged = not member.ranged
			}
		end
	end,
	wrapDamage = function (bf, hitFn)
		return function (target, dmg, source, arg, flags)
			if not bf._crossfireFlare then
				return hitFn(target, dmg, source, arg, flags)
			end

			local prevCtx = bf._crossfireDamageContext
			local ctx = {
				source = source,
				blocked = prevCtx and prevCtx.blocked or not bf._crossfireFlare.members[source] or flags and (flags.crossfireAttack or flags.itemDamage or flags.fromItem) or false
			}

			if flags and flags.crossfireDeferred then
				ctx = flags.crossfireDeferred
			end

			bf._crossfireDamageContext = ctx

			local result = hitFn(target, dmg, source, arg, flags)

			if target and (bf.timeStopT or 0) > 0 and not target._crossfireDeferred and (target._storedDamage or 0) > 0 and (target.hp or 0) <= target._storedDamage then
				target._crossfireDeferred = ctx
			end

			bf._crossfireDamageContext = prevCtx

			return result
		end
	end,
	creditDirectDamage = function (bf, enemy, ctx)
		if not bf._crossfireFlare or not ctx then
			return
		end

		if (bf.timeStopT or 0) > 0 then
			if not enemy._crossfireDeferred and (enemy._storedDamage or 0) >= (enemy.hp or 0) then
				enemy._crossfireDeferred = ctx
			end
		elseif (enemy.hp or 0) <= 0 then
			enemy._crossfireDirectCredit = ctx
		end
	end,
	hasPending = function (bf, unit)
		local state = bf._crossfireFlare

		if not state or not state.pending then
			return false
		end

		if not isAllyCombatant(state.pending.unit) then
			state.pending.unit = pickCrossfireMember(bf, state.pending.ranged)
		end

		return state.pending.unit == unit
	end,
	select = function (bf, unit, preferred, predFn)
		if bf.mode ~= "battle" or bf.gameOver or not M.crossfire_flare.hasPending(bf, unit) then
			return nil
		end

		if unit._casting or unit._forceAnim or unit.shotPending or unit._volleyFollowup or unit._suppressAttack or unit._oathHelmStone or unit._caveBasiliskPetrified or (unit.stunT or 0) > 0 or unit.skill and unit.skill.state == "active" then
			return nil
		end

		local animName = unit.anim and unit.anim.name

		if animName and animName ~= "idle" and animName ~= "walk" then
			return nil
		end

		if preferred and predFn(preferred) then
			return preferred
		end

		for _, enemy in ipairs(bf.enemies or {}) do
			if predFn(enemy) then
				return enemy
			end
		end
	end,
	commit = function (bf, unit)
		if not M.crossfire_flare.hasPending(bf, unit) then
			return false
		end

		local state = bf._crossfireFlare

		state.readyAt = (bf._waveTimeAcc or 0) + state.interval
		state.pending = nil

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "CrossfireFlare", true)
		end

		return true
	end
}

M.oath_helm = {
	active = function (unit)
		return unit and unit._oathHelmStone ~= nil
	end,
	protect = function (unit)
		if not M.oath_helm.active(unit) or not unit.alive or not not unit.dying then
			return false
		end

		unit.invuln = true
		unit.hp = 1
		unit._factionForestLastHP = 1
		unit._factionShieldLastHP = 1

		require("src.game.unit_abilities").guardian_oath.recordHP(unit)

		return true
	end,
	holdPose = function (unit)
		if not M.oath_helm.protect(unit) then
			return false
		end

		local stone = unit._oathHelmStone

		unit.y = stone.y
		unit.x = stone.x
		unit._suppressAttack = true
		unit.hitShake = nil
		unit.hitFlash = nil

		require("src.game.bossSkill").holdStonePose(unit, stone)

		return true
	end,
	beginBattle = function (bf)
		bf._oathHelmUsed = false

		for _, ally in ipairs(bf.allies or {}) do
			if ally._oathHelmStone then
				ally.invuln = ally._oathHelmStone.wasInvuln
			end

			ally._oathHelmT = nil
			ally._oathHelmStone = nil
		end
	end,
	tryTrigger = function (bf, unit)
		if M.oath_helm.protect(unit) then
			return true
		end

		if not bf or bf.mode ~= "battle" or bf._oathHelmUsed or not unit or unit.side ~= "ally" or not unit.alive or unit.dying or (unit.hp or 1) > 0 then
			return false
		end

		local purchase = nil

		for _, bought in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if bought.key == "OathHelm" then
				purchase = bought

				break
			end
		end

		if not purchase then
			return false
		end

		local itemMod = require("src.game.item")

		unit._oathHelmStone = {
			t = 0,
			riseDuration = 0.18,
			duration = itemMod.levelValue(purchase, "survivalDuration", purchase.survivalDuration or {
				1.5,
				2
			}),
			healPct = itemMod.levelValue(purchase, "healPct", purchase.healPct or {
				0.15,
				0.22
			}),
			x = unit.x,
			y = unit.y,
			wasInvuln = unit.invuln == true and (unit._invulnT or 0) <= 0
		}
		unit._oathHelmT = unit._oathHelmStone.duration
		bf._oathHelmUsed = true

		require("src.game.bossSkill").cancelStoneActions(unit)

		unit._posLerp = nil
		unit._kb = nil

		M.oath_helm.holdPose(unit)

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "OathHelm", true)
		end

		return true
	end,
	update = function (bf, dt)
		if not bf or bf.mode ~= "battle" then
			return
		end

		for _, ally in ipairs(bf.allies or {}) do
			if ally._oathHelmStone then
				if not ally.alive or ally.dying then
					ally._oathHelmT = nil
					ally._oathHelmStone = nil
				else
					M.oath_helm.holdPose(ally)

					local stone = ally._oathHelmStone

					stone.t = stone.t + math.max(0, dt or 0)
					ally._oathHelmT = math.max(0, stone.duration - stone.t)

					if stone.duration <= stone.t then
						ally._oathHelmT = nil
						ally._oathHelmStone = nil
						ally.invuln = (ally._invulnT or 0) > 0 or stone.wasInvuln or false
						ally._suppressAttack = ally._caveBasiliskPetrified and true or nil

						if ally.anim and not ally._caveBasiliskPetrified then
							ally.anim.t = 0
							ally.anim.frame = 1
							ally.anim.name = "idle"
							ally.anim.reverse = nil
							ally.anim._desynced = true
						end

						local maxhp = math.max(1, ally.maxhp or 1)
						local amount = math.min(maxhp - 1, math.max(1, math.floor(maxhp * stone.healPct * require("src.game.combat").faction.healMultiplier(bf, ally) + 0.5)))

						ally.hp = 1 + amount

						require("src.game.combat").battle_meter.healed(ally, amount, "OathHelm")
						require("src.game.combat").guardian_golem.share(bf, ally, amount)

						ally._factionForestLastHP = ally.hp
						ally._factionShieldLastHP = ally.hp

						require("src.game.unit_abilities").guardian_oath.recordHP(ally)
						require("src.ui.effects").healing_feedback.apply(ally, amount)
						require("src.ui.effects").healing_feedback.healerPlus(bf, ally)
					end
				end
			end
		end
	end
}

M.tense_string = {
	beginBattle = function (bf)
		local bonus = 0
		local interval = 1
		local visual = 1

		for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "TenseString" then
				bonus = math.max(bonus, require("src.game.item").levelValue(purchase, "basicAttackDamageBonus", purchase.basicAttackDamageBonus or {
					0.45,
					0.65
				}))
				visual = purchase.projectileVisualScale or 1.15
				interval = purchase.attackIntervalMul or 1.3333333333333333
			end
		end

		for _, ally in ipairs(bf.allies or {}) do
			ally._tenseStringVisualScale = nil
			ally._tenseStringInterval = nil
			ally._tenseStringBonus = nil

			if bonus > 0 and ally.side == "ally" and ally.alive and not ally.dying and (ally.hp or 0) > 0 and not ally.isSummon and not ally.isShadowMinion and not ally.isUndyingSoul and not ally.isFireSpirit and not ally.isTower and (ally.role == "archer" or ally.role == "mage" or (ally.distance or 0) >= 70) then
				ally._tenseStringVisualScale = visual
				ally._tenseStringInterval = interval
				ally._tenseStringBonus = bonus
			end
		end
	end,
	applyStatPreview = function (stats, unit, bf, uiArg)
		if not stats or not unit then
			return
		end

		local bonus = unit._tenseStringBonus or 0
		local interval = unit._tenseStringInterval or 1

		if bf or uiArg then
			interval = 1
			bonus = 0

			if not unit.isSummon and not unit.isShadowMinion and not unit.isUndyingSoul and not unit.isFireSpirit and not unit.isTower and (unit.role == "archer" or unit.role == "mage" or unit.sym == "A" or unit.sym == "M" or (stats.distance or 0) >= 70) then
				for _, purchase in ipairs(bf and bf.ui and bf.ui._itemPurchased or uiArg and uiArg._itemPurchased or {}) do
					if purchase.key == "TenseString" then
						bonus = math.max(bonus, require("src.game.item").levelValue(purchase, "basicAttackDamageBonus", purchase.basicAttackDamageBonus or {
							0.45,
							0.65
						}))
						interval = purchase.attackIntervalMul or 1.3333333333333333
					end
				end
			end
		end

		if bonus <= 0 then
			return
		end

		stats.atk = (stats.atk or 0) * (1 + bonus)
		stats.aspd = (stats.aspd or 0) / math.max(0.01, interval)
		stats.tenseStringActive = true
		stats.aspdDebuffActive = true
	end
}

M.command_banner = {
	beginBattle = function (bf)
		bf._commandBanner = nil

		local duration = 0

		for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "CommandBanner" then
				duration = math.max(duration, require("src.game.item").levelValue(purchase, "focusDuration", purchase.focusDuration or {
					2,
					3
				}))
			end
		end

		for _, ally in ipairs(bf.allies or {}) do
			ally._commandBannerParticipant = duration > 0 and ally.side == "ally" and ally.alive and not ally.dying and (ally.hp or 0) > 0 and not ally.isSummon and not ally.isShadowMinion and not ally.isUndyingSoul and not ally.isFireSpirit and not ally.isTower
		end

		if duration > 0 then
			bf._commandBanner = {
				readyAt = 6,
				duration = duration,
				interval = 6
			}
		end
	end,
	update = function (bf)
		if not bf._commandBanner or bf.mode ~= "battle" or bf.gameOver or bf._judgementIntroLockActive then
			return
		end

		local state = bf._commandBanner
		local now = bf._waveTimeAcc or 0

		if now + 1e-09 < state.readyAt then
			return
		end

		local count = 0

		for _, enemy in ipairs(bf.enemies or {}) do
			if isEnemyTarget(enemy) then
				count = count + 1
			end
		end

		if count < 2 then
			return
		end

		state.readyAt = now + state.interval
		state.untilTime = now + state.duration

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "CommandBanner", false)
		end
	end,
	select = function (bf, unit, fallback, predFn)
		local state = bf._commandBanner

		if not bf or not state or bf.mode ~= "battle" or bf.gameOver or not state.untilTime or state.untilTime <= (bf._waveTimeAcc or 0) or not unit or not unit._commandBannerParticipant or not unit.alive or unit.dying or (unit.hp or 0) <= 0 or unit._suppressAttack or unit._succubusCharm or unit._wastelandPiperCharm then
			return fallback
		end

		local best = nil

		for _, enemy in ipairs(bf.enemies or {}) do
			if isEnemyTarget(enemy) and (not best or (enemy.x or 0) < (best.x or 0)) then
				best = enemy
			end
		end

		if best and predFn(best) then
			return best
		end

		return fallback
	end
}

M.scatter_scope = {
	beginBattle = function (bf)
		for _, ally in ipairs(bf.allies or {}) do
			ally._scatterScope = nil
		end
	end,
	select = function (bf, attacker, current, predFn, preferred, distFn)
		local purchase = nil

		for _, bought in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if bought.key == "ScatterScope" then
				purchase = bought

				break
			end
		end

		if not purchase or bf.mode ~= "battle" then
			return preferred or current, 0
		end

		local candidates = {}

		for _, enemy in ipairs(bf.enemies or {}) do
			if predFn(enemy) then
				candidates[#candidates + 1] = enemy
			end
		end

		if #candidates == 0 then
			return current, 0
		end

		attacker._scatterScope = attacker._scatterScope or {
			visited = {}
		}

		local state = attacker._scatterScope
		local visited = {}

		for _, enemy in ipairs(candidates) do
			visited[enemy] = state.visited[enemy]
		end

		state.visited = visited

		local picked = nil

		for _, enemy in ipairs(candidates) do
			if not visited[enemy] and enemy ~= state.last then
				picked = picked or enemy

				if enemy == current then
					picked = enemy

					break
				end
			end
		end

		if not picked then
			state.visited = {}

			for _, enemy in ipairs(candidates) do
				if enemy ~= state.last then
					picked = enemy

					break
				end
			end
		end

		picked = picked or candidates[1]

		if M.predatory_instinct.has(attacker) then
			picked = M.predatory_instinct.choose(attacker, candidates, state, distFn) or picked
		end

		if preferred and predFn(preferred) then
			picked = preferred
		end

		state.visited[picked] = true

		local previous = state.last

		state.last = picked

		local bonus = 0 -- [?]

		if #candidates > 1 and previous ~= nil and picked ~= previous then
			bonus = require("src.game.item").levelValue(purchase, "damageBonus", purchase.damageBonus or {
				0.15,
				0.25
			}) or 0
		end

		if bonus > 0 and _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "ScatterScope", false)
		end

		return picked, bonus
	end
}

M.vanguard_drum = {
	beginBattle = function (bf)
		bf._vanguardDrumUsed = nil

		for _, ally in ipairs(bf.allies or {}) do
			ally._vanguardDrumFX = nil
			ally._vanguardDrumCharge = nil
		end
	end,
	onDeath = function (bf, dead)
		if not bf or bf.mode ~= "battle" or bf._vanguardDrumUsed or not dead or dead.side ~= "enemy" or (dead.hp or 1) > 0 or not dead._waveSpawnEnemy or dead.isSummon or not not dead.noBaseDamage then
			return false
		end

		local purchase = nil

		for _, bought in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if bought.key == "VanguardDrum" then
				purchase = bought

				break
			end
		end

		if not purchase then
			return false
		end

		local bonus = require("src.game.item").levelValue(purchase, "basicAttackBonus", purchase.basicAttackBonus or {
			0.25,
			0.4,
			0.55
		})
		local expires = (bf._waveTimeAcc or 0) + (purchase.buffDuration or 5)

		bf._vanguardDrumUsed = true

		for index, ally in ipairs(bf.allies or {}) do
			if isVanguardAlly(ally) then
				ally._vanguardDrumCharge = {
					bonus = bonus,
					expires = expires
				}

				require("src.ui.effects").vanguard_drum.spawn(bf, ally, index)
			end
		end

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "VanguardDrum", true)
		end

		require("src.audio.procedural_audio").playVanguardDrum(bf.ui)

		return true
	end,
	consume = function (bf, unit, dmg)
		if not bf or bf.mode ~= "battle" or not isVanguardAlly(unit) then
			return 0
		end

		local charge = unit._vanguardDrumCharge

		if not charge then
			return 0
		end

		unit._vanguardDrumCharge = nil

		if charge.expires <= (bf._waveTimeAcc or 0) then
			return 0
		end

		return math.max(0, tonumber(dmg) or 0) * charge.bonus
	end
}

M.ankle_trap = {
	beginBattle = function (bf)
		for _, enemy in ipairs(bf.enemies or {}) do
			enemy._ankleTrapMoving = nil
			enemy._ankleTrapT = nil
			enemy._ankleTrapUsed = nil
			enemy._ankleTrapStepY = nil
			enemy._ankleTrapStepX = nil
		end
	end,
	isMoving = function (bf, enemy)
		if not bf or bf.mode ~= "battle" or not enemy or enemy.side ~= "enemy" or not enemy.alive or enemy.dying or (enemy.hp or 0) <= 0 then
			return false
		end

		if (enemy._ankleTrapT or 0) > 0 or (enemy._gateNetT or 0) > 0 or (enemy.bindingT or 0) > 0 or (enemy.stunT or 0) > 0 or enemy._collisionDrive or enemy._collisionDrivePassenger or enemy._kb then
			return false
		end

		if (bf.timeStopT or 0) > 0 and not enemy.isMirror then
			local hasTimeless = false

			for _, imprint in pairs(enemy.imprints or {}) do
				if imprint and imprint.id == "timeless" then
					hasTimeless = true

					break
				end
			end

			if not hasTimeless then
				return false
			end
		end

		if enemy._ankleTrapMoving ~= nil then
			return enemy._ankleTrapMoving
		end

		return enemy.anim and enemy.anim.name == "walk" or false
	end,
	onHit = function (bf, target, attacker, dmg, flags)
		if not attacker or attacker.side ~= "ally" or not flags or flags.basicAttack ~= true or flags.dot or flags.battleSkillDamage or (dmg or 0) <= 0 or not M.ankle_trap.isMoving(bf, target) or not not target._ankleTrapUsed then
			return false
		end

		local purchase = nil

		for _, bought in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if bought.key == "AnkleTrap" then
				purchase = bought

				break
			end
		end

		if not purchase then
			return false
		end

		target._ankleTrapT = require("src.game.item").levelValue(purchase, "bindDuration", purchase.bindDuration or {
			0.8,
			1.2,
			1.6
		}) * ((target.isBoss or target.isFinalBoss or target.finalBoss) and 0.5 or 1)
		target._ankleTrapMoving = false
		target._ankleTrapUsed = true

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "AnkleTrap", false)
		end

		return true
	end,
	beginStep = function (unit)
		unit._ankleTrapStepY = unit.y
		unit._ankleTrapStepX = unit.x
	end,
	finishStep = function (unit, dt)
		local stepX = unit._ankleTrapStepX
		local stepY = unit._ankleTrapStepY

		if stepX == nil or stepY == nil then
			return
		end

		if (unit._ankleTrapT or 0) > 0 or (unit._gateNetT or 0) > 0 then
			unit.y = stepY
			unit.x = stepX

			if unit._ankleTrapT then
				unit._ankleTrapT = math.max(0, unit._ankleTrapT - dt)
			end

			if unit._gateNetT then
				unit._gateNetT = math.max(0, unit._gateNetT - dt)
			end

			unit._walkAnimGraceT = nil
			unit._ankleTrapMoving = false

			if unit.anim and unit.anim.name == "walk" then
				unit.anim.name = "idle"
			end
		else
			unit._ankleTrapMoving = math.abs((unit.x or stepX) - stepX) > 0.001 or math.abs((unit.y or stepY) - stepY) > 0.001
		end

		unit._ankleTrapStepY = nil
		unit._ankleTrapStepX = nil
	end
}

M.gate_net = {
	clear = function (bf)
		bf._gateNet = nil

		for _, enemy in ipairs(bf.enemies or {}) do
			enemy._gateNetT = nil
		end
	end,
	beginBattle = function (bf)
		M.gate_net.clear(bf)

		for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "GateNet" then
				local def = require("src.game.item").getById("GateNet")

				bf._gateNet = {
					cooldown = 0,
					used = 0,
					targets = require("src.game.item").levelValue(purchase, "bindTargets", def.bindTargets),
					duration = def.bindDuration,
					bossDuration = def.bossBindDuration,
					maxActivations = def.maxActivations,
					interval = def.triggerCooldown,
					range = def.triggerDistanceFraction
				}

				return
			end
		end
	end,
	update = function (bf, dt)
		local state = bf._gateNet

		if bf.mode ~= "battle" or not bf.area or not state or dt <= 0 then
			return
		end

		state.cooldown = math.max(0, state.cooldown - dt)

		if state.maxActivations <= state.used or state.cooldown > 1e-07 then
			return
		end

		local left = bf.area.x or 0
		local right = (bf.area.x or 0) + (bf.area.w or 0) * state.range
		local candidates = {}

		for index, enemy in ipairs(bf.enemies or {}) do
			if enemy.alive and not enemy.dying and (enemy.hp or 0) - math.max(0, enemy._storedDamage or 0) > 0 and not enemy._tricksterCharm and enemy.x and left <= enemy.x and enemy.x <= right then
				candidates[#candidates + 1] = {
					unit = enemy,
					index = index
				}
			end
		end

		table.sort(candidates, function (a, b)
			if a.unit.x == b.unit.x then
				return a.index < b.index
			end

			return a.unit.x < b.unit.x
		end)

		if #candidates == 0 then
			return
		end

		for i = 1, math.min(state.targets, #candidates) do
			local enemy = candidates[i].unit

			enemy._gateNetT = math.max(enemy._gateNetT or 0, (enemy.isBoss or enemy.isFinalBoss or enemy.finalBoss) and state.bossDuration or state.duration)
		end

		state.used = state.used + 1
		state.cooldown = state.interval

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "GateNet", false)
		end
	end
}

M.frontline_armor = {
	target = function (bf)
		if not bf then
			return nil
		end

		if bf.mode == "battle" then
			return bf._frontlineArmorTarget
		end

		if frontlineArmorPurchase(bf) then
			return frontlineTarget(bf)
		end
	end,
	beginBattle = function (bf)
		bf._frontlineArmorReduction = nil
		bf._frontlineArmorTarget = nil

		local purchase = frontlineArmorPurchase(bf)

		if not purchase then
			return
		end

		local target, rosterIndex = frontlineTarget(bf)
		local chosen = nil

		if target then
			for _, ally in ipairs(bf.allies or {}) do
				if ally.rosterIndex == rosterIndex and isFrontlineCandidate(ally) then
					chosen = ally

					break
				end
			end
		else
			local bestX, bestY = nil, nil

			for _, ally in ipairs(bf.allies or {}) do
				if isFrontlineCandidate(ally) and ally.alive and not ally.dying and (ally.hp or 0) > 0 then
					local ax = tonumber(ally.x) or 0
					local ay = tonumber(ally.y) or 0

					if not chosen or bestX < ax or ax == bestX and bestY < ay then
						bestY = ay
						bestX = ax
						chosen = ally
					end
				end
			end
		end

		if not chosen then
			return
		end

		bf._frontlineArmorTarget = chosen
		bf._frontlineArmorReduction = math.max(0, math.min(1, require("src.game.item").levelValue(purchase, "damageReduction", purchase.damageReduction or {
			0.1,
			0.15,
			0.2
		}) or 0))
	end,
	direct = function (source, flags)
		if not source then
			return false
		end

		flags = flags or {}

		if source.isPoison or source.isFirebreatherBurn or source.isDragonkinBurn or source.isDamageOverTime or source.isReflection or source.reflected or flags.dot or flags.poison or flags.bleed or flags.burn or flags.damageOverTime or flags.indirect or flags.directDamage == false or flags.reflected or flags.reflection or flags.hpCost or flags.hpLoss or flags.selfDamage or flags.healthCost or flags.factionAbyssShared or flags.sharedDamage or flags.damageShared then
			return false
		end

		return true
	end,
	reduction = function (bf, unit, source, flags)
		if not bf or bf.mode ~= "battle" or not unit or unit ~= bf._frontlineArmorTarget or not unit.alive or unit.dying or (unit.hp or 0) <= 0 or not source then
			return 0
		end

		if not M.frontline_armor.direct(source, flags) then
			return 0
		end

		return bf._frontlineArmorReduction or 0
	end
}

M.shield_break = {
	register = function (bf, shield, origin)
		if not bf or not shield then
			return shield
		end

		if not not shield.pool_id then
			bf._shieldPoolNextId = math.max(bf._shieldPoolNextId or 0, tonumber(shield.pool_id) or 0)
		else
			bf._shieldPoolNextId = (bf._shieldPoolNextId or 0) + 1
			shield.pool_id = bf._shieldPoolNextId
		end

		shield.origin = origin

		return shield
	end,
	depleted = function (bf, unit, shield, origin, absorbed, source, flags)
		if not bf or bf.mode ~= "battle" or not unit or unit.side ~= "ally" or not shield or shield._breakReported or shield.hp > 0 or (absorbed or 0) <= 0 or (shield.t or 0) <= 0 or not source or source.side ~= "enemy" or not not source._tricksterCharm then
			return
		end

		flags = flags or {}

		if origin == "Faction" or source.isFirebreatherBurn or source.isPoison or source.isDamageOverTime or flags.dot or flags.burn or flags.poison or flags.bleed or flags.damageOverTime or flags.hpCost or flags.hpLoss or flags.selfDamage or flags.indirect or flags.directDamage == false then
			return
		end

		M.shield_break.register(bf, shield, origin)

		shield._breakReported = true

		require("src.game.awakening").nativeShieldBreak(bf, unit, shield, origin, absorbed, source, flags)

		local event = {
			unit = unit,
			pool_id = shield.pool_id,
			origin = origin,
			source = source,
			absorbed = absorbed
		}

		require("src.game.combat").broken_shield.onBreak(bf, event)

		if type(bf.onShieldBroken) == "function" then
			bf:onShieldBroken(event)
		end

		return event
	end
}

M.broken_shield = {
	beginBattle = function (bf)
		bf._brokenShieldCooldown = 0
		bf._brokenShieldUsed = nil

		for _, ally in ipairs(bf.allies or {}) do
			ally._brokenShieldDR = nil
			ally._brokenShieldFx = nil
			ally._brokenShield = nil
		end
	end,
	hasShield = function (unit)
		local shield = unit and unit._brokenShield

		return shield ~= nil and shield.hp > 0 and shield.t > 0
	end,
	onBreak = function (bf, event)
		if not bf or bf.mode ~= "battle" or not event or not event.unit or event.origin == "BrokenShield" or event.origin == "Faction" or (bf._brokenShieldCooldown or 0) > 1e-09 then
			return
		end

		local purchase = nil

		for _, bought in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if bought.key == "BrokenShield" then
				purchase = bought

				break
			end
		end

		if not purchase then
			return
		end

		local best, bestFrac = nil, nil

		for _, ally in ipairs(bf.allies or {}) do
			if ally ~= event.unit and isShieldAlly(ally) and sameLane(bf, event.unit, ally) then
				local frac = ally.hp / math.max(1, ally.maxhp or 1)

				if not bestFrac or frac < bestFrac then
					bestFrac = frac
					best = ally
				end
			end
		end

		if not best then
			return
		end

		local existing = M.broken_shield.hasShield(best) and best._brokenShield or nil
		local hp = math.max((best.maxhp or 1) * require("src.game.item").levelValue(purchase, "shieldMaxHpRatio", purchase.shieldMaxHpRatio or {
			0.06,
			0.09,
			0.12
		}), existing and existing.hp or 0)
		local shield = {
			hp = hp,
			max = hp,
			t = purchase.shieldDuration or 4
		}

		require("src.game.combat").shield_break.register(bf, shield, "BrokenShield")

		best._brokenShield = shield
		best._brokenShieldFx = require("src.ui.effects").holy_barrier.newSturdyShieldFX()
		best.hpbarShowT = math.max(best.hpbarShowT or 0, shield.t)
		bf._brokenShieldCooldown = purchase.triggerCooldown or 3

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "BrokenShield", false)
		end

		return best, shield
	end,
	absorb = function (unit, dmg, flags, bf, extra)
		local amount = math.max(0, tonumber(dmg) or 0)

		if not M.broken_shield.hasShield(unit) or flags and (flags.hpCost or flags.hpLoss or flags.selfDamage) then
			return amount
		end

		local shield = unit._brokenShield
		local absorbed = math.min(amount, shield.hp)

		shield.hp = shield.hp - absorbed

		if absorbed > 0 then
			require("src.game.combat").battle_meter.shieldFrom(unit, absorbed, "item:BrokenShield")

			unit._factionShieldHitT = 0.35

			require("src.ui.effects").holy_barrier.hit(unit, false, "_brokenShieldFx")
		end

		if shield.hp <= 0 then
			unit._brokenShield = nil

			require("src.game.combat").shield_break.depleted(bf, unit, shield, "BrokenShield", absorbed, extra, flags)
		end

		return amount - absorbed
	end,
	update = function (bf, dt)
		bf._brokenShieldCooldown = math.max(0, (bf._brokenShieldCooldown or 0) - math.max(0, tonumber(dt) or 0))

		local step = math.max(0, tonumber(dt) or 0)

		for _, ally in ipairs(bf.allies or {}) do
			ally._brokenShieldDR = nil

			if bf.mode ~= "battle" or not ally.alive or ally.dying then
				ally._brokenShieldFx = nil
				ally._brokenShield = nil
			elseif ally._brokenShield then
				ally._brokenShield.t = ally._brokenShield.t - step

				if not M.broken_shield.hasShield(ally) then
					ally._brokenShield = nil
				end
			end
		end
	end
}

M.solitary_oath = {
	hasShield = function (unit)
		return unit and unit._solitaryOathShield ~= nil and unit._solitaryOathShield.hp > 0
	end,
	grant = function (bf, unit, amount)
		if not unit or unit.isDecoyDummy then
			return
		end

		local existing = unit._solitaryOathShield

		if M.solitary_oath.hasShield(unit) and existing and amount <= existing.hp then
			return existing
		end

		if amount <= 0 then
			return
		end

		local shield = {
			t = 1,
			hp = amount,
			max = amount
		}

		require("src.game.combat").shield_break.register(bf, shield, "SolitaryOath")

		unit._solitaryOathShield = shield
		unit._solitaryOathFx = require("src.ui.effects").holy_barrier.newSturdyShieldFX()

		return shield
	end,
	clear = function (bf)
		bf._solitaryOathActive = nil

		for _, ally in ipairs(bf.allies or {}) do
			ally._solitaryOathFx = nil
			ally._solitaryOathShield = nil
		end
	end,
	beginBattle = function (bf)
		M.solitary_oath.clear(bf)

		local ratio = 0

		for _, purchase in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if purchase.key == "SolitaryOath" then
				ratio = math.max(ratio, require("src.game.item").levelValue(purchase, "shieldMaxHpRatio", purchase.shieldMaxHpRatio or {
					0.2,
					0.3
				}))
			end
		end

		local members = {}

		for _, ally in ipairs(bf.allies or {}) do
			if isOathAlly(ally) then
				members[#members + 1] = ally
			end
		end

		bf._solitaryOathActive = ratio > 0 and #members > 0 and #members <= 3

		if not bf._solitaryOathActive then
			return
		end

		for _, ally in ipairs(members) do
			M.solitary_oath.grant(bf, ally, (ally.maxhp or 0) * ratio)
		end

		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(bf, "SolitaryOath", false)
		end
	end,
	absorb = function (unit, dmg, flags, bf, extra)
		local amount = math.max(0, tonumber(dmg) or 0)

		if not M.solitary_oath.hasShield(unit) or flags and (flags.hpCost or flags.hpLoss or flags.selfDamage) then
			return amount
		end

		local shield = unit._solitaryOathShield
		local absorbed = math.min(amount, shield.hp)

		shield.hp = shield.hp - absorbed

		if absorbed > 0 then
			require("src.game.combat").battle_meter.shieldFrom(unit, absorbed, "item:SolitaryOath")

			unit._factionShieldHitT = 0.35

			require("src.ui.effects").holy_barrier.hit(unit, false, "_solitaryOathFx")
		end

		if shield.hp <= 0 then
			unit._solitaryOathShield = nil

			require("src.game.combat").shield_break.depleted(bf, unit, shield, "SolitaryOath", absorbed, extra, flags)
		end

		return amount - absorbed
	end,
	update = function (bf)
		for _, ally in ipairs(bf.allies or {}) do
			if bf.mode ~= "battle" or not ally.alive or ally.dying then
				ally._solitaryOathFx = nil
				ally._solitaryOathShield = nil
			end
		end
	end
}

M.sturdy_shield = {
	removeLegacyBonus = function (bf)
		for _, ally in ipairs(bf and bf.allies or {}) do
			local bonus = math.max(0, tonumber(ally._sturdyShieldHpBonus) or 0)

			if bonus > 0 then
				ally.maxhp = math.max(1, (ally.maxhp or ally.hp or 1) - bonus)
				ally.hp = math.min(ally.maxhp, math.max((ally.hp or 0) > 0 and 1 or 0, (ally.hp or 0) - bonus))
			end

			ally._sturdyShieldBaseMaxHp = nil
			ally._sturdyShieldHpBonus = nil
		end
	end,
	beginBattle = function (bf)
		M.sturdy_shield.removeLegacyBonus(bf)

		local purchase = nil

		for _, bought in ipairs(bf.ui and bf.ui._itemPurchased or {}) do
			if bought.key == "SturdyShield" then
				purchase = bought

				break
			end
		end

		for _, ally in ipairs(bf.allies or {}) do
			ally._sturdyShieldFx = nil
			ally._sturdyShieldReady = nil
			ally._sturdyShield = nil

			if purchase then
				local hp = math.max(0, (tonumber(ally.maxhp) or 0) * require("src.game.item").levelValue(purchase, "shieldMaxHpRatio", purchase.shieldMaxHpRatio or {
					0.08,
					0.12,
					0.16
				}))

				if ally.side == "ally" and ally.alive and not ally.dying and (ally.hp or 0) > 0 and hp > 0 then
					ally._sturdyShield = {
						started = false,
						hp = hp,
						max = hp,
						t = purchase.shieldDuration or 5
					}

					require("src.game.combat").shield_break.register(bf, ally._sturdyShield, "SturdyShield")
					require("src.ui.effects").holy_barrier.receiveSturdyShield(ally)
				end
			end
		end
	end,
	hasShield = function (unit)
		local shield = unit and unit._sturdyShield

		return shield ~= nil and shield.t > 0 and shield.hp > 0
	end,
	absorb = function (unit, dmg, flags, bf, extra)
		local amount = math.max(0, tonumber(dmg) or 0)

		if not M.sturdy_shield.hasShield(unit) or flags and (flags.hpCost or flags.hpLoss or flags.selfDamage) then
			return amount
		end

		local shield = unit._sturdyShield
		local absorbed = math.min(amount, shield.hp)

		shield.hp = shield.hp - absorbed

		if absorbed > 0 then
			require("src.game.combat").battle_meter.shieldFrom(unit, absorbed, "item:SturdyShield")

			shield.started = true
			unit._factionShieldHitT = 0.35

			require("src.ui.effects").holy_barrier.hit(unit, false, true)
		end

		if shield.hp <= 0 then
			unit._sturdyShield = nil

			require("src.game.combat").shield_break.depleted(bf, unit, shield, "SturdyShield", absorbed, extra, flags)
		end

		return amount - absorbed
	end,
	update = function (bf, dt)
		M.sturdy_shield.removeLegacyBonus(bf)

		for _, ally in ipairs(bf.allies or {}) do
			if bf.mode ~= "battle" or not ally.alive or ally.dying then
				ally._sturdyShieldFx = nil
				ally._sturdyShieldReady = nil
				ally._sturdyShield = nil
			elseif ally._sturdyShield then
				if ally._sturdyShield.started then
					ally._sturdyShield.t = ally._sturdyShield.t - math.max(0, tonumber(dt) or 0)
				end

				if not M.sturdy_shield.hasShield(ally) then
					ally._sturdyShield = nil
				end
			end
		end
	end
}

M.crystal_barrier = {
	rects = function (bf, unit, size)
		local key = table.concat({
			unit.x or 0,
			unit.y or 0,
			size or bf.ui and bf.ui.battle and bf.ui.battle.allySize32 or 32,
			unit._crystalGuardWallRiseT or 0,
			unit._crystalGuardWallRiseDur or 0.48,
			unit._crystalGuardWallT or 0,
			unit.hitShake and unit.hitShake.t or -1,
			unit.hitShake and unit.hitShake.amp or 0
		}, ":")

		if unit._crystalSolidKey ~= key then
			unit._crystalSolidRects = require("src.ui.effects").crystal_guard_barrier.solidRects(unit, size)
			unit._crystalSolidKey = key
		end

		return unit._crystalSolidRects
	end,
	updateCollider = function (bf, unit, size)
		local minX = math.huge
		local minY = math.huge
		local maxX = -math.huge
		local maxY = -math.huge

		for _, rect in ipairs(M.crystal_barrier.rects(bf, unit, size)) do
			minY = math.min(minY, rect.y)
			minX = math.min(minX, rect.x)
			maxY = math.max(maxY, rect.y + rect.h)
			maxX = math.max(maxX, rect.x + rect.w)
		end

		unit.colH = maxY - minY
		unit.colW = maxX - minX
		unit.colY = minY
		unit.colX = minX
		unit._bodyColH = maxY - minY
		unit._bodyColW = maxX - minX
		unit._bodyColY = minY
		unit._bodyColX = minX
		unit._visCenterYOff = (minY + maxY) / 2 - unit.y
		unit._visCenterXOff = (minX + maxX) / 2 - unit.x
		unit._visWidth = maxX - minX
	end,
	overlaps = function (bf, wall, other, projAsset)
		if not wall.alive or wall.dying or (wall.hp or 0) <= 0 or not other or not other.colX or not other.colY or not other.colW or not other.colH then
			return false
		end

		local quad, bounds = nil, nil
		local asset = projAsset

		if not projAsset then
			local getter = other.side == "ally" and bf.getUnitAssetForAlly or bf.getUnitAssetForEnemy

			if getter and getter(bf, other) then
				asset = getter(bf, other)

				local animName = other.anim and other.anim.name or "idle"

				if not asset.animations or not asset.animations[animName] then
					animName = "idle"
				end

				local frame = math.max(1, math.min(asset.animations and asset.animations[animName] and asset.animations[animName].frames or 1, other.anim and other.anim.frame or 1))

				quad = asset.quads and asset.quads[animName] and asset.quads[animName][frame]
				bounds = asset.bounds and asset.bounds[animName] and asset.bounds[animName][frame]
			end
		else
			quad = asset.quads and asset.quads[other.frame or 1]
			bounds = asset.bounds and asset.bounds[other.frame or 1]
		end

		local vx, vy = 0, 0

		if asset and asset.imageData and quad and bounds then
			vx, vy = quad:getViewport()
		end

		for _, rect in ipairs(M.crystal_barrier.rects(bf, wall)) do
			local overlapX1 = math.max(rect.x, other.colX)
			local overlapX2 = math.min(rect.x + rect.w, other.colX + other.colW)
			local overlapY1 = math.max(rect.y, other.colY)
			local overlapY2 = math.min(rect.y + rect.h, other.colY + other.colH)

			if overlapX1 < overlapX2 and overlapY1 < overlapY2 then
				if not asset then
					return not projAsset
				end

				for py = math.floor(overlapY1), math.ceil(overlapY2) - 1 do
					for px = math.floor(overlapX1), math.ceil(overlapX2) - 1 do
						local cx = px + 0.5
						local cy = py + 0.5

						if overlapX1 <= cx and cx < overlapX2 and overlapY1 <= cy and cy < overlapY2 then
							local u, v = nil, nil

							if projAsset then
								local rot = other.rot or 0
								local dx = cx - math.floor((other.x or 0) + 0.5)
								local dy = cy - math.floor((other.y or 0) + 0.5)
								local scale = math.max(1e-09, other.scale or 1)

								u = bounds.x + bounds.w / 2 + (math.cos(rot) * dx + math.sin(rot) * dy) / scale
								v = bounds.y + bounds.h / 2 + (-math.sin(rot) * dx + math.cos(rot) * dy) / scale

								if other.flipX then
									u = 2 * (bounds.x + bounds.w / 2) - u
								end

								if other.flipY then
									v = 2 * (bounds.y + bounds.h / 2) - v
								end
							else
								u = (cx - other.colX) / other.colW * bounds.w

								if (other.facing or 1) < 0 then
									u = bounds.w - u
								end

								u = u + bounds.x
								v = bounds.y + (cy - other.colY) / other.colH * bounds.h
							end

							if bounds.x <= u and bounds.y <= v and u < bounds.x + bounds.w and v < bounds.y + bounds.h then
								local _, _, _, alpha = asset.imageData:getPixel(vx + math.floor(u), vy + math.floor(v))

								if alpha > 0 then
									return true, cx, cy
								end
							end
						end
					end
				end
			end
		end

		return false
	end
}

M.separation = {
	bodyDeltaX = function (a, b)
		return (b and b._bodyColX and b._bodyColW and b._bodyColX + b._bodyColW * 0.5 or b and b.x or 0) - (a and a._bodyColX and a._bodyColW and a._bodyColX + a._bodyColW * 0.5 or a and a.x or 0)
	end,
	setPlacementSummon = function (bf, kind, unit)
		bf._placementSummons = bf._placementSummons or {}
		bf._placementSummons[kind] = unit
	end,
	placementUnits = function (bf)
		local units = bf.rosterUnits or {}

		if bf.mode == "battle" or not next(bf._placementSummons or {}) then
			return units
		end

		local list = {}
		local seen = {}

		for _, unit in ipairs(units) do
			list[#list + 1] = unit
			seen[unit] = true
		end

		local kinds = {}

		for kind in pairs(bf._placementSummons) do
			kinds[#kinds + 1] = kind
		end

		table.sort(kinds)

		for _, kind in ipairs(kinds) do
			local unit = bf._placementSummons[kind]

			if unit and not seen[unit] and unit.alive ~= false and not unit.dying then
				list[#list + 1] = unit
				seen[unit] = true
			end
		end

		return list
	end,
	isPassiveAnchored = function (unit, sep, limit)
		if not unit then
			return false
		end

		if unit.isDecoyDummy or unit._anchoredStanceActive then
			return true
		end

		local animName = unit.anim and unit.anim.name or ""

		return unit._posLerp or unit._boneSpearPulls ~= nil or unit._boneSpearPullStep == true or (unit._ankleTrapT or 0) > 0 or (unit._gateNetT or 0) > 0 or unit._oathHelmStone ~= nil or unit.shotPending == true or unit._casting == true or unit._bossSkillBusy == true or unit._hellWitchSoulCasting or unit._hellEnforcerExecution or unit._hellEnforcerExecutionLock or (tonumber(unit._frostSpikeFreezeT) or 0) > 0 or animName:sub(1, 6) == "attack" or animName == "throw" or animName == "shield" or sep ~= nil and M.separation.isCombatResting(unit) and sep <= (limit or 0)
	end,
	isCombatResting = function (unit)
		if not unit or not unit.anim or unit.anim.name ~= "idle" then
			return false
		end

		local target = unit.target

		return unit._meleeLoop == true or (tonumber(unit.coolTicks) or 0) > 0 or target and target.alive and not target.dying
	end
}
M.separation.passiveStep = function (unit, dt, sep, limit, budget, state)
	if M.separation.isPassiveAnchored(unit, sep, limit) then
		return 0
	end

	if not M.separation.isCombatResting(unit) then
		return dt
	end

	local used = state[unit] or 0
	local allowed = math.min(dt, math.max(0, sep - limit), math.max(0, 2 * math.max(0, math.min(budget, 0.03333333333333333)) - used))

	state[unit] = used + allowed

	return allowed
end

M.separation.apply = function (bf, dt, size, arg3, arg4, state)
	if not bf then
		return 0
	end

	local allies = bf.allies or {}
	local enemies = bf.enemies or {}

	if #allies == 0 or #enemies == 0 then
		return 0
	end

	local cfg = bf.ui and bf.ui.battle and bf.ui.battle.combatSeparation or {}

	if cfg.enabled == false then
		return 0
	end

	local allowedOverlap = math.max(0, tonumber(cfg.allowedOverlap) or 5)
	local baseSpeed = math.max(0, tonumber(cfg.baseSpeed) or 5)
	local penetrationGain = math.max(0, tonumber(cfg.penetrationGain) or 0.6)
	local bossShare = math.max(0, math.min(0.5, tonumber(cfg.bossShare) or 0.05))
	local bossMaxSpeed = math.max(0, tonumber(cfg.bossMaxSpeed) or 2)
	local dtC = math.max(0, math.min(tonumber(dt) or 0, 0.03333333333333333))
	local sizePx = math.max(1, tonumber(size) or 22)

	if dtC <= 0 then
		return 0
	end

	local allyRects = {}
	local enemyRects = {}

	for i, ally in ipairs(allies) do
		if isAttackable(ally) then
			allyRects[i] = bodyRect(ally) -- [?]
		end
	end

	for i, enemy in ipairs(enemies) do
		if isAttackable(enemy) then
			enemyRects[i] = bodyRect(enemy) -- [?]
		end
	end

	local rift = require("src.game.combat").stage6_rift
	local allyLanes = {}
	local enemyLanes = {}

	for i, ally in ipairs(allies) do
		if allyRects[i] then
			allyLanes[i] = rift.bodyLane(bf, ally)
		end
	end

	for i, enemy in ipairs(enemies) do
		if enemyRects[i] then
			enemyLanes[i] = rift.bodyLane(bf, enemy)
		end
	end

	local count = 0

	state = state or {}

	local moved = {}
	local bossSpeed = bossMaxSpeed * dtC

	for i, ally in ipairs(allies) do
		if isAttackable(ally) and allyRects[i] then
			local allyLane = allyLanes[i]

			for j, enemy in ipairs(enemies) do
				if isAttackable(enemy) then
					local enemyLane = enemyLanes[j]
					local crossLane = allyLane ~= nil and enemyLane ~= nil and allyLane ~= enemyLane

					if enemyRects[j] and not crossLane and resolveSeparation(ally, enemy, allyRects[i], enemyRects[j], dtC, sizePx, arg3, arg4, allowedOverlap, baseSpeed, penetrationGain, bossShare, moved, bossSpeed, state) then
						count = count + 1
					end
				end
			end
		end
	end

	return count
end

M.separation.constants = {
	ALLOWED_OVERLAP = 5,
	BASE_SPEED = 5,
	PENETRATION_GAIN = 0.6,
	BOSS_SHARE = 0.05,
	BOSS_MAX_SPEED = 2
}

M.skill_reach = {
	BODY_HALF = 16,
	x = function (attacker, target)
		local targetX = tonumber(target and target.x) or 0

		if not attacker or not target then
			return targetX
		end

		local colX = target._bodyColX
		local colW = target._bodyColW

		if not colX or not colW or colW <= M.skill_reach.BODY_HALF * 2 or target.isCrystalGuardWall then
			return targetX
		end

		local attackerX = tonumber(attacker.x) or 0
		local nearEdge = colX + M.skill_reach.BODY_HALF
		local farEdge = colX + colW - M.skill_reach.BODY_HALF
		local clamped = attackerX < colX + M.skill_reach.BODY_HALF and nearEdge or farEdge < attackerX and farEdge or attackerX

		if math.abs(clamped - attackerX) < math.abs(targetX - attackerX) then
			return clamped
		end

		return targetX
	end,
	dx = function (attacker, target)
		return M.skill_reach.x(attacker, target) - (tonumber(attacker and attacker.x) or 0)
	end,
	squared = function (attacker, target, distSq)
		if not attacker or not target then
			return distSq
		end

		local attackerX = tonumber(attacker.x) or 0
		local plainDx = (tonumber(target.x) or 0) - attackerX
		local reachDx = M.skill_reach.x(attacker, target) - attackerX

		if reachDx == plainDx then
			return distSq
		end

		return math.max(0, distSq - plainDx * plainDx + reachDx * reachDx)
	end
}

M.detour = {
	HOLD = 0.15,
	SMOOTH = 0.12,
	PROGRESS = 0.6,
	enabled = true,
	RETRY = 0.6,
	COOLDOWN = 0.25,
	STALL = 0.45,
	MAX_T = 4,
	SIDE_SPEED = 1,
	eligible = function (unit)
		if not isAlive(unit) or unit.isDecoyDummy or unit.isTower or unit.isHusk or unit.isSoulSplit then -- [?]
			return false
		end

		if unit._entryAttackBlocked or unit._waveSpawnEnemy and not unit._enteredBattlefield or require("src.game.combat").pursuit_wedge.isPassThrough(unit) then
			return false
		end

		return not unit._kb and not unit._posLerp and not unit._marshDriveAir and not unit._collisionWindup and not unit._collisionDrive and not unit._collisionDrivePassenger and not unit._escapeCloakRetreat and not unit._greatswordRiderMarshLeap and not unit._starJudgeScaleAirborne and not unit._spaceWizardExchangeMotion and not unit._spaceCavalryGravityJump and not unit._highDemonDrive and not unit._clawedDemonLeap and not unit._hellEnforcerExecution and not unit._hellEnforcerExecutionLock and not unit._venomMawSwallowed and not unit._tunnelBusy and not unit._dimensionalPocket and not unit.riftCenterLane and not unit.starJudgeProjectile and not unit._watchtower and not unit._backlineThrustTarget
	end,
	clearance = function (cfg, a, sideA, b, sideB, nx, ny)
		if sideA == sideB then
			return math.max(sideHalf(cfg, a, sideA), sideHalf(cfg, b, sideB)) * 0.5 + 1
		end

		if math.abs(nx or 0) <= math.abs(ny or 1) then
			return (cfg.allyHalf + cfg.enemyHalf) * 0.35 + 1
		end

		return math.max(4, ((tonumber(a._bodyColW) or sideHalf(cfg, a, sideA)) + (tonumber(b._bodyColW) or sideHalf(cfg, b, sideB))) * 0.5 - 4)
	end,
	blocker = function (bf, cfg, unit, dx, dy)
		local perpX = -dy
		local along = dx
		local best, bestSide, bestDist = nil, nil, nil
		local rift = require("src.game.combat").stage6_rift

		for pass = 1, 2 do
			local units = bf.allies
			local side = "ally"

			if pass == 2 then
				side = "enemy"
				units = bf.enemies
			end

			local wedge = require("src.game.combat").pursuit_wedge

			for _, other in ipairs(units or {}) do
				local relX = (other.x or 0) - (unit.x or 0)
				local relY = (other.y or 0) - (unit.y or 0)
				local dist = math.sqrt(relX * relX + relY * relY) -- [?]

				if other ~= unit and isAlive(other) and not other._venomMawSwallowed and (other ~= unit.target or unit._lizardBruteMarshDriveReady == true and unit._lizardBruteSetupGaveUp ~= other) and not rift.acrossRift(bf, unit, other) and not wedge.isPassThrough(other) and relX * dx + relY * dy > -1 and dist <= regionPadding(cfg, unit, side, other, side) and math.abs(relX * perpX + relY * along) < M.detour.clearance(cfg, unit, side, other, side, perpX, along) + 1 and (not bestDist or dist < bestDist) then
					bestDist = dist
					bestSide = side
					best = other
				end
			end
		end

		return best, bestSide
	end,
	side = function (bf, cfg, unit, target, side, dx, dy, forcedSide)
		local clear = M.detour.clearance(cfg, unit, side, target, side, -dy, dx)
		local perpX = -dy
		local perpY = dx
		local along = ((unit.x or 0) - (target.x or 0)) * perpX + ((unit.y or 0) - (target.y or 0)) * perpY
		local goal = unit.target
		local reach = regionPadding(cfg, unit, side, target, side) + 8
		local rift = require("src.game.combat").stage6_rift
		local bestSide, bestScore = nil, nil

		for _, s in ipairs({-1, 1}) do
			if not forcedSide or s == forcedSide then
				local offset = s * clear - along
				local px = (unit.x or 0) + perpX * offset
				local py = (unit.y or 0) + perpY * offset
				local ok, cx, cy = regionBand(cfg, unit, side, px, py) -- [?]
				local score = ok and rift.staysOnBank(bf, unit, px, py) and 0 or 100

				if along * s >= 1 then
					score = score - 4
				end

				if goal and goal ~= target and goal.x and goal.y and ((goal.x - (unit.x or 0)) * perpX + (goal.y - (unit.y or 0)) * perpY) * s > 2 then
					score = score - 2
				end

				if math.abs(perpX) <= math.abs(perpY) then
					score = score - 0.01 * (perpY * s > 0 and cy - (unit.y or 0) or (unit.y or 0) - cx)
				end

				for pass = 1, 2 do
					local units = bf.allies
					local otherSide = "ally"

					if pass == 2 then
						otherSide = "enemy"
						units = bf.enemies
					end

					for _, other in ipairs(units or {}) do
						local relAlong = ((other.x or 0) - (unit.x or 0)) * dx + ((other.y or 0) - (unit.y or 0)) * dy
						local otherDist = regionPadding(cfg, unit, side, other, otherSide) -- [?]

						if other ~= unit and other ~= target and isAlive(other) and not rift.acrossRift(bf, unit, other) and not require("src.game.combat").pursuit_wedge.isPassThrough(other) and relAlong > -4 and otherDist < reach and math.abs(((other.x or 0) - px) * perpX + ((other.y or 0) - py) * perpY) < M.detour.clearance(cfg, unit, side, other, otherSide, perpX, perpY) then
							score = score + 10
						end
					end
				end

				if score < 100 and (not bestScore or score < bestScore) then
					bestScore = score
					bestSide = s
				end
			end
		end

		return bestSide, clear
	end,
	begin = function (bf)
		local inBattle = bf.mode == "battle"

		bf._detourFrame = (bf._detourFrame or 0) + 1

		for pass = 1, 2 do
			local units = bf.allies

			if pass == 2 then
				units = bf.enemies
			end

			for _, unit in ipairs(units or {}) do
				if unit._detourShown then
					unit._detourShown = nil

					if unit.anim and unit.anim.name == "idle" then
						unit.anim.name = "walk" -- [?]
					end
				end

				if inBattle then
					unit._detourF = bf._detourFrame -- [?]
					unit._detourY0 = unit.y
					unit._detourX0 = unit.x
				end
			end
		end
	end,
	mid = function (bf)
		local frame = bf._detourFrame

		for pass = 1, 2 do
			local units = bf.allies

			if pass == 2 then
				units = bf.enemies
			end

			for _, unit in ipairs(units or {}) do
				if unit._detourF == frame then
					unit._detourY1 = unit.y
					unit._detourX1 = unit.x
				end
			end
		end
	end,
	finish = function (bf, dt, top, bot, allyHalf, enemyHalf, enemyHalfOf, minX, maxX)
		dt = tonumber(dt) or 0

		if not M.detour.enabled or bf.mode ~= "battle" or dt <= 0 then
			return
		end

		local cfg = {
			top = tonumber(top) or 0,
			bot = tonumber(bot) or 0,
			allyHalf = tonumber(allyHalf) or 16,
			enemyHalf = tonumber(enemyHalf) or 16,
			enemyHalfOf = enemyHalfOf,
			minX = tonumber(minX),
			maxX = tonumber(maxX)
		}
		local smooth = math.min(1, dt / M.detour.SMOOTH)
		local frame = bf._detourFrame

		for pass = 1, 2 do
			local units = bf.allies
			local side = "ally"

			if pass == 2 then
				side = "enemy"
				units = bf.enemies
			end

			for _, unit in ipairs(units or {}) do
				if unit._detourF == frame then
					updateDetour(bf, cfg, unit, side, dt, smooth)
				end
			end
		end
	end,
	present = function (bf, dt)
		if not M.detour.enabled or bf.mode ~= "battle" then
			return
		end

		dt = math.max(0, tonumber(dt) or 0)

		for pass = 1, 2 do
			local units = bf.allies
			local getter = bf.getUnitAssetForAlly

			if pass == 2 then
				getter = bf.getUnitAssetForEnemy
				units = bf.enemies
			end

			for _, unit in ipairs(units or {}) do
				local anim = unit.anim
				local still = unit._detourF == bf._detourFrame and math.abs((unit.x or 0) - (unit._detourX0 or 0)) + math.abs((unit.y or 0) - (unit._detourY0 or 0)) < math.max(0.05, (unit._detourLen or 0) * 0.4)

				if unit._detourWait and still and (unit._detourProg or 1) < M.detour.PROGRESS and anim and anim.name == "walk" and isAlive(unit) and type(getter) == "function" then -- [?]
					local asset = getter(bf, unit)

					if asset and asset.animations and asset.animations.idle then
						local idle = asset.animations.idle
						local frames = math.max(1, math.floor(tonumber(idle.frames) or 1))
						local speed = math.max(0.01, tonumber(idle.speed) or 0.15)
						local shown = unit._detourIdle or {
							t = 0,
							frame = 1
						}

						unit._detourIdle = shown
						shown.t = shown.t + dt

						while speed <= shown.t do
							shown.t = shown.t - speed
							shown.frame = shown.frame % frames + 1
						end

						if frames < shown.frame then
							shown.frame = 1
						end

						unit._detourShown = {
							frame = anim.frame,
							t = anim.t
						}
						anim.t = shown.t
						anim.frame = shown.frame
						anim.name = "idle"
					end
				elseif not unit._detourWait then
					unit._detourIdle = nil
				end
			end
		end
	end
}

-- Stage-6 rift geometry. The ROW_TOP / ROW_BOT / GRID_H constants are
-- immutable numeric upvalues of the original closures (opaque grid rows).
local RIFT_ROW_TOP = 101
local RIFT_ROW_BOT = 108
local RIFT_GRID_H = 130

M.stage6_rift = {
	blocksWorldPoint = function (bf, x, y)
		if stageOf(bf) ~= 6 then
			return false
		end

		local grid = riftGrid(bf)
		local area = bf and bf.area

		return grid and area and pointOpaque(grid, area, x, y) or false
	end,
	blockedRect = function (bf, rect)
		if stageOf(bf) ~= 6 then
			return nil
		end

		if not rect and (not bf or not bf.area) or not tonumber(rect.w) or not tonumber(rect.h) or rect.w <= 0 or rect.h <= 0 then
			return nil
		end

		return {
			x = tonumber(rect.x) or 0,
			y = (tonumber(rect.y) or 0) + rect.h * RIFT_ROW_TOP / RIFT_GRID_H,
			w = rect.w,
			h = rect.h * (RIFT_ROW_BOT - RIFT_ROW_TOP) / RIFT_GRID_H
		}
	end,
	entityLane = function (bf, unit, size)
		if stageOf(bf) ~= 6 or not unit then
			return nil
		end

		local grid = riftGrid(bf)
		local area = bf and bf.area

		if not grid or not area then
			return nil
		end

		local epoch = bf._geoEpoch
		local memo = unit._laneMemo

		if epoch and memo and memo.epoch == epoch and memo.x == unit.x and memo.y == unit.y and memo.size == size and memo.kind == unit.kind and memo.side == unit.side and memo.area == area then
			return memo.lane
		end

		local offX, offY = footPointOffset(bf, unit, size)
		local lane = gridLaneSide(grid, area, (tonumber(unit.x) or 0) + offX, (tonumber(unit.y) or 0) + offY)

		if epoch then
			memo = memo or {}
			unit._laneMemo = memo
			memo.size = size
			memo.y = unit.y
			memo.x = unit.x
			memo.epoch = epoch
			memo.lane = lane
			memo.area = area
			memo.side = unit.side
			memo.kind = unit.kind
		end

		return lane
	end,
	bodyLane = function (bf, unit)
		if stageOf(bf) ~= 6 or not unit or unit._stage6CrossLane == true or unit.riftCenterLane or unit.starJudgeProjectile or isCrystalWall(unit) then
			return nil
		end

		return M.stage6_rift.entityLane(bf, unit)
	end,
	acrossRift = function (bf, a, b)
		local laneA = M.stage6_rift.bodyLane(bf, a)

		if laneA == nil then
			return false
		end

		local laneB = M.stage6_rift.bodyLane(bf, b)

		return laneB ~= nil and laneA ~= laneB
	end,
	staysOnBank = function (bf, unit, x, y)
		local lane = M.stage6_rift.bodyLane(bf, unit)

		if lane == nil then
			return true
		end

		local grid = riftGrid(bf)
		local area = bf and bf.area

		if not grid or not area then
			return true
		end

		local offX, offY = footPointOffset(bf, unit)
		local px = (tonumber(x) or 0) + offX
		local py = (tonumber(y) or 0) + offY

		return not pointOpaque(grid, area, px, py) and gridLaneSide(grid, area, px, py) == lane
	end,
	makeWaveLayout = function (listA, listB, mirrored)
		local layout = {}
		local lanes = {}

		expandWaveEntries(layout, lanes, listA, mirrored and "lower" or "upper")
		expandWaveEntries(layout, lanes, listB, mirrored and "upper" or "lower")

		layout._stage6Lanes = lanes
		layout._stage6Mirrored = mirrored == true

		return layout
	end,
	forceWaveLayoutLane = function (layout, lane)
		if type(layout) ~= "table" or lane ~= "upper" and lane ~= "lower" then
			return layout
		end

		layout._stage6Lanes = layout._stage6Lanes or {}

		for i = 1, #layout do
			layout._stage6Lanes[i] = lane
		end

		return layout
	end,
	majorityPlayerLane = function (bf)
		if stageOf(bf) ~= 6 then
			return nil, 0, 0, 0
		end

		local allies = bf and bf.allies or nil
		local units = allies and #allies > 0 and allies or bf and bf.rosterUnits or {}
		local upper = 0
		local lower = 0

		for _, unit in ipairs(units) do
			local sym = unit and unit.sym
			local isEnemySym = unit and (unit.isShadowMinion == true or type(sym) == "string" and sym:find("ENEMY_", 1, true) == 1)

			if unit and unit.dying ~= true and unit.alive ~= false and (tonumber(unit.hp) or 1) > 0 and not isEnemySym then
				local lane = M.stage6_rift.entityLane(bf, unit)

				if lane == -1 then
					upper = upper + 1
				elseif lane == 1 then
					lower = lower + 1
				end
			end
		end

		local total = upper + lower

		if lower < upper then
			return "upper", total, upper, lower
		elseif upper < lower then
			return "lower", total, upper, lower
		end

		return nil, total, upper, lower
	end,
	placeEntityInLane = function (bf, unit, lane, size, minY, maxY)
		if stageOf(bf) ~= 6 or not unit then
			return false
		end

		if lane ~= "upper" and lane ~= "lower" and lane ~= "center" then
			return false
		end

		local grid = riftGrid(bf)
		local area = bf and bf.area

		if not grid or not area then
			return false
		end

		local _, offY = footPointOffset(bf, unit, size)
		local topEdge = (tonumber(area.y) or 0) + area.h * RIFT_ROW_TOP / grid.height
		local botEdge = (tonumber(area.y) or 0) + area.h * RIFT_ROW_BOT / grid.height
		local lo = tonumber(minY) or tonumber(area.y) or 0
		local hi = tonumber(maxY) or (tonumber(area.y) or 0) + area.h

		if lane ~= "center" then
			local placeLo = lo
			local placeHi = hi

			if lane ~= "upper" then
				placeLo = math.max(placeLo, botEdge - offY + 1)
			else
				placeHi = math.min(placeHi, topEdge - offY - 1)
			end

			if placeHi < placeLo then
				unit.y = math.max(lo, math.min(hi, (placeLo + placeHi) * 0.5))
			else
				local randomFn = love and love.math and love.math.random or math.random

				unit.y = placeLo + (placeHi - placeLo) * (0.2 + (randomFn() or 0.5) * 0.6)
			end

			unit._stage6CrossLane = nil
		else
			local mid = (topEdge + botEdge) * 0.5

			if unit.starJudgeProjectile or unit.riftCenterLane then
				mid = math.min(mid + 2, botEdge)
			end

			unit.y = mid - offY
			unit._stage6CrossLane = true
		end

		unit._stage6WaveLane = lane

		if unit.baseY ~= nil then
			unit.baseY = unit.y
		end

		return true
	end,
	hoverLift = function (unit, scale)
		if (tonumber(unit and unit.hoverHeight) or 0) <= 0 then
			return 0
		end

		local height = tonumber(unit.hoverHeight) or 0
		local lift = height + math.max(0, math.min(height, tonumber(unit.hoverBobAmplitude) or 0)) * math.sin((tonumber(unit.spawnT) or 0) * math.max(0, tonumber(unit.hoverBobSpeed) or 2.4))

		if scale then
			return math.floor(lift * scale + 0.5)
		end

		return lift
	end,
	enforceCenterLane = function (bf, unit, size)
		if not bf or not unit or not unit.starJudgeProjectile and not unit.riftCenterLane or stageOf(bf) ~= 6 then
			return false
		end

		if not M.stage6_rift.placeEntityInLane(bf, unit, "center", size) then
			return false
		end

		if unit._kb then
			unit._kb.vy = 0
		end

		return true
	end,
	findProtectingCrystalWall = function (bf, enemy)
		if stageOf(bf) ~= 6 or not enemy or enemy.side ~= "enemy" or enemy.isCrystalGuardWall == true then
			return nil
		end

		local lane = M.stage6_rift.entityLane(bf, enemy)

		if lane == nil then
			return nil
		end

		local best, bestDist = nil, nil

		for _, wall in ipairs(bf and bf.enemies or {}) do
			if isCrystalWall(wall) and M.stage6_rift.entityLane(bf, wall) == lane and not require("src.game.unit_abilities").dimensional_duel.separated(bf, wall, enemy) and (enemy == wall._crystalGuardOwner or ((tonumber(enemy.x) or 0) - (tonumber(wall.x) or 0)) * ((tonumber(wall._crystalGuardFrontDirection) or -1) >= 0 and 1 or -1) <= -2) then
				local dist = math.abs((tonumber(enemy.x) or 0) - (tonumber(wall.x) or 0))

				if bestDist == nil or dist < bestDist then
					bestDist = dist
					best = wall
				end
			end
		end

		return best
	end,
	targetAllowed = function (bf, attacker, target)
		if not require("src.game.combat").enemy_entry.canBeTargeted(bf, target) then
			return false
		end

		if target and target._starJudgeScaleAirborne and not require("src.game.enemy_skills").star_judge.canBeTargeted(target, attacker) then
			return false
		end

		if attacker and target and (attacker._dimensionalDuel or target._dimensionalDuel or attacker._skyborne or target._skyborne) and require("src.game.unit_abilities").dimensional_duel.separated(bf, attacker, target) then
			return false
		end

		if stageOf(bf) ~= 6 or not attacker or not target then
			return true
		end

		local laneA = M.stage6_rift.entityLane(bf, attacker)

		if attacker.side == "ally" and target.side == "enemy" and M.stage6_rift.findProtectingCrystalWall(bf, target) then
			return false
		end

		if attacker._stage6CrossLane == true or target._stage6CrossLane == true then
			return true
		end

		if attacker.side == "enemy" and target.side == "ally" then
			local laneB = M.stage6_rift.entityLane(bf, target)

			return M.stage6_rift.entityLane(bf, attacker) == nil or laneB == nil or laneA == laneB
		end

		if isCrystalWall(attacker) or M.stage6_rift.isFlying(attacker) then -- [?]
			return true
		end

		local laneB = M.stage6_rift.entityLane(bf, target)

		return M.stage6_rift.entityLane(bf, attacker) == nil or laneB == nil or laneA == laneB
	end,
	clampGroundPointToLane = function (bf, lane, x, y)
		local area = bf and bf.area

		if stageOf(bf) ~= 6 or not lane or not area or not tonumber(area.h) or area.h <= 0 then
			return x, y
		end

		local bound = (tonumber(area.y) or 0) + (lane < 0 and RIFT_ROW_TOP - 0.5 or RIFT_ROW_BOT + 0.5) * area.h / RIFT_GRID_H

		return x, lane < 0 and math.min(y, bound) or math.max(y, bound)
	end,
	clampDestinationToLane = function (bf, unit, x, y, size)
		if stageOf(bf) ~= 6 or not unit or unit._stage6CrossLane == true then
			return x, y
		end

		local lane = M.stage6_rift.entityLane(bf, unit, size)
		local area = bf and bf.area

		if not lane or not area or not tonumber(area.h) or area.h <= 0 then
			return x, y
		end

		local _, offY = footPointOffset(bf, unit, size)
		local bound = (tonumber(area.y) or 0) + (lane < 0 and RIFT_ROW_TOP - 0.5 or RIFT_ROW_BOT + 0.5) * area.h / RIFT_GRID_H - offY

		return x, lane < 0 and math.min(y, bound) or math.max(y, bound)
	end,
	adjustRangedChaseVector = function (bf, attacker, target, dx, dy, flag)
		local vx = tonumber(dx) or 0
		local vy = tonumber(dy) or 0

		if attacker and (attacker.starJudgeProjectile or attacker.riftCenterLane) and stageOf(bf) == 6 then
			return vx, 0
		end

		if flag ~= true or stageOf(bf) ~= 6 or not attacker or not target or isCrystalWall(attacker) or attacker._stage6CrossLane == true then
			return vx, vy
		end

		local laneA = M.stage6_rift.entityLane(bf, attacker)
		local laneB = M.stage6_rift.entityLane(bf, target)

		if laneA ~= nil and laneB ~= nil and (laneA ~= laneB or target._stage6CrossLane == true) then
			local grid = riftGrid(bf)
			local area = bf and bf.area

			if bf and area and grid and tonumber(area.h) and area.h > 0 then
				local _, offY = footPointOffset(bf, attacker)

				return vx, (tonumber(area.y) or 0) + (laneA < 0 and RIFT_ROW_TOP - 0.5 or RIFT_ROW_BOT + 0.5) * area.h / grid.height - offY - (tonumber(attacker.y) or 0)
			end
		end

		return vx, vy
	end,
	entityStandingOnRift = function (bf, unit, size)
		if stageOf(bf) ~= 6 or not unit or isCrystalWall(unit) or unit._stage6CrossLane == true then
			return false
		end

		local grid = riftGrid(bf)
		local area = bf and bf.area

		if not grid or not area then
			return false
		end

		local offX, offY = footPointOffset(bf, unit, size)

		return pointOpaque(grid, area, (tonumber(unit.x) or 0) + offX, (tonumber(unit.y) or 0) + offY)
	end,
	resolvePlacement = function (bf, unit, size)
		if not M.stage6_rift.entityStandingOnRift(bf, unit, size) then
			return false
		end

		local grid = riftGrid(bf)
		local area = bf.area
		local offX, offY = footPointOffset(bf, unit, size)
		local safeX = tonumber(unit._stage6RiftPlacementSafeX)
		local safeY = tonumber(unit._stage6RiftPlacementSafeY)

		if safeX and safeY and not pointOpaque(grid, area, safeX + offX, safeY + offY) then
			unit.y = safeY
			unit.x = safeX
		else
			local gx, gy = gridPoint(grid, area, (tonumber(unit.x) or 0) + offX, (tonumber(unit.y) or 0) + offY) -- [?]
			local cellX, cellY = nearestOpenCell(grid, gx, gy) -- [?]

			if cellX then
				placeEntityAtCell(unit, grid, area, cellX, cellY, offX, offY, gx) -- [?]
			end
		end

		return true
	end,
	resolveSpawn = function (bf, unit, size)
		if M.stage6_rift.enforceCenterLane(bf, unit, size) then
			return true
		end

		if stageOf(bf) ~= 6 or not unit or isCrystalWall(unit) then
			return false
		end

		local resolved = M.stage6_rift.resolvePlacement(bf, unit, size)
		local x = tonumber(unit.x) or 0
		local y = tonumber(unit.y) or 0

		unit._stage6RiftSafeX = x
		unit._stage6RiftSafeY = y
		unit._stage6RiftPlacementSafeX = x
		unit._stage6RiftPlacementSafeY = y

		if unit.baseX ~= nil then
			unit.baseX = x
		end

		if unit.baseY ~= nil then
			unit.baseY = y
		end

		return resolved
	end,
	resolveAll = function (bf, sizeA, sizeB)
		if not bf then
			return 0
		end

		if stageOf(bf) ~= 6 then
			for _, ally in ipairs(bf.allies or {}) do
				clearRiftSafe(ally)
			end

			for _, enemy in ipairs(bf.enemies or {}) do
				clearRiftSafe(enemy)
			end

			return 0
		end

		local count = 0

		for _, ally in ipairs(bf.allies or {}) do
			if ally and ally.alive ~= false and not ally.dying and M.stage6_rift.resolveEntity(bf, ally, sizeA) then
				count = count + 1
			end
		end

		for _, enemy in ipairs(bf.enemies or {}) do
			if enemy and enemy.alive ~= false and not enemy.dying and M.stage6_rift.resolveEntity(bf, enemy, sizeB) then
				count = count + 1
			end
		end

		return count
	end,
	resolveRosterAll = function (bf)
		if not bf then
			return 0
		end

		local count = 0

		for _, unit in ipairs(bf.rosterUnits or {}) do
			if unit and not unit._held then
				if M.stage6_rift.resolveEntity(bf, unit) then
					count = count + 1
				end

				unit._stage6RiftPlacementSafeX = tonumber(unit.x)
				unit._stage6RiftPlacementSafeY = tonumber(unit.y)
			end
		end

		return count
	end,
	isFlying = function (unit)
		if not unit then
			return false
		end

		if unit.flying == true or unit.isFlying == true or unit.airborne == true or unit._airborne == true then
			return true
		end

		if unit._marshDriveAir or unit._greatswordRiderMarshLeap or unit._spaceCavalryGravityJump or unit._spaceWizardExchangeMotion then
			return true
		end

		if unit._highDemonDrive and unit._highDemonDrive.airborne then
			return true
		end

		if unit._clawedDemonLeap and unit._clawedDemonLeap.phase == "flight" then
			return true
		end

		return unit._hellEnforcerExecution and unit._hellEnforcerExecution.phase == "leap" or false
	end,
	isRangedCombatant = function (unit)
		if not unit then
			return false
		end

		if unit.ranged == true or unit.isRanged == true or unit.attackType == "ranged" then
			return true
		end

		local role = tostring(unit.role or "")

		if role == "archer" or role == "mage" then
			return true
		end

		if RANGED_ENEMY_NAMES[tostring(unit.kind or "")] or RANGED_ENEMY_NAMES[tostring(unit.skin or "")] then
			return true
		end

		return (tonumber(unit.distance) or 0) >= 70
	end
}

M.stage6_rift.resolveEntity = function (bf, unit, size) -- [?]
	if not bf or not unit then
		return false
	end

	if M.stage6_rift.enforceCenterLane(bf, unit, size) then
		return true
	end

	if stageOf(bf) ~= 6 or isCrystalWall(unit) then
		clearRiftSafe(unit)

		return false
	end

	if unit._stage6CrossLane == true then
		unit._stage6RiftSafeX = tonumber(unit.x) or 0
		unit._stage6RiftSafeY = tonumber(unit.y) or 0

		return false
	end

	local grid = riftGrid(bf)
	local area = bf.area

	if not grid or not area or not area.w or not area.h or area.w <= 0 or area.h <= 0 then
		clearRiftSafe(unit)

		return false
	end

	local startX = tonumber(unit.x) or 0
	local startY = tonumber(unit.y) or 0
	local safeX = tonumber(unit._stage6RiftSafeX) or startX
	local safeY = tonumber(unit._stage6RiftSafeY) or startY
	local offX, offY = footPointOffset(bf, unit, size)
	local footX = startX + offX
	local footY = startY + offY
	local moved = false

	if pointOpaque(grid, area, safeX + offX, safeY + offY) then
		local gx, gy = gridPoint(grid, area, footX, footY) -- [?]
		local cellX, cellY = nearestOpenCell(grid, gx, gy) -- [?]

		if cellX then
			placeEntityAtCell(unit, grid, area, cellX, cellY, offX, offY, gx) -- [?]

			moved = true
		end
	else
		local gx, gy = gridPoint(grid, area, footX, footY) -- [?]
		local blocked, frac = segmentBlocked(grid, area, gx, gy, footX, footY) -- [?]

		if not blocked then
			unit._stage6RiftSlideSign = nil
		else
			moved = true

			local dx = startX - safeX
			local dy = startY - safeY
			local slideX, slideY, slideScore = nil, nil, nil

			if not segmentBlocked(grid, area, gx, gy, startX + offX, safeY + offY) and math.abs(dx) > 0.0001 then -- [?]
				slideX = startX
				slideY = safeY
				slideScore = dx * dx
			end

			local dyScore = dy * dy

			if not segmentBlocked(grid, area, gx, gy, safeX + offX, startY + offY) and math.abs(dy) > 0.0001 and (slideScore == nil or slideScore < dyScore) then -- [?]
				slideX = safeX
				slideY = startY
				slideScore = dyScore
			end

			if slideScore == nil and math.abs(dx) > 0.0001 then
				local dist = math.sqrt(dx * dx + dy * dy)

				if dist > 0.0001 then
					local sign = tonumber(unit._stage6RiftSlideSign)

					if sign ~= -1 and sign ~= 1 then
						sign = math.floor((safeX + safeY) * 10) % 2 == 0 and -1 or 1
					end

					local nx = -dy / dist
					local ny = dx / dist

					for pass = 1, 2 do
						local s = pass == 1 and sign or -sign

						if not segmentBlocked(grid, area, gx, gy, safeX + nx * dist * s + offX, safeY + ny * dist * s + offY) then -- [?]
							slideX = safeX + nx * dist * s
							slideY = safeY + ny * dist * s
							unit._stage6RiftSlideSign = s

							break
						end
					end
				end
			end

			if not slideX then
				unit.x = safeX + dx * (frac or 0) -- [?]
				unit.y = safeY + dy * (frac or 0) -- [?]
			else
				unit.y = slideY
				unit.x = slideX
			end
		end
	end

	if moved then
		unit._kb = nil
		unit._posLerp = nil
	end

	unit._stage6RiftSafeX = tonumber(unit.x) or startX
	unit._stage6RiftSafeY = tonumber(unit.y) or startY

	return moved
end

M.backline_thrust = {
	matches = function (unit)
		if not unit or unit.sym ~= "S" or tonumber(unit.rank) ~= 1 then
			return false
		end

		for _, field in ipairs({
			"subclass",
			"subclassName",
			"subclassKey"
		}) do
			local value = unit[field]

			if value == "랜서" or value == "Lancer" or value == "랜서 (Lancer)" then
				return true
			end
		end

		return false
	end,
	select = function (bf, attacker, anchor, distFn, predFn, size)
		if not M.backline_thrust.matches(attacker) or not bf or not bf.enemies then
			if attacker then
				attacker._backlineThrustTarget = nil
				attacker._backlineThrustFront = nil
			end

			return nil, nil
		end

		local cached = attacker._backlineThrustTarget

		if cached and thrustTargetAllowed(bf, attacker, cached, anchor, size) and distFn(attacker, cached) <= 25600 then
			return attacker._backlineThrustFront, cached
		end

		attacker._backlineThrustTarget = nil
		attacker._backlineThrustFront = nil

		local front, frontDist = nil, nil

		for _, enemy in ipairs(bf.enemies) do
			local dist = distFn(attacker, enemy)

			if thrustTargetAllowed(bf, attacker, enemy, anchor, size) and predFn(attacker, enemy) and dist <= 3600 and (not front or dist < frontDist) then
				frontDist = dist
				front = enemy
			end
		end

		if not front then
			return nil, nil
		end

		local target = thrustSelect(bf, attacker, front, anchor, distFn, size)

		if target then
			attacker._backlineThrustTarget = target
			attacker._backlineThrustFront = front
		end

		return front, target
	end
}

M.placement_area = {
	regions = function (bf, gap, extraTop)
		if not bf or type(bf.getRosterClamp) ~= "function" then
			return {}
		end

		local clamp1, clamp2, clamp3, clamp4 = bf:getRosterClamp()
		local minX = tonumber(clamp1) or 0
		local maxX = tonumber(clamp2) or 0
		local minY = tonumber(bf.groundTopY)
		local maxY = tonumber(bf.groundBotY)

		if minY == nil or maxY == nil then
			local half = math.max(16, math.floor(math.max(32, tonumber(bf.ui and bf.ui.battle and bf.ui.battle.allySize32) or 32) / 32) * 16)

			minY = (tonumber(clamp3) or 0) - half
			maxY = (tonumber(clamp4) or 0) + half
		end

		local area = bf.area
		local ui = bf.ui

		if area and ui then
			local pad = math.max(0, math.floor(12 * (tonumber(ui.scale) or 1)))

			minX = (tonumber(area.x) or 0) + pad
			maxX = (tonumber(area.x) or 0) + (tonumber(area.w) or 0) - pad
		end

		maxY = tonumber(maxY) or 0
		minY = (tonumber(minY) or 0) + math.max(0, tonumber(extraTop) or 0)

		if maxX < minX or maxY < minY then
			return {}
		end

		local rect = M.stage6_rift and M.stage6_rift.blockedRect and M.stage6_rift.blockedRect(bf, bf.area)

		if not rect then
			return {
				{
					minX = minX,
					maxX = maxX,
					minY = minY,
					maxY = maxY
				}
			}
		end

		local gapPx = math.max(0, tonumber(gap) or 0)
		local upperMaxY = math.min(maxY, (tonumber(rect.y) or minY) - gapPx)
		local lowerMinY = math.max(minY, (tonumber(rect.y) or minY) + (tonumber(rect.h) or 0) + gapPx)
		local list = {}

		if minY <= upperMaxY then
			list[#list + 1] = {
				minX = minX,
				maxX = maxX,
				minY = minY,
				maxY = upperMaxY
			}
		end

		if lowerMinY <= maxY then
			list[#list + 1] = {
				minX = minX,
				maxX = maxX,
				minY = lowerMinY,
				maxY = maxY
			}
		end

		return list
	end,
	randomPoint = function (bf, gap, extraTop)
		local regions = M.placement_area.regions(bf, gap, extraTop)

		if #regions <= 0 then
			return nil, nil
		end

		local randomFn = love and love.math and love.math.random or math.random -- [?]
		local total = 0

		for _, region in ipairs(regions) do
			region._sampleArea = math.max(1, math.max(0, region.maxX - region.minX) * math.max(0, region.maxY - region.minY))
			total = total + region._sampleArea
		end

		local roll = randomFn() * total
		local chosen = regions[#regions]

		for _, region in ipairs(regions) do
			roll = roll - region._sampleArea -- [?]

			if roll <= 0 then
				chosen = region

				break
			end
		end

		return chosen.minX + (chosen.maxX - chosen.minX) * randomFn(), chosen.minY + (chosen.maxY - chosen.minY) * randomFn()
	end,
	clampPoint = function (bf, x, y, gap, extraTop)
		local regions = M.placement_area.regions(bf, gap, extraTop)

		if #regions <= 0 then
			return x, y
		end

		local px = tonumber(x) or 0
		local py = tonumber(y) or 0
		local bestX, bestY, bestDist = nil, nil, nil

		for _, region in ipairs(regions) do
			local cx = math.max(region.minX, math.min(region.maxX, px))
			local cy = math.max(region.minY, math.min(region.maxY, py))
			local dx = cx - px
			local dy = cy - py
			local dist = dx * dx + dy * dy

			if bestDist == nil or dist < bestDist then
				bestDist = dist
				bestY = cy
				bestX = cx
			end
		end

		return bestX, bestY
	end
}

M.faction = {
	disable = function (bf, flag)
		if not bf then
			return false
		end

		bf.factionSynergy = nil

		require("src.game.item").setGearBonus(0, 0)

		for _, ally in ipairs(bf.allies or {}) do
			resetFactionUnit(ally, flag)
		end

		return true
	end,
	gearOf = function (bf)
		local value, _, tierIndex = factionData.getSynergyValue("engineer", factionData.countUniqueTypes(bf and bf.rosterUnits or {}).engineer or 0)

		return value or 0, value and tierIndex >= (factionData.getSynergyDef("engineer").trainingFromTier or 2) and value or 0, value
	end,
	prepareGear = function (bf)
		local gear, trained, value = M.faction.gearOf(bf)

		require("src.game.item").setGearBonus(gear, trained)

		return value
	end,
	beginBattle = function (bf)
		if not bf then
			return nil
		end

		M.faction.disable(bf, false)

		if not factionData.isEnabled() then
			return nil
		end

		local state = {
			tribeActive = false,
			miracleUsed = false,
			deaths = 0,
			counts = factionData.countUniqueTypes(bf.rosterUnits or {})
		}
		local counts = state.counts

		for _, id in ipairs(factionData.ids) do
			local value, required, tierIndex = factionData.getSynergyValue(id, counts[id] or 0)

			state[id] = {
				count = counts[id] or 0,
				value = value,
				required = required,
				tierIndex = tierIndex
			}
		end

		state.tribeActive = state.tribe.value ~= nil
		bf.factionSynergy = state

		require("src.game.achievements").onSynergy(bf, state)
		M.faction.prepareGear(bf)

		for _, ally in ipairs(bf.allies or {}) do
			ally._factionForestRecoveryUsed = nil
			ally._factionForestLastHP = tonumber(ally.hp)
			ally._factionShieldHP = nil
			ally._factionShieldMax = nil
			ally._factionShieldHitT = nil
			ally._factionShieldLastHP = tonumber(ally.hp)
			ally._factionAspdBonus = nil
			ally._miracleRise = nil
			ally._miracleHidden = nil
			ally._miracleDown = nil

			local faction = unitFactionId(ally)

			if faction == "empire" and state.empire.value then
				local shield = percentAmount(ally.maxhp or ally.hp or 1, state.empire.value)

				ally._factionShieldHP = shield
				ally._factionShieldMax = shield
				ally._factionShieldHitT = 0.45
				ally.hpbarShowT = math.max(ally.hpbarShowT or 0, 1)
			elseif faction == "tribe" and state.tribeActive then
				ally._factionAspdBonus = state.tribe.value * 0.01
			end
		end

		return state
	end,
	modifyOutlawDamage = function (bf, target, dmg, source)
		dmg = math.max(0, tonumber(dmg) or 0)

		if not target or not source or source.side ~= "ally" then
			return dmg
		end

		local faction = unitFactionId(source)

		if faction == "outlaw" then
			local value = synergyValue(bf, "outlaw")

			if not value then
				return dmg
			end

			if math.max(0, tonumber(target.hp) or 0) / math.max(1, tonumber(target.maxhp or target.hp or 1) or 1) > 0.4 then
				return dmg
			end

			source._factionOutlawProcT = 0.18

			return dmg * (1 + value * 0.01)
		elseif faction == "undead" then
			return dmg * M.faction.auraOfDeathMul(bf, source)
		elseif faction == "abyss" then
			return dmg * M.faction.abyssGrudgeMul(bf, source, target)
		end

		return dmg
	end,
	auraOfDeathMul = function (bf, unit)
		if unitFactionId(unit) ~= "undead" then
			return 1
		end

		local value = synergyValue(bf, "undead")
		local deaths = bf and bf.factionSynergy and bf.factionSynergy.deaths or 0

		if not value or deaths <= 0 then
			return 1
		end

		return 1 + value * deaths * 0.01
	end,
	applyStatPreview = function (stats, unit, bf)
		if not stats or not unit or not bf or bf.mode ~= "battle" or unit.side == "enemy" then
			return
		end

		local mul = M.faction.auraOfDeathMul(bf, unit)

		if mul > 1 then
			stats.atk = (stats.atk or 0) * mul
			stats.atkBuffActive = true
			stats.auraOfDeathActive = true
		end
	end,
	scaleSkillDamage = function (bf, unit, dmg, school)
		if not school or unitFactionId(unit) ~= "arcane" then
			return dmg
		end

		local value = synergyValue(bf, "arcane")

		if not value then
			return dmg
		end

		return dmg * (1 + value * 0.01)
	end,
	healMultiplier = function (bf, unit)
		local value = synergyValue(bf, "holy")

		if not value or not unit or unit.side == "enemy" or unit.isGuardianGolem then
			return 1
		end

		return 1 + value * 0.01
	end,
	onEnemyDeath = function (bf, dead)
		if not factionData.isEnabled() or not dead then
			return false
		end

		countUndeadDeath(bf)

		return true
	end,
	tick = function (bf, dt)
		if bf and bf.factionSynergy then
			local state = bf.factionSynergy

			state.clock = (tonumber(state.clock) or 0) + math.max(0, tonumber(dt) or 0)
		end
	end,
	markAbyssGrudge = function (bf, source, target, flags)
		if not synergyValue(bf, "abyss") or unitFactionId(source) ~= "abyss" or not isDirectHit(source) or not isCleanDamage(target, flags) then -- [?]
			return false
		end

		target._abyssGrudgeUntil = waveTimeAccA(bf) + (tonumber(factionData.getSynergyDef("abyss").markDuration) or 5)

		return true
	end,
	abyssGrudgeLeft = function (bf, unit)
		if not tonumber(unit and unit._abyssGrudgeUntil) or not synergyValue(bf, "abyss") then
			return 0
		end

		local left = tonumber(unit._abyssGrudgeUntil) - waveTimeAccA(bf)
		local duration = tonumber(factionData.getSynergyDef("abyss").markDuration) or 5

		if left <= 0 or left > duration + 0.001 then
			return 0
		end

		return left
	end,
	abyssGrudgeMul = function (bf, source, target)
		local value = synergyValue(bf, "abyss")

		if not value or unitFactionId(source) ~= "abyss" or M.faction.abyssGrudgeLeft(bf, target) <= 0 then
			return 1
		end

		return 1 + value * 0.01
	end,
	abyssGrudged = function (bf, unit)
		return M.faction.abyssGrudgeLeft(bf, unit) > 0
	end,
	absorbEmpireShield = function (unit, dmg, bf, useMeter)
		local amount = math.max(0, math.floor(tonumber(dmg) or 0))

		if not factionData.isEnabled() then
			return amount, 0
		end

		local shieldHp = math.max(0, math.floor(tonumber(unit and unit._factionShieldHP) or 0))

		if amount <= 0 or shieldHp <= 0 then
			return amount, 0
		end

		local absorbed = math.min(amount, shieldHp)

		if useMeter then
			require("src.game.combat").battle_meter.shieldFrom(unit, absorbed, "synergy:empire")
		end

		unit._factionShieldHP = shieldHp - absorbed
		unit._factionShieldHitT = 0.35
		unit.hpbarShowT = math.max(unit.hpbarShowT or 0, 1)

		return amount - absorbed, absorbed
	end,
	pollEmpireShield = function (bf, unit)
		if not factionData.isEnabled() then
			return 0
		end

		if not unit then
			return 0
		end

		local hp = tonumber(unit.hp) or 0
		local lost = math.max(0, (tonumber(unit._factionShieldLastHP) or hp) - hp)
		local shieldHp = math.max(0, tonumber(unit._factionShieldHP) or 0)

		if lost <= 0 or shieldHp <= 0 then
			unit._factionShieldLastHP = hp

			return 0
		end

		local _, absorbed = M.faction.absorbEmpireShield(unit, lost, bf)

		unit.hp = math.min(math.max(1, tonumber(unit.maxhp or unit.hp or 1) or 1), hp + absorbed)
		unit._factionShieldLastHP = unit.hp

		return absorbed
	end,
	tryForestRecovery = function (bf, unit, prevHp)
		if not factionData.isEnabled() then
			return 0
		end

		local value = synergyValue(bf, "forest")

		if not value or not unit or unitFactionId(unit) ~= "forest" or unit._factionForestRecoveryUsed then
			return 0
		end

		local maxhp = math.max(1, tonumber(unit.maxhp or unit.hp or 1) or 1)
		local hp = tonumber(unit.hp) or 0

		if (tonumber(prevHp) or tonumber(unit._factionForestLastHP) or maxhp) <= maxhp * 0.5 or hp > maxhp * 0.5 then
			unit._factionForestLastHP = hp

			return 0
		end

		unit._factionForestRecoveryUsed = true

		local before = math.max(0, hp)

		unit.hp = math.min(maxhp, before + percentAmount(maxhp, value * M.faction.healMultiplier(bf, unit)))
		unit._factionForestLastHP = unit.hp

		local healed = math.max(0, unit.hp - before)

		if healed > 0 then
			require("src.game.combat").battle_meter.healed(unit, healed, nil, "synergy:forest")
			require("src.game.combat").guardian_golem.share(bf, unit, healed)
			healerPlus(bf, unit, healed)

			unit._factionForestRecoveryT = 0.72
		end

		return healed
	end,
	pollForestRecovery = function (bf, unit)
		if not unit then
			return 0
		end

		return M.faction.tryForestRecovery(bf, unit, unit._factionForestLastHP)
	end,
	onAllyDeath = function (bf, dead)
		if not factionData.isEnabled() then
			return false
		end

		if not (bf and bf.factionSynergy) then
			return false
		end

		countUndeadDeath(bf)

		local state = bf.factionSynergy

		dead._miracleDown = miracleSynergy(bf) and isRealAlly(dead) and not hasSelfDestructImprint(dead) or nil

		if not state.tribeActive or unitFactionId(dead) ~= "tribe" or not isRealAlly(dead) then
			return false
		end

		state.tribeActive = false

		local share = math.max(0, math.min(1, tonumber(factionData.getSynergyDef("tribe").fallenShare) or 0))

		for _, ally in ipairs(bf.allies or {}) do
			local bonus = math.max(0, tonumber(ally._factionAspdBonus) or 0)

			if bonus > 0 then
				local reduced = bonus * share

				if (tonumber(ally.coolTicks) or 0) > 0 and ally.coolTicks < 999999 then
					ally.coolTicks = math.max(1, math.ceil(ally.coolTicks * (1 + bonus) / (1 + reduced)))
				end

				ally._factionAspdBonus = reduced > 0 and reduced or nil
				ally._factionTribeMomentumLost = true
			end
		end

		return true
	end,
	updateMiracle = function (bf)
		local state = miracleSynergy(bf)

		if not state then
			return false
		end

		local living = 0
		local downed = {}

		for _, ally in ipairs(bf.allies or {}) do
			if ally.alive and isRealAlly(ally) then
				if not ally.dying then
					living = living + 1
				elseif ally._miracleDown and not ally.reviving and not ally.undyingSoulRising and not ally.selfDestructing and not ally._salvation then
					downed[#downed + 1] = ally
				end
			end
		end

		if #downed == 0 or living > 1 then
			return false
		end

		state.miracleUsed = true

		for _, ally in ipairs(bf.allies or {}) do
			ally._miracleDown = nil
		end

		for _, ally in ipairs(downed) do
			if ally._miracleHidden then
				ally._miracleRise = true
				ally._miracleHidden = nil
			end

			ally.reviving = true
			ally.reviveT = 0
			ally.deathT = nil
			ally.invuln = true
			ally._reviveHpFrac = state.celestial.value * 0.01
			ally._reviveAtkBoost = 0
			ally._reviveBuffDur = 0
			ally._factionForestLastHP = nil
			ally._factionShieldLastHP = nil

			if ally.anim and ally.anim.name ~= "death" then
				ally.anim.reverse = nil
				ally.anim.frame = 1
				ally.anim.t = 0
				ally.anim.name = "death"
			end
		end

		return true
	end,
	hideDowned = function (unit, asset)
		unit._miracleHidden = true
		unit.hitFlash = nil
		unit.hitShake = nil

		local frames = asset and asset.animations and asset.animations.death and asset.animations.death.frames

		if unit.anim then
			unit.anim.t = 0
			unit.anim.reverse = nil
			unit.anim.name = "death"
			unit.anim.frame = frames or unit.anim.frame or 1
		end
	end,
	endBattle = function (bf)
		require("src.game.item").setGearBonus(0, 0)

		for _, ally in ipairs(bf and bf.allies or {}) do
			ally._miracleRise = nil
			ally._miracleHidden = nil

			if ally._miracleDown then
				ally._miracleDown = nil

				if ally.alive and ally.dying and not ally.reviving then
					ally.alive = false
				end
			end
		end
	end,
	getFaction = function (unit)
		return unitFactionId(unit)
	end
}

M.start_guard = {
	canPrepare = function (bf)
		if not bf or bf.gameOver or bf.mode == "battle" or bf.wave and bf.wave.active then
			return false
		end

		if bf.classSelect or bf.imprintModal or bf._imprintModalResolve then
			return false
		end

		for _, unit in pairs(bf.rosterUnits or {}) do
			if unit and unit.needsClassSelect == true then
				return false
			end
		end

		for _, meta in pairs(bf.rosterSpawnMeta or {}) do
			if meta and meta.needsClassSelect == true then
				return false
			end
		end

		return true
	end,
	awakeningWaits = function (bf)
		local awakening = require("src.game.awakening")

		for _, unit in pairs(bf.rosterUnits or {}) do
			if unit and awakening.available(bf, unit) then
				return true
			end
		end

		return false
	end,
	canStart = function (bf)
		return M.start_guard.canPrepare(bf) and not require("src.ui.flow").core_select.hasPending(bf.ui) and not M.start_guard.awakeningWaits(bf)
	end,
	claim = function (bf)
		return M.start_guard.canStart(bf)
	end
}

M.swing_guard = {
	shotStaged = function (unit)
		if not unit or not unit.anim or unit.anim.name ~= "attack" then
			return false
		end

		for i = 1, #SHOT_READY_FIELDS do
			if unit[SHOT_READY_FIELDS[i]] then
				return true
			end
		end

		return false
	end,
	hitStaged = function (unit)
		local name = type(unit and unit.anim and unit.anim.name) == "string" and unit.anim.name or nil

		if type(name) ~= "string" or name:sub(1, 6) ~= "attack" then
			return false
		end

		local pending = require("src.game.awakening").PENDING_HITS

		for i = 1, #pending do
			if type(unit[pending[i]]) == "table" then
				return true
			end
		end

		return false
	end
}

return M
