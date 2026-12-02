-- projectiles.lua (reconstructed from LuaJIT bytecode)
-- Original: Slotbound-iOS/src/game/projectiles.lua (LuaJIT 2.1, stripped, GC64)
-- Module: registry of 39 projectile definitions. Each entry describes one
-- projectile kind: tuning constants plus the closures that spawn, launch,
-- update and render it. Built as a sequence of per-projectile blocks.

if jit then
	jit.off(true, true)
end

local ember_imp, rascal_imp, space_assassin_shuriken, space_hunter_projectile, space_wizard_projectile, space_hunter_gravity_arrow, starlight_paladin_projectile, star_priestess_hammer, ferret_tamer_projectile, imp_explosion, star_judge_projectile, cosmic_sovereign_projectile, combustion_blast_projectile, gunslinger_bullet, grenadier_bomb, timed_keg, cannoneer_projectile, spear_cyclone_area, cleansing_wave, call_of_the_plains, flame_descent, ground_sprite_mask, hunters_lens, eye_of_confusion, spellblade_vortex, arcane_collapse, arrow_rain, hollow_arrow, chain_snipe, rift_spear, chain_spear, spectral_rush, abyssal_ray, life_siphon, moon_bolt, shrink_ray, white_wave, guardian_sword, bolt_fusion

-- ===== ember_imp =====
do
	ember_imp = {}
	-- marker pixel color (bytes) scanned for in the attack frame
	local markerR, markerG, markerB = 159, 68, 60
	local function colorByte(value)
		return math.floor((tonumber(value) or 0) * 255 + 0.5)
	end
	local function squashScale(entity, base)
		local sx, sy = base, base
		local brace = entity and entity.braceSquash
		if brace and brace.t and brace.dur then
			local progress = math.max(0, math.min(1, (tonumber(brace.t) or 0) / math.max(1e-09, tonumber(brace.dur) or 0.18)))
			local s = (tonumber(brace.amt) or 0.25) * math.sin(progress * math.pi)
			sx = sx * (1 + s)
			sy = sy * (1 - s)
		end
		local curse = entity and entity.curseSquash
		if curse and curse.t and curse.dur then
			local progress = math.max(0, math.min(1, (tonumber(curse.t) or 0) / math.max(1e-09, tonumber(curse.dur) or 0.22)))
			local s = (tonumber(curse.amt) or 0.16) * math.sin(progress * math.pi)
			sx = sx * (1 + s)
			sy = sy * (1 - 0.72 * s)
		end
		return sx, sy
	end
	local function hitShakeOffset(entity)
		local shake = entity and entity.hitShake
		if not shake then
			return 0
		end
		if not shake.t then
			return 0
		end
		if not shake.dur then
			return 0
		end
		local progress = math.max(0, math.min(1, (tonumber(shake.t) or 0) / math.max(1e-09, tonumber(shake.dur) or 0.11)))
		local amp = math.floor((tonumber(shake.amp) or 2) * (1 - progress) + 0.5)
		if amp <= 0 then
			return 0
		end
		local sign = (math.floor((tonumber(shake.t) or 0) * 60) % 2 ~= 0) and 1 or -1
		return amp * sign
	end
	local function entityCenter(entity)
		if entity and entity._bodyColX and entity._bodyColY and entity._bodyColW and entity._bodyColH then
			return entity._bodyColX + entity._bodyColW * 0.5, entity._bodyColY + entity._bodyColH * 0.5
		end
		if entity and entity.colX and entity.colY and entity.colW and entity.colH then
			return entity.colX + entity.colW * 0.5, entity.colY + entity.colH * 0.5
		end
		return tonumber(entity and entity.x) or 0, tonumber(entity and entity.y) or 0
	end
	ember_imp.matches = function(unit)
		if not unit then
			return false
		end
		return unit.kind == "Ember Imp" or unit.kind == "불씨 임프" or unit.kind == "불씨 임프 (Ember Imp)" or unit.skin == "Ember Imp" or unit.skin == "불씨 임프" or unit.skin == "불씨 임프 (Ember Imp)"
	end
	ember_imp.findAttackMarker = function(sprite, frame)
		local frameW = tonumber(sprite and sprite.frameW) or 32
		local frameH = tonumber(sprite and sprite.frameH) or 32
		local attack = sprite and sprite.animations and sprite.animations.attack
		local imageData = sprite and sprite.imageData
		if not attack or not imageData then
			return nil
		end
		frame = math.max(1, math.min(math.floor(tonumber(frame) or 4), tonumber(attack.frames) or 1))
		local key = tostring(frame)
		local cache = sprite._emberImpAttackMarkers
		if cache and cache[key] then
			local entry = cache[key]
			return entry.x, entry.y, entry.count
		end
		local ox = (frame - 1) * frameW
		local oy = tonumber(attack.y)
		if not oy then
			oy = (math.max(1, tonumber(attack.row) or 1) - 1) * frameH
		end
		local w, h = imageData:getDimensions()
		if ox < 0 or oy < 0 or w < ox + frameW or h < oy + frameH then
			return nil
		end
		local sumX, sumY, count = 0, 0, 0
		for dy = 0, frameH - 1 do
			for dx = 0, frameW - 1 do
				local r, g, b, a = imageData:getPixel(ox + dx, oy + dy)
				if a and a > 0 and colorByte(r) == markerR and colorByte(g) == markerG and colorByte(b) == markerB then
					sumX = sumX + dx + 0.5
					sumY = sumY + dy + 0.5
					count = count + 1
				end
			end
		end
		if count <= 0 then
			return nil
		end
		local marker = { x = sumX / count, y = sumY / count, count = count }
		cache = cache or {}
		sprite._emberImpAttackMarkers = cache
		sprite._emberImpAttackMarkers[key] = marker
		return marker.x, marker.y, marker.count
	end
	ember_imp.getProjectileLaunch = function(unit, sprite, size, target, bounds)
		local markerX, markerY, markerCount = ember_imp.findAttackMarker(sprite, 4)
		if not markerX then
			return nil
		end
		local frameW = tonumber(sprite and sprite.frameW) or 32
		local frameH = tonumber(sprite and sprite.frameH) or 32
		local scale = math.max(1, math.floor((tonumber(size) or 32) / 32 + 0.5))
		local sx, sy = squashScale(unit, scale)
		local facing = tonumber(unit and unit.facing) or -1
		if facing >= 0 then
			facing = 1
		else
			facing = -1
		end
		local originX = math.floor((tonumber(unit and unit.x) or 0) + 0.5) + hitShakeOffset(unit)
		local originY = math.floor((tonumber(unit and unit.y) or 0) + 0.5)
		local launchX = originX + (markerX - frameW * 0.5) * sx * facing
		local launchY = originY + (markerY - frameH * 0.5) * sy
		local centerX, centerY = entityCenter(target)
		local dx = centerX - launchX
		local dy = centerY - launchY
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist <= 1e-05 then
			return nil
		end
		local ndx = dx / dist
		local ndy = dy / dist
		local head = bounds and bounds.bounds and bounds.bounds[1]
		local width = tonumber(head and head.w)
		if not width then
			width = tonumber(bounds and bounds.frameW) or 16
		end
		local reach = width * scale * 0.5
		return launchX + ndx * reach, launchY + ndy * reach, centerX, centerY, scale, markerCount, launchX, launchY
	end
end

-- ===== rascal_imp =====
do
	rascal_imp = {}
	-- marker pixel color (bytes) scanned for in the attack2 frame
	local markerR, markerG, markerB = 159, 66, 58
	local function colorByte(value)
		return math.floor((tonumber(value) or 0) * 255 + 0.5)
	end
	local function squashScale(entity, base)
		local sx, sy = base, base
		local brace = entity and entity.braceSquash
		if brace and brace.t and brace.dur then
			local progress = math.max(0, math.min(1, (tonumber(brace.t) or 0) / math.max(1e-09, tonumber(brace.dur) or 0.18)))
			local s = (tonumber(brace.amt) or 0.25) * math.sin(progress * math.pi)
			sx = sx * (1 + s)
			sy = sy * (1 - s)
		end
		local curse = entity and entity.curseSquash
		if curse and curse.t and curse.dur then
			local progress = math.max(0, math.min(1, (tonumber(curse.t) or 0) / math.max(1e-09, tonumber(curse.dur) or 0.22)))
			local s = (tonumber(curse.amt) or 0.16) * math.sin(progress * math.pi)
			sx = sx * (1 + s)
			sy = sy * (1 - 0.72 * s)
		end
		return sx, sy
	end
	local function hitShakeOffset(entity)
		local shake = entity and entity.hitShake
		if not shake then
			return 0
		end
		if not shake.t then
			return 0
		end
		if not shake.dur then
			return 0
		end
		local progress = math.max(0, math.min(1, (tonumber(shake.t) or 0) / math.max(1e-09, tonumber(shake.dur) or 0.11)))
		local amp = math.floor((tonumber(shake.amp) or 2) * (1 - progress) + 0.5)
		if amp <= 0 then
			return 0
		end
		local sign = (math.floor((tonumber(shake.t) or 0) * 60) % 2 ~= 0) and 1 or -1
		return amp * sign
	end
	local function entityCenter(entity)
		if entity and entity._bodyColX and entity._bodyColY and entity._bodyColW and entity._bodyColH then
			return entity._bodyColX + entity._bodyColW * 0.5, entity._bodyColY + entity._bodyColH * 0.5
		end
		if entity and entity.colX and entity.colY and entity.colW and entity.colH then
			return entity.colX + entity.colW * 0.5, entity.colY + entity.colH * 0.5
		end
		return tonumber(entity and entity.x) or 0, tonumber(entity and entity.y) or 0
	end
	rascal_imp.matches = function(unit)
		if not unit then
			return false
		end
		return unit.kind == "Rascal Imp" or unit.kind == "악동 임프" or unit.kind == "악동 임프 (Rascal Imp)" or unit.skin == "Rascal Imp" or unit.skin == "악동 임프" or unit.skin == "악동 임프 (Rascal Imp)"
	end
	rascal_imp.findAttackMarker = function(sprite, frame)
		local frameW = tonumber(sprite and sprite.frameW) or 32
		local frameH = tonumber(sprite and sprite.frameH) or 32
		local attack = sprite and sprite.animations and sprite.animations.attack2
		local imageData = sprite and sprite.imageData
		if not attack or not imageData then
			return nil
		end
		frame = math.max(1, math.min(math.floor(tonumber(frame) or 5), tonumber(attack.frames) or 1))
		local key = tostring(frame)
		local cache = sprite._rascalImpAttackMarkers
		if cache and cache[key] then
			local entry = cache[key]
			return entry.x, entry.y, entry.count
		end
		local ox = (frame - 1) * frameW
		local oy = tonumber(attack.y)
		if not oy then
			oy = (math.max(1, tonumber(attack.row) or 1) - 1) * frameH
		end
		local w, h = imageData:getDimensions()
		if ox < 0 or oy < 0 or w < ox + frameW or h < oy + frameH then
			return nil
		end
		local sumX, sumY, count = 0, 0, 0
		for dy = 0, frameH - 1 do
			for dx = 0, frameW - 1 do
				local r, g, b, a = imageData:getPixel(ox + dx, oy + dy)
				if a and a > 0 and colorByte(r) == markerR and colorByte(g) == markerG and colorByte(b) == markerB then
					sumX = sumX + dx + 0.5
					sumY = sumY + dy + 0.5
					count = count + 1
				end
			end
		end
		if count <= 0 then
			return nil
		end
		local marker = { x = sumX / count, y = sumY / count, count = count }
		cache = cache or {}
		sprite._rascalImpAttackMarkers = cache
		sprite._rascalImpAttackMarkers[key] = marker
		return marker.x, marker.y, marker.count
	end
	rascal_imp.getProjectileLaunch = function(unit, sprite, size, target, bounds)
		local markerX, markerY, markerCount = rascal_imp.findAttackMarker(sprite, 5)
		if not markerX then
			return nil
		end
		local frameW = tonumber(sprite and sprite.frameW) or 32
		local frameH = tonumber(sprite and sprite.frameH) or 32
		local scale = math.max(1, math.floor((tonumber(size) or 32) / 32 + 0.5))
		local sx, sy = squashScale(unit, scale)
		local facing = tonumber(unit and unit.facing) or -1
		if facing >= 0 then
			facing = 1
		else
			facing = -1
		end
		local originX = math.floor((tonumber(unit and unit.x) or 0) + 0.5) + hitShakeOffset(unit)
		local originY = math.floor((tonumber(unit and unit.y) or 0) + 0.5)
		local launchX = originX + (markerX - frameW * 0.5) * sx * facing
		local launchY = originY + (markerY - frameH * 0.5) * sy
		local centerX, centerY = entityCenter(target)
		local dx = centerX - launchX
		local dy = centerY - launchY
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist <= 1e-05 then
			return nil
		end
		local ndx = dx / dist
		local ndy = dy / dist
		local head = bounds and bounds.bounds and bounds.bounds[1]
		local width = tonumber(head and head.w)
		if not width then
			width = tonumber(bounds and bounds.frameW) or 24
		end
		local reach = width * scale * 0.5
		return launchX + ndx * reach, launchY + ndy * reach, centerX, centerY, scale, markerCount, launchX, launchY
	end
	rascal_imp.recordPrimaryPierceTarget = function(projectile, target)
		local pierce = projectile and projectile.pierce
		if not pierce then
			return false
		end
		if pierce.rascalNearbyBehind ~= true then
			return false
		end
		if pierce._primaryHitDone then
			return false
		end
		local cx, cy = entityCenter(target)
		pierce.primaryY = cy
		pierce.primaryX = cx
		return true
	end
	rascal_imp.canHitPierceTarget = function(projectile, target)
		local pierce = projectile and projectile.pierce
		if not pierce then
			return true
		end
		if pierce.rascalNearbyBehind ~= true then
			return true
		end
		if not pierce._primaryHitDone then
			return true
		end
		if not pierce.primaryX then
			return false
		end
		if not pierce.primaryY then
			return false
		end
		local cx, cy = entityCenter(target)
		local dx = cx - pierce.primaryX
		local dy = cy - pierce.primaryY
		local dirX = tonumber(projectile.dirX) or 0
		local dirY = tonumber(projectile.dirY) or 0
		if dx * dirX + dy * dirY <= 0 then
			return false
		end
		local maxDist = math.max(0, tonumber(pierce.maxSecondTargetDistance) or 48)
		return dx * dx + dy * dy <= maxDist * maxDist
	end
end

-- ===== space_assassin_shuriken =====
do
	space_assassin_shuriken = {}
	local t4 = {}
	t4.FLIGHT_ASSET = "SpaceAssassinShuriken"
	t4.GONE_ASSET = "SpaceAssassinShurikenGone"
	t4.SPEED = 120
	t4.POST_HIT_DISTANCE = 18
	t4.MARKER_R = 123
	t4.MARKER_G = 168
	t4.MARKER_B = 232
	t4.MARKER_FRAME = 8
	space_assassin_shuriken.constants = t4
	-- marker pixel color (bytes) scanned for in the launch frame
	local markerR, markerG, markerB = 123, 168, 232
	local markerFrame = 8
	local defaultMarkerX, defaultMarkerY = 26.5, 21.5
	local flightAsset = "SpaceAssassinShuriken"
	local goneAsset = "SpaceAssassinShurikenGone"
	local baseSpeed = 120
	local postHitDistance = 18
	local function colorByte(value)
		return math.floor((tonumber(value) or 0) * 255 + 0.5)
	end
	local function squashScale(entity, base)
		local sx, sy = base, base
		local brace = entity and entity.braceSquash
		if brace and brace.t and brace.dur then
			local progress = math.max(0, math.min(1, (tonumber(brace.t) or 0) / math.max(1e-09, tonumber(brace.dur) or 0.18)))
			local s = (tonumber(brace.amt) or 0.25) * math.sin(progress * math.pi)
			sx = sx * (1 + s)
			sy = sy * (1 - s)
		end
		local curse = entity and entity.curseSquash
		if curse and curse.t and curse.dur then
			local progress = math.max(0, math.min(1, (tonumber(curse.t) or 0) / math.max(1e-09, tonumber(curse.dur) or 0.22)))
			local s = (tonumber(curse.amt) or 0.16) * math.sin(progress * math.pi)
			sx = sx * (1 + s)
			sy = sy * (1 - 0.72 * s)
		end
		return sx, sy
	end
	local function hitShakeOffset(entity)
		local shake = entity and entity.hitShake
		if not shake then
			return 0
		end
		if not shake.t then
			return 0
		end
		if not shake.dur then
			return 0
		end
		local progress = math.max(0, math.min(1, (tonumber(shake.t) or 0) / math.max(1e-09, tonumber(shake.dur) or 0.11)))
		local amp = math.floor((tonumber(shake.amp) or 2) * (1 - progress) + 0.5)
		if amp <= 0 then
			return 0
		end
		return (math.floor((tonumber(shake.t) or 0) * 60) % 2 == 0) and -amp or amp
	end
	local function entityCenter(entity)
		if entity and entity.colX and entity.colY and entity.colW and entity.colH then
			return entity.colX + entity.colW * 0.5, entity.colY + entity.colH * 0.5
		end
		return tonumber(entity and entity.x) or 0, tonumber(entity and entity.y) or 0
	end
	local function angleOf(dx, dy)
		if math.atan2 then
			return math.atan2(dy, dx)
		end
		if dx ~= 0 then
			local angle = math.atan(dy / dx)
			if dx < 0 then
				angle = angle + math.pi
			end
			return angle
		end
		if dy < 0 then
			return -math.pi * 0.5
		end
		return math.pi * 0.5
	end
	space_assassin_shuriken.findLaunchMarker = function(assets, unit, facing, scale)
		local units = assets and assets.units
		local sprite = units and (units[(unit and unit.skin) or ""] or units[(unit and unit.kind) or ""] or units["Space Assassin"] or units["우주 암살자 (Space Assassin)"])
		local frameW = tonumber(sprite and sprite.frameW) or 32
		local frameH = tonumber(sprite and sprite.frameH) or 32
		local markerX, markerY = defaultMarkerX, defaultMarkerY
		local cached = sprite and sprite._spaceAssassinShurikenMarker
		if cached then
			markerX = cached.x
			markerY = cached.y
		else
			local attack2 = sprite and sprite.animations and sprite.animations.attack2
			local quad = sprite and sprite.quads and sprite.quads.attack2 and sprite.quads.attack2[markerFrame]
			if attack2 and sprite.imageData and quad then
				local vx, vy = quad:getViewport()
				local sumX, sumY, count = 0, 0, 0
				for dy = 0, frameH - 1 do
					for dx = 0, frameW - 1 do
						local r, g, b, a = sprite.imageData:getPixel(vx + dx, vy + dy)
						if a and a > 0 and colorByte(r) == markerR and colorByte(g) == markerG and colorByte(b) == markerB then
							sumX = sumX + dx + 0.5
							sumY = sumY + dy + 0.5
							count = count + 1
						end
					end
				end
				if count > 0 then
					markerX = sumX / count
					markerY = sumY / count
				end
			end
			if sprite then
				sprite._spaceAssassinShurikenMarker = { x = markerX, y = markerY }
			end
		end
		local sx, sy = squashScale(unit, math.max(1, tonumber(scale) or 1))
		local facingSign = tonumber(facing)
		if not facingSign then
			facingSign = tonumber(unit and unit.facing) or -1
		end
		if facingSign >= 0 then
			facingSign = 1
		else
			facingSign = -1
		end
		local originX = math.floor((tonumber(unit and unit.x) or 0) + 0.5) + hitShakeOffset(unit)
		local originY = math.floor((tonumber(unit and unit.y) or 0) + 0.5)
		return originX + (markerX - frameW * 0.5) * sx * facingSign, originY + (markerY - frameH * 0.5) * sy
	end
	space_assassin_shuriken.spawn = function(ctx, owner, target)
		if not ctx or not owner or not target then
			return nil
		end
		if not target.alive then
			return nil
		end
		if target.dying then
			return nil
		end
		local centerX, centerY = entityCenter(target)
		local facing = ((tonumber(owner.x) or 0) > centerX) and -1 or 1
		local scale = math.max(1, math.floor((tonumber(ctx.ui and ctx.ui.battle and ctx.ui.battle.allySize32) or 32) / 32 + 0.5))
		owner.facing = facing
		local launchX, launchY = space_assassin_shuriken.findLaunchMarker(ctx, owner, facing, scale)
		local dx = centerX - launchX
		local dy = centerY - launchY
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist <= 1e-05 then
			return nil
		end
		local dirX = dx / dist
		local dirY = dy / dist
		local projAssets = ctx.assets and ctx.assets.projectiles
		local projDef = projAssets and projAssets[flightAsset]
		local boundsHead = projDef and projDef.bounds and projDef.bounds[1]
		local width = tonumber(boundsHead and boundsHead.w)
		if not width then
			width = tonumber(projDef and projDef.frameW) or 32
		end
		local reach = width * scale * 0.5
		local startX = launchX + dirX * reach
		local startY = launchY + dirY * reach
		local speed = math.max(1, tonumber(owner.spaceAssassinShurikenSpeed) or baseSpeed)
		local dmg = math.max(1, math.floor((tonumber(owner.dmg) or 0) * (tonumber(owner.spaceAssassinShurikenDmgMul) or 0.7) + 0.5))
		local projectile = { state = "flight", animFrames = 4, animT = 0, alive = true, frame = 1, spaceAssassinShuriken = true, side = "enemy", life = 2.5, kind = "projectile", battleSkillDamage = true }
		projectile.asset = flightAsset
		projectile.x = startX
		projectile.y = startY
		projectile.startX = startX
		projectile.startY = startY
		projectile.vx = dirX * speed
		projectile.vy = dirY * speed
		projectile.dirX = dirX
		projectile.dirY = dirY
		projectile.rot = angleOf(dirX, dirY)
		projectile.dmg = dmg
		projectile.scale = scale
		projectile.owner = owner
		projectile.awakeningCast = owner._awakening and owner._awakening.cast
		projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
		projectile.targetOnly = target
		projectile.hitTargets = {}
		ctx.projectiles = ctx.projectiles or {}
		ctx.projectiles[#ctx.projectiles + 1] = projectile
		return projectile
	end
	space_assassin_shuriken.startPostHitTravel = function(projectile, distance)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state == "dying" then
			return false
		end
		projectile.state = "post_hit_travel"
		projectile.visualOnly = true
		projectile.targetOnly = nil
		projectile.hitTargets = nil
		projectile.spaceAssassinPostHitStartX = tonumber(projectile.x) or 0
		projectile.spaceAssassinPostHitStartY = tonumber(projectile.y) or 0
		projectile.spaceAssassinPostHitDistance = math.max(1, tonumber(distance) or postHitDistance)
		projectile.life = math.max(tonumber(projectile.life) or 0, 0.8)
		return true
	end
	space_assassin_shuriken.startGone = function(projectile)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state == "dying" then
			return false
		end
		projectile.asset = goneAsset
		projectile.state = "dying"
		projectile.frame = 1
		projectile.animT = 0
		projectile.animFrames = 4
		projectile.vy = 0
		projectile.vx = 0
		projectile.rot = 0
		projectile.visualOnly = true
		projectile.spaceAssassinGoneT = 0
		projectile.life = math.max(tonumber(projectile.life) or 0, 0.8)
		return true
	end
	space_assassin_shuriken.updatePostHitTravel = function(projectile)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state ~= "post_hit_travel" then
			return false
		end
		local dx = (tonumber(projectile.x) or 0) - (tonumber(projectile.spaceAssassinPostHitStartX) or 0)
		local dy = (tonumber(projectile.y) or 0) - (tonumber(projectile.spaceAssassinPostHitStartY) or 0)
		local limit = math.max(1, tonumber(projectile.spaceAssassinPostHitDistance) or postHitDistance)
		if limit * limit > dx * dx + dy * dy then
			return false
		end
		return space_assassin_shuriken.startGone(projectile)
	end
	space_assassin_shuriken.updateGone = function(projectile, dt, frameDur)
		if not projectile then
			return false
		end
		if projectile.asset ~= goneAsset then
			return false
		end
		if projectile.state ~= "dying" then
			return false
		end
		projectile.spaceAssassinGoneT = (tonumber(projectile.spaceAssassinGoneT) or 0) + math.max(0, tonumber(dt) or 0)
		if math.max(0.01, tonumber(frameDur) or 0.08) * 4 > projectile.spaceAssassinGoneT then
			return true
		end
		projectile.alive = false
		return false
	end
end

-- ===== space_hunter_projectile =====
do
	space_hunter_projectile = {}
	local t6 = {}
	t6.FLIGHT_ASSET = "SpaceHunterProjectile"
	t6.GONE_ASSET = "SpaceHunterProjectileGone"
	t6.ATTACK_FRAME = 3
	t6.POST_HIT_DISTANCE = 18
	space_hunter_projectile.constants = t6
	-- marker pixel color (bytes) scanned for in the attack frame
	local markerR, markerG, markerB = 144, 65, 213
	local attackFrame = 3
	local flightAsset = "SpaceHunterProjectile"
	local goneAsset = "SpaceHunterProjectileGone"
	local postHitDistance = 18
	local function colorByte(value)
		return math.floor((tonumber(value) or 0) * 255 + 0.5)
	end
	local function squashScale(entity, base)
		local sx, sy = base, base
		local brace = entity and entity.braceSquash
		if brace and brace.t and brace.dur then
			local progress = math.max(0, math.min(1, (tonumber(brace.t) or 0) / math.max(1e-09, tonumber(brace.dur) or 0.18)))
			local s = (tonumber(brace.amt) or 0.25) * math.sin(progress * math.pi)
			sx = sx * (1 + s)
			sy = sy * (1 - s)
		end
		local curse = entity and entity.curseSquash
		if curse and curse.t and curse.dur then
			local progress = math.max(0, math.min(1, (tonumber(curse.t) or 0) / math.max(1e-09, tonumber(curse.dur) or 0.22)))
			local s = (tonumber(curse.amt) or 0.16) * math.sin(progress * math.pi)
			sx = sx * (1 + s)
			sy = sy * (1 - 0.72 * s)
		end
		return sx, sy
	end
	local function hitShakeOffset(entity)
		local shake = entity and entity.hitShake
		if not shake then
			return 0
		end
		if not shake.t then
			return 0
		end
		if not shake.dur then
			return 0
		end
		local progress = math.max(0, math.min(1, (tonumber(shake.t) or 0) / math.max(1e-09, tonumber(shake.dur) or 0.11)))
		local amp = math.floor((tonumber(shake.amp) or 2) * (1 - progress) + 0.5)
		if amp <= 0 then
			return 0
		end
		return (math.floor((tonumber(shake.t) or 0) * 60) % 2 == 0) and -amp or amp
	end
	local function entityCenter(entity)
		if entity and entity._bodyColX and entity._bodyColY and entity._bodyColW and entity._bodyColH then
			return entity._bodyColX + entity._bodyColW * 0.5, entity._bodyColY + entity._bodyColH * 0.5
		end
		if entity and entity.colX and entity.colY and entity.colW and entity.colH then
			return entity.colX + entity.colW * 0.5, entity.colY + entity.colH * 0.5
		end
		return tonumber(entity and entity.x) or 0, tonumber(entity and entity.y) or 0
	end
	space_hunter_projectile.matches = function(unit)
		if not unit then
			return false
		end
		return unit.kind == "Space Hunter" or unit.kind == "우주 사냥꾼" or unit.kind == "우주 사냥꾼 (Space Hunter)" or unit.skin == "Space Hunter" or unit.skin == "우주 사냥꾼" or unit.skin == "우주 사냥꾼 (Space Hunter)"
	end
	space_hunter_projectile.findAttackMarker = function(sprite, opts)
		local cacheKey = (opts and opts.cacheKey) or "_spaceHunterProjectileMarker"
		local cached = sprite and sprite[cacheKey]
		if cached then
			return cached.x, cached.y, cached.count
		end
		local frameW = tonumber(sprite and sprite.frameW) or 32
		local frameH = tonumber(sprite and sprite.frameH) or 32
		local anim = sprite and sprite.animations and sprite.animations[(opts and opts.animation) or "attack"]
		local imageData = sprite and sprite.imageData
		if not anim or not imageData then
			return nil
		end
		local frame = (opts and opts.frame) or attackFrame
		local ox = (frame - 1) * frameW
		local oy = tonumber(anim.y)
		if not oy then
			oy = (math.max(1, tonumber(anim.row) or 1) - 1) * frameH
		end
		local w, h = imageData:getDimensions()
		if ox < 0 or oy < 0 or w < ox + frameW or h < oy + frameH then
			return nil
		end
		local sumX, sumY, count = 0, 0, 0
		for dy = 0, frameH - 1 do
			for dx = 0, frameW - 1 do
				local r, g, b, a = imageData:getPixel(ox + dx, oy + dy)
				if a and a > 0 and colorByte(r) == ((opts and opts.r) or markerR) and colorByte(g) == ((opts and opts.g) or markerG) and colorByte(b) == ((opts and opts.b) or markerB) then
					sumX = sumX + dx + 0.5
					sumY = sumY + dy + 0.5
					count = count + 1
				end
			end
		end
		if count <= 0 then
			return nil
		end
		local marker = { x = sumX / count, y = sumY / count, count = count }
		if opts and opts.exactPixel then
			local centerX = sumX / count
			local centerY = sumY / count
			local best = math.huge
			for dy = 0, frameH - 1 do
				for dx = 0, frameW - 1 do
					local r, g, b, a = imageData:getPixel(ox + dx, oy + dy)
					if a > 0 and colorByte(r) == opts.r and colorByte(g) == opts.g and colorByte(b) == opts.b then
						local distSq = (dx + 0.5 - centerX) ^ 2 + (dy + 0.5 - centerY) ^ 2
						if distSq < best then
							best = distSq
							marker.y = dy + 0.5
							marker.x = dx + 0.5
						end
					end
				end
			end
		end
		sprite[cacheKey] = marker
		return marker.x, marker.y, marker.count
	end
	space_hunter_projectile.getProjectileLaunch = function(unit, sprite, size, target, bounds, opts)
		local markerX, markerY, markerCount = space_hunter_projectile.findAttackMarker(sprite, opts)
		if not markerX then
			return nil
		end
		local frameW = tonumber(sprite and sprite.frameW) or 32
		local frameH = tonumber(sprite and sprite.frameH) or 32
		local scale = math.max(1, math.floor((tonumber(size) or 32) / 32 + 0.5))
		local sx, sy = squashScale(unit, scale)
		local facing = tonumber(unit and unit.facing) or -1
		if facing >= 0 then
			facing = 1
		else
			facing = -1
		end
		local originX = math.floor((tonumber(unit and unit.x) or 0) + 0.5) + hitShakeOffset(unit)
		local originY = math.floor((tonumber(unit and unit.y) or 0) + 0.5)
		if opts and opts.hover then
			originY = originY - require("src.game.combat").stage6_rift.hoverLift(unit, scale)
		end
		local launchX = originX + (markerX - frameW * 0.5) * sx * facing
		local launchY = originY + (markerY - frameH * 0.5) * sy
		local centerX, centerY = entityCenter(target)
		local dx = centerX - launchX
		local dy = centerY - launchY
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist <= 1e-05 then
			return nil
		end
		local ndx = dx / dist
		local ndy = dy / dist
		local head = bounds and bounds.bounds and bounds.bounds[1]
		local width = tonumber(head and head.w)
		if not width then
			width = tonumber(bounds and bounds.frameW) or 32
		end
		local reach = width * scale * 0.5
		return launchX + ndx * reach, launchY + ndy * reach, centerX, centerY, scale, markerCount, launchX, launchY
	end
	space_hunter_projectile.startPostHitTravel = function(projectile, distance)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state == "dying" then
			return false
		end
		projectile.state = "post_hit_travel"
		projectile.visualOnly = true
		projectile.targetOnly = nil
		projectile.hitTargets = nil
		projectile.spaceHunterPostHitStartX = tonumber(projectile.x) or 0
		projectile.spaceHunterPostHitStartY = tonumber(projectile.y) or 0
		projectile.spaceHunterPostHitDistance = math.max(1, tonumber(distance) or postHitDistance)
		projectile.life = math.max(tonumber(projectile.life) or 0, 0.8)
		return true
	end
	space_hunter_projectile.startGone = function(projectile)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state == "dying" then
			return false
		end
		projectile.asset = goneAsset
		projectile.state = "dying"
		projectile.frame = 1
		projectile.animT = 0
		projectile.animFrames = 3
		projectile.vy = 0
		projectile.vx = 0
		projectile.rot = 0
		projectile.visualOnly = true
		projectile.spaceHunterGoneT = 0
		projectile.life = math.max(tonumber(projectile.life) or 0, 0.8)
		return true
	end
	space_hunter_projectile.updatePostHitTravel = function(projectile)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state ~= "post_hit_travel" then
			return false
		end
		local dx = (tonumber(projectile.x) or 0) - (tonumber(projectile.spaceHunterPostHitStartX) or 0)
		local dy = (tonumber(projectile.y) or 0) - (tonumber(projectile.spaceHunterPostHitStartY) or 0)
		local limit = math.max(1, tonumber(projectile.spaceHunterPostHitDistance) or postHitDistance)
		if limit * limit > dx * dx + dy * dy then
			return false
		end
		return space_hunter_projectile.startGone(projectile)
	end
	space_hunter_projectile.updateGone = function(projectile, dt, frameDur)
		if not projectile then
			return false
		end
		if projectile.asset ~= goneAsset then
			return false
		end
		if projectile.state ~= "dying" then
			return false
		end
		projectile.spaceHunterGoneT = (tonumber(projectile.spaceHunterGoneT) or 0) + math.max(0, tonumber(dt) or 0)
		if math.max(0.01, tonumber(frameDur) or 0.1) * 3 > projectile.spaceHunterGoneT then
			return true
		end
		projectile.alive = false
		return false
	end
end

-- ===== space_wizard_projectile =====
do
	space_wizard_projectile = {}
	local t8 = {}
	t8.FLIGHT_ASSET = "SpaceWizardProjectile"
	t8.GONE_ASSET = "SpaceWizardProjectileGone"
	t8.ATTACK_FRAME = 7
	t8.POST_HIT_DISTANCE = 8
	space_wizard_projectile.constants = t8
	-- marker pixel color (bytes) scanned for in the attack frame
	local markerR, markerG, markerB = 139, 17, 1
	local attackFrame = 7
	local flightAsset = "SpaceWizardProjectile"
	local goneAsset = "SpaceWizardProjectileGone"
	local postHitDistance = 8
	local function colorByte(value)
		return math.floor((tonumber(value) or 0) * 255 + 0.5)
	end
	local function squashScale(entity, base)
		local sx, sy = base, base
		local brace = entity and entity.braceSquash
		if brace and brace.t and brace.dur then
			local progress = math.max(0, math.min(1, (tonumber(brace.t) or 0) / math.max(1e-09, tonumber(brace.dur) or 0.18)))
			local s = (tonumber(brace.amt) or 0.25) * math.sin(progress * math.pi)
			sx = sx * (1 + s)
			sy = sy * (1 - s)
		end
		local curse = entity and entity.curseSquash
		if curse and curse.t and curse.dur then
			local progress = math.max(0, math.min(1, (tonumber(curse.t) or 0) / math.max(1e-09, tonumber(curse.dur) or 0.22)))
			local s = (tonumber(curse.amt) or 0.16) * math.sin(progress * math.pi)
			sx = sx * (1 + s)
			sy = sy * (1 - 0.72 * s)
		end
		return sx, sy
	end
	local function hitShakeOffset(entity)
		local shake = entity and entity.hitShake
		if not shake then
			return 0
		end
		if not shake.t then
			return 0
		end
		if not shake.dur then
			return 0
		end
		local progress = math.max(0, math.min(1, (tonumber(shake.t) or 0) / math.max(1e-09, tonumber(shake.dur) or 0.11)))
		local amp = math.floor((tonumber(shake.amp) or 2) * (1 - progress) + 0.5)
		if amp <= 0 then
			return 0
		end
		return (math.floor((tonumber(shake.t) or 0) * 60) % 2 == 0) and -amp or amp
	end
	local function entityCenter(entity)
		if entity and entity._bodyColX and entity._bodyColY and entity._bodyColW and entity._bodyColH then
			return entity._bodyColX + entity._bodyColW * 0.5, entity._bodyColY + entity._bodyColH * 0.5
		end
		if entity and entity.colX and entity.colY and entity.colW and entity.colH then
			return entity.colX + entity.colW * 0.5, entity.colY + entity.colH * 0.5
		end
		return tonumber(entity and entity.x) or 0, tonumber(entity and entity.y) or 0
	end
	space_wizard_projectile.matches = function(unit)
		if not unit then
			return false
		end
		return unit.kind == "Space Wizard" or unit.kind == "우주 마법사" or unit.kind == "우주 마법사 (Space Wizard)" or unit.skin == "Space Wizard" or unit.skin == "우주 마법사" or unit.skin == "우주 마법사 (Space Wizard)"
	end
	space_wizard_projectile.findAttackMarker = function(sprite)
		local cached = sprite and sprite._spaceWizardProjectileMarker
		if cached then
			return cached.x, cached.y, cached.count
		end
		local frameW = tonumber(sprite and sprite.frameW) or 32
		local frameH = tonumber(sprite and sprite.frameH) or 32
		local attack = sprite and sprite.animations and sprite.animations.attack
		local imageData = sprite and sprite.imageData
		if not attack or not imageData then
			return nil
		end
		local ox = (attackFrame - 1) * frameW
		local oy = tonumber(attack.y)
		if not oy then
			oy = (math.max(1, tonumber(attack.row) or 1) - 1) * frameH
		end
		local w, h = imageData:getDimensions()
		if ox < 0 or oy < 0 or w < ox + frameW or h < oy + frameH then
			return nil
		end
		local sumX, sumY, count = 0, 0, 0
		for dy = 0, frameH - 1 do
			for dx = 0, frameW - 1 do
				local r, g, b, a = imageData:getPixel(ox + dx, oy + dy)
				if a and a > 0 and colorByte(r) == markerR and colorByte(g) == markerG and colorByte(b) == markerB then
					sumX = sumX + dx + 0.5
					sumY = sumY + dy + 0.5
					count = count + 1
				end
			end
		end
		if count <= 0 then
			return nil
		end
		local marker = { x = sumX / count, y = sumY / count, count = count }
		sprite._spaceWizardProjectileMarker = marker
		return marker.x, marker.y, marker.count
	end
	space_wizard_projectile.getProjectileLaunch = function(unit, sprite, size, target, bounds)
		local markerX, markerY, markerCount = space_wizard_projectile.findAttackMarker(sprite)
		if not markerX then
			return nil
		end
		local frameW = tonumber(sprite and sprite.frameW) or 32
		local frameH = tonumber(sprite and sprite.frameH) or 32
		local scale = math.max(1, math.floor((tonumber(size) or 32) / 32 + 0.5))
		local sx, sy = squashScale(unit, scale)
		local facing = tonumber(unit and unit.facing) or -1
		if facing >= 0 then
			facing = 1
		else
			facing = -1
		end
		local originX = math.floor((tonumber(unit and unit.x) or 0) + 0.5) + hitShakeOffset(unit)
		local originY = math.floor((tonumber(unit and unit.y) or 0) + 0.5)
		local launchX = originX + (markerX - frameW * 0.5) * sx * facing
		local launchY = originY + (markerY - frameH * 0.5) * sy
		local centerX, centerY = entityCenter(target)
		local dx = centerX - launchX
		local dy = centerY - launchY
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist <= 1e-05 then
			return nil
		end
		local ndx = dx / dist
		local ndy = dy / dist
		local head = bounds and bounds.bounds and bounds.bounds[1]
		local width = tonumber(head and head.w)
		if not width then
			width = tonumber(bounds and bounds.frameW) or 32
		end
		local reach = width * scale * 0.5
		return launchX + ndx * reach, launchY + ndy * reach, centerX, centerY, scale, markerCount, launchX, launchY
	end
	space_wizard_projectile.startPostHitTravel = function(projectile, distance)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state == "dying" then
			return false
		end
		projectile.state = "post_hit_travel"
		projectile.visualOnly = true
		projectile.targetOnly = nil
		projectile.hitTargets = nil
		projectile.spaceWizardPostHitStartX = tonumber(projectile.x) or 0
		projectile.spaceWizardPostHitStartY = tonumber(projectile.y) or 0
		projectile.spaceWizardPostHitDistance = math.max(1, tonumber(distance) or postHitDistance)
		projectile.life = math.max(tonumber(projectile.life) or 0, 0.9)
		return true
	end
	space_wizard_projectile.startGone = function(projectile)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state == "dying" then
			return false
		end
		projectile.asset = goneAsset
		projectile.state = "dying"
		projectile.frame = 1
		projectile.animT = 0
		projectile.animFrames = 4
		projectile.vy = 0
		projectile.vx = 0
		projectile.rot = 0
		projectile.visualOnly = true
		projectile.spaceWizardGoneT = 0
		projectile.life = math.max(tonumber(projectile.life) or 0, 0.9)
		return true
	end
	space_wizard_projectile.updatePostHitTravel = function(projectile)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state ~= "post_hit_travel" then
			return false
		end
		local dx = (tonumber(projectile.x) or 0) - (tonumber(projectile.spaceWizardPostHitStartX) or 0)
		local dy = (tonumber(projectile.y) or 0) - (tonumber(projectile.spaceWizardPostHitStartY) or 0)
		local limit = math.max(1, tonumber(projectile.spaceWizardPostHitDistance) or postHitDistance)
		if limit * limit > dx * dx + dy * dy then
			return false
		end
		return space_wizard_projectile.startGone(projectile)
	end
	space_wizard_projectile.updateGone = function(projectile, dt, frameDur)
		if not projectile then
			return false
		end
		if projectile.asset ~= goneAsset then
			return false
		end
		if projectile.state ~= "dying" then
			return false
		end
		projectile.spaceWizardGoneT = (tonumber(projectile.spaceWizardGoneT) or 0) + math.max(0, tonumber(dt) or 0)
		if math.max(0.01, tonumber(frameDur) or 0.11) * 4 > projectile.spaceWizardGoneT then
			return true
		end
		projectile.alive = false
		return false
	end
end

-- ===== space_hunter_gravity_arrow =====
do
	space_hunter_gravity_arrow = {}
	local t10 = {}
	t10.FLIGHT_ASSET = "SpaceHunterGravityArrow"
	t10.GONE_ASSET = "SpaceHunterGravityArrowGone"
	t10.MARKER_FRAME = 6
	t10.SPEED = 140
	t10.POST_HIT_DISTANCE = 18
	space_hunter_gravity_arrow.constants = t10
	-- marker pixel color (bytes) scanned for in the attack2 frame
	local markerR, markerG, markerB = 241, 241, 84
	local markerFrame = 6
	local flightAsset = "SpaceHunterGravityArrow"
	local goneAsset = "SpaceHunterGravityArrowGone"
	local baseSpeed = 140
	local postHitDistance = 18
	local function colorByte(value)
		return math.floor((tonumber(value) or 0) * 255 + 0.5)
	end
	local function entityCenter(entity)
		if entity and entity._bodyColX and entity._bodyColY and entity._bodyColW and entity._bodyColH then
			return entity._bodyColX + entity._bodyColW * 0.5, entity._bodyColY + entity._bodyColH * 0.5
		end
		if entity and entity.colX and entity.colY and entity.colW and entity.colH then
			return entity.colX + entity.colW * 0.5, entity.colY + entity.colH * 0.5
		end
		return tonumber(entity and entity.x) or 0, tonumber(entity and entity.y) or 0
	end
	local function squashScale(entity, base)
		local sx, sy = base, base
		local brace = entity and entity.braceSquash
		if brace and brace.t and brace.dur then
			local progress = math.max(0, math.min(1, (tonumber(brace.t) or 0) / math.max(1e-09, tonumber(brace.dur) or 0.18)))
			local s = (tonumber(brace.amt) or 0.25) * math.sin(progress * math.pi)
			sx = sx * (1 + s)
			sy = sy * (1 - s)
		end
		local curse = entity and entity.curseSquash
		if curse and curse.t and curse.dur then
			local progress = math.max(0, math.min(1, (tonumber(curse.t) or 0) / math.max(1e-09, tonumber(curse.dur) or 0.22)))
			local s = (tonumber(curse.amt) or 0.16) * math.sin(progress * math.pi)
			sx = sx * (1 + s)
			sy = sy * (1 - 0.72 * s)
		end
		return sx, sy
	end
	local function hitShakeOffset(entity)
		local shake = entity and entity.hitShake
		if not shake then
			return 0
		end
		if not shake.t then
			return 0
		end
		if not shake.dur then
			return 0
		end
		local progress = math.max(0, math.min(1, (tonumber(shake.t) or 0) / math.max(1e-09, tonumber(shake.dur) or 0.11)))
		local amp = math.floor((tonumber(shake.amp) or 2) * (1 - progress) + 0.5)
		if amp <= 0 then
			return 0
		end
		return (math.floor((tonumber(shake.t) or 0) * 60) % 2 == 0) and -amp or amp
	end
	local function angleOf(dx, dy)
		if math.atan2 then
			return math.atan2(dy, dx)
		end
		if dx ~= 0 then
			local angle = math.atan(dy / dx)
			if dx < 0 then
				angle = angle + math.pi
			end
			return angle
		end
		if dy < 0 then
			return -math.pi * 0.5
		end
		return math.pi * 0.5
	end
	local function findAttackMarker(sprite)
		local cached = sprite and sprite._spaceHunterGravityArrowMarker
		if cached then
			return cached.x, cached.y, cached.count
		end
		local frameW = tonumber(sprite and sprite.frameW) or 32
		local frameH = tonumber(sprite and sprite.frameH) or 32
		local attack = sprite and sprite.animations and sprite.animations.attack2
		local imageData = sprite and sprite.imageData
		if not attack or not imageData then
			return nil
		end
		local ox = (markerFrame - 1) * frameW
		local oy = tonumber(attack.y)
		if not oy then
			oy = (math.max(1, tonumber(attack.row) or 1) - 1) * frameH
		end
		local w, h = imageData:getDimensions()
		if ox < 0 or oy < 0 or w < ox + frameW or h < oy + frameH then
			return nil
		end
		local sumX, sumY, count = 0, 0, 0
		for dy = 0, frameH - 1 do
			for dx = 0, frameW - 1 do
				local r, g, b, a = imageData:getPixel(ox + dx, oy + dy)
				if a and a > 0 and colorByte(r) == markerR and colorByte(g) == markerG and colorByte(b) == markerB then
					sumX = sumX + dx + 0.5
					sumY = sumY + dy + 0.5
					count = count + 1
				end
			end
		end
		if count <= 0 then
			return nil
		end
		local marker = { x = sumX / count, y = sumY / count, count = count }
		sprite._spaceHunterGravityArrowMarker = marker
		return marker.x, marker.y, marker.count
	end
	local function lookupUnitSprite(holder, unit)
		local units = holder and holder.assets and holder.assets.units
		return units and (units[(unit and unit.skin) or ""] or units[(unit and unit.kind) or ""] or units["Space Hunter"] or units["우주 사냥꾼 (Space Hunter)"])
	end
	space_hunter_gravity_arrow.spawn = function(ctx, owner, target)
		if not ctx or not owner or not target then
			return nil
		end
		if not target.alive then
			return nil
		end
		if target.dying then
			return nil
		end
		local sprite = lookupUnitSprite(ctx, owner)
		local markerX, markerY = findAttackMarker(sprite)
		if not markerX then
			return nil
		end
		local frameW = tonumber(sprite and sprite.frameW) or 32
		local frameH = tonumber(sprite and sprite.frameH) or 32
		local scale = math.max(1, math.floor((tonumber(ctx.ui and ctx.ui.battle and ctx.ui.battle.allySize32) or 32) / 32 + 0.5))
		local centerX, centerY = entityCenter(target)
		local facing = tonumber(owner.x) or 0
		if facing > centerX then
			facing = 1
		else
			facing = -1
		end
		owner.facing = facing
		local sx, sy = squashScale(owner, scale)
		local originX = math.floor((tonumber(owner.x) or 0) + 0.5) + hitShakeOffset(owner)
		local launchX = originX + (markerX - frameW * 0.5) * sx * facing
		local originY = math.floor((tonumber(owner.y) or 0) + 0.5)
		local launchY = originY + (markerY - frameH * 0.5) * sy
		local dx = centerX - launchX
		local dy = centerY - launchY
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist <= 1e-05 then
			return nil
		end
		local dirX = dx / dist
		local dirY = dy / dist
		local projAssets = ctx.assets and ctx.assets.projectiles
		local projDef = projAssets and projAssets[flightAsset]
		local boundsHead = projDef and projDef.bounds and projDef.bounds[1]
		local width = tonumber(boundsHead and boundsHead.w)
		if not width then
			width = tonumber(projDef and projDef.frameW) or 32
		end
		local reach = width * scale * 0.5
		local startX = launchX + dirX * reach
		local startY = launchY + dirY * reach
		local speed = math.max(1, tonumber(owner.spaceHunterGravityArrowSpeed) or baseSpeed)
		local dmg = math.max(1, math.floor((tonumber(owner.dmg) or 0) * (tonumber(owner.spaceHunterGravityArrowDmgMul) or 1) + 0.5))
		local projectile = { state = "flight", animFrames = 4, animT = 0, alive = true, frame = 1, side = "enemy", life = 3, spaceHunterGravityArrow = true, kind = "projectile", battleSkillDamage = true }
		projectile.asset = flightAsset
		projectile.x = startX
		projectile.y = startY
		projectile.startX = startX
		projectile.startY = startY
		projectile.vx = dirX * speed
		projectile.vy = dirY * speed
		projectile.dirX = dirX
		projectile.dirY = dirY
		projectile.rot = angleOf(dirX, dirY)
		projectile.dmg = dmg
		projectile.scale = scale
		projectile.owner = owner
		projectile.awakeningCast = owner._awakening and owner._awakening.cast
		projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
		projectile.targetOnly = target
		projectile.hitTargets = {}
		ctx.projectiles = ctx.projectiles or {}
		ctx.projectiles[#ctx.projectiles + 1] = projectile
		return projectile
	end
	space_hunter_gravity_arrow.startPostHitTravel = function(projectile, distance)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state == "dying" then
			return false
		end
		projectile.state = "post_hit_travel"
		projectile.visualOnly = true
		projectile.targetOnly = nil
		projectile.hitTargets = nil
		projectile.spaceHunterGravityPostHitStartX = tonumber(projectile.x) or 0
		projectile.spaceHunterGravityPostHitStartY = tonumber(projectile.y) or 0
		projectile.spaceHunterGravityPostHitDistance = math.max(1, tonumber(distance) or postHitDistance)
		projectile.life = math.max(tonumber(projectile.life) or 0, 0.8)
		return true
	end
	space_hunter_gravity_arrow.startGone = function(projectile)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state == "dying" then
			return false
		end
		projectile.asset = goneAsset
		projectile.state = "dying"
		projectile.frame = 1
		projectile.animT = 0
		projectile.animFrames = 4
		projectile.vy = 0
		projectile.vx = 0
		projectile.rot = 0
		projectile.visualOnly = true
		projectile.spaceHunterGravityGoneT = 0
		projectile.life = math.max(tonumber(projectile.life) or 0, 0.8)
		return true
	end
	space_hunter_gravity_arrow.updatePostHitTravel = function(projectile)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state ~= "post_hit_travel" then
			return false
		end
		local dx = (tonumber(projectile.x) or 0) - (tonumber(projectile.spaceHunterGravityPostHitStartX) or 0)
		local dy = (tonumber(projectile.y) or 0) - (tonumber(projectile.spaceHunterGravityPostHitStartY) or 0)
		local limit = math.max(1, tonumber(projectile.spaceHunterGravityPostHitDistance) or postHitDistance)
		if limit * limit > dx * dx + dy * dy then
			return false
		end
		return space_hunter_gravity_arrow.startGone(projectile)
	end
	space_hunter_gravity_arrow.updateGone = function(projectile, dt, frameDur)
		if not projectile then
			return false
		end
		if projectile.asset ~= goneAsset then
			return false
		end
		if projectile.state ~= "dying" then
			return false
		end
		projectile.spaceHunterGravityGoneT = (tonumber(projectile.spaceHunterGravityGoneT) or 0) + math.max(0, tonumber(dt) or 0)
		if math.max(0.01, tonumber(frameDur) or 0.1) * 4 > projectile.spaceHunterGravityGoneT then
			return true
		end
		projectile.alive = false
		return false
	end
end

-- ===== starlight_paladin_projectile =====
do
	starlight_paladin_projectile = {}
	local t12 = {}
	t12.FLIGHT_ASSET = "StarlightPaladinProjectile"
	t12.GONE_ASSET = "StarlightPaladinProjectileGone"
	t12.MARKER_FRAME = 6
	t12.SPEED = 170
	t12.POST_HIT_DISTANCE = 14
	starlight_paladin_projectile.constants = t12
	-- marker pixel color (bytes) scanned for in the attack2 frame
	local markerR, markerG, markerB = 34, 33, 32
	local markerFrame = 6
	local flightAsset = "StarlightPaladinProjectile"
	local goneAsset = "StarlightPaladinProjectileGone"
	local baseSpeed = 170
	local postHitDistance = 14
	local function colorByte(value)
		return math.floor((tonumber(value) or 0) * 255 + 0.5)
	end
	local function entityCenter(entity)
		if entity and entity._bodyColX and entity._bodyColY and entity._bodyColW and entity._bodyColH then
			return entity._bodyColX + entity._bodyColW * 0.5, entity._bodyColY + entity._bodyColH * 0.5
		end
		if entity and entity.colX and entity.colY and entity.colW and entity.colH then
			return entity.colX + entity.colW * 0.5, entity.colY + entity.colH * 0.5
		end
		return tonumber(entity and entity.x) or 0, tonumber(entity and entity.y) or 0
	end
	local function squashScale(entity, base)
		local sx, sy = base, base
		local brace = entity and entity.braceSquash
		if brace and brace.t and brace.dur then
			local progress = math.max(0, math.min(1, (tonumber(brace.t) or 0) / math.max(1e-09, tonumber(brace.dur) or 0.18)))
			local s = (tonumber(brace.amt) or 0.25) * math.sin(progress * math.pi)
			sx = sx * (1 + s)
			sy = sy * (1 - s)
		end
		local curse = entity and entity.curseSquash
		if curse and curse.t and curse.dur then
			local progress = math.max(0, math.min(1, (tonumber(curse.t) or 0) / math.max(1e-09, tonumber(curse.dur) or 0.22)))
			local s = (tonumber(curse.amt) or 0.16) * math.sin(progress * math.pi)
			sx = sx * (1 + s)
			sy = sy * (1 - 0.72 * s)
		end
		return sx, sy
	end
	local function hitShakeOffset(entity)
		local shake = entity and entity.hitShake
		if not shake then
			return 0
		end
		if not shake.t then
			return 0
		end
		if not shake.dur then
			return 0
		end
		local progress = math.max(0, math.min(1, (tonumber(shake.t) or 0) / math.max(1e-09, tonumber(shake.dur) or 0.11)))
		local amp = math.floor((tonumber(shake.amp) or 2) * (1 - progress) + 0.5)
		if amp <= 0 then
			return 0
		end
		return (math.floor((tonumber(shake.t) or 0) * 60) % 2 == 0) and -amp or amp
	end
	local function angleOf(dx, dy)
		if math.atan2 then
			return math.atan2(dy, dx)
		end
		if dx ~= 0 then
			local angle = math.atan(dy / dx)
			if dx < 0 then
				angle = angle + math.pi
			end
			return angle
		end
		if dy < 0 then
			return -math.pi * 0.5
		end
		return math.pi * 0.5
	end
	local function findAttackMarker(sprite)
		local cached = sprite and sprite._starlightPaladinProjectileMarker
		if cached then
			return cached.x, cached.y, cached.count
		end
		local frameW = tonumber(sprite and sprite.frameW) or 32
		local frameH = tonumber(sprite and sprite.frameH) or 32
		local attack = sprite and sprite.animations and sprite.animations.attack3
		local imageData = sprite and sprite.imageData
		if not attack or not imageData then
			return nil
		end
		local ox = (markerFrame - 1) * frameW
		local oy = tonumber(attack.y)
		if not oy then
			oy = (math.max(1, tonumber(attack.row) or 1) - 1) * frameH
		end
		local w, h = imageData:getDimensions()
		if ox < 0 or oy < 0 or w < ox + frameW or h < oy + frameH then
			return nil
		end
		local sumX, sumY, count = 0, 0, 0
		for dy = 0, frameH - 1 do
			for dx = 0, frameW - 1 do
				local r, g, b, a = imageData:getPixel(ox + dx, oy + dy)
				if a and a > 0 and colorByte(r) == markerR and colorByte(g) == markerG and colorByte(b) == markerB then
					sumX = sumX + dx + 0.5
					sumY = sumY + dy + 0.5
					count = count + 1
				end
			end
		end
		if count <= 0 then
			return nil
		end
		local marker = { x = sumX / count, y = sumY / count, count = count }
		sprite._starlightPaladinProjectileMarker = marker
		return marker.x, marker.y, marker.count
	end
	local function lookupUnitSprite(holder, unit)
		local units = holder and holder.assets and holder.assets.units
		return units and (units[(unit and unit.skin) or ""] or units[(unit and unit.kind) or ""] or units["Starlight Paladin"] or units["별빛 성기사 (Starlight Paladin)"])
	end
	starlight_paladin_projectile.spawn = function(ctx, owner, target)
		if not ctx or not owner or not target then
			return nil
		end
		if not target.alive then
			return nil
		end
		if target.dying then
			return nil
		end
		local sprite = lookupUnitSprite(ctx, owner)
		local markerX, markerY = findAttackMarker(sprite)
		if not markerX then
			return nil
		end
		local frameW = tonumber(sprite and sprite.frameW) or 32
		local frameH = tonumber(sprite and sprite.frameH) or 32
		local scale = math.max(1, math.floor((tonumber(ctx.ui and ctx.ui.battle and ctx.ui.battle.allySize32) or 32) / 32 + 0.5))
		local centerX, centerY = entityCenter(target)
		local facing = tonumber(owner.x) or 0
		if facing > centerX then
			facing = 1
		else
			facing = -1
		end
		owner.facing = facing
		local sx, sy = squashScale(owner, scale)
		local originX = math.floor((tonumber(owner.x) or 0) + 0.5) + hitShakeOffset(owner)
		local launchX = originX + (markerX - frameW * 0.5) * sx * facing
		local originY = math.floor((tonumber(owner.y) or 0) + 0.5)
		local launchY = originY + (markerY - frameH * 0.5) * sy
		local dx = centerX - launchX
		local dy = centerY - launchY
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist <= 1e-05 then
			return nil
		end
		local dirX = dx / dist
		local dirY = dy / dist
		local projAssets = ctx.assets and ctx.assets.projectiles
		local projDef = projAssets and projAssets[flightAsset]
		local boundsHead = projDef and projDef.bounds and projDef.bounds[1]
		local width = tonumber(boundsHead and boundsHead.w)
		if not width then
			width = tonumber(projDef and projDef.frameW) or 32
		end
		local reach = width * scale * 0.5
		local startX = launchX + dirX * reach
		local startY = launchY + dirY * reach
		local speed = math.max(1, tonumber(owner.starlightTheftProjectileSpeed) or baseSpeed)
		local projectile = { state = "flight", animFrames = 3, animT = 0, alive = true, frame = 1, starlightTheftProjectile = true, side = "enemy", life = 3, dmg = 0, kind = "projectile", battleSkillDamage = true }
		projectile.asset = flightAsset
		projectile.x = startX
		projectile.y = startY
		projectile.startX = startX
		projectile.startY = startY
		projectile.vx = dirX * speed
		projectile.vy = dirY * speed
		projectile.dirX = dirX
		projectile.dirY = dirY
		projectile.rot = angleOf(dirX, dirY)
		projectile.scale = scale
		projectile.owner = owner
		projectile.awakeningCast = owner._awakening and owner._awakening.cast
		projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
		projectile.targetOnly = target
		projectile.hitTargets = {}
		ctx.projectiles = ctx.projectiles or {}
		ctx.projectiles[#ctx.projectiles + 1] = projectile
		return projectile
	end
	starlight_paladin_projectile.startPostHitTravel = function(projectile, distance)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state == "dying" then
			return false
		end
		projectile.state = "post_hit_travel"
		projectile.visualOnly = true
		projectile.targetOnly = nil
		projectile.hitTargets = nil
		projectile.starlightTheftPostHitStartX = tonumber(projectile.x) or 0
		projectile.starlightTheftPostHitStartY = tonumber(projectile.y) or 0
		projectile.starlightTheftPostHitDistance = math.max(1, tonumber(distance) or postHitDistance)
		projectile.life = math.max(tonumber(projectile.life) or 0, 0.8)
		return true
	end
	starlight_paladin_projectile.startGone = function(projectile)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state == "dying" then
			return false
		end
		projectile.asset = goneAsset
		projectile.state = "dying"
		projectile.frame = 1
		projectile.animT = 0
		projectile.animFrames = 4
		projectile.vy = 0
		projectile.vx = 0
		projectile.rot = 0
		projectile.visualOnly = true
		projectile.starlightTheftGoneT = 0
		projectile.life = math.max(tonumber(projectile.life) or 0, 0.8)
		return true
	end
	starlight_paladin_projectile.updatePostHitTravel = function(projectile)
		if not projectile then
			return false
		end
		if projectile.asset ~= flightAsset then
			return false
		end
		if projectile.state ~= "post_hit_travel" then
			return false
		end
		local dx = (tonumber(projectile.x) or 0) - (tonumber(projectile.starlightTheftPostHitStartX) or 0)
		local dy = (tonumber(projectile.y) or 0) - (tonumber(projectile.starlightTheftPostHitStartY) or 0)
		local limit = math.max(1, tonumber(projectile.starlightTheftPostHitDistance) or postHitDistance)
		if limit * limit > dx * dx + dy * dy then
			return false
		end
		return starlight_paladin_projectile.startGone(projectile)
	end
	starlight_paladin_projectile.updateGone = function(projectile, dt, frameDur)
		if not projectile then
			return false
		end
		if projectile.asset ~= goneAsset then
			return false
		end
		if projectile.state ~= "dying" then
			return false
		end
		projectile.starlightTheftGoneT = (tonumber(projectile.starlightTheftGoneT) or 0) + math.max(0, tonumber(dt) or 0)
		if math.max(0.01, tonumber(frameDur) or 0.1) * 4 > projectile.starlightTheftGoneT then
			return true
		end
		projectile.alive = false
		return false
	end
end

-- ===== star_priestess_hammer =====
do
	star_priestess_hammer = {}
	local t14 = {}
	t14.ASSET = "StarPriestessHammer"
	t14.FALL_FRAME = 3
	t14.APPEAR_FRAME_DURATION = 0.2
	t14.FALL_DURATION = 0.65
	t14.VANISH_FIRST_FRAME = 4
	t14.VANISH_LAST_FRAME = 7
	star_priestess_hammer.constants = t14
	local asset = "StarPriestessHammer"
	local fallFrame = 3
	local vanishFirstFrame = 4
	local vanishLastFrame = 7
	local appearFrameDuration = 0.2
	local fallDuration = 0.65
	local function entityCenter(entity)
		if entity and entity.colX and entity.colY and entity.colW and entity.colH then
			return entity.colX + entity.colW * 0.5, entity.colY + entity.colH * 0.5
		end
		return tonumber(entity and entity.x) or 0, tonumber(entity and entity.y) or 0
	end
	local function rng()
		return (love and love.math and love.math.random or math.random)()
	end
	star_priestess_hammer.getLandingRegions = function(ctx)
		if not ctx then
			return {}, 0, 0, 1
		end
		local scale = math.max(1, math.floor((tonumber(ctx.ui and ctx.ui.battle and ctx.ui.battle.allySize32) or 32) / 32 + 0.5))
		local projDef = ctx.assets and ctx.assets.projectiles and ctx.assets.projectiles[asset]
		local height = 32
		if projDef and projDef.bounds then
			height = 1
			for i = fallFrame, vanishLastFrame do
				local entry = projDef.bounds[i]
				height = math.max(height, tonumber(entry and entry.h) or 0)
			end
		end
		local midY = height * scale * 0.5 + scale
		local band = scale * 12
		local combat = require("src.game.combat")
		local regions = (combat.placement_area and combat.placement_area.regions and combat.placement_area.regions(ctx, midY, band)) or {}
		if regions[1] then
			regions[1].minY = math.min(regions[1].maxY, regions[1].minY + scale * 14)
		end
		if regions[2] then
			regions[2].minY = math.max(0, regions[2].minY - scale * 4)
		end
		return regions, midY, band, scale
	end
	star_priestess_hammer.spawn = function(ctx, owner, target, slotIndex)
		if not ctx or not owner then
			return nil
		end
		local area = ctx.area or { w = 640, y = 0, x = 0, h = 360 }
		local regions, midY, band, scale = star_priestess_hammer.getLandingRegions(ctx)
		local placement = require("src.game.combat").placement_area
		local pointX, pointY
		if target and target.alive and not target.dying then
			pointX, pointY = entityCenter(target)
		else
			if #regions >= 1 then
				local idx = math.max(1, math.floor(tonumber(slotIndex) or 1))
				local region = regions[(idx - 1) % #regions + 1]
				pointX = region.minX + (region.maxX - region.minX) * rng()
				pointY = region.minY + (region.maxY - region.minY) * rng()
			elseif placement and placement.randomPoint then
				pointX, pointY = placement.randomPoint(ctx, midY, band)
			end
			if pointX == nil or pointY == nil then
				if type(ctx.getRosterClamp) == "function" then
					local x1, y1, x2, y2 = ctx:getRosterClamp()
					pointX = x1 + (x2 - x1) * rng()
					pointY = y1 + (y2 - y1) * rng()
				else
					pointX = area.x + area.w * (rng() * 0.28 + 0.18)
					pointY = area.y + area.h * (rng() * 0.25 + 0.58)
				end
			end
		end
		if placement and placement.clampPoint then
			pointX, pointY = placement.clampPoint(ctx, pointX, pointY, midY, band)
		end
		if type(ctx.clampToRosterArea) == "function" then
			pointX, pointY = ctx:clampToRosterArea(pointX, pointY)
		end
		local spawnY = area.y + scale * 18
		local projectile = { rot = 0, animFrames = 7, animT = 0, alive = true, phase = "appear", frame = 1, phaseT = 0, side = "enemy", life = 2.5, vy = 0, vx = 0, starPriestessHammer = true, visualOnly = false, kind = "projectile", battleSkillDamage = true }
		projectile.asset = asset
		projectile.x = pointX
		projectile.y = spawnY
		projectile.startX = pointX
		projectile.startY = spawnY
		projectile.groundY = pointY
		projectile.dmg = math.max(1, math.floor((tonumber(owner.dmg) or 0) * math.max(0, tonumber(owner.hammerRainDmgMul) or 0.9) + 0.5))
		projectile.scale = scale
		projectile.owner = owner
		projectile.awakeningCast = owner._awakening and owner._awakening.cast
		projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
		projectile.targetOnly = target
		projectile.hitTargets = {}
		ctx.projectiles = ctx.projectiles or {}
		ctx.projectiles[#ctx.projectiles + 1] = projectile
		return projectile
	end
	star_priestess_hammer.update = function(projectile, dt, frameDur)
		if not projectile then
			return false
		end
		if not projectile.starPriestessHammer then
			return false
		end
		if projectile.asset ~= asset then
			return false
		end
		if not projectile.alive then
			return false
		end
		local step = math.max(0.01, tonumber(frameDur) or 0.07)
		local phase = projectile.phase
		if phase == "appear" then
			projectile.vy = 0
			projectile.vx = 0
			projectile.phaseT = (tonumber(projectile.phaseT) or 0) + math.max(0, tonumber(dt) or 0)
			projectile.frame = math.min(fallFrame, math.floor(projectile.phaseT / appearFrameDuration) + 1)
			projectile.animT = 0
			if appearFrameDuration * 2 > projectile.phaseT then
				return true
			end
			projectile.phase = "fall"
			projectile.frame = fallFrame
			projectile.animT = 0
			projectile.vy = math.max(0, (tonumber(projectile.groundY) or 0) - (tonumber(projectile.y) or 0)) / fallDuration
		elseif phase == "fall" then
			projectile.frame = fallFrame
			projectile.animT = 0
			if (tonumber(projectile.groundY) or 0) > (tonumber(projectile.y) or 0) then
				return true
			end
			projectile.y = projectile.groundY
			projectile.phase = "vanish"
			projectile.frame = vanishFirstFrame
			projectile.animT = 0
			projectile.vy = 0
			projectile.vx = 0
			projectile.visualOnly = true
			projectile.vanishT = 0
		elseif phase == "vanish" then
			projectile.vy = 0
			projectile.vx = 0
			projectile.vanishT = (tonumber(projectile.vanishT) or 0) + math.max(0, tonumber(dt) or 0)
			projectile.frame = math.min(vanishLastFrame, vanishFirstFrame + math.floor(projectile.vanishT / step))
			projectile.animT = 0
			if step * 4 > projectile.vanishT then
				return true
			end
			projectile.alive = false
			return false
		end
		return true
	end
	star_priestess_hammer.markHit = function(projectile, target)
		if not projectile then
			return false
		end
		if not projectile.starPriestessHammer then
			return false
		end
		if projectile.phase ~= "fall" then
			return false
		end
		projectile.didDamage = true
		projectile.visualOnly = true
		projectile.hitTargets = projectile.hitTargets or {}
		if target then
			projectile.hitTargets[target] = true
		end
		return true
	end
end

-- ===== ferret_tamer_projectile =====
do
	ferret_tamer_projectile = {}
	-- marker pixel color (bytes) scanned for in the attack frame
	local markerR, markerG, markerB = 252, 239, 170
	ferret_tamer_projectile.getAnchor = function(unit, sprite, size)
		local frameW = tonumber(sprite and sprite.frameW) or 32
		local frameH = tonumber(sprite and sprite.frameH) or 32
		local attack = sprite and sprite.animations and sprite.animations.attack
		local imageData = sprite and sprite.imageData
		local anchorX, anchorY = 24.5, 20.5
		local count = 0
		local cached = sprite and sprite._ferretTamerProjectileAnchor
		if cached then
			count = cached.count or 0
			anchorY = cached.y
			anchorX = cached.x
		elseif imageData and attack then
			local frame = math.min(3, tonumber(attack.frames) or 3)
			local ox = (frame - 1) * frameW
			local row = attack.row or 1
			local oy = (row - 1) * frameH
			local w, h = imageData:getDimensions()
			if not (0 > ox or 0 > oy or ox + frameW > w or oy + frameH > h) then
				local sumX, sumY = 0, 0
				for dy = 0, frameH - 1 do
					for dx = 0, frameW - 1 do
						local r, g, b, a = imageData:getPixel(ox + dx, oy + dy)
						if a and a > 0.05 and math.floor((r or 0) * 255 + 0.5) == markerR and math.floor((g or 0) * 255 + 0.5) == markerG and math.floor((b or 0) * 255 + 0.5) == markerB then
							sumX = sumX + dx
							sumY = sumY + dy
							count = count + 1
						end
					end
				end
				if count > 0 then
					anchorX = sumX / count + 0.5
					anchorY = sumY / count + 0.5
				end
			end
			if sprite then
				sprite._ferretTamerProjectileAnchor = { x = anchorX, y = anchorY, count = count }
			end
		end
		local sizeNum = tonumber(size) or 32
		local scaleX = sizeNum / math.max(1, frameW)
		local scaleY = sizeNum / math.max(1, frameH)
		local facing = 1
		if unit then
			facing = unit._attackFacing or unit.facing or 1
		end
		if facing >= 0 then
			facing = 1
		else
			facing = -1
		end
		if facing < 0 then
			anchorX = frameW - anchorX
		end
		local baseX = 0
		if unit then
			baseX = unit.x or 0
		end
		local resultX = baseX - sizeNum * 0.5 + anchorX * scaleX
		local baseY = 0
		if unit then
			baseY = unit.y or 0
		end
		local resultY = baseY - sizeNum * 0.5 + anchorY * scaleY
		return resultX, resultY, count, anchorX, anchorY
	end
	ferret_tamer_projectile.startPostHitTravel = function(projectile, distance)
		if not projectile then
			return false
		end
		if projectile.asset ~= "FerretTamerProjectile" then
			return false
		end
		if projectile.state == "dying" then
			return false
		end
		projectile.state = "post_hit_travel"
		projectile.visualOnly = true
		projectile.pierce = nil
		projectile.ferretPostHitStartX = tonumber(projectile.x) or 0
		projectile.ferretPostHitStartY = tonumber(projectile.y) or 0
		projectile.ferretPostHitDistance = math.max(1, tonumber(distance) or 18)
		projectile.life = math.max(tonumber(projectile.life) or 0, 0.8)
		return true
	end
	ferret_tamer_projectile.updatePostHitTravel = function(projectile)
		if not projectile then
			return false
		end
		if projectile.asset ~= "FerretTamerProjectile" then
			return false
		end
		if projectile.state ~= "post_hit_travel" then
			return false
		end
		local dx = (tonumber(projectile.x) or 0) - (tonumber(projectile.ferretPostHitStartX) or 0)
		local dy = (tonumber(projectile.y) or 0) - (tonumber(projectile.ferretPostHitStartY) or 0)
		local limit = math.max(1, tonumber(projectile.ferretPostHitDistance) or 18)
		if limit * limit > dx * dx + dy * dy then
			return false
		end
		return ferret_tamer_projectile.startVanish(projectile)
	end
	ferret_tamer_projectile.startVanish = function(projectile)
		if not projectile then
			return false
		end
		if projectile.asset ~= "FerretTamerProjectile" then
			return false
		end
		if projectile.state == "dying" then
			return false
		end
		projectile.asset = "FerretTamerProjectileVanish"
		projectile.state = "dying"
		projectile.frame = 1
		projectile.animT = 0
		projectile.vy = 0
		projectile.vx = 0
		projectile.rot = 0
		projectile.animFrames = 4
		projectile.ferretVanishT = 0
		projectile.visualOnly = true
		projectile.life = math.max(tonumber(projectile.life) or 0, 0.8)
		return true
	end
	ferret_tamer_projectile.updateVanish = function(projectile, dt, frameDur)
		if not projectile then
			return false
		end
		if projectile.asset ~= "FerretTamerProjectileVanish" then
			return false
		end
		if projectile.state ~= "dying" then
			return false
		end
		projectile.ferretVanishT = (projectile.ferretVanishT or 0) + math.max(0, tonumber(dt) or 0)
		if math.max(0.01, tonumber(frameDur) or 0.1) * 4 > projectile.ferretVanishT then
			return true
		end
		projectile.alive = false
		return false
	end
end

-- ===== imp_explosion =====
do
	imp_explosion = {}
	-- cache of resolved damage-pixel lists, keyed by explosion frame
	local damagePixelCache = {}

	local function snapCoord(value)
		if value < 0 then
			return math.ceil(value - 0.5)
		end
		return math.floor(value + 0.5)
	end

	imp_explosion.getVisualOffsetX = function(entity)
		if not entity then
			return 0
		end
		local shake = entity.hitShake
		if not shake then
			return 0
		end
		if not shake.t then
			return 0
		end
		if not shake.dur then
			return 0
		end
		local progress = math.max(0, math.min(1, (shake.t or 0) / math.max(1e-09, shake.dur or 0.11)))
		local amp = math.floor((shake.amp or 2) * (1 - progress) + 0.5)
		if not (amp > 0) then
			return 0
		end
		local sign
		if math.floor((shake.t or 0) * 60) % 2 ~= 0 then
			sign = 1
		else
			sign = -1
		end
		return amp * sign
	end

	imp_explosion.getWorldRect = function(entity, w, h, extraW, extraH)
		local cx = math.floor(((entity and entity.x) or 0) + 0.5)
		local cy = math.floor(((entity and entity.y) or 0) + 0.5)
		local scale = math.max(1, math.floor(tonumber(entity and entity.scale) or 1))
		local footprint = math.max(0.25, math.min(1, tonumber(entity and entity.footprintScale) or 1))
		local size = scale * footprint
		local left = cx + snapCoord(w * size)
		local top = cy + snapCoord(h * size)
		local right = cx + snapCoord((w + (extraW or 1)) * size)
		local bottom = cy + snapCoord((h + (extraH or 1)) * size)
		if not (right > left) then
			right = left + 1
		end
		if not (bottom > top) then
			bottom = top + 1
		end
		return left, top, right - left, bottom - top
	end

	imp_explosion.getOpaqueSpriteCenter = function(entity, sprite, size)
		if not entity or not sprite then
			return (entity and entity.x) or 0, (entity and entity.y) or 0
		end
		local frameW = sprite.frameW or 32
		local frameH = sprite.frameH or 32
		local animName = (entity.anim and entity.anim.name) or "idle"
		local frames
		if sprite.animations then
			if not sprite.animations[animName] then
				animName = "idle"
			end
			frames = (sprite.animations[animName] and sprite.animations[animName].frames) or 1
		else
			frames = 1
		end
		local frame = math.max(1, math.min((entity.anim and entity.anim.frame) or 1, frames))
		local quad = sprite.quads and sprite.quads[animName] and sprite.quads[animName][frame]
		local centerX, centerY
		if sprite.imageData and quad then
			local vx, vy, vw, vh = quad:getViewport()
			local sumX, sumY, count = 0, 0, 0
			for dy = 0, vh - 1 do
				for dx = 0, vw - 1 do
					local _, _, _, a = sprite.imageData:getPixel(vx + dx, vy + dy)
					if a and a > 0 then
						sumX = sumX + dx + 0.5
						sumY = sumY + dy + 0.5
						count = count + 1
					end
				end
			end
			if count > 0 then
				centerX = sumX / count
				centerY = sumY / count
			end
		end
		if not centerX then
			local bound = sprite.bounds and sprite.bounds[animName] and sprite.bounds[animName][frame]
			if not bound then
				centerX = frameW * 0.5
				centerY = frameH * 0.5
			else
				centerX = (bound.x or 0) + (bound.w or frameW) * 0.5
				centerY = (bound.y or 0) + (bound.h or frameH) * 0.5
			end
		end
		local scale = math.max(1, tonumber(size) or 1)
		local facingScale
		if (entity.facing or 1) >= 0 then
			facingScale = scale
		else
			facingScale = -scale
		end
		local resultX = (entity.x or 0) + (centerX - frameW * 0.5) * facingScale + imp_explosion.getVisualOffsetX(entity)
		local resultY = (entity.y or 0) + (centerY - frameH * 0.5) * scale
		return resultX, resultY
	end

	imp_explosion.getFrameInfo = function(t, dur)
		t = math.max(0, tonumber(t) or 0)
		dur = math.max(0.01, tonumber(dur) or 0.42)
		local progress = math.max(0, math.min(1, t / dur))
		if progress >= 1 then
			return nil, nil, progress
		end
		local frame = math.min(6, math.floor(progress * 6) + 1)
		return frame, progress * 6 - (frame - 1), progress
	end

	imp_explosion.forEachRect = function(t, dur, callback)
		if type(callback) ~= "function" then
			return false
		end
		local frame, frac = imp_explosion.getFrameInfo(t, dur)
		if not frame then
			return false
		end
		local function emit(x, y, w, h, r, g, b, a, damaging)
			if damaging == nil then
				damaging = true
			end
			return callback(x, y, w or 1, h or 1, r, g, b, a or 1, damaging) == true
		end
		local function disc(cx, cy, radius, r, g, b, a, damaging)
			for dy = -radius, radius do
				for dx = -radius, radius do
					if dx * dx + dy * dy <= radius * radius + 0.5 then
						if emit(cx + dx, cy + dy, 1, 1, r, g, b, a, damaging) then
							return true
						end
					end
				end
			end
			return false
		end
		if frame == 1 then
			local alpha = 1
			if emit(-3, 0, 1, 1, 1, 0.55, 0.1, alpha) then return true end
			if emit(3, 0, 1, 1, 1, 0.55, 0.1, alpha) then return true end
			if emit(0, -3, 1, 1, 1, 0.55, 0.1, alpha) then return true end
			if emit(0, 3, 1, 1, 1, 0.55, 0.1, alpha) then return true end
			if emit(-2, -1, 5, 3, 1, 0.9, 0.2, alpha) then return true end
			if emit(-1, -2, 3, 5, 1, 0.9, 0.2, alpha) then return true end
			return emit(-1, -1, 3, 3, 1, 1, 1, alpha)
		end
		if frame == 2 then
			local alpha = 1
			if disc(0, 0, 6, 1, 0.45, 0.05, alpha) then return true end
			if disc(0, 0, 4, 1, 0.88, 0.15, alpha) then return true end
			if disc(0, 0, 2, 1, 1, 1, alpha) then return true end
			if emit(-7, 0, 1, 1, 1, 0.6, 0.1, alpha) then return true end
			if emit(7, 0, 1, 1, 1, 0.6, 0.1, alpha) then return true end
			if emit(0, -7, 1, 1, 1, 0.6, 0.1, alpha) then return true end
			return emit(0, 7, 1, 1, 1, 0.6, 0.1, alpha)
		end
		if frame == 3 then
			local alpha = 1
			local rows = {
				{0, 0, 6},
				{-4, -3, 5},
				{4, -3, 5},
				{-4, 3, 5},
				{4, 3, 5},
				{0, -5, 4},
				{0, 5, 4},
			}
			for _, row in ipairs(rows) do
				if disc(row[1], row[2], row[3], 1, 0.48, 0.06, alpha) then
					return true
				end
			end
			for _, row in ipairs(rows) do
				if row[3] >= 5 then
					if disc(row[1], row[2], row[3] - 2, 1, 0.88, 0.2, alpha) then
						return true
					end
				end
			end
			return disc(0, 0, 2, 1, 1, 0.9, alpha)
		end
		if frame == 4 then
			local alpha = 0.95
			local rows = {
				{-6, -5, 4, 1, 0.55, 0.1},
				{6, -5, 4, 1, 0.55, 0.1},
				{-6, 5, 4, 0.95, 0.42, 0.08},
				{6, 5, 4, 0.95, 0.42, 0.08},
				{0, -7, 3, 1, 0.65, 0.15},
				{0, 7, 3, 0.88, 0.38, 0.06},
				{-1, 0, 3, 0.6, 0.28, 0.18, false},
			}
			for _, row in ipairs(rows) do
				if disc(row[1], row[2], row[3], row[4], row[5], row[6], alpha, row[7]) then
					return true
				end
				if row[3] >= 4 then
					if disc(row[1], row[2], row[3] - 2, 1, 0.85, 0.25, alpha) then
						return true
					end
				end
			end
		end
		if frame == 5 then
			local alpha = 0.75 - frac * 0.3
			local rows = {
				{-9, -7, 3},
				{9, -7, 3},
				{-8, 8, 3},
				{8, 8, 3},
				{0, -10, 2},
				{0, 10, 2},
				{-3, -1, 2},
				{3, 1, 2},
			}
			for _, row in ipairs(rows) do
				if disc(row[1], row[2], row[3], 0.55, 0.46, 0.48, alpha, false) then
					return true
				end
				if row[3] >= 3 then
					if emit(row[1], row[2], 1, 1, 0.95, 0.45, 0.15, alpha) then
						return true
					end
				end
			end
		end
		if frame >= 6 then
			local alpha = math.max(0, (1 - frac) * 0.45)
			local rows = {
				{-11, -9, 1, 1, 0.5, 0.42, 0.45, false},
				{11, -8, 1, 1, 0.5, 0.42, 0.45, false},
				{-10, 10, 1, 1, 0.5, 0.42, 0.45, false},
				{10, 11, 1, 1, 0.5, 0.42, 0.45, false},
				{-2, -12, 1, 1, 1, 0.55, 0.15, true},
				{3, 12, 1, 1, 1, 0.55, 0.15, true},
				{-5, 2, 1, 1, 0.4, 0.32, 0.35, false},
				{6, -2, 1, 1, 0.4, 0.32, 0.35, false},
			}
			for _, row in ipairs(rows) do
				if emit(row[1], row[2], row[3], row[4], row[5], row[6], row[7], alpha, row[8]) then
					return true
				end
			end
		end
		return false
	end

	imp_explosion.forEachResolvedPixel = function(t, dur, callback)
		if type(callback) ~= "function" then
			return false
		end
		local seen = {}
		local results = {}
		imp_explosion.forEachRect(t, dur, function(x0, y0, w, h, r, g, b, a, damaging)
			for y = y0, y0 + h - 1 do
				for x = x0, x0 + w - 1 do
					local key = tostring(x) .. ":" .. tostring(y)
					local entry = seen[key]
					if not entry then
						entry = {}
						seen[key] = entry
						results[#results + 1] = entry
					end
					entry.y = y
					entry.x = x
					entry.a = a
					entry.b = b
					entry.g = g
					entry.r = r
					entry.damaging = damaging == true
				end
			end
		end)
		for _, entry in ipairs(results) do
			if callback(entry.x, entry.y, entry.r, entry.g, entry.b, entry.a, entry.damaging) == nil then
				return true
			end
		end
		return false
	end

	local function resolvedDamagePixels(t, dur)
		local frame = imp_explosion.getFrameInfo(t, dur)
		if not frame then
			return nil
		end
		local cached = damagePixelCache[frame]
		if cached then
			return cached
		end
		local results = {}
		imp_explosion.forEachResolvedPixel((frame - 1 + 0.5) / 6, 1, function(x, y, r, g, b, a, damaging)
			if not damaging then
				return
			end
			if not a then
				return
			end
			if 0 >= a then
				return
			end
			results[#results + 1] = {x = x, y = y}
			results.minX = math.min(results.minX or x, x)
			results.maxX = math.max(results.maxX or x, x)
			results.minY = math.min(results.minY or y, y)
			results.maxY = math.max(results.maxY or y, y)
		end)
		damagePixelCache[frame] = results
		return results
	end

	imp_explosion.forEachDamagePixel = function(t, dur, callback)
		if type(callback) ~= "function" then
			return false
		end
		local pixels = resolvedDamagePixels(t, dur)
		if not pixels then
			return false
		end
		for _, entry in ipairs(pixels) do
			if callback(entry.x, entry.y) == nil then
				return true
			end
		end
		return false
	end

	imp_explosion.mayTouch = function(projectile, target)
		if not projectile then
			return false
		end
		if not target then
			return false
		end
		if not target.colX then
			return false
		end
		if not target.colY then
			return false
		end
		if not target.colW then
			return false
		end
		if not target.colH then
			return false
		end
		local pixels = resolvedDamagePixels(projectile.t, projectile.dur)
		if not pixels then
			return false
		end
		if not pixels.minX then
			return false
		end
		local x1, y1 = imp_explosion.getWorldRect(projectile, pixels.minX, pixels.minY, 1, 1)
		local x2, y2, w2, h2 = imp_explosion.getWorldRect(projectile, pixels.maxX, pixels.maxY, 1, 1)
		local right = x2 + w2
		local bottom = y2 + h2
		local colX = target.colX + imp_explosion.getVisualOffsetX(target)
		if right <= colX then
			return false
		end
		if colX + target.colW <= x1 then
			return false
		end
		if bottom <= target.colY then
			return false
		end
		if target.colY + target.colH > y1 then
			return true
		end
		return false
	end

	imp_explosion.targetMask = function(target, sprite)
		if not target then
			return nil
		end
		if not sprite then
			return nil
		end
		if not sprite.imageData then
			return nil
		end
		if not sprite.quads then
			return nil
		end
		if not sprite.bounds then
			return nil
		end
		if not target.colX then
			return nil
		end
		if not target.colY then
			return nil
		end
		if not target.colW then
			return nil
		end
		if not target.colH then
			return nil
		end
		local animName = (target.anim and target.anim.name) or "idle"
		if sprite.animations and not sprite.animations[animName] then
			animName = "idle"
		end
		local frames
		if sprite.animations and sprite.animations[animName] then
			frames = sprite.animations[animName].frames or 1
		else
			frames = 1
		end
		local frame = math.max(1, math.min((target.anim and target.anim.frame) or 1, frames))
		local bound = sprite.bounds and sprite.bounds[animName] and sprite.bounds[animName][frame]
		local quad = sprite.quads and sprite.quads[animName] and sprite.quads[animName][frame]
		if not bound then
			return nil
		end
		if not quad then
			return nil
		end
		local w = bound.w or 0
		if 0 >= w then
			return nil
		end
		local h = bound.h or 0
		if not (0 < h) then
			return nil
		end
		local scaleX = target.colW / bound.w
		local scaleY = target.colH / bound.h
		if scaleX <= 0 then
			return nil
		end
		if not (scaleY > 0) then
			return nil
		end
		local qx, qy = quad:getViewport()
		local left = target.colX + imp_explosion.getVisualOffsetX(target)
		local mask = {}
		mask.imageData = sprite.imageData
		mask.bounds = bound
		mask.qx = qx
		mask.qy = qy
		mask.scaleX = scaleX
		mask.scaleY = scaleY
		mask.facing = target.facing or 1
		mask.left = left
		mask.top = target.colY
		mask.right = left + target.colW
		mask.bottom = target.colY + target.colH
		return mask
	end

	imp_explosion.maskContact = function(mask, x0, y0, x1, y1)
		local ix0 = math.max(x0, mask.left)
		local iy0 = math.max(y0, mask.top)
		local ix1 = math.min(x1, mask.right)
		local iy1 = math.min(y1, mask.bottom)
		if ix1 <= ix0 then
			return false
		end
		if not (iy1 > iy0) then
			return false
		end
		local bound = mask.bounds
		local startX = math.ceil(ix0 - 0.5)
		local startY = math.ceil(iy0 - 0.5)
		local endX = math.ceil(ix1 - 0.5) - 1
		local endY = math.ceil(iy1 - 0.5) - 1
		for py = startY, endY do
			for px = startX, endX do
				local mx = (px + 0.5 - mask.left) / mask.scaleX
				local my = (py + 0.5 - mask.top) / mask.scaleY
				if not (0 > mx) and not (0 > my) and not (mx >= bound.w) and not (my >= bound.h) then
					if mask.facing < 0 then
						mx = bound.w - 1e-09 - mx
					end
					local imgX = math.floor(mask.qx + (bound.x or 0) + mx)
					local imgY = math.floor(mask.qy + (bound.y or 0) + my)
					local _, _, _, a = mask.imageData:getPixel(imgX, imgY)
					if a and a > 0 then
						return true, px + 0.5, py + 0.5
					end
				end
			end
		end
		return false
	end

	imp_explosion.hitsTarget = function(projectile, target, sprite)
		if not projectile then
			return false
		end
		local mask = imp_explosion.targetMask(target, sprite)
		if not mask then
			return false
		end
		local radius = math.max(0, tonumber(projectile.radius) or 0)
		if not (0 >= radius) then
			local px = tonumber(projectile.x) or 0
			local py = tonumber(projectile.y) or 0
			local cx = math.max(mask.left, math.min(px, mask.right))
			local cy = math.max(mask.top, math.min(py, mask.bottom))
			local distSq = (cx - px) * (cx - px) + (cy - py) * (cy - py)
			if distSq > radius * radius then
				return false
			end
			return true, cx, cy
		end
		if not imp_explosion.mayTouch(projectile, target) then
			return false
		end
		local hitX, hitY
		local result = imp_explosion.forEachDamagePixel(projectile.t, projectile.dur, function(x, y)
			local wx, wy, ww, wh = imp_explosion.getWorldRect(projectile, x, y, 1, 1)
			local contact, hx, hy = imp_explosion.maskContact(mask, wx, wy, wx + ww, wy + wh)
			if contact then
				hitY = hy
				hitX = hx
			end
			return contact
		end)
		return result, hitX, hitY
	end
end

-- ===== star_judge_projectile =====
do
	star_judge_projectile = {}
	-- marker-scan options forwarded to space_hunter_projectile's helpers
	local judgeMarkerOpts = {
		frame = 4,
		cacheKey = "_starJudgeProjectileMarker",
		r = 227,
		g = 227,
		b = 227,
	}

	star_judge_projectile.findAttackMarker = function(sprite)
		return space_hunter_projectile.findAttackMarker(sprite, judgeMarkerOpts)
	end

	star_judge_projectile.getProjectileLaunch = function(unit, sprite, size, target, bounds)
		return space_hunter_projectile.getProjectileLaunch(unit, sprite, size, target, bounds, judgeMarkerOpts)
	end

	star_judge_projectile.startPostHitTravel = function(projectile)
		if not projectile then
			return false
		end
		if projectile.asset ~= "StarJudgeProjectile" then
			return false
		end
		if projectile.state == "post_hit_travel" then
			return false
		end
		local vx = tonumber(projectile.vx) or 0
		local vy = tonumber(projectile.vy) or 0
		local speed = math.sqrt(vx * vx + vy * vy)
		local post = {}
		post.x = tonumber(projectile.x) or 0
		post.y = tonumber(projectile.y) or 0
		if speed > 0 then
			post.dx = (vx / speed) or 0
		else
			post.dx = 0
		end
		if speed > 0 then
			post.dy = (vy / speed) or 0
		else
			post.dy = 0
		end
		if speed > 0 then
			post.distance = math.max(1, tonumber(projectile.scale) or 1) * 12
		else
			post.distance = 0
		end
		projectile._starJudgePostHit = post
		projectile.state = "post_hit_travel"
		projectile.visualOnly = true
		projectile.targetOnly = nil
		projectile.life = math.max(tonumber(projectile.life) or 0, 0.8)
		return true
	end

	star_judge_projectile.updatePostHitTravel = function(projectile)
		local post = projectile and projectile._starJudgePostHit
		if not post then
			return false
		end
		if projectile.state ~= "post_hit_travel" then
			return false
		end
		local dx = (projectile.x or 0) - post.x
		local dy = (projectile.y or 0) - post.y
		local dist = dx * post.dx + dy * post.dy + 1e-06
		if not (dist >= post.distance) then
			return false
		end
		projectile.x = post.x + post.dx * post.distance
		projectile.y = post.y + post.dy * post.distance
		projectile.alive = false
		projectile._starJudgePostHit = nil
		return true
	end
end

-- ===== cosmic_sovereign_projectile =====
do
	cosmic_sovereign_projectile = {}
	-- per-animation marker-scan options forwarded to space_hunter_projectile
	local sovereignMarkerOpts = {
		attack = {
			frame = 4,
			animation = "attack",
			cacheKey = "_cosmicAttackMarker",
			r = 111,
			g = 111,
			b = 111,
			exactPixel = true,
			hover = true,
		},
		attack2 = {
			frame = 4,
			animation = "attack2",
			cacheKey = "_cosmicAttack2Marker",
			r = 113,
			g = 112,
			b = 112,
			exactPixel = true,
			hover = true,
		},
	}

	cosmic_sovereign_projectile.getProjectileLaunch = function(unit, sprite, size, target, bounds, animKey)
		local opts = sovereignMarkerOpts[animKey]
		if not opts then
			return nil
		end
		return space_hunter_projectile.getProjectileLaunch(unit, sprite, size, target, bounds, opts)
	end

	cosmic_sovereign_projectile.startImpact = function(projectile)
		if projectile.state == "cosmic_impact" then
			return
		end
		projectile.visualOnly = true
		projectile.state = "cosmic_impact"
		projectile._cosmicImpactAlpha = projectile.alpha or 1
		projectile._cosmicImpactT = 0
		local vx = (projectile.vx or 0) * 0.25
		local vy = (projectile.vy or 0) * 0.25
		projectile.vy = vy
		projectile.vx = vx
		projectile.life = math.max(projectile.life or 0, 0.2)
	end

	cosmic_sovereign_projectile.updateImpact = function(projectile, dt)
		projectile._cosmicImpactT = (projectile._cosmicImpactT or 0) + dt
		local progress = math.min(1, math.max(0, (projectile._cosmicImpactT - 0.04) / 0.12))
		local baseAlpha = projectile._cosmicImpactAlpha or 1
		projectile.alpha = baseAlpha * (1 - progress * progress * (3 - 2 * progress))
		if 1 > progress then
			return
		end
		projectile.alive = false
	end
end

-- ===== combustion_blast_projectile =====
do
	combustion_blast_projectile = {}

	combustion_blast_projectile.marker = function(sprite)
		if not sprite then
			return nil
		end
		local cached = sprite._combustionMarker
		if cached ~= nil then
			if cached then
				return cached
			end
			return nil
		end
		local quad = sprite.quads and sprite.quads.attack3 and sprite.quads.attack3[7]
		if not quad then
			return nil
		end
		local imageData = sprite.imageData
		if not imageData then
			return nil
		end
		local vx, vy, vw, vh = quad:getViewport()
		local sumX, sumY, count = 0, 0, 0
		for dy = 0, vh - 1 do
			for dx = 0, vw - 1 do
				local pr, pg, pb, pa = imageData:getPixel(vx + dx, vy + dy)
				if pa and pa > 0
					and math.floor(pr * 255 + 0.5) == 235
					and math.floor(pg * 255 + 0.5) == 209
					and math.floor(pb * 255 + 0.5) == 10 then
					sumX = sumX + dx + 0.5
					sumY = sumY + dy + 0.5
					count = count + 1
				end
			end
		end
		local result
		if count > 0 then
			result = {x = sumX / count, y = sumY / count}
		else
			result = false
		end
		sprite._combustionMarker = result
		return sprite._combustionMarker or nil
	end

	combustion_blast_projectile.launch = function(ctx, owner, sprite, size, target, baseATK)
		local marker = combustion_blast_projectile.marker(sprite)
		if not marker then
			return nil
		end
		if not target then
			return nil
		end
		local scale = size / math.max(1, sprite.frameH or 32)
		local frameW = sprite.frameW or 40
		local facing
		if (owner.facing or 1) >= 0 then
			facing = 1
		else
			facing = -1
		end
		local airLift = 0
		if _G.__slotBattleSpriteAirLift then
			airLift = _G.__slotBattleSpriteAirLift(owner, size) or 0
		end
		local startX = math.floor((owner.x or 0) - frameW * scale * 0.5)
		local markerX = marker.x
		if facing <= 0 then
			markerX = frameW - markerX
		end
		startX = startX + markerX * scale
		startX = startX + require("src.ui.widgets").sprite_anchor.turnShift(owner, sprite, scale)
		local startY = math.floor((owner.y or 0) - airLift - size * 0.5)
		startY = startY + marker.y * scale
		startY = startY - (owner._jumpYOffset or 0)
		local shake = owner.hitShake
		if shake and shake.t and shake.dur then
			local progress = math.max(0, math.min(1, shake.t / math.max(0.001, shake.dur)))
			local amp = math.floor((shake.amp or 2) * (1 - progress) + 0.5)
			local sign
			if math.floor(shake.t * 60) % 2 ~= 0 then
				sign = 1
			else
				sign = -1
			end
			startX = startX + amp * sign
		end
		local targetX
		if target.colX and target.colW then
			targetX = target.colX + target.colW * 0.5
		end
		if not targetX then
			targetX = target.x or (startX + facing)
		end
		local targetY
		if target.colY and target.colH then
			targetY = target.colY + target.colH * 0.5
		end
		if not targetY then
			targetY = target.y or startY
		end
		local dx = targetX - startX
		local dy = targetY - startY
		local dist = math.sqrt(dx * dx + dy * dy)
		local dirX, dirY
		if dist >= 0.0001 then
			dirX = dx / dist
			dirY = dy / dist
		else
			dirX = facing
			dirY = 0
			dist = 1
		end
		local assetDef = ctx.assets and ctx.assets.projectiles and ctx.assets.projectiles.CombustionBlastProjectile
		local effects = (owner.primarySkillDef and owner.primarySkillDef.effects) or {}
		local projectile = {
			state = "flight",
			animFrames = 4,
			animT = 0,
			alive = true,
			frame = 1,
			combustionBlast = true,
			side = "ally",
			life = 2.5,
			asset = "CombustionBlastProjectile",
			holdSpawnPosition = true,
			kind = "projectile",
			battleSkillDamage = true,
		}
		projectile.owner = owner
		projectile.awakeningCast = owner._awakening and owner._awakening.cast
		projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
		projectile.x = startX
		projectile.y = startY
		projectile.startX = startX
		projectile.startY = startY
		projectile.vx = dirX * ((assetDef and assetDef.travelSpeed) or 220)
		projectile.vy = dirY * ((assetDef and assetDef.travelSpeed) or 220)
		projectile.dirX = dirX
		projectile.dirY = dirY
		projectile.rot = math.atan2(dirY, dirX)
		projectile.scale = scale
		projectile.hitTargets = {}
		projectile.baseATK = baseATK
		projectile.dmg = baseATK * (owner.skill.dmgMul or 1)
		projectile.maxTargets = owner.skill.maxTargets or 3
		projectile.splashRadius = owner.skill.radius or 65
		projectile.explosionMul = effects.explosionMul or 0.8
		ctx.projectiles = ctx.projectiles or {}
		ctx.projectiles[#ctx.projectiles + 1] = projectile
		require("src.ui.effects").combustion_blast.launchFlash(ctx, projectile)
		return projectile
	end

	combustion_blast_projectile.startAfterglow = function(projectile)
		if projectile.state == "combustion_afterglow" then
			return
		end
		projectile.visualOnly = true
		projectile.state = "combustion_afterglow"
		local glow = {t = 0, dur = 0.18}
		glow.x = projectile.x
		glow.y = projectile.y
		glow.alpha = projectile.alpha or 1
		glow.distance = math.max(12, math.min(22, (projectile.scale or 1) * 10))
		projectile._combustionAfterglow = glow
		projectile.vy = 0
		projectile.vx = 0
		projectile.life = math.max(projectile.life or 0, 0.23)
	end

	combustion_blast_projectile.updateAfterglow = function(projectile, dt)
		local glow = projectile._combustionAfterglow
		if not glow then
			return
		end
		glow.t = math.min(glow.dur, glow.t + math.max(0, dt))
		local progress = glow.t / glow.dur
		local travel = glow.distance * (1 - (1 - progress) ^ 2)
		projectile.y = glow.y + (projectile.dirY or 0) * travel
		projectile.x = glow.x + (projectile.dirX or 1) * travel
		local fade = math.max(0, math.min(1, (progress - 0.15) / 0.85))
		projectile.alpha = glow.alpha * (1 - fade * fade * (3 - 2 * fade))
		if 1 > progress then
			return
		end
		projectile.alive = false
	end
end

-- ===== gunslinger_bullet =====
do
	gunslinger_bullet = {}

	gunslinger_bullet.isOracle = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "예언자" or value == "Oracle" or value == "예언자 (Oracle)" then
				return true
			end
		end
		if gunslinger_bullet.isLichLord(unit) then
			return false
		end
		if unit.grade == "prism" or unit.jackpot5th == true then
			return tonumber(unit.rank or unit.star) == 3
		end
		return false
	end

	gunslinger_bullet.isLichLord = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "리치로드" or value == "Lich Lord" or value == "리치로드 (Lich Lord)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isLich = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "리치" or value == "Lich" or value == "리치 (Lich)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isDiviner = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "예지술사" or value == "Diviner" or value == "예지술사 (Diviner)" then
				return true
			end
		end
		if gunslinger_bullet.isLich(unit) then
			return false
		end
		if unit.grade == "prism" or unit.jackpot5th == true then
			return tonumber(unit.rank or unit.star) == 2
		end
		return false
	end

	gunslinger_bullet.isForbiddenMage = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "금단술사" or value == "Forbidden Mage" or value == "금단술사 (Forbidden Mage)" then
				return true
			end
		end
		if unit.grade == "prism" or unit.jackpot5th == true then
			return (tonumber(unit.rank or unit.star) or 1) <= 1
		end
		return false
	end

	gunslinger_bullet.isWarlock = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "워록" or value == "Warlock" or value == "워록 (Warlock)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isArchmage = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "아크메이지" or value == "Archmage" or value == "아크메이지 (Archmage)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isDarkMage = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "흑마법사" or value == "Dark Mage" or value == "흑마법사 (Dark Mage)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isAbyssMage = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "심연술사" or value == "Abyss Mage" or value == "심연술사 (Abyss Mage)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isBoneMage = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "해골술사" or value == "Bone Mage" or value == "해골술사 (Bone Mage)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isSeraph = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "A" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "세라프" or value == "Seraph" or value == "세라프 (Seraph)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isEclipse = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "A" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "이클립스" or value == "Eclipse" or value == "이클립스 (Eclipse)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isSilverSniper = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "A" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "은빛사수" or value == "Silver Sniper" or value == "은빛사수 (Silver Sniper)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isCupid = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "A" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "큐피드" or value == "Cupid" or value == "큐피드 (Cupid)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isSharpshooter = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "A" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "명궁" or value == "Sharpshooter" or value == "명궁 (Sharpshooter)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isSkeletonArcher = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "A" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "해골궁수" or value == "Skeleton Archer" or value == "해골궁수 (Skeleton Archer)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.usesDarkArcherArrow = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "A" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "암흑사수" or value == "Dark Archer" or value == "암흑사수 (Dark Archer)" then
				return true
			end
			if value == "레이븐" or value == "Raven" or value == "레이븐 (Raven)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isIllusionArcher = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "A" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "환영사수" or value == "Illusion Archer" or value == "환영사수 (Illusion Archer)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isMirage = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "A" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "미라지" or value == "Mirage" or value == "미라지 (Mirage)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.beginArcherBurst = function(unit)
		local count
		if gunslinger_bullet.isSkeletonArcher(unit) or gunslinger_bullet.usesDarkArcherArrow(unit) then
			count = 1
		end
		unit._archerBurstRemaining = count
		unit._archerBurstRewind = nil
		unit._archerBurstSecond = nil
	end

	gunslinger_bullet.prepareArcherBurst = function(unit)
		local rewind = unit._archerBurstRewind
		if not rewind then
			return
		end
		unit._archerBurstRewind = nil
		local ready = unit.shotPending
			and unit.anim
			and unit.anim.name == "attack"
			and not unit.dying
			and unit.alive ~= false
			and (unit.hp or 1) > 0
		if not ready then
			unit._archerBurstSecond = nil
			unit._archerBurstRemaining = nil
			return
		end
		unit.anim.t = 0
		unit.anim.frame = rewind
		unit._archerBurstSecond = true
		unit._archerShotSfxPlayed = nil
	end

	gunslinger_bullet.afterArcherRelease = function(unit, frame)
		if not unit._archerBurstRemaining then
			return
		end
		if unit._isVolleyShot then
			return
		end
		unit._archerBurstRemaining = nil
		unit._archerBurstRewind = math.max(1, frame - 2)
	end

	gunslinger_bullet.isArcanist = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "비술사" or value == "Arcanist" or value == "비술사 (Arcanist)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isCrystalMage = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "수정술사" or value == "Crystal Mage" or value == "수정술사 (Crystal Mage)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isFlamecaller = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "화령술사" or value == "Flamecaller" or value == "화령술사 (Flamecaller)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isSalamander = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "샐러맨더" or value == "Salamander" or value == "샐러맨더 (Salamander)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.isUndine = function(unit)
		if not unit then
			return false
		end
		if unit.sym ~= "M" then
			return false
		end
		for _, key in ipairs({"subclass", "subclassName", "subclassKey"}) do
			local value = unit[key]
			if value == "운디네" or value == "Undine" or value == "운디네 (Undine)" then
				return true
			end
		end
		return false
	end

	gunslinger_bullet.holdReleaseFrame = function(unit)
		if gunslinger_bullet.isEclipse(unit) or gunslinger_bullet.isSilverSniper(unit) then
			if unit.shotPending and unit.anim and unit.anim.name == "attack" then
				local frame = unit.anim.frame or 1
				if frame >= 3 then
					unit.anim.t = 0
					unit.anim.frame = 3
					return
				end
			end
		end
		if gunslinger_bullet.isBoneMage(unit) or gunslinger_bullet.isAbyssMage(unit) or gunslinger_bullet.isArchmage(unit) then
			if unit.shotPending and unit.anim and unit.anim.name == "attack" then
				local frame = unit.anim.frame or 1
				if frame >= 4 then
					unit.anim.t = 0
					unit.anim.frame = 4
					return
				end
			end
		end
		if gunslinger_bullet.usesDarkArcherArrow(unit) then
			if unit.shotPending and unit.anim and unit.anim.name == "attack" then
				local frame = unit.anim.frame or 1
				if frame >= 9 then
					unit.anim.t = 0
					unit.anim.frame = 9
					return
				end
			end
		end
		if gunslinger_bullet.isSeraph(unit) or gunslinger_bullet.isCupid(unit) or gunslinger_bullet.isSharpshooter(unit) or gunslinger_bullet.isSkeletonArcher(unit) or gunslinger_bullet.isIllusionArcher(unit) or gunslinger_bullet.isMirage(unit) then
			if unit.shotPending and unit.anim and unit.anim.name == "attack" then
				local frame = unit.anim.frame or 1
				if frame >= 8 then
					unit.anim.t = 0
					unit.anim.frame = 8
					return
				end
			end
		end
		if gunslinger_bullet.isSalamander(unit) then
			if unit.shotPending and unit.anim and unit.anim.name == "attack" then
				local frame = unit.anim.frame or 1
				if frame >= 7 then
					unit.anim.t = 0
					unit.anim.frame = 7
					return
				end
			end
		end
		if gunslinger_bullet.isCrystalMage(unit) or gunslinger_bullet.isUndine(unit) or gunslinger_bullet.isDarkMage(unit) or gunslinger_bullet.isWarlock(unit) or gunslinger_bullet.isForbiddenMage(unit) or gunslinger_bullet.isDiviner(unit) or gunslinger_bullet.isLich(unit) or gunslinger_bullet.isLichLord(unit) or gunslinger_bullet.isOracle(unit) then
			if unit.shotPending and unit.anim and unit.anim.name == "attack" then
				local frame = unit.anim.frame or 1
				if frame >= 5 then
					unit.anim.t = 0
					unit.anim.frame = 5
					return
				end
			end
		end
		if gunslinger_bullet.isArcanist(unit) or gunslinger_bullet.isFlamecaller(unit) then
			if unit.shotPending and unit.anim and unit.anim.name == "attack" then
				local frame = unit.anim.frame or 1
				if frame >= 6 then
					unit.anim.t = 0
					unit.anim.frame = 6
					return
				end
			end
		end
		if unit then
			if unit.shotPending and unit.anim and unit.anim.name == "attack" then
				local frame = unit.anim.frame or 1
				if frame >= 3 then
					if unit.subclass == "척탄병" or unit.subclassName == "척탄병" or unit.subclassKey == "척탄병" or unit.subclass == "폭파대장" or unit.subclassName == "폭파대장" or unit.subclassKey == "폭파대장" then
						unit.anim.t = 0
						unit.anim.frame = 3
						return
					end
				end
			end
		end
		if unit and unit.sym == "A" then
			if unit.shotPending and unit.anim and unit.anim.name == "attack" then
				if unit.subclass == "화포수" or unit.subclassName == "화포수" or unit.subclassKey == "화포수" then
					unit.anim.t = 0
					unit.anim.frame = 1
					return
				end
			end
		end
		if unit and unit.sym == "A" then
			if unit.shotPending and unit.anim and unit.anim.name == "attack" then
				local frame = unit.anim.frame or 1
				if frame >= 3 then
					if unit.subclass == "총포수" or unit.subclassName == "총포수" or unit.subclassKey == "총포수" or unit.subclass == "캐노니어" or unit.subclassName == "캐노니어" or unit.subclassKey == "캐노니어" then
						unit.anim.t = 0
						unit.anim.frame = 3
						return
					end
				end
			end
		end
	end

	gunslinger_bullet.anchor = function(unit, sprite, size, frame, r, g, b, animName)
		local resultX, resultY, _, offX, offY = __slotGetJesterCardAnchor(unit, sprite, size, animName or "attack", frame or 3, r or 235, g or 209, b or 9)
		local baseX = (unit.x or 0) - size * 0.5
		local airLift = 0
		if _G.__slotBattleSpriteAirLift then
			airLift = _G.__slotBattleSpriteAirLift(unit, size) or 0
		end
		local baseY = (unit.y or 0) - size * 0.5
		if sprite and sprite.pixelScaleBase then
			local t1, t2, t3 = require("src.ui.widgets").sprite_anchor.allyTransform(unit, sprite, size)
			baseY = t2
			baseX = t1
			resultX = baseX + offX * t3
			resultY = baseY + offY * t3
		end
		resultX = resultX + math.floor(baseX) - baseX
		resultY = resultY + math.floor(baseY - airLift) - baseY
		resultY = resultY - (unit._jumpYOffset or 0)
		local shake = unit.hitShake
		if shake and shake.t and shake.dur then
			local progress = math.max(0, math.min(1, shake.t / math.max(0.001, shake.dur)))
			local amp = math.floor((shake.amp or 2) * (1 - progress) + 0.5)
			local sign
			if math.floor(shake.t * 60) % 2 ~= 0 then
				sign = 1
			else
				sign = -1
			end
			resultX = resultX + amp * sign
		end
		if unit.skill and unit.skill.kind == "ShatterCannon" then
			resultX = resultX + require("src.ui.effects").shatter_cannon.offset(unit, size / (sprite.frameH or 32))
		end
		return resultX, resultY
	end

	gunslinger_bullet.launchSuppressive = function(ctx, owner, sprite, size, target, baseATK)
		local shatter = owner.skill.kind == "ShatterCannon"
		local startX, startY
		if shatter then
			startX, startY = gunslinger_bullet.anchor(owner, sprite, size, 4, 232, 206, 8, "attack2")
		else
			startX, startY = gunslinger_bullet.anchor(owner, sprite, size, 1, 111, 109, 107)
		end
		local targetX
		if target.colX and target.colW then
			targetX = target.colX + target.colW * 0.5
		else
			targetX = target.x
		end
		local targetY
		if target.colY and target.colH then
			targetY = target.colY + target.colH * 0.5
		else
			targetY = target.y
		end
		local dx = targetX - startX
		local dy = targetY - startY
		local dist = math.sqrt(dx * dx + dy * dy)
		local dirX, dirY
		if dist >= 0.0001 then
			dirX = dx / dist
			dirY = dy / dist
		else
			dirX = owner.facing or 1
			dirY = 0
			dist = 1
		end
		local assetName
		if shatter then
			assetName = "CannoneerProjectile"
		else
			assetName = "SuppressiveRoundProjectile"
		end
		local assetDef = ctx.assets and ctx.assets.projectiles and ctx.assets.projectiles[assetName]
		local speed = (assetDef and assetDef.travelSpeed) or 250
		local projectile = {
			state = "flight",
			animT = 0,
			alive = true,
			frame = 1,
			side = "ally",
			holdSpawnPosition = true,
			kind = "projectile",
			battleSkillDamage = true,
		}
		projectile.asset = assetName
		projectile.owner = owner
		projectile.awakeningCast = owner._awakening and owner._awakening.cast
		projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
		projectile.x = startX
		projectile.y = startY
		projectile.startX = startX
		projectile.startY = startY
		projectile.vx = dirX * speed
		projectile.vy = dirY * speed
		projectile.dirX = dirX
		projectile.dirY = dirY
		projectile.rot = math.atan2(dirY, dirX)
		projectile.scale = size / (sprite.frameH or 32)
		projectile.life = math.max(2.5, dist / speed + 1)
		if shatter then
			projectile.animFrames = 4
		else
			projectile.animFrames = 1
		end
		projectile.hitTargets = {}
		projectile.targetOnly = target
		projectile.suppressiveRound = not shatter
		projectile.shatterCannon = shatter
		local dmgMul = owner.skill.dmgMul
		if not dmgMul then
			if shatter then
				dmgMul = 2
			else
				dmgMul = 1.5
			end
		end
		projectile.dmg = baseATK * dmgMul
		local debuffDuration = owner.skill.dur
		if not debuffDuration then
			if shatter then
				debuffDuration = 4
			else
				debuffDuration = 3
			end
		end
		projectile.debuffDuration = debuffDuration
		ctx.projectiles = ctx.projectiles or {}
		ctx.projectiles[#ctx.projectiles + 1] = projectile
		if not shatter then
			require("src.ui.effects").suppressive_round.launch(ctx, projectile)
		end
		return projectile
	end
end

-- ===== grenadier_bomb =====
do
	grenadier_bomb = {}

	local function clamp(value, lo, hi)
		return math.max(lo, math.min(hi, value))
	end

	local function geometry(projectile, sprite)
		local bound = sprite and sprite.bounds and sprite.bounds[projectile.frame]
		local w = ((bound and bound.w) or 16) * projectile.scale
		local h = ((bound and bound.h) or 16) * projectile.scale
		if projectile.state == "explode" and projectile.groundY then
			projectile.y = math.floor(projectile.groundY - h * 0.5 + 0.5)
		end
		projectile.colH = h
		projectile.colW = w
		projectile.colY = projectile.y - h * 0.5
		projectile.colX = projectile.x - w * 0.5
	end

	-- if the projectile's rect overlaps the target's, tail-call fn(projectile, sprite, target)
	local function overlapGate(projectile, sprite, target, fn)
		if not target.colX then
			return false
		end
		if not target.colY then
			return false
		end
		if not target.colW then
			return false
		end
		if not target.colH then
			return false
		end
		if target.colX + target.colW <= projectile.colX then
			return false
		end
		if projectile.colX + projectile.colW <= target.colX then
			return false
		end
		if target.colY + target.colH <= projectile.colY then
			return false
		end
		if not (projectile.colY + projectile.colH > target.colY) then
			return false
		end
		return fn(projectile, sprite, target)
	end

	local function startExplode(projectile, sprite)
		projectile.animT = 0
		projectile.animFrames = 6
		projectile.frame = 1
		projectile.asset = projectile.explosionAsset or "GrenadierExplosion"
		projectile.state = "explode"
		projectile.primary = projectile.target
		geometry(projectile, sprite)
	end

	grenadier_bomb.launch = function(ctx, x, y, endX, endY, dmg, scale, opts)
		opts = opts or {}
		local target = opts.grenadierTarget
		if target then
			if ctx.entityGroundPoint then
				endX, endY = ctx.entityGroundPoint(ctx, target, (scale or 1) * 32)
			elseif target.colY and target.colH then
				endY = target.colY + target.colH
			end
		end
		local dist = math.sqrt((endX - x) ^ 2 + (endY - y) ^ 2)
		local projectile = {
			rot = 0,
			flightT = 0,
			alive = true,
			frame = 1,
			holdSpawnPosition = true,
			kind = "projectile",
			battleSkillDamage = false,
			state = "flight",
			animFrames = 4,
			animT = 0,
			side = "ally",
			asset = "GrenadierBomb",
			hitCount = 0,
			grenadierBomb = true,
		}
		projectile.x = x
		projectile.y = y
		projectile.startX = x
		projectile.startY = y
		projectile.endX = endX
		projectile.endY = endY
		projectile.groundY = endY
		projectile.flightDur = clamp(dist / 200, 0.35, 0.85)
		projectile.arcHeight = clamp(dist * 0.35, 24, 65)
		projectile.owner = opts.owner
		projectile.chainCast = opts.chainCast or require("src.game.combat").chain_casting.capture(opts.owner)
		projectile.target = opts.grenadierTarget
		projectile.dmg = dmg
		projectile.scale = scale or 1
		projectile.hitTargets = {}
		projectile.basicAttack = opts.basicAttack
		projectile.basicAttackAtkMul = opts.basicAttackAtkMul
		projectile.knockback = opts.knockback
		projectile.crossfireAttack = opts.crossfireAttack
		ctx.projectiles = ctx.projectiles or {}
		ctx.projectiles[#ctx.projectiles + 1] = projectile
		require("src.game.awakening").projectile(ctx, projectile, target)
		return projectile
	end

	grenadier_bomb.launchConcussion = function(ctx, owner, sprite, size, target, baseATK)
		local startX, startY = gunslinger_bullet.anchor(owner, sprite, size, 4, 40, 38, 37, "attack2")
		local projectile = grenadier_bomb.launch(ctx, startX, startY, target.x, target.y, baseATK * (owner.skill.dmgMul or 1.4), size / (sprite and sprite.frameH or 32), {
			owner = owner,
			awakeningCast = owner._awakening and owner._awakening.cast,
			chainCast = require("src.game.combat").chain_casting.capture(owner),
			grenadierTarget = target,
		})
		projectile.explosionAsset = "ConcussionBombExplosion"
		projectile.flightAsset = "ConcussionBomb"
		projectile.asset = "ConcussionBomb"
		projectile.battleSkillDamage = true
		projectile.concussionBomb = true
		projectile.stunDur = owner.skill.stunDur or 0.5
		projectile.maxTargets = tonumber(owner.skill.maxTargets) or 3
		return projectile
	end

	grenadier_bomb.update = function(ctx, projectile, dt, targetFilter, hitCheck, damageFn)
		if projectile.timedKeg then
			return require("src.game.projectiles").timed_keg.update(ctx, projectile, dt, targetFilter, hitCheck, damageFn)
		end
		if not projectile.alive then
			return
		end
		if not (dt > 0) then
			return
		end
		if projectile.holdSpawnPosition then
			projectile.holdSpawnPosition = nil
			return
		end
		local assets = (ctx.assets and ctx.assets.projectiles) or {}
		local flightSprite = assets[projectile.flightAsset or "GrenadierBomb"]
		local explosionSprite = assets[projectile.explosionAsset or "GrenadierExplosion"]
		if projectile.state == "flight" then
			projectile.flightT = math.min(projectile.flightDur, projectile.flightT + dt)
			local progress = projectile.flightT / projectile.flightDur
			projectile.x = math.floor(projectile.startX + (projectile.endX - projectile.startX) * progress + 0.5)
			local frameDur = (flightSprite and flightSprite.speed) or 0.1
			projectile.frame = math.floor(projectile.flightT / frameDur) % 4 + 1
			local bound = flightSprite and flightSprite.bounds and flightSprite.bounds[projectile.frame]
			local halfH = ((bound and bound.h) or 16) * projectile.scale * 0.5
			projectile.y = math.floor(projectile.startY + (projectile.endY - halfH - projectile.startY) * progress - projectile.arcHeight * 4 * progress * (1 - progress) + 0.5)
			geometry(projectile, flightSprite)
			if projectile.flightDur > projectile.flightT then
				return
			end
			startExplode(projectile, explosionSprite)
			require("src.game.awakening").explosionStarted(ctx, projectile, explosionSprite)
			if projectile.concussionBomb then
				require("src.audio.procedural_audio").playBigGrenadeExplosion(ctx.assets, ctx.ui)
			else
				require("src.audio.procedural_audio").playGrenadeExplosion(ctx.assets, ctx.ui)
			end
			return
		end
		local frameDur = (explosionSprite and explosionSprite.speed) or 0.1
		local animT = projectile.animT + dt
		if projectile.frame < 2 and animT >= frameDur then
			animT = frameDur
		end
		projectile.animT = animT
		projectile.frame = math.floor(animT / frameDur) + 1
		if 6 >= projectile.frame then
			geometry(projectile, explosionSprite)
			if projectile.frame == 2 then
				grenadier_bomb.explosionDamage(ctx, projectile, explosionSprite, targetFilter, hitCheck, damageFn)
			end
			return
		end
		projectile.alive = false
	end

	grenadier_bomb.explosionDamage = function(ctx, projectile, sprite, targetFilter, hitCheck, damageFn)
		geometry(projectile, sprite)
		local hits = {}
		for index, enemy in ipairs(ctx.enemies or {}) do
			if not projectile.hitTargets[enemy] then
				if targetFilter(enemy, projectile.owner, ctx) then
					if overlapGate(projectile, sprite, enemy, hitCheck) then
						local entry = {}
						entry.unit = enemy
						entry.index = index
						entry.distance = ((enemy.x or 0) - projectile.x) ^ 2 + ((enemy.y or 0) - projectile.y) ^ 2
						hits[#hits + 1] = entry
					end
				end
			end
		end
		table.sort(hits, function(a, b)
			if a.unit == b.unit then
				return false
			end
			if a.unit == projectile.primary then
				return true
			end
			if b.unit == projectile.primary then
				return false
			end
			if a.distance == b.distance then
				return a.index < b.index
			end
			return a.distance < b.distance
		end)
		for _, entry in ipairs(hits) do
			local hitCount = projectile.hitCount
			local limit
			if projectile.battleSkillDamage then
				limit = require("src.game.combat").branching_bloom.limit(ctx, projectile.owner, projectile.maxTargets or 4)
			end
			if not limit then
				limit = projectile.maxTargets or 4
			end
			if not (limit > hitCount) then
				return
			end
			local unit = entry.unit
			if projectile.basicAttack and not projectile.basicAttackCounted then
				projectile.dmg = __slotPrepareClassTrainingBasicAttack(projectile.owner, unit, projectile.dmg, projectile.basicAttackAtkMul or 1, ctx)
				projectile.basicAttackCounted = true
			end
			projectile.hitCount = projectile.hitCount + 1
			projectile.hitTargets[unit] = true
			local stunned
			if projectile.concussionBomb then
				stunned = require("src.game.unit_abilities").timed_keg.hasDebuff(unit)
			else
				stunned = projectile.concussionBomb
			end
			local extraHandled
			if projectile.battleSkillDamage then
				extraHandled = require("src.game.combat").branching_bloom.extra(ctx, projectile.owner, projectile.hitCount, projectile.maxTargets or 4, unit, projectile.dmg, damageFn)
			end
			if not extraHandled then
				local opts = {explosion = true}
				opts.basicAttack = projectile.basicAttack ~= true
				opts.projectile = projectile
				opts.awakeningAction = projectile.awakeningAction
				opts.awakeningCast = projectile.awakeningCast
				opts.impactX = projectile.x
				opts.impactY = projectile.y
				opts.explosionRadius = math.min(30, (unit.colW or 60) * 0.5, (unit.colH or 60) * 0.5)
				opts.chainCast = projectile.chainCast or false
				opts.battleSkillDamage = projectile.battleSkillDamage == true
				opts.crossfireAttack = projectile.crossfireAttack
				damageFn(unit, projectile.dmg, projectile.owner, projectile.knockback, opts)
				if stunned then
					if unit.alive and not unit.dying then
						unit.stunT = math.max(unit.stunT or 0, projectile.stunDur or 0.5)
					end
				end
			end
		end
	end

	grenadier_bomb.geometry = geometry
end

-- ===== timed_keg =====
do
	timed_keg = {}

	local function startKegExplode(ctx, projectile)
		projectile.animT = 0
		projectile.animFrames = 6
		projectile.frame = 1
		projectile.asset = "TimedKegExplosion"
		projectile.state = "explode"
		require("src.audio.procedural_audio").playBigGrenadeExplosion(ctx.assets, ctx.ui)
	end

	timed_keg.anchor = function(ctx, target, size)
		local sprite
		if ctx.getUnitAssetForEnemy then
			sprite = ctx.getUnitAssetForEnemy(ctx, target)
		end
		local animName = (target.anim and target.anim.name) or "idle"
		if sprite and sprite.animations and not sprite.animations[animName] then
			animName = "idle"
		end
		local frames
		if sprite and sprite.animations and sprite.animations[animName] then
			frames = sprite.animations[animName].frames or 1
		else
			frames = 1
		end
		local frame = math.max(1, math.min((target.anim and target.anim.frame) or 1, frames))
		local quad = sprite and sprite.quads and sprite.quads[animName] and sprite.quads[animName][frame]
		local bound = sprite and sprite.bounds and sprite.bounds[animName] and sprite.bounds[animName][frame]
		if quad and bound and sprite.imageData and target.colX and target.colY and target.colW and target.colH then
			sprite._kegAnchors = sprite._kegAnchors or {}
			local key = animName .. ":" .. frame
			local cached = sprite._kegAnchors[key]
			if not cached then
				local vx, vy, vw, vh = quad:getViewport()
				local minX, maxX = vw, -1
				local minY, maxY = vh, -1
				for dy = 0, vh - 1 do
					local rowMinX, rowMaxX = vw, -1
					for dx = 0, vw - 1 do
						local _, _, _, a = sprite.imageData:getPixel(vx + dx, vy + dy)
						if a and a > 0 then
							rowMinX = math.min(rowMinX, dx)
							rowMaxX = math.max(rowMaxX, dx)
						end
					end
					if rowMaxX >= 0 then
						minY = math.min(minY, dy)
						maxY = dy
						maxX = rowMaxX
						minX = rowMinX
					end
				end
				if maxY < 0 then
					cached = false
				else
					cached = {x = (minX + maxX + 1) * 0.5, y = (minY + maxY + 1) * 0.5}
				end
				sprite._kegAnchors[key] = cached
			end
			if cached then
				local scaleX = target.colW / math.max(1, bound.w)
				local scaleY = target.colH / math.max(1, bound.h)
				local offX = cached.x - bound.x
				local facing = target.facing or -1
				if facing < 0 then
					offX = bound.w - offX
				end
				local resultX = target.colX + offX * scaleX
				local resultY = target.colY + (cached.y - bound.y) * scaleY
				return resultX, resultY
			end
		end
		local cx
		if target.colX and target.colW then
			cx = target.colX + target.colW * 0.5
		else
			cx = target.x or 0
		end
		local cy
		if target.colY and target.colH then
			cy = target.colY + target.colH * 0.5
		else
			cy = target.y or 0
		end
		return cx, cy
	end

	timed_keg.launch = function(ctx, owner, sprite, size, target, baseATK)
		local startX, startY = gunslinger_bullet.anchor(owner, sprite, size, 6, 177, 210, 218, "attack2")
		local endX, endY = timed_keg.anchor(ctx, target, size)
		local dist = math.sqrt((endX - startX) ^ 2 + (endY - startY) ^ 2)
		local projectile = {
			flightT = 0,
			rot = 0,
			alive = true,
			fuse = 1.5,
			attachedT = 0,
			timedKeg = true,
			frame = 1,
			maxTargets = 3,
			holdSpawnPosition = true,
			kind = "projectile",
			battleSkillDamage = true,
			state = "flight",
			animFrames = 8,
			animT = 0,
			side = "ally",
			asset = "TimedKeg",
			basicAttack = false,
			hitCount = 0,
			grenadierBomb = true,
		}
		projectile.owner = owner
		projectile.awakeningCast = owner._awakening and owner._awakening.cast
		projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
		projectile.target = target
		projectile.primary = target
		projectile.x = startX
		projectile.y = startY
		projectile.startX = startX
		projectile.startY = startY
		projectile.endX = endX
		projectile.endY = endY
		projectile.scale = size / (sprite.frameH or 32)
		projectile.flightDur = math.max(0.35, math.min(0.85, dist / 240))
		projectile.arcHeight = math.max(20, math.min(55, dist * 0.25))
		projectile.dmg = baseATK * (owner.skill.dmgMul or 1.1)
		projectile.knockback = {dist = 12}
		projectile.hitTargets = {}
		ctx.projectiles = ctx.projectiles or {}
		ctx.projectiles[#ctx.projectiles + 1] = projectile
		return projectile
	end

	timed_keg.blink = function(projectile)
		if projectile.state ~= "attached" then
			return 0
		end
		local progress = math.max(0, math.min(projectile.fuse, projectile.attachedT or 0))
		local phase = progress * 1.5 + progress * 8.5 * progress / (projectile.fuse * 2)
		return (0.5 - 0.5 * math.cos(math.pi * phase * 2)) ^ 3
	end

	timed_keg.update = function(ctx, projectile, dt, targetFilter, hitCheck, damageFn)
		if not projectile.alive then
			return
		end
		if not (dt > 0) then
			return
		end
		local assets = (ctx.assets and ctx.assets.projectiles) or {}
		if projectile.state == "explode" then
			local target = projectile.target
			local targetOk = target and target.alive and not target.dying and (target.hp or 1) > 0
			if not targetOk then
				startKegExplode(ctx, projectile)
				return
			end
		end
		if projectile.holdSpawnPosition then
			projectile.holdSpawnPosition = nil
			return
		end
		if projectile.state == "flight" then
			projectile.flightT = math.min(projectile.flightDur, projectile.flightT + dt)
			local progress = projectile.flightT / projectile.flightDur
			local ax, ay = timed_keg.anchor(ctx, projectile.target, projectile.scale * 32)
			projectile.x = math.floor(projectile.startX + (ax - projectile.startX) * progress + 0.5)
			projectile.y = math.floor(projectile.startY + (ay - projectile.startY) * progress - projectile.arcHeight * 4 * progress * (1 - progress) + 0.5)
			projectile.frame = math.floor(projectile.flightT / 0.1) % 8 + 1
			if 1 > progress then
				return
			end
			projectile.attachedT = 0
			projectile.animFrames = 8
			projectile.frame = 1
			projectile.state = "attached"
			projectile.y = math.floor(ay + 0.5)
			projectile.x = math.floor(ax + 0.5)
			return
		end
		if projectile.state == "attached" then
			local ax, ay = timed_keg.anchor(ctx, projectile.target, projectile.scale * 32)
			projectile.y = math.floor(ay + 0.5)
			projectile.x = math.floor(ax + 0.5)
			projectile.attachedT = math.min(projectile.fuse, projectile.attachedT + dt)
			if projectile.fuse > projectile.attachedT then
				return
			end
			startKegExplode(ctx, projectile)
			return
		end
		local explosionSprite = assets["TimedKegExplosion"]
		local frameDur = (explosionSprite and explosionSprite.speed) or 0.1
		local animT = projectile.animT + dt
		if projectile.frame < 2 and animT >= frameDur then
			animT = frameDur
		end
		projectile.frame = math.floor(animT / frameDur) + 1
		projectile.animT = animT
		if not (6 >= projectile.frame) then
			projectile.alive = false
			return
		end
		grenadier_bomb.geometry(projectile, explosionSprite)
		if projectile.frame == 2 then
			grenadier_bomb.explosionDamage(ctx, projectile, explosionSprite, targetFilter, hitCheck, damageFn)
		end
	end
end

-- ===== cannoneer_projectile =====
do
	cannoneer_projectile = {}

	cannoneer_projectile.geometry = function(projectile, sprite)
		local bound = sprite and sprite.bounds and sprite.bounds[projectile.frame or 1]
		if not bound then
			return false
		end
		local scale = projectile.scale or 1
		local cosA = math.abs(math.cos(projectile.rot or 0))
		local sinA = math.abs(math.sin(projectile.rot or 0))
		local colW = (cosA * bound.w + sinA * bound.h) * scale
		local colH = (sinA * bound.w + cosA * bound.h) * scale
		projectile.colH = colH
		projectile.colW = colW
		projectile.colY = projectile.y - colH / 2
		projectile.colX = projectile.x - colW / 2
		return true
	end

	cannoneer_projectile.hitsOpaque = function(projectile, sprite, target, targetSprite)
		if not sprite then
			return false
		end
		if not sprite.imageData then
			return false
		end
		if not target then
			return false
		end
		if not target.colX then
			return false
		end
		if not target.colY then
			return false
		end
		if not target.colW then
			return false
		end
		if 0 >= target.colW then
			return false
		end
		if not target.colH then
			return false
		end
		if 0 >= target.colH then
			return false
		end
		if not targetSprite then
			return false
		end
		if not targetSprite.imageData then
			return false
		end
		if not targetSprite.quads then
			return false
		end
		if not targetSprite.bounds then
			return false
		end
		local animName = (target.anim and target.anim.name) or "idle"
		local quadsList = targetSprite.quads[animName]
		local boundsList = targetSprite.bounds[animName]
		if not quadsList or not boundsList then
			animName = "idle"
			quadsList = targetSprite.quads[animName]
			boundsList = targetSprite.bounds[animName]
		end
		local frame = math.max(1, math.min((target.anim and target.anim.frame) or 1, (quadsList and #quadsList) or 1))
		local quad = quadsList and quadsList[frame]
		local bound = boundsList and boundsList[frame]
		local projQuad = sprite.quads and sprite.quads[projectile.frame or 1]
		local projBound = sprite.bounds and sprite.bounds[projectile.frame or 1]
		if not quad then
			return false
		end
		if not bound then
			return false
		end
		if 0 >= bound.w then
			return false
		end
		if 0 >= bound.h then
			return false
		end
		if not projQuad then
			return false
		end
		if not projBound then
			return false
		end
		if not cannoneer_projectile.geometry(projectile, sprite) then
			return false
		end
		local pvx, pvy = projQuad:getViewport()
		local tvx, tvy = quad:getViewport()
		local projCx = projBound.x + projBound.w / 2
		local projCy = projBound.y + projBound.h / 2
		local scaleX = target.colW / bound.w
		local scaleY = target.colH / bound.h
		local pScale = math.max(0.0001, projectile.scale or 1)
		local cosR = math.cos(projectile.rot or 0)
		local sinR = math.sin(projectile.rot or 0)
		local px, py = projectile.x, projectile.y
		local yStart = math.floor(math.max(projectile.colY, target.colY))
		local yEnd = math.ceil(math.min(projectile.colY + projectile.colH, target.colY + target.colH)) - 1
		for wy = yStart, yEnd do
			local xStart = math.floor(math.max(projectile.colX, target.colX))
			local xEnd = math.ceil(math.min(projectile.colX + projectile.colW, target.colX + target.colW)) - 1
			for wx = xStart, xEnd do
				local lx = wx + 0.5 - px
				local ly = wy + 0.5 - py
				local u = (cosR * lx + sinR * ly) / pScale
				local v = (-sinR * lx + cosR * ly) / pScale
				if projectile.flipX then
					u = -u
				end
				if projectile.flipY then
					v = -v
				end
				local ix = math.floor(projCx + u)
				local iy = math.floor(projCy + v)
				local tx = math.floor((wx + 0.5 - target.colX) / scaleX)
				local ty = math.floor((wy + 0.5 - target.colY) / scaleY)
				if not (projBound.x > ix) and not (ix >= projBound.x + projBound.w)
					and not (projBound.y > iy) and not (iy >= projBound.y + projBound.h)
					and not (0 > tx) and not (tx >= bound.w)
					and not (0 > ty) and not (ty >= bound.h) then
					local facing = target.facing or 1
					if facing < 0 then
						tx = bound.w - 1 - tx
					end
					local _, _, _, pa = sprite.imageData:getPixel(pvx + ix, pvy + iy)
					local _, _, _, ta = targetSprite.imageData:getPixel(tvx + bound.x + tx, tvy + bound.y + ty)
					if pa and pa > 0 and ta and ta > 0 then
						return true, wx + 0.5, wy + 0.5
					end
				end
			end
		end
		return false
	end

	cannoneer_projectile.move = function(projectile, dt)
		projectile._cannoneerPrevY = projectile.y
		projectile._cannoneerPrevX = projectile.x
		if projectile.state == "dying" then
			return
		end
		local stepX = (projectile.vx or 0) * dt
		local stepY = (projectile.vy or 0) * dt
		if projectile.state ~= "post_hit_travel" then
			projectile.y = projectile.y + stepY
			projectile.x = projectile.x + stepX
			return
		end
		local speed = math.sqrt(stepX * stepX + stepY * stepY)
		local remaining = projectile._cannoneerRemaining or 0
		if remaining > speed or 0 >= speed then
			projectile._cannoneerRemaining = remaining - speed
			projectile.y = projectile.y + stepY
			projectile.x = projectile.x + stepX
			return
		end
		stepX = stepX * remaining / speed
		stepY = stepY * remaining / speed
		projectile.y = projectile.y + stepY
		projectile.x = projectile.x + stepX
		local asset = projectile.asset
		local isArcanist = asset == "ArcanistProjectile"
		local isFlamecaller = asset == "FlamecallerProjectile"
		local isBoneMage = asset == "BoneMageProjectile"
		local isAbyssMage = asset == "AbyssMageProjectile"
		local isArchmage = asset == "ArchmageProjectile"
		local isWarlock = asset == "WarlockProjectile"
		local isForbiddenMage = asset == "ForbiddenMageProjectile"
		local isDiviner = asset == "DivinerProjectile"
		local isLich = asset == "LichProjectile"
		local isLichLord = asset == "LichLordProjectile"
		local isOracle = asset == "OracleProjectile"
		local goneAsset
		if isOracle then
			goneAsset = "OracleProjectileGone"
		elseif isDiviner then
			goneAsset = "DivinerProjectileGone"
		elseif isLich then
			goneAsset = "LichProjectileGone"
		elseif isLichLord then
			goneAsset = "LichLordProjectileGone"
		elseif isForbiddenMage then
			goneAsset = "ForbiddenMageProjectileGone"
		elseif isWarlock then
			goneAsset = "WarlockProjectileGone"
		elseif isArchmage then
			goneAsset = "ArchmageProjectileGone"
		elseif isArcanist then
			goneAsset = "ArcanistProjectile"
		elseif isAbyssMage then
			goneAsset = "AbyssMageProjectileGone"
		elseif isBoneMage then
			goneAsset = "BoneMageProjectileGone"
		elseif isFlamecaller then
			goneAsset = "FlamecallerProjectileGone"
		else
			goneAsset = "CannoneerProjectileGone"
		end
		projectile.state = "dying"
		projectile.asset = goneAsset
		local frame
		if isArcanist then
			frame = 3
		else
			frame = 1
		end
		local animFrames
		if isDiviner or isLich or isLichLord then
			animFrames = 4
		elseif isArchmage or isForbiddenMage or isOracle then
			animFrames = 3
		elseif isBoneMage or isAbyssMage or isWarlock then
			animFrames = 2
		elseif isFlamecaller then
			animFrames = 4
		else
			animFrames = 5
		end
		projectile.animFrames = animFrames
		projectile.animT = 0
		projectile.frame = frame
		projectile.vy = 0
		projectile.vx = 0
		projectile._cannoneerGoneStarted = true
	end

	cannoneer_projectile.animate = function(projectile, dt, sprite)
		if projectile._cannoneerGoneStarted then
			projectile._cannoneerGoneStarted = nil
			return
		end
		local frameDur = (sprite and sprite.speed) or 0.08
		local isArcanist = projectile.asset == "ArcanistProjectile"
		local firstFrame
		if isArcanist and projectile.state == "dying" then
			firstFrame = 3
		else
			firstFrame = 1
		end
		local frames
		if projectile.state == "dying" then
			if isArcanist then
				frames = 3
			elseif projectile.asset == "BoneMageProjectileGone" then
				frames = 2
			elseif projectile.asset == "FlamecallerProjectileGone" then
				frames = 4
			else
				frames = 5
			end
		else
			if not isArcanist then
				frames = 2
			elseif projectile.asset == "CrystalMageProjectile" or projectile.asset == "UndineProjectile" then
				frames = 2
			else
				frames = 4
			end
		end
		if projectile.asset == "AbyssMageProjectile" then
			frames = 3
		elseif projectile.asset == "AbyssMageProjectileGone" then
			frames = 2
		elseif projectile.asset == "ArchmageProjectileGone" or projectile.asset == "ForbiddenMageProjectileGone" or projectile.asset == "OracleProjectileGone" then
			frames = 3
		end
		if projectile.asset == "DarkMageProjectile" then
			frames = 2
		end
		if projectile.asset == "DivinerProjectileGone" or projectile.asset == "LichProjectileGone" or projectile.asset == "LichLordProjectileGone" then
			frames = 4
		end
		if projectile.asset == "WarlockProjectile" or projectile.asset == "WarlockProjectileGone" then
			frames = (sprite and sprite.frames) or projectile.animFrames or 2
		end
		projectile.animT = (projectile.animT or 0) + dt
		local step = math.floor((projectile.animT + 1e-09) / frameDur) + 1
		if projectile.state == "dying" then
			projectile.frame = firstFrame + math.min(step, frames) - 1
			if frames >= step then
				return
			end
			projectile.alive = false
			return
		end
		projectile.frame = (step - 1) % frames + 1
	end

	cannoneer_projectile.startPostHit = function(projectile)
		projectile.visualOnly = true
		projectile.state = "post_hit_travel"
		local asset = projectile.asset
		local base
		if asset == "BoneMageProjectile" or asset == "AbyssMageProjectile" or asset == "WarlockProjectile"
			or asset == "ForbiddenMageProjectile" or asset == "DivinerProjectile" or asset == "LichProjectile"
			or asset == "LichLordProjectile" or asset == "OracleProjectile" then
			base = 8
		elseif asset == "FlamecallerProjectile" and gunslinger_bullet.isSalamander(projectile.owner) then
			base = 6
		else
			base = 4
		end
		projectile._cannoneerRemaining = base * (projectile.boltFusionBase or projectile.scale or 1)
		projectile.life = math.max(projectile.life or 0, projectile._cannoneerRemaining / 250 + 0.6)
	end

	cannoneer_projectile.sweepHit = function(ctx, projectile, sprite, enemies, filter, hitTest)
		if not cannoneer_projectile.geometry(projectile, sprite) then
			return nil
		end
		local curX = projectile.x
		local curY = projectile.y
		local prevX = projectile._cannoneerPrevX or curX
		local prevY = projectile._cannoneerPrevY or curY
		local dx = curX - prevX
		local dy = curY - prevY
		local candidates = {}
		local halfW = projectile.colW / 2 + 1
		local halfH = projectile.colH / 2 + 1
		for _, enemy in ipairs(enemies or {}) do
			if filter(enemy, projectile.owner, ctx) then
				local skip = false
				if projectile.targetOnly and projectile.targetOnly ~= enemy then
					skip = true
				end
				if not skip and projectile.hitTargets and projectile.hitTargets[enemy] then
					skip = true
				end
				if not skip and not (enemy.colX and enemy.colY and enemy.colW and enemy.colH) then
					skip = true
				end
				if not skip then
					if math.min(prevX, curX) - halfW > enemy.colX + enemy.colW then
						skip = true
					elseif enemy.colX > math.max(prevX, curX) + halfW then
						skip = true
					elseif math.min(prevY, curY) - halfH > enemy.colY + enemy.colH then
						skip = true
					elseif enemy.colY > math.max(prevY, curY) + halfH then
						skip = true
					end
				end
				if not skip then
					candidates[#candidates + 1] = enemy
				end
			end
		end
		if #candidates == 0 then
			return nil
		end
		local steps = math.max(1, math.ceil(math.sqrt(dx * dx + dy * dy) / 0.5))
		for i = 0, steps do
			projectile.y = prevY + dy * i / steps
			projectile.x = prevX + dx * i / steps
			cannoneer_projectile.geometry(projectile, sprite)
			for _, candidate in ipairs(candidates) do
				if hitTest(projectile, sprite, candidate) then
					return candidate
				end
			end
		end
		projectile.y = curY
		projectile.x = curX
		cannoneer_projectile.geometry(projectile, sprite)
		return nil
	end
end

-- ===== spear_cyclone_area =====
do
	spear_cyclone_area = {}

	local function addShape(shapes, shape, style)
		shape.style = style
		shape.minX = math.huge
		shape.minY = math.huge
		shape.maxX = -math.huge
		shape.maxY = -math.huge
		for i = 1, #shape, 2 do
			shape.minX = math.min(shape.minX, shape[i])
			shape.maxX = math.max(shape.maxX, shape[i])
			shape.minY = math.min(shape.minY, shape[i + 1])
			shape.maxY = math.max(shape.maxY, shape[i + 1])
		end
		shapes[#shapes + 1] = shape
	end

	spear_cyclone_area.anchor = function(sprite, cx, cy, rot, scaleX, scaleY, originX, originY)
		if not sprite or not sprite.imageData or not sprite.animations or not sprite.animations.attack2 then
			return nil
		end
		local marker = sprite._spearCycloneMarker
		if marker == nil then
			local frameW = sprite.frameW or 32
			local frameH = sprite.frameH or 32
			local oy = sprite.animations.attack2.y or 128
			local sumX, sumY, count = 0, 0, 0
			for dy = 0, frameH - 1 do
				for dx = 0, frameW - 1 do
					local r, g, b, a = sprite.imageData:getPixel(frameW + dx, oy + dy)
					if not (0 >= a)
						and math.floor(r * 255 + 0.5) == 88
						and math.floor(g * 255 + 0.5) == 57
						and math.floor(b * 255 + 0.5) == 33 then
						sumX = sumX + dx + 0.5
						sumY = sumY + dy + 0.5
						count = count + 1
					end
				end
			end
			if 0 >= count then
				marker = false
			else
				marker = {x = sumX / count, y = sumY / count}
			end
			sprite._spearCycloneMarker = marker
		end
		if not marker then
			return nil
		end
		local mx = (marker.x - (originX or 0)) * (scaleX or 1)
		local my = (marker.y - (originY or 0)) * (scaleY or 1)
		local cosA = math.cos(rot or 0)
		local sinA = math.sin(rot or 0)
		return cx + mx * cosA - my * sinA, cy + mx * sinA + my * cosA
	end

	spear_cyclone_area.worldAnchor = function(ctx, unit)
		local sprite = ctx.getUnitAssetForAlly and ctx.getUnitAssetForAlly(ctx, unit)
		if not sprite then
			return nil
		end
		local size
		if unit.skill and unit.skill.cycloneCast and unit.skill.cycloneCast.size then
			size = unit.skill.cycloneCast.size
		else
			size = math.max(32, math.floor(((ctx.ui and ctx.ui.battle and ctx.ui.battle.allySize32) or 32) / 32) * 32)
		end
		local scale = size / (sprite.frameH or 32)
		local baseX = math.floor((unit.x or 0) - (sprite.frameW or 32) * scale * 0.5)
		local baseY = math.floor((unit.y or 0) - size * 0.5)
		baseY = baseY - (unit._jumpYOffset or 0)
		local shake = unit.hitShake
		if shake and shake.t and shake.dur then
			local progress = math.max(0, math.min(1, shake.t / shake.dur))
			local amp = math.floor((shake.amp or 2) * (1 - progress) + 0.5)
			local sign = (math.floor(shake.t * 60) % 2 ~= 0) and 1 or -1
			baseX = baseX + amp * sign
		end
		local facing = unit._attackFacing or unit.facing or 1
		local anchorScaleX
		if facing >= 0 then
			anchorScaleX = scale
		else
			anchorScaleX = -scale
		end
		local anchorOriginX
		if facing >= 0 then
			anchorOriginX = 0
		else
			anchorOriginX = sprite.frameW or 32
		end
		return spear_cyclone_area.anchor(sprite, baseX, baseY, 0, anchorScaleX, scale, anchorOriginX, 0)
	end

	spear_cyclone_area.shapes = function(cx, cy, radius, t)
		local shapes = {}
		for ring = 1, 2 do
			local ringRadius = radius * 1.05
			local factor
			if ring == 1 then
				factor = 1 + math.sin(t * 26) * 0.06
			else
				factor = 0.65
			end
			ringRadius = ringRadius * factor
			local innerRadius = ringRadius * 0.58
			local thickness
			if ring == 1 then
				thickness = 0.7
			else
				thickness = 0.5
			end
			for j = 0, 95 do
				local angA = j * math.pi / 48
				local angB = (j + 1) * math.pi / 48
				local function ringPoint(angle, side)
					local cosA = math.cos(angle)
					local sinA = math.sin(angle)
					local u = cosA / ringRadius
					local v = sinA / innerRadius
					local len = math.sqrt(u * u + v * v)
					local x = cx + ringRadius * cosA + side * thickness * u / len
					local y = cy + innerRadius * sinA + side * thickness * v / len
					return x, y
				end
				local x1, y1 = ringPoint(angA, 1)
				local x2, y2 = ringPoint(angB, 1)
				local x3, y3 = ringPoint(angB, -1)
				local x4, y4 = ringPoint(angA, -1)
				addShape(shapes, {x1, y1, x2, y2, x3, y3, x4, y4}, ring)
			end
		end
		for k = 0, 1 do
			local phase = t * 16 * math.pi + k * math.pi
			for j = 0, 17 do
				local function arcPoint(tt, side)
					local ang = phase - (1 - tt) * math.pi * 0.78
					local rad = radius * (tt * 0.2 + 0.8) + side * tt ^ 0.6 * 2.1
					local x = cx + math.cos(ang) * rad
					local y = cy + math.sin(ang) * rad * 0.58
					return x, y
				end
				local x1, y1 = arcPoint(j / 18, 1)
				local x2, y2 = arcPoint((j + 1) / 18, 1)
				local x3, y3 = arcPoint((j + 1) / 18, -1)
				local x4, y4 = arcPoint(j / 18, -1)
				addShape(shapes, {x1, y1, x2, y2, x3, y3, x4, y4}, 3)
			end
		end
		return shapes
	end

	spear_cyclone_area.overlaps = function(shape, x, y, w, h)
		if shape.maxX < x then
			return false
		end
		if x + w < shape.minX then
			return false
		end
		if shape.maxY < y then
			return false
		end
		if y + h < shape.minY then
			return false
		end
		for i = 1, #shape, 2 do
			local j = i + 2
			if not (#shape >= j) then
				j = 1
			end
			local ex = shape[i + 1] - shape[j + 1]
			local ey = shape[j] - shape[i]
			local pMin = math.huge
			local pMax = -math.huge
			for k = 1, #shape, 2 do
				local d = shape[k] * ex + shape[k + 1] * ey
				pMin = math.min(pMin, d)
				pMax = math.max(pMax, d)
			end
			local c = (x + w * 0.5) * ex + (y + h * 0.5) * ey
			local r = math.abs(ex) * w * 0.5 + math.abs(ey) * h * 0.5
			if c + r < pMin then
				return false
			end
			if not (pMax >= c - r) then
				return false
			end
		end
		return true
	end

	spear_cyclone_area.hitsTarget = function(shapes, target, targetSprite)
		if not targetSprite then
			return false
		end
		if not targetSprite.imageData then
			return false
		end
		if not targetSprite.bounds then
			return false
		end
		if not targetSprite.quads then
			return false
		end
		if not target.colX then
			return false
		end
		if not target.colY then
			return false
		end
		if not target.colW then
			return false
		end
		if not target.colH then
			return false
		end
		local animName = (target.anim and target.anim.name) or "idle"
		if not targetSprite.quads[animName] then
			animName = "idle"
		end
		local quadsList = targetSprite.quads[animName]
		if not quadsList then
			return false
		end
		local frame = math.max(1, math.min((target.anim and target.anim.frame) or 1, #quadsList))
		local bound = targetSprite.bounds[animName] and targetSprite.bounds[animName][frame]
		local quad = quadsList[frame]
		if not bound then
			return false
		end
		if not quad then
			return false
		end
		if 0 >= bound.w then
			return false
		end
		if not (0 < bound.h) then
			return false
		end
		local vx, vy = quad:getViewport()
		local scaleX = target.colW / bound.w
		local scaleY = target.colH / bound.h
		if scaleX <= 0 then
			return false
		end
		if not (scaleY > 0) then
			return false
		end
		local flip = (target.facing or -1) < 0
		for _, shape in ipairs(shapes) do
			if spear_cyclone_area.overlaps(shape, target.colX, target.colY, target.colW, target.colH) then
				local px0 = math.max(0, math.floor((shape.minX - target.colX) / scaleX))
				local px1 = math.min(bound.w - 1, math.floor((shape.maxX - target.colX) / scaleX))
				local py0 = math.max(0, math.floor((shape.minY - target.colY) / scaleY))
				local py1 = math.min(bound.h - 1, math.floor((shape.maxY - target.colY) / scaleY))
				for py = py0, py1 do
					for px = px0, px1 do
						local sx = px
						if flip then
							sx = bound.w - 1 - px
						end
						local _, _, _, a = targetSprite.imageData:getPixel(vx + bound.x + sx, vy + bound.y + py)
						if not (0 >= a) then
							if spear_cyclone_area.overlaps(shape, target.colX + px * scaleX, target.colY + py * scaleY, scaleX, scaleY) then
								return true
							end
						end
					end
				end
			end
		end
		return false
	end
end

-- ===== cleansing_wave =====
do
	cleansing_wave = {}
	cleansing_wave.MAX_SLOPE = 0.25

	local function targetOk(unit)
		return unit and unit.alive and not unit.dying and (unit.hp or 1) > 0
	end

	local function overlapHit(ctx, projectile, sprite, target, isAlly)
		if not target.colX then
			return false
		end
		if not target.colY then
			return false
		end
		if not target.colW then
			return false
		end
		if not target.colH then
			return false
		end
		if projectile.colX + projectile.colW < target.colX then
			return false
		end
		if target.colX + target.colW < projectile.colX then
			return false
		end
		if projectile.colY + projectile.colH < target.colY then
			return false
		end
		if not (target.colY + target.colH >= projectile.colY) then
			return false
		end
		local asset
		if isAlly then
			asset = ctx.getUnitAssetForAlly and ctx.getUnitAssetForAlly(ctx, target)
			if not asset then
				asset = false
			end
		else
			asset = ctx.getUnitAssetForEnemy and ctx.getUnitAssetForEnemy(ctx, target)
		end
		return cannoneer_projectile.hitsOpaque(projectile, sprite, target, asset)
	end

	local function anyAhead(ctx, projectile, filter)
		for _, enemy in ipairs(ctx.enemies or {}) do
			if targetOk(enemy) then
				if not projectile.hitTargets[enemy] then
					if filter(enemy, projectile.owner, ctx) then
						local ecx
						if enemy.colX then
							ecx = enemy.colX + enemy.colW * 0.5
						else
							ecx = enemy.x
						end
						local ecy
						if enemy.colY then
							ecy = enemy.colY + enemy.colH * 0.5
						else
							ecy = enemy.y
						end
						local relX = ecx - projectile.x
						local relY = ecy - projectile.y
						local along = relX * projectile.dirX + relY * projectile.dirY
						local perp = math.abs(relX * projectile.dirY - relY * projectile.dirX)
						local reach = math.max(enemy.colW or 16, enemy.colH or 16) * 0.5 + projectile.scale * 16
						if not (-reach > along) then
							if not (along > (projectile.maxTravel - projectile.traveled) + reach) then
								if not (perp > reach) then
									return true
								end
							end
						end
					end
				end
			end
		end
		return false
	end

	local function hitPass(ctx, projectile, sprite, targetFilter, damageFn)
		cleansing_wave.alignGround(projectile, sprite)
		cannoneer_projectile.geometry(projectile, sprite)
		local budget = projectile.castBudget or projectile
		if not projectile.finishRequested then
			if not (budget.hitCount >= require("src.game.combat").branching_bloom.limit(ctx, projectile.owner, budget.maxTargets or 2)) then
				for _, enemy in ipairs(ctx.enemies or {}) do
					if targetOk(enemy) then
						if not projectile.hitTargets[enemy] then
							if targetFilter(enemy, projectile.owner, ctx) then
								if overlapHit(ctx, projectile, sprite, enemy, false) then
									projectile.hitTargets[enemy] = true
									budget.hitCount = budget.hitCount + 1
									local knockback = nil
									if not (enemy.isBoss or enemy.isFinalBoss or enemy.finalBoss) then
										if require("src.game.combat").wave_push.take(ctx, projectile.owner, enemy) then
											knockback = {noImpactEffect = true, waveHop = true, dur = 0.28, height = 5}
											knockback.dist = require("src.game.awakening").param(projectile.owner, "M26", "knockback_distance", 24)
											knockback.dirX = projectile.dirX
											knockback.dirY = projectile.dirY
										end
									end
									local extraHandled = require("src.game.combat").branching_bloom.extra(ctx, projectile.owner, budget.hitCount, budget.maxTargets or 2, enemy, projectile.dmg, damageFn)
									if not extraHandled then
										local opts = {battleSkillDamage = true}
										opts.awakeningCast = projectile.awakeningCast
										opts.projectile = projectile
										opts.chainCast = projectile.chainCast or false
										damageFn(enemy, projectile.dmg, projectile.owner, knockback, opts)
									end
									if projectile.waveLook then
										require("src.ui.effects").cleansing_wave.onHit(ctx, projectile, enemy)
									end
									if not (require("src.game.combat").branching_bloom.limit(ctx, projectile.owner, budget.maxTargets or 2) > budget.hitCount) then
										projectile.finishRequested = true
										break
									end
								end
							end
						end
					end
				end
				if not (0 >= budget.hitCount) then
					if not anyAhead(ctx, projectile, targetFilter) then
						projectile.finishRequested = true
					end
				end
			end
		end
		local scaleBefore = projectile.scale
		if projectile.nativeScale then
			if projectile.nativeScale ~= scaleBefore then
				projectile.scale = projectile.nativeScale
				cleansing_wave.alignGround(projectile, sprite)
				cannoneer_projectile.geometry(projectile, sprite)
			end
		end
		if projectile.castBudget then
			cleansing_wave.support(ctx, projectile, sprite)
		else
			if not projectile.cleansed then
				local abilities = require("src.game.unit_abilities").cleansing_wave
				for _, ally in ipairs(ctx.allies or {}) do
					if targetOk(ally) then
						if abilities.debuffKey(ally) then
							if overlapHit(ctx, projectile, sprite, ally, true) then
								if abilities.cleanseOne(ally) then
									projectile.cleansed = true
									if projectile.waveLook then
										require("src.ui.effects").cleansing_wave.onCleanse(ctx, projectile, ally)
									end
									break
								end
							end
						end
					end
				end
			end
		end
		if projectile.scale ~= scaleBefore then
			projectile.scale = scaleBefore
			cleansing_wave.alignGround(projectile, sprite)
			cannoneer_projectile.geometry(projectile, sprite)
		end
	end

	cleansing_wave.launch = function(ctx, owner, sprite, size, target, baseATK, castBudget, spawnDelay)
		local releaseFrame = owner.skill.releaseFrame or 9
		local scale = size / (sprite and sprite.frameH or 32)
		local facing = owner._attackFacing or owner.facing or 1
		local isTriple = owner.skill.kind == "TripleTide"
		local startX = owner.x
		if isTriple then
			local style = require("src.ui.effects").cleansing_wave.tideStyleOf(owner)
			if style ~= "plain" then
				startX = startX + facing * 12 * scale
			end
		else
			startX = gunslinger_bullet.anchor(owner, sprite, size, releaseFrame, 24, 71, 190, owner.skill.activeAnim or "attack3")
		end
		local groundLockedY = owner.y + size * 0.5
		if ctx.entityGroundPoint then
			local _, gy = ctx.entityGroundPoint(ctx, owner, size)
			groundLockedY = gy
		end
		local dirX = facing
		local dirY = 0
		if target then
			local tx = target.x or (startX + facing)
			local ty = (target.y or owner.y) + size * 0.5
			if ctx.entityGroundPoint then
				tx, ty = ctx.entityGroundPoint(ctx, target, size)
			end
			local dist = math.sqrt((tx - startX) ^ 2 + (ty - groundLockedY) ^ 2)
			if not (0.001 >= dist) then
				dirX = (tx - startX) / dist
				dirY = (ty - groundLockedY) / dist
			end
			if not (cleansing_wave.MAX_SLOPE * math.abs(dirX) >= math.abs(dirY)) then
				if dirX >= 0 then
					if 0 >= dirX then
						dirX = facing
					else
						dirX = 1
					end
				else
					dirX = -1
				end
				if dirY >= 0 then
					dirY = 1 * cleansing_wave.MAX_SLOPE
				else
					dirY = -1 * cleansing_wave.MAX_SLOPE
				end
				local len = math.sqrt(dirX * dirX + dirY * dirY)
				dirX = dirX / len
				dirY = dirY / len
			end
		end
		local effects = require("src.ui.effects").cleansing_wave
		local asset, waveLook
		if isTriple then
			asset, waveLook = effects.tideAssetFor(ctx, owner, dirX, dirY)
		else
			asset, waveLook = effects.assetFor(ctx, owner, dirX, dirY)
		end
		local assetDef = (ctx.assets and ctx.assets.projectiles) and ctx.assets.projectiles[asset]
		local speed = (assetDef and assetDef.travelSpeed) or 90
		local projectile = {kind = "arrow", rot = 0, alive = true, holdSpawnPosition = true, cleansed = false, traveled = 0, frame = 1, opaqueBottomAnchor = true, cleansingWave = true, battleSkillDamage = true, state = "growing", animT = 0, side = "ally", basicAttack = false, hitCount = 0}
		projectile.asset = asset
		projectile.waveLook = (waveLook ~= "plain" and waveLook) or nil
		projectile.owner = owner
		projectile.awakeningCast = owner._awakening and owner._awakening.cast
		projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
		projectile.x = startX
		projectile.y = groundLockedY
		projectile.startX = startX
		projectile.startY = groundLockedY
		projectile.vx = dirX * speed
		projectile.vy = dirY * speed
		projectile.dirX = dirX
		projectile.dirY = dirY
		projectile.groundLockedY = groundLockedY
		projectile.depthY = owner.y
		projectile.spawnDelay = spawnDelay or 0
		projectile.flipX = dirX < 0
		projectile.scale = scale * require("src.game.awakening").skillScale(owner)
		projectile.nativeScale = scale
		projectile.animFrames = (assetDef and assetDef.frames) or 9
		local maxTravel = math.max(96, (owner.distance or 140) + 32)
		local travelMul
		if require("src.game.awakening").isV10(owner) then
			travelMul = 1
		else
			travelMul = require("src.game.awakening").skillScale(owner)
		end
		projectile.maxTravel = maxTravel * travelMul
		projectile.dmg = baseATK * (owner.skill.dmgMul or 1.1)
		projectile.hitTargets = (castBudget and castBudget.hitTargets) or {}
		projectile.castBudget = castBudget
		projectile.maxTargets = 2
		cleansing_wave.alignGround(projectile, assetDef)
		ctx.projectiles = ctx.projectiles or {}
		ctx.projectiles[#ctx.projectiles + 1] = projectile
		if projectile.waveLook then
			if not castBudget then
				effects.onRelease(ctx, owner, projectile)
			end
		end
		return projectile
	end

	cleansing_wave.launchTriple = function(ctx, owner, sprite, size, target, baseATK)
		local budget = {maxTargets = 3, allyCount = 0, hitCount = 0}
		budget.hitTargets = {}
		budget.allyTargets = {}
		budget.maxAllies = require("src.game.awakening").healCapacity(owner, 2)
		local waves = {}
		local offsets = {
			{delay = 0.035, y = -5.5, x = -2, anim = 1.04},
			{delay = 0, y = 0.5, x = 1, anim = 0.93},
			{delay = 0.085, y = 5, x = -4, anim = 1.14},
		}
		for i = 1, 3 do
			local off = offsets[i]
			local wave = cleansing_wave.launch(ctx, owner, sprite, size, target, baseATK, budget, off.delay)
			local jitter = (love.math.random() - 0.5) * 1.2
			local dy = (off.y + jitter) * wave.scale
			wave.x = wave.x + wave.dirX * (off.x + jitter) * wave.scale
			wave.startX = wave.x
			wave.waveAnimRate = off.anim
			wave.groundLockedY = wave.groundLockedY + dy
			wave.startY = wave.startY + dy
			wave.depthY = wave.depthY + dy
			cleansing_wave.alignGround(wave, (ctx.assets and ctx.assets.projectiles) and ctx.assets.projectiles[wave.asset])
			waves[i] = wave
		end
		if waves[2].waveLook then
			require("src.ui.effects").cleansing_wave.onRelease(ctx, owner, waves[2])
		end
		return waves
	end

	cleansing_wave.alignGround = function(projectile, assetDef)
		local bound = assetDef and assetDef.bounds and assetDef.bounds[projectile.frame or 1]
		local floorRow = bound and assetDef.floorRow and assetDef.floorRow[projectile.frame or 1]
		if floorRow then
			projectile.y = projectile.groundLockedY - (floorRow - (bound.y + bound.h * 0.5)) * (projectile.scale or 1)
			return
		end
		if bound then
			projectile.y = projectile.groundLockedY - bound.h * (projectile.scale or 1) * 0.5
		end
	end

	cleansing_wave.support = function(ctx, projectile, sprite)
		local budget = projectile.castBudget
		if not (budget.maxAllies > budget.allyCount) then
			return
		end
		local savedScale = projectile.scale
		if projectile.nativeScale then
			if projectile.nativeScale ~= savedScale then
				projectile.scale = projectile.nativeScale
				cleansing_wave.alignGround(projectile, sprite)
				cannoneer_projectile.geometry(projectile, sprite)
			end
		end
		local abilities = require("src.game.unit_abilities").cleansing_wave
		local state = {nativeMaxTargets = 2, injured = 0, multi = true}
		for _, ally in ipairs(ctx.allies or {}) do
			if targetOk(ally) then
				if not ally.isDecoyDummy then
					if not ally.isGuardianGolem then
						if not ((ally.hp or 0) >= (ally.maxhp or 1)) then
							if not require("src.game.unit_abilities").dimensional_duel.separated(ctx, projectile.owner, ally) then
								if overlapHit(ctx, projectile, sprite, ally, true) then
									state.injured = state.injured + 1
								end
							end
						end
					end
				end
			end
		end
		for _, ally in ipairs(ctx.allies or {}) do
			local maxhp = ally.maxhp or (ally.hp or 1)
			if targetOk(ally) then
				if not ally.isDecoyDummy then
					if not ally.isGuardianGolem then
						if not budget.allyTargets[ally] then
							if not require("src.game.unit_abilities").dimensional_duel.separated(ctx, projectile.owner, ally) then
								local needsHelp = false
								if (ally.hp or 0) < maxhp then
									needsHelp = true
								elseif abilities.debuffKey(ally) then
									needsHelp = true
								end
								if needsHelp then
									if overlapHit(ctx, projectile, sprite, ally, true) then
										budget.allyTargets[ally] = true
										budget.allyCount = budget.allyCount + 1
										local healed = require("src.game.awakening").nativeHeal(ctx, projectile.owner, ally, math.max(1, math.floor(maxhp * 0.06 + 0.5)), state)
										if not (0 >= healed) then
											require("src.ui.effects").healing_feedback.apply(ally, healed)
											require("src.ui.effects").healing_feedback.healerPlus(ctx, ally)
										end
										if projectile.waveLook then
											require("src.ui.effects").cleansing_wave.onCleanse(ctx, projectile, ally)
										end
										abilities.cleanseOne(ally)
										local extra = require("src.game.awakening").param(projectile.owner, "M25", "extra_cleanse_count")
										if not (0 >= extra) then
											abilities.cleanseOne(ally)
										end
										if not (budget.maxAllies > budget.allyCount) then
											break
										end
									end
								end
							end
						end
					end
				end
			end
		end
		if projectile.scale ~= savedScale then
			projectile.scale = savedScale
			cleansing_wave.alignGround(projectile, sprite)
			cannoneer_projectile.geometry(projectile, sprite)
		end
	end

	cleansing_wave.update = function(ctx, projectile, dt, targetFilter, damageFn)
		if not projectile.alive then
			return
		end
		if not (dt > 0) then
			return
		end
		if projectile.spawnDelay then
			if not (0 >= projectile.spawnDelay) then
				local consumed = math.min(dt, projectile.spawnDelay)
				projectile.spawnDelay = projectile.spawnDelay - consumed
				dt = dt - consumed
				if not (dt > 0) then
					return
				end
			end
		end
		projectile.fxT = (projectile.fxT or 0) + dt
		if projectile.holdSpawnPosition then
			projectile.holdSpawnPosition = nil
			return
		end
		local assetDef = (ctx.assets and ctx.assets.projectiles) and ctx.assets.projectiles[projectile.asset]
		if not assetDef then
			projectile.alive = false
			return
		end
		local frameDur = (assetDef.speed or 0.12) * (projectile.waveAnimRate or 1)
		local growFrames = assetDef.growFrames or 6
		local loopFirst = assetDef.loopFirst or 3
		local loopFrames = assetDef.loopFrames or 3
		local goneFirst = assetDef.goneFirst or 7
		local lastFrame = (assetDef.goneFirst or 7) + (assetDef.goneFrames or 3) - 1
		local speed = math.sqrt(projectile.vx * projectile.vx + projectile.vy * projectile.vy)
		local remaining = dt
		while remaining > 1e-09 and projectile.alive do
			local step = math.min(remaining, 0.01, math.max(1, speed) / 0.5)
			remaining = remaining - step
			if projectile.state == "gone" then
				projectile.animT = projectile.animT + step
				local frame = math.min(lastFrame, goneFirst + math.floor((projectile.animT + 1e-09) / frameDur))
				projectile.frame = frame
				if not (lastFrame >= goneFirst + math.floor((projectile.animT + 1e-09) / frameDur)) then
					projectile.alive = false
				end
			else
				hitPass(ctx, projectile, assetDef, targetFilter, damageFn)
				if projectile.castBudget and not projectile.castBudget.finishTravel then
					if projectile.finishRequested or projectile.castBudget.maxTargets <= projectile.castBudget.hitCount or not (projectile.maxTravel > projectile.traveled) then
						projectile.castBudget.finishTravel = math.max(projectile.traveled, growFrames * frameDur * speed) + projectile.scale * 36
					end
				end
				local stepDist = speed * step
				if projectile.castBudget and projectile.castBudget.finishTravel then
					stepDist = math.min(stepDist, math.max(0, projectile.castBudget.finishTravel - projectile.traveled))
				end
				if projectile.state == "post_hit_travel" then
					stepDist = math.min(stepDist, projectile.postRemaining)
				end
				projectile.x = projectile.x + projectile.dirX * stepDist
				projectile.groundLockedY = projectile.groundLockedY + projectile.dirY * stepDist
				projectile.depthY = (projectile.depthY or projectile.startY) + projectile.dirY * stepDist
				projectile.traveled = projectile.traveled + stepDist
				hitPass(ctx, projectile, assetDef, targetFilter, damageFn)
				if not (projectile.maxTravel > projectile.traveled) then
					projectile.finishRequested = true
				end
				if projectile.state == "post_hit_travel" then
					projectile.postRemaining = projectile.postRemaining - stepDist
					if assetDef.loopFirst then
						projectile.animT = projectile.animT + step
						projectile.frame = loopFirst + math.floor((projectile.animT + 1e-09) / frameDur) % loopFrames
					end
					if not (projectile.postRemaining > 1e-09) then
						projectile.animT = 0
						projectile.frame = goneFirst
						projectile.state = "gone"
					end
				else
					projectile.animT = projectile.animT + step
					if projectile.state == "growing" then
						projectile.frame = math.min(growFrames, math.floor((projectile.animT + 1e-09) / frameDur) + 1)
						if not (growFrames * frameDur > projectile.animT + 1e-09) then
							projectile.animT = 0
							projectile.frame = loopFirst
							projectile.state = "flight"
						end
					else
						projectile.frame = loopFirst + math.floor((projectile.animT + 1e-09) / frameDur) % loopFrames
					end
					if projectile.state == "flight" then
						if projectile.finishRequested then
							if projectile.castBudget then
								projectile.postRemaining = projectile.scale * 36
								projectile.state = "post_hit_travel"
							end
						end
					end
				end
			end
			if projectile.castBudget and projectile.castBudget.finishTravel and projectile.state ~= "gone" then
				if not (projectile.castBudget.finishTravel - 1e-09 > projectile.traveled) then
					projectile.animT = 0
					projectile.frame = goneFirst
					projectile.state = "gone"
				end
			end
			cleansing_wave.alignGround(projectile, assetDef)
		end
	end
end

-- ===== call_of_the_plains =====
do
	call_of_the_plains = {}

	call_of_the_plains.launch = function(ctx, owner, sprite, size, target, baseATK)
		local scale = size / (sprite and sprite.frameH or 32)
		local dirX = 1
		local targetX = (target and target.x) or owner.x
		local area = ctx.area
		if not area then
			area = {}
			area.x = math.min(owner.x, targetX) - 160
			area.w = math.abs(targetX - owner.x) + 320
		end
		local laneMinX = math.min(area.x - scale * 6, owner.x - scale * 32)
		local groundY = owner.y + size * 0.5
		if ctx.entityGroundPoint then
			local _, gy = ctx.entityGroundPoint(ctx, owner, size)
			groundY = gy
		end
		local horseDef = (ctx.assets and ctx.assets.projectiles) and ctx.assets.projectiles["PlainsHorse"]
		local speed = (horseDef and horseDef.travelSpeed) or 120
		local jitter = love.math.random() * 0.02 + 0.02
		local sign
		if love.math.random() >= 0.5 then
			sign = 1
		else
			sign = -1
		end
		jitter = jitter * sign
		local lane = require("src.game.combat").stage6_rift.entityLane(ctx, owner, size)
		local horseCount = owner.skill.horseCount or 2
		local bloom = 0 < require("src.game.combat").branching_bloom.ratio(ctx, owner)
		local budget = {hitCount = 0}
		budget.hitTargets = {}
		budget.maxTargets = owner.skill.maxTargets or 3
		budget.knockbackOnce = owner.skill.knockbackOncePerTarget == true
		local spawned = {}
		ctx.projectiles = ctx.projectiles or {}
		local total = horseCount + (bloom and 1 or 0)
		local function laneOffset(i)
			if horseCount >= i then
				local off
				if horseCount == 2 then
					if i == 1 then
						off = -5
					else
						off = 5
					end
				else
					off = (i - (i + 1) * 0.5) * 7
				end
				return off * scale
			end
			return -(i + 1) * 4 * scale
		end
		local clampLo = 0
		if ctx.getRosterClamp then
			local _, _, c3, c4 = ctx.getRosterClamp(ctx)
			local a = groundY - owner.y + c3
			local b = groundY - owner.y + c4
			if not (a >= b) then
				local lo1 = laneOffset(1)
				local hi1 = laneOffset(1)
				for i = 2, total do
					lo1 = math.min(lo1, laneOffset(i))
					hi1 = math.max(hi1, laneOffset(i))
				end
				local lo = groundY + lo1 - a
				local hi = groundY + hi1 - b
				if lo > hi then
					clampLo = (lo + hi) * 0.5
				else
					clampLo = math.min(hi, math.max(lo, 0))
				end
			end
		end
		for i = 1, total do
			local s
			if i % 2 == 1 then
				s = 1
			else
				s = -1
			end
			local speedMul
			if i > 2 then
				speedMul = 0.5
			else
				speedMul = 1
			end
			local horseSpeed = speed * (1 + jitter * s * speedMul)
			local yOff = laneOffset(i) + clampLo
			local frameBase = (i - 1) * 2
			if i == 4 then
				frameBase = frameBase + 1
			end
			frameBase = frameBase % 6
			if lane then
				local _, clampedY = lane.clampGroundPointToLane(ctx, lane, owner.x, groundY + yOff)
				yOff = clampedY - groundY
			end
			local horse = {side = "ally", alive = true, traveled = 0, opaqueBottomAnchor = true, holdSpawnPosition = true, kind = "arrow", battleSkillDamage = true, animFrames = 6, exactSpritePosition = true, plainsHorse = true, rot = 0, vy = 0, asset = "PlainsHorse", dirY = 0, basicAttack = false}
			horse.branchingBloomHorse = horseCount < i
			horse.alternateHorseCoat = i == 2
			horse.horseCoat = i
			horse.owner = owner
			horse.awakeningCast = owner._awakening and owner._awakening.cast
			horse.chainCast = require("src.game.combat").chain_casting.capture(owner)
			horse.x = laneMinX
			horse.y = groundY + yOff
			horse.groundLockedY = groundY + yOff
			horse.depthY = owner.y + yOff
			horse.stage6Lane = lane
			horse.dirX = dirX
			horse.vx = dirX * horseSpeed
			horse.flipX = dirX < 0
			horse.scale = scale
			horse.frame = frameBase + 1
			horse.animT = frameBase * ((horseDef and horseDef.speed) or 0.09)
			horse.spawnDelay = (i - 1) * 0.1
			horse.hoofbeatLeader = i == 1
			horse.maxTravel = area.x + area.w + scale * 32 - laneMinX
			horse.castBudget = budget
			horse.hitTargets = budget.hitTargets
			horse.contactTargets = {}
			horse.dmg = baseATK * (owner.skill.dmgMul or 1.2)
			cleansing_wave.alignGround(horse, horseDef)
			spawned[i] = horse
			ctx.projectiles[#ctx.projectiles + 1] = horse
		end
		return spawned
	end

	call_of_the_plains.contact = function(ctx, projectile, sprite, targetFilter, damageFn)
		local budget = projectile.castBudget
		if not cannoneer_projectile.geometry(projectile, sprite) then
			return
		end
		projectile.contactTargets = projectile.contactTargets or {}
		for _, enemy in ipairs(ctx.enemies or {}) do
			local skip = false
			if not enemy.alive then
				skip = true
			end
			if not skip and enemy.dying then
				skip = true
			end
			if not skip and 0 >= (enemy.hp or 0) then
				skip = true
			end
			if not skip and projectile.contactTargets[enemy] then
				skip = true
			end
			if not skip and not targetFilter(enemy, projectile.owner, ctx) then
				skip = true
			end
			if not skip then
				if budget.knockbackOnce and budget.hitTargets[enemy] then
					skip = true
				elseif projectile.branchingBloomHorse then
					if budget.hitTargets[enemy] or budget.hitCount ~= budget.maxTargets then
						skip = true
					end
				elseif not budget.hitTargets[enemy] and budget.hitCount >= budget.maxTargets then
					skip = true
				end
			end
			if not skip and projectile.stage6Lane then
				if require("src.game.combat").stage6_rift.entityLane(ctx, enemy) ~= projectile.stage6Lane then
					skip = true
				end
			end
			if not skip and not (enemy.colX and enemy.colY and enemy.colW and enemy.colH) then
				skip = true
			end
			if not skip then
				if enemy.colX > projectile.colX + projectile.colW then
					skip = true
				elseif projectile.colX > enemy.colX + enemy.colW then
					skip = true
				elseif enemy.colY > projectile.colY + projectile.colH then
					skip = true
				elseif projectile.colY > enemy.colY + enemy.colH then
					skip = true
				end
			end
			if not skip then
				local enemySprite = ctx.getUnitAssetForEnemy and ctx.getUnitAssetForEnemy(ctx, enemy)
				if not cannoneer_projectile.hitsOpaque(projectile, sprite, enemy, enemySprite) then
					skip = true
				end
			end
			if not skip then
				local knockback = nil
				local boss = enemy.isBoss or enemy.isFinalBoss or enemy.finalBoss
				if not boss then
					if budget.bloomTarget ~= enemy then
						if budget.hitTargets[enemy] or not (budget.hitCount >= budget.maxTargets) then
							local blocked = false
							if not budget.knockbackOnce and (enemy._plainsHorseKnockbackT or 0) > 0 then
								blocked = true
							end
							if not blocked then
								if require("src.game.combat").wave_push.take(ctx, projectile.owner, enemy) then
									knockback = {noImpactEffect = true, waveHop = true, dist = 24, dur = 0.28, dirY = 0, height = 5}
									knockback.dirX = projectile.dirX
									if not budget.knockbackOnce then
										enemy._plainsHorseKnockbackT = 0.3
									end
								end
							end
						end
					end
				end
				if knockback or not boss then
					projectile.contactTargets[enemy] = true
				end
				if budget.hitTargets[enemy] then
					if knockback then
						knockback.t = 0
						enemy._kb = knockback
					end
				else
					budget.hitTargets[enemy] = true
					budget.hitCount = budget.hitCount + 1
					local extraHandled = require("src.game.combat").branching_bloom.extra(ctx, projectile.owner, budget.hitCount, budget.maxTargets, enemy, projectile.dmg, damageFn)
					if extraHandled then
						budget.bloomTarget = enemy
						projectile.contactTargets[enemy] = true
					else
						local opts = {basicAttack = false, battleSkillDamage = true}
						opts.awakeningCast = projectile.awakeningCast
						opts.projectile = projectile
						opts.chainCast = projectile.chainCast or false
						damageFn(enemy, projectile.dmg, projectile.owner, knockback, opts)
						if require("src.game.awakening").canMoveTarget(enemy) then
							require("src.game.awakening").extra(ctx, projectile.owner, enemy, (projectile.owner.dmg or 0) * require("src.game.awakening").param(projectile.owner, "H17", "immune_target_additional_atk_pct") / 100)
						end
					end
				end
			end
		end
	end

	call_of_the_plains.update = function(ctx, projectile, dt, targetFilter, damageFn)
		if not projectile.alive then
			return
		end
		if not (dt > 0) then
			return
		end
		local consumed = math.min(dt, projectile.spawnDelay or 0)
		projectile.spawnDelay = (projectile.spawnDelay or 0) - consumed
		dt = dt - consumed
		if not (dt > 0) then
			return
		end
		if projectile.holdSpawnPosition then
			projectile.holdSpawnPosition = nil
			return
		end
		local assetDef = (ctx.assets and ctx.assets.projectiles) and ctx.assets.projectiles[projectile.asset]
		if not assetDef then
			projectile.alive = false
			return
		end
		local absVx = math.abs(projectile.vx)
		local cycles = math.floor(projectile.traveled / math.max(1, absVx * 0.18))
		local remaining = dt
		while remaining > 1e-09 and projectile.alive do
			local step = math.min(remaining, 0.01, math.max(1, absVx) / 0.5)
			remaining = remaining - step
			cleansing_wave.alignGround(projectile, assetDef)
			call_of_the_plains.contact(ctx, projectile, assetDef, targetFilter, damageFn)
			local move = math.min(absVx * step, projectile.maxTravel - projectile.traveled)
			projectile.x = projectile.x + projectile.dirX * move
			projectile.traveled = projectile.traveled + move
			projectile.animT = projectile.animT + step
			projectile.frame = math.floor((projectile.animT + 1e-09) / (assetDef.speed or 0.09)) % 6 + 1
			cleansing_wave.alignGround(projectile, assetDef)
			call_of_the_plains.contact(ctx, projectile, assetDef, targetFilter, damageFn)
			if not (projectile.maxTravel - 1e-09 > projectile.traveled) then
				projectile.alive = false
			end
		end
		if projectile.hoofbeatLeader then
			if projectile.alive then
				if ctx.area then
					if not (ctx.area.x > projectile.x) then
						if not (projectile.x > ctx.area.x + ctx.area.w) then
							local newCycles = math.floor(projectile.traveled / math.max(1, absVx * 0.18))
							if not (cycles >= newCycles) then
								local shakeAmp = 0
								if ctx.cameraShake then
									shakeAmp = (ctx.cameraShake.ampY or 0) * math.max(0, 1 - (ctx.cameraShake.t or 0) / math.max(0.001, ctx.cameraShake.dur or 0.1))
								end
								if not (shakeAmp >= 0.65) then
									ctx.cameraShake = {dur = 0.08, t = 0, ampY = 0.65}
								end
							end
						end
					end
				end
			end
		end
	end
end

-- ===== flame_descent =====
do
	flame_descent = {}

	local function targetOk(unit)
		return unit and unit.alive and not unit.dying and 0 < (unit.hp or 0)
	end

	flame_descent.launch = function(ctx, owner, spirit, target, baseATK)
		local sx, sy = require("src.ui.effects").fire_spirit_burst.anchor(ctx, spirit)
		local tx = target.colX and (target.colX + target.colW * 0.5) or target.x
		local ty = target.colY and (target.colY + target.colH * 0.5) or target.y
		local dx = tx - sx
		local dy = ty - sy
		local dist = math.sqrt(dx * dx + dy * dy)
		local dirX, dirY
		if 0.001 < dist then
			dirX = dx / dist
			dirY = dy / dist
		else
			dirX = owner.facing or 1
			dirY = 0
		end
		local size32 = (ctx.ui and ctx.ui.battle and ctx.ui.battle.allySize32) or 32
		local awakeningScale = require("src.game.awakening").skillScale(owner)
		local projectile = {kind = "projectile", age = 0, alive = true, side = "ally", traveled = 0, basicAttack = false, speed = 170, flameDescent = true, holdSpawnPosition = true, battleSkillDamage = true}
		projectile.owner = owner
		projectile.awakeningCast = owner._awakening and owner._awakening.cast
		projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
		projectile.spirit = spirit
		projectile.x = sx
		projectile.y = sy
		projectile.dirX = dirX
		projectile.dirY = dirY
		projectile.radius = size32 * 10 / 32 * awakeningScale
		projectile.awakeningScale = awakeningScale
		projectile.pixel = math.max(1, math.floor(size32 / 32 + 0.5))
		local maxTravel = math.max(160, dist + 55)
		local travelMul
		if require("src.game.awakening").isV10(owner) then
			travelMul = 1
		else
			travelMul = awakeningScale
		end
		projectile.maxTravel = maxTravel * travelMul
		projectile.dmg = baseATK * 1.1
		projectile.burnATK = spirit.dmg or 18
		projectile.hitTargets = {}
		local awakeningPoint = nil
		if target.awakeningPoint then
			awakeningPoint = {}
			awakeningPoint.x = tx
			awakeningPoint.y = ty
			awakeningPoint.distance = dist
		end
		projectile.awakeningPoint = awakeningPoint
		ctx.projectiles = ctx.projectiles or {}
		ctx.projectiles[#ctx.projectiles + 1] = projectile
		return projectile
	end

	flame_descent.overlaps = function(projectile, target)
		local cx = target.colX or (target.x - 8)
		local cy = target.colY or (target.y - 8)
		local w = target.colW or 16
		local h = target.colH or 16
		local nx = math.max(cx, math.min(cx + w, projectile.x))
		local ny = math.max(cy, math.min(cy + h, projectile.y))
		return (projectile.x - nx) ^ 2 + (projectile.y - ny) ^ 2 <= projectile.radius ^ 2
	end

	flame_descent.explode = function(ctx, projectile, targetFilter, damageFn, primary)
		if not projectile.alive then
			return
		end
		projectile.alive = false
		require("src.ui.effects").flame_descent.burst(ctx, projectile.x, projectile.y, projectile.pixel, projectile.awakeningScale)
		if not primary and not projectile.awakeningPoint then
			return
		end
		local hits = {}
		local collectRadius = (projectile.awakeningScale or 1) * 45
		for _, enemy in ipairs(ctx.enemies or {}) do
			if targetOk(enemy) then
				if targetFilter(enemy, projectile.owner, ctx) then
					local d2 = (enemy.x - projectile.x) ^ 2 + (enemy.y - projectile.y) ^ 2
					local inRange = true
					if enemy ~= primary then
						if d2 > collectRadius * collectRadius then
							inRange = false
						end
					end
					if inRange then
						local entry = {}
						entry.e = enemy
						if enemy == primary then
							entry.d = -1
						else
							entry.d = d2
						end
						hits[#hits + 1] = entry
					end
				end
			end
		end
		table.sort(hits, function(a, b)
			return a.d < b.d
		end)
		for i = 1, math.min(3, #hits) do
			local enemy = hits[i].e
			if not projectile.hitTargets[enemy] then
				projectile.hitTargets[enemy] = true
				local opts = {battleSkillDamage = true}
				opts.awakeningCast = projectile.awakeningCast
				opts.projectile = projectile
				opts.chainCast = projectile.chainCast or false
				damageFn(enemy, projectile.dmg, projectile.owner, nil, opts)
				require("src.game.unit_abilities").flame_call.applyBurn(enemy, projectile.spirit, projectile.burnATK)
			end
		end
	end

	flame_descent.update = function(ctx, projectile, dt, targetFilter, damageFn)
		if not projectile.alive then
			return
		end
		if not (dt > 0) then
			return
		end
		if projectile.holdSpawnPosition then
			projectile.holdSpawnPosition = nil
			return
		end
		local remaining = dt
		while remaining > 1e-09 and projectile.alive do
			local step = math.min(remaining, projectile.speed / 1)
			remaining = remaining - step
			projectile.age = projectile.age + step
			local move = math.min(projectile.speed * step, projectile.maxTravel - projectile.traveled)
			projectile.x = projectile.x + projectile.dirX * move
			projectile.y = projectile.y + projectile.dirY * move
			projectile.traveled = projectile.traveled + move
			for _, enemy in ipairs(ctx.enemies or {}) do
				if targetOk(enemy) then
					if targetFilter(enemy, projectile.owner, ctx) then
						if flame_descent.overlaps(projectile, enemy) then
							flame_descent.explode(ctx, projectile, targetFilter, damageFn, enemy)
							break
						end
					end
				end
			end
			if projectile.alive and projectile.awakeningPoint then
				if not (projectile.awakeningPoint.distance > projectile.traveled) then
					projectile.x = projectile.awakeningPoint.x
					projectile.y = projectile.awakeningPoint.y
					flame_descent.explode(ctx, projectile, targetFilter, damageFn)
				end
			end
			if projectile.alive then
				if not (projectile.maxTravel - 1e-09 > projectile.traveled) then
					flame_descent.explode(ctx, projectile, targetFilter, damageFn)
				end
			end
		end
	end
end

-- ===== ground_sprite_mask =====
do
	ground_sprite_mask = {}

	ground_sprite_mask.hitsTarget = function(projectile, sprite, frame, target, targetSprite)
		if not projectile then
			return false
		end
		if not sprite then
			return false
		end
		if not sprite.imageData then
			return false
		end
		if not target then
			return false
		end
		if not targetSprite then
			return false
		end
		if not targetSprite.imageData then
			return false
		end
		if not target.colX then
			return false
		end
		if not target.colY then
			return false
		end
		if not target.colW then
			return false
		end
		if not target.colH then
			return false
		end
		local projQuad = sprite.quads and sprite.quads[frame]
		if not projQuad then
			return false
		end
		local pvx, pvy, pvw, pvh = projQuad:getViewport()
		local projBound = sprite.bounds and sprite.bounds[frame]
		local originX = projectile.originX or pvw / 2
		local originY = projectile.originY or (projectile.opaqueBottomAnchor and projBound and (projBound.y + projBound.h)) or pvh
		local scale = projectile.scale or 2
		if not (scale > 0) then
			return false
		end
		local facingSign
		if projectile.flipX then
			facingSign = -1
		elseif (projectile.facing or 1) >= 0 then
			facingSign = 1
		else
			facingSign = -1
		end
		local centerX = math.floor((projectile.x or 0) + 0.5)
		local centerY = math.floor((projectile.y or 0) + 0.5)
		local animName = (target.anim and target.anim.name) or "idle"
		if not (targetSprite.quads and targetSprite.quads[animName]) then
			animName = "idle"
		end
		local frameCount = (targetSprite.animations and targetSprite.animations[animName] and targetSprite.animations[animName].frames) or 1
		local targetFrame = math.max(1, math.min((target.anim and target.anim.frame) or 1, frameCount))
		local targetQuad = targetSprite.quads and targetSprite.quads[animName] and targetSprite.quads[animName][targetFrame]
		local targetBound = targetSprite.bounds and targetSprite.bounds[animName] and targetSprite.bounds[animName][targetFrame]
		if not targetQuad then
			return false
		end
		if not targetBound then
			return false
		end
		if 0 >= targetBound.w then
			return false
		end
		if 0 >= targetBound.h then
			return false
		end
		if 0 >= target.colW then
			return false
		end
		if not (0 < target.colH) then
			return false
		end
		local tvx, tvy = targetQuad:getViewport()
		local scaleX = target.colW / targetBound.w
		local scaleY = target.colH / targetBound.h
		local baseX = target.colX + imp_explosion.getVisualOffsetX(target)
		local baseY = target.colY
		for py = 0, pvh - 1 do
			for px = 0, pvw - 1 do
				local _, _, _, a = sprite.imageData:getPixel(pvx + px, pvy + py)
				if not (0 >= a) then
					local lx = (facingSign > 0 and px - originX) or (originX - px - 1)
					local worldX = centerX + lx * scale
					local worldY = centerY + (py - originY) * scale
					local x0 = math.max(worldX, baseX)
					local x1 = math.min(worldX + scale, baseX + target.colW)
					local y0 = math.max(worldY, baseY)
					local y1 = math.min(worldY + scale, baseY + target.colH)
					if not (x0 >= x1) and not (y0 >= y1) then
						local tx0 = math.max(0, math.floor((x0 - baseX) / scaleX))
						local tx1 = math.min(targetBound.w - 1, math.ceil((x1 - baseX) / scaleX) - 1)
						local ty0 = math.max(0, math.floor((y0 - baseY) / scaleY))
						local ty1 = math.min(targetBound.h - 1, math.ceil((y1 - baseY) / scaleY) - 1)
						for ty = ty0, ty1 do
							for tx = tx0, tx1 do
								local sx
								if (target.facing or 1) >= 0 then
									sx = tx
								else
									sx = targetBound.w - 1 - tx
								end
								local _, _, _, ta = targetSprite.imageData:getPixel(tvx + targetBound.x + sx, tvy + targetBound.y + ty)
								if not (0 >= ta) then
									return true
								end
							end
						end
					end
				end
			end
		end
		return false
	end
end

-- ===== hunters_lens =====
do
	hunters_lens = {}

	local lensBlockedAssets = {AbyssArrow2 = true, ObserverLaser = true, DarkOrbCrash = true, ArcaneOrb = true, GrenadierBomb = true, GrenadierExplosion = true, AssaultBarrierAttack = true, StormBlade = true, BladeWaveFrankenstein = true, BladeWave = true, ShadowSorcererAttack2 = true, PierceProjectile = true}

	local function targetOk(unit)
		return unit and unit.alive and not unit.dying and 0 < (tonumber(unit.hp) or 0)
	end

	local function centerOf(unit)
		local cx = unit.colX and unit.colW and (unit.colX + unit.colW * 0.5) or unit.x or 0
		local cy = unit.colY and unit.colH and (unit.colY + unit.colH * 0.5) or unit.y or 0
		return cx, cy
	end

	hunters_lens.attach = function(ctx, projectile, target)
		if not ctx then
			return false
		end
		if not projectile then
			return false
		end
		if not projectile.alive then
			return false
		end
		if projectile.kind ~= "arrow" then
			return false
		end
		if projectile.side ~= "ally" then
			return false
		end
		if projectile.basicAttack ~= true then
			return false
		end
		if not targetOk(target) then
			return false
		end
		if projectile.battleSkillDamage then
			return false
		end
		if projectile.visualOnly then
			return false
		end
		if projectile.anchoredLaser then
			return false
		end
		if projectile.grenadierBomb then
			return false
		end
		if projectile.explosionRadius then
			return false
		end
		if projectile.splashRadius then
			return false
		end
		if projectile.beam then
			return false
		end
		if projectile.laser then
			return false
		end
		if 1 < (tonumber(projectile.maxTargets) or 1) then
			return false
		end
		if lensBlockedAssets[projectile.asset] then
			return false
		end
		for _, item in ipairs((ctx.ui and ctx.ui._itemPurchased) or {}) do
			if item.key == "HuntersLens" then
				local lens = {}
				lens.target = target
				lens.radius = item.retargetRadius or 90
				lens.bonus = require("src.game.item").levelValue(item, "retargetDamageBonus", item.retargetDamageBonus or {0.2, 0.35, 0.5})
				projectile._huntersLens = lens
				return true
			end
		end
		return false
	end

	hunters_lens.update = function(ctx, projectile, targetFilter, onRedirect)
		local lens = projectile and projectile._huntersLens
		if not lens then
			return false
		end
		if not projectile.alive then
			return false
		end
		if projectile.side ~= "ally" then
			return false
		end
		if (projectile.life or 0) <= 0 then
			return false
		end
		if projectile.spineReflected then
			return false
		end
		if projectile.crescentRaiderDeflected then
			return false
		end
		if projectile.visualOnly then
			return false
		end
		if projectile.state == "dying" then
			return false
		end
		if projectile.state == "post_hit_travel" then
			return false
		end
		if projectile.didDamage then
			return false
		end
		if projectile.basicAttackCounted then
			return false
		end
		if next(projectile.hitTargets or {}) ~= nil then
			return false
		end
		if not lens.searched then
			if targetOk(lens.target) then
				return false
			end
			lens.searched = true
			local best = nil
			local bestD2 = (lens.radius or 90) ^ 2
			for _, enemy in ipairs(ctx.enemies or {}) do
				if enemy ~= lens.target then
					if targetOk(enemy) then
						if enemy.side ~= "ally" then
							if not enemy._tricksterCharm then
								if not enemy.isUndyingSoul then
									if not enemy._venomMawSwallowed then
										local pass = true
										if targetFilter then
											if not targetFilter(enemy, projectile.owner, ctx) then
												pass = false
											end
										end
										if pass then
											local ecx, ecy = centerOf(enemy)
											local d2 = (ecx - (projectile.x or 0)) ^ 2 + (ecy - (projectile.y or 0)) ^ 2
											if not (d2 > bestD2) then
												if not best or d2 < bestD2 then
													best = enemy
													bestD2 = d2
												end
											end
										end
									end
								end
							end
						end
					end
				end
			end
			if not best then
				return false
			end
			lens.redirected = true
			lens.target = best
			if onRedirect then
				onRedirect(ctx, "HuntersLens", false)
			end
		end
		if not lens.redirected then
			return false
		end
		if not targetOk(lens.target) then
			return false
		end
		if targetFilter then
			if not targetFilter(lens.target, projectile.owner, ctx) then
				return false
			end
		end
		local tx, ty = centerOf(lens.target)
		local dx = tx - (projectile.x or 0)
		local dy = ty - (projectile.y or 0)
		local dist = math.sqrt(dx * dx + dy * dy)
		local speed = math.sqrt((projectile.vx or 0) ^ 2 + (projectile.vy or 0) ^ 2)
		if not (0.0001 >= dist) and not (0 >= speed) then
			projectile.dirY = dy / dist
			projectile.dirX = dx / dist
			projectile.vy = projectile.dirY * speed
			projectile.vx = projectile.dirX * speed
			projectile.rot = math.atan2(projectile.dirY, projectile.dirX)
		end
		return true
	end

	hunters_lens.damage = function(unit, target, dmg)
		local lens = unit and unit._huntersLens
		if not lens then
			return dmg
		end
		if not lens.redirected then
			return dmg
		end
		if lens.target ~= target then
			return dmg
		end
		if unit.side ~= "ally" then
			return dmg
		end
		if unit.spineReflected then
			return dmg
		end
		if unit.crescentRaiderDeflected then
			return dmg
		end
		return dmg * ((lens.bonus or 0) + 1)
	end
end

-- ===== eye_of_confusion =====
do
	eye_of_confusion = {}

	local function eligible(p)
		return p and p.alive and p.side == "enemy" and p.basicAttack == true
			and p.owner and p.owner.side == "enemy" and p.owner._tricksterCharm
			and not p.battleSkillDamage and not p.skillDamage and not p.skillBig
			and not p.visualOnly and not p.spineReflected and not p.crescentRaiderDeflected
			and not p._spearCycloneDeflect and p.state ~= "dying" and p.state ~= "post_hit_travel"
	end

	local function eyeRatio(ctx)
		if not ctx then
			return
		end
		if ctx.mode ~= "battle" then
			return
		end
		for _, item in ipairs((ctx.ui and ctx.ui._itemPurchased) or {}) do
			if item.key == "EyeOfConfusion" then
				return require("src.game.item").levelValue(item, "damageRatio", require("src.game.item").getById("58").damageRatio)
			end
		end
	end

	local function allyOk(ctx, projectile, unit, filter)
		if not unit then
			return unit
		end
		if unit == projectile.owner then
			return false
		end
		if unit.side ~= "enemy" then
			return false
		end
		if not unit.alive then
			return unit.alive
		end
		if unit.dying then
			return false
		end
		if 0 >= (unit.hp or 0) then
			return false
		end
		if unit._tricksterCharm then
			return false
		end
		if unit._shadowConsumed then
			return false
		end
		if unit.isCrystalGuardWall then
			return false
		end
		if unit.isUndyingSoul then
			return false
		end
		if filter then
			return filter(unit, projectile.owner, ctx)
		end
		return true
	end

	local function strike(ctx, projectile, target, damageFn)
		local state = projectile._eyeConfusion
		projectile._eyeConfusionHit = true
		local fake = {itemKey = "EyeOfConfusion", side = "ally", isItemEffect = true}
		fake._itemOwner = projectile.owner
		fake.x = projectile.owner.x
		fake.y = projectile.owner.y
		fake.stage6Lane = projectile.owner.stage6Lane
		local opts = {itemDamage = true, battleSkillDamage = false, basicAttack = false, fromItem = true}
		damageFn(target, state.atk * state.ratio, fake, nil, opts)
		if _G.__slotTriggerItemPanelEffect then
			__slotTriggerItemPanelEffect(ctx, "EyeOfConfusion", false)
		end
	end

	local function nearest(ctx, projectile, posFn, targetFilter, posArg)
		local startX = projectile.startX or projectile.x
		local startY = projectile.startY or projectile.y
		local best = nil
		local bestD2 = nil
		if posArg then
			local fx, fy = posFn(projectile, posArg)
			if fx then
				bestD2 = (fx - startX) ^ 2 + (fy - startY) ^ 2
			end
		end
		for _, enemy in ipairs(ctx.enemies or {}) do
			if allyOk(ctx, projectile, enemy, targetFilter) then
				local ex, ey = posFn(projectile, enemy)
				if ex then
					local d2 = (ex - startX) ^ 2 + (ey - startY) ^ 2
					if not bestD2 or d2 < bestD2 then
						best = enemy
						bestD2 = d2
					end
				end
			end
		end
		return best
	end

	eye_of_confusion.beginStep = function(ctx, projectile)
		if not eligible(projectile) then
			return
		end
		if projectile._eyeConfusionHit then
			return
		end
		local ratio = eyeRatio(ctx)
		if not ratio then
			return
		end
		local state = projectile._eyeConfusion
		if not state then
			state = {}
			state.atk = math.max(0, tonumber(projectile.owner.dmg) or 0)
			state.ratio = ratio
		end
		projectile._eyeConfusion = state
		state.y = projectile.y
		state.x = projectile.x
	end

	eye_of_confusion.onStep = function(ctx, projectile, hitArg, stepDist, hitTest, posFn, damageFn, targetFilter, posArg)
		if stepDist <= 0 then
			return
		end
		if not eligible(projectile) then
			return
		end
		if projectile._eyeConfusionHit then
			return
		end
		if not projectile._eyeConfusion then
			return
		end
		if (projectile.life or 0) <= 0 then
			return
		end
		if not eyeRatio(ctx) then
			return
		end
		local hit = nil
		if projectile.asset == "ObserverLaser" then
			hit = nearest(ctx, projectile, posFn, targetFilter, posArg)
		else
			local state = projectile._eyeConfusion
			local fromX = projectile.x
			local fromY = projectile.y
			local colX0 = projectile.colX
			local colY0 = projectile.colY
			local dx = fromX - state.x
			local dy = fromY - state.y
			local steps = math.max(1, math.ceil(math.sqrt(dx * dx + dy * dy)))
			for k = 0, steps do
				local frac = k / steps
				projectile.y = state.y + dy * frac
				projectile.x = state.x + dx * frac
				projectile.colX = (colX0 or fromX) + (projectile.x - fromX)
				projectile.colY = (colY0 or fromY) + (projectile.y - fromY)
				local dist2 = (projectile.x - (projectile.startX or state.x)) ^ 2 + (projectile.y - (projectile.startY or state.y)) ^ 2
				local minHit = (projectile.minHitTravel or 0) ^ 2
				if not (minHit > dist2) then
					local stop = false
					if posArg then
						if hitTest(projectile, hitArg, posArg) then
							stop = true
						end
					end
					if stop then
						break
					end
					for _, enemy in ipairs(ctx.enemies or {}) do
						if allyOk(ctx, projectile, enemy, targetFilter) then
							local inBox = true
							if not enemy.colX then
								inBox = false
							end
							if inBox and not enemy.colY then
								inBox = false
							end
							if inBox and enemy.colX > projectile.colX + (projectile.colW or 0) then
								inBox = false
							end
							if inBox and projectile.colX > enemy.colX + (enemy.colW or 0) then
								inBox = false
							end
							if inBox and enemy.colY > projectile.colY + (projectile.colH or 0) then
								inBox = false
							end
							if inBox and projectile.colY > enemy.colY + (enemy.colH or 0) then
								inBox = false
							end
							if inBox then
								if hitTest(projectile, hitArg, enemy) then
									hit = enemy
									break
								end
							end
						end
					end
				end
				if hit then
					break
				end
			end
			projectile.colY = colY0
			projectile.colX = colX0
			projectile.y = fromY
			projectile.x = fromX
		end
		if hit then
			strike(ctx, projectile, hit, damageFn)
		end
	end

	eye_of_confusion.direct = function(ctx, owner, target, targetFilter, damageFn, posFn)
		local fake = {basicAttack = true, scale = 1, alive = true, side = "enemy", life = 1}
		fake.owner = owner
		fake.awakeningCast = owner._awakening and owner._awakening.cast
		fake.chainCast = require("src.game.combat").chain_casting.capture(owner)
		fake.x = owner.x
		fake.y = owner.y
		eye_of_confusion.beginStep(ctx, fake)
		if not fake._eyeConfusion then
			return
		end
		fake.startY = owner.y
		fake.startX = owner.x
		fake.x = target.colX and (target.colX + (target.colW or 0) * 0.5) or target.x
		fake.y = target.colY and (target.colY + (target.colH or 0) * 0.5) or target.y
		local hit = nearest(ctx, fake, posFn, targetFilter, target)
		if hit then
			strike(ctx, fake, hit, damageFn)
		end
	end
end

-- ===== spellblade_vortex =====
do
spellblade_vortex = { speed = 220 }
local local_25 = spellblade_vortex --[[ captured ]]
local local_3 = space_hunter_projectile --[[ captured ]]
local fn_P206 -- forward: M.spellblade_vortex.targetCover<uv1>
fn_P206 = function(ctx, unit, animName, frame)
	-- coverOf: resolve the unit sprite, its current animation quad, and the
	-- opaque-bounds anchor of that quad (cached per viewport on the sprite)
	local sprite
	if ctx.getUnitAssetForEnemy then
		sprite = ctx.getUnitAssetForEnemy(ctx, unit)
	end
	if not sprite then
		sprite = ctx.assets and ctx.assets.units and ctx.assets.units[unit.skin or unit.kind]
	end
	if not sprite then
		return nil
	end
	if not sprite.imageData then
		return nil
	end
	animName = animName or (unit.anim and unit.anim.name) or "idle"
	local anim = sprite.animations and sprite.animations[animName]
	if not anim then
		if sprite.animations and sprite.animations.walk then
			animName = "walk"
		else
			animName = "idle"
		end
	end
	local quads = sprite.quads and sprite.quads[animName]
	local quad
	if quads then
		local frameIdx = math.max(1, math.min(frame or (unit.anim and unit.anim.frame) or 1, #quads))
		quad = quads[frameIdx]
	end
	if not quad then
		return nil
	end
	local vx, vy, vw, vh = quad:getViewport()
	local key = vx .. ":" .. vy .. ":" .. vw .. ":" .. vh
	if not sprite._spellbladeAnchors then
		sprite._spellbladeAnchors = {}
	end
	local anchor = sprite._spellbladeAnchors[key]
	if not anchor then
		local firstRow, lastRow, minX, maxX
		for dy = 0, vh - 1 do
			local rowMin, rowMax
			for dx = 0, vw - 1 do
				local _, _, _, a = sprite.imageData:getPixel(vx + dx, vy + dy)
				if a > 0 then
					if not rowMin then
						rowMin = dx
					end
					rowMax = dx
				end
			end
			if rowMin then
				if not firstRow then
					firstRow = dy
				end
				lastRow = dy
				maxX = rowMax
				minX = rowMin
			end
		end
		if firstRow then
			anchor = { x = (minX + maxX + 1) * 0.5, y = (firstRow + lastRow + 1) * 0.5, half = (lastRow - firstRow + 1) * 0.5 }
			sprite._spellbladeAnchors[key] = anchor
		end
	end
	return sprite, quad, anchor
end
spellblade_vortex.drawSize = function(ctx)
	local battle = (ctx.ui or {}).battle or {}
	local allySize = battle.allySize32 or 0
	if allySize > 0 then
		return math.max(32, math.floor(allySize / 32) * 32)
	end
	local area = ctx.area or {}
	return math.max(1, math.ceil(math.floor(math.min(area.w or 320, area.h or 320) * 0.12 * (battle.unitScale or 1)) / 32)) * 32
end
spellblade_vortex.spritePoint = function(ctx, unit, sprite, u, v, allyFlag, noFx)
	-- map a normalized sprite-space point (u, v) to world coordinates
	local drawSize = spellblade_vortex.drawSize(ctx)
	local frameW = sprite.frameW or 32
	local frameH = sprite.frameH or 32
	local scale
	if allyFlag then
		scale = math.max(1, math.floor(drawSize / 32 + 0.5))
	else
		scale = require("src.ui.widgets").sprite_anchor.uniformScale(sprite, drawSize)
	end
	local airLift = 0
	if not noFx and _G.__slotBattleSpriteAirLift then
		airLift = _G.__slotBattleSpriteAirLift(unit, drawSize) or 0
	end
	local facing = tonumber(unit._spaceKnightWindupFacing) or tonumber(unit._twinStarBarrierFacing) or tonumber(unit._starJudgeScaleFacing) or unit.facing or (allyFlag and -1 or 1)
	local sx, sy = scale, scale
	local baseX, baseY
	if allyFlag then
		local rawX
		if not noFx and unit.promoteVis and unit.promoteVis.prevX then
			rawX = unit.promoteVis.prevX
		else
			rawX = unit.x or 0
		end
		baseX = math.floor(rawX - frameW * scale * 0.5)
		if not noFx and unit.promoteVis and unit.promoteVis.prevY then
			baseY = math.floor(unit.promoteVis.prevY - drawSize * 0.5)
		else
			baseY = math.floor((unit.y or 0) - airLift - drawSize * 0.5)
		end
		if sprite.pixelScaleBase then
			baseY = baseY + drawSize - frameH * scale
		end
		local shiftX, shiftY = require("src.ui.widgets").sprite_anchor.allyShift(unit, sprite, drawSize, ctx.ui and ctx.ui.battle, rawX)
		baseX = baseX + shiftX
		baseY = baseY + shiftY
		if not noFx then
			local shake = unit.hitShake
			if shake and shake.t and shake.dur then
				local progress = math.max(0, math.min(1, shake.t / math.max(0.001, shake.dur)))
				local amp = math.floor((shake.amp or 2) * (1 - progress) + 0.5)
				local sign = (math.floor(shake.t * 60) % 2 ~= 0) and 1 or -1
				baseX = baseX + amp * sign
			end
			baseX, baseY, sx, sy = require("src.game.awakening").basicVisual(unit, baseX, baseY, sx, sy)
		end
		if facing < 0 then
			baseX = baseX + frameW * sx
			u = -u
		end
	else
		baseX = math.floor((unit.x or 0) + 0.5)
		baseY = math.floor((unit.y or 0) - airLift + 0.5)
		if not noFx then
			if _G.__slotApplyEnemyHitShake then
				baseX, baseY = _G.__slotApplyEnemyHitShake(unit, baseX, baseY)
			else
				baseX = baseX + (tonumber(unit._enemyTurnX) or 0)
			end
		end
		for _, entry in ipairs({ { "braceSquash", 0.25, 0.18, 1 }, { "curseSquash", 0.16, 0.22, 0.72 } }) do
			local squash = unit[entry[1]]
			if squash and squash.t and squash.dur then
				local progress = math.max(0, math.min(1, squash.t / math.max(0.001, squash.dur or entry[3])))
				local s = (squash.amt or entry[2]) * math.sin(progress * math.pi)
				sx = sx * (1 + s)
				sy = sy * (1 - s * entry[4])
			end
		end
		u = u - frameW * 0.5
		v = v - frameH * 0.5
	end
	if allyFlag and facing < 0 then
		u = -u
	end
	local px = baseX + u * sx
	local py = baseY + v * sy
	local jumpOff = 0
	if not noFx then
		jumpOff = unit._jumpYOffset or 0
	end
	py = py - jumpOff
	local visualScale = 1
	if _G.Render2 and _G.Render2.getUnitVisualScale then
		visualScale = _G.Render2.getUnitVisualScale(unit, drawSize) or 1
	end
	local totalScale = (unit.enlargeScale or 1) * visualScale
	if math.abs(totalScale - 1) > 0.001 then
		local dominion = tonumber(unit.demonLordDominionScale) or 1
		local refSize = drawSize
		if dominion > 1.0001 then
			refSize = frameH * scale
		end
		local anchorX = math.floor(unit.x or 0)
		local anchorY = math.floor((unit.y or 0) + refSize * 0.5)
		if math.abs(visualScale - 1) > 0.001 then
			anchorX = math.floor((unit.x or 0) + 0.5)
			anchorY = math.floor((unit.y or 0) + 0.5) + math.floor(refSize * 0.5 + 0.5)
		end
		px = anchorX + (px - anchorX) * totalScale
		py = anchorY + (py - anchorY) * totalScale
	end
	return px, py
end
spellblade_vortex.targetPoint = function(ctx, unit, animName, frame)
	local sprite, _, anchor = fn_P206(ctx, unit, animName, frame)
	if anchor then
		return spellblade_vortex.spritePoint(ctx, unit, sprite, anchor.x, anchor.y, true)
	end
	return unit.x or 0, unit.y or 0
end
spellblade_vortex.targetCover = function(ctx, unit, cover, animName, frame)
	local sprite, quad, anchor = fn_P206(ctx, unit)
	if not anchor then
		return nil
	end
	if animName then
		local _, _, anchor2 = fn_P206(ctx, unit, animName, frame)
		anchor = anchor2 or anchor
	end
	cover = cover or {}
	local ox, oy = spellblade_vortex.spritePoint(ctx, unit, sprite, 0, 0, true)
	local ux, uy = spellblade_vortex.spritePoint(ctx, unit, sprite, 1, 1, true)
	cover.uy = uy - oy
	cover.ux = ux - ox
	cover.oy = oy
	cover.ox = ox
	cover.data = sprite.imageData
	local qx, qy, qw, qh = quad:getViewport()
	cover.qh = qh
	cover.qw = qw
	cover.qy = qy
	cover.qx = qx
	cover.half = anchor.half * math.abs(uy - oy)
	return cover
end
spellblade_vortex.launch = function(ctx, owner, target, atk, metric, sprite)
	local skill = owner.skill or {}
	if not sprite then
		sprite = ctx.getUnitAssetForAlly and ctx.getUnitAssetForAlly(ctx, owner)
	end
	local mx, my = local_3.findAttackMarker(sprite, { frame = 3, g = 171, cacheKey = "_spellbladeLaunchMarker", b = 195, animation = "attack2", r = 139, exactPixel = true })
	if not mx then
		return nil
	end
	local ox, oy = spellblade_vortex.spritePoint(ctx, owner, sprite, mx, my, false)
	local tx, ty = spellblade_vortex.targetPoint(ctx, target)
	local dist = math.sqrt((tx - ox) ^ 2 + (ty - oy) ^ 2)
	local flight = dist / spellblade_vortex.speed
	local projectile = { state = "flight", t = 0, lastUpdateT = 0, holdSpawnPosition = true, kind = "spellblade_vortex" }
	projectile.x = ox
	projectile.y = oy
	projectile.sx = ox
	projectile.sy = oy
	projectile.pixel = math.max(1, math.floor(spellblade_vortex.drawSize(ctx) / 32 + 0.5))
	projectile.speed = spellblade_vortex.speed
	projectile.dirX = tx - ox
	projectile.dirY = ty - oy
	projectile.flight = flight
	projectile.spinDuration = skill.dur or 0.8
	projectile.dur = flight + (skill.dur or 0.8)
	projectile.owner = owner
	projectile.target = target
	projectile.atk = atk
	projectile.dmgMul = skill.dmgMul or 1.4
	projectile.splashDmgMul = skill.splashDmgMul or 0.8
	projectile.pullDistance = skill.pullDistance or 50
	projectile.metric = metric
	projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
	projectile.awakeningCast = owner._awakening and owner._awakening.cast
	ctx.vfx = ctx.vfx or {}
	ctx.vfx[#ctx.vfx + 1] = projectile
	return projectile
end
spellblade_vortex.update = function(ctx, projectile, enemies, damageFn)
	if projectile.finished then
		return
	end
	local abilities = require("src.game.unit_abilities").spellblade_vortex
	if projectile.holdSpawnPosition then
		projectile.holdSpawnPosition = nil
		projectile.t = 0
		projectile.lastUpdateT = 0
		return
	end
	local dt = math.max(0, (projectile.t or 0) - (projectile.lastUpdateT or 0))
	projectile.lastUpdateT = projectile.t or 0
	if not projectile.applied then
		if not abilities.targetable(ctx, projectile.owner, projectile.target, enemies) then
			projectile.finished = true
			return
		end
		local tx, ty = spellblade_vortex.targetPoint(ctx, projectile.target)
		local dx = tx - projectile.x
		local dy = ty - projectile.y
		local dist = math.sqrt(dx * dx + dy * dy)
		local step = projectile.speed * dt
		projectile.dirY = dy
		projectile.dirX = dx
		if dist <= step + 1e-07 then
			projectile.y = ty
			projectile.x = tx
			projectile.flight = (projectile.t or 0) - dt + dist / projectile.speed
			projectile.dur = projectile.flight + projectile.spinDuration
			projectile.state = "vortex"
			abilities.impact(ctx, projectile, enemies, damageFn)
		else
			projectile.y = projectile.y + (dy / dist) * step
			projectile.x = projectile.x + (dx / dist) * step
			projectile.dur = (projectile.t or 0) + dist / projectile.speed + projectile.spinDuration
		end
	end
	if projectile.applied and not projectile.finished then
		local tx, ty = spellblade_vortex.targetPoint(ctx, projectile.target)
		projectile.y = ty
		projectile.x = tx
		projectile.cover = spellblade_vortex.targetCover(ctx, projectile.target, projectile.cover)
		local progress = math.max(0, math.min(1, ((projectile.t or 0) - projectile.flight) / projectile.spinDuration))
		abilities.advancePull(ctx, projectile, progress, enemies)
		if progress >= 1 then
			projectile.finished = true
		end
	end
end
end

-- ===== arcane_collapse =====
do
arcane_collapse = { speed = 200, burst = 0.65 }
local local_24 = spellblade_vortex --[[ captured ]]
local local_3 = space_hunter_projectile --[[ captured ]]
local local_26 = arcane_collapse --[[ captured ]]
arcane_collapse.targetPoint = function(ctx, target)
	return local_24.targetPoint(ctx, target, "idle", 1)
end
arcane_collapse.launch = function(ctx, owner, target, atk, metric, sprite)
	local skill = owner.skill or {}
	if not sprite then
		sprite = ctx.getUnitAssetForAlly and ctx.getUnitAssetForAlly(ctx, owner)
	end
	local markerOpts = { g = 208, cacheKey = "_arcaneCollapseLaunchMarker", b = 96, animation = "attack3", r = 72 }
	markerOpts.frame = skill.releaseFrame or 5
	local mx, my = local_3.findAttackMarker(sprite, markerOpts)
	if not mx then
		return nil
	end
	local ox, oy = local_24.spritePoint(ctx, owner, sprite, mx, my, false)
	local tx, ty = arcane_collapse.targetPoint(ctx, target)
	local collapse = skill.dur or 1
	local dist = math.sqrt((tx - ox) ^ 2 + (ty - oy) ^ 2)
	local flight = dist / arcane_collapse.speed
	local projectile = { state = "flight", t = 0, lastUpdateT = 0, holdSpawnPosition = true, kind = "arcane_collapse" }
	projectile.x = ox
	projectile.y = oy
	projectile.sx = ox
	projectile.sy = oy
	projectile.pixel = math.max(1, math.floor(local_24.drawSize(ctx) / 32 + 0.5))
	projectile.speed = arcane_collapse.speed
	projectile.dirX = tx - ox
	projectile.dirY = ty - oy
	projectile.flight = flight
	projectile.collapse = collapse
	projectile.burst = arcane_collapse.burst
	projectile.dur = flight + collapse + arcane_collapse.burst
	projectile.owner = owner
	projectile.target = target
	projectile.atk = atk
	projectile.dmgMul = skill.dmgMul or 0.9
	projectile.maxTargets = skill.maxTargets or 3
	projectile.radius = skill.radius or 90
	projectile.pullDistance = skill.pullDistance or 50
	projectile.metric = metric
	projectile.burstRadius = require("src.game.unit_abilities").arcane_collapse.BURST_RADIUS
	projectile.groundScale = math.max(0.1, math.min(1, tonumber(ctx.ui and ctx.ui.battle and ctx.ui.battle.rangeEllipseYScale) or 0.5))
	projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
	projectile.awakeningCast = owner._awakening and owner._awakening.cast
	ctx.vfx = ctx.vfx or {}
	ctx.vfx[#ctx.vfx + 1] = projectile
	return projectile
end
arcane_collapse.update = function(ctx, projectile, enemies, damageFn)
	if projectile.finished then
		return
	end
	local abilities = require("src.game.unit_abilities").arcane_collapse
	if projectile.holdSpawnPosition then
		projectile.holdSpawnPosition = nil
		projectile.t = 0
		projectile.lastUpdateT = 0
		return
	end
	local dt = math.max(0, (projectile.t or 0) - (projectile.lastUpdateT or 0))
	projectile.lastUpdateT = projectile.t or 0
	if projectile.state == "flight" then
		if not abilities.targetable(ctx, projectile.owner, projectile.target, enemies) then
			projectile.finished = true
			return
		end
		local tx, ty = arcane_collapse.targetPoint(ctx, projectile.target)
		local dx = tx - projectile.x
		local dy = ty - projectile.y
		local dist = math.sqrt(dx * dx + dy * dy)
		local step = projectile.speed * dt
		projectile.dirY = dy
		projectile.dirX = dx
		if dist <= step + 1e-07 then
			projectile.y = ty
			projectile.x = tx
			projectile.flight = (projectile.t or 0) - dt + dist / projectile.speed
			projectile.dur = projectile.flight + projectile.collapse + projectile.burst
			projectile.state = "collapse"
			abilities.gather(ctx, projectile, enemies)
		else
			projectile.y = projectile.y + (dy / dist) * step
			projectile.x = projectile.x + (dx / dist) * step
			projectile.dur = (projectile.t or 0) + dist / projectile.speed + projectile.collapse + projectile.burst
		end
	end
	if projectile.state == "collapse" then
		if abilities.targetable(ctx, projectile.owner, projectile.target, enemies) then
			local tx, ty = arcane_collapse.targetPoint(ctx, projectile.target)
			projectile.y = ty
			projectile.x = tx
			projectile.cover = local_24.targetCover(ctx, projectile.target, projectile.cover, "idle", 1)
		else
			projectile.cover = nil
		end
		local progress = math.max(0, math.min(1, ((projectile.t or 0) - projectile.flight) / projectile.collapse))
		abilities.advancePull(ctx, projectile, progress, enemies)
		if progress >= 1 then
			abilities.explode(ctx, projectile, enemies, damageFn)
			projectile.state = "burst"
		end
	end
	if projectile.state == "burst" then
		if (projectile.t or 0) >= projectile.flight + projectile.collapse + projectile.burst then
			projectile.finished = true
		end
	end
end
end

-- ===== arrow_rain =====
do
arrow_rain = { SPAWN = 0.2, LEAN = 0, HEIGHT = 100, AFTER = 0.45, IMPACT = 0.3, GAP = 0.24, FALL = 0.4 }
local local_24 = spellblade_vortex --[[ captured ]]
local local_27 = arrow_rain --[[ captured ]]
arrow_rain.launch = function(ctx, owner, targets, atk, metric, baseCount, opts)
	local skill = owner.skill or {}
	local gap = (opts and opts.gap) or arrow_rain.GAP
	local state = { t = 0, lastUpdateT = 0, holdSpawnPosition = true, kind = "arrow_rain" }
	state.owner = owner
	state.atk = atk
	state.metric = metric
	state.dmgMul = skill.dmgMul or 0.7
	state.base = baseCount or 3
	state.arrows = {}
	state.knocked = {}
	state.pushed = {}
	state.gap = gap
	state.style = opts and opts.style
	state.height = opts and opts.height
	state.fall = opts and opts.fall
	local facing = owner.facing or 1
	if facing >= 0 then
		facing = 1
	else
		facing = -1
	end
	state.facing = facing
	state.pixel = math.max(1, math.floor(local_24.drawSize(ctx) / 32 + 0.5))
	state.groundScale = math.max(0.1, math.min(1, tonumber(ctx.ui and ctx.ui.battle and ctx.ui.battle.rangeEllipseYScale) or 0.5))
	state.chainCast = require("src.game.combat").chain_casting.capture(owner)
	state.awakeningCast = owner._awakening and owner._awakening.cast
	for index, entry in ipairs(targets) do
		local arrow = {}
		arrow.index = index
		arrow.target = entry.target
		arrow.bloom = entry.bloom
		arrow.at = (index - 1) * gap
		state.arrows[index] = arrow
	end
	state.dur = (#targets - 1) * gap + arrow_rain.SPAWN + (state.fall or arrow_rain.FALL) + math.max(arrow_rain.IMPACT, arrow_rain.AFTER)
	for _, arrow in ipairs(state.arrows) do
		arrow_rain.aim(ctx, state, arrow)
	end
	ctx.vfx = ctx.vfx or {}
	ctx.vfx[#ctx.vfx + 1] = state
	if state.awakeningCast then
		if not state.awakeningCast.projectiles then
			state.awakeningCast.projectiles = {}
		end
		state.awakeningCast.projectiles[state] = true
	end
	return state
end
arrow_rain.stableFeet = function(ctx, unit)
	local fake = setmetatable({ hitShake = false, braceSquash = false, curseSquash = false }, { __index = unit })
	return require("src.game.unit_abilities").shadow_harvest.footPoint(ctx, fake, true)
end
arrow_rain.settledX = function(state, arrow)
	local abilities = require("src.game.unit_abilities").arrow_rain
	local target = arrow.target
	local baseX = target.x or 0
	local kb = target._kb
	if kb and kb.waveHop then
		local progress = math.min(1, (kb.t or 0) / math.max(0.001, kb.dur or 1))
		return baseX + (kb.dirX or 0) * (kb.dist or 0) * (1 - (2 * progress - progress * progress))
	end
	if state.knocked[target] then
		return baseX
	end
	if not abilities.pushable(target) then
		return baseX
	end
	for _, other in ipairs(state.arrows) do
		if other ~= arrow and other.target == target and other.bloom and other.landed and other.at < arrow.at then
			local dir = 1
			if (state.owner.x or 0) > (target.x or 0) then
				dir = -1
			end
			return baseX + dir * abilities.KNOCKBACK
		end
	end
	return baseX
end
arrow_rain.aim = function(ctx, state, arrow)
	local target = arrow.target
	local fx, fy = arrow_rain.stableFeet(ctx, target)
	arrow.offY = fy - (target.y or 0)
	arrow.offX = fx - (target.x or 0)
	local settled = arrow_rain.settledX(state, arrow)
	arrow.footY = (target.y or 0) + arrow.offY
	arrow.x = settled + arrow.offX
end
arrow_rain.update = function(ctx, state, enemies, damageFn)
	if state.finished then
		return
	end
	if state.holdSpawnPosition then
		state.holdSpawnPosition = nil
		state.t = 0
		state.lastUpdateT = 0
		return
	end
	local dt = math.max(0, (state.t or 0) - (state.lastUpdateT or 0))
	state.lastUpdateT = state.t or 0
	local abilities = require("src.game.unit_abilities").arrow_rain
	for _, arrow in ipairs(state.arrows) do
		local age = (state.t or 0) - arrow.at
		if age >= 0 and not arrow.landed then
			if not arrow.aimed then
				arrow.aimed = true
				if not abilities.targetable(ctx, state.owner, arrow.target, enemies) then
					local newTarget = false
					if arrow.bloom then
						newTarget = abilities.retarget(ctx, state, arrow, enemies)
					end
					if newTarget then
						arrow.target = newTarget
					else
						arrow.lost = true
					end
				end
				if not arrow.lost then
					arrow_rain.aim(ctx, state, arrow)
				end
			end
			if age >= arrow_rain.SPAWN + (state.fall or arrow_rain.FALL) - 1e-09 then
				arrow.landed = true
				local caught = false
				if not arrow.lost then
					caught = abilities.catch(ctx, state, arrow, enemies)
				end
				if caught then
					arrow.target = caught
					arrow.struck = abilities.hit(ctx, state, arrow, enemies, damageFn)
				end
			end
		end
	end
	abilities.carryFallen(state, dt)
	if (state.t or 0) >= state.dur then
		state.finished = true
	end
end
end

-- ===== hollow_arrow =====
do
hollow_arrow = { SUCK = 0.15, FRAME = 0.1, SINK = 6, BODY_R = 12, HALF = 5, TAIL = 7, TIP = 7, GROW = 0.25, FADE = 0.3, RANGE = 300, POP = 0.08, SHEET = "src/sprites/units/ArcherMan/04Legend/02LegendArcherMan_02Skill.png", IMPACT = 0.45, SPEED = 180 }
hollow_arrow.SNAP = math.rad(8)
local local_28 = hollow_arrow --[[ captured ]]
local sheetCache = {}
local local_3 = space_hunter_projectile --[[ captured ]]
local local_24 = spellblade_vortex --[[ captured ]]
local samplePoints = { { 0.5, 0.5 }, { 0.08, 0.08 }, { 0.92, 0.08 }, { 0.08, 0.92 }, { 0.92, 0.92 } }
local fn_P234 -- forward: M.hollow_arrow.coverOverlaps
local fn_P239 -- forward: M.hollow_arrow.update<uv1>
fn_P234 = function(cover, x1, y1, x2, y2)
	local u1 = (x1 - cover.ox) / cover.ux
	local u2 = (x2 - cover.ox) / cover.ux
	local v1 = (y1 - cover.oy) / cover.uy
	local v2 = (y2 - cover.oy) / cover.uy
	local cx0 = math.max(0, math.floor(math.min(u1, u2) + 1e-06))
	local cx1 = math.min(cover.qw - 1, math.ceil(math.max(u1, u2) - 1e-06) - 1)
	local cy0 = math.max(0, math.floor(math.min(v1, v2) + 1e-06))
	local cy1 = math.min(cover.qh - 1, math.ceil(math.max(v1, v2) - 1e-06) - 1)
	for cy = cy0, cy1 do
		for cx = cx0, cx1 do
			local _, _, _, a = cover.data:getPixel(cover.qx + cx, cover.qy + cy)
			if a > 0 then
				return true
			end
		end
	end
	return false
end
fn_P239 = function(ctx, projectile, step, enemies, damageFn)
	-- sinkStep: advance the sinking arrow; on arrival, strike the victim
	step = math.min(step, projectile.sinkLeft)
	projectile.travel = projectile.travel + step
	projectile.y = projectile.y + projectile.dirY * step
	projectile.x = projectile.x + projectile.dirX * step
	projectile.sinkLeft = projectile.sinkLeft - step
	if projectile.sinkLeft > 1e-09 then
		return
	end
	local hitX, hitY = hollow_arrow.at(projectile, projectile.x, projectile.y, hollow_arrow.TIP, 0, hollow_arrow.texel(projectile, projectile.t))
	projectile.hitY = hitY
	projectile.hitX = hitX
	projectile.dur = projectile.t + hollow_arrow.IMPACT
	projectile.endT = projectile.t
	projectile.state = "impact"
	projectile.struck = require("src.game.unit_abilities").hollow_arrow.strike(ctx, projectile, projectile.victim, enemies, damageFn)
	if projectile.awakeningPierced then
		local pct = require("src.game.awakening").param(projectile.owner, "A23", "rear_target_atk_pct")
		if pct > 0 then
			projectile.awakeningPierced = true
			projectile.awakeningHits = { [projectile.victim] = true }
			projectile.victim = nil
			projectile.state = "flight"
			projectile.dur = math.huge
		end
	end
end
hollow_arrow.cellsOf = function(imageData)
	local rows = {}
	for frame = 1, math.floor(imageData:getWidth() / 16) do
		local cells = {}
		for py = 0, 15 do
			for px = 0, 15 do
				local _, _, _, a = imageData:getPixel((frame - 1) * 16 + px, py)
				if a > 0 then
					cells[#cells + 1] = { px, py }
				end
			end
		end
		rows[frame] = cells
	end
	return rows
end
hollow_arrow.useSheet = function(key, imageData)
	sheetCache[key] = hollow_arrow.cellsOf(imageData)
end
hollow_arrow.cells = function(sheetPath)
	if not sheetPath then
		sheetPath = hollow_arrow.SHEET
	end
	local cached = sheetCache[sheetPath]
	if cached == nil then
		local ok, data = pcall(function()
			return love.image.newImageData(sheetPath)
		end)
		local cells = false
		if ok and data then
			cells = hollow_arrow.cellsOf(data) or false
		end
		sheetCache[sheetPath] = cells
	end
	return sheetCache[sheetPath] or nil
end
hollow_arrow.frame = function(t)
	return math.floor(math.max(0, t or 0) / hollow_arrow.FRAME) % 4 + 1
end
hollow_arrow.grown = function(projectile, now)
	local count = 0
	for _, entry in ipairs(projectile.swallows or {}) do
		if entry.t + hollow_arrow.SUCK <= now then
			count = count + 1
		end
	end
	return count
end
hollow_arrow.density = function()
	local d = tonumber(rawget(_G, "__slotGameplayCanvasDensity"))
	if d and d > 0 then
		return d
	end
	return 1
end
hollow_arrow.texel = function(projectile, now, densityOpt)
	local density = densityOpt or hollow_arrow.density()
	local grownCount = hollow_arrow.grown(projectile, now)
	local base = require("src.game.unit_abilities").shrink_imprint.growTexelPixels(projectile.pixel or 2, density, hollow_arrow.GROW, grownCount + (projectile.sizeStep or 0))
	local entry = projectile.swallows and projectile.swallows[grownCount]
	if entry then
		if now < entry.t + hollow_arrow.SUCK + hollow_arrow.POP then
			base = math.floor(base + 0.0001) + 1
		end
	end
	return base / density, grownCount
end
hollow_arrow.pose = function(projectile)
	local dirX = projectile.dirX or 1
	local facing = 1
	if dirX < 0 then
		facing = -1
	end
	local ang = math.atan2((projectile.dirY or 0) * facing, (projectile.dirX or 1) * facing)
	if math.abs(ang) < hollow_arrow.SNAP then
		ang = 0
	end
	local cos = math.cos(ang)
	local sin = math.sin(ang)
	return ang, facing, cos * facing, sin * facing, -sin, cos
end
hollow_arrow.at = function(projectile, x, y, a, b, scale)
	local _, _, cosF, sinF, negSin, cos = hollow_arrow.pose(projectile)
	return x + (cosF * a + negSin * b) * scale, y + (sinF * a + cos * b) * scale
end
hollow_arrow.mouth = function(projectile, scale, x, y)
	return hollow_arrow.at(projectile, x or projectile.x, y or projectile.y, hollow_arrow.TIP - 3, 0, scale)
end
hollow_arrow.snap = function(projectile, x, y)
	if hollow_arrow.pose(projectile) == 0 then
		local d = hollow_arrow.density()
		return math.floor(x * d + 0.5) / d, math.floor(y * d + 0.5) / d
	end
	return x, y
end
hollow_arrow.launch = function(ctx, owner, target, atk, sprite)
	local skill = owner.skill or {}
	if not sprite then
		sprite = ctx.getUnitAssetForAlly and ctx.getUnitAssetForAlly(ctx, owner)
	end
	local markerOpts = { g = 241, cacheKey = "_hollowArrowLaunchMarker", b = 241, r = 209, exactPixel = true }
	markerOpts.animation = skill.activeAnim or "attack2"
	markerOpts.frame = skill.releaseFrame or 8
	local mx, my = local_3.findAttackMarker(sprite, markerOpts)
	if not mx then
		return nil
	end
	local ox, oy = local_24.spritePoint(ctx, owner, sprite, mx, my, false)
	local tx, ty
	if target then
		tx, ty = local_24.targetPoint(ctx, target)
	else
		local facing = owner.facing or 1
		if facing >= 0 then
			tx = ox + 100
		else
			tx = ox - 100
		end
		ty = oy
	end
	return hollow_arrow.spawn(ctx, owner, target, atk, ox, oy, tx, ty)
end
hollow_arrow.spawn = function(ctx, owner, target, atk, sx, sy, tx, ty)
	local skill = owner.skill or {}
	local runtime = require("src.game.awakening").runtime(owner)
	local dx = tx - sx
	local dy = ty - sy
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist < 1e-06 then
		local facing = owner.facing or 1
		if facing >= 0 then
			dx = 1
		else
			dx = -1
		end
		dy = 0
		dist = 1
	end
	local pixel = math.max(1, math.floor(local_24.drawSize(ctx) / 32 + 0.5))
	local projectile = { state = "flight", travel = 0, t = 0, lastUpdateT = 0, holdSpawnPosition = true, kind = "hollow_arrow" }
	projectile.sx = sx
	projectile.sy = sy
	projectile.dirX = dx / dist
	projectile.dirY = dy / dist
	projectile.speed = hollow_arrow.SPEED
	projectile.range = hollow_arrow.RANGE
	projectile.dur = hollow_arrow.RANGE / hollow_arrow.SPEED + hollow_arrow.FADE
	projectile.owner = owner
	projectile.target = target
	projectile.atk = atk
	projectile.dmgMul = skill.dmgMul or tonumber(runtime.dmgMul) or 1.7
	projectile.swallowDmgMul = tonumber(runtime.swallowDmgMul or skill.swallowDmgMul) or 0.3
	projectile.maxSwallow = tonumber(runtime.maxProjectiles or skill.maxProjectiles) or 2
	projectile.swallows = {}
	projectile.pixel = pixel
	projectile.sizeStep = tonumber(runtime.sizeStep) or 0
	projectile.sheet = runtime.sheet or hollow_arrow.SHEET
	projectile.style = runtime.style
	projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
	projectile.awakeningCast = owner._awakening and owner._awakening.cast
	local ts = hollow_arrow.texel(projectile, 0)
	projectile.y = sy + projectile.dirY * hollow_arrow.TAIL * ts
	projectile.x = sx + projectile.dirX * hollow_arrow.TAIL * ts
	ctx.vfx = ctx.vfx or {}
	ctx.vfx[#ctx.vfx + 1] = projectile
	return projectile
end
hollow_arrow.touches = function(target, x, y, cover)
	if cover then
		local cx = math.floor((x - cover.ox) / cover.ux)
		local cy = math.floor((y - cover.oy) / cover.uy)
		if cx < 0 or cy < 0 or cover.qw <= cx or cover.qh <= cy then
			return false
		end
		local _, _, _, a = cover.data:getPixel(cover.qx + cx, cover.qy + cy)
		return a > 0
	end
	local dx = x - (target.x or 0)
	local dy = y - (target.y or 0)
	return dx * dx + dy * dy <= hollow_arrow.BODY_R * hollow_arrow.BODY_R
end
hollow_arrow.coverOverlaps = fn_P234
hollow_arrow.overlaps = function(projectile, x, y, scale, frame, target, cover)
	local cells = hollow_arrow.cells(projectile.sheet)
	local ang, facing, cosF, sinF, negSin, cos = hollow_arrow.pose(projectile)
	if not cells then
		local ax1, ay1 = hollow_arrow.at(projectile, x, y, hollow_arrow.TIP, 0, scale)
		local ax2, ay2 = hollow_arrow.at(projectile, x, y, hollow_arrow.TIP - 3, -hollow_arrow.HALF, scale)
		local ax3, ay3 = hollow_arrow.at(projectile, x, y, hollow_arrow.TIP - 3, hollow_arrow.HALF, scale)
		if hollow_arrow.touches(target, ax1, ay1, cover) then
			return true
		end
		if hollow_arrow.touches(target, ax2, ay2, cover) then
			return true
		end
		return hollow_arrow.touches(target, ax3, ay3, cover)
	end
	x, y = hollow_arrow.snap(projectile, x, y)
	local frameCells = cells[frame] or cells[1]
	for _, cell in ipairs(frameCells) do
		if ang ~= 0 then
			for _, sample in ipairs(samplePoints) do
				local lx = cell[1] - 8 + sample[1]
				local ly = cell[2] - 8 + sample[2]
				local wx = x + (cosF * lx + negSin * ly) * scale
				local wy = y + (sinF * lx + cos * ly) * scale
				if hollow_arrow.touches(target, wx, wy, cover) then
					return true
				end
			end
		else
			local x0 = x + (cell[1] - 8) * scale * facing
			local x1 = x + (cell[1] - 7) * scale * facing
			if x1 < x0 then
				x0, x1 = x1, x0
			end
			local y0 = y + (cell[2] - 8) * scale
			if cover then
				if fn_P234(cover, x0, y0, x1, y0 + scale) then
					return true
				end
			else
				if hollow_arrow.touches(target, (x0 + x1) * 0.5, y0 + scale * 0.5) then
					return true
				end
			end
		end
	end
	return false
end
hollow_arrow.firstHit = function(ctx, projectile, x0, y0, x1, y1, enemies)
	local abilities = require("src.game.unit_abilities").hollow_arrow
	local now = projectile.t or 0
	local texel = hollow_arrow.texel(projectile, now)
	local frame = hollow_arrow.frame(now)
	local dist = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
	local pad = texel * 9
	local minX = math.min(x0, x1) - pad
	local maxX = math.max(x0, x1) + pad
	local minY = math.min(y0, y1) - pad
	local maxY = math.max(y0, y1) + pad
	local candidates = {}
	for _, enemy in ipairs(ctx.enemies or {}) do
		if abilities.targetable(ctx, projectile.owner, enemy, enemies) then
			if not (projectile.awakeningHits and projectile.awakeningHits[enemy]) then
				local cover = local_24.targetCover(ctx, enemy)
				local ex0, ex1, ey0, ey1
				if cover then
					ex0 = math.min(cover.ox, cover.ox + cover.qw * cover.ux)
					ex1 = math.max(cover.ox, cover.ox + cover.qw * cover.ux)
					ey0 = math.min(cover.oy, cover.oy + cover.qh * cover.uy)
					ey1 = math.max(cover.oy, cover.oy + cover.qh * cover.uy)
				else
					ex0 = (enemy.x or 0) - hollow_arrow.BODY_R
					ex1 = (enemy.x or 0) + hollow_arrow.BODY_R
					ey0 = (enemy.y or 0) - hollow_arrow.BODY_R
					ey1 = (enemy.y or 0) + hollow_arrow.BODY_R
				end
				if not (minX > ex1 or ex0 > maxX or minY > ey1 or ey0 > maxY) then
					candidates[#candidates + 1] = enemy
					candidates[enemy] = cover or false
				end
			end
		end
	end
	if #candidates == 0 then
		return nil
	end
	local steps = math.max(1, math.ceil(dist))
	for k = 0, steps do
		local frac = k / steps
		local px = x0 + (x1 - x0) * frac
		local py = y0 + (y1 - y0) * frac
		for _, enemy in ipairs(candidates) do
			if hollow_arrow.overlaps(projectile, px, py, texel, frame, enemy, candidates[enemy] or nil) then
				return enemy, frac
			end
		end
	end
end
hollow_arrow.swallow = function(ctx, projectile, x1, y1, x2, y2, dt)
	local abilities = require("src.game.unit_abilities").hollow_arrow
	if projectile.awakeningPierced then
		return
	end
	local capacity = (projectile.maxSwallow or 2) - #projectile.swallows
	if capacity <= 0 then
		return
	end
	local texel = hollow_arrow.texel(projectile, projectile.t or 0)
	local m1x, m1y = hollow_arrow.mouth(projectile, texel, x1, y1)
	local m2x, m2y = hollow_arrow.mouth(projectile, texel, x2, y2)
	local radius = (hollow_arrow.HALF + 3) * texel
	local hits = {}
	for _, q in ipairs(ctx.projectiles or {}) do
		if abilities.swallowable(q) then
			local age = q.holdSpawnPosition and 0 or dt
			local qx = q.x or 0
			local qy = q.y or 0
			local px = qx - (q.vx or 0) * age
			local py = qy - (q.vy or 0) * age
			local d1x = px - m1x
			local d1y = py - m1y
			local ddx = (qx - px) - (m2x - m1x)
			local ddy = (qy - py) - (m2y - m1y)
			local denom = ddx * ddx + ddy * ddy
			local u = 0
			if denom > 1e-09 then
				u = math.max(0, math.min(1, -(d1x * ddx + d1y * ddy) / denom))
			end
			local cx = d1x + ddx * u
			local cy = d1y + ddy * u
			if cx * cx + cy * cy <= radius * radius then
				hits[#hits + 1] = { q = q, u = u, x = px + (qx - px) * u, y = py + (qy - py) * u }
			end
		end
	end
	table.sort(hits, function(a, b)
		return a.u < b.u
	end)
	for i = 1, math.min(capacity, #hits) do
		local hit = hits[i]
		local q = hit.q
		local entry = {}
		entry.t = (projectile.t or 0) - dt * (1 - hit.u)
		entry.x = hit.x
		entry.y = hit.y
		entry.rot = q.rot or math.atan2(q.vy or 0, q.vx or -1)
		entry.frame = q.frame or 1
		entry.scale = q.scale or 1
		entry.sheet = ctx.assets and ctx.assets.projectiles and ctx.assets.projectiles[q.asset or "HumanArrow"]
		projectile.swallows[#projectile.swallows + 1] = entry
		q._hollowArrowSwallowed = true
		q.alive = false
		q.didDamage = true
		q.visualOnly = true
		q.basicAttack = false
	end
end
hollow_arrow.update = function(ctx, projectile, enemies, damageFn)
	if projectile.finished then
		return
	end
	if projectile.holdSpawnPosition then
		projectile.holdSpawnPosition = nil
		projectile.t = 0
		projectile.lastUpdateT = 0
		return
	end
	local dt = math.max(0, (projectile.t or 0) - (projectile.lastUpdateT or 0))
	projectile.lastUpdateT = projectile.t or 0
	if projectile.state == "flight" and dt > 0 and projectile.victim then
		fn_P239(ctx, projectile, projectile.speed * dt, enemies, damageFn)
	elseif projectile.state == "flight" and dt > 0 then
		local step = math.min(projectile.speed * dt, projectile.range - projectile.travel)
		local oldX = projectile.x
		local oldY = projectile.y
		local newX = oldX + projectile.dirX * step
		local newY = oldY + projectile.dirY * step
		hollow_arrow.swallow(ctx, projectile, oldX, oldY, newX, newY, dt)
		local victim, frac = hollow_arrow.firstHit(ctx, projectile, oldX, oldY, newX, newY, enemies)
		if victim then
			projectile.travel = projectile.travel + step * frac
			projectile.y = oldY + (newY - oldY) * frac
			projectile.x = oldX + (newX - oldX) * frac
			projectile.contactT = projectile.t
			projectile.contactY = projectile.y
			projectile.contactX = projectile.x
			projectile.victim = victim
			projectile.sinkLeft = hollow_arrow.SINK * hollow_arrow.texel(projectile, projectile.t)
			projectile.dur = math.max(projectile.dur, projectile.t + projectile.sinkLeft / projectile.speed + hollow_arrow.IMPACT)
			fn_P239(ctx, projectile, projectile.speed * dt * (1 - frac), enemies, damageFn)
		else
			projectile.travel = projectile.travel + step
			projectile.y = newY
			projectile.x = newX
			if projectile.travel >= projectile.range - 1e-09 then
				projectile.dur = projectile.t + hollow_arrow.FADE
				projectile.endT = projectile.t
				projectile.state = "fade"
			end
		end
	end
	if projectile.state ~= "flight" and (projectile.t or 0) >= projectile.dur - 1e-09 then
		projectile.finished = true
	end
end
end

-- ===== chain_snipe =====
do
chain_snipe = { FADE = 0.2, RANGE = 460, SINK = 3, IMPACT = 0.55, SHEET = "src/sprites/units/ArcherMan/05Prism/02PrismArcherMan_02Skill.png", TAIL = 4, TIP = 4, SPEED = 560 }
chain_snipe.snap = hollow_arrow.snap
chain_snipe.pose = hollow_arrow.pose
local local_29 = chain_snipe --[[ captured ]]
local local_30 = hollow_arrow --[[ captured ]]
local local_3 = space_hunter_projectile --[[ captured ]]
local local_24 = spellblade_vortex --[[ captured ]]
local fn_P251 -- forward: M.chain_snipe.update<uv1>
fn_P251 = function(ctx, projectile, step, enemies, damageFn)
	-- sinkStep: advance the sinking shot; on arrival, strike
	step = math.min(step, projectile.sinkLeft)
	projectile.travel = projectile.travel + step
	projectile.y = projectile.y + projectile.dirY * step
	projectile.x = projectile.x + projectile.dirX * step
	projectile.sinkLeft = projectile.sinkLeft - step
	if projectile.sinkLeft > 1e-09 then
		return
	end
	local hitX, hitY = chain_snipe.at(projectile, projectile.x, projectile.y, projectile.tip or chain_snipe.TIP, 0, chain_snipe.texel(projectile))
	projectile.hitY = hitY
	projectile.hitX = hitX
	projectile.dur = projectile.t + chain_snipe.IMPACT
	projectile.endT = projectile.t
	projectile.state = "impact"
	projectile.struck = require("src.game.unit_abilities").chain_snipe.strike(ctx, projectile, enemies, damageFn)
end
chain_snipe.useSheet = function(key, imageData)
	local_30.useSheet(key or chain_snipe.SHEET, imageData)
end
chain_snipe.cells = function(sheetPath)
	return local_30.cells(sheetPath or chain_snipe.SHEET)
end
chain_snipe.extent = function(sheet)
	local all = chain_snipe.cells(sheet)
	local frameCells = all and all[1]
	if not frameCells or not frameCells[1] then
		return chain_snipe.TAIL, chain_snipe.TIP
	end
	local minX, maxX = 99, -1
	for _, cell in ipairs(frameCells) do
		minX = math.min(minX, cell[1])
		maxX = math.max(maxX, cell[1])
	end
	return 8 - minX, maxX + 1 - 8
end
chain_snipe.multiplier = function(owner, index)
	local skill = owner.skill or {}
	local runtime = require("src.game.awakening").runtime(owner)
	local shotMuls = runtime.shotMuls
	if shotMuls and shotMuls[index] then
		return tonumber(shotMuls[index])
	end
	if index < 2 then
		return tonumber(runtime.dmgMul or skill.dmgMul) or 2.4
	end
	return tonumber(runtime.chainDmgMul or skill.chainDmgMul) or 1.6
end
chain_snipe.texel = function(projectile, density)
	return local_30.texel({ pixel = projectile.pixel }, 0, density)
end
chain_snipe.at = function(projectile, x, y, a, b, scale)
	return local_30.at(projectile, x, y, a, b, scale)
end
chain_snipe.muzzle = function(ctx, owner, sprite)
	local skill = owner.skill or {}
	if not sprite then
		sprite = ctx.getUnitAssetForAlly and ctx.getUnitAssetForAlly(ctx, owner)
	end
	local markerOpts = { g = 194, cacheKey = "_chainSnipeLaunchMarker", b = 249, r = 103, exactPixel = true }
	markerOpts.animation = skill.activeAnim or "attack2"
	markerOpts.frame = skill.releaseFrame or 5
	local mx, my = local_3.findAttackMarker(sprite, markerOpts)
	if not mx then
		return nil
	end
	return local_24.spritePoint(ctx, owner, sprite, mx, my, false)
end
chain_snipe.launch = function(ctx, owner, target, atk, sprite, shot)
	local mx, my = chain_snipe.muzzle(ctx, owner, sprite)
	if not mx then
		return nil
	end
	local tx, ty
	if target then
		tx, ty = local_24.targetPoint(ctx, target)
	else
		local facing = owner.facing or 1
		if facing >= 0 then
			tx = mx + 100
		else
			tx = mx - 100
		end
		ty = my
	end
	return chain_snipe.spawn(ctx, owner, target, atk, mx, my, tx, ty, shot)
end
chain_snipe.spawn = function(ctx, owner, target, atk, sx, sy, tx, ty, shot)
	local runtime = require("src.game.awakening").runtime(owner)
	local dx = tx - sx
	local dy = ty - sy
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist < 1e-06 then
		local facing = owner.facing or 1
		if facing >= 0 then
			dx = 1
		else
			dx = -1
		end
		dy = 0
		dist = 1
	end
	shot = shot or 1
	local projectile = { state = "flight", travel = 0, t = 0, lastUpdateT = 0, holdSpawnPosition = true, kind = "chain_snipe" }
	projectile.sx = sx
	projectile.sy = sy
	projectile.tx = tx
	projectile.ty = ty
	projectile.dirX = dx / dist
	projectile.dirY = dy / dist
	projectile.speed = chain_snipe.SPEED
	projectile.range = chain_snipe.RANGE
	projectile.dur = chain_snipe.RANGE / chain_snipe.SPEED + chain_snipe.FADE
	projectile.owner = owner
	projectile.target = target
	projectile.atk = atk
	projectile.shot = shot
	projectile.dmgMul = chain_snipe.multiplier(owner, shot)
	projectile.pixel = math.max(1, math.floor(local_24.drawSize(ctx) / 32 + 0.5))
	projectile.sheet = runtime.sheet or chain_snipe.SHEET
	projectile.style = runtime.style
	projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
	projectile.awakeningCast = owner._awakening and owner._awakening.cast
	local tail, tip = chain_snipe.extent(projectile.sheet)
	projectile.tip = tip
	projectile.tail = tail
	local ts = chain_snipe.texel(projectile)
	projectile.y = sy + projectile.dirY * projectile.tail * ts
	projectile.x = sx + projectile.dirX * projectile.tail * ts
	ctx.vfx = ctx.vfx or {}
	ctx.vfx[#ctx.vfx + 1] = projectile
	return projectile
end
chain_snipe.contact = function(ctx, projectile, x0, y0, x1, y1, enemies)
	local target = projectile.target
	local abilities = require("src.game.unit_abilities").chain_snipe
	if not target then
		return nil
	end
	if not abilities.targetable(ctx, projectile.owner, target, enemies) then
		return nil
	end
	local texel = chain_snipe.texel(projectile)
	local cover = local_24.targetCover(ctx, target)
	local pad = texel * 9
	local ex0, ex1, ey0, ey1
	if cover then
		ex0 = math.min(cover.ox, cover.ox + cover.qw * cover.ux)
		ex1 = math.max(cover.ox, cover.ox + cover.qw * cover.ux)
		ey0 = math.min(cover.oy, cover.oy + cover.qh * cover.uy)
		ey1 = math.max(cover.oy, cover.oy + cover.qh * cover.uy)
	else
		ex0 = (target.x or 0) - local_30.BODY_R
		ex1 = (target.x or 0) + local_30.BODY_R
		ey0 = (target.y or 0) - local_30.BODY_R
		ey1 = (target.y or 0) + local_30.BODY_R
	end
	if ex1 < math.min(x0, x1) - pad then
		return nil
	end
	if math.max(x0, x1) + pad < ex0 then
		return nil
	end
	if ey1 < math.min(y0, y1) - pad then
		return nil
	end
	if math.max(y0, y1) + pad < ey0 then
		return nil
	end
	local steps = math.max(1, math.ceil(math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)))
	for k = 0, steps do
		local frac = k / steps
		if local_30.overlaps(projectile, x0 + (x1 - x0) * frac, y0 + (y1 - y0) * frac, texel, 1, target, cover) then
			return frac
		end
	end
end
chain_snipe.update = function(ctx, projectile, enemies, damageFn)
	if projectile.finished then
		return
	end
	if projectile.holdSpawnPosition then
		projectile.holdSpawnPosition = nil
		projectile.t = 0
		projectile.lastUpdateT = 0
		return
	end
	local dt = math.max(0, (projectile.t or 0) - (projectile.lastUpdateT or 0))
	projectile.lastUpdateT = projectile.t or 0
	if projectile.state == "flight" and dt > 0 and projectile.contactT then
		fn_P251(ctx, projectile, projectile.speed * dt, enemies, damageFn)
	elseif projectile.state == "flight" and dt > 0 then
		local step = math.min(projectile.speed * dt, projectile.range - projectile.travel)
		local oldX = projectile.x
		local oldY = projectile.y
		local newX = oldX + projectile.dirX * step
		local newY = oldY + projectile.dirY * step
		local frac = chain_snipe.contact(ctx, projectile, oldX, oldY, newX, newY, enemies)
		if frac then
			projectile.travel = projectile.travel + step * frac
			projectile.y = oldY + (newY - oldY) * frac
			projectile.x = oldX + (newX - oldX) * frac
			projectile.contactT = projectile.t
			projectile.contactY = projectile.y
			projectile.contactX = projectile.x
			projectile.sinkLeft = chain_snipe.SINK * chain_snipe.texel(projectile)
			projectile.dur = math.max(projectile.dur, projectile.t + projectile.sinkLeft / projectile.speed + chain_snipe.IMPACT)
			fn_P251(ctx, projectile, projectile.speed * dt * (1 - frac), enemies, damageFn)
		else
			projectile.travel = projectile.travel + step
			projectile.y = newY
			projectile.x = newX
			if projectile.travel >= projectile.range - 1e-09 then
				projectile.dur = projectile.t + chain_snipe.FADE
				projectile.endT = projectile.t
				projectile.state = "fade"
			end
		end
	end
	if projectile.state ~= "flight" and (projectile.t or 0) >= projectile.dur - 1e-09 then
		projectile.finished = true
	end
end
end

-- ===== rift_spear =====
do
rift_spear = { RANGE = 420, FRAME = 4, SINK = 4, FADE = 0.2, SHEET = "src/sprites/units/SpearMan/05Prism/02PrismSpearMan_01Skill.png", TAIL = 12.5, TIP = 12.5, PIVOT_Y = 16.5, PIVOT_X = 16.5, FW = 32, IMPACT = 0.5, SPEED = 520 }
local local_30 = rift_spear --[[ captured ]]
local sheetCache = {}
local geoCache = {}
local local_31 = hollow_arrow --[[ captured ]]
local local_24 = spellblade_vortex --[[ captured ]]
local samplePoints = { { 0.5, 0.5 }, { 0.08, 0.08 }, { 0.92, 0.08 }, { 0.08, 0.92 }, { 0.92, 0.92 } }
local fn_P265 -- forward: M.rift_spear.update<uv1>
fn_P265 = function(ctx, projectile, step, enemies, damageFn)
	-- sinkStep: advance the sinking spear; on arrival, strike
	step = math.min(step, projectile.sinkLeft)
	projectile.travel = projectile.travel + step
	projectile.y = projectile.y + projectile.dirY * step
	projectile.x = projectile.x + projectile.dirX * step
	projectile.sinkLeft = projectile.sinkLeft - step
	if projectile.sinkLeft > 1e-09 then
		return
	end
	local hitX, hitY = rift_spear.at(projectile.x, projectile.y, projectile.dirX, projectile.dirY, 0, projectile.tip or rift_spear.TIP, rift_spear.texel(projectile))
	projectile.hitY = hitY
	projectile.hitX = hitX
	projectile.dur = projectile.t + (projectile.impact or rift_spear.IMPACT)
	projectile.endT = projectile.t
	projectile.state = "impact"
	if projectile.target and ctx.entityGroundPoint then
		local ok, gx, gy = pcall(ctx.entityGroundPoint, ctx, projectile.target)
		if ok and gx then
			projectile.groundY = gy
			projectile.groundX = gx
		end
	end
	projectile.struck = require("src.game.unit_abilities").rift_arsenal.strike(ctx, projectile, enemies, damageFn)
end
rift_spear.cellsOf = function(imageData)
	local rows = {}
	for frame = 1, math.floor(imageData:getWidth() / rift_spear.FW) do
		local cells = {}
		for py = 0, rift_spear.FW - 1 do
			for px = 0, rift_spear.FW - 1 do
				local _, _, _, a = imageData:getPixel((frame - 1) * rift_spear.FW + px, py)
				if a > 0 then
					cells[#cells + 1] = { px, py }
				end
			end
		end
		rows[frame] = cells
	end
	return rows
end
rift_spear.useSheet = function(key, imageData)
	sheetCache[key or rift_spear.SHEET] = rift_spear.cellsOf(imageData)
	geoCache[key or rift_spear.SHEET] = nil
end
rift_spear.cells = function(sheetPath)
	if not sheetPath then
		sheetPath = rift_spear.SHEET
	end
	local cached = sheetCache[sheetPath]
	if cached == nil then
		local ok, data = pcall(function()
			return love.image.newImageData(sheetPath)
		end)
		local cells = false
		if ok and data then
			cells = rift_spear.cellsOf(data) or false
		end
		sheetCache[sheetPath] = cells
	end
	return sheetCache[sheetPath] or nil
end
rift_spear.geometry = function(sheet)
	if not sheet then
		sheet = rift_spear.SHEET
	end
	local cached = geoCache[sheet]
	if cached then
		return cached
	end
	local all = rift_spear.cells(sheet)
	if not all or not all[1] then
		return nil
	end
	local boxes = {}
	for fi, frameCells in ipairs(all) do
		local minX, maxX, minY, maxY = 99, -1, 99, -1
		for _, cell in ipairs(frameCells) do
			minX = math.min(minX, cell[1])
			maxX = math.max(maxX, cell[1])
			minY = math.min(minY, cell[2])
			maxY = math.max(maxY, cell[2])
		end
		if maxX < 0 then
			minX, maxX, minY, maxY = 16, 15, 16, 15
		end
		boxes[fi] = { x0 = minX, x1 = maxX, y0 = minY, y1 = maxY }
	end
	local last = boxes[#boxes]
	local geo = {}
	geo.frames = #boxes
	geo.boxes = boxes
	geo.pivotX = (last.x0 + last.x1 + 1) * 0.5
	geo.pivotY = (last.y0 + last.y1 + 1) * 0.5
	geo.tail = geo.pivotY - last.y0
	geo.tip = (last.y1 + 1) - geo.pivotY
	geoCache[sheet] = geo
	return geo
end
rift_spear.extent = function(sheet)
	local geo = rift_spear.geometry(sheet)
	if not geo then
		return rift_spear.TIP, rift_spear.TAIL
	end
	return geo.tip, geo.tail
end
rift_spear.texel = function(projectile, density)
	return local_31.texel({ pixel = projectile.pixel }, 0, density)
end
rift_spear.at = function(x, y, dirX, dirY, a, b, scale)
	return x + (a * dirY + b * dirX) * scale, y + (b * dirY - a * dirX) * scale
end
rift_spear.rotation = function(dx, dy)
	return math.atan2(dy, dx) - math.pi / 2
end
rift_spear.spawn = function(ctx, owner, target, atk, x, y, dx, dy, mul, shot, opts)
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist < 1e-06 then
		dx = 0
		dy = 1
		dist = 1
	end
	opts = opts or {}
	local projectile = { travel = 0, state = "flight", t = 0, lastUpdateT = 0, holdSpawnPosition = true, kind = "rift_spear" }
	projectile.x = x
	projectile.y = y
	projectile.sx = x
	projectile.sy = y
	projectile.dirX = dx / dist
	projectile.dirY = dy / dist
	projectile.speed = rift_spear.SPEED
	projectile.range = rift_spear.RANGE
	projectile.dur = rift_spear.RANGE / rift_spear.SPEED + rift_spear.FADE
	projectile.owner = owner
	projectile.target = target
	projectile.atk = atk
	projectile.mul = mul or 1.8
	projectile.shot = shot or 1
	projectile.pixel = opts.pixel or math.max(1, math.floor(local_24.drawSize(ctx) / 32 + 0.5))
	projectile.sheet = opts.sheet or rift_spear.SHEET
	projectile.style = opts.style
	projectile.chainCast = opts.chainCast or false
	projectile.awakeningCast = opts.awakeningCast
	projectile.impact = opts.impact or rift_spear.IMPACT
	local geo = rift_spear.geometry(projectile.sheet)
	projectile.frame = (geo and geo.frames) or rift_spear.FRAME
	projectile.pivotY = (geo and geo.pivotY) or rift_spear.PIVOT_Y
	projectile.pivotX = (geo and geo.pivotX) or rift_spear.PIVOT_X
	local tip, tail = rift_spear.extent(projectile.sheet)
	projectile.tail = tail
	projectile.tip = tip
	ctx.vfx = ctx.vfx or {}
	ctx.vfx[#ctx.vfx + 1] = projectile
	return projectile
end
rift_spear.overlaps = function(projectile, x, y, dirX, dirY, scale, target, cover)
	local all = rift_spear.cells(projectile.sheet)
	local frameCells = all and all[projectile.frame or #all]
	local pivotX = projectile.pivotX or rift_spear.PIVOT_X
	local pivotY = projectile.pivotY or rift_spear.PIVOT_Y
	if not frameCells or not frameCells[1] then
		local tx, ty = rift_spear.at(x, y, dirX, dirY, 0, projectile.tip or rift_spear.TIP, scale)
		return local_31.touches(target, tx, ty, cover)
	end
	for _, cell in ipairs(frameCells) do
		for _, sample in ipairs(samplePoints) do
			local lx = cell[1] + sample[1] - pivotX
			local ly = cell[2] + sample[2] - pivotY
			local wx, wy = rift_spear.at(x, y, dirX, dirY, lx, ly, scale)
			if local_31.touches(target, wx, wy, cover) then
				return true
			end
		end
	end
	return false
end
rift_spear.contact = function(ctx, projectile, x0, y0, x1, y1, enemies)
	local target = projectile.target
	local abilities = require("src.game.unit_abilities").rift_arsenal
	if not target then
		return nil
	end
	if not abilities.targetable(ctx, projectile.owner, target, enemies) then
		return nil
	end
	local texel = rift_spear.texel(projectile)
	local cover = local_24.targetCover(ctx, target)
	local pad = texel * 17
	local ex0, ex1, ey0, ey1
	if cover then
		ex0 = math.min(cover.ox, cover.ox + cover.qw * cover.ux)
		ex1 = math.max(cover.ox, cover.ox + cover.qw * cover.ux)
		ey0 = math.min(cover.oy, cover.oy + cover.qh * cover.uy)
		ey1 = math.max(cover.oy, cover.oy + cover.qh * cover.uy)
	else
		ex0 = (target.x or 0) - local_31.BODY_R
		ex1 = (target.x or 0) + local_31.BODY_R
		ey0 = (target.y or 0) - local_31.BODY_R
		ey1 = (target.y or 0) + local_31.BODY_R
	end
	if ex1 < math.min(x0, x1) - pad then
		return nil
	end
	if math.max(x0, x1) + pad < ex0 then
		return nil
	end
	if ey1 < math.min(y0, y1) - pad then
		return nil
	end
	if math.max(y0, y1) + pad < ey0 then
		return nil
	end
	local steps = math.max(1, math.ceil(math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)))
	for k = 0, steps do
		local frac = k / steps
		if rift_spear.overlaps(projectile, x0 + (x1 - x0) * frac, y0 + (y1 - y0) * frac, projectile.dirX, projectile.dirY, texel, target, cover) then
			return frac
		end
	end
end
rift_spear.update = function(ctx, projectile, enemies, damageFn)
	if projectile.finished then
		return
	end
	if projectile.holdSpawnPosition then
		projectile.holdSpawnPosition = nil
		projectile.t = 0
		projectile.lastUpdateT = 0
		return
	end
	local dt = math.max(0, (projectile.t or 0) - (projectile.lastUpdateT or 0))
	projectile.lastUpdateT = projectile.t or 0
	if projectile.state == "flight" and dt > 0 and projectile.contactT then
		fn_P265(ctx, projectile, projectile.speed * dt, enemies, damageFn)
	elseif projectile.state == "flight" and dt > 0 then
		local abilities = require("src.game.unit_abilities").rift_arsenal
		if projectile.target then
			if abilities.targetable(ctx, projectile.owner, projectile.target, enemies) then
				local tx, ty = local_24.targetPoint(ctx, projectile.target)
				local dx = tx - projectile.x
				local dy = ty - projectile.y
				local dist = math.sqrt(dx * dx + dy * dy)
				if dist > 1 then
					projectile.dirY = dy / dist
					projectile.dirX = dx / dist
				end
			else
				projectile.target = nil
			end
		end
		local step = math.min(projectile.speed * dt, projectile.range - projectile.travel)
		local oldX = projectile.x
		local oldY = projectile.y
		local newX = oldX + projectile.dirX * step
		local newY = oldY + projectile.dirY * step
		local frac = rift_spear.contact(ctx, projectile, oldX, oldY, newX, newY, enemies)
		if frac then
			projectile.travel = projectile.travel + step * frac
			projectile.y = oldY + (newY - oldY) * frac
			projectile.x = oldX + (newX - oldX) * frac
			projectile.contactT = projectile.t
			projectile.contactY = projectile.y
			projectile.contactX = projectile.x
			projectile.sinkLeft = rift_spear.SINK * rift_spear.texel(projectile)
			projectile.dur = math.max(projectile.dur, projectile.t + projectile.sinkLeft / projectile.speed + (projectile.impact or rift_spear.IMPACT))
			fn_P265(ctx, projectile, projectile.speed * dt * (1 - frac), enemies, damageFn)
		else
			projectile.travel = projectile.travel + step
			projectile.y = newY
			projectile.x = newX
			if projectile.travel >= projectile.range - 1e-09 then
				projectile.dur = projectile.t + rift_spear.FADE
				projectile.endT = projectile.t
				projectile.state = "fade"
			end
		end
	end
	if projectile.state ~= "flight" and (projectile.t or 0) >= projectile.dur - 1e-09 then
		projectile.finished = true
	end
end
end

-- ===== chain_spear =====
do
chain_spear = { CHAIN_X = 8.5, REACH = 180, SHEET = "src/sprites/units/SpearMan/04Legend/02LegendSpearMan_01Projectile.png", BITE = 0.14, ROW = 16.5, CUT = 21, TIP = 26, RETRACT = 0.2, DRAG_SPEED = 300, DRAG_BASE = 0.18, SPEED = 340 }
local geoTable = {}
geoTable.sheet = chain_spear.SHEET
geoTable.chainX = chain_spear.CHAIN_X
geoTable.row = chain_spear.ROW
geoTable.cut = chain_spear.CUT
geoTable.tip = chain_spear.TIP
chain_spear.GEO = geoTable
local local_31 = chain_spear --[[ captured ]]
local geoCache = setmetatable({}, { __mode = "k" })
local local_3 = space_hunter_projectile --[[ captured ]]
local local_24 = spellblade_vortex --[[ captured ]]
local function chainEndLen(projectile)
	local geo = projectile.geo or chain_spear.GEO
	return (geo.cut - geo.chainX) * (projectile.pixel or 2)
end
local function targetOk(unit)
	return unit and unit.alive and not unit.dying and (unit.hp or 1) > 0
end
local function startRetract(projectile)
	local abilities = require("src.game.unit_abilities").chain_spear
	if projectile.target then
		abilities.release(projectile.target, projectile)
	end
	if projectile.stuckX then
		projectile.restY = (projectile.y - projectile.stuckY) + (projectile.footDY or 14)
		projectile.restX = projectile.x - projectile.stuckX
	end
	projectile.retractY = projectile.y
	projectile.retractX = projectile.x
	projectile.stateT = projectile.t
	projectile.state = "retract"
end
local function followTarget(ctx, projectile)
	local tx, ty = local_24.targetPoint(ctx, projectile.target, "idle", 1)
	projectile.y = ty + projectile.stuckY
	projectile.x = tx + projectile.stuckX
end
chain_spear.geometry = function(projectile)
	local spear = projectile and projectile.spear
	if not spear then
		return chain_spear.GEO
	end
	local geo = geoCache[spear]
	if not geo then
		geo = {}
		geo.sheet = spear.sheet or chain_spear.SHEET
		geo.chainX = spear.chainX or chain_spear.CHAIN_X
		geo.row = spear.row or chain_spear.ROW
		geo.cut = spear.cut or chain_spear.CUT
		geo.tip = spear.tip or chain_spear.TIP
		geoCache[spear] = geo
	end
	return geo
end
chain_spear.launch = function(ctx, owner, target, atk, sprite)
	local skill = owner.skill or {}
	local runtime = require("src.game.awakening").runtime(owner)
	local markerColor = runtime.marker or { 174, 207, 214 }
	if not sprite and ctx.getUnitAssetForAlly then
		sprite = ctx.getUnitAssetForAlly(ctx, owner)
	end
	local markerOpts = { cacheKey = "_chainSpearLaunchMarker", exactPixel = true }
	markerOpts.animation = skill.activeAnim or "attack2"
	markerOpts.frame = skill.releaseFrame or 3
	markerOpts.r = markerColor[1]
	markerOpts.g = markerColor[2]
	markerOpts.b = markerColor[3]
	local mx, my = local_3.findAttackMarker(sprite, markerOpts)
	if not mx then
		return nil
	end
	local ox, oy = local_24.spritePoint(ctx, owner, sprite, mx, my, false)
	local tx, ty
	if target then
		tx, ty = local_24.targetPoint(ctx, target)
	else
		local facing = owner.facing or 1
		tx = ox + (facing >= 0 and chain_spear.REACH or -chain_spear.REACH)
		ty = oy
	end
	return chain_spear.spawn(ctx, owner, target, atk, ox, oy, tx, ty, { asset = sprite, x = mx, y = my })
end
chain_spear.spawn = function(ctx, owner, target, atk, hx, hy, aimX, aimY, hand)
	local skill = owner.skill or {}
	local runtime = require("src.game.awakening").runtime(owner)
	local dx = aimX - hx
	local dy = aimY - hy
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist < 1e-06 then
		local facing = owner.facing or 1
		dx = facing >= 0 and 1 or -1
		dy = 0
		dist = 1
	end
	local pixel = math.max(1, math.floor(local_24.drawSize(ctx) / 32 + 0.5))
	local projectile = { state = "flight", stateT = 0, dur = 1, t = 0, lastUpdateT = 0, holdSpawnPosition = true, kind = "chain_spear" }
	projectile.dirX = dx / dist
	projectile.dirY = dy / dist
	projectile.hx = hx
	projectile.hy = hy
	projectile.hand = hand
	projectile.aimX = aimX
	projectile.aimY = aimY
	projectile.owner = owner
	projectile.target = target
	projectile.atk = atk
	projectile.dmgMul = skill.dmgMul or tonumber(runtime.dmgMul) or 1.5
	projectile.pullTo = tonumber(runtime.pullTo) or 55
	projectile.speed = chain_spear.SPEED
	projectile.pixel = pixel
	projectile.geo = chain_spear.geometry(runtime)
	projectile.style = runtime.style
	projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
	projectile.awakeningCast = owner._awakening and owner._awakening.cast
	if runtime.bleedDur then
		local bleed = {}
		bleed.mul = tonumber(runtime.bleedDmgMulPerTick) or 0.1
		bleed.interval = tonumber(runtime.bleedTickInterval) or 0.5
		bleed.dur = tonumber(runtime.bleedDur) or 3
		projectile.bleed = bleed
	end
	local len = chainEndLen(projectile)
	projectile.y = hy + projectile.dirY * len
	projectile.x = hx + projectile.dirX * len
	ctx.vfx = ctx.vfx or {}
	ctx.vfx[#ctx.vfx + 1] = projectile
	return projectile
end
chain_spear.chainEnd = function(projectile)
	local len = chainEndLen(projectile)
	return projectile.x - projectile.dirX * len, projectile.y - projectile.dirY * len
end
chain_spear.update = function(ctx, projectile, enemies, damageFn)
	if projectile.finished then
		return
	end
	if projectile.holdSpawnPosition then
		projectile.holdSpawnPosition = nil
		projectile.t = 0
		projectile.lastUpdateT = 0
		return
	end
	local dt = math.max(0, (projectile.t or 0) - (projectile.lastUpdateT or 0))
	projectile.lastUpdateT = projectile.t or 0
	local abilities = require("src.game.unit_abilities").chain_spear
	local owner = projectile.owner
	projectile.dur = (projectile.t or 0) + 1
	if projectile.hand and targetOk(owner) then
		local hx, hy = local_24.spritePoint(ctx, owner, projectile.hand.asset, projectile.hand.x, projectile.hand.y, false)
		projectile.hy = hy
		projectile.hx = hx
	end
	if projectile.state == "retract" and not abilities.canAct(owner) then
		startRetract(projectile)
	end
	if projectile.state == "flight" then
		if projectile.target then
			if abilities.targetable(ctx, owner, projectile.target, enemies) then
				local aimX, aimY = local_24.targetPoint(ctx, projectile.target)
				projectile.aimY = aimY
				projectile.aimX = aimX
			else
				projectile.lost = true
			end
		else
			projectile.lost = true
		end
		local dx = projectile.aimX - projectile.x
		local dy = projectile.aimY - projectile.y
		local dist = math.sqrt(dx * dx + dy * dy)
		local step = projectile.speed * dt
		if dist > 1e-06 then
			projectile.dirY = dy / dist
			projectile.dirX = dx / dist
		end
		if dist > step + 1e-09 then
			projectile.y = projectile.y + projectile.dirY * step
			projectile.x = projectile.x + projectile.dirX * step
			require("src.game.awakening").pathExtra(ctx, owner, projectile.target, projectile, "S20", "chain_path_atk_pct")
		else
			projectile.y = projectile.aimY
			projectile.x = projectile.aimX
			require("src.game.awakening").pathExtra(ctx, owner, projectile.target, projectile, "S20", "chain_path_atk_pct")
			if projectile.target and not projectile.lost then
				local tx, ty = local_24.targetPoint(ctx, projectile.target, "idle", 1)
				projectile.stuckY = projectile.y - ty
				projectile.stuckX = projectile.x - tx
				local cover = local_24.targetCover(ctx, projectile.target, nil, "idle", 1)
				projectile.footDY = (cover and cover.half) or 14
				projectile.hitT = projectile.t
				projectile.stateT = projectile.t
				projectile.state = "bite"
				projectile.struck = abilities.bite(ctx, projectile, enemies, damageFn)
			else
				startRetract(projectile)
			end
		end
	elseif projectile.state == "bite" then
		if not abilities.targetable(ctx, owner, projectile.target, enemies) then
			startRetract(projectile)
		else
			followTarget(ctx, projectile)
			if chain_spear.BITE - 1e-09 <= projectile.t - projectile.stateT then
				local goalX, goalY = abilities.dragGoal(ctx, projectile, enemies)
				if not goalX then
					startRetract(projectile)
				else
					local target = projectile.target
					projectile.dragged = true
					projectile.progress = 0
					projectile.stateT = projectile.t
					projectile.state = "drag"
					local fromX = target.x or 0
					local fromY = target.y or 0
					projectile.toY = goalY
					projectile.toX = goalX
					projectile.fromY = fromY
					projectile.fromX = fromX
					projectile.dragDur = chain_spear.DRAG_BASE + math.sqrt((goalX - fromX) ^ 2 + (goalY - fromY) ^ 2) / chain_spear.DRAG_SPEED
					abilities.seize(target, projectile, projectile.dragDur)
				end
			end
		end
	elseif projectile.state == "drag" then
		local target = projectile.target
		if not abilities.targetable(ctx, owner, target, enemies) then
			startRetract(projectile)
		else
			local p = math.min(1, (projectile.t - projectile.stateT) / projectile.dragDur)
			local delta = p * p * (3 - 2 * p) - projectile.progress * projectile.progress * (3 - 2 * projectile.progress)
			projectile.progress = p
			target.y = (target.y or 0) + (projectile.toY - projectile.fromY) * delta
			target.x = (target.x or 0) + (projectile.toX - projectile.fromX) * delta
			if target._chainSpearDrag then
				target._chainSpearDrag.t = projectile.t - projectile.stateT
			end
			followTarget(ctx, projectile)
			if p >= 1 then
				startRetract(projectile)
			end
		end
	end
	if projectile.state == "retract" then
		local progress = math.min(1, (projectile.t - projectile.stateT) / chain_spear.RETRACT)
		local len = chainEndLen(projectile)
		local endX = projectile.hx + projectile.dirX * len
		local endY = projectile.hy + projectile.dirY * len
		local eased = progress * progress
		projectile.y = projectile.retractY + (endY - projectile.retractY) * eased
		projectile.x = projectile.retractX + (endX - projectile.retractX) * eased
		if progress >= 1 then
			projectile.finished = true
		end
	end
end
end

-- ===== spectral_rush =====
do
spectral_rush = { AFTER = 0.45, FADE = 0.25, REACH = 200, SPEAR_ROW = 17.5, SHEET = "src/sprites/units/SpearMan/04Legend/02LegendSpearMan_02Skill.png", SPEED = 180, FRAME = 0.1, SINK = 6, BODY_R = 12, ANCHOR_Y = 19.5, ANCHOR_X = 15.5, RETURN_MIN = 0.35, RETURN_SPEED = 170, FLIP = 0.4, DRIFT = 4, TURN = 0.28, CREEP = 18, BRAKE = 330, OVERSHOOT = 100, LAUNCH = 0.15 }
local markerTable = { 45, 43, 42 }
spectral_rush.MARKER = markerTable
local local_32 = spectral_rush --[[ captured ]]
local sheetCache = {}
local local_27 = hollow_arrow --[[ captured ]]
local local_3 = space_hunter_projectile --[[ captured ]]
local local_24 = spellblade_vortex --[[ captured ]]
local function targetOk(unit)
	return unit and unit.alive and not unit.dying and (unit.hp or 1) > 0
end
local function recordHit(ctx, projectile, enemy, enemies, damageFn)
	projectile.struck[enemy] = true
	projectile.distinct = (projectile.distinct or 0) + 1
	local index = #projectile.hits + 1
	local tx, ty = local_24.targetPoint(ctx, enemy)
	local hit = {}
	hit.e = enemy
	hit.t = projectile.t
	hit.x = tx
	hit.y = ty
	hit.wx = projectile.x
	hit.wy = projectile.y
	hit.index = index
	hit.bloom = projectile.base < index
	hit.ex = enemy.x or 0
	hit.ey = enemy.y or 0
	hit.cover = local_24.targetCover(ctx, enemy)
	projectile.hits[index] = hit
	require("src.game.unit_abilities").spectral_rush.strike(ctx, projectile, enemy, index, enemies, damageFn)
	if projectile.limit > index then
		projectile.stop = projectile.travel + spectral_rush.OVERSHOOT
	else
		projectile.stop = math.max(projectile.stop, projectile.travel + spectral_rush.OVERSHOOT)
	end
end
local function startTurn(projectile)
	projectile.turnY = projectile.y
	projectile.turnX = projectile.x
	projectile.turnT = projectile.t
	projectile.stateT = projectile.t
	projectile.state = "turn"
end
local function startReturn(projectile)
	projectile.fromY = projectile.y
	projectile.fromX = projectile.x
	projectile.stateT = projectile.t
	projectile.state = "return"
	if not projectile.flipT then
		projectile.face = -(projectile.face or 1)
		projectile.flipY = projectile.y
		projectile.flipX = projectile.x
		projectile.flipT = projectile.t
	end
	local dist = math.sqrt((projectile.homeX - projectile.x) ^ 2 + (projectile.homeY - projectile.y) ^ 2)
	projectile.retDur = math.max(spectral_rush.RETURN_MIN, dist / spectral_rush.RETURN_SPEED)
	projectile.arriveT = projectile.t + projectile.retDur
end
local function collectCandidates(ctx, projectile, xa, ya, xb, yb, enemies, seen)
	local abilities = require("src.game.unit_abilities").spectral_rush
	local pixel = projectile.pixel or 2
	local regionX0 = math.min(xa, xb) - pixel * 17
	local regionX1 = math.max(xa, xb) + pixel * 17
	local regionY0 = math.min(ya, yb) - pixel * 10
	local regionY1 = math.max(ya, yb) + pixel * 3
	local out = {}
	for _, enemy in ipairs(ctx.enemies or {}) do
		if not seen[enemy] then
			if abilities.targetable(ctx, projectile.owner, enemy, enemies) then
				local cover = local_24.targetCover(ctx, enemy)
				local ex0, ex1, ey0, ey1
				if cover then
					ex0 = math.min(cover.ox, cover.ox + cover.qw * cover.ux)
					ex1 = math.max(cover.ox, cover.ox + cover.qw * cover.ux)
					ey0 = math.min(cover.oy, cover.oy + cover.qh * cover.uy)
					ey1 = math.max(cover.oy, cover.oy + cover.qh * cover.uy)
				else
					ex0 = (enemy.x or 0) - spectral_rush.BODY_R
					ex1 = (enemy.x or 0) + spectral_rush.BODY_R
					ey0 = (enemy.y or 0) - spectral_rush.BODY_R
					ey1 = (enemy.y or 0) + spectral_rush.BODY_R
				end
				if not (regionX0 > ex1 or ex0 > regionX1 or regionY0 > ey1 or ey0 > regionY1) then
					out[#out + 1] = enemy
					out[enemy] = cover or false
				end
			end
		end
	end
	return out
end
local function rushSpeed(projectile)
	local launchSpeed = spectral_rush.SPEED * math.min(1, (projectile.t - projectile.stateT) / spectral_rush.LAUNCH)
	return math.min(launchSpeed, math.max(spectral_rush.CREEP, math.sqrt(spectral_rush.BRAKE * 2 * math.max(0, projectile.stop - projectile.travel))))
end
local function sweepRush(ctx, projectile, toTravel, enemies, damageFn)
	if toTravel - projectile.travel <= 0 then
		return
	end
	local candidates = collectCandidates(ctx, projectile, projectile.x, projectile.y, projectile.sx + projectile.dirX * toTravel, projectile.sy + projectile.dirY * toTravel, enemies, projectile.contacts)
	local sink = spectral_rush.SINK * (projectile.pixel or 2)
	local steps = math.max(1, math.ceil(toTravel - projectile.travel))
	local fromTravel = projectile.travel
	for k = 1, steps do
		local travel = math.min(projectile.stop, fromTravel + (toTravel - fromTravel) * k / steps)
		projectile.y = projectile.sy + projectile.dirY * travel
		projectile.x = projectile.sx + projectile.dirX * travel
		projectile.travel = travel
		for _, enemy in ipairs(candidates) do
			if #projectile.order >= projectile.limit then
				break
			end
			if not projectile.contacts[enemy] then
				if spectral_rush.overlaps(projectile, projectile.x, projectile.y, enemy, candidates[enemy] or nil) then
					projectile.contacts[enemy] = travel
					projectile.order[#projectile.order + 1] = enemy
				end
			end
		end
		for _, enemy in ipairs(projectile.order) do
			if not projectile.struck[enemy] then
				if projectile.contacts[enemy] + sink - 1e-09 <= travel then
					recordHit(ctx, projectile, enemy, enemies, damageFn)
				end
			end
		end
		if travel >= projectile.stop - 1e-09 then
			break
		end
	end
end
local function recordBackHit(ctx, projectile, enemy, enemies, damageFn)
	projectile.backStruck[enemy] = true
	local bloom = false
	if not projectile.struck[enemy] then
		projectile.distinct = (projectile.distinct or 0) + 1
		bloom = projectile.base < projectile.distinct
	else
		for _, hit in ipairs(projectile.hits) do
			if hit.e == enemy then
				bloom = hit.bloom
			end
		end
	end
	local tx, ty = local_24.targetPoint(ctx, enemy)
	local index = #projectile.backHits + 1
	local hit = { back = true }
	hit.e = enemy
	hit.t = projectile.t
	hit.x = tx
	hit.y = ty
	hit.wx = projectile.x
	hit.wy = projectile.y
	hit.index = index
	hit.bloom = bloom
	hit.ex = enemy.x or 0
	hit.ey = enemy.y or 0
	hit.cover = local_24.targetCover(ctx, enemy)
	projectile.backHits[index] = hit
	require("src.game.unit_abilities").spectral_rush.strikeBack(ctx, projectile, enemy, bloom, enemies, damageFn)
end
local function sweepReturn(ctx, projectile, fromX, fromY, toX, toY, enemies, damageFn)
	local dist = math.sqrt((toX - fromX) ^ 2 + (toY - fromY) ^ 2)
	if dist <= 1e-09 then
		return
	end
	local candidates = collectCandidates(ctx, projectile, fromX, fromY, toX, toY, enemies, projectile.backContacts)
	local sink = spectral_rush.SINK * (projectile.pixel or 2)
	local steps = math.max(1, math.ceil(dist))
	local fromTravel = projectile.backTravel
	for k = 1, steps do
		local frac = k / steps
		local px = fromX + (toX - fromX) * frac
		local py = fromY + (toY - fromY) * frac
		local travel = fromTravel + dist * frac
		projectile.backTravel = travel
		for _, enemy in ipairs(candidates) do
			if not projectile.backContacts[enemy] then
				local fresh = not projectile.struck[enemy]
				if not fresh or (projectile.distinct or 0) + (projectile.backFresh or 0) < projectile.limit then
					if spectral_rush.overlaps(projectile, px, py, enemy, candidates[enemy] or nil) then
						projectile.backContacts[enemy] = travel
						projectile.backOrder[#projectile.backOrder + 1] = enemy
						if fresh then
							projectile.backFresh = (projectile.backFresh or 0) + 1
						end
					end
				end
			end
		end
		for _, enemy in ipairs(projectile.backOrder) do
			if not projectile.backStruck[enemy] then
				if projectile.backContacts[enemy] + sink - 1e-09 <= travel then
					if projectile.struck[enemy] then
						projectile.backFresh = projectile.backFresh - 1
					end
					recordBackHit(ctx, projectile, enemy, enemies, damageFn)
				end
			end
		end
	end
end
spectral_rush.cellsOf = function(imageData)
	local rows = {}
	for frame = 1, math.floor(imageData:getWidth() / 32) do
		local cells = {}
		for py = 0, 31 do
			for px = 0, 31 do
				local _, _, _, a = imageData:getPixel((frame - 1) * 32 + px, py)
				if a > 0 then
					cells[#cells + 1] = { px, py }
				end
			end
		end
		rows[frame] = cells
	end
	return rows
end
spectral_rush.useSheet = function(key, imageData)
	sheetCache[key or spectral_rush.SHEET] = spectral_rush.cellsOf(imageData)
end
spectral_rush.cells = function(sheetPath)
	if not sheetPath then
		sheetPath = spectral_rush.SHEET
	end
	local cached = sheetCache[sheetPath]
	if cached == nil then
		local ok, data = pcall(function()
			return love.image.newImageData(sheetPath)
		end)
		local cells = false
		if ok and data then
			cells = spectral_rush.cellsOf(data) or false
		end
		sheetCache[sheetPath] = cells
	end
	return sheetCache[sheetPath] or nil
end
spectral_rush.frame = function(t)
	return math.floor(math.max(0, t or 0) / spectral_rush.FRAME) % 4 + 1
end
spectral_rush.rushTravel = function(t)
	t = math.max(0, t or 0)
	if t < spectral_rush.LAUNCH then
		return spectral_rush.SPEED * t * t / (spectral_rush.LAUNCH * 2)
	end
	return spectral_rush.SPEED * (spectral_rush.LAUNCH * 0.5 + t - spectral_rush.LAUNCH)
end
spectral_rush.cellRect = function(projectile, x, y, cellX, cellY)
	local pixel = projectile.pixel or 2
	local anchorX = projectile.anchorX or spectral_rush.ANCHOR_X
	local anchorY = projectile.anchorY or spectral_rush.ANCHOR_Y
	local face = projectile.face or 1
	local rx
	if face < 0 then
		rx = x + (cellX - anchorX) * pixel
	else
		rx = x + (anchorX - cellX - 1) * pixel
	end
	local ry = y + (cellY - anchorY) * pixel
	return rx, ry, rx + pixel, ry + pixel
end
spectral_rush.aimPoint = function(owner, target, ox, oy)
	local dx, dy = 0, 0
	if target then
		dx = (target.x or 0) - (owner.x or 0)
		dy = (target.y or 0) - (owner.y or 0)
	end
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist < 1e-06 then
		local facing = owner.facing or 1
		dx = facing >= 0 and 1 or -1
		dy = 0
		dist = 1
	end
	return ox + dx / dist * spectral_rush.REACH, oy + dy / dist * spectral_rush.REACH
end
spectral_rush.overlaps = function(projectile, x, y, target, cover)
	local all = spectral_rush.cells(projectile.sheet)
	if not all then
		for _, cx in ipairs({ 6, 12, 18, 24, 27 }) do
			local rx0, ry0, rx1, ry1 = spectral_rush.cellRect(projectile, x, y, cx, 17)
			if local_27.touches(target, (rx0 + rx1) * 0.5, (ry0 + ry1) * 0.5, cover) then
				return true
			end
		end
		return false
	end
	local frameCells = all[spectral_rush.frame(projectile.t)] or all[1]
	for _, cell in ipairs(frameCells) do
		local rx0, ry0, rx1, ry1 = spectral_rush.cellRect(projectile, x, y, cell[1], cell[2])
		if cover then
			if local_27.coverOverlaps(cover, rx0, ry0, rx1, ry1) then
				return true
			end
		elseif local_27.touches(target, (rx0 + rx1) * 0.5, (ry0 + ry1) * 0.5, cover) then
			return true
		end
	end
	return false
end
spectral_rush.marker = function(ctx, owner, sprite)
	local skill = owner.skill or {}
	local runtime = require("src.game.awakening").runtime(owner)
	local markerColor = runtime.marker or spectral_rush.MARKER
	if not sprite and ctx.getUnitAssetForAlly then
		sprite = ctx.getUnitAssetForAlly(ctx, owner)
	end
	if not sprite then
		return nil
	end
	local markerOpts = { cacheKey = "_spectralRushMarker", exactPixel = true }
	markerOpts.animation = skill.activeAnim or "attack2"
	markerOpts.frame = skill.releaseFrame or 4
	markerOpts.r = markerColor[1]
	markerOpts.g = markerColor[2]
	markerOpts.b = markerColor[3]
	return local_3.findAttackMarker(sprite, markerOpts)
end
spectral_rush.launch = function(ctx, owner, target, atk, sprite)
	if not sprite and ctx.getUnitAssetForAlly then
		sprite = ctx.getUnitAssetForAlly(ctx, owner)
	end
	local mx, my = spectral_rush.marker(ctx, owner, sprite)
	if not mx then
		return nil
	end
	local ox, oy = local_24.spritePoint(ctx, owner, sprite, mx, my, false)
	local tx, ty = spectral_rush.aimPoint(owner, target, ox, oy)
	return spectral_rush.spawn(ctx, owner, target, atk, ox, oy, tx, ty, { asset = sprite, x = mx, y = my })
end
spectral_rush.spawn = function(ctx, owner, target, atk, x, y, tx, ty, opts)
	local skill = owner.skill or {}
	local runtime = require("src.game.awakening").runtime(owner)
	local dx = tx - x
	local dy = ty - y
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist < 1e-06 then
		local facing = owner.facing or 1
		dx = facing >= 0 and 1 or -1
		dy = 0
		dist = 1
	end
	local base = tonumber(skill.maxTargets) or tonumber(runtime.maxTargets) or 3
	local projectile = { stateT = 0, travel = 0, state = "rush", backTravel = 0, holdSpawnPosition = true, kind = "spectral_rush", dur = 1, t = 0, lastUpdateT = 0, distinct = 0 }
	projectile.x = x
	projectile.y = y
	projectile.sx = x
	projectile.sy = y
	projectile.homeX = x
	projectile.homeY = y
	projectile.dirX = dx / dist
	projectile.dirY = dy / dist
	if dx < -1e-06 then
		projectile.face = -1
	elseif dx <= 1e-06 then
		local facing = owner.facing or 1
		projectile.face = facing >= 0 and 1 or -1
	else
		projectile.face = 1
	end
	projectile.stop = tonumber(runtime.reach) or spectral_rush.REACH
	projectile.owner = owner
	projectile.target = target
	projectile.atk = atk
	projectile.dmgMul = skill.dmgMul or tonumber(runtime.dmgMul) or 1.3
	projectile.base = base
	projectile.limit = require("src.game.combat").branching_bloom.limit(ctx, owner, base)
	projectile.order = {}
	projectile.contacts = {}
	projectile.struck = {}
	projectile.hits = {}
	projectile.home = opts
	projectile.pixel = math.max(1, math.floor(local_24.drawSize(ctx) / 32 + 0.5))
	projectile.sheet = runtime.sheet or spectral_rush.SHEET
	projectile.style = runtime.style
	projectile.streaks = runtime.streaks
	projectile.anchorX = tonumber(runtime.anchorX)
	projectile.anchorY = tonumber(runtime.anchorY)
	projectile.returnDmgMul = tonumber(runtime.returnDmgMul)
	projectile.turnDur = tonumber(runtime.turn)
	projectile.backOrder = {}
	projectile.backContacts = {}
	projectile.backStruck = {}
	projectile.backHits = {}
	projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
	projectile.awakeningCast = owner._awakening and owner._awakening.cast
	ctx.vfx = ctx.vfx or {}
	ctx.vfx[#ctx.vfx + 1] = projectile
	owner._spectralRushWraith = projectile
	return projectile
end
spectral_rush.update = function(ctx, projectile, enemies, damageFn)
	if projectile.finished then
		return
	end
	if projectile.holdSpawnPosition then
		projectile.holdSpawnPosition = nil
		projectile.t = 0
		projectile.lastUpdateT = 0
		return
	end
	local dt = math.max(0, (projectile.t or 0) - (projectile.lastUpdateT or 0))
	projectile.lastUpdateT = projectile.t or 0
	local abilities = require("src.game.unit_abilities").spectral_rush
	local owner = projectile.owner
	projectile.dur = (projectile.t or 0) + 1
	if projectile.state == "home" then
		if projectile.t - projectile.mergeT >= spectral_rush.AFTER - 1e-09 then
			projectile.finished = true
		end
		return
	end
	if projectile.state == "fade" and not targetOk(owner) then
		projectile.stateT = projectile.t
		projectile.state = "fade"
		abilities.release(owner, projectile)
	end
	if projectile.state == "fade" then
		if projectile.t - projectile.stateT >= spectral_rush.FADE - 1e-09 then
			projectile.finished = true
		end
		return
	end
	if projectile.home then
		local homeX, homeY = local_24.spritePoint(ctx, owner, projectile.home.asset, projectile.home.x, projectile.home.y, false)
		projectile.homeY = homeY
		projectile.homeX = homeX
	end
	if projectile.state == "rush" then
		if not abilities.canAct(owner) then
			projectile.awakeningCancelled = true
			projectile.v = 0
			projectile.stop = projectile.travel
		else
			projectile.v = rushSpeed(projectile)
			sweepRush(ctx, projectile, math.min(projectile.stop, projectile.travel + projectile.v * dt), enemies, damageFn)
		end
		if projectile.travel >= projectile.stop - 1e-09 then
			for _, enemy in ipairs(projectile.order) do
				if not projectile.struck[enemy] then
					if abilities.targetable(ctx, owner, enemy, enemies) then
						recordHit(ctx, projectile, enemy, enemies, damageFn)
					end
				end
			end
			startTurn(projectile)
		end
	end
	if projectile.state == "turn" then
		local p = math.min(1, (projectile.t - projectile.stateT) / (projectile.turnDur or spectral_rush.TURN))
		local ease = 1 - (1 - p) * (1 - p)
		projectile.y = projectile.turnY + projectile.dirY * spectral_rush.DRIFT * ease
		projectile.x = projectile.turnX + projectile.dirX * spectral_rush.DRIFT * ease
		if spectral_rush.FLIP > p and not projectile.flipT then
			projectile.face = -(projectile.face or 1)
			projectile.flipY = projectile.y
			projectile.flipX = projectile.x
			projectile.flipT = projectile.t
		end
		if p >= 1 then
			startReturn(projectile)
		end
	end
	if projectile.state == "return" then
		local p = math.min(1, (projectile.t - projectile.stateT) / projectile.retDur)
		local eased = p * p * (3 - 2 * p)
		local oldX, oldY = projectile.x, projectile.y
		projectile.y = projectile.fromY + (projectile.homeY - projectile.fromY) * eased
		projectile.x = projectile.fromX + (projectile.homeX - projectile.fromX) * eased
		if not abilities.canAct(owner) then
			projectile.awakeningCancelled = true
		end
		if projectile.returnDmgMul and abilities.canAct(owner) then
			sweepReturn(ctx, projectile, oldX, oldY, projectile.x, projectile.y, enemies, damageFn)
		end
		if p >= 1 then
			for _, enemy in ipairs(projectile.backOrder) do
				if not projectile.backStruck[enemy] then
					if abilities.targetable(ctx, owner, enemy, enemies) then
						if projectile.struck[enemy] then
							projectile.backFresh = projectile.backFresh - 1
						end
						recordBackHit(ctx, projectile, enemy, enemies, damageFn)
					end
				end
			end
			projectile.mergeT = projectile.t
			projectile.merged = true
			projectile.state = "home"
			abilities.merged(owner, projectile)
		end
	end
end
end

-- ===== abyssal_ray =====
do
abyssal_ray = { FADE = 0.25, SWING = 0.15, INTERVAL = 0.5, BEAM = 3 }
local stepsTable = { 0.4, 0.4, 0.8, 0.8, 1.2, 1.2 }
abyssal_ray.STEPS = stepsTable
local markerTable = { 214, 182, 241 }
abyssal_ray.MARKER = markerTable
local local_3 = space_hunter_projectile --[[ captured ]]
local local_33 = abyssal_ray --[[ captured ]]
local local_24 = spellblade_vortex --[[ captured ]]
local function copyRayToProjectile(projectile)
	local ray = projectile.rays and projectile.rays[1]
	if not ray then
		return
	end
	projectile.ey = ray.ey
	projectile.ex = ray.ex
	projectile.ty = ray.ty
	projectile.tx = ray.tx
	projectile.target = ray.target
	projectile.swingY = ray.swingY
	projectile.swingX = ray.swingX
	projectile.swingT = ray.swingT
end
abyssal_ray.marker = function(ctx, owner, sprite)
	local skill = owner.skill or {}
	local runtime = require("src.game.awakening").runtime(owner)
	local markerColor = runtime.marker or abyssal_ray.MARKER
	if not sprite and ctx.getUnitAssetForAlly then
		sprite = ctx.getUnitAssetForAlly(ctx, owner)
	end
	if not sprite then
		return nil
	end
	local markerOpts = { cacheKey = "_abyssalRayMarker", exactPixel = true }
	markerOpts.animation = skill.activeAnim or "attack2"
	markerOpts.frame = skill.releaseFrame or 4
	markerOpts.r = markerColor[1]
	markerOpts.g = markerColor[2]
	markerOpts.b = markerColor[3]
	return local_3.findAttackMarker(sprite, markerOpts)
end
abyssal_ray.origin = function(ctx, owner, sprite)
	if not sprite and ctx.getUnitAssetForAlly then
		sprite = ctx.getUnitAssetForAlly(ctx, owner)
	end
	local mx, my = abyssal_ray.marker(ctx, owner, sprite)
	if not mx then
		return nil
	end
	local ox, oy = local_24.spritePoint(ctx, owner, sprite, mx, my, false)
	local scale = math.max(1, math.floor(local_24.drawSize(ctx) / 32 + 0.5))
	local sway = require("src.game.unit_abilities").abyssal_ray.sway(owner, scale)
	return ox + sway, oy
end
abyssal_ray.spawn = function(ctx, owner, target, metric)
	local runtime = require("src.game.awakening").runtime(owner)
	local projectile = { state = "charge", ticks = 0, t = 0, kind = "abyssal_ray" }
	projectile.dur = math.huge
	projectile.owner = owner
	projectile.target = target
	projectile.metric = metric
	projectile.beam = tonumber(runtime.beam) or abyssal_ray.BEAM
	projectile.interval = tonumber(runtime.interval) or abyssal_ray.INTERVAL
	projectile.steps = runtime.steps or abyssal_ray.STEPS
	projectile.beams = math.max(1, tonumber(runtime.beams) or 1)
	projectile.style = runtime.style
	projectile.awakeningVariant = runtime.awakeningVariant
	projectile.awakeningReverse = runtime.awakeningReverse
	projectile.hits = {}
	projectile.rays = {}
	projectile.face = owner.facing or 1
	projectile.windup = tonumber(runtime.windup) or require("src.game.unit_abilities").abyssal_ray.WINDUP
	projectile.pixel = math.max(1, math.floor(local_24.drawSize(ctx) / 32 + 0.5))
	projectile.asset = ctx.getUnitAssetForAlly and ctx.getUnitAssetForAlly(ctx, owner) or nil
	local ox, oy = abyssal_ray.origin(ctx, owner, projectile.asset)
	projectile.oy = oy
	projectile.ox = ox
	if target then
		local tx, ty = local_24.targetPoint(ctx, target)
		projectile.ty = ty
		projectile.tx = tx
	end
	projectile.ey = projectile.ty
	projectile.ex = projectile.tx
	ctx.vfx = ctx.vfx or {}
	ctx.vfx[#ctx.vfx + 1] = projectile
	return projectile
end
abyssal_ray.release = function(ctx, projectile, targets, atk)
	if projectile.finished or projectile.state ~= "charge" then
		return false
	end
	local owner = projectile.owner
	local list
	if targets and targets[1] ~= nil then
		list = targets
	elseif targets and targets.x then
		list = { targets }
	else
		list = {}
	end
	projectile.atk = atk
	projectile.releaseT = projectile.t or 0
	projectile.state = "beam"
	projectile.face = owner.facing or projectile.face or 1
	projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
	projectile.awakeningCast = owner._awakening and owner._awakening.cast
	local ox, oy = abyssal_ray.origin(ctx, owner, projectile.asset)
	if ox then
		projectile.oy = oy
		projectile.ox = ox
	end
	projectile.rays = {}
	for i = 1, projectile.beams do
		local ray = {}
		ray.index = i
		ray.target = list[i]
		if ray.target then
			local tx, ty = local_24.targetPoint(ctx, ray.target)
			ray.ty = ty
			ray.tx = tx
		elseif i == 1 and projectile.ox then
			ray.tx = projectile.ox + projectile.face * 120
			ray.ty = projectile.oy
		end
		ray.ey = ray.ty
		ray.ex = ray.tx
		projectile.rays[i] = ray
	end
	copyRayToProjectile(projectile)
	return true
end
abyssal_ray.stop = function(projectile)
	if projectile.finished then
		return
	end
	if projectile.state == "charge" then
		projectile.finished = true
		return
	end
	if projectile.state ~= "beam" then
		return
	end
	projectile.endT = projectile.t or 0
	projectile.state = "fade"
	projectile.cut = (projectile.t or 0) - (projectile.releaseT or 0) < projectile.beam - 1e-06
	projectile.dur = projectile.endT + abyssal_ray.FADE
end
abyssal_ray.beamTime = function(projectile)
	if not projectile.releaseT then
		return nil
	end
	return (projectile.t or 0) - projectile.releaseT
end
abyssal_ray.update = function(ctx, projectile, enemies, damageFn)
	if projectile.finished then
		return
	end
	local owner = projectile.owner
	local abilities = require("src.game.unit_abilities").abyssal_ray
	if projectile.state == "fade" then
		if (projectile.t or 0) - (projectile.endT or 0) >= abyssal_ray.FADE then
			projectile.finished = true
		end
		return
	end
	if not abilities.holding(owner, projectile) then
		abyssal_ray.stop(projectile)
		return
	end
	local ox, oy = abyssal_ray.origin(ctx, owner, projectile.asset)
	if ox then
		projectile.oy = oy
		projectile.ox = ox
	end
	if projectile.state ~= "beam" then
		return
	end
	projectile.face = owner.facing or projectile.face
	local counts = {}
	local anyTarget = false
	for _, ray in ipairs(projectile.rays) do
		if ray.target then
			if not abilities.targetable(ctx, owner, ray.target, enemies) then
				ray.target = nil
			end
		end
		if ray.target then
			counts[ray.target] = (counts[ray.target] or 0) + 1
		end
	end
	for _, ray in ipairs(projectile.rays) do
		if not ray.target then
			local picked = abilities.pick(ctx, owner, enemies, projectile.metric, counts)
			if picked then
				if ray.ex then
					ray.swingY = ray.ey
					ray.swingX = ray.ex
					ray.swingT = projectile.t
				end
				counts[picked] = (counts[picked] or 0) + 1
				anyTarget = true
				ray.target = picked
			end
		end
	end
	if anyTarget and projectile.rays[1] and projectile.rays[1].target then
		projectile.face = abilities.face(owner, projectile.rays[1].target)
		owner.facing = projectile.face
	end
	for _, ray in ipairs(projectile.rays) do
		if ray.target then
			local tx, ty = local_24.targetPoint(ctx, ray.target)
			ray.ty = ty
			ray.tx = tx
		elseif not ray.tx then
			if projectile.ox then
				ray.ty = projectile.oy
				ray.tx = projectile.ox + projectile.face * 120
			end
		end
		local swingP
		if ray.swingT then
			swingP = math.min(1, ((projectile.t or 0) - ray.swingT) / abyssal_ray.SWING)
		else
			swingP = 1
		end
		if swingP >= 1 or not ray.swingX then
			ray.ey = ray.ty
			ray.ex = ray.tx
		else
			local eased = swingP * swingP * (3 - 2 * swingP)
			ray.ey = ray.swingY + (ray.ty - ray.swingY) * eased
			ray.ex = ray.swingX + (ray.tx - ray.swingX) * eased
		end
	end
	copyRayToProjectile(projectile)
	local beamT = abyssal_ray.beamTime(projectile)
	while true do
		if projectile.ticks >= #projectile.steps then
			break
		end
		if (projectile.ticks + 1) * projectile.interval - 1e-06 > beamT then
			break
		end
		projectile.ticks = projectile.ticks + 1
		local stepMul = projectile.steps[projectile.ticks]
		local byTarget = {}
		local ordered = {}
		for i, ray in ipairs(projectile.rays) do
			local key = ray.target or ray
			local entry = byTarget[key]
			if not entry then
				entry = { mul = 0, count = 0 }
				entry.t = projectile.releaseT + projectile.ticks * projectile.interval
				entry.index = projectile.ticks
				entry.rays = {}
				entry.x = ray.tx
				entry.y = ray.ty
				ordered[#ordered + 1] = { h = entry, e = ray.target }
				byTarget[key] = entry
			end
			entry.rays[#entry.rays + 1] = i
			entry.count = entry.count + 1
			entry.mul = entry.mul + stepMul
		end
		for _, h in ipairs(ordered) do
			if h.e then
				if abilities.strike(ctx, projectile, h.e, h.h.mul, enemies, damageFn) then
					h.h.e = h.e
				end
			end
			projectile.hits[#projectile.hits + 1] = h.h
		end
	end
	if projectile.beam - 1e-06 <= beamT then
		abyssal_ray.stop(projectile)
	end
end
end

-- ===== life_siphon =====
do
life_siphon = { FADE = 0.3, FRAME = 0.08, JOIN_SPEED = 190, HEAL_SPEED = 210, SEEK_SPEED = 150, FORM = 0.35, BURST = 0.4, FRAMES = 4, ANCHOR_X = 10.5, ANCHOR_Y = 8.5, SHEET = "src/sprites/units/Mage/04Legend/02LegendMage_02Skill.png", SPEED = 240 }
local hoverTable = { x = -15, y = -30 }
life_siphon.HOVER = hoverTable
local hover1 = { x = -15, y = -30 }
local hover2 = { x = -4, y = -42 }
local hoversTable = {}
hoversTable[1] = hover1
hoversTable[2] = hover2
life_siphon.HOVERS = hoversTable
local markerTable = { 70, 204, 94 }
life_siphon.MARKER = markerTable
local local_3 = space_hunter_projectile --[[ captured ]]
local local_34 = life_siphon --[[ captured ]]
local local_24 = spellblade_vortex --[[ captured ]]
local sheetCache = {}
local local_27 = hollow_arrow --[[ captured ]]
local function runtimeOf(owner)
	return require("src.game.awakening").runtime(owner)
end
local function resolveHit(ctx, projectile, enemies, damageFn, hitX, hitY)
	local abilities = require("src.game.unit_abilities").life_siphon
	projectile.hitY = hitY
	projectile.hitX = hitX
	projectile.hitT = projectile.t
	if projectile.target and not projectile.lost then
		local dealt = abilities.strike(ctx, projectile, projectile.target, enemies, damageFn)
		projectile.amount = dealt * (tonumber(runtimeOf(projectile.owner).drainRatio) or 0.5)
		if projectile.amount > 0 then
			if abilities.standing(projectile.owner) then
				projectile.orb = life_siphon.orb(ctx, projectile.owner, projectile.amount, hitX, hitY)
			end
		end
	end
	if projectile.gone then
		projectile.dur = projectile.t + life_siphon.BURST
		projectile.state = "burst"
	else
		projectile.passT = projectile.t
		projectile.state = "pass"
		if (projectile.overshoot or 0) > 0 then
			projectile.goneT = projectile.t
			projectile.state = "gone"
		end
	end
end
local function orbActive(orb)
	return orb and not orb.finished and not orb.host and (orb.state == "form" or orb.state == "seek" or orb.state == "hover")
end
local function setOrbState(orb, state)
	orb.fromY = orb.y
	orb.fromX = orb.x
	orb.stateT = orb.t or 0
	orb.state = state
end
local function moveToward(orb, tx, ty, speed, dt)
	local dx = tx - orb.x
	local dy = ty - orb.y
	local dist = math.sqrt(dx * dx + dy * dy)
	local step = speed * math.min(1, ((orb.t or 0) - (orb.stateT or 0)) / 0.25 + 0.25)
	if dist > step + 1e-06 then
		orb.y = orb.y + dy / dist * step
		orb.x = orb.x + dx / dist * step
		return false
	end
	orb.y = ty
	orb.x = tx
	return true
end
local function pendingHeals(ctx, owner)
	local totals = {}
	for _, fx in ipairs(ctx.vfx or {}) do
		if fx ~= owner then
			if fx.kind == "life_orb" and fx.finished and fx.state ~= "heal" and fx.ally then
				totals[fx.ally] = (totals[fx.ally] or 0) + (fx.amount or 0)
			end
		end
	end
	return totals
end
life_siphon.marker = function(ctx, owner, sprite)
	local skill = owner.skill or {}
	local runtime = runtimeOf(owner)
	local markerColor = runtime.marker or life_siphon.MARKER
	if not sprite and ctx.getUnitAssetForAlly then
		sprite = ctx.getUnitAssetForAlly(ctx, owner)
	end
	if not sprite then
		return nil
	end
	local markerOpts = { cacheKey = "_lifeSiphonMarker", exactPixel = true }
	markerOpts.animation = skill.activeAnim or "attack"
	markerOpts.frame = skill.releaseFrame or 5
	markerOpts.r = markerColor[1]
	markerOpts.g = markerColor[2]
	markerOpts.b = markerColor[3]
	return local_3.findAttackMarker(sprite, markerOpts)
end
life_siphon.origin = function(ctx, owner, sprite)
	if not sprite and ctx.getUnitAssetForAlly then
		sprite = ctx.getUnitAssetForAlly(ctx, owner)
	end
	local mx, my = life_siphon.marker(ctx, owner, sprite)
	if not mx then
		return nil
	end
	return local_24.spritePoint(ctx, owner, sprite, mx, my, false)
end
life_siphon.frame = function(t, frames)
	return math.floor(math.max(0, t or 0) / life_siphon.FRAME) % (frames or life_siphon.FRAMES) + 1
end
life_siphon.cellsOf = function(imageData, frames)
	local rows = {}
	for frame = 1, frames or life_siphon.FRAMES do
		local cells = {}
		for py = 0, 15 do
			for px = 0, 15 do
				local _, _, _, a = imageData:getPixel((frame - 1) * 16 + px, py)
				if a > 0 then
					cells[#cells + 1] = { px, py }
				end
			end
		end
		rows[frame] = cells
	end
	return rows
end
life_siphon.useSheet = function(key, imageData, frames)
	sheetCache[key] = life_siphon.cellsOf(imageData, frames)
end
life_siphon.cells = function(key, frames)
	local cached = sheetCache[key]
	if cached == nil then
		local ok, data = pcall(function()
			return love.image.newImageData(key)
		end)
		local cells = false
		if ok and data then
			cells = life_siphon.cellsOf(data, frames) or false
		end
		sheetCache[key] = cells
	end
	return sheetCache[key] or nil
end
life_siphon.touches = function(ctx, orb, target)
	local cover = local_24.targetCover(ctx, target)
	local all = cover and life_siphon.cells(orb.sheet, orb.frames)
	if not all then
		return false
	end
	local pixel = orb.pixel or 2
	local face = orb.face or 1
	local anchorX = orb.anchorX or life_siphon.ANCHOR_X
	local anchorY = orb.anchorY or life_siphon.ANCHOR_Y
	local frameCells = all[life_siphon.frame((orb.t or 0) - (orb.releaseT or 0), orb.frames)] or all[1]
	for _, cell in ipairs(frameCells) do
		local rx
		if face >= 0 then
			rx = orb.x + (anchorX - cell[1] - 1) * pixel
		else
			rx = orb.x + (cell[1] - anchorX) * pixel
		end
		local ry = orb.y + (cell[2] - anchorY) * pixel
		if local_27.coverOverlaps(cover, rx, ry, rx + pixel, ry + pixel) then
			return true
		end
	end
	return false
end
life_siphon.spawn = function(ctx, owner, target)
	local runtime = runtimeOf(owner)
	local projectile = { state = "charge", kind = "life_siphon", t = 0, bend = 0 }
	projectile.dur = math.huge
	projectile.owner = owner
	projectile.target = target
	projectile.face = owner.facing or 1
	projectile.pixel = math.max(1, math.floor(local_24.drawSize(ctx) / 32 + 0.5))
	projectile.sheet = runtime.sheet or life_siphon.SHEET
	projectile.anchorX = tonumber(runtime.anchorX)
	projectile.anchorY = tonumber(runtime.anchorY)
	projectile.frames = tonumber(runtime.frames) or life_siphon.FRAMES
	projectile.gone = tonumber(runtime.gone)
	projectile.pixelHit = runtime.pixelHit ~= false
	projectile.overshoot = tonumber(runtime.overshoot) or 0
	projectile.sink = tonumber(runtime.sink) or 0
	projectile.style = runtime.style
	projectile.asset = ctx.getUnitAssetForAlly and ctx.getUnitAssetForAlly(ctx, owner) or nil
	local x, y = life_siphon.origin(ctx, owner, projectile.asset)
	projectile.y = y
	projectile.x = x
	ctx.vfx = ctx.vfx or {}
	ctx.vfx[#ctx.vfx + 1] = projectile
	return projectile
end
life_siphon.release = function(ctx, projectile, target, atk, bend)
	if projectile.finished or projectile.state ~= "charge" then
		return false
	end
	local owner = projectile.owner
	local runtime = runtimeOf(owner)
	projectile.bend = bend or 0
	projectile.atk = atk
	projectile.target = target
	projectile.releaseT = projectile.t or 0
	projectile.state = "fly"
	projectile.dmgMul = (owner.skill and owner.skill.dmgMul) or tonumber(runtime.dmgMul) or 1.6
	projectile.chainCast = require("src.game.combat").chain_casting.capture(owner)
	projectile.awakeningCast = owner._awakening and owner._awakening.cast
	local x, y = life_siphon.origin(ctx, owner, projectile.asset)
	if x then
		projectile.y = y
		projectile.x = x
	end
	if not projectile.x then
		projectile.y = (owner.y or 0) - 16
		projectile.x = owner.x or 0
	end
	projectile.sy = projectile.y
	projectile.sx = projectile.x
	projectile.face = owner.facing or projectile.face or 1
	if target then
		local tx, ty = local_24.targetPoint(ctx, target)
		projectile.ty = ty
		projectile.tx = tx
	else
		projectile.ty = projectile.y
		projectile.tx = projectile.x + projectile.face * 260
		projectile.lost = true
	end
	projectile.d0 = math.max(1, math.sqrt((projectile.tx - projectile.x) ^ 2 + (projectile.ty - projectile.y) ^ 2))
	return true
end
life_siphon.launch = function(ctx, owner, target, atk, sprite, bend)
	local host = life_siphon.spawn(ctx, owner, target)
	host.asset = sprite or host.asset
	if not host.x then
		local ox, oy = life_siphon.origin(ctx, owner, host.asset)
		host.y = oy
		host.x = ox
	end
	life_siphon.release(ctx, host, target, atk, bend)
	return host
end
life_siphon.update = function(ctx, projectile, enemies, damageFn)
	if projectile.finished then
		return
	end
	local abilities = require("src.game.unit_abilities").life_siphon
	if projectile.state == "charge" then
		local x, y = life_siphon.origin(ctx, projectile.owner, projectile.asset)
		if x then
			projectile.y = y
			projectile.x = x
		end
		return
	end
	if projectile.state == "burst" then
		if (projectile.t or 0) - (projectile.hitT or 0) >= life_siphon.BURST then
			projectile.finished = true
		end
		return
	end
	if projectile.state == "gone" then
		if (projectile.t or 0) - (projectile.goneT or 0) >= (projectile.gone or 2) * life_siphon.FRAME then
			projectile.finished = true
		end
		return
	end
	local dt = math.max(0, (projectile.t or 0) - (projectile.lastT or projectile.releaseT or 0))
	projectile.lastT = projectile.t
	local stepBase = life_siphon.SPEED * dt
	if projectile.state == "pass" then
		local step = math.min(stepBase, (projectile.overshoot or 0) - (projectile.passed or 0))
		projectile.x = projectile.x + (projectile.dirX or projectile.face) * step
		projectile.y = projectile.y + (projectile.dirY or 0) * step
		projectile.passed = (projectile.passed or 0) + step
		if projectile.passed >= (projectile.overshoot or 0) - 1e-06 then
			projectile.dur = projectile.t + (projectile.gone or 2) * life_siphon.FRAME
			projectile.goneT = projectile.t
			projectile.state = "gone"
		end
		return
	end
	if projectile.sinkLeft then
		local step = math.min(stepBase, projectile.sinkLeft)
		projectile.x = projectile.x + (projectile.dirX or projectile.face) * step
		projectile.y = projectile.y + (projectile.dirY or 0) * step
		projectile.sinkLeft = projectile.sinkLeft - step
		if projectile.sinkLeft <= 1e-06 then
			projectile.sinkLeft = nil
			resolveHit(ctx, projectile, enemies, damageFn, projectile.x, projectile.y)
		end
		return
	end
	if projectile.target then
		if abilities.targetable(ctx, projectile.owner, projectile.target, enemies) then
			local tx, ty = local_24.targetPoint(ctx, projectile.target)
			projectile.ty = ty
			projectile.tx = tx
		else
			projectile.target = nil
			projectile.lost = true
		end
	end
	local dx = projectile.tx - projectile.x
	local dy = projectile.ty - projectile.y
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist > stepBase + 1e-06 then
		local ndx = dx / dist
		local ndy = dy / dist
		local bendAmt = (projectile.bend or 0) * math.min(1, dist / (projectile.d0 or dist)) ^ 1.5
		local dirX = ndx - ndy * bendAmt
		local dirY = ndy + ndx * bendAmt
		local len = math.sqrt(dirX * dirX + dirY * dirY)
		projectile.dirY = dirY / len
		projectile.dirX = dirX / len
		if math.abs(projectile.dirX) > 0.001 then
			projectile.face = projectile.dirX >= 0 and 1 or -1
		end
		projectile.y = projectile.y + projectile.dirY * stepBase
		projectile.x = projectile.x + projectile.dirX * stepBase
	else
		projectile.y = projectile.ty
		projectile.x = projectile.tx
		resolveHit(ctx, projectile, enemies, damageFn, projectile.tx, projectile.ty)
		return
	end
	if projectile.pixelHit and projectile.target and not projectile.lost then
		if life_siphon.touches(ctx, projectile, projectile.target) then
			projectile.contactT = projectile.t
			projectile.contactY = projectile.y
			projectile.contactX = projectile.x
			projectile.sinkLeft = (projectile.sink or 0) * (projectile.pixel or 2)
			if projectile.sinkLeft <= 1e-06 then
				projectile.sinkLeft = nil
				resolveHit(ctx, projectile, enemies, damageFn, projectile.x, projectile.y)
			end
		end
	end
end
life_siphon.hoverPoint = function(owner, slot)
	local facing = owner.facing or 1
	local runtime = runtimeOf(owner)
	local hover = (runtime.hovers or life_siphon.HOVERS)[slot or 1] or life_siphon.HOVER
	local lift = 0
	if require("src.game.combat").wooden_watchtower.mounted(owner) then
		lift = owner._watchtowerSeatLift or 0
	end
	return (owner.x or 0) + hover.x * facing, (owner.y or 0) + hover.y - lift
end
life_siphon.orbsOf = function(owner)
	local out = {}
	for _, orb in ipairs(owner._lifeOrbs or {}) do
		if orbActive(orb) then
			out[#out + 1] = orb
		end
	end
	owner._lifeOrb = out[1]
	owner._lifeOrbs = out
	return out
end
life_siphon.orb = function(ctx, owner, amount, x, y)
	local runtime = runtimeOf(owner)
	local orbs = life_siphon.orbsOf(owner)
	local orb = { t = 0, stateT = 0, state = "form", bornT = 0, kind = "life_orb" }
	orb.dur = math.huge
	orb.owner = owner
	orb.awakeningATK = owner.dmg or 0
	orb.amount = amount
	orb.x = x
	orb.y = y
	orb.fromX = x
	orb.fromY = y
	orb.life = tonumber(runtime.orbLife) or 10
	orb.below = tonumber(runtime.healBelow) or 0.7
	orb.style = runtime.style
	orb.pixel = math.max(1, math.floor(local_24.drawSize(ctx) / 32 + 0.5))
	if #orbs >= math.max(1, tonumber(runtime.maxOrbs) or 1) then
		local oldest = nil
		for _, o in ipairs(orbs) do
			if not oldest or (o.t - o.bornT) > (oldest.t - oldest.bornT) then
				oldest = o
			end
		end
		orb.host = oldest
	else
		local taken = {}
		for _, o in ipairs(orbs) do
			taken[o.slot or 1] = true
		end
		orb.slot = 1
		while taken[orb.slot] do
			orb.slot = orb.slot + 1
		end
		orbs[#orbs + 1] = orb
		owner._lifeOrb = orbs[1]
		owner._lifeOrbs = orbs
	end
	ctx.vfx = ctx.vfx or {}
	ctx.vfx[#ctx.vfx + 1] = orb
	return orb
end
life_siphon.updateOrb = function(ctx, orb)
	if orb.finished then
		return
	end
	local abilities = require("src.game.unit_abilities").life_siphon
	local dt = math.max(0, (orb.t or 0) - (orb.lastT or 0))
	orb.lastT = orb.t
	local age = (orb.t or 0) - (orb.stateT or 0)
	if orb.state == "burst" or orb.state == "expire" then
		local limit = orb.state == "burst" and life_siphon.BURST or life_siphon.FADE
		if limit <= age then
			orb.finished = true
		end
		return
	end
	if not abilities.standing(orb.owner) then
		orb.ally = nil
		orb.host = nil
		setOrbState(orb, "expire")
		orb.dur = orb.t + life_siphon.FADE
		life_siphon.orbsOf(orb.owner)
		return
	end
	if orb.state == "form" and age < life_siphon.FORM then
		return
	end
	if orb.host then
		local host = orb.host
		if not orbActive(host) then
			orb.host = nil
			local orbs = life_siphon.orbsOf(orb.owner)
			if #orbs >= math.max(1, tonumber(runtimeOf(orb.owner).maxOrbs) or 1) then
				orb.slot = (orbs[1] and orbs[1].slot == 1) and 2 or 1
				orbs[#orbs + 1] = orb
				orb.owner._lifeOrb = orbs[1]
				orb.owner._lifeOrbs = orbs
			else
				orb.host = orbs[1]
			end
			if orb.host then
				return
			end
		else
			if orb.state ~= "join" then
				setOrbState(orb, "join")
			end
			if moveToward(orb, host.x, host.y, life_siphon.JOIN_SPEED, dt) then
				host.amount = host.amount + orb.amount
				host.joinT = host.t
				host.bornT = host.t
				orb.finished = true
			end
			return
		end
	end
	local pending = pendingHeals(ctx, orb.owner)
	if orb.state == "heal" then
		if not abilities.healable(orb.ally) or not abilities.woundedEnough(orb.ally, orb.below, pending) or require("src.game.unit_abilities").dimensional_duel.separated(ctx, orb.owner, orb.ally) then
			orb.ally = abilities.wounded(ctx, orb.below, pending, orb.owner)
		end
		if not orb.ally then
			setOrbState(orb, "seek")
		else
			local tx, ty = local_24.targetPoint(ctx, orb.ally)
			if moveToward(orb, tx, ty, life_siphon.HEAL_SPEED, dt) then
				orb.healed = abilities.heal(ctx, orb, orb.ally)
				orb.dur = orb.t + life_siphon.BURST
				orb.healT = orb.t
				setOrbState(orb, "burst")
				life_siphon.orbsOf(orb.owner)
			end
			return
		end
	end
	local ally = abilities.wounded(ctx, orb.below, pending, orb.owner)
	if ally then
		orb.ally = ally
		setOrbState(orb, "heal")
		life_siphon.orbsOf(orb.owner)
		return
	end
	if orb.life <= (orb.t or 0) - (orb.bornT or 0) then
		setOrbState(orb, "expire")
		orb.dur = orb.t + life_siphon.FADE
		life_siphon.orbsOf(orb.owner)
		return
	end
	local hx, hy = life_siphon.hoverPoint(orb.owner, orb.slot)
	if orb.state == "form" then
		setOrbState(orb, "seek")
	end
	if orb.state == "seek" then
		if moveToward(orb, hx, hy, life_siphon.SEEK_SPEED, dt) then
			setOrbState(orb, "hover")
		end
		return
	end
	if orb.state == "hover" then
		local dx = hx - orb.x
		local dy = hy - orb.y
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist > 1e-06 then
			local step = math.min(1, dt * 6)
			orb.y = orb.y + dy * step
			orb.x = orb.x + dx * step
		end
	end
end
end

-- ===== moon_bolt =====
do
moon_bolt = { FADE = 0.2, FRAME = 5, BURST = 0.45, TRAIL = 0.3, SPEED = 240 }
local markerTable = { 247, 247, 247 }
moon_bolt.MARKER = markerTable
local burstsTable = { queen = 0.6 }
moon_bolt.BURSTS = burstsTable
local unitMap = { ["월광사제 (Moon Priestess)"] = "priestess", ["Moon Priestess"] = "priestess", ["월광사제"] = "priestess", ["초승달 여왕 (Crescent Queen)"] = "queen", ["Crescent Queen"] = "queen", ["초승달 여왕"] = "queen" }
local local_35 = moon_bolt --[[ captured ]]
local local_3 = space_hunter_projectile --[[ captured ]]
local local_24 = spellblade_vortex --[[ captured ]]
local function enemyAlive(ctx, owner, enemy, pred)
	if enemy == nil then
		return false
	end
	if not enemy.alive then
		return enemy.alive
	end
	if enemy.dying then
		return false
	end
	if (enemy.hp or 0) <= 0 then
		return false
	end
	if not pred then
		return true
	end
	return pred(enemy, owner, ctx)
end
local function finishHit(projectile, state)
	projectile.hitY = projectile.y
	projectile.hitX = projectile.x
	projectile.endT = projectile.t or 0
	projectile.state = state
	local hit = projectile.hit
	projectile.hit = nil
	if state ~= "burst" and hit then
		hit(projectile.target)
	end
end
moon_bolt.unitOf = function(unit)
	if not unit or unit.sym ~= "H" then
		return nil
	end
	return unitMap[unit.subclass] or unitMap[unit.subclassName] or unitMap[unit.subclassKey]
end
moon_bolt.matches = function(unit)
	return moon_bolt.unitOf(unit) ~= nil
end
moon_bolt.marker = function(sprite)
	local markerOpts = { cacheKey = "_moonBoltMarker", animation = "attack", exactPixel = true }
	markerOpts.frame = moon_bolt.FRAME
	markerOpts.r = moon_bolt.MARKER[1]
	markerOpts.g = moon_bolt.MARKER[2]
	markerOpts.b = moon_bolt.MARKER[3]
	return local_3.findAttackMarker(sprite, markerOpts)
end
moon_bolt.origin = function(ctx, owner, sprite)
	if not sprite and ctx.getUnitAssetForAlly then
		sprite = ctx.getUnitAssetForAlly(ctx, owner)
	end
	local mx, my
	if sprite then
		mx, my = moon_bolt.marker(sprite)
	end
	if not mx then
		return nil
	end
	return local_24.spritePoint(ctx, owner, sprite, mx, my, false)
end
moon_bolt.launch = function(ctx, owner, target, hit, ox, oy)
	if not ox then
		ox, oy = moon_bolt.origin(ctx, owner)
	end
	if not ox then
		ox = (owner.x or 0) + (owner.facing or 1) * 10
		oy = (owner.y or 0) + 5
	end
	local facing = owner.facing or 1
	local face = facing >= 0 and 1 or -1
	local style
	if moon_bolt.unitOf(owner) == "queen" then
		style = "queen"
	end
	local projectile = { state = "fly", hold = true, t = 0, dirY = 0, kind = "moon_bolt" }
	projectile.dur = math.huge
	projectile.owner = owner
	projectile.target = target
	projectile.hit = hit
	projectile.style = style
	projectile.burst = (style and moon_bolt.BURSTS[style]) or moon_bolt.BURST
	projectile.x = ox
	projectile.y = oy
	projectile.sx = ox
	projectile.sy = oy
	projectile.face = face
	projectile.dirX = face
	projectile.pixel = math.max(1, math.floor(local_24.drawSize(ctx) / 32 + 0.5))
	local trail = {}
	trail[1] = { t = 0, x = ox, y = oy }
	projectile.trail = trail
	local tx, ty = local_24.targetPoint(ctx, target)
	projectile.ty = ty
	projectile.tx = tx
	ctx.vfx = ctx.vfx or {}
	ctx.vfx[#ctx.vfx + 1] = projectile
	return projectile
end
moon_bolt.update = function(ctx, projectile, targetableFn)
	if projectile.finished then
		return
	end
	if projectile.hold then
		projectile.lastT = 0
		projectile.t = 0
		projectile.hold = nil
		return
	end
	local t = projectile.t or 0
	if projectile.state ~= "fly" then
		local elapsed = t - (projectile.endT or 0)
		local dur
		if projectile.state == "burst" then
			dur = projectile.burst or moon_bolt.BURST
		else
			dur = moon_bolt.FADE
		end
		if dur <= elapsed then
			projectile.finished = true
		end
		return
	end
	local step = moon_bolt.SPEED * math.max(0, t - (projectile.lastT or 0))
	projectile.lastT = t
	if not projectile.lost then
		if enemyAlive(ctx, projectile.owner, projectile.target, targetableFn) then
			local tx, ty = local_24.targetPoint(ctx, projectile.target)
			projectile.ty = ty
			projectile.tx = tx
		else
			projectile.lost = true
		end
	end
	local dx = projectile.tx - projectile.x
	local dy = projectile.ty - projectile.y
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist > step + 1e-06 then
		projectile.dirY = dy / dist
		projectile.dirX = dx / dist
		if math.abs(projectile.dirX) > 0.001 then
			projectile.face = projectile.dirX >= 0 and 1 or -1
		end
		projectile.y = projectile.y + projectile.dirY * step
		projectile.x = projectile.x + projectile.dirX * step
	else
		projectile.y = projectile.ty
		projectile.x = projectile.tx
		finishHit(projectile, projectile.lost and "fade" or "burst")
	end
	local trail = projectile.trail
	trail[#trail + 1] = { x = projectile.x, y = projectile.y, t = t }
	while #trail > 2 and trail[2].t < t - moon_bolt.TRAIL do
		table.remove(trail, 1)
	end
end
moon_bolt.behind = function(projectile, delay)
	local trail = projectile.trail
	if not trail or not trail[1] then
		return projectile.x, projectile.y
	end
	local cutoff = (projectile.t or 0) - delay
	for i = #trail, 2, -1 do
		local a = trail[i - 1]
		local b = trail[i]
		if a.t <= cutoff then
			local f = math.min(1, (cutoff - a.t) / math.max(1e-09, b.t - a.t))
			return a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f
		end
	end
	return trail[1].x, trail[1].y
end
moon_bolt.endBattle = function(ctx)
	for _, fx in ipairs(ctx and ctx.vfx or {}) do
		if fx.kind == "moon_bolt" then
			fx.hit = nil
			fx.finished = true
		end
	end
end
end

-- ===== shrink_ray =====
do
shrink_ray = { FADE = 0.24, FRAME = 7, HOLD = 0.24, SPEED = 700 }
local markerTable = { 235, 209, 10 }
shrink_ray.MARKER = markerTable
local local_3 = space_hunter_projectile --[[ captured ]]
local local_36 = shrink_ray --[[ captured ]]
local local_24 = spellblade_vortex --[[ captured ]]
local function unitAlive(unit)
	if unit == nil then
		return false
	end
	if not unit.alive then
		return unit.alive
	end
	if unit.dying then
		return false
	end
	return (unit.hp or 0) > 0
end
local function enemyAlive(ctx, owner, enemy, pred)
	local ok = unitAlive(enemy)
	if not ok then
		return ok
	end
	if not pred then
		return true
	end
	return pred(enemy, owner, ctx)
end
local function aimAt(ctx, projectile)
	local target = projectile.target
	local mx, my = local_24.targetPoint(ctx, target)
	projectile.my = my
	projectile.mx = mx
	local cover = local_24.targetCover(ctx, target)
	projectile.half = (cover and cover.half) or 16
	if ctx.entityGroundPoint then
		local _, gy = ctx.entityGroundPoint(ctx, target)
		projectile.footY = gy
	end
	if not projectile.footY then
		projectile.footY = (target.y or 0) + 16
	end
end
shrink_ray.marker = function(sprite, markerColor)
	markerColor = markerColor or shrink_ray.MARKER
	local markerOpts = { animation = "attack2", exactPixel = true }
	markerOpts.cacheKey = string.format("_shrinkRayMarker%02x%02x%02x", markerColor[1], markerColor[2], markerColor[3])
	markerOpts.frame = shrink_ray.FRAME
	markerOpts.r = markerColor[1]
	markerOpts.g = markerColor[2]
	markerOpts.b = markerColor[3]
	return local_3.findAttackMarker(sprite, markerOpts)
end
shrink_ray.pixel = function(ctx, owner, sprite, mx, my)
	local size = (ctx.ui and ctx.ui.battle and ctx.ui.battle.allySize32) or 32
	local lift = 0
	if _G.__slotBattleSpriteAirLift then
		lift = _G.__slotBattleSpriteAirLift(owner, size) or 0
	end
	local proxy = {}
	proxy.x = owner.x
	proxy.y = (owner.y or 0) - lift
	proxy.sym = owner.sym
	proxy.isFlameSpirit = owner.isFlameSpirit
	local px, py, scaleX, scaleY = require("src.ui.widgets").sprite_anchor.allyTransform(proxy, sprite, size, mx, my)
	local shake = owner.hitShake
	if shake and shake.t and shake.dur then
		local progress = math.max(0, math.min(1, shake.t / math.max(0.001, shake.dur)))
		local amp = math.floor((shake.amp or 2) * (1 - progress) + 0.5)
		local sign = (math.floor(shake.t * 60) % 2 ~= 0) and 1 or -1
		px = px + amp * sign
	end
	local frameW = sprite.frameW or 32
	local facing = owner.facing or 1
	local rx = px + (facing >= 0 and mx or frameW - mx) * scaleX
	local ry = py + my * scaleY - (owner._jumpYOffset or 0)
	return rx, ry
end
shrink_ray.origin = function(ctx, owner, sprite)
	if not sprite and ctx.getUnitAssetForAlly then
		sprite = ctx.getUnitAssetForAlly(ctx, owner)
	end
	local runtime = owner.primarySkillDef and owner.primarySkillDef.runtime
	local mx, my
	if sprite then
		mx, my = shrink_ray.marker(sprite, runtime and runtime.marker)
	end
	if not mx then
		return nil
	end
	return shrink_ray.pixel(ctx, owner, sprite, mx, my)
end
shrink_ray.launch = function(ctx, owner, target, atk, dmgMul, style, ox, oy, index, twins)
	if not ox then
		ox, oy = shrink_ray.origin(ctx, owner)
	end
	local facing = owner.facing or 1
	local face = facing >= 0 and 1 or -1
	if not ox then
		ox = (owner.x or 0) + face * 10
		oy = (owner.y or 0) - 20
	end
	local projectile = { state = "beam", hold = true, t = 0, kind = "shrink_ray" }
	projectile.dur = math.huge
	projectile.owner = owner
	projectile.target = target
	projectile.atk = atk
	projectile.dmgMul = dmgMul
	projectile.style = style
	projectile.index = index or 1
	projectile.twins = twins or 1
	projectile.ox = ox
	projectile.oy = oy
	projectile.x = ox
	projectile.y = oy
	projectile.face = face
	projectile.pixel = math.max(1, math.floor(local_24.drawSize(ctx) / 32 + 0.5))
	if target then
		local tx, ty = local_24.targetPoint(ctx, target)
		projectile.ty = ty
		projectile.tx = tx
	else
		projectile.tx = ox + face * 150
		projectile.ty = oy + 30
		projectile.lost = true
	end
	ctx.vfx = ctx.vfx or {}
	ctx.vfx[#ctx.vfx + 1] = projectile
	return projectile
end
shrink_ray.update = function(ctx, projectile, enemies, damageFn)
	if projectile.finished then
		return
	end
	if projectile.hold then
		projectile.lastT = 0
		projectile.t = 0
		projectile.hold = nil
		return
	end
	local t = projectile.t or 0
	if projectile.state == "beam" then
		local step = shrink_ray.SPEED * math.max(0, t - (projectile.lastT or 0))
		projectile.lastT = t
		if not projectile.lost then
			if enemyAlive(ctx, projectile.owner, projectile.target, enemies) then
				local tx, ty = local_24.targetPoint(ctx, projectile.target)
				projectile.ty = ty
				projectile.tx = tx
			else
				projectile.lost = true
			end
		end
		local dx = projectile.tx - projectile.x
		local dy = projectile.ty - projectile.y
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist > step + 1e-06 then
			projectile.y = projectile.y + dy / dist * step
			projectile.x = projectile.x + dx / dist * step
		else
			projectile.endT = t
			projectile.state = projectile.lost and "fade" or "hold"
			projectile.hitT = t
			projectile.y = projectile.ty
			projectile.x = projectile.tx
			if not projectile.lost then
				projectile.shrink = require("src.game.unit_abilities").shrink_ray.strike(ctx, projectile, projectile.target, damageFn)
				if projectile.shrink then
					aimAt(ctx, projectile)
				end
			end
		end
	elseif projectile.state == "hold" then
		if projectile.shrink and unitAlive(projectile.target) then
			aimAt(ctx, projectile)
		end
		if t - projectile.endT >= shrink_ray.HOLD then
			projectile.endT = t
			projectile.state = "fade"
		end
	elseif projectile.state == "fade" then
		if projectile.shrink and unitAlive(projectile.target) then
			aimAt(ctx, projectile)
		end
		if t - projectile.endT >= shrink_ray.FADE then
			if projectile.shrink and unitAlive(projectile.target) and projectile.target._shrinkRay == projectile.shrink then
				projectile.endT = t
				projectile.state = "mark"
			else
				projectile.finished = true
			end
		end
	elseif projectile.state == "mark" then
		if unitAlive(projectile.target) and projectile.target._shrinkRay == projectile.shrink then
			aimAt(ctx, projectile)
		else
			projectile.finished = true
		end
	end
end
shrink_ray.endBattle = function(ctx)
	for _, fx in ipairs(ctx and ctx.vfx or {}) do
		if fx.kind == "shrink_ray" then
			fx.finished = true
		end
	end
end
end

-- ===== white_wave =====
do
white_wave = { FW = 16, FRAME = 3, FH = 20, LIFE = 0.5, FADE_FRAME = 0.11, PASS = 22, RANGE = 140, DRIFT = 7, SHEET = "src/sprites/units/SwordMan/05Prism/02PrismSwordMan_02Projectile.png", SPEED = 240 }
local markerTable = { 161, 223, 252 }
white_wave.MARKER = markerTable
local whiteUnit = {}
whiteUnit.sheet = white_wave.SHEET
whiteUnit.marker = white_wave.MARKER
local grailMarker = { 38, 78, 197 }
local grailUnit = { sheet = "src/sprites/units/SwordMan/05Prism/03PrismSwordMan_02_01Projectile.png" }
grailUnit.marker = grailMarker
local unitsTable = {}
unitsTable.white = whiteUnit
unitsTable.grail = grailUnit
white_wave.UNITS = unitsTable
local unitMap = { ["성배기사 (Grail Knight)"] = "grail", ["Grail Knight"] = "grail", ["성배기사"] = "grail", ["백기사 (White Knight)"] = "white", ["White Knight"] = "white", ["백기사"] = "white" }
local local_37 = white_wave --[[ captured ]]
local sheetCache = {}
local local_24 = spellblade_vortex --[[ captured ]]
local local_27 = hollow_arrow --[[ captured ]]
local function enemyAlive(ctx, owner, enemy, pred)
	if enemy == nil then
		return false
	end
	if not enemy.alive then
		return enemy.alive
	end
	if enemy.dying then
		return false
	end
	if (enemy.hp or 0) <= 0 then
		return false
	end
	if not pred then
		return true
	end
	return pred(enemy, owner, ctx)
end
local function startFade(projectile, now)
	projectile.state = "fade"
	projectile.endT = now
	projectile.frame = 2
	projectile.fadeX = projectile.x
	projectile.fadeY = projectile.y
end
local function advance(projectile, step)
	projectile.travel = projectile.travel + step
	projectile.y = projectile.y + projectile.dirY * step
	projectile.x = projectile.x + projectile.dirX * step
end
white_wave.unitOf = function(unit)
	if not unit or unit.sym ~= "W" then
		return nil
	end
	return unitMap[unit.subclass] or unitMap[unit.subclassName] or unitMap[unit.subclassKey]
end
white_wave.matches = function(unit)
	return white_wave.unitOf(unit) ~= nil
end
white_wave.cellsOf = function(imageData)
	local frames = {}
	local cols = math.floor(imageData:getWidth() / white_wave.FW)
	for frame = 1, cols do
		local cells = {}
		for py = 0, white_wave.FH - 1 do
			for px = 0, white_wave.FW - 1 do
				local _, _, _, a = imageData:getPixel((frame - 1) * white_wave.FW + px, py)
				if a > 0 then
					cells[#cells + 1] = { px, py }
				end
			end
		end
		frames[frame] = cells
	end
	return frames
end
white_wave.useSheet = function(key, imageData)
	sheetCache[key or white_wave.SHEET] = white_wave.cellsOf(imageData)
end
white_wave.cells = function(sheetPath)
	if not sheetPath then
		sheetPath = white_wave.SHEET
	end
	if sheetCache[sheetPath] == nil then
		local ok, imageData = pcall(function()
			return love.image.newImageData(sheetPath)
		end)
		local cells = false
		if ok and imageData then
			cells = white_wave.cellsOf(imageData) or false
		end
		sheetCache[sheetPath] = cells
	end
	return sheetCache[sheetPath] or nil
end
white_wave.release = function(sprite, cellsArg, markerColor)
	if not sprite or not sprite.imageData or not sprite.animations or not sprite.animations.attack then
		return nil
	end
	local cached = sprite._whiteWaveRelease
	if cached ~= nil then
		if cached then
			return cached.x, cached.y
		end
		return nil
	end
	local cellFrames = cellsArg or white_wave.cells()
	if not cellFrames then
		cellFrames = {}
	end
	local frameCells = cellFrames[1]
	local marker = markerColor or white_wave.MARKER
	local frameW = sprite.frameW or 32
	local frameH = sprite.frameH or 32
	local anim = sprite.animations.attack
	local ox = (white_wave.FRAME - 1) * frameW
	local oy = tonumber(anim.y) or (math.max(1, tonumber(anim.row) or 1) - 1) * frameH
	local firstPy, lastPy, maxPx
	local imgW, imgH = sprite.imageData:getDimensions()
	if ox + frameW <= imgW and oy + frameH <= imgH then
		for py = 0, frameH - 1 do
			for px = 0, frameW - 1 do
				local r, g, b, a = sprite.imageData:getPixel(ox + px, oy + py)
				if a > 0 and math.floor(r * 255 + 0.5) == marker[1] and math.floor(g * 255 + 0.5) == marker[2] and math.floor(b * 255 + 0.5) == marker[3] then
					firstPy = firstPy or py
					lastPy = py
					maxPx = math.max(maxPx or px, px)
				end
			end
		end
	end
	if not frameCells or not frameCells[1] or not firstPy then
		sprite._whiteWaveRelease = false
		return nil
	end
	local minCellY = math.huge
	local maxCellY = -1
	local maxCellX = -1
	for _, cell in ipairs(frameCells) do
		minCellY = math.min(minCellY, cell[2])
		maxCellY = math.max(maxCellY, cell[2])
		maxCellX = math.max(maxCellX, cell[1])
	end
	local relX = maxPx - maxCellX
	local relY = math.floor((firstPy + lastPy + 1) * 0.5 - (minCellY + maxCellY + 1) * 0.5 + 0.5)
	local point = {}
	point.x = relX + white_wave.FW / 2
	point.y = relY + white_wave.FH / 2
	sprite._whiteWaveRelease = point
	return relX + white_wave.FW / 2, relY + white_wave.FH / 2
end
white_wave.origin = function(ctx, owner, sprite)
	if not sprite and ctx.getUnitAssetForAlly then
		sprite = ctx.getUnitAssetForAlly(ctx, owner)
	end
	local unit = white_wave.UNITS[white_wave.unitOf(owner) or "white"]
	local mx, my = white_wave.release(sprite, white_wave.cells(unit.sheet), unit.marker)
	if not mx then
		return nil
	end
	return local_24.spritePoint(ctx, owner, sprite, mx, my, false)
end
white_wave.snap = function(x, y)
	local density = tonumber(rawget(_G, "__slotGameplayCanvasDensity"))
	if not density or density <= 0 then
		density = 1
	end
	return math.floor(x * density + 0.5) / density, math.floor(y * density + 0.5) / density
end
white_wave.cellRect = function(projectile, x, y, cell)
	local pixel = projectile.pixel or 2
	local face = projectile.face or 1
	local rx
	if face < 0 then
		rx = x + (white_wave.FW / 2 - 1 - cell[1]) * pixel
	else
		rx = x + (cell[1] - white_wave.FW / 2) * pixel
	end
	local ry = y + (cell[2] - white_wave.FH / 2) * pixel
	return rx, ry, pixel
end
white_wave.launch = function(ctx, owner, target, hit, ox, oy)
	if not ox then
		ox, oy = white_wave.origin(ctx, owner)
	end
	local facing = owner.facing or 1
	local face = facing >= 0 and 1 or -1
	if not ox then
		ox = (owner.x or 0) + face * 14
		oy = owner.y or 0
	end
	local dirX = face
	local dirY = 0
	if target then
		local tx, ty = local_24.targetPoint(ctx, target)
		local dx = tx - ox
		if dx * face > 4 then
			local seatLift = require("src.game.combat").wasteland_camel.seatLift(owner)
			local dy = (target.y or 0) - (owner.y or 0)
			local slope = math.max(-0.5, math.min(0.5, dy / math.abs(dx)))
			local adjDy = slope * math.abs(dx) + seatLift
			local len = math.sqrt(dx * dx + adjDy * adjDy)
			dirX = dx / len
			dirY = adjDy / len
		end
	end
	local style = white_wave.unitOf(owner) or "white"
	local projectile = { state = "fly", travel = 0, hold = true, frame = 1, t = 0, kind = "white_wave", lastT = 0 }
	projectile.dur = math.huge
	projectile.owner = owner
	projectile.target = target
	projectile.hit = hit
	projectile.style = style
	projectile.sheet = white_wave.UNITS[style].sheet
	projectile.x = ox
	projectile.y = oy
	projectile.sx = ox
	projectile.sy = oy
	projectile.dirX = dirX
	projectile.dirY = dirY
	projectile.face = face
	projectile.pixel = math.max(1, math.floor(local_24.drawSize(ctx) / 32 + 0.5))
	ctx.vfx = ctx.vfx or {}
	ctx.vfx[#ctx.vfx + 1] = projectile
	return projectile
end
white_wave.touch = function(projectile, x, y, target, cover, cells)
	local sumX, sumY, count = 0, 0, 0
	for _, cell in ipairs(cells) do
		local rx, ry, pixel = white_wave.cellRect(projectile, x, y, cell)
		local hit
		if not cover then
			hit = local_27.touches(target, rx + pixel * 0.5, ry + pixel * 0.5)
		else
			hit = local_27.coverOverlaps(cover, rx, ry, rx + pixel, ry + pixel)
		end
		if hit then
			sumX = sumX + rx + pixel * 0.5
			sumY = sumY + ry + pixel * 0.5
			count = count + 1
		end
	end
	if count > 0 then
		return sumX / count, sumY / count
	end
end
white_wave.firstHit = function(ctx, projectile, x1, y1, x2, y2, pred)
	local frames = white_wave.cells(projectile.sheet)
	if frames then
		frames = frames[1]
	end
	if not frames then
		return nil
	end
	local pixel = projectile.pixel or 2
	local padX = (white_wave.FW / 2 + 1) * pixel
	local padY = (white_wave.FH / 2 + 1) * pixel
	local minX = math.min(x1, x2) - padX
	local maxX = math.max(x1, x2) + padX
	local minY = math.min(y1, y2) - padY
	local maxY = math.max(y1, y2) + padY
	local out = {}
	for _, enemy in ipairs(ctx.enemies or {}) do
		if enemyAlive(ctx, projectile.owner, enemy, pred) then
			local cover = local_24.targetCover(ctx, enemy)
			local ex1, ey1, ex2, ey2
			if not cover then
				local bodyR = local_27.BODY_R
				ex1 = (enemy.x or 0) - bodyR
				ex2 = (enemy.x or 0) + bodyR
				ey1 = (enemy.y or 0) - bodyR
				ey2 = (enemy.y or 0) + bodyR
			else
				ex1 = math.min(cover.ox, cover.ox + cover.qw * cover.ux)
				ex2 = math.max(cover.ox, cover.ox + cover.qw * cover.ux)
				ey1 = math.min(cover.oy, cover.oy + cover.qh * cover.uy)
				ey2 = math.max(cover.oy, cover.oy + cover.qh * cover.uy)
			end
			if not (minX > ex2 or ex1 > maxX or minY > ey2 or ey1 > maxY) then
				out[#out + 1] = enemy
				out[enemy] = cover or false
			end
		end
	end
	if #out == 0 then
		return nil
	end
	local steps = math.max(1, math.ceil(math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)))
	for k = 0, steps do
		local frac = k / steps
		local sx, sy = white_wave.snap(x1 + (x2 - x1) * frac, y1 + (y2 - y1) * frac)
		for _, enemy in ipairs(out) do
			local hx, hy = white_wave.touch(projectile, sx, sy, enemy, out[enemy] or nil, frames)
			if hx then
				return enemy, frac, hx, hy
			end
		end
	end
end
white_wave.update = function(ctx, projectile, damageFn)
	if projectile.finished then
		return
	end
	if projectile.hold then
		projectile.lastT = 0
		projectile.t = 0
		projectile.hold = nil
		return
	end
	local t = projectile.t or 0
	local dt = math.max(0, t - (projectile.lastT or 0))
	projectile.lastT = t
	if projectile.state == "fly" then
		local step = math.min(white_wave.SPEED * dt, white_wave.RANGE - projectile.travel)
		local x = projectile.x
		local y = projectile.y
		local nx = x + projectile.dirX * step
		local ny = y + projectile.dirY * step
		local victim, frac, hx, hy = white_wave.firstHit(ctx, projectile, x, y, nx, ny, damageFn)
		if not victim then
			projectile.travel = projectile.travel + step
			projectile.y = ny
			projectile.x = nx
			if projectile.travel >= white_wave.RANGE - 1e-09 then
				projectile.hit = nil
				startFade(projectile, t)
			end
		else
			local hitX = x + (nx - x) * frac
			local hitY = y + (ny - y) * frac
			projectile.travel = projectile.travel + step * frac
			projectile.y = hitY
			projectile.x = hitX
			projectile.contactY = projectile.y
			projectile.contactX = projectile.x
			projectile.hitT = t
			projectile.hitY = hy
			projectile.hitX = hx
			projectile.victim = victim
			projectile.state = "pass"
			projectile.passLeft = white_wave.PASS * (projectile.pixel or 2)
			local hitFn = projectile.hit
			projectile.hit = nil
			if hitFn then
				hitFn(victim)
			end
		end
	elseif projectile.state == "pass" then
		local step = math.min(white_wave.SPEED * dt, projectile.passLeft)
		advance(projectile, step)
		projectile.passLeft = projectile.passLeft - step
		if projectile.passLeft <= 1e-09 then
			startFade(projectile, t)
		end
	else
		local elapsed = t - (projectile.endT or 0)
		if white_wave.FADE_FRAME * 3 <= elapsed then
			local anchor = projectile.hitT or projectile.endT or 0
			if white_wave.LIFE <= t - anchor then
				projectile.finished = true
				return
			end
		end
		local progress = math.min(1, elapsed / (white_wave.FADE_FRAME * 3))
		local frameVal
		if elapsed >= white_wave.FADE_FRAME * 3 then
			frameVal = nil
		else
			frameVal = math.min(2, math.floor(elapsed / white_wave.FADE_FRAME)) + 2
		end
		projectile.frame = frameVal
		local drift = white_wave.DRIFT * (projectile.pixel or 2) * (1 - (1 - progress) ^ 2)
		projectile.y = projectile.fadeY + projectile.dirY * drift
		projectile.x = projectile.fadeX + projectile.dirX * drift
	end
end
white_wave.endBattle = function(ctx)
	for _, fx in ipairs(ctx and ctx.vfx or {}) do
		if fx.kind == "white_wave" then
			fx.hit = nil
			fx.finished = true
		end
	end
end
end

-- ===== guardian_sword =====
do
guardian_sword = { FW = 32, SINK = 3, FH = 32, SHEET = "src/sprites/units/SwordMan/05Prism/02PrismSwordMan_02Skill.png", BLADE_X = 15.5 }
local local_38 = guardian_sword --[[ captured ]]
local sheetCache = {}
local local_36 = white_wave --[[ captured ]]
local local_24 = spellblade_vortex --[[ captured ]]
local local_27 = hollow_arrow --[[ captured ]]
local function enemyAlive(ctx, owner, enemy, pred)
	if enemy == nil then
		return false
	end
	if not enemy.alive then
		return enemy.alive
	end
	if enemy.dying then
		return false
	end
	if (enemy.hp or 0) <= 0 then
		return false
	end
	if not pred then
		return true
	end
	return pred(enemy, owner, ctx)
end
guardian_sword.cellsOf = function(imageData)
	local cells = { bottom = -1, right = -1 }
	cells.top = math.huge
	cells.left = math.huge
	for py = 0, guardian_sword.FH - 1 do
		for px = 0, guardian_sword.FW - 1 do
			local _, _, _, a = imageData:getPixel(px, py)
			if a > 0 then
				cells[#cells + 1] = { px, py }
				cells.bottom = math.max(cells.bottom, py)
				cells.top = math.min(cells.top, py)
				cells.right = math.max(cells.right, px)
				cells.left = math.min(cells.left, px)
			end
		end
	end
	return cells
end
guardian_sword.useSheet = function(key, imageData)
	sheetCache[key or guardian_sword.SHEET] = guardian_sword.cellsOf(imageData)
end
guardian_sword.cells = function(sheetPath)
	if not sheetPath then
		sheetPath = guardian_sword.SHEET
	end
	if sheetCache[sheetPath] == nil then
		local ok, imageData = pcall(function()
			return love.image.newImageData(sheetPath)
		end)
		local cells = false
		if ok and imageData then
			cells = guardian_sword.cellsOf(imageData) or false
		end
		sheetCache[sheetPath] = cells
	end
	return sheetCache[sheetPath] or nil
end
guardian_sword.frame = function(projectile, x, y, sink)
	local cells = guardian_sword.cells(projectile.sheet)
	local pixel = projectile.pixel or 2
	local bottom = (cells and cells.bottom) or 30
	local sx, sy = local_36.snap(x - guardian_sword.BLADE_X * pixel, y - ((bottom + 1) - guardian_sword.SINK) * pixel - (sink or 0))
	return sx, sy, pixel
end
guardian_sword.eachCell = function(projectile, x, y, sink, fn)
	local cells = guardian_sword.cells(projectile.sheet)
	if not cells then
		return
	end
	local fx, fy, pixel = guardian_sword.frame(projectile, x, y, sink)
	for _, cell in ipairs(cells) do
		local top = fy + cell[2] * pixel
		if top + pixel <= y + 1e-06 then
			fn(fx + cell[1] * pixel, top, pixel)
		end
	end
end
guardian_sword.nearEdge = function(ctx, enemy, side)
	local cover = local_24.targetCover(ctx, enemy)
	local best = nil
	if cover then
		for qy = 0, cover.qh - 1 do
			for qx = 0, cover.qw - 1 do
				local _, _, _, a = cover.data:getPixel(cover.qx + qx, cover.qy + qy)
				if a > 0 then
					local ex1 = cover.ox + qx * cover.ux
					local ex2 = cover.ox + (qx + 1) * cover.ux
					local edge
					if side > 0 then
						edge = math.min(ex1, ex2)
					else
						edge = math.max(ex1, ex2)
					end
					if best == nil then
						best = edge
					elseif side > 0 and edge < best then
						best = edge
					elseif side < 0 and edge > best then
						best = edge
					end
				end
			end
		end
	end
	if best then
		return best
	end
	return (enemy.x or 0) - side * local_27.BODY_R
end
guardian_sword.touching = function(ctx, projectile, predFn, onlySet, limit)
	local out = {}
	for idx, enemy in ipairs(ctx.enemies or {}) do
		if not (onlySet and not onlySet[enemy]) and enemyAlive(ctx, projectile.owner, enemy, predFn) then
			local cover = local_24.targetCover(ctx, enemy)
			local sumX, sumY, count = 0, 0, 0
			guardian_sword.eachCell(projectile, projectile.x, projectile.footY, 0, function(cx, cy, pixel)
				local hit
				if not cover then
					hit = local_27.touches(enemy, cx + pixel * 0.5, cy + pixel * 0.5)
				else
					hit = local_27.coverOverlaps(cover, cx, cy, cx + pixel, cy + pixel)
				end
				if hit then
					sumX = sumX + cx + pixel * 0.5
					sumY = sumY + cy + pixel * 0.5
					count = count + 1
				end
			end)
			if count > 0 then
				local tx, ty = local_24.targetPoint(ctx, enemy)
				local entry = {}
				entry.target = enemy
				entry.x = sumX / count
				entry.y = sumY / count
				entry.d = math.abs((tx or (enemy.x or 0)) - projectile.x)
				entry.index = idx
				out[#out + 1] = entry
			end
		end
	end
	table.sort(out, function(a, b)
		if a.d == b.d then
			return a.index < b.index
		end
		return a.d < b.d
	end)
	local result = {}
	local n = math.min(limit or 2, #out)
	for i = 1, n do
		local entry = {}
		entry.target = out[i].target
		entry.x = out[i].x
		entry.y = out[i].y
		result[i] = entry
	end
	return result
end
end

-- ===== bolt_fusion =====
do
bolt_fusion = { REACH = 6, SIZE = 2, MUL = 2.4, GIANT = 180, FAST = 270, SLOW = 75, LIFE = 4, GROW = 0.08 }
local local_13 = gunslinger_bullet --[[ captured ]]
local local_39 = bolt_fusion --[[ captured ]]
bolt_fusion.matches = function(unit)
	return local_13.isForbiddenMage(unit)
end
bolt_fusion.setSpeed = function(projectile, speed)
	projectile.speedFinal = speed
	projectile.speedStart = speed
	projectile.vy = (projectile.dirY or 0) * speed
	projectile.vx = (projectile.dirX or 1) * speed
end
bolt_fusion.launched = function(ctx, owner, target)
	if not ctx or not ctx.projectiles or not bolt_fusion.matches(owner) then
		return nil
	end
	for i = #ctx.projectiles, 1, -1 do
		local p = ctx.projectiles[i]
		if p.owner == owner and p.asset == "ForbiddenMageProjectile" and not p.basicAttack and not p.boltFusion then
			return bolt_fusion.tag(p, owner, target)
		end
	end
	return nil
end
bolt_fusion.tag = function(projectile, owner, target)
	local fast = owner._boltFusionFast == true
	owner._boltFusionFast = not fast
	owner._boltFusionSeq = (owner._boltFusionSeq or 0) + 1
	projectile.boltFusion = fast and "fast" or "slow"
	projectile.boltFusionTarget = target
	projectile.boltFusionSeq = owner._boltFusionSeq
	bolt_fusion.setSpeed(projectile, fast and bolt_fusion.FAST or bolt_fusion.SLOW)
	if not fast then
		projectile.life = math.max(projectile.life or 0, bolt_fusion.LIFE)
	end
	return projectile
end
bolt_fusion.flying = function(projectile)
	if projectile.alive == false then
		return false
	end
	if projectile.state ~= nil and projectile.state ~= "flight" then
		return false
	end
	return not projectile.visualOnly
end
bolt_fusion.caught = function(projectile, other)
	local dx = (projectile.x or 0) - (other.x or 0)
	local dy = (projectile.y or 0) - (other.y or 0)
	local dirX = other.dirX or 1
	local dirY = other.dirY or 0
	local reach = bolt_fusion.REACH * (other.scale or 1)
	local along = dx * dirX + dy * dirY
	if along > reach then
		return false
	end
	local perp = math.abs(dy * dirX - dx * dirY)
	return perp <= reach * 1.5
end
bolt_fusion.fuse = function(big, small, tx, ty)
	local base = big.scale or 1
	big.dmg = ((big.dmg or 0) + (small.dmg or 0)) * bolt_fusion.MUL / 2
	big.boltFusionBase = base
	big.boltFusionY = big.y
	big.boltFusionX = big.x
	big.boltFusion = "giant"
	big.growFrom = base
	big.growTo = base * bolt_fusion.SIZE
	big.growDur = bolt_fusion.GROW
	big.growT = 0
	if tx and ty then
		local dx = tx - (big.x or 0)
		local dy = ty - (big.y or 0)
		local dist = math.sqrt(dx * dx + dy * dy)
		if dist > 1e-06 then
			big.dirX = dx / dist
			big.dirY = dy / dist
			big.rot = math.atan2(dy, dx)
		end
	end
	bolt_fusion.setSpeed(big, bolt_fusion.GIANT)
	small.boltFusion = "fused"
	small.alive = false
	return big
end
bolt_fusion.update = function(ctx)
	local projectiles = ctx and ctx.projectiles
	if not projectiles then
		return
	end
	for _, fast in ipairs(projectiles) do
		if fast.boltFusion == "fast" and bolt_fusion.flying(fast) then
			for _, slow in ipairs(projectiles) do
				if slow.boltFusion == "slow" and slow.owner == fast.owner and slow.boltFusionTarget == fast.boltFusionTarget and (slow.boltFusionSeq or 0) >= (fast.boltFusionSeq or 0) and bolt_fusion.flying(slow) and bolt_fusion.caught(slow, fast) then
					local tx, ty
					local target = fast.boltFusionTarget
					if target and target.alive and target.colX and target.colW and target.colY and target.colH then
						tx = target.colX + target.colW / 2
						ty = target.colY + target.colH / 2
					end
					bolt_fusion.fuse(slow, fast, tx, ty)
					break
				end
			end
		end
	end
end
end

return {
	ember_imp = ember_imp,
	rascal_imp = rascal_imp,
	space_assassin_shuriken = space_assassin_shuriken,
	space_hunter_projectile = space_hunter_projectile,
	space_wizard_projectile = space_wizard_projectile,
	space_hunter_gravity_arrow = space_hunter_gravity_arrow,
	starlight_paladin_projectile = starlight_paladin_projectile,
	star_priestess_hammer = star_priestess_hammer,
	ferret_tamer_projectile = ferret_tamer_projectile,
	imp_explosion = imp_explosion,
	star_judge_projectile = star_judge_projectile,
	cosmic_sovereign_projectile = cosmic_sovereign_projectile,
	combustion_blast_projectile = combustion_blast_projectile,
	gunslinger_bullet = gunslinger_bullet,
	grenadier_bomb = grenadier_bomb,
	timed_keg = timed_keg,
	cannoneer_projectile = cannoneer_projectile,
	spear_cyclone_area = spear_cyclone_area,
	cleansing_wave = cleansing_wave,
	call_of_the_plains = call_of_the_plains,
	flame_descent = flame_descent,
	ground_sprite_mask = ground_sprite_mask,
	hunters_lens = hunters_lens,
	eye_of_confusion = eye_of_confusion,
	spellblade_vortex = spellblade_vortex,
	arcane_collapse = arcane_collapse,
	arrow_rain = arrow_rain,
	hollow_arrow = hollow_arrow,
	chain_snipe = chain_snipe,
	rift_spear = rift_spear,
	chain_spear = chain_spear,
	spectral_rush = spectral_rush,
	abyssal_ray = abyssal_ray,
	life_siphon = life_siphon,
	moon_bolt = moon_bolt,
	shrink_ray = shrink_ray,
	white_wave = white_wave,
	guardian_sword = guardian_sword,
	bolt_fusion = bolt_fusion,
}
