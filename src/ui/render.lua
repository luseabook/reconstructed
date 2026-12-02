-- src/ui/render.lua
-- Reconstructed from the Slotbound LuaJIT bytecode (stripped, GC64/FR2).
-- Rendering module: battlefield/slot/shop drawing, shader getters and sprite helpers.
-- Structure, constants and call order follow the bytecode listing exactly;
-- local and parameter names are reconstructed (originals were stripped).

if jit then
	jit.off(true, true)
end

local M = {}
local upgrade = require("src.ui.upgrade")
local power = require("src.game.power")
local imprint = require("src.ui.imprint")
local randomoption = require("src.data.randomoption")
local constants = require("src.data.constants")
local promotionStats = require("src.game.promotion_stats")
local skill = require("src.data.skill")
local language = require("src.data.language")
local coreSelect = require("src.ui.flow").core_select
local bossSkill = require("src.game.bossSkill")
CountImpact = CountImpact or require("src.ui.widgets").count_impact
SlotPopupTextAtlas = SlotPopupTextAtlas or require("src.ui.widgets").popup_text

__slotDrawBossSkillsBehind = function(p1)
	return bossSkill.drawBehind(p1)
end

__slotDrawBossSkillsAbove = function(p1)
	return bossSkill.drawAbove(p1)
end

__slotIsBossSkillDepthVfx = function(p1)
	return bossSkill.isDepthVfx(p1)
end

__slotDrawBossSkillDepthVfx = function(p1, p2)
	return bossSkill.drawDepthVfx(p1, p2)
end

__slotDrawHellWardenBlackout = function(p1, p2, p3, p4)
	local v4
	if not p1 or not p2 or p3 or p4 then
		return
	end

	if math.max(0, math.min(1, tonumber(p2._hellWardenBlackoutBlend) or 0)) <= 0 then
		return
	end

	love.graphics.push("all")
	love.graphics.setShader()
	love.graphics.setBlendMode("alpha", "alphamultiply")
	love.graphics.setColor(0.01, 0.015, 0.035, 0.52 * v4 * v4 * (3 - 2 * v4))
	love.graphics.rectangle("fill", p1.x, p1.y, p1.w, p1.h)
	love.graphics.pop()
end

__slotDrawFerretCourier = function(p1, p2, p3, p4)
	return require("src.ui.effects").ferret_courier.draw(p1, p2, p3, p4)
end

__slotDrawFerretCourierShadow = function(p1, p2, p3, p4)
	return require("src.ui.effects").ferret_courier.drawShadow(p1, p2, p3, p4)
end

__slotDrawStage6SkyEffects = function(p1, p2, p3, p4)
	return require("src.ui.effects").stage6_sky_effects.draw(p1, p2, p3, p4)
end

__slotDrawCrescentRaiderFlurryBehind = function(p1, p2, p3, p4, p5)
	return require("src.ui.effects").crescent_raider_flurry.drawBehind(p1, p2, p3, p4, p5)
end

__slotDrawCrescentRaiderFlurryAbove = function(p1, p2, p3, p4, p5)
	return require("src.ui.effects").crescent_raider_flurry.drawAbove(p1, p2, p3, p4, p5)
end

__slotDrawCrystalGuardWall = function(p1, p2, p3)
	return require("src.ui.effects").crystal_guard_barrier.drawWall(p1, p2, p3)
end

__slotDrawCrystalGuardShards = function(p1, p2)
	return require("src.ui.effects").crystal_guard_barrier.drawShards(p1, p2)
end

local caches = {
	cloudQuads = setmetatable({}, {
		__mode = "k"
	}),
	opaqueWidths = setmetatable({}, {
		__mode = "k"
	}),
	exactOpaqueWidths = setmetatable({}, {
		__mode = "k"
	}),
	battlefieldShadowSizes = {},
	battlefieldUnitFootprints = {}
}
local iconGapPx = 2

__slotDrawBattleHpStatusIcons = function(p1, p2, p3, p4, p5)
	local v5, v6, v7, v8, v11, v12, v13, v14
	local v15, v16
	if not p1 or #p1 <= 0 or not love or not love.graphics then
		return
	end

	v5 = {}
	v6 = 2
	v7 = 0

	for v11, v12 in ipairs(p1) do
		v13 = nil

		if v12 == "succubus_charm" then
			v13 = p2 and p2.ui and p2.ui.succubusCharmIcon
		elseif v12 == "timeless_death" then
			v13 = p2 and p2.ui and p2.ui.timelessDeathIcon
		elseif imprint and imprint.getShortIconImage then
			v13 = imprint:getShortIconImage(v12)
		end

		if not v13 and v12 == "blind" then
			if caches.blindXIcon == nil then
				v14, v15 = pcall(love.graphics.newImage, "src/sprites/icons/imprinticons/shortsicons/blindx.png")

				if v14 and v15 then
					v15:setFilter("nearest", "nearest")

					caches.blindXIcon = v15
				else
					caches.blindXIcon = false
				end
			end

			v13 = caches.blindXIcon or nil
		end

		if v13 then
			v14, v15 = v13:getDimensions()
			v5[#v5 + 1] = {
				image = v13,
				w = v14,
				h = v15,
				scale = 2,
				alpha = (v12 == "timeless_death" or v12 == "succubus_charm") and 1 or 0.5
			}
			v7 = v7 + v14 * v16
		end
	end

	if #v5 == 0 then
		return
	end

	v8 = p3 + p5 * 0.5 - (v7 + v6 * math.max(0, #v5 - 1)) * 0.5

	for v12, v13 in ipairs(v5) do
		v14 = v13.w
		v15 = v13.h
		v16 = v13.scale or 2

		love.graphics.setColor(1, 1, 1, v13.alpha or 0.5)
		love.graphics.draw(v13.image, math.floor(v8 + v14 * v16 * 0.5 + 0.5), math.floor(p4 - 2 - v15 * v16 * 0.5 + 0.5), 0, v16, v16, math.floor(v14 * 0.5), math.floor(v15 * 0.5))
		love.graphics.setColor(1, 1, 1, 1)

		v8 = v8 + v14 * v16 + v6
	end
end

__slotDrawSandboxStatusForceControls = function(p1, p2, p3)
	local v3, v4, v5, v8, v9, v10, v11, v13
	local v14, v15, developerFont, v17, v18, v22, v23, v26
	local v27, v28, v29, v30, v31, v32
	if not p1 or not p2 or not p3 or p3.sandboxMode ~= true or not love or not love.graphics then
		if p3 then
			p3._sandboxStatusForceRects = nil
		end

		return
	end

	v4 = type(rawget(_G, "__slotSandboxStatusForceDefs")) == "function" and v3() or {
		{
			id = "blind",
			label = "Blind"
		},
		{
			id = "stun",
			label = "Stun"
		},
		{
			id = "fear",
			label = "Fear"
		},
		{
			id = "chill",
			label = "Chill"
		},
		{
			id = "bind",
			label = "Bind"
		},
		{
			id = "poison",
			label = "Pois"
		},
		{
			id = "burn",
			label = "Burn"
		},
		{
			id = "stone",
			label = "Stone"
		},
		{
			id = "noskill",
			label = "Skill"
		}
	}
	v5 = p1.scale or 1
	v9 = math.floor(18 * v5)
	v11 = 3
	v13 = p2.x + p2.w - math.floor(10 * v5) - (math.floor(58 * v5) * v11 + math.floor(4 * v5) * (v11 - 1))
	v14 = p2.y + math.floor(6 * v5) + math.floor(44 * v5)
	developerFont = require("src.data.font_resolver").developerFont(p1.font or love.graphics.getFont())

	love.graphics.setFont(developerFont)

	v17 = developerFont:getHeight()
	v18 = p3.sandboxStatusForces or {}
	p3._sandboxStatusForceRects = {}

	for v22, v23 in ipairs(v4) do
		v26 = v13 + (v22 - 1) % v11 * (v8 + v10)
		v27 = v14 + math.floor((v22 - 1) / v11) * (v9 + v10)
		v29 = 0.3
		v30 = 0.3
		v31 = 0.35

		if v18[v23.id] == true then
			v31 = 0.2
			v30 = 0.24
			v29 = 0.68
		end

		love.graphics.setColor(v29, v30, v31, 0.9)
		love.graphics.rectangle("fill", v26, v27, v8, v9, 4, 4)
		love.graphics.setColor(v28 and 1 or 0.75, v28 and 0.86 or 0.75, v28 and 0.58 or 0.82, 0.95)
		love.graphics.setLineWidth(1)
		love.graphics.rectangle("line", v26, v27, v8, v9, 4, 4)
		love.graphics.setColor(1, 1, 1, 0.98)

		v32 = M.sandboxText("sandbox_status_" .. v23.id)

		love.graphics.print(v32, math.floor(v26 + (v8 - developerFont:getWidth(v32)) * 0.5 + 0.5), math.floor(v27 + (v9 - v17) * 0.5 + 0.5))

		p3._sandboxStatusForceRects[v23.id] = {
			x = v26,
			y = v27,
			w = v8,
			h = v9
		}
	end

	love.graphics.setFont(v15)
	love.graphics.setColor(1, 1, 1, 1)
end

__slotBattleDrawKindPriority = __slotBattleDrawKindPriority or {
	projectile = 0,
	enemy = 1,
	ally = 1,
	vfx = 2
}
__slotBattleDrawKindPriority.projectile = 0

__slotStableEnemyDrawDepth = function(p1, unit, p3)
	local v3, v4, v5, v6
	v3 = p1 and p1.y or 0

	if not unit or not unit.frameH then
		return v3
	end

	v4 = math.max(1, tonumber(p3) or 32)
	v5 = math.max(1, math.floor(v4 / 32 + 0.5))
	v6 = unit.bounds and unit.bounds.idle and unit.bounds.idle[1]

	if not v6 then
		return v3 + math.max(0, ((unit.frameH or 32) * v5 - v4) * 0.5)
	end

	return v3 + math.max(0, -((unit.frameH or 32) * v5) * 0.5 + ((v6.y or 0) + (v6.h or 0)) * v5 - v4 * 0.5)
end

__slotEnemyRenderDeathAnimName = function(unit, p2)
	local v2, v3, v4, v5
	v2 = false

	if type(rawget(_G, "__slotIsGreatswordRider")) == "function" then
		v4, v5 = pcall(v3, unit)
		v2 = v4 and v5 == true
	end

	if not v2 and unit then
		v4 = tostring(unit.kind or "")
		v5 = tostring(unit.skin or "")
		v2 = v4 == "Greatsword Rider" or v5 == "Greatsword Rider" or string.find(v4, "Greatsword Rider", 1, true) ~= nil or string.find(v5, "Greatsword Rider", 1, true) ~= nil
	end

	if v2 and p2 and p2.animations and p2.animations.death2 then
		return "death2"
	end

	return "death"
end

__slotAdjustGreatswordDismountChildDepth = function(p1, p2, p3, p4)
	local unit, v6
	if not p1 or not p1._greatswordDismountChild or not p1._greatswordDismountParent then
		return p2
	end

	unit = p1._greatswordDismountParent

	if not p1._greatswordDismountParent or not unit.alive or not unit.dying then
		return p2
	end

	v6 = __slotStableEnemyDrawDepth(unit, p3 and p3.units and unit.skin and p3.units[unit.skin], p4)

	return math.min(p2 or v6, v6 - 0.05)
end

__slotBattleDrawDepthLess = function(p1, p2)
	local v2, v3, v4, v5
	v2 = p1._depth or p1.y or 0
	v3 = p2._depth or p2.y or 0

	if v2 ~= v3 then
		return v2 < v3
	end

	if p1.kind ~= p2.kind then
		v4 = __slotBattleDrawKindPriority[p1.kind] or 1
		v5 = __slotBattleDrawKindPriority[p2.kind] or 1

		if v4 ~= v5 then
			return v4 < v5
		end
	end

	v4 = p1.ref and p1.ref.x or 0
	v5 = p2.ref and p2.ref.x or 0

	if v4 ~= v5 then
		return v4 < v5
	end

	return (p1._order or 0) < (p2._order or 0)
end

__slotRosterDrawDepthLess = function(p1, p2)
	local v2, v3
	v2 = p1.ru and p1.ru._held and 1 or 0
	v3 = p2.ru and p2.ru._held and 1 or 0

	if v2 ~= v3 then
		return v2 < v3
	end

	if (p1.y or 0) ~= (p2.y or 0) then
		return (p1.y or 0) < (p2.y or 0)
	end

	return (p1._order or 0) < (p2._order or 0)
end

__slotBeginBattleDrawScratch = function(p1)
	local v1, v5
	p1._renderDrawEntryPool = p1._renderDrawEntryPool or {}
	p1._renderDrawListScratch = p1._renderDrawListScratch or {}
	v1 = p1._renderDrawListScratch

	for v5 = #p1._renderDrawListScratch, 1, -1 do
		v1[v5] = nil
	end

	return v1
end

__slotAcquireBattleDrawEntry = function(p1, p2, p3)
	local v3, v4
	v3 = p1._renderDrawEntryPool
	v4 = v3[p3]

	if not v4 then
		v4 = {}
		v3[p3] = v4
	end

	p2[p3] = v4

	return v4
end

__slotPushRosterDrawEntry = function(p1, p2, p3, p4, p5, p6, p7, p8)
	local v8
	v8 = __slotAcquireBattleDrawEntry(p1, p2, p3)
	v8.idx = p8
	v8.ru = p7
	v8.sym = p6
	v8.x = p5
	v8.y = p4
	v8._order = p3
	v8._depth = nil
	v8.ref = nil
	v8.kind = nil
end

__slotPushBattleDrawEntry = function(p1, p2, p3, p4, p5, p6)
	local v6
	v6 = __slotAcquireBattleDrawEntry(p1, p2, p3)
	v6._order = p3
	v6.ref = p6
	v6.kind = p5
	v6.y = p4
	v6._depth = nil
	v6.idx = nil
	v6.ru = nil
	v6.sym = nil
	v6.x = nil
end

__slotAppendDepthSortedProjectiles = function(p1, p2, p3)
	local v3, v4, v6, v7, v8
	v3 = false

	if p1 then
		p1._hasUnitYProjectileDraw = false
	end

	v4 = ipairs
	v6 = p1 and p1.projectiles or {}

	for v7, v8 in v4(v6) do
		if v8.alive and (v8.spawnDelay or 0) <= 0 and (v8.bloodMoonSlash == true or v8.asset == "DunefangProjectile" or v8.ferretCourier == true or v8.razorscaleBlade == true or v8.starPriestessHammer == true or v8.grenadierBomb == true or v8.cleansingWave == true or v8.plainsHorse == true) then
			if v8.grenadierBomb or v8.cleansingWave or v8.plainsHorse then
				p1._hasUnitYProjectileDraw = true
			end

			v3 = true

			__slotPushBattleDrawEntry(p1, p2, p3 + 1, v8.y, "projectile", v8)
		end
	end

	if p1 then
		p1._hasDepthSortedProjectileDraw = v3
	end

	return p3
end

__slotProjectileOpaqueBottomY = function(p1, p2)
	local unit, v5, v6, v7
	if not p1 then
		return 0
	end

	if p1.ferretCourier then
		return require("src.ui.effects").ferret_courier.opaqueBottomY(p1, p2)
	end

	if p1.razorscaleBlade then
		return p1.y or 0
	end

	if p1.opaqueBottomAnchor then
		return p1.groundLockedY or p1.y or 0
	end

	if not (p2 and p2.projectiles and p2.projectiles[p1.asset]) then
		return p1.y or 0
	end

	if not (unit.bounds and unit.bounds[((p1.frame or 1) - 1) % (p1.animFrames or unit.frames or 1) + 1]) then
		return p1.y or 0
	end

	v6 = math.abs(p1.scale or 1)
	v7 = p1.rot or 0

	return (p1.y or 0) + math.abs(math.sin(v7)) * (v5.w or unit.frameW or 1) * v6 * 0.5 + math.abs(math.cos(v7)) * (v5.h or unit.frameH or 1) * v6 * 0.5
end

__slotEntityOpaqueBottomY = function(p1, p2, p3)
	local v3, v4, v5, v6
	if not p2 then
		return 0
	end

	if p1 and p1.entitySpriteBoundsWorld then
		v3, v4, v5, v6 = p1:entitySpriteBoundsWorld(p2, p3, false)

		if v4 and v6 then
			return v4 + v6
		end
	end

	return p2.y or 0
end

__slotBattleDrawEntryDepth = function(p1, p2, p3, p4, p5, p6)
	local v6, v7, v8, v9
	if p2.kind == "condemning_glow" then
		v7 = p2.ref.depthY

		if p6 and (not p1 or not p1._hasUnitYProjectileDraw and not p1._sortUnitsByBattleYForGroundVfx) then
			v7 = v6.groundY
		end

		if v6.occlusionTarget then
			v7 = math.max(v7, __slotBattleDrawEntryDepth(p1, {
				kind = "enemy",
				ref = v6.occlusionTarget
			}, p3, p4, p5, p6) + 0.01 + (v6.frontDepthOffset or 0))
		end

		return v7
	end

	if p2.kind == "projectile" and p2.ref and (p2.ref.cleansingWave or p2.ref.plainsHorse) then
		return p2.ref.depthY or p2.ref.y or 0
	end

	if p1 and p1._hasUnitYProjectileDraw and p2.kind ~= "vfx" then
		return p2.ref and p2.ref.y or 0
	end

	if p2.kind == "projectile" then
		if p6 then
			return __slotProjectileOpaqueBottomY(p2.ref, p3)
		end

		return p2.ref and p2.ref.y or 0
	end

	if p2.kind == "ally" then
		if p1 and p1._sortUnitsByBattleYForGroundVfx then
			return p2.ref and p2.ref.y or 0
		end

		if p6 then
			return __slotEntityOpaqueBottomY(p1, p2.ref, p4)
		end

		return p2.ref and p2.ref.y or 0
	end

	if p2.kind == "vfx" then
		v7 = p2.ref and (v6.depthY or v6.y) or 0

		if v6 and v6.opaqueDepthY and p6 and (not p1 or not p1._hasUnitYProjectileDraw and not p1._sortUnitsByBattleYForGroundVfx) then
			v7 = v6.opaqueDepthY
		end

		if v6 and v6.depthTarget then
			v7 = math.max(v7, __slotBattleDrawEntryDepth(p1, {
				kind = "enemy",
				ref = v6.depthTarget
			}, p3, p4, p5, p6) + 0.01)
		end

		return v7
	end

	v6 = p2.ref

	if p1 and p1._sortUnitsByBattleYForGroundVfx then
		return v6 and v6.y or 0
	end

	if p6 then
		return __slotEntityOpaqueBottomY(p1, v6, p5)
	end

	v8 = __slotStableEnemyDrawDepth(v6, v6 and p3 and p3.units and v6.skin and p3.units[v6.skin], p5)

	if v6 and v6._batMatronSummon and v6._batMatronMaster then
		v9 = v6._batMatronMaster
		v8 = math.max(v8, __slotStableEnemyDrawDepth(v9, p3 and p3.units and v9.skin and p3.units[v9.skin], p5) + 0.05)
	end

	return __slotAdjustGreatswordDismountChildDepth(v6, v8, p3, p5)
end

__slotClearBattleDrawScratch = function(p1)
	local v4
	for v4 = #p1, 1, -1 do
		p1[v4] = nil
	end
end

local getSharedBeamMesh = function()
	local v1, v2
	if caches.sharedBeamMesh ~= nil then
		return caches.sharedBeamMesh or nil
	end

	v1, v2 = pcall(love.graphics.newMesh, {
		{
			0,
			0,
			0,
			0,
			1,
			1,
			1,
			0
		},
		{
			1,
			0,
			1,
			0,
			1,
			1,
			1,
			0
		},
		{
			1,
			1,
			1,
			1,
			1,
			1,
			1,
			1
		},
		{
			0,
			1,
			0,
			1,
			1,
			1,
			1,
			1
		}
	}, "fan", "static")
	caches.sharedBeamMesh = v1 and v2 or false

	return caches.sharedBeamMesh or nil
end

local getSharedHorizontalFadeMesh = function()
	if not caches.sharedHorizontalFadeMesh then
		caches.sharedHorizontalFadeMesh = love.graphics.newMesh({
			{
				-0.5,
				0,
				0,
				0,
				1,
				1,
				1,
				0
			},
			{
				-0.5,
				1,
				0,
				1,
				1,
				1,
				1,
				0
			},
			{
				0,
				0,
				0.5,
				0,
				1,
				1,
				1,
				1
			},
			{
				0,
				1,
				0.5,
				1,
				1,
				1,
				1,
				1
			},
			{
				0.5,
				0,
				1,
				0,
				1,
				1,
				1,
				0
			},
			{
				0.5,
				1,
				1,
				1,
				1,
				1,
				1,
				0
			}
		}, "strip", "static")
	end

	return caches.sharedHorizontalFadeMesh
end

local getCloudQuad = function(p1, p2, p3)
	local v3, v4, v5
	if not p1 then
		return nil
	end

	v3 = p1:getWidth()
	v4 = p1:getHeight()

	if not not caches.cloudQuads[p1] then
		v5:setViewport(0, 0, p2, p3, v3, v4)
	else
		caches.cloudQuads[p1] = love.graphics.newQuad(0, 0, p2, p3, v3, v4)
	end

	return v5
end
local getPixelTextTintShader = function ()
		local v0, v1
		if caches.pixelTextTintShader ~= nil then
			return caches.pixelTextTintShader or nil
		end

		v0, v1 = pcall(love.graphics.newShader, [[
    extern vec4 tintColor;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      float a = Texel(tex, tc).a;
      return vec4(tintColor.rgb, tintColor.a * a);
    }
  ]])
		caches.pixelTextTintShader = v0 and v1 and v1 or false

		return caches.pixelTextTintShader or nil
	end

local printPixelTextTinted = function(p1, p2, p3, p4, p5, p6)
	local v6, v7, v8, v9, v10, v11
	v7 = love.graphics.getShader()
	v8, v9, v10, v11 = love.graphics.getColor()

	if not getPixelTextTintShader() or not v6.send then
		love.graphics.setColor(p6[1] or 1, p6[2] or 1, p6[3] or 1, p6[4] or 1)
		love.graphics.print(p1, p3, p4, 0, p5, p5)
	else
		v6:send("tintColor", {
			p6[1] or 1,
			p6[2] or 1,
			p6[3] or 1,
			p6[4] or 1
		})
		love.graphics.setShader(v6)
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.print(p1, p3, p4, 0, p5, p5)
	end

	love.graphics.setShader(v7)
	love.graphics.setColor(v8, v9, v10, v11)
end
_G.__slotPrintPixelTextTinted = printPixelTextTinted

_G.__slotDrawPixelTextUnifiedFade = function(p1, p2, p3, p4, p5, p6, p7, p8, p9, p10)
	local v10, v11, v12, v13, v14, v15, v16, v17, v18, v19
	if not p1 or not p2 then
		return
	end

	p5 = p5 or 1

	if math.max(0, math.min(1, p7 or 1)) <= 0 then
		return
	end

	v10 = math.floor(p3 + 0.5)
	v11 = math.floor(p4 + 0.5)

	if p10 and SlotPopupTextAtlas and SlotPopupTextAtlas.draw and SlotPopupTextAtlas.draw(p10, p1, p2, p5, v10, v11, p7) then
		return
	end

	v12 = love.graphics.getFont()
	v13 = love.graphics.getShader()
	v14, v15 = love.graphics.getBlendMode()
	v16, v17, v18, v19 = love.graphics.getColor()

	love.graphics.setBlendMode("alpha", "alphamultiply")
	love.graphics.setFont(p2)

	p8 = math.max(0, math.min(1, tonumber(p8) or 0))

	love.graphics.setShader()
	love.graphics.setColor(p8, p8, p8, p7)
	love.graphics.print(p1, v10 - 1, v11, 0, p5, p5)
	love.graphics.print(p1, v10 + 1, v11, 0, p5, p5)
	love.graphics.print(p1, v10, v11 - 1, 0, p5, p5)
	love.graphics.print(p1, v10, v11 + 1, 0, p5, p5)
	love.graphics.print(p1, v10 - 1, v11 - 1, 0, p5, p5)
	love.graphics.print(p1, v10 + 1, v11 - 1, 0, p5, p5)
	love.graphics.print(p1, v10 - 1, v11 + 1, 0, p5, p5)
	love.graphics.print(p1, v10 + 1, v11 + 1, 0, p5, p5)
	printPixelTextTinted(p1, p2, v10, v11, p5, {
		p6[1] or 1,
		p6[2] or 1,
		p6[3] or 1,
		p7
	})
	love.graphics.setBlendMode(v14, v15)
	love.graphics.setShader(v13)
	love.graphics.setFont(v12)
	love.graphics.setColor(v16, v17, v18, v19)
end

__slotDrawRichTextWithStatIcons = function(p1, p2, p3, p4)
	local v4, v5, v6, v7, getTooltipStatIcon, v9, v10, v11
	local v12, v13, v14, v17, v18
	p4 = p4 or {}
	p1 = tostring(p1 or "")

	if p1:find("{[^}]*$") then
		p1 = p1:gsub("{[^}]*$", "")
	end

	v4 = p4.font or love.graphics.getFont()
	v5 = p4.scale or 1
	v7 = p4.numberColor or (p4.bodyColor or {
		1,
		1,
		1,
		1
	})
	getTooltipStatIcon = require("src.data.assets").getTooltipStatIcon

	v9 = function(p1)
		local fn38, fn39, fn40, fn41, v52, v62, fn42, v8
		local v9, v10, v11, v12, v13, v14
		if p1 == "" then
			return
		end

		fn38 = function(p1)
			local v1, v2, v3
			if type(rawget(_G, "measureChineseMixedTextWidth")) == "function" then
				v2, v3 = pcall(v1, p1, v4)

				if v2 and type(v3) == "number" then
					return v3 * v5
				end
			end

			return v4:getWidth(p1) * v5
		end

		fn39 = function(p1)
			return tostring(p1 or ""):match("[%z-\\xc2-\\xf4][\\x80-\\xbf]*")
		end

		fn40 = function(p1)
			local v1, v2, v4, v5
			v1 = nil
			v2 = tostring
			v4 = p1 or ""
			v5 = "[%z-\\xc2-\\xf4][\\x80-\\xbf]*"

			for v5 in v2(v4):gmatch(v5) do
				v1 = v5
			end

			return v1
		end

		fn41 = function(p1)
			if type(p1) ~= "string" or p1 == "" then
				return nil
			end

			if #p1 ~= 1 or p1:byte() > 127 then
				return "nonAscii"
			end

			if p1:match("%s") then
				return "space"
			end

			if p1:match("%a") then
				return "letter"
			end

			if p1:match("%d") or p1 == "+" or p1 == "-" or p1 == "%" then
				return "number"
			end

			return "punct"
		end

		v52, v62 = nil

		fn42 = function(p1)
			local v1
			if not require("src.data.font_resolver").isChinese() then
				return 0
			end

			v1 = fn41(fn39(p1))

			if not v5 or not v1 or v1 == "space" then
				return 0
			end

			if v5 ~= "nonAscii" ~= (v1 ~= "nonAscii") then
				return 2 * v5
			end

			if v6 == "%" then
				return 2 * v5
			end

			return 0
		end

		v8 = function(p1, color)
			if tostring(p1 or "") == "" then
				return
			end

			p1 = tostring(p1 or "")
			p2 = p2 + fn42(p1)

			love.graphics.setColor(color)
			love.graphics.print(p1, p2, p3, 0, v5, v5)

			p2 = p2 + math.floor(fn38(p1) + 0.5)
			v6 = fn40(p1) or v6
			v5 = fn41(v6) or v5
		end

		v9 = 1

		while v9 <= #p1 do
			v10, v11 = string.find(p1, "[%+%-]?%d[%d,%.]*", v9)

			if not v10 then
				require("src.ui.widgets").text_color.drawTerms(p1:sub(v9), p4.termColors, v6, v8)

				break
			end

			if v9 < v10 then
				require("src.ui.widgets").text_color.drawTerms(p1:sub(v9, v10 - 1), p4.termColors, v6, v8)
			end

			v12 = v11
			v13 = p1:sub(v12 + 1, v12 + 1)

			if v13 == "%" or v13 == "x" or v13 == "X" then
				v12 = v12 + 1
			end

			v14 = p1:sub(v10, v12)

			v8(v14, (not p4.numberFilter or p4.numberFilter(v14, p1, v12)) and v7 or v6)

			v9 = v12 + 1
		end
	end

	v10 = 1

	while v10 <= #p1 do
		v11, v12, v13 = string.find(p1, "{([%w_%-]+%.png)}", v10)

		if not v11 then
			v9(p1:sub(v10))

			break
		end

		if v10 < v11 then
			v9(p1:sub(v10, v11 - 1))
		end

		if not getTooltipStatIcon(p4.assets, v13:sub(1, -5)) then
			v9("{" .. v13 .. "}")
		else
			v18 = p3 + math.floor(((type(rawget(_G, "getChineseLatinFallbackFont")) == "function" and _G.getChineseLatinFallbackFont(v4) or v4):getHeight() * v5 - v14:getHeight() * (p4.iconScale or 1)) * 0.5 + 0.5) + (p4.iconOffsetY or 1)

			if p4.outline ~= false and v13 ~= "originite.png" and (not p4.noOutline or not p4.noOutline[v13]) then
				if __slotRichTextIconOutlineShader == nil then
					__slotRichTextIconOutlineShader = (function ()
						local v0, v1
						v0, v1 = pcall(love.graphics.newShader, [[
            extern vec2 texelStep;
            extern vec4 outlineColor;
            extern float threshold;
            vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
              float a0 = Texel(tex, tc).a;
              if (a0 <= threshold) {
                vec2 s = texelStep;
                float aL = Texel(tex, tc + vec2(-s.x, 0.0)).a;
                float aR = Texel(tex, tc + vec2( s.x, 0.0)).a;
                float aU = Texel(tex, tc + vec2(0.0, -s.y)).a;
                float aD = Texel(tex, tc + vec2(0.0,  s.y)).a;
                if (max(max(aL, aR), max(aU, aD)) > threshold) {
                  return outlineColor;
                }
              }
              return vec4(0.0);
            }
            ]])

						return v0 and v1 or false
					end)()
				end

				if __slotRichTextIconOutlineShader then
					love.graphics.setShader(__slotRichTextIconOutlineShader)
					__slotRichTextIconOutlineShader:send("texelStep", {
						1 / math.max(1, v14:getWidth() * v17),
						1 / math.max(1, v14:getHeight() * v17)
					})
					__slotRichTextIconOutlineShader:send("outlineColor", p4.outlineColor or {
						0.1294117647,
						0.0980392157,
						0.1333333333,
						1
					})
					__slotRichTextIconOutlineShader:send("threshold", 0.02)
					love.graphics.setColor(1, 1, 1, v6[4] or 1)
					love.graphics.draw(v14, math.floor(p2 + 0.5), v18, 0, v17, v17)
					love.graphics.setShader(love.graphics.getShader())
				end
			end

			love.graphics.setColor(1, 1, 1, v6[4] or 1)
			love.graphics.draw(v14, math.floor(p2 + 0.5), v18, 0, v17, v17)

			p2 = p2 + math.floor(v14:getWidth() * v17 + (v13 == "fire.png" and 2 or p4.iconGapPx or iconGapPx) + 0.5)
		end

		v10 = v12 + 1

		if v14 then
			v10 = v10 + #(p1:sub(v10):match("^[ \t]*") or "")
		end
	end

	love.graphics.setColor(1, 1, 1, 1)

	return p2
end

__slotRichTextWidthWithStatIcons = function(p1, p2)
	local v2, v3, getTooltipStatIcon, v5, v6, v7, v8, v9
	local v10, v11
	p2 = p2 or {}
	p1 = tostring(p1 or "")
	v2 = p2.font or love.graphics.getFont()
	v3 = p2.scale or 1
	getTooltipStatIcon = require("src.data.assets").getTooltipStatIcon
	v5 = 0

	v6 = function(p1)
		local v1, v22, v32
		p1 = tostring(p1 or "")

		if type(rawget(_G, "measureChineseMixedTextWidth")) == "function" then
			v22, v32 = pcall(v1, p1, v2)

			if v22 and type(v32) == "number" then
				return math.floor(v32 * v3 + 0.5)
			end
		end

		return math.floor(v2:getWidth(p1) * v3 + 0.5)
	end

	v7 = 1

	while v7 <= #p1 do
		v8, v9, v10 = string.find(p1, "{([%w_%-]+%.png)}", v7)

		if not v8 then
			v5 = v5 + v6(p1:sub(v7))

			break
		end

		if v7 < v8 then
			v5 = v5 + v6(p1:sub(v7, v8 - 1))
		end

		v5 = getTooltipStatIcon(p2.assets, v10:sub(1, -5)) and v5 + math.floor(v11:getWidth() * (p2.iconScale or 1) + (v10 == "fire.png" and 2 or p2.iconGapPx or iconGapPx) + 0.5) or v5 + v6("{" .. v10 .. "}")
		v7 = v9 + 1

		if v11 then
			v7 = v7 + #(p1:sub(v7):match("^[ \t]*") or "")
		end
	end

	return v5
end

__slotWrapRichTextWithStatIcons = function(p1, p2, p3)
	p3 = p3 or {}

	return require("src.ui.widgets").text_wrap.wrap(p1, p2, function (p1)
		return __slotRichTextWidthWithStatIcons(p1, p3)
	end)
end

local getImageOutlineShader, getAlphaMaskTintShader, getWhiteFlashShader, getFortifySparkShader, getFortifyRimShader  

local getCoreResourceOutlineShader = function()
	local v0, v1
	if caches.coreResourceOutlineShader ~= nil then
		return caches.coreResourceOutlineShader or nil
	end

	v0, v1 = pcall(love.graphics.newShader, [[
    extern vec2 texelStep;
    extern vec4 outlineColor;
    extern float threshold;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      float a0 = Texel(tex, tc).a;
      if (a0 <= threshold) {
        vec2 s = texelStep;
        float aL = Texel(tex, tc + vec2(-s.x, 0.0)).a;
        float aR = Texel(tex, tc + vec2( s.x, 0.0)).a;
        float aU = Texel(tex, tc + vec2(0.0, -s.y)).a;
        float aD = Texel(tex, tc + vec2(0.0,  s.y)).a;
        if (max(max(aL, aR), max(aU, aD)) > threshold) {
          return outlineColor;
        }
      }
      return vec4(0.0);
    }
  ]])
	caches.coreResourceOutlineShader = v0 and v1 and v1 or false

	return caches.coreResourceOutlineShader or nil
end

local cores = require("src.game.cores")
local item = require("src.game.item")
local stone = require("src.game.stone")
local quest = require("src.game.quest")

local countImprints = function(p1, p2)
	local v2, v6, v7
	if not (p1 and p1.imprints) then
		return false
	end

	for v6, v7 in pairs(v2) do
		if v7 and v7.id == p2 then
			return true
		end
	end

	return false
end

local drawAwakeningBasicVisual = function(p1, p2, p3, p4, p5, p6, p7, p8)
	local v8, v10, v11, v12, v13, v14, v15, v16
	if p1 then
		p3, p4, p5, p6 = require("src.game.awakening").basicVisual(p1, p3, p4, p5, p6)
	end

	if (p1 and tonumber(p1._spaceKnightWindupFacing) or p1 and p1.facing or 1) == -1 then
		v10, v11, v12, v13 = p2:getViewport()
		v14 = math.abs(p5)
		v15 = math.abs(p6)

		if (not p7 or p7 == 0) and (not p8 or p8 == 0) then
			p3 = p3 + v12 * 0.5 * v14
			p4 = p4 + v13 * 0.5 * v15

			if p1 and p1._turnShiftPx then
				p3 = p3 + math.floor(v16 * v14 + 0.5)
			end
		end

		p5 = -v14
	elseif v8 then
		p5 = math.abs(p5)
	end

	if p1 and p1._jumpYOffset then
		p4 = p4 - p1._jumpYOffset
	end

	if p1 and p1._shakeX then
		p3 = p3 + p1._shakeX
	end

	if p1 and p1.skill and p1.skill.kind == "BurstThrust" then
		p3 = p3 + require("src.game.unit_abilities").burst_thrust.windupOffset(p1, math.abs(p5 or 1))
	end

	if p1 and p1.skill and p1.skill.kind == "VictorySignal" then
		p3 = p3 + require("src.game.unit_abilities").victory_signal.offset(p1, math.abs(p5 or 1))
	end

	if p1 and p1.skill and p1.skill.kind == "ShatterCannon" then
		p3 = p3 + require("src.ui.effects").shatter_cannon.offset(p1, math.abs(p5 or 1))
	end

	return p3, p4, p5, p6, p7, p8
end

local getUniformSpriteAnchor = function(p1, p2)
	local spriteAnchor
	spriteAnchor = require("src.ui.widgets").sprite_anchor.uniformScale(p2, p1)

	return spriteAnchor, spriteAnchor
end

local getUnitSubclass = function(unit, p2, p3)
	if unit and (unit.subclass == "마그누스" or unit.subclassName == "마그누스" or unit.subclassKey == "마그누스") then
		return true
	end

	if p3 and p3.units and p3.units["마그누스"] and p2 == p3.units["마그누스"] then
		return true
	end

	return false
end

local idleCenterOffsetX = function(unit, p2)
	local v2
	if not unit or not unit.bounds or not unit.bounds.idle or not unit.bounds.idle[1] then
		return 0
	end

	v2 = unit.bounds.idle[1]

	return (v2.x + v2.w * 0.5 - (unit.frameW or 0) * 0.5) * (p2 or 1)
end

local frameCenterOffsetX = function(unit, p2, p3, p4)
	local v4
	if not (unit.bounds[p2] and unit.bounds[p2][p3] or unit.bounds.idle and unit.bounds.idle[1]) then
		return 0
	end

	return (v4.x + v4.w * 0.5 - (unit.frameW or 0) * 0.5) * (p4 or 1)
end

local isShieldGnoll = function(unit)
	if not unit then
		return false
	end

	return tostring(unit.skin or ""):find("Shield Gnoll", 1, true) or tostring(unit.kind or ""):find("Shield Gnoll", 1, true) or tostring(unit.name or ""):find("Shield Gnoll", 1, true)
end

_G.__slotDrawShieldGnollOrb = function(p1, unit, p3, p4, p5, p6, p7, p8, p9, p10)
	local v10, v11, v12, v13, v14, v15, v18, v19
	local v20, v21, v22, v23, v24, v25, fn60, v27
	local v28, v29, v31, v32, v33, v34, v35, v36
	local v37, v38, v39, v44, v45, v46, v49, v50
	local v51, v52, v53, v55, v56, v57, v59, v60
	local v67, v68, v69, v70, v71, v72, v73, v75
	if not isShieldGnoll(p1) then
		return
	end

	v10 = p1.shieldBlockCharges
	v11 = p1.shieldOrbBreakT or 0

	if not (v10 == nil or (v10 or 0) > 0) and v11 <= 0 then
		return
	end

	p7 = p7 or 1
	p8 = p8 or 1
	p9 = p9 or 0
	p10 = p10 or 0
	v13 = unit and unit.frameW or 32
	v14 = unit and unit.frameH or 32
	v15 = nil

	if unit and unit.bounds then
		v15 = unit.bounds[p3] and unit.bounds[p3][p4] or unit.bounds.idle and unit.bounds.idle[1]
	end

	v18 = v15 and v15.w or v13
	v19 = v15 and v15.h or v14
	v20 = p5 + ((require("src.ui.widgets").sprite_anchor.idleFootX(unit) or (v15 and v15.x or 0) + v18 * 0.5) - p9) * p7
	v21 = p6 + ((v15 and v15.y or 0) + v19 * 0.5 - p10) * p8
	v23 = love.graphics.getLineWidth()
	v24, v25 = love.graphics.getBlendMode()

	love.graphics.setBlendMode("alpha")

	fn60 = function(p1)
		local v1
		v1 = p1

		return function ()
			v1 = (v1 * 1103515245 + 12345) % 2147483648.0

			return v1 / 2147483648.0
		end
	end

	v27 = function(p1, p2, p3, p4)
		local v4, v5, v6, v7, v8, v9, v10, v11
		local v12, v13, v14, v15, v19, v20, v23
		v4 = fn60(p4)
		v5 = v4() * math.pi * 2
		v6 = (v4() - 0.5) * p3 * 0.35
		v7 = p1 + math.cos(v5) * v6
		v8 = p2 + math.sin(v5) * v6
		v9 = -math.sin(v5)
		v10 = math.cos(v5)
		v11 = math.sqrt(math.max(0, p3^2 - v6^2))
		v12 = 5
		v13 = {
			{
				x = v7 - v9 * v11,
				y = v8 - v10 * v11
			},
			[v12] = {
				x = v7 + v9 * v11,
				y = v8 + v10 * v11
			}
		}
		v14 = math.cos(v5)
		v15 = math.sin(v5)

		for v19 = 2, v12 - 1 do
			v20 = (v19 - 1) / (v12 - 1)
			v23 = (v4() - 0.5) * p3 * 0.22
			v13[v19] = {
				x = v7 + v9 * v11 * (2 * v20 - 1) + v14 * v23,
				y = v8 + v10 * v11 * (2 * v20 - 1) + v15 * v23
			}
		end

		return v13, v5, v6
	end

	v28 = function(p1, p2, p3, p4, p5, p6)
		local v6, v7, v10, v11, v12, v17, v19, v20
		local v21, v22, v23, v24
		love.graphics.setLineWidth(math.max(1, math.floor(math.abs(p6 or 1) + 0.5)) * 2.2)
		love.graphics.setColor(0.3, 0.85, 1, 0.22 * p5)

		for v10 = 1, #p1 - 1 do
			love.graphics.line(p1[v10].x, p1[v10].y, p1[v10 + 1].x, p1[v10 + 1].y)
		end

		love.graphics.setLineWidth(v6 * 1.5)

		v10 = 0.1

		love.graphics.setColor(0.02, v10, 0.2, 0.55 * p5)

		for v10 = 1, #p1 - 1 do
			love.graphics.line(p1[v10].x - 0.5, p1[v10].y - 0.5, p1[v10 + 1].x - 0.5, p1[v10 + 1].y - 0.5)
		end

		love.graphics.setLineWidth(v6 * 0.8)

		v10 = 1

		love.graphics.setColor(1, v10, 1, 0.95 * p5)

		for v10 = 1, #p1 - 1 do
			love.graphics.line(p1[v10].x, p1[v10].y, p1[v10 + 1].x, p1[v10 + 1].y)
		end

		v7 = fn60(p4 * 7 + 13)

		love.graphics.setLineWidth(v6 * 0.6)

		for v11 = 2, #p1 - 1 do
			v12 = p1[v11]

			for v17 = 1, 1 + math.floor(v7() * 2) do
				v19 = p2 + (v7() > 0.5 and 1 or -1) * math.pi * 0.5 + (v7() - 0.5) * 0.8
				v20 = p3 * (0.12 + v7() * 0.12)

				love.graphics.setColor(0.9, 0.98, 1, 0.85 * p5)
				love.graphics.line(v12.x, v12.y, v12.x + math.cos(v19) * v20, v12.y + math.sin(v19) * v20)

				if v7() > 0.4 then
					v23 = v19 + (v7() - 0.5) * 1
					v24 = v20 * 0.6

					love.graphics.line(v21, v22, v21 + math.cos(v23) * v24, v22 + math.sin(v23) * v24)
				end
			end
		end
	end

	v29 = math.max(v18 * math.abs(p7), v19 * math.abs(p8)) * 0.5

	if v12 then
		v31 = math.max(0, math.min(1, (p1.shieldOrbPulseT or 0) / 0.28))
		v29 = v22 * (1 + 0.035 * (0.5 + 0.5 * math.sin(love.timer.getTime() * 5.5)) + 0.1 * v31)

		love.graphics.setColor(0.25, 0.65, 0.95, 0.14 + 0.08 * v31)
		love.graphics.circle("fill", v20, v21, v29, 36)
		love.graphics.setColor(0.4, 0.8, 1, 0.06)
		love.graphics.circle("fill", v20, v21, v29 * 0.92, 36)
		love.graphics.setLineWidth(math.max(1, math.floor(math.abs(p7) * 0.6 + 0.5)))
		love.graphics.setColor(0.6, 0.88, 1, 0.65 + 0.2 * v31)
		love.graphics.circle("line", v20, v21, v29, 36)
		love.graphics.setLineWidth(1)
		love.graphics.setColor(0.85, 0.95, 1, 0.4)
		love.graphics.circle("line", v20, v21, v29 + 1, 36)
		love.graphics.setColor(1, 1, 1, 0.35 + 0.15 * v31)
		love.graphics.setLineWidth(math.max(1, math.floor(math.abs(p7) * 0.4 + 0.5)))
		love.graphics.arc("line", "open", v20, v21, v29 * 0.86, math.pi * 1.05, math.pi * 1.45, 16)
		love.graphics.setColor(1, 1, 1, 0.65)
		love.graphics.circle("fill", v20 - v29 * 0.38, v21 - v29 * 0.38, v29 * 0.12, 16)
		love.graphics.setColor(0.3, 0.7, 1, 0.25)
		love.graphics.arc("line", "open", v20, v21, v29 * 0.9, math.pi * 0.05, math.pi * 0.45, 16)

		if v10 == 1 then
			if not p1.shieldOrbSeed then
				p1.shieldOrbSeed = love.math.random(1, 100000)
			end

			v34 = p1.shieldOrbSeed
			v35, v36, v37 = v27(v20, v21, v29, v34)

			v28(v35, v36, v29, v34, 1, p7)
		end
	end

	if v11 > 0 then
		v31 = 1 - (1 - (1 - math.max(0, math.min(1, v11 / 0.45))))^3

		if not p1.shieldOrbSeed then
			p1.shieldOrbSeed = love.math.random(1, 100000)
		end

		v33 = fn60(p1.shieldOrbSeed * 23 + 203)

		love.graphics.setColor(0.7, 0.92, 1, (1 - v31) * 0.65)
		love.graphics.setLineWidth(math.max(1, math.floor(math.abs(p7) * 0.8)))
		love.graphics.circle("line", v20, v21, v22 * (1 + v31 * 0.35), 36)

		if v31 < 0.35 then
			love.graphics.setColor(1, 1, 1, (1 - v31 / 0.35) * 0.8)
			love.graphics.circle("fill", v20, v21, v22 * (0.2 + v31 * 0.6), 24)
		end

		v36, v37, v38 = v27(v20, v21, v22, v32)
		v39 = v31 * v22 * 0.5
		v44 = v20 + math.cos(v37 + math.pi) * v39
		v45 = v21 + math.sin(v37 + math.pi) * v39
		v46 = 1 - v31

		love.graphics.setColor(0.25, 0.65, 0.95, 0.14 * v46)
		love.graphics.arc("fill", v44, v45, v22, v37 + math.pi * 0.5, v37 + math.pi * 1.5, 18)
		love.graphics.setColor(0.4, 0.8, 1, 0.06 * v46)
		love.graphics.arc("fill", v44, v45, v22 * 0.92, v37 + math.pi * 0.5, v37 + math.pi * 1.5, 18)
		love.graphics.setLineWidth(math.max(1, math.floor(math.abs(p7) * 0.6 + 0.5)))
		love.graphics.setColor(0.6, 0.88, 1, 0.65 * v46)
		love.graphics.arc("line", "open", v44, v45, v22, v37 + math.pi * 0.5, v37 + math.pi * 1.5, 18)
		love.graphics.setLineWidth(1)
		love.graphics.setColor(0.85, 0.95, 1, 0.4 * v46)
		love.graphics.arc("line", "open", v44, v45, v22 + 1, v37 + math.pi * 0.5, v37 + math.pi * 1.5, 18)
		love.graphics.setColor(1, 1, 1, 0.35 * v46)
		love.graphics.setLineWidth(math.max(1, math.floor(math.abs(p7) * 0.4 + 0.5)))
		love.graphics.arc("line", "open", v44, v45, v22 * 0.86, v37 + math.pi * 1.05, v37 + math.pi * 1.45, 16)
		love.graphics.setColor(1, 1, 1, 0.65 * v46)
		love.graphics.circle("fill", v44 + math.cos(v37 + math.pi * 1.25) * v22 * 0.54, v45 + math.sin(v37 + math.pi * 1.25) * v22 * 0.54, v22 * 0.12, 16)
		v28(v27(v44, v45, v22, v32), v37, v22, v32, v46, p7)

		v44 = v20 + math.cos(v37) * v39
		v45 = v21 + math.sin(v37) * v39
		v46 = 1 - v31

		love.graphics.setColor(0.25, 0.65, 0.95, 0.14 * v46)
		love.graphics.arc("fill", v44, v45, v22, v37 - math.pi * 0.5, v37 + math.pi * 0.5, 18)
		love.graphics.setColor(0.4, 0.8, 1, 0.06 * v46)
		love.graphics.arc("fill", v44, v45, v22 * 0.92, v37 - math.pi * 0.5, v37 + math.pi * 0.5, 18)
		love.graphics.setLineWidth(math.max(1, math.floor(math.abs(p7) * 0.6 + 0.5)))
		love.graphics.setColor(0.6, 0.88, 1, 0.65 * v46)
		love.graphics.arc("line", "open", v44, v45, v22, v37 - math.pi * 0.5, v37 + math.pi * 0.5, 18)
		love.graphics.setLineWidth(1)
		love.graphics.setColor(0.85, 0.95, 1, 0.4 * v46)
		love.graphics.arc("line", "open", v44, v45, v22 + 1, v37 - math.pi * 0.5, v37 + math.pi * 0.5, 18)
		love.graphics.setColor(0.3, 0.7, 1, 0.25 * v46)
		love.graphics.arc("line", "open", v44, v45, v22 * 0.9, v37 + math.pi * 0.05, v37 + math.pi * 0.45, 16)

		v49 = v44
		v50 = v27(v49, v45, v22, v32)

		v28(v50, v37, v22, v32, v46, p7)

		v45 = fn60(v32 * 3 + 17)

		for v49, v50 in ipairs({
			2,
			3,
			4
		}) do
			v51 = v36[v50]
			v52 = (v49 % 2 == 0 and v37 or v37 + math.pi) + (v45() - 0.5) * 0.3
			v55 = v22 * (0.3 + v45() * 0.35)
			v56 = v51.x + math.cos(v52) * v55 * v31
			v57 = v51.y + math.sin(v52) * v55 * v31
			v59 = (v45() - 0.5) * 4 * v31
			v60 = v22 * (0.24 + v45() * 0.16)

			v67 = function(p1, p2)
				return v56 + p1 * math.cos(v59) - p2 * math.sin(v59), v57 + p1 * math.sin(v59) + p2 * math.cos(v59)
			end

			v68, v69 = v67(0, -v60 * 0.6)
			v70, v71 = v67(-v60 * 0.45, v60 * 0.45)
			v72, v73 = v67(v60 * 0.45, v60 * 0.3)

			love.graphics.setColor(0.75, 0.92, 1, (1 - v31) * 0.55)
			love.graphics.polygon("fill", v68, v69, v70, v71, v72, v73)

			v75 = (1 - v31) * 0.9

			love.graphics.setLineWidth(math.max(1, math.floor(math.abs(p7) * 1.5)))
			love.graphics.setColor(0.3, 0.8, 1, 0.4 * v75)
			love.graphics.polygon("line", v68, v69, v70, v71, v72, v73)
			love.graphics.setLineWidth(1)
			love.graphics.setColor(1, 1, 1, v75)
			love.graphics.polygon("line", v68, v69, v70, v71, v72, v73)
		end

		love.graphics.setLineWidth(1.5)

		for v50 = 1, 6 do
			v51 = v50 / v46 * math.pi * 2 + (v33() - 0.5) * 0.3
			v52 = v22 * (0.2 + v31 * 0.4)
			v53 = v22 * (0.5 + v31 * 0.8)

			love.graphics.setColor(0.85, 0.95, 1, (1 - v31) * 0.75)
			love.graphics.line(v20 + math.cos(v51) * v52, v21 + math.sin(v51) * v52, v20 + math.cos(v51) * v53, v21 + math.sin(v51) * v53)
		end
	end

	love.graphics.setBlendMode(v24, v25)
	love.graphics.setLineWidth(v23)
	love.graphics.setColor(1, 1, 1, 1)
end

local getUnitBounds = function(unit, p2)
	local v2
	if not unit or not unit.bounds or not unit.bounds.idle or not unit.bounds.idle[1] then
		return nil
	end

	v2 = unit.bounds.idle[1]

	return (v2.y + v2.h or 0) * (p2 or 1)
end

local getMagnusSpriteOffset = function(p1, p2)
	local v2, v5
	v2 = p1 and p1.battle and p1.battle.magnusSpriteOffset
	v5 = p2 or 1

	return math.floor((v2 and v2.x or -3) * v5 + 0.5), math.floor((v2 and v2.y or -1) * v5 + 0.5)
end

local fortifyPulse = function(p1)
	local v1, v3, v4
	if not (p1 and p1._fortifyPulseStart) then
		return nil
	end

	if love.timer.getTime() - v1 < 0 then
		return nil
	end

	if v3 > 0.35 then
		return nil
	end

	return math.pow(1 - v3 / v4, 1.5)
end

local drawFortifyEffect = function(p1, p2, unit, p4, p5, p6, p7, p8, p9)
	local v9, v10, v11, v12, v13, v14, v15, v16
	if not countImprints(p2, "fortify") then
		return
	end

	if not unit or not unit.image or not unit.quads or not unit.quads[p4] then
		return
	end

	if (fortifyPulse(p2) or 0) < 0.01 then
		return
	end

	if not unit.quads[p4][p5] then
		return
	end

	v11, v12 = nil
	p6, p7, p8, p9, v11, v12 = drawAwakeningBasicVisual(p2, v10, p6, p7, p8, p9)
	v13 = love.graphics.getBlendMode()

	if getFortifyRimShader() then
		v15, v16 = unit.image:getDimensions()

		love.graphics.setBlendMode("add", "alphamultiply")
		love.graphics.setShader(v14)
		v14:send("u_texSize", {
			v15,
			v16
		})
		v14:send("u_strength", 0.8 * v9)
		v14:send("u_color", {
			1,
			1,
			1
		})
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(unit.image, v10, p6, p7, 0, p8, p9, v11, v12)
		love.graphics.setShader()
		love.graphics.setBlendMode(v13)
	end
end

local drawBraceEffect = function(p1, p2, unit, p4, p5, p6, p7, p8, p9, p10, p11)
	local v11, v12, v14, v15, v16, v17, braceCharge, v19
	local v20
	if not p2 or not p2._braceVFXVisible then
		return
	end

	if not countImprints(p2, "brace") and (not p2.skin or p2.skin ~= "Orc_War_Chief" and p2.skin ~= "오크 족장") then
		return
	end

	if not unit or not unit.image then
		return
	end

	v11 = p4

	if not unit.quads or not unit.quads[v11] then
		v11 = "idle"
	end

	if not unit.quads or not unit.quads[v11] then
		return
	end

	v12 = unit.quads[v11]

	if not v12[math.max(1, math.min(p5 or 1, #v12))] then
		return
	end

	p6, p7, p8, p9, v19, p11 = drawAwakeningBasicVisual(p2, v14, p6, p7, p8, p9, p10, p11)
	p10 = v19 or 0
	p11 = p11 or 0
	v16 = 0.5 + 0.5 * math.sin(love.timer.getTime() * 12)

	if getAlphaMaskTintShader() then
		love.graphics.setShader(v17)
		v17:send("u_tint", {
			0.9,
			0.95,
			1
		})
		v17:send("u_alpha", 0.12 + 0.08 * v16)
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(unit.image, v14, p6, p7, 0, p8, p9, p10, p11)
		love.graphics.setShader()
	end

	braceCharge = require("src.ui.effects").brace_charge
	v19, v20 = braceCharge.anchor(unit, p6, p7, p8, p9, p10, p11)

	braceCharge.drawLines(v19, v20, p8, v15)
	love.graphics.setColor(1, 1, 1, 1)
end

local drawRelentlessEffect = function(p1, p2, unit, p4, p5, p6, p7, p8, p9, p10, p11)
	local v11, v12, v13, v14, v15, v16, v17, v18
	local v19, v20, v22, v23, v24, v25, v26, v27
	local v28, v31, v33, v37, v41
	if not p2 then
		return
	end

	if (tonumber(p2._relentlessStacks or 0) or 0) <= 0 then
		return
	end

	if not unit or not unit.image then
		return
	end

	v12 = p4

	if not unit.quads or not unit.quads[v12] then
		v12 = "idle"
	end

	if not unit.quads or not unit.quads[v12] then
		return
	end

	v13 = unit.quads[v12]

	if not v13[math.max(1, math.min(p5 or 1, #v13))] then
		return
	end

	p6, p7, p8, p9, v20, p11 = drawAwakeningBasicVisual(p2, v15, p6, p7, p8, p9, p10, p11)
	p10 = v20 or 0
	p11 = p11 or 0
	v16 = love.timer.getTime()
	v17 = love.graphics.getBlendMode()

	love.graphics.setBlendMode("add")

	v18 = v11 * 0.4
	v19 = (math.random() - 0.5) * v18
	v20 = (math.random() - 0.5) * v18

	for v25 = 1, math.min(3, math.floor(v11 / 2) + 1) do
		v26 = v16 * 15 + v25 * 2.1
		v27 = (1 + v11 * 0.2) * v25

		love.graphics.setColor(1, 0.3, 0.1, (0.12 + v11 * 0.02) / v25)
		love.graphics.draw(unit.image, v15, p6 + math.cos(v26) * v27 + v19, p7 + math.sin(v26) * v27 + v20, 0, p8, p9, p10, p11)
	end

	if v11 >= 1 then
		v22 = unit.frameW * 0.5
		v23 = unit.frameH * 0.5

		if unit.bounds and unit.bounds[v12] and unit.bounds[v12][v14] then
			v22 = v24.x + v24.w * 0.5
			v23 = v24.y + v24.h * 0.5
		end

		v25 = p6 + (v22 - (p10 or 0)) * p8
		v26 = p7 + (v23 - (p11 or 0)) * p9

		if v11 >= 6 then
			v28 = math.max(3, math.floor(4 * math.abs(p8) + 0.5)) * (0.85 + 0.15 * math.sin(v16 * 15))

			love.graphics.setColor(1, 0.4, 0, 0.25)
			love.graphics.rectangle("fill", math.floor(v25 - v28 / 2), math.floor(v26 - v28 / 2), math.floor(v28), math.floor(v28))
		end

		for v31 = 1, math.min(8, math.floor(v11 / 2) + 2) do
			v33 = (v16 * (0.8 + v31 % 3 * 0.25) + v31 * 0.23) % 1
			v37 = v26 + 8 * math.abs(p9)

			love.graphics.setColor(1, 0.7 * (1 - v33), 0.1, (1 - v33) * math.min(1, v11 * 0.15) * 0.7)

			v41 = math.max(2, math.floor(2 * math.abs(p8) + v31 % 2 * 1 + 0.5))

			love.graphics.rectangle("fill", math.floor(v25 + math.sin(v16 * 4 + v31) * 4 * math.abs(p8) + (v31 % 3 - 1) * 3 * math.abs(p8) - v41 / 2), math.floor(v37 + (v26 - 16 * math.abs(p9) - v37) * v33 - v41 / 2), v41, v41)
		end
	end

	love.graphics.setBlendMode(v17)
	love.graphics.setColor(1, 1, 1, 1)
end

local drawCombatNumber = function(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	local v9, v10, v12, v16, v17, v18, v19, v20
	local v21, v22, v23, v24, v25, v26, v28, v29
	local v30, v31, v32, v33, v34, v35, v36, v37
	local v38, v39
	if not p1 or #p1 == 0 then
		return
	end

	v9 = p9 and p9.combatNumberFont or p9 and p9.fontInfo and p9.fontInfo.path == require("src.data.font_resolver").resolve("src/data/font/Galmuri9W.fnt") and p9.font or love.graphics.getFont()
	v10 = 8
	v12 = p5 + (v9 and v9:getHeight() or 10) * p3 + p7

	for v16 = #p1, 1, -1 do
		v17 = p1[v16]
		v19 = 8 * p3
		v21 = 0.8
		v22 = 0
		v23 = 1

		if math.min(1, v17.t / v17.dur) < 0.2 then
			v24 = v18 / v20
			v22 = v19 * (1 - v24)
			v23 = v24
		elseif v21 < v18 then
			v24 = (v18 - v21) / (1 - v21)
			v22 = v19 * v24
			v23 = 1 - v24
		end

		v24 = v12 + (v16 - 1) * (v10 + 1) * p3 + v22
		v25 = v17.amt or 0
		v26 = v25 >= 0
		v28 = (v26 and "+" or "-") .. tostring(math.abs(v25))
		v29, v30, v31 = p8(v26)

		if v9 then
			love.graphics.setFont(v9)
		end

		v32 = p3
		v33 = v9 and v9:getWidth(v28) or 0
		v34 = nil
		v35 = math.floor((p6 == "center" and p4 - math.floor(v33 * v32 / 2 + 0.5) or p6 == "right" and p4 - math.floor(v33 * v32 + 0.5) or p4) + 0.5)
		v36 = math.floor(v24 + 0.5)
		v37 = math.min(1, (v23 or 1) * 0.78)

		if type(rawget(_G, "__slotDrawPixelTextUnifiedFade")) ~= "function" then
			v39 = 1

			love.graphics.setColor(0, 0, 0, v37)
			love.graphics.print(v28, v35 - v39, v36, 0, v32, v32)
			love.graphics.print(v28, v35 + v39, v36, 0, v32, v32)
			love.graphics.print(v28, v35, v36 - v39, 0, v32, v32)
			love.graphics.print(v28, v35, v36 + v39, 0, v32, v32)
			love.graphics.print(v28, v35 - v39, v36 - v39, 0, v32, v32)
			love.graphics.print(v28, v35 + v39, v36 - v39, 0, v32, v32)
			love.graphics.print(v28, v35 - v39, v36 + v39, 0, v32, v32)
			love.graphics.print(v28, v35 + v39, v36 + v39, 0, v32, v32)
			love.graphics.setColor(v29, v30, v31, v23)
			love.graphics.print(v28, v35, v36, 0, v32, v32)
		else
			v38(v28, v9, v35, v36, v32, {
				v29,
				v30,
				v31
			}, math.max(v23, v37), 0, false, v17)
		end
	end

	love.graphics.setColor(1, 1, 1, 1)
end

local slotMeasureUiTextWidth = function(p1, p2)
	local v2, v3, v4
	p2 = tostring(p2 or "")

	if type(rawget(_G, "measureChineseMixedTextWidth")) == "function" then
		v3, v4 = pcall(v2, p2, p1)

		if v3 and type(v4) == "number" then
			return v4
		end
	end

	return p1 and p1:getWidth(p2) or 0
end
_G.__slotMeasureUiTextWidth = slotMeasureUiTextWidth

local slotMeasureUiTextHeight = function(p1)
	local v1, v2, v3
	if type(rawget(_G, "getChineseLatinFallbackFont")) == "function" then
		v2, v3 = pcall(v1, p1)

		if v2 and v3 and v3.getHeight then
			return v3:getHeight()
		end
	end

	return p1 and p1:getHeight() or 0
end
_G.__slotMeasureUiTextHeight = slotMeasureUiTextHeight

local drawGoldCounter = function(p1)
	local v1, v2, v3, v4, v5, v6, v7, v8
	local v9, v10, v11, v12, v13, v19
	if not p1 or not p1.goldDisplay or not v1.enabled then
		return
	end

	v3 = tostring(math.max(0, math.floor((p1 and p1.goldBalance or 0) + 0)))

	if v1.font or p1 and p1.coreMessage and p1.coreMessage.font or p1 and p1.font or love.graphics.getFont() then
		love.graphics.setFont(v4)
	end

	v5 = v1.scale or 1

	if v1.integerScale then
		v5 = math.max(1, math.floor(v5 + 0.5))
	end

	v6 = slotMeasureUiTextWidth(v4, v3)
	v7 = v1.x or 0
	v8 = v1.y or 0
	v9 = v1.align or "left"
	v10 = nil
	p1._goldCountImpact = p1._goldCountImpact or {}

	CountImpact.track(p1._goldCountImpact, v2, p1)

	v11, v12, v13 = CountImpact.getPunch(p1._goldCountImpact)
	v19 = v1.color or {
		1,
		1,
		1,
		1
	}

	love.graphics.setColor(v19[1] or 1, v19[2] or 1, v19[3] or 1, v19[4] or 1)
	love.graphics.print(v3, math.floor((v9 == "left" and v7 or v9 == "center" and v7 - math.floor(v6 * v5 / 2 + 0.5) or v7 - math.floor(v6 * v5 + 0.5)) + (v13 >= 0 and math.floor(v13 + 0.5) or math.ceil(v13 - 0.5)) + 0.5), math.floor(v8 + 0.5), 0, v5, v5)
	love.graphics.setColor(1, 1, 1, 1)
	drawCombatNumber(p1._goldPopups, v4, v5, v7, v8, v9, 4, function (p1)
		if not p1 then
			return 1, 0.42, 0.37
		else
			return 0.6274509803921569, 0.9019607843137255, 0.6274509803921569
		end
	end, p1)
end

local drawJungsuCounter = function(p1)
	local v1, v2, v3, v4, v5, v6, v7, v8
	local v9, v10, v11, v12, v13, v19, shopFunds, v26
	local v27, v28
	if not p1 or not p1.jungsuDisplay or not v1.enabled then
		return
	end

	if (not p1 or not p1.jungsuBalance) and not 0 or type(v2) ~= "number" then
		return
	end

	v3 = tostring(math.max(0, math.floor(v2 + 0)))

	if v1.font or p1 and p1.coreMessage and p1.coreMessage.font or p1 and p1.font or love.graphics.getFont() then
		love.graphics.setFont(v4)
	end

	v5 = v1.scale or 1

	if v1.integerScale then
		v5 = math.max(1, math.floor(v5 + 0.5))
	end

	v6 = slotMeasureUiTextWidth(v4, v3)
	v7 = v1.x or 0
	v8 = v1.y or 0
	v9 = v1.align or "left"
	v10 = nil
	p1._jungsuCountImpact = p1._jungsuCountImpact or {}

	CountImpact.track(p1._jungsuCountImpact, v2, p1)

	v11, v12, v13 = CountImpact.getPunch(p1._jungsuCountImpact)
	v19 = v1.color or {
		1,
		1,
		1,
		1
	}
	v26, v27, v28, shopFunds = require("src.ui.widgets").shop_funds.counter(p1, v19[1] or 1, v19[2] or 1, v19[3] or 1)

	love.graphics.setColor(v26, v27, v28, v19[4] or 1)
	love.graphics.print(v3, math.floor((v9 == "left" and v7 or v9 == "center" and v7 - math.floor(v6 * v5 / 2 + 0.5) or v7 - math.floor(v6 * v5 + 0.5)) + (v13 >= 0 and math.floor(v13 + 0.5) or math.ceil(v13 - 0.5)) + shopFunds + 0.5), math.floor(v8 + 0.5), 0, v5, v5)
	love.graphics.setColor(1, 1, 1, 1)
	drawCombatNumber(p1._jungsuPopups, v4, v5, v7, v8, v9, 6, function (p1)
		local v1
		if not p1 then
			v1 = p1 and p1.heartNumber and p1.heartNumber.color or {
				1,
				0.5215686275,
				0.5215686275,
				1
			}

			return v1[1] or 1, v1[2] or 0.52, v1[3] or 0.52
		else
			return 0.6274509803921569, 0.9019607843137255, 0.6274509803921569
		end
	end, p1)
end

__slotApplyEnemyHitShake = function(p1, p2, p3)
	local v4
	p2 = p2 + (p1._enemyTurnX or 0)

	if p1.hitShake and p1.hitShake.t and p1.hitShake.dur and math.floor((p1.hitShake.amp or 2) * (1 - math.max(0, math.min(1, (p1.hitShake.t or 0) / (p1.hitShake.dur or 0.11)))) + 0.5) > 0 then
		p2 = p2 + v4 * (math.floor((p1.hitShake.t or 0) * 60) % 2 == 0 and -1 or 1)
	end

	return p2, p3
end

local floored = function(p1)
	return math.floor(p1 + 0.5)
end

local drawDecoyUnits = function(p1, p2, p3, p4, p5)
	local v5, v6, v7, v11, v12
	if p2 == "수호 골렘" or p2 == "수호 골렘 (Guardian Golem)" then
		return p1 and p1.units and p1.units.GuardianGolem
	end

	if p2 == "DECOY" then
		return p1 and p1.units and p1.units.DecoyDummy
	end

	if not p1 or not p1.units then
		return nil
	end

	if p2 == "Joker" or p2 == "J" then
		if p4 and p1.units[p4] then
			return p1.units[p4]
		end

		if (tonumber(p3 or 1) or 1) >= 3 and p1.units.Illusionist then
			return p1.units.Illusionist
		end

		if v5 >= 2 and p1.units.Trickster then
			return p1.units.Trickster
		end

		return p1.units.Jester or p1.units.Joker or p1.units.J
	elseif p2 == "W" then
		v5 = tonumber(p3 or 1) or 1

		if p4 and p1.units[p4] then
			return p1.units[p4]
		end

		if v5 <= 1 and p5 == "prism" and p1.units["슬레이어"] then
			return p1.units["슬레이어"]
		end

		if v5 >= 3 and p1.units.MiniSwordMan03 then
			return p1.units.MiniSwordMan03
		elseif v5 >= 2 and p1.units.MiniSwordMan02 then
			return p1.units.MiniSwordMan02
		end

		return p1.units.MiniSwordMan
	elseif p2 == "A" then
		v5 = tonumber(p3 or 1) or 1

		if p4 and p1.units[p4] then
			return p1.units[p4]
		end

		if v5 <= 1 and p5 == "prism" and p1.units["명궁"] then
			return p1.units["명궁"]
		end

		if v5 <= 1 and (p5 == "legendary" or p5 == "legend" or p5 == "l") and p1.units["해골궁수"] then
			return p1.units["해골궁수"]
		end

		if v5 >= 3 and p1.units.MiniArcherMan03 then
			return p1.units.MiniArcherMan03
		elseif v5 >= 2 and p1.units.MiniArcherMan02 then
			return p1.units.MiniArcherMan02
		end

		return p1.units.MiniArcherMan
	elseif p2 == "S" then
		v5 = tonumber(p3 or 1) or 1

		if p4 == "SpearRevenant" or p4 == "레버넌트" or p4 == "Revenant" or p4 == "레버넌트 (Revenant)" then
			return p1.units.SpearRevenant
		end

		if p4 and p1.units[p4] then
			return p1.units[p4]
		end

		if v5 <= 1 and p5 == "prism" and p1.units["랜서"] then
			return p1.units["랜서"]
		end

		if v5 <= 1 and (p5 == "legendary" or p5 == "legend" or p5 == "l") and p1.units["백골 창병"] then
			return p1.units["백골 창병"]
		end

		if v5 >= 3 then
			if p4 == "우드워든" or p4 == "WoodWarden" then
				return p1.units["우드워든"] or p1.units.MiniSpearMan03
			end

			return p1.units.MiniSpearMan03
		elseif v5 >= 2 and p1.units.MiniSpearMan02 then
			return p1.units.MiniSpearMan02
		end

		return p1.units.MiniSpearMan
	elseif p2 == "M" then
		if (tonumber(p3 or 1) or 1) <= 1 and p5 == "prism" and p1.units["금단술사"] then
			return p1.units["금단술사"]
		end

		if v5 == 2 and p5 == "prism" and (p4 == "리치" or p4 == "Lich" or p4 == "리치 (Lich)") and p1.units["리치"] then
			return p1.units["리치"]
		end

		if v5 == 2 and p5 == "prism" and p1.units["예지술사"] then
			return p1.units["예지술사"]
		end

		if v5 == 3 and p5 == "prism" and (p4 == "리치로드" or p4 == "Lich Lord" or p4 == "리치로드 (Lich Lord)") and p1.units["리치로드"] then
			return p1.units["리치로드"]
		end

		if v5 == 3 and p5 == "prism" and p1.units["예언자"] then
			return p1.units["예언자"]
		end

		if v5 <= 1 and p4 and p1.units[p4] then
			return p1.units[p4]
		end

		if v5 <= 1 and (p5 == "legendary" or p5 == "legend" or p5 == "l") and p1.units["해골술사"] then
			return p1.units["해골술사"]
		end

		if v5 >= 3 then
			if p4 == "대주술사" then
				return p1.units["대주술사"] or p1.units["현자 엘프"]
			elseif p4 == "치유술사" then
				return p1.units["치유술사"] or p1.units["현자 엘프"]
			elseif p4 == "대사제" then
				return p1.units["대사제"] or p1.units["현자 엘프"]
			elseif p4 == "암흑술사" then
				return p1.units["암흑술사"] or p1.units["현자 엘프"]
			end

			if p4 == "본메이지" or p4 == "BoneMage" then
				return p1.units["본메이지"] or p1.units["현자 엘프"]
			elseif p4 == "엘프 현자" then
				return p1.units["엘프 현자"] or p1.units["현자 엘프"]
			elseif p4 == "원시법사" then
				return p1.units["원시법사"] or p1.units["현자 엘프"]
			end

			return p1.units["현자 엘프"]
		elseif v5 >= 2 then
			if p4 == "엘프법사" and p1.units["엘프법사"] then
				return p1.units["엘프법사"]
			end

			if p4 == "야생법사" and p1.units["야생법사"] then
				return p1.units["야생법사"]
			end

			if p1.units["주술사"] then
				return p1.units["주술사"]
			end
		end

		if p4 == "마도사" and p1.units["마도사"] then
			return p1.units["마도사"]
		end

		return p1.units.MiniMage
	elseif p2 == "H" then
		v5 = tonumber(p3 or 1) or 1

		if p4 == "크로노워커" or p4 == "Chrono Walker" or p4 == "크로노워커 (Chrono Walker)" then
			return p1.units[p4] or p1.units["크로노워커"]
		end

		if p4 == "페이즈" or p4 == "Phase" or p4 == "페이즈 (Phase)" then
			return p1.units[p4] or p1.units["페이즈"]
		end

		if p4 == "숲의 심장" or p4 == "Wildheart" or p4 == "숲의 심장 (Wildheart)" then
			return p1.units[p4] or p1.units["숲의 심장"]
		end

		if v5 == 3 and p5 == "prism" and p1.units["숲의 심장"] then
			return p1.units["숲의 심장"]
		end

		if p4 == "실반" or p4 == "Sylvan" or p4 == "실반 (Sylvan)" then
			return p1.units[p4] or p1.units["실반"]
		end

		if v5 == 2 and p5 == "prism" and p1.units["실반"] then
			return p1.units["실반"]
		end

		if p4 == "나이트메어" or p4 == "Nightmare" or p4 == "나이트메어 (Nightmare)" then
			return p1.units[p4] or p1.units["나이트메어"]
		end

		if p4 == "월광사제" or p4 == "Moon Priestess" or p4 == "월광사제 (Moon Priestess)" then
			return p1.units[p4] or p1.units["월광사제"]
		end

		if p4 == "초승달 여왕" or p4 == "Crescent Queen" or p4 == "초승달 여왕 (Crescent Queen)" then
			return p1.units[p4] or p1.units["초승달 여왕"]
		end

		if p4 == "아포칼립스" or p4 == "Apocalypse" or p4 == "아포칼립스 (Apocalypse)" then
			return p1.units[p4] or p1.units["아포칼립스"]
		end

		if v5 <= 1 and p4 and p1.units[p4] then
			return p1.units[p4]
		end

		if v5 <= 1 and p5 == "prism" and p1.units["환수기병"] then
			return p1.units["환수기병"]
		end

		if v5 <= 1 and (p5 == "legendary" or p5 == "legend" or p5 == "l") and p1.units["사령기병"] then
			return p1.units["사령기병"]
		end

		if v5 <= 1 and p4 == "철기병" and p1.units["철기병"] then
			return p1.units["철기병"]
		end

		if v5 >= 3 then
			if p4 == "엘프기병" or p4 == "MiniHorseMan03_hp03" then
				return p1.units.MiniHorseMan03_hp03 or p1.units["엘프기병 (Elf Cavalry)"]
			elseif p4 == "성기병" or p4 == "MiniHorseMan03_hp02" then
				return p1.units.MiniHorseMan03_hp02 or p1.units["성기병"]
			elseif p4 == "엘프 중기병" then
				return p1.units["엘프 중기병"]
			elseif p4 == "해골 중기병" then
				return p1.units["해골 중기병"]
			elseif p4 == "워베어" then
				return p1.units["워베어"]
			elseif p4 == "중기병" or p4 == "MiniHorseMan03" then
				return p1.units.MiniHorseMan03
			end

			return p1.units.MiniHorseMan03
		elseif v5 >= 2 and p1.units["돌격병"] then
			return p1.units["돌격병"]
		end

		if p1.units["기병"] then
			return p1.units["기병"]
		end
	elseif p2 == "D" then
		v5 = tonumber(p3 or 1) or 1

		if p4 == "CrownRevenant" or p4 == "타이탄" or p4 == "Titan" or p4 == "타이탄 (Titan)" or p4 == "레버넌트" or p4 == "Revenant" or p4 == "레버넌트 (Revenant)" then
			return p1.units.CrownRevenant
		end

		if p4 == "LegendarySpecter" or p4 == "스펙터" or p4 == "Specter" or p4 == "스펙터 (Specter)" then
			return p1.units.LegendarySpecter
		end

		if p4 == "리퍼" or p4 == "Reaper" or p4 == "리퍼 (Reaper)" then
			return p1.units["리퍼"]
		end

		if p4 == "소울리퍼" or p4 == "Soul Reaper" or p4 == "소울리퍼 (Soul Reaper)" then
			return p1.units["소울리퍼"]
		end

		if p4 == "파멸의 천사" or p4 == "Angel of Ruin" or p4 == "파멸의 천사 (Angel of Ruin)" then
			return p1.units[p4] or p1.units["파멸의 천사"]
		end

		if p4 == "도미니온" or p4 == "Dominion" or p4 == "도미니온 (Dominion)" then
			return p1.units[p4] or p1.units["도미니온"]
		end

		if p4 == "대천사" or p4 == "Archangel" or p4 == "대천사 (Archangel)" then
			return p1.units[p4] or p1.units["대천사"]
		end

		if p4 == "타락천사" or p4 == "Fallen Angel" or p4 == "타락천사 (Fallen Angel)" then
			return p1.units[p4] or p1.units["타락천사"]
		end

		if p4 == "천사" or p4 == "Angel" or p4 == "천사 (Angel)" then
			return p1.units[p4] or p1.units["천사"]
		end

		if p4 == "셰이드" or p4 == "Shade" or p4 == "셰이드 (Shade)" then
			return p1.units[p4] or p1.units["셰이드"]
		end

		if p4 == "심판관" or p4 == "Arbiter" or p4 == "심판관 (Arbiter)" then
			return p1.units["심판관"]
		end

		if p4 == "빙결여제" or p4 == "Frost Empress" or p4 == "빙결여제 (Frost Empress)" then
			return p1.units["빙결여제"]
		end

		if p4 == "서리칼날" or p4 == "Frostblade" or p4 == "서리칼날 (Frostblade)" then
			return p1.units["서리칼날"]
		end

		if p4 == "RarePaladin" or p4 == "Paladin" or p4 == "팔라딘 (Paladin)" then
			return p1.units.RarePaladin
		end

		if p4 == "드루이드" and p1.units["드루이드"] then
			return p1.units["드루이드"]
		end

		if p4 == "엔트" and p1.units["엔트"] then
			return p1.units["엔트"]
		end

		if p4 == "빅터" and p1.units["빅터"] then
			return p1.units["빅터"]
		end

		if p4 == "엔트로드" and p1.units["엔트로드"] then
			return p1.units["엔트로드"]
		end

		if p4 == "프랑켄슈타인" and p1.units["프랑켄슈타인"] then
			return p1.units["프랑켄슈타인"]
		end

		if p4 == "검황" and p1.units["검황"] then
			return p1.units["검황"]
		end

		if p4 == "암흑장군" and p1.units["암흑장군"] then
			return p1.units["암흑장군"]
		end

		if v5 <= 1 and p5 == "prism" and p1.units["천사"] then
			return p1.units["천사"]
		elseif v5 <= 1 and (p5 == "legendary" or p5 == "legend" or p5 == "l") and p1.units["셰이드"] then
			return p1.units["셰이드"]
		elseif v5 <= 1 and p5 == "rare" and p1.units["수호자"] then
			return p1.units["수호자"]
		elseif v5 <= 1 and p5 == "advanced" and p1.units["드루이드"] then
			return p1.units["드루이드"]
		end

		if v5 >= 3 and p1.units["현자 엘프"] then
			return p1.units["현자 엘프"]
		elseif v5 >= 2 and p1.units["황제"] then
			return p1.units["황제"]
		end

		return p1.units["결투사"]
	elseif type(p2) == "string" and p2:find("ENEMY_") then
		if p2:sub(7) == "Goblin" then
			return p1.units.MiniGoblin
		elseif v5 == "GoblinThief" or v5 == "GoblinTheif" then
			return p1.units.MiniGoblinThief
		elseif v5 == "Orc" then
			return p1.units.MiniOrc
		elseif v5 == "Orc Axe Raider" then
			return p1.units["Orc Axe Raider"]
		elseif v5 == "Charge Orc" then
			return p1.units["Charge Orc"]
		elseif v5 == "Grimwolf Orc" then
			return p1.units["Grimwolf Orc"]
		elseif v5 == "Orc War Chief" then
			return p1.units["Orc War Chief"]
		elseif v5 == "Wolf" then
			return p1.units.Wolf
		elseif v5 == "Goblin Rider" then
			return p1.units["Goblin Rider"]
		elseif v5 == "Warg Orc" then
			return p1.units["Warg Orc"]
		elseif v5 == "Howl Orc" then
			return p1.units["Howl Orc"]
		elseif p1.units[v5] then
			return p1.units[v5]
		elseif p1.units["Mini" .. v5] then
			return p1.units["Mini" .. v5]
		end

		p1._enemyKindUnit = p1._enemyKindUnit or {}

		if p1._enemyKindUnit[v5] == nil then
			v6 = false
			v7 = " (" .. v5 .. ")"

			for v11, v12 in pairs(p1.units) do
				if type(v11) == "string" and #v11 > #v7 and v11:sub(-(#v7)) == v7 then
					v6 = v12

					break
				end
			end

			p1._enemyKindUnit[v5] = v6
		end

		if v6 then
			return v6
		end
	end

	if p1 and p1.units and p1.units[p2] then
		return p1.units[p2]
	end

	return nil
end

local miniUnitSprite = function(p1, p2, p3, p4, p5)
	local v5, v6
	if drawDecoyUnits(p1, p2, p3, p4, p5) or not p1 or not p1.units then
		return v5
	end

	v6 = p1.units

	if p2 == "W" then
		return v6.MiniSwordMan
	elseif p2 == "A" then
		return v6.MiniArcherMan
	elseif p2 == "S" then
		return v6.MiniSpearMan
	elseif p2 == "M" then
		return v6.MiniMage
	elseif p2 == "H" then
		return v6["기병"] or v6.MiniHorseMan03
	elseif p2 == "D" then
		return v6["결투사"]
	elseif p2 == "Joker" or p2 == "J" then
		return v6.Jester
	end

	return nil
end

local isTexture = function(p1, p2)
	local v2
	if type(p1 and p1.icons and p1.icons[p2]) == "userdata" and v2:typeOf("Texture") then
		return v2
	end

	return nil
end

local getGoldenLeverGlassSweepShader = function()
	if caches.goldenLeverGlassSweepShader then
		return caches.goldenLeverGlassSweepShader
	end

	caches.goldenLeverGlassSweepShader = love.graphics.newShader([[
    extern float u_progress;
    extern float u_envelope;
    extern float u_alpha;
    extern vec2 u_textureSize;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 px = Texel(tex, tc);
      if (px.a <= 0.01) return vec4(0.0);
      vec2 p = tc * u_textureSize;
      float bandWidth = 20.0;
      float shineX = -bandWidth + (u_textureSize.x + bandWidth * 2.0) * u_progress;
      float localX = cos(0.5) * (p.x - shineX) - sin(0.5) * (p.y - u_textureSize.y * 0.5);
      float wide = 1.0 - smoothstep(bandWidth * 0.34, bandWidth * 0.52, abs(localX));
      float core = 1.0 - smoothstep(bandWidth * 0.055, bandWidth * 0.13, abs(localX));
      float strength = clamp(wide * 0.58 + core * 0.42, 0.0, 1.0);
      vec3 shine = mix(vec3(1.0, 0.86, 0.38), vec3(1.0, 1.0, 0.96), core);
      return vec4(shine, px.a * strength * u_envelope * u_alpha) * color;
    }
  ]])

	return caches.goldenLeverGlassSweepShader
end

local gridCellRect = function(p1, p2, p3, p4, p5, p6, p7)
	local v7, v8, v9, v10, v11, v12, v13, v16
	local v17, v18, v19, v21, v23, v24, v26
	if not isTexture(p5, p1) or not getImageOutlineShader then
		return
	end

	v8 = v7:getWidth()
	v9 = v7:getHeight()
	v10 = math.floor(p4 * 0.1)
	v11 = p4 - v10 * 2
	v12 = p4 - v10 * 2
	v13 = math.max(1, math.min(math.floor(v11 / v8), math.floor(v12 / v9)))
	v16 = p2 + v10 + math.floor((v11 - v8 * v13) / 2)
	v17 = p3 + v10 + math.floor((v12 - v9 * v13) / 2)

	if not getImageOutlineShader() then
		return
	end

	v19 = math.max(0, math.min(1, tonumber(p6 or 1) or 1))

	if 0.6 > ((love.timer and love.timer.getTime and love.timer.getTime() or 0) - (tonumber(p7) or 0)) % 3 then
		v24 = v23 / v21
		v26 = getGoldenLeverGlassSweepShader()

		v26:send("u_progress", v24)
		v26:send("u_envelope", 1 - math.abs(v24 - 0.5) * 2)
		v26:send("u_alpha", v19)
		v26:send("u_textureSize", {
			v8,
			v9
		})
		love.graphics.setShader(v26)
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(v7, math.floor(v16 + 0.5), math.floor(v17 + 0.5), 0, v13, v13)
	end

	love.graphics.setShader(v18)
	v18:send("texelStep", {
		1 / v8,
		1 / v9
	})
	v18:send("threshold", 0.01)
	v18:send("radiusPx", 2)
	v18:send("outlineColor", {
		1,
		0.82,
		0.08,
		v19
	})
	love.graphics.draw(v7, math.floor(v16 + 0.5), math.floor(v17 + 0.5), 0, v13, v13)
	v18:send("radiusPx", 1)
	v18:send("outlineColor", {
		1,
		0.48,
		0,
		v19 * 0.92
	})
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(v7, math.floor(v16 + 0.5), math.floor(v17 + 0.5), 0, v13, v13)
	love.graphics.setShader()
end

local symbolSourceRect = function(p1, p2, p3, p4, p5, p6, p7)
	local v7, v8, v9, v11, v12
	v7 = math.floor(p4 * p5 + 0.5)
	v8 = math.floor(p4 * p6 + 0.5)
	v9 = math.max(1, p1 and p1.slot and (p1.slot.symbolSourcePx or p1.slot.spritePixelSize) or 32)
	v11 = math.max(1, math.floor(math.min(v7 / v9, v8 / v9) * (p1 and p1.slot and p1.slot.winOutlinePixelMul or 1) + 0.5))
	v12 = (tonumber(p7 or 2) or 2) * v11

	return math.floor(p2 - v7 / 2 - v12 + 0.5), math.floor(p3 - v8 / 2 - v12 + 0.5), math.floor(v7 + v12 * 2 + 0.5), math.floor(v8 + v12 * 2 + 0.5), v11
end

local corePadRect = function(p1, p2, p3, p4, p5, p6, p7)
	local v7, v8, v9, v10, v11, v12, v13, v14
	local v16, v17
	v7 = p1 and p1.coreEquipped and p1.coreEquipped.manualTarget or {}
	v8, v9, v10, v11, v12 = symbolSourceRect(p1, p2, p3, p4, p5, p6, v7.padSpritePx)
	v13 = math.max(v12 * 2, math.floor((tonumber(v7.armSpritePx or 6) or 6) * v12 + 0.5))
	v14 = p7 and (v7.hoverColor or {
		1,
		0.95,
		0.72
	}) or v7.color or {
		1,
		0.82,
		0.3
	}
	v16 = 0.5 + 0.5 * math.sin((love.timer and love.timer.getTime and love.timer.getTime() or 0) * math.pi * 2 * (tonumber(v7.pulseHz or 1.2) or 1.2))
	v17 = tonumber(v7.alphaMin or 0.52) or 0.52

	love.graphics.setColor(v14[1] or 1, v14[2] or 1, v14[3] or 1, p7 and (tonumber(v7.hoverAlpha or 1) or 1) or v17 + ((tonumber(v7.alphaMax or 0.95) or 0.95) - v17) * v16 * v16 * (3 - 2 * v16))
	love.graphics.rectangle("fill", v8, v9, v13, v12)
	love.graphics.rectangle("fill", v8, v9 + v12, v12, v13 - v12)
	love.graphics.rectangle("fill", v8 + v10 - v13, v9, v13, v12)
	love.graphics.rectangle("fill", v8 + v10 - v12, v9 + v12, v12, v13 - v12)
	love.graphics.rectangle("fill", v8, v9 + v11 - v12, v13, v12)
	love.graphics.rectangle("fill", v8, v9 + v11 - v13, v12, v13 - v12)
	love.graphics.rectangle("fill", v8 + v10 - v13, v9 + v11 - v12, v13, v12)
	love.graphics.rectangle("fill", v8 + v10 - v12, v9 + v11 - v13, v12, v13 - v12)
	love.graphics.setColor(1, 1, 1, 1)
end
local getPrismBorderShader = function ()
		if caches.prismBorderShader then
			return caches.prismBorderShader
		end

		caches.prismBorderShader = love.graphics.newShader([[
    extern float u_time;
    extern float u_targetDpi;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec2 logicalSc = sc / max(1.0, u_targetDpi);
      float p = (logicalSc.x * 0.06 + logicalSc.y * 0.04) + u_time * 1.5;
      float r = 0.70 + 0.30 * sin(p + 0.0);
      float g = 0.65 + 0.35 * sin(p + 2.1);
      float b = 0.75 + 0.25 * sin(p + 4.2);
      return vec4(r, g, b, color.a);
    }
  ]])

		return caches.prismBorderShader
	end

local drawBanStamp = function(p1, p2, p3, p4, p5, p6)
	local v6, v7, v8
	if p6 == false then
		return
	end

	if p6 == nil and (not p1 or not p1.slot or p1.slot.banStampSymbol ~= p2) then
		return
	end

	if caches.banStampSpinMarkImage == nil then
		v6, v7 = pcall(love.graphics.newImage, "src/sprites/icons/relics icon/core icons/04 Stamp.png")

		if not v6 or not v7 then
			caches.banStampSpinMarkImage = false
		else
			v7:setFilter("nearest", "nearest")

			caches.banStampSpinMarkImage = v7
		end
	end

	if not caches.banStampSpinMarkImage then
		return
	end

	v8 = math.max(1, tonumber(p5 or 1) or 1) / math.max(1, caches.banStampSpinMarkImage:getWidth())

	love.graphics.push("all")
	love.graphics.setColor(1, 1, 1, (p1.coreEquipped and p1.coreEquipped.banStamp or {}).selectedAlpha or 1)
	love.graphics.draw(caches.banStampSpinMarkImage, p3 + v7 * 0.5, p4 + v7 * 0.5, 0, v8, v8, caches.banStampSpinMarkImage:getWidth() * 0.5, caches.banStampSpinMarkImage:getHeight() * 0.5)
	love.graphics.pop()
end

local drawSpinSparkState = function(p1, p2, p3, p4, p5, p6, p7, p8)
	local v8, v9, v10, v11, v12, v13, v14, fn140
	local v16, v17, v21, v22, v24, v25, v28, v29
	local v30, v31, v32, v33, v34, v35, v36, v37
	local v38, v39, v40, v41, v42, v43, v44, v45
	local v46
	if not p1 or not p1.spinSpark or not p1.spinning or p1.state ~= "accelerate" and p1.state ~= "cruise" then
		return
	end

	v9 = math.max(0, tonumber(v8.t or 0) or 0)
	v10 = math.max(1, math.floor(tonumber(v8.count or 2) or 2))
	v11 = math.max(0.5, tonumber(v8.intensity or 1) or 1)
	v12 = v8.color or {
		1,
		0.58,
		0.06
	}
	v14 = p4 + p5 - math.max(1, math.floor(math.min(p3, p6) / 30 + 0.5)) * 0.5
	p8 = type(p8) == "table" and p8 or {
		{
			x = 0.18,
			y = 1
		},
		{
			x = 0.82,
			y = 1
		}
	}

	fn140 = function(p1, p2)
		if p7 then
			return p7(p1, p2)
		end

		return p1, p2
	end

	v16 = function(p1, p2, p3, p4, p5, p6, p7, p8, p9)
		local v9, v10
		v9, v10 = fn140(p1, p2)
		v9, v10 = fn140(p3, p4)
		v9, v10 = fn140(p5, p6)

		love.graphics.setLineWidth(math.max(1, p7))
		love.graphics.setColor(p8[1], p8[2], p8[3], p9)
		love.graphics.line(v9, v10, v9, v10, v9, v10)
	end

	v17 = function(p1, p2, p3, p4)
		local v4, v5
		v4, v5 = fn140(p1, p2)

		love.graphics.setColor(1, 0.98, 0.78, p4)
		love.graphics.rectangle("fill", math.floor(v4 - p3 * 0.5 + 0.5), math.floor(v5 - p3 * 0.5 + 0.5), p3, p3)
	end

	love.graphics.push("all")
	love.graphics.setShader()
	love.graphics.setBlendMode("add", "alphamultiply")
	love.graphics.setLineStyle("rough")

	for v21 = 1, v10 do
		v22 = 0.13 + v21 * 17 % 5 * 0.016

		if (v9 * (0.92 + v21 * 7 % 4 * 0.06) + v21 * 0.071) % v22 / v22 < 0.9 then
			v25 = p8[(v21 - 1) % math.max(1, #p8) + 1] or {}
			v28 = p2 + p3 * (tonumber(v25.x) or v21 == 1 and 0.18 or 0.82)
			v29 = v14 + (tonumber(v25.y) or 1)
			v30 = v21 % 2 == 0 and 1 or -1
			v31 = v30 * p6 * (0.54 + v21 * 13 % 7 * 0.055) * v11
			v32 = p6 * (0.62 + v21 * 19 % 6 * 0.065) * v11
			v33 = 1 - (1 - v24) * (1 - v24)
			v34 = math.max(0, 1 - (1 - math.max(0, v24 - 0.2))^2)
			v35 = math.sin(math.pi * v33) * p6 * (0.055 + v21 % 3 * 0.012) * v30
			v36 = v28 + v31 * v33
			v37 = v29 + v32 * v33 * v33
			v38 = v28 + v31 * v34
			v39 = v29 + v32 * v34 * v34
			v42 = math.min(1, v24 / 0.1) * (1 - v24)^0.62

			v16(v38, v39, (v38 + v36) * 0.5 + v35, (v39 + v37) * 0.5 - math.abs(v35) * 0.35, v36, v37, v13 * 4.4, {
				v12[1] or 1,
				v12[2] or 0.58,
				v12[3] or 0.06
			}, v42 * 0.16)
			v16(v38, v39, v40, v41, v36, v37, v13 * 2, {
				1,
				0.55,
				0.035
			}, v42 * 0.64)

			v43 = v40 + (v36 - v40) * 0.48
			v44 = v41 + (v37 - v41) * 0.48

			v16(v43, v44, (v43 + v36) * 0.5, (v44 + v37) * 0.5, v36, v37, v13 * 0.85, {
				1,
				0.94,
				0.52
			}, v42)
			v17(v36, v37, v13, v42)

			if v21 % 3 == 0 and v24 > 0.28 then
				v17(v38 - v30 * v13 * (2 + v21 % 3), v39 + v13 * (v21 % 2), v13, v42 * 0.55)
			end

			if v21 % 4 == 0 and v24 > 0.18 and v24 < 0.68 then
				v45 = v40 - v30 * v13 * (3 + v21 % 2)
				v46 = v41 + v13 * (2 + v21 % 3)

				v16(v40, v41, (v40 + v45) * 0.5, (v41 + v46) * 0.5, v45, v46, v13, {
					1,
					0.78,
					0.16
				}, v42 * 0.72)
			end

			if v24 < 0.16 then
				v45 = p3 * (0.025 + v21 % 3 * 0.008)

				v16(v28 - v45, v29, v28, v29 - v13, v28 + v45, v29, v13 * 1.5, {
					1,
					0.82,
					0.24
				}, v42 * 0.7)
			end
		end
	end

	love.graphics.pop()
end

local shadeGray = 0.88

local drawShadedSprite = function(p1, p2, p3, p4, p5, p6, p7, p8)
	local v8, v9
	if not p7 and not love.graphics.getShader() then
		love.graphics.setColor(shadeGray, shadeGray, shadeGray, 1)
	else
		love.graphics.setColor(1, 1, 1, 1)
	end

	love.graphics.draw(p1, p2, p3, p4, 0, p5, p5)

	v8, v9 = love.graphics.getBlendMode()

	if p7 and p8 and p6.pulseAlpha > 0 then
		love.graphics.setBlendMode("add", "alphamultiply")
		love.graphics.setColor(p6.pulseCol[1] or 1, p6.pulseCol[2] or 1, p6.pulseCol[3] or 1, p6.pulseAlpha)
		love.graphics.draw(p1, p2, p3, p4, 0, p5, p5)
		love.graphics.setBlendMode(v8, v9)
	end

	if p6.blinkAlpha > 0 then
		love.graphics.setColor(p6.blinkCol[1], p6.blinkCol[2], p6.blinkCol[3], p6.blinkAlpha)
		love.graphics.draw(p1, p2, p3, p4, 0, p5, p5)
	end

	love.graphics.setColor(1, 1, 1, 1)
end

local clamp = function(p1, p2, p3)
	return math.max(p2, math.min(p3, p1))
end

local symbolGradeColor = function(p1, p2)
	local v2
	if not p2 then
		return {
			0.93,
			0.9,
			0.95,
			1
		}
	end

	v2 = p2.grade

	if p2.sym == "Joker" or p2.sym == "J" then
		v2 = "special"
	end

	if p2.jackpot5th == true or v2 == "prism" then
		return {
			1,
			1,
			1,
			1,
			prism = true
		}
	end

	if v2 == "special" then
		return {
			0.9411764705882353,
			0.30980392156862746,
			0.8470588235294118,
			1
		}
	elseif v2 == "advanced" then
		return {
			0.45,
			1,
			0.55,
			1
		}
	elseif v2 == "rare" then
		return {
			0.35,
			0.75,
			1,
			1
		}
	elseif v2 == "legendary" then
		return {
			0.9215686274509803,
			0.5725490196078431,
			0.16862745098039217,
			1
		}
	end

	return {
		0.93,
		0.9,
		0.95,
		1
	}
end

local shadow = require("src.ui.widgets").shadow
local power2 = require("src.game.power")
local constants2 = require("src.data.constants")
local promotion = require("src.game.promotion")

local getDissolveShader = function()
	if caches.dissolveShader then
		return caches.dissolveShader
	end

	caches.dissolveShader = love.graphics.newShader([[
    extern number u_cutoff;
    extern vec3 u_tint;
    extern number u_seed;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 px = Texel(tex, tc) * color;
      if (px.a <= 0.001) { return vec4(0.0); }
      // Cheap hash noise based on texture coord and seed
      float n = fract(sin(dot(tc * vec2(127.1, 311.7) + float(u_seed), vec2(269.5,183.3))) * 43758.5453);
      // Mask: remove pixels below cutoff
      float keep = step(float(u_cutoff), n);
      // Edge glow near cutoff
      float glow = smoothstep(float(u_cutoff) - 0.07, float(u_cutoff), n) * (1.0 - smoothstep(float(u_cutoff), float(u_cutoff) + 0.05, n));
      vec3 rgb = mix(u_tint, px.rgb, 1.0 - glow);
      float alpha = px.a * keep + glow * 0.7;
      return vec4(rgb, alpha);
    }
  ]])

	return caches.dissolveShader
end
getWhiteFlashShader = function ()
		local v1, v2
		if caches.whiteFlashShader ~= nil then
			return caches.whiteFlashShader or nil
		end

		v1, v2 = pcall(love.graphics.newShader, [[
    extern number u_intensity;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 px = Texel(tex, tc);
      return vec4(1.0, 1.0, 1.0, px.a * u_intensity) * color;
    }
  ]])
		caches.whiteFlashShader = v1 and v2 or false

		return caches.whiteFlashShader or nil
	end

_G.__slotDrawHitFlashSprite = function(p1, p2, p3, p4, ...)
	local v4, v5, v6, v7, v8, v9
	v4 = getWhiteFlashShader()

	if not v4 then
		return
	end

	love.graphics.setShader(v4)
	v4:send("u_intensity", p4)

	v5, v6, v7, v8 = love.graphics.getColor()

	v9 = p1 and p1.hitFlash and p1.hitFlash.color

	if v9 then
		love.graphics.setColor(v9[1] or 1, v9[2] or 1, v9[3] or 1, v8 or 1)
	end

	love.graphics.draw(p2, p3, ...)

	if v9 then
		love.graphics.setColor(v5, v6, v7, v8)
	end

	love.graphics.setShader()
end

local getMaskShader = function()
	if caches.maskShader then
		return caches.maskShader
	end

	caches.maskShader = love.graphics.newShader([[
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      if (Texel(tex, tc).a < 0.1) discard;
      return vec4(1.0);
    }
  ]])

	return caches.maskShader
end

getFortifySparkShader = function()
	if caches.fortifySparkShader then
		return caches.fortifySparkShader
	end

	caches.fortifySparkShader = love.graphics.newShader([[
    extern vec4 u_frameUV;   // {minU,minV,sizeU,sizeV}
    extern vec2 u_framePx;   // {frameW, frameH} in pixels
    extern vec2 u_centerPx;  // center within frame in pixels
    extern float u_u;
    extern vec4 u_sparkColor;

    float lineDist(vec2 p, vec2 a, vec2 b) {
      vec2 pa = p - a, ba = b - a;
      float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
      return length(pa - ba * h);
    }

    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 texColor = Texel(tex, tc);
      if (texColor.a < 0.1) discard;

      // Normalize into the quad's local UV (0..1)
      vec2 tcL = tc;
      if (u_frameUV.z > 0.0 && u_frameUV.w > 0.0){
        tcL = (tc - u_frameUV.xy) / u_frameUV.zw;
        tcL = clamp(tcL, 0.0, 1.0);
      }
      // Convert into local pixel coords within the frame
      vec2 p = vec2(tcL.x * u_framePx.x, tcL.y * u_framePx.y);

      // Sizes in SPRITE-PIXEL units (stable under scaling/canvases)
      float r1 = 1.0;
      float r2 = (3.0 + 4.0 * u_u);
      float thickness = 0.6;

      float sparkAlpha = 0.0;

      // 1. Center Flash
      float d = length(p - u_centerPx);
      if (d < 1.5 * (1.0 - u_u)) {
        sparkAlpha = 0.4;
      }

      // 2. 4 Lines
      for(int i=0; i<4; i++) {
        float angle = (float(i) / 4.0) * 6.28318 + (u_u * 0.3);
        vec2 p1 = u_centerPx + vec2(cos(angle), sin(angle)) * r1;
        vec2 p2 = u_centerPx + vec2(cos(angle), sin(angle)) * r2;
        if (lineDist(p, p1, p2) < thickness) {
          sparkAlpha = 1.0;
        }
      }

      if (sparkAlpha > 0.0) {
        float outA = sparkAlpha * u_sparkColor.a * color.a;
        return vec4(u_sparkColor.rgb, outA);
      }
      discard;
    }
  ]])

	return caches.fortifySparkShader
end

getAlphaMaskTintShader = function()
	local v1, v2
	if caches.alphaMaskTintShader ~= nil then
		return caches.alphaMaskTintShader or nil
	end

	v1, v2 = pcall(love.graphics.newShader, [[
    extern vec3 u_tint;
    extern number u_alpha;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      float a = Texel(tex, tc).a * color.a * clamp(u_alpha, 0.0, 2.0);
      return vec4(u_tint, a);
    }
  ]])
	caches.alphaMaskTintShader = v1 and v2 or false

	return caches.alphaMaskTintShader or nil
end

_G.__slotDrawBiteMarkOverlay = function(unit, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11)
	local v11, v12, v13, v14, v15, v16, unit2, v18
	local v19, v20, v21, v22, unit3, v24, v26, v27
	local v28, v29, v30, v32
	if not unit or not p2 or not p3 or not love or not love.graphics then
		return
	end

	v12 = unit._biteMarkDur or 0.36

	if not unit._biteMarkStart or v12 <= 0 then
		return
	end

	if love.timer.getTime() - v11 < 0 or v12 < v13 then
		return
	end

	if 1 - math.max(0, math.min(1, v13 / v12)) <= 0.01 then
		return
	end

	p6 = p6 or 0
	p7 = p7 or 1
	p8 = p8 or 1
	p9 = p9 or 0
	p10 = p10 or 0
	v16 = p11 and p11.assets or _G.ui and _G.ui.battlefield and _G.ui.battlefield.assets

	if not v16 or not v16.projectiles or not v16.projectiles.WastelandBiteIcon or not unit2.image or not unit2.quads then
		return
	end

	v18, v19, v20, v21 = p3:getViewport()
	v22, unit3 = nil

	if v16 and v16.units then
		if unit.skin and v16.units[unit.skin] then
			unit3 = v16.units[unit.skin]
		end

		if not unit3 then
			for v27, v28 in pairs(v16.units) do
				if v28 and v28.image == p2 then
					unit3 = v28

					break
				end
			end
		end
	end

	if unit3 and unit3.bounds then
		v24 = unit.anim and unit.anim.name or "idle"
		v22 = unit3.bounds[v24] and unit3.bounds[v24][unit.anim and unit.anim.frame or 1] or unit3.bounds.idle and unit3.bounds.idle[1]
	end

	v26 = v22 and v22.w or v20
	v27 = v22 and v22.h or v21
	v28 = p4 + ((v22 and v22.x or 0) + v26 * 0.5 - p9) * p7
	v29 = p5 + ((v22 and v22.y or 0) + v27 * 0.46 - p10) * p8
	v30 = math.max(1, math.max(v26 * math.abs(p7), v27 * math.abs(p8)) / 24) * 2

	if not (unit2.quads[math.max(1, math.min(unit2.frames or 4, math.floor(v14 * (unit2.frames or 4)) + 1))] or unit2.quads[1]) then
		return
	end

	love.graphics.push("all")
	love.graphics.setColor(1, 1, 1, v15)
	love.graphics.draw(unit2.image, v32, math.floor(v28 + 0.5), math.floor(v29 + 0.5), -0.12, v30, v30, (unit2.frameW or 16) * 0.5, (unit2.frameH or 16) * 0.5)
	love.graphics.pop()
end

getFortifyRimShader = function()
	if caches.fortifyRimShader then
		return caches.fortifyRimShader
	end

	caches.fortifyRimShader = love.graphics.newShader([[
    extern vec2   u_texSize;   // texture size in pixels
    extern number u_strength;  // 0..1
    extern vec3   u_color;

    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 px = Texel(tex, tc);
      float a = px.a * color.a;
      if (a < 0.1) discard;

      vec2 stepUV = vec2(1.0 / max(u_texSize.x, 1.0), 1.0 / max(u_texSize.y, 1.0));

      // Sample alpha in 4-neighborhood
      float aL = Texel(tex, tc + vec2(-stepUV.x, 0.0)).a;
      float aR = Texel(tex, tc + vec2( stepUV.x, 0.0)).a;
      float aU = Texel(tex, tc + vec2(0.0, -stepUV.y)).a;
      float aD = Texel(tex, tc + vec2(0.0,  stepUV.y)).a;

      float minN = min(min(aL, aR), min(aU, aD));

      // Inner edge factor: strong when current pixel is solid but neighbor is transparent
      float edge = clamp((a - minN) * 10.0, 0.0, 1.0);
      edge = pow(edge, 1.2);

      float outA = edge * clamp(u_strength, 0.0, 1.0);
      if (outA <= 0.001) discard;

      return vec4(u_color, outA);
    }
  ]])

	return caches.fortifyRimShader
end

local getRainbowMaskShader = function()
	if caches.rainbowMaskShader then
		return caches.rainbowMaskShader
	end

	caches.rainbowMaskShader = love.graphics.newShader([[
    extern number u_time;   // seconds
    extern number u_alpha;  // overlay opacity
    extern number u_speed;  // cycles per second
    extern number u_scale;  // spatial scale of stripes
    extern vec2 u_dir;      // normalized direction of motion/gradient
    vec3 rainbow(float x){
      // Smooth rainbow via phase-shifted cosines
      return 0.5 + 0.5 * vec3(cos(6.28318*(x + 0.00)), cos(6.28318*(x + 0.33)), cos(6.28318*(x + 0.66)));
    }
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      vec4 base = Texel(tex, tc);
      float a = base.a * color.a * clamp(u_alpha, 0.0, 1.0);
      if (a <= 0.0) return vec4(0.0);
      float phase = u_time * u_speed + dot(tc, u_dir) * u_scale;
      vec3 col = rainbow(phase);
      return vec4(col, a);
    }
  ]])

	return caches.rainbowMaskShader
end
local getPrismFoilShader = function ()
		if caches.prismFoilShader then
			return caches.prismFoilShader
		end

		if _G.Render2 and _G.Render2.getPrismFoilShader then
			caches.prismFoilShader = _G.Render2.getPrismFoilShader()

			return caches.prismFoilShader
		end

		return nil
	end
getImageOutlineShader = function ()
		local v1, v2
		if caches.imgOutlineShader ~= nil then
			return caches.imgOutlineShader or nil
		end

		v1, v2 = pcall(love.graphics.newShader, [[
    extern vec2 texelStep;      // texture coord offset equal to 1 screen pixel
    extern vec4 outlineColor;   // RGBA
    extern float threshold;     // alpha threshold
    extern float radiusPx;      // outline radius in px (1=1px)
    // Every texel within the radius counts (a filled square round each
    // pixel): testing eight rays left a hole every other cell wherever an
    // edge ran at a slant. Explicit samples, no loops (older NVIDIA GL
    // compilers folded the loop version to a constant).
    #define A(dx, dy) Texel(tex, tc + vec2(s.x * (dx), s.y * (dy))).a
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      float a0 = Texel(tex, tc).a;
      if (a0 <= threshold){
        vec2 s = texelStep;
        float n = max(max(max(A( 1.0, 0.0), A(-1.0, 0.0)), max(A(0.0,  1.0), A(0.0, -1.0))),
                      max(max(A( 1.0, 1.0), A(-1.0,-1.0)), max(A(1.0, -1.0), A(-1.0, 1.0))));
        if (radiusPx > 1.5){
          n = max(n, max(max(max(A( 2.0, 0.0), A(-2.0, 0.0)), max(A(0.0,  2.0), A(0.0, -2.0))),
                         max(max(A( 2.0, 2.0), A(-2.0,-2.0)), max(A(2.0, -2.0), A(-2.0, 2.0)))));
          n = max(n, max(max(max(A( 1.0, 2.0), A(-1.0, 2.0)), max(A(1.0, -2.0), A(-1.0,-2.0))),
                         max(max(A( 2.0, 1.0), A(-2.0, 1.0)), max(A(2.0, -1.0), A(-2.0,-1.0)))));
        }
        if (radiusPx > 2.5){
          n = max(n, max(max(max(A( 3.0, 0.0), A(-3.0, 0.0)), max(A(0.0,  3.0), A(0.0, -3.0))),
                         max(max(A( 3.0, 3.0), A(-3.0,-3.0)), max(A(3.0, -3.0), A(-3.0, 3.0)))));
          n = max(n, max(max(max(A( 1.0, 3.0), A(-1.0, 3.0)), max(A(1.0, -3.0), A(-1.0,-3.0))),
                         max(max(A( 3.0, 1.0), A(-3.0, 1.0)), max(A(3.0, -1.0), A(-3.0,-1.0)))));
          n = max(n, max(max(max(A( 2.0, 3.0), A(-2.0, 3.0)), max(A(2.0, -3.0), A(-2.0,-3.0))),
                         max(max(A( 3.0, 2.0), A(-3.0, 2.0)), max(A(3.0, -2.0), A(-3.0,-2.0)))));
        }
        if (n > threshold){ return outlineColor; }
      }
      return vec4(0.0);
    }
  ]])
		caches.imgOutlineShader = v1 and v2 or false

		return caches.imgOutlineShader or nil
	end

local getRoOutlineShader = function()
	local v1, v2
	if caches.roOutlineShader ~= nil then
		return caches.roOutlineShader or nil
	end

	v1, v2 = pcall(love.graphics.newShader, [[
    extern vec2 texelStep;      // texture coord offset equal to 1 screen pixel
    extern vec4 outlineColor;   // RGBA
    extern float threshold;     // alpha threshold
    extern float radiusPx;      // outline radius in px (1.0 to 2.0 for sub-pixel logic)
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      float a0 = Texel(tex, tc).a;
      if (a0 <= threshold){
        vec2 s = texelStep;

        // Layer 1: Immediate cardinal neighbors (1px) -> Always Solid
        float aL = Texel(tex, tc + vec2(-s.x, 0.0)).a;
        float aR = Texel(tex, tc + vec2( s.x, 0.0)).a;
        float aU = Texel(tex, tc + vec2(0.0, -s.y)).a;
        float aD = Texel(tex, tc + vec2(0.0,  s.y)).a;

        if (max(max(aL, aR), max(aU, aD)) > threshold) {
            return outlineColor;
        }

        // Layer 2: Sub-pixel extension (Hard Cut)
        // If radius is 1.15, we draw 15% of the 2nd pixel layer solid, then cut off.
        if (radiusPx > 1.0) {
            float extra = radiusPx - 1.0;
            vec2 pos = tc / texelStep;
            vec2 f = fract(pos); // 0..1 within current texel

            // Left-Left Source (Expanding Right)
            float aLL = Texel(tex, tc + vec2(-s.x * 2.0, 0.0)).a;
            if (aLL > threshold && f.x < extra) return outlineColor;

            // Right-Right Source (Expanding Left)
            float aRR = Texel(tex, tc + vec2( s.x * 2.0, 0.0)).a;
            if (aRR > threshold && f.x > (1.0 - extra)) return outlineColor;

            // Up-Up Source (Expanding Down)
            float aUU = Texel(tex, tc + vec2(0.0, -s.y * 2.0)).a;
            if (aUU > threshold && f.y < extra) return outlineColor;

            // Down-Down Source (Expanding Up)
            float aDD = Texel(tex, tc + vec2(0.0,  s.y * 2.0)).a;
            if (aDD > threshold && f.y > (1.0 - extra)) return outlineColor;
        }
      }
      return vec4(0.0);
    }
  ]])
	caches.roOutlineShader = v1 and v2 or false

	return caches.roOutlineShader or nil
end

local getRoGlowShader = function()
	local v1, v2
	if caches.roGlowShader ~= nil then
		return caches.roGlowShader or nil
	end

	v1, v2 = pcall(love.graphics.newShader, [[
    extern vec4 glowColor;
    vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords) {
        vec2 uv = (texture_coords - 0.5) * 2.0; // range [-1.0, 1.0]
        float dist = length(uv);
        // Map [0, 1] to [1, 0] with a soft natural curve
        float alpha = clamp(1.0 - dist, 0.0, 1.0);
        // User requested bright center and natural fade
        alpha = pow(alpha, 1.4);
        return glowColor * alpha;
    }
  ]])
	caches.roGlowShader = v1 and v2 or false

	return caches.roGlowShader or nil
end

local getGradeWhitePixel = function()
	local v0, v1, v2
	if caches.gradeWhitePixel ~= nil then
		return caches.gradeWhitePixel or nil
	end

	v1, v2 = pcall(function ()
		local v02
		v0 = love.image.newImageData(1, 1)

		v0:setPixel(0, 0, 1, 1, 1, 1)

		v02 = love.graphics.newImage(v0)

		v02:setFilter("nearest", "nearest")

		return v02
	end)

	if nil and v0.release then
		pcall(v0.release, v0)
	end

	caches.gradeWhitePixel = v1 and v2 or false

	return caches.gradeWhitePixel or nil
end

local unitColorSwapShader = function()
	if caches.unitColorSwapShader then
		return caches.unitColorSwapShader
	end

	if _G.Render2 and _G.Render2.getUnitColorSwapShader then
		caches.unitColorSwapShader = _G.Render2.getUnitColorSwapShader()

		return caches.unitColorSwapShader
	end

	return nil
end

local getGazerGazePaletteShader = function()
	if caches.gazerGazePaletteShader then
		return caches.gazerGazePaletteShader
	end

	caches.gazerGazePaletteShader = love.graphics.newShader([[
    vec3 replaceNear(vec3 rgb, vec3 src, vec3 dst, float tolerance) {
      float d = distance(rgb, src);
      float m = 1.0 - smoothstep(tolerance * 0.45, tolerance, d);
      return mix(rgb, dst, m);
    }

    vec3 replaceGazerLaserRed(vec3 rgb) {
      float redDominance = rgb.r - max(rgb.g, rgb.b);
      float hotRed = smoothstep(0.22, 0.42, redDominance) * smoothstep(0.30, 0.78, rgb.r);
      float lowBlue = 1.0 - smoothstep(0.08, 0.22, rgb.b);
      float laserMask = hotRed * lowBlue * (1.0 - smoothstep(0.55, 0.82, rgb.g));
      float v = max(rgb.r, max(rgb.g, rgb.b));
      vec3 yellowDark = vec3(0.72, 0.45, 0.00);
      vec3 yellowMid = vec3(1.00, 0.74, 0.02);
      vec3 yellowHot = vec3(1.00, 0.92, 0.28);
      vec3 yellow = mix(yellowDark, yellowMid, smoothstep(0.35, 0.70, v));
      yellow = mix(yellow, yellowHot, smoothstep(0.70, 0.95, v));
      return mix(rgb, yellow, laserMask);
    }

    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 px = Texel(tex, tc);
      if (px.a < 0.01) return vec4(0.0);
      vec3 rgb = px.rgb;
      float tol = 2.5 / 255.0;

      // Gazer attack laser reds -> persistent gaze yellows.
      rgb = replaceNear(rgb, vec3(0.564706, 0.062745, 0.000000), vec3(0.721569, 0.454902, 0.000000), tol);
      rgb = replaceNear(rgb, vec3(0.874510, 0.372549, 0.341176), vec3(1.000000, 0.878431, 0.341176), tol);
      rgb = replaceNear(rgb, vec3(0.654902, 0.278431, 0.247059), vec3(0.909804, 0.705882, 0.145098), tol);
      rgb = replaceNear(rgb, vec3(0.815686, 0.062745, 0.000000), vec3(1.000000, 0.784314, 0.000000), tol);
      rgb = replaceGazerLaserRed(rgb);

      return vec4(rgb, px.a) * color;
    }
  ]])

	return caches.gazerGazePaletteShader
end

local gradePalettes = {
	normal = {
		clothesH = {
			0.718,
			0.604,
			0.51
		},
		clothes = {
			0.545,
			0.416,
			0.31
		},
		shadow = {
			0.373,
			0.275,
			0.2
		}
	},
	advanced = {
		clothesH = {
			0.588,
			0.89,
			0.639
		},
		clothes = {
			0.373,
			0.682,
			0.424
		},
		shadow = {
			0.247,
			0.49,
			0.298
		}
	},
	rare = {
		clothesH = {
			0.596,
			0.847,
			0.973
		},
		clothes = {
			0.376,
			0.596,
			0.91
		},
		shadow = {
			0.251,
			0.345,
			0.753
		}
	},
	legendary = {
		clothesH = {
			0.49,
			0.459,
			0.427
		},
		clothes = {
			0.227,
			0.227,
			0.251
		},
		shadow = {
			0.137,
			0.137,
			0.165
		},
		cloakH = {
			0.416,
			0.31,
			0.451
		},
		cloak = {
			0.275,
			0.192,
			0.302
		},
		ironHighlight = {
			1,
			0.945,
			0.702
		},
		ironColor = {
			0.886,
			0.784,
			0.435
		},
		ironShadow = {
			0.624,
			0.494,
			0.184
		}
	},
	prism = {
		clothesH = {
			1,
			1,
			1
		},
		clothes = {
			0.918,
			0.902,
			0.855
		},
		shadow = {
			0.812,
			0.784,
			0.722
		},
		cloakH = {
			0.902,
			0.878,
			0.949
		},
		cloak = {
			0.722,
			0.69,
			0.839
		},
		ironHighlight = {
			1,
			0.945,
			0.702
		},
		ironColor = {
			0.886,
			0.784,
			0.435
		},
		ironShadow = {
			0.624,
			0.494,
			0.184
		}
	}
}

local getPrismGlowShader = function()
	return _G.Render2.getPrismGlowShader()
end

local timeModulus = 10000

local getGradeGlowShader = function()
	return _G.Render2.getGradeGlowShader()
end
local getShaderTime = function ()
		return love.timer.getTime() % timeModulus
	end

local drawLanceExtension = function(ui, p2, p3, p4, p5, p6, p7, p8)
	local v8, v11, v12, v13, v14, v15, v16, v17
	local v19, v20, v21, v22, v23, v24, v25, v26
	local v27, v29, v30, v31, v32
	if p2 and p2._lanceAsset then
		require("src.ui.effects").lance_extension.drawUnit(p2, p2._lanceAsset, p2._lanceAnim, p2._lanceFrame, p3, p4, p5, p6, p7, p8, drawAwakeningBasicVisual, "back")
	end

	if not p2 or not p2.grade or p2.dying then
		return
	end

	if p2 and p2.customImage then
		p3 = p2.customImage
	end

	if not p3 or not p4 then
		return
	end

	v8 = ui and ui.battlefield
	v11 = v8 and (v8.timeStopT or 0) > 0 and not (p2 and countImprints(p2, "timeless"))
	v12, v13 = nil
	p5, p6, p7, p8, v12, v13 = drawAwakeningBasicVisual(p2, p4, p5, p6, p7, p8)
	v15, v16 = nil
	v17 = 3

	if p2.jackpot5th == true or p2.grade == "prism" then
		if not getPrismGlowShader() then
			return
		end

		v20 = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}
		v21 = (v20.angleDeg or 20) * math.pi / 180
		v25 = p3:getWidth()
		v29, v30, v31, v32 = p4:getViewport()

		v19:send("u_frameUV", {
			v25 > 0 and v29 / v25 or 0,
			v26 > 0 and v30 / v26 or 0,
			v25 > 0 and v31 / v25 or 0,
			v26 > 0 and v32 / v26 or 0
		})
		love.graphics.setBlendMode("alpha")
		love.graphics.setShader(v19)
		v19:send("texelStep", {
			1 / (math.max(1, v25) * math.max(0.001, math.abs(p7))),
			1 / (math.max(1, p3:getHeight()) * math.max(0.001, math.abs(p8)))
		})
		v19:send("threshold", 0.01)
		v19:send("radiusPx", v17)
		v19:send("u_time", getShaderTime())
		v19:send("u_alpha", 0.92)
		v19:send("u_dir", {
			math.cos(v21),
			math.sin(v21)
		})
		v19:send("u_cycle", v20.cycleSec or 4)
		v19:send("u_scale", v20.scale or 2.5)
		v19:send("u_colorGain", 1.25)
		v19:send("u_saturation", v11 and 0 or 1.6)
		v19:send("u_mixBP", (v20.mixBP or 0.55) * 0.3)
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(p3, p4, p5, p6, 0, p7, p8, v12, v13)
		love.graphics.setShader()
		love.graphics.setBlendMode(love.graphics.getBlendMode())

		return
	end

	if v14 == "special" then
		v15 = {
			0.9411764705882353,
			0.30980392156862746,
			0.8470588235294118
		}
		v16 = 0.85
	elseif v14 == "advanced" then
		v15 = {
			0.32,
			0.68,
			0.42
		}
		v16 = 0.85
	elseif v14 == "rare" then
		v15 = {
			0.24,
			0.48,
			0.76
		}
		v16 = 0.85
	elseif v14 == "legendary" then
		v15 = {
			0.79,
			0.6,
			0.12
		}
		v16 = 0.85
	else
		return
	end

	v19 = ui and ui.battlefield
	v20 = v19 and v19.judgement
	v21 = v19 and v19.judgeTransition
	v24 = v20 and not v20.active and (v20 and v20.strength or 0) > 0 or v21 and v21.active and (v21.progress or 0) > 0.3

	if v19 and v19.gameOver then
		v24 = false
	end

	if not v24 then
		v23 = 0
	else
		if v23 <= 0 and v22 then
			v23 = ((v21.progress or 0) - 0.3) / 0.7
		end

		if v23 == nil or v23 <= 0 then
			if v20 then
				v25 = math.max(0, math.min(1, (v20.t or 0) / math.max(0.0001, v20.durIn or v20.durOut or 1)))
				v23 = v25 * v25 * (3 - 2 * v25)
			else
				v23 = 0
			end
		end
	end

	if v23 and v23 > 0.001 then
		v29 = 0.18 * math.max(0, math.min(1, v23))
		v15 = {
			v15[1] * (1 - v29) + 0.75 * v29,
			v15[2] * (1 - v29) + 0.3 * v29,
			v15[3] * (1 - v29) + 0.3 * v29
		}
	end

	if v11 and v15 then
		v19 = v15[1] * 0.299 + v15[2] * 0.587 + v15[3] * 0.114
		v15 = {
			v19,
			v19,
			v19
		}
	end

	if not getGradeGlowShader() then
		return
	end

	v20 = p3:getWidth()
	v24, v25, v26, v27 = p4:getViewport()

	v19:send("u_frameUV", {
		v20 > 0 and v24 / v20 or 0,
		v21 > 0 and v25 / v21 or 0,
		v20 > 0 and v26 / v20 or 0,
		v21 > 0 and v27 / v21 or 0
	})
	love.graphics.setBlendMode("alpha")
	love.graphics.setShader(v19)
	v19:send("texelStep", {
		1 / (math.max(1, v20) * math.max(0.001, math.abs(p7))),
		1 / (math.max(1, p3:getHeight()) * math.max(0.001, math.abs(p8)))
	})
	v19:send("glowColor", {
		v15[1],
		v15[2],
		v15[3],
		v16
	})
	v19:send("threshold", 0.01)
	v19:send("radiusPx", v17)
	v19:send("u_time", getShaderTime())
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(p3, p4, p5, p6, 0, p7, p8, v12, v13)
	love.graphics.setShader()
	love.graphics.setBlendMode(love.graphics.getBlendMode())
end

local parseSweepRank = function(unit)
	local v1, v2, v5
	if not unit then
		return 0
	end

	if unit._sweepPhase01 ~= nil then
		return unit._sweepPhase01
	end

	v1 = 0

	if tostring(unit):match("0x%x+") then
		v1 = tonumber(v2) or 0
	end

	if v1 == 0 then
		v1 = (unit.x or 0) * 131 + (unit.y or 0) * 313 + (unit.rank or 0) * 17

		if unit.sym then
			v1 = v1 + (string.byte(unit.sym, 1) or 0) * 101
		end

		if unit.subclass and type(unit.subclass) == "string" then
			for v5 = 1, #unit.subclass do
				v1 = v1 + (string.byte(unit.subclass, v5) or 0) * v5
			end
		end
	end

	v2 = math.sin(v1 * 12.9898) * 43758.5453
	v2 = v2 - math.floor(v2)
	unit._sweepPhase01 = v2

	return v2
end
local getPhasedSweepTime = function (p1, p2, p3)
		local v3, v4
		v4 = p1 % timeModulus

		if (p3 ~= nil and p3 or 4) <= 0 then
			return v4
		end

		return v4 + parseSweepRank(p2) * v3
	end

local getLegendarySweepShader = function()
	return _G.Render2.getLegendarySweepShader()
end

local getLegendaryFoilShader = function()
	return _G.Render2.getLegendaryFoilShader()
end

local getTintedFoilShader = function()
	return _G.Render2.getTintedFoilShader()
end

local getLegendaryShader = function()
	if caches.legendaryShader then
		return caches.legendaryShader
	end

	caches.legendaryShader = love.graphics.newShader([[
    extern vec4 u_frameUV;   // minU, minV, sizeU, sizeV
    extern vec4 u_color;     // rgb + base alpha
    extern float u_time;
    extern float u_alphaThr;
    extern vec2 u_grid;
    extern float u_starSize;

    float sampleA(Image tex, vec2 tc) {
      vec2 uvMin = u_frameUV.xy;
      vec2 uvMax = u_frameUV.xy + u_frameUV.zw;
      vec2 pad = vec2(0.00001);
      vec2 c = clamp(tc, uvMin + pad, uvMax - pad);
      return Texel(tex, c).a;
    }

    float hash21(vec2 p) {
      return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
    }

    float starMask(vec2 p, float size) {
      vec2 q = abs(p / max(0.0001, size));
      float r = length(q);
      float core = exp(-r * 12.0);
      float thick = 0.025;
      float decay = 8.0;
      float armH = smoothstep(thick, 0.0, q.y) * exp(-q.x * decay);
      float armV = smoothstep(thick, 0.0, q.x) * exp(-q.y * decay);
      return clamp(core + (armH + armV) * 2.0, 0.0, 1.0);
    }

    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      float spriteAlpha = sampleA(tex, tc);

      vec2 uvMin = u_frameUV.xy;
      vec2 uvSize = max(u_frameUV.zw, vec2(0.00001));
      vec2 uv = (tc - uvMin) / uvSize; // 0..1

      // 1. Golden Sweep (Sheen)
      float sweepSpeed = 0.8;
      float sweepT = fract(u_time * sweepSpeed);
      float sweepPos = -0.5 + sweepT * 2.0; // -0.5 to 1.5
      float sweepDist = abs((uv.x + uv.y) * 0.5 - sweepPos);
      float sweep = smoothstep(0.15, 0.0, sweepDist) * 0.6;
      sweep *= spriteAlpha; // Mask sweep to sprite shape

      // 2. Sparkles
      vec2 cell = uv * u_grid;
      vec2 g = floor(cell);
      float totalSparkle = 0.0;

      for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
          vec2 neighbor = vec2(float(x), float(y));
          vec2 currentG = g + neighbor;

          float jx = hash21(currentG + vec2(3.1, 7.7)) - 0.5;
          float jy = hash21(currentG + vec2(9.2, 2.4)) - 0.5;
          vec2 offset = vec2(jx, jy) * 0.4;

          vec2 cellCenterUV = uvMin + ( (currentG + 0.5 + offset) / u_grid ) * uvSize;
          float anchor = sampleA(tex, cellCenterUV);

          if (anchor > u_alphaThr) {
            float r = hash21(currentG);
            float pick = smoothstep(0.75, 0.98, r); // Fewer, but brighter stars

            if (pick > 0.0) {
               float phase = u_time * (2.0 + 1.5 * r) + r * 24.0;
               float s = sin(phase) * 0.5 + 0.5;
               float blink = smoothstep(0.5, 0.98, s);
               blink = blink * blink;

               vec2 f = fract(cell) - neighbor - 0.5 - offset;
               float size = u_starSize * (0.8 + 0.6 * r);
               float flare = starMask(f, size);

               totalSparkle += pick * blink * flare;
            }
          }
        }
      }

      // Combine
      float intensity = sweep + totalSparkle * 3.0;

      // Apply color
      return vec4(u_color.rgb, u_color.a * intensity);
    }
  ]])

	return caches.legendaryShader
end
local drawLegendarySpriteEffects = function (ui, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11)
		local v11, v12, v15, v16, v17, v18, v19, v20
		local v21, v22, v23, v24, v25, v26, v29, v30
		local v31, v32, v33, v34, v35, v36, v37, v38
		if p2 and p2._lanceAsset then
			require("src.ui.effects").lance_extension.drawUnit(p2, p2._lanceAsset, p2._lanceAnim, p2._lanceFrame, p3, p4, p5, p6, p7, p8, drawAwakeningBasicVisual, "front")
		end

		if p2 and (p2._spectralRushWraith or p2._spectralRushRim or p2.skill and p2.skill.wraithCast) and p3 and p4 then
			require("src.ui.effects").spectral_rush.drawHusk(p2, p3, p4, drawAwakeningBasicVisual(p2, p4, p5, p6, p7, p8, p10, p11))
		end

		if p2 and (p2._nightmareFlurryFx or p2._callOfTheDeadFx) and p4 then
			require("src.ui.effects").nightmare_flurry.drawBody(p2, true, p4, drawAwakeningBasicVisual(p2, p4, p5, p6, p7, p8, p10, p11))
		end

		if not (p2 and (p2.grade or p2.rarity)) then
			return
		end

		if tostring(v11):lower() == "legend" or v11 == "l" then
			v11 = "legendary"
		end

		if v11 == "r" then
			v11 = "rare"
		end

		if p2.jackpot5th == true or v11 == "prism" then
			return
		end

		if not p3 then
			return
		end

		v12 = ui and ui.battlefield
		v15 = v12 and (v12.timeStopT or 0) > 0 and not (p2 and countImprints(p2, "timeless"))

		if v11 ~= "legendary" and v11 ~= "advanced" and v11 ~= "rare" and v11 ~= "special" then
			return
		end

		p5, p6, p7, p8, p10, p11 = drawAwakeningBasicVisual(p2, p4, p5, p6, p7, p8, p10, p11)
		v16 = ui and ui.battle and (ui.battle.legendaryFoil or ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}

		if (v16.alpha ~= nil and v16.alpha or 0.2) <= 0 then
			return
		end

		v18 = nil

		if not ((v11 ~= "legendary" or getLegendaryFoilShader()) and getTintedFoilShader()) then
			return
		end

		p9 = p9 or 0
		p10 = p10 or 0
		p11 = p11 or 0
		v19 = love.graphics.getShader()
		v20, v21 = love.graphics.getBlendMode()
		v22, v23, v24, v25 = love.graphics.getColor()

		love.graphics.setShader(v18)

		v26 = (v16.angleDeg or 20) * math.pi / 180
		v29 = v16.cycleSec or 4

		v18:send("u_time", getPhasedSweepTime(love.timer.getTime(), p2, v29))
		v18:send("u_alpha", v17 * v25)
		v18:send("u_dir", {
			math.cos(v26),
			math.sin(v26)
		})
		v18:send("u_cycle", v29)
		v18:send("u_scale", v16.scale or 2.5)

		v30 = v16.grain or {}
		v31 = v16.film or {}

		v18:send("u_grainScale", v30.scale or 3)
		v18:send("u_grainAmp", v30.amp or 0.2)
		v18:send("u_filmFreq", v31.freq or 2)
		v18:send("u_filmAmp", v31.amp or 0.25)
		v18:send("u_specular", v16.specular or 0.35)
		v18:send("u_fresnelPow", v16.fresnelPow or 2.5)
		v18:send("u_colorGain", v16.colorGain or 1)
		v18:send("u_saturation", v15 and 0 or v16.saturation or 1)

		v32 = v16.mixBP or 0.55

		if not v18.hasUniform or not v18:hasUniform("u_mixBP") then
			pcall(function ()
				v18:send("u_mixBP", v32)
			end)
		else
			v18:send("u_mixBP", v32)
		end

		v32 = v16.pulse or {}

		v18:send("u_pulseAmp", v32.amp or 0)
		v18:send("u_pulseHz", v32.hz or 0)
		v18:send("u_pulseSharpness", v32.sharpness or 2)
		v18:send("u_pulseMin", v32.minMul or 0.65)

		if v11 ~= "legendary" then
			v33 = (v11 == "rare" or v11 == "special") and 1 or 0

			if not v18.hasUniform or not v18:hasUniform("u_sweepEnable") then
				pcall(function ()
					v18:send("u_sweepEnable", v33)
				end)
			else
				v18:send("u_sweepEnable", v33)
			end

			v34, v35, v36 = nil

			if v11 == "advanced" then
				v36 = 0.62
				v35 = 0.88
				v34 = 0.52
			elseif v11 == "special" then
				v36 = 0.8470588235294118
				v35 = 0.30980392156862746
				v34 = 0.9411764705882353
			else
				v36 = 0.96
				v35 = 0.68
				v34 = 0.44
			end

			if v15 then
				v37 = v34 * 0.299 + v35 * 0.587 + v36 * 0.114
				v36 = v37
				v35 = v37
				v34 = v37
			end

			v37, v38 = nil

			if v11 ~= "rare" then
				v37 = {
					v34 * 0.55,
					v35 * 0.55,
					v36 * 0.55
				}
				v38 = {
					v34 * 0.95 + 0.05,
					v35 * 0.95 + 0.05,
					v36 * 0.95 + 0.05
				}
			else
				v37 = {
					0,
					0,
					0
				}
				v38 = {
					0,
					0,
					0
				}
			end

			v18:send("u_tintLo", v37)
			v18:send("u_tintHi", v38)
			v18:send("u_sweepLo", {
				v34 * 0.55 + 0.45,
				v35 * 0.55 + 0.45,
				v36 * 0.55 + 0.45
			})
			v18:send("u_sweepHi", {
				1,
				1,
				1
			})
		end

		v35 = 0
		v36 = 0
		v37 = p3:getWidth()
		v38 = p3:getHeight()

		if p4 then
			v35, v36, v37, v38 = p4:getViewport()
		end

		v18:send("u_frameUV", {
			v33 > 0 and v35 / v33 or 0,
			v34 > 0 and v36 / v34 or 0,
			v33 > 0 and v37 / v33 or 0,
			v34 > 0 and v38 / v34 or 0
		})
		love.graphics.setColor(1, 1, 1, 1)

		if v21 ~= nil then
			love.graphics.setBlendMode("add", "alphamultiply")
		else
			love.graphics.setBlendMode("add")
		end

		if p4 then
			love.graphics.draw(p3, p4, p5, p6, p9, p7, p8, p10, p11)
		else
			love.graphics.draw(p3, p5, p6, p9, p7, p8, p10, p11)
		end

		love.graphics.setColor(v22, v23, v24, v25)
		love.graphics.setShader(v19)

		if v21 == nil then
			love.graphics.setBlendMode(v20)
		else
			love.graphics.setBlendMode(v20, v21)
		end
	end

local drawTimelessEffect = function(ui, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11)
	local v11, v14, v15, v16, v17, v18, v19, v20
	local v21, v22, v23, v24, v25, v26, v27
	if not p2 or not p2.grade then
		return
	end

	if p2.jackpot5th == true or p2.grade == "prism" then
		return
	end

	if not p3 or not p4 then
		return
	end

	v11 = ui and ui.battlefield
	v14 = v11 and (v11.timeStopT or 0) > 0 and not (p2 and countImprints(p2, "timeless"))
	p5, p6, p7, p8, p10, p11 = drawAwakeningBasicVisual(p2, p4, p5, p6, p7, p8, p10, p11)
	v16 = nil

	if p2.grade == "special" then
		v16 = {
			0.9411764705882353,
			0.30980392156862746,
			0.8470588235294118
		}
	elseif v15 == "advanced" then
		v16 = {
			0.6,
			1,
			0.6
		}
	elseif v15 == "rare" then
		v16 = {
			0.6,
			0.75,
			1
		}
	elseif v15 == "legendary" then
		v16 = {
			1,
			0.72,
			0.3
		}
	else
		return
	end

	if v14 then
		v17 = v16[1] * 0.299 + v16[2] * 0.587 + v16[3] * 0.114
		v16 = {
			v17,
			v17,
			v17
		}
	end

	if not getAlphaMaskTintShader() then
		return
	end

	p9 = p9 or 0
	p10 = p10 or 0
	p11 = p11 or 0
	v18 = love.graphics.getShader()
	v19, v20 = love.graphics.getBlendMode()
	v21, v22, v23, v24 = love.graphics.getColor()

	if (ui and ui.battle and ui.battle.gradeGlazeAlpha) == nil then
		v25 = 0
	end

	if v25 <= 0 then
		return
	end

	v26 = 1

	if v15 == "special" then
		v26 = 1
	elseif v15 == "advanced" then
		v26 = 0.9
	elseif v15 == "rare" then
		v26 = 1
	elseif v15 == "legendary" then
		v26 = 1.1
	end

	if v25 * v26 <= 0 then
		return
	end

	if v20 == nil then
		love.graphics.setBlendMode("alpha")
	else
		love.graphics.setBlendMode("alpha", v20)
	end

	love.graphics.setShader(v17)
	v17:send("u_tint", {
		v16[1],
		v16[2],
		v16[3]
	})
	v17:send("u_alpha", v27)
	love.graphics.setColor(1, 1, 1, v24)
	love.graphics.draw(p3, p4, p5, p6, p9, p7, p8, p10, p11)
	love.graphics.setColor(v21, v22, v23, v24)
	love.graphics.setShader(v18)

	if v20 ~= nil then
		love.graphics.setBlendMode(v19, v20)
	else
		love.graphics.setBlendMode(v19)
	end
end

local getSweepShader  

local spawnVfxProgress = function(p1)
	local v1, v2, v3, v4, v5, v6, v7, v8
	local v9
	if not p1 or not p1.spawnVFX then
		return 1, 0, 0, nil
	end

	v3 = v1.t or 0
	v4 = v1.dur and v1.dur[1] or 0.2
	v5 = v1.dur and v1.dur[2] or 0.35
	v6 = v1.dur and v1.dur[3] or 0.25
	v7, v8, v9 = nil

	if (p1.spawnVFX.phase or 1) == 1 then
		v7 = 0.4 * math.max(0, math.min(1, v3 / math.max(0.001, v4)))
		v8 = 1
	elseif v2 == 2 then
		v7 = 0.4 + 0.6 * math.max(0, math.min(1, v3 / math.max(0.001, v5)))
		v8 = 2
	else
		v9 = math.max(0, math.min(1, v3 / math.max(0.001, v6)))
		v7 = 1
		v8 = 3
	end

	return v7, v8, v9, v1
end

local emptyDraw = function(p1, p2, p3, p4, p5, p6, p7)
end

local drawCustomSpawnImage = function(p1, unit, p3, p4, p5, p6, p7, p8, p9, p10, p11, p12, p13)
	local v13, v14, v15, v16, v18, v19, v20, v21
	local v22, v23, v24, v25, v26, v27, v28, v29
	local v30, v31, v32, v33, v34, v35, v36, v37
	local v38, v40
	if not p11 then
		return
	end

	v13, v14 = nil
	p4, p5, p7, p8, v13, v14 = drawAwakeningBasicVisual(p1, p3, p4, p5, p7, p8)

	if (not p1 or not p1.customImage) and (not unit or not unit.image) or not p3 then
		return
	end

	v16 = math.max(1, math.floor(p6 / 32 + 0.5))
	v18, v19 = (function (unit, p2)
		local v2, v3, v4, v5
		if unit and unit.bounds and unit.bounds.idle and unit.bounds.idle[1] then
			return v2.x + v2.w * 0.5, v2.y + v2.h * 0.5
		end

		if unit and unit.frameW and unit.frameH then
			return unit.frameW * 0.5, unit.frameH * 0.5
		end

		if p2 then
			v2, v3, v4, v5 = p2:getViewport()

			return (v4 or 0) * 0.5, (v5 or 0) * 0.5
		end

		return 16, 16
	end)(unit, p3)

	if not p11.spawnAnchor then
		v20 = p5 - (v14 or 0) * (p8 or 1)
		p11.spawnAnchor = {
			cx = math.floor(p4 + (v18 - (v13 or 0)) * (p7 or 1) + 0.5),
			cy = math.floor(p5 + (v19 - (v14 or 0)) * (p8 or 1) + 0.5),
			top = v20,
			bottom = v20 + (unit and unit.frameH or p6) * (p8 or 1)
		}
	end

	v20 = p1.grade or "normal"
	v21 = v20 == "rare"
	v22 = v20 == "legendary" or v20 == "prism"

	if p9 == 1 and unit and p3 then
		v23 = math.max(0, 1 - p10)

		if v22 then
			v23 = math.max(0, 1 - p10 * 0.7)
		elseif v21 then
			v23 = math.max(0, 1 - p10 * 0.84)
		end

		if v23 > 0.001 and getWhiteFlashShader() then
			love.graphics.setShader(v24)
			v24:send("u_intensity", v23)
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(v15, p3, p4, p5, 0, p7, p8, v13, v14)
			love.graphics.setShader()
			love.graphics.setColor(1, 1, 1, 1)

			if v21 or v22 then
				love.graphics.setBlendMode("add")
				love.graphics.setColor(1, 1, 1, v23 * (v22 and 0.6 or 0.34))
				love.graphics.draw(v15, p3, p4, p5, 0, p7, p8, v13, v14)
				love.graphics.setBlendMode("alpha")
			end
		end
	end

	if p9 == 2 then
		v23 = p11.tint or {
			1,
			1,
			1
		}
		v24 = v23[1] or 1
		v25 = v23[2] or 1
		v26 = v23[3] or 1

		if v20 == "prism" then
			v27 = love.timer.getTime() * 2
			v24 = 0.5 + 0.5 * math.cos(v27)
			v25 = 0.5 + 0.5 * math.cos(v27 + 2.09)
			v26 = 0.5 + 0.5 * math.cos(v27 + 4.18)
		end

		if unit and p3 then
			v27 = p11.spawnAnchor.top
			v28 = p11.spawnAnchor.bottom
			v29 = 0.6 + 0.35 * (1 - math.abs(0.5 - p10) * 2)

			if v22 then
				v29 = math.min(1, v29 * 1.3)
			end

			if v21 then
				v29 = math.min(1, v29 * 1.16)
			end

			love.graphics.setBlendMode("add")

			if getSweepShader() then
				love.graphics.setShader(v30)

				v31 = _G.Render2 and _G.Render2.getCurrentTargetDPIScale and _G.Render2.getCurrentTargetDPIScale() or 1

				v30:send("u_yTop", v27 * v31)
				v30:send("u_yBot", v28 * v31)
				v30:send("u_pos", 0.25 + 0.45 * p10)
				v30:send("u_band", 0.22)
				v30:send("u_color", {
					v24,
					v25,
					v26
				})
				v30:send("u_alpha", v29)
				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.draw(v15, p3, p4, p5, 0, p7, p8, v13, v14)
				love.graphics.setShader()
			end

			v30 = 0.2 + 0.25 * (1 - math.abs(0.5 - p10) * 2)

			if v22 then
				v30 = v30 * 1.5
			end

			if v21 then
				v30 = v30 * 1.22
			end

			if v30 > 0.01 and getAlphaMaskTintShader() then
				love.graphics.setShader(v31)
				v31:send("u_tint", {
					v24,
					v25,
					v26
				})
				v31:send("u_alpha", v30)
				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.draw(v15, p3, p4, p5, 0, p7, p8, v13, v14)
				love.graphics.setShader()
			end

			if (v21 or v22) and p10 < 0.8 then
				v31 = (1 - p10 / 0.8) * (v22 and 0.5 or 0.32)
				v33 = 1
				v35 = v33 + (1.5 - v33) * p10 / 0.8
				v36 = p11.spawnAnchor.cx
				v37 = p11.spawnAnchor.cy

				if getAlphaMaskTintShader() then
					love.graphics.setShader(v38)
					v38:send("u_tint", {
						v24,
						v25,
						v26
					})
					v38:send("u_alpha", v31)
					love.graphics.draw(v15, p3, v36, v37, 0, p7 * v35, p8 * v35, v18, v19)

					if v22 and v32 > 0.2 then
						v40 = v33 + (v34 - v33) * (v32 - 0.2) / 0.8

						v38:send("u_alpha", v31 * 0.6)
						love.graphics.draw(v15, p3, v36, v37, 0, p7 * v40, p8 * v40, v18, v19)
					end

					love.graphics.setShader()
				end
			end

			love.graphics.setBlendMode("alpha")
			love.graphics.setColor(1, 1, 1, 1)
		else
			v27 = 0.8 + 0.2 * (1 - math.abs(0.5 - p10) * 2)

			if p11.hl then
				v28 = math.max(2, v16 * 2)

				love.graphics.setBlendMode("add")
				love.graphics.setColor(v24, v25, v26, v27)
				love.graphics.rectangle("fill", p4 - 2, p5 + math.floor(p6 * 0.18), p6 + 4, v28)
				love.graphics.setColor(1, 1, 1, v27 * 0.6)
				love.graphics.rectangle("fill", p4 - 1, p5 + math.floor(p6 * 0.18) + math.floor(v28 / 2), p6 + 2, math.max(1, v16))
				love.graphics.setBlendMode("alpha")
				love.graphics.setColor(1, 1, 1, 1)
			end

			love.graphics.setBlendMode("add")
			love.graphics.setColor(v24, v25, v26, 0.2 + 0.25 * (1 - math.abs(0.5 - p10) * 2))
			love.graphics.rectangle("fill", p4, p5 + math.floor(p6 * 0.15), p6, math.max(2, v16 * 3))
			love.graphics.rectangle("fill", p4 + math.floor(p6 * 0.15), p5 + math.floor(p6 * 0.32), math.floor(p6 * 0.7), math.max(2, v16 * 2))
			love.graphics.setBlendMode("alpha")
			love.graphics.setColor(1, 1, 1, 1)
		end
	end

	if p9 == 3 then
		v24 = nil

		if p11.puff then
			v24 = math.max(0, math.min(1, (v23.t or 0) / math.max(0.001, v23.dur or 0.2)))
		end

		if not unit and 0.25 * (1 - (v24 or p10)) > 0.01 then
			love.graphics.setBlendMode("add")
			love.graphics.setColor(1, 1, 1, v26)
			love.graphics.rectangle("line", p4 - 1, p5 - 1, p6 + 2, p6 + 2)
			love.graphics.rectangle("line", p4 - 2, p5 - 2, p6 + 4, p6 + 4)
			love.graphics.setBlendMode("alpha")
			love.graphics.setColor(1, 1, 1, 1)
		end
	end
end

local toNumberOr = function(p1)
	local v1
	if (tonumber(p1 or 1) or 1) == 2 then
		return 0.6, 1, 0.6
	end

	if v1 == 3 then
		return 0.6, 0.75, 1
	end

	if v1 == 4 then
		return 0.7, 0.4, 1
	end

	if v1 >= 5 then
		return 1, 0.75, 0.3
	end

	return 1, 1, 1
end

local pulseScale = function(p1, p2, p3, p4, p5, p6)
	local v6, v7, v10, v12, v14, v15, v16, v20
	local v21, v22, v24, v25
	if not p4 then
		return
	end

	v7 = nil
	v10 = v6 * 3
	v15 = math.floor(p3 * 0.44 + 0.5)
	v16 = math.floor(p3 * 1.7 + 0.5)
	v20, v21, v22 = toNumberOr(p5)

	love.graphics.setColor(v20, v21, v22, 0.85 * (math.max(0, math.min(1, (p4.t or 0) / (p4.dur or 1.8))) < 0.1 and v6 / 0.1 or v6 > 0.9 and 1 - (v6 - 0.9) / 0.1 or 1) * (v10 - math.floor(v10) < 0.5 and 1 or 0.85) * (0.85 + 0.15 * (0.5 + 0.5 * math.sin(2 * math.pi * 6 * (p4.t or 0)))))
	love.graphics.draw(require("src.ui.widgets").vertical_gradient.get(), math.floor(p1 - v15 / 2 + 0.5), math.floor(p2 - 2 + 0.5) - v16, 0, v15, v16 / 256)

	if p6 and p6.w and p6.h and p6.s and p6.s > 0 and shadow.get(p6.w, p6.h) and getAlphaMaskTintShader() then
		love.graphics.setShader(v25)
		v25:send("u_tint", {
			v20,
			v21,
			v22
		})
		v25:send("u_alpha", 0.75 * v7 * v12 * v14)
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(v24, math.floor(p1 + 0.5), math.floor(p2 + (p6.yoff or 0) + 0.5), 0, p6.s, p6.s, p6.w / 2, p6.h)
		love.graphics.setShader()
	end

	love.graphics.setColor(1, 1, 1, 1)
end

local getOpaqueWidth = function(p1, p2, p3, p4, p5)
	local v5, v6, v7, v8, v9, v10, v11, v12
	local v13, v14, v15, v16, v17, v18, v19, v20
	local v21, v24, v25, v26, v28, v29, v30, v31
	local v32, v33, v34
	if not p1 or not p3 then
		return nil
	end

	v5, v6, v7, v8 = p3:getViewport()

	if (caches.opaqueWidths[p1] or {})[v5 .. "," .. v6 .. "," .. v7 .. "," .. v8] then
		return v10[v9]
	end

	if not p2 then
		v10[v9] = v7
		caches.opaqueWidths[p1] = v10

		return v7
	end

	v12 = v7
	v13 = -1
	v14 = math.max(1, math.min(p5 or 3, v8))
	v15 = math.floor(v8 / 2)
	v16 = math.min(math.floor(v8 * 0.4), v8 - 1)

	for v20 = 0, v7 - 1 do
		v21 = 0

		for v25 = -v16, v16 do
			if v15 + v25 >= 0 and v26 < v8 then
				v29, v30, v31, v32 = v11:getPixel(v5 + v20, v6 + v26)

				if p4 < v32 and v14 <= v21 + 1 then
					v12 = v20

					break
				end
			end
		end

		if v12 < v7 then
			break
		end
	end

	for v20 = v7 - 1, 0, -1 do
		v21 = 0

		for v25 = -v16, v16 do
			if v15 + v25 >= 0 and v26 < v8 then
				v29, v30, v31, v32 = v11:getPixel(v5 + v20, v6 + v26)

				if p4 < v32 and v14 <= v21 + 1 then
					v13 = v20

					break
				end
			end
		end

		if v13 >= 0 then
			break
		end
	end

	v17 = v12 <= v13 and v13 - v12 + 1 or v7

	if v13 < v12 then
		v18 = math.max(0.05, p4 * 0.5)
		v19 = -1
		v20 = -1

		for v24 = 0, v7 - 1 do
			for v28 = 0, v8 - 1 do
				v31, v32, v33, v34 = v11:getPixel(v5 + v24, v6 + v28)

				if v18 < v34 then
					v19 = v24

					break
				end
			end

			if v19 >= 0 then
				break
			end
		end

		for v24 = v7 - 1, 0, -1 do
			for v28 = 0, v8 - 1 do
				v31, v32, v33, v34 = v11:getPixel(v5 + v24, v6 + v28)

				if v18 < v34 then
					v20 = v24

					break
				end
			end

			if v20 >= 0 then
				break
			end
		end

		if v19 >= 0 and v19 <= v20 then
			v17 = v20 - v19 + 1
		end
	end

	v10[v9] = v17
	caches.opaqueWidths[p1] = v10

	return v17
end

local getExactOpaqueWidth = function(p1, p2, p3, p4)
	local v4, v5, v6, v7, v8, v9, v10, v11
	local v12, v13, v16, v20, v23, v24, v25, v26
	if not p1 or not p3 then
		return nil
	end

	v4, v5, v6, v7 = p3:getViewport()

	if (caches.exactOpaqueWidths[p1] or {})[v4 .. "," .. v5 .. "," .. v6 .. "," .. v7 .. "," .. tostring(p4)] then
		return v9[v8]
	end

	if not p2 then
		v9[v8] = v6
		caches.exactOpaqueWidths[p1] = v9

		return v6
	end

	v11 = -1
	v12 = -1

	for v16 = 0, v6 - 1 do
		for v20 = 0, v7 - 1 do
			v23, v24, v25, v26 = v10:getPixel(v4 + v16, v5 + v20)

			if p4 < v26 then
				v11 = v16

				break
			end
		end

		if v11 >= 0 then
			break
		end
	end

	for v16 = v6 - 1, 0, -1 do
		for v20 = 0, v7 - 1 do
			v23, v24, v25, v26 = v10:getPixel(v4 + v16, v5 + v20)

			if p4 < v26 then
				v12 = v16

				break
			end
		end

		if v12 >= 0 then
			break
		end
	end

	v13 = v11 >= 0 and v11 <= v12 and v12 - v11 + 1 or v6
	v9[v8] = v13
	caches.exactOpaqueWidths[p1] = v9

	return v13
end

local drawSpiritBlessing = function(p1, unit, p3, p4, p5, p6, p7, p8, p9)
	local v9, v10, v11, v12, v13, v14, v15, v16
	local v17, v18, v19, v20, v21, v22, v23, v24
	local v26, v27, v28, v29, v30, v31, v32, v33
	local v34, v35, v36, v37, v38, v40, v41, v42
	local v43, v44, v45, v46, v49, v50, v51, v52
	local v53, v54, v55, v58, v59, v61, v62, v64
	local v65
	v9 = p9 and p9.itemBuffs
	v10 = v9 and v9.global and v9.global.primeStrength
	v12 = v10 and v10.active and v10.t0 and v10.dur

	if not (p1._spiritBlessingMul and p1._spiritBlessingStart and p1._spiritBlessingDur) and not v12 then
		return
	end

	p4, p5, p6, p7 = drawAwakeningBasicVisual(p1, p3, p4, p5, p6, p7)
	v13 = love.timer.getTime()
	v14, v15, v16, v17, v18, v19, v20 = nil

	if v11 and v13 - p1._spiritBlessingStart >= 0 and v21 < p1._spiritBlessingDur then
		v16 = "sage"
		v14 = v21
		v15 = p1._spiritBlessingDur
		v17 = {
			0.55,
			0.25,
			0.95
		}
		v18 = {
			0.7,
			0.4,
			1
		}
		v19 = true
		v20 = 0.65
	end

	if not v16 and v12 and v13 - v10.t0 >= 0 and v21 < v10.dur then
		v16 = "prime"
		v14 = v21
		v15 = v10.dur
	end

	if not v16 then
		return
	end

	v21 = ui and ui.battle and ui.battle.primeStrengthBeam or {}
	v23 = nil
	v23 = v14 / v15 < 0.12 and v22 / 0.12 or v22 > 0.88 and 1 - (v22 - 0.88) / 0.12 or 1
	v24 = v21.lengthFactor or 0.75
	v26 = v21.opaqueAlphaThresh ~= nil and v21.opaqueAlphaThresh or 0.9
	v27 = v21.minOpaqueRunY or 6
	v28 = v17 or v21.color or {
		1,
		0.45,
		0.2
	}
	v29 = v18 or v21.sparkColor or {
		1,
		0.55,
		0.25
	}
	v30 = v20 or v21.alphaBottom or 0.65
	v31 = v21.alphaTop or 0
	v32 = v21.widthScale or 1
	v33 = v21.widthPaddingPx or 0
	v34 = v19 ~= nil and v19 or v21.additiveBlend ~= false
	v35 = v21.sparkCount or 4
	v36 = v21.enableSparks ~= false
	v37 = math.floor(p1.x + 0.5)
	v38 = p1.y - p8 / 2 + p8 - 1 + 1
	v40 = p3 and select(3, p3:getViewport()) or unit and unit.frameW or p8

	if v21.useOpaqueWidth ~= false and unit and unit.image and p3 then
		v41 = nil

		if v21.preciseWidth then
			v41 = getExactOpaqueWidth(unit.image, unit.imageData, p3, v21.preciseAlphaThresh or v26 * 0.6)
		end

		if (v41 or getOpaqueWidth(unit.image, unit.imageData, p3, v26, v27)) and v41 > 2 then
			v40 = v41

			if v21.widthEdgePadPx then
				v40 = math.max(1, v40 - v21.widthEdgePadPx * 2)
			end
		end
	end

	v44 = math.floor(v37 - math.max(2, math.floor(math.floor(v40 * math.abs(p6) * v32 + 0.5) + v33 + 0.5)) / 2 + 0.5)
	v45 = math.floor(v38 - math.floor(p8 * v24 + 0.5) + 0.5)
	v46 = p1.id or 0
	v49 = v30 * v23 * (0.7 + 0.3 * (0.5 + 0.5 * math.sin(v13 * 11 + v46))) * (0.85 + 0.15 * (0.5 + 0.5 * math.sin(v13 * 23 + v46 * 0.37)))
	v50 = v31
	v51 = v28[1]
	v52 = v28[2]
	v53 = v28[3]
	v54 = love.graphics.getBlendMode()

	if v34 then
		love.graphics.setBlendMode("add", "alphamultiply")
	else
		love.graphics.setBlendMode("alpha")
	end

	if getSharedBeamMesh() then
		v55:setTexture(nil)
		love.graphics.setColor(v51, v52, v53, v49)
		love.graphics.draw(v55, v44, v45, 0, v42, v43)
	end

	if v21.debugWidth then
		love.graphics.setColor(0, 0, 0, 0.35)
		love.graphics.rectangle("line", v44 + 0.5, v45 + 0.5, v42 - 1, v43 - 1)
		love.graphics.setColor(1, 1, 1, 1)
	end

	if v36 and v35 > 0 then
		for v58 = 1, v35 do
			v61 = (v13 * (1 + v58 * 0.2) + v46 * 0.13 + v58 * 0.77) % 1

			if v21.sparkDirection == "up" or v21.sparkUp == true then
				v61 = 1 - v61
			end

			v62 = math.floor(v61 * (v43 - 6))
			v64 = math.floor(math.sin(v46 + v58 * 12.345) * 43758.5453 % 1 * (v42 - 4))

			if (1 - math.abs(v59 * 2 - 1)) * v49 * 0.85 > 0.01 then
				love.graphics.setColor(v29[1], v29[2], v29[3], v65)
				love.graphics.rectangle("fill", v44 + v64 + 2, v45 + v62 + 2, 2, 6)
			end
		end
	end

	love.graphics.setBlendMode(v54)
	love.graphics.setColor(1, 1, 1, 1)
end

local drawForestFragment = function(p1, unit, p3, p4, p5, p6, p7, p8, p9)
	local v9, v10, v11, v12, v13, v16, v17, v18
	local v19, v21, v22, v23, v24, v25, v26, v27
	local v28, v29, v30, v31, v32, v33, v35, v36
	local v37, v38, v39, v40, v41, v44, v45, v46
	local v47, v48, v49, v50, v53, v54, v56, v57
	local v59, v60
	v9 = p9 and p9.itemBuffs

	if not v9 or not v9.global or not v9.global.forestFragment or not v10.active or not v10.t0 or not v10.dur then
		return
	end

	p4, p5, p6, p7 = drawAwakeningBasicVisual(p1, p3, p4, p5, p6, p7)

	if love.timer.getTime() - v10.t0 < 0 or v10.dur <= v12 then
		return
	end

	v13 = p1.role or unit.role

	if not (v13 == "archer" or v13 == "mage" or (p1.distance or unit.distance or 0) >= 100) then
		return
	end

	v16 = ui and ui.battle and ui.battle.primeStrengthBeam or {}
	v18 = nil
	v18 = v12 / v10.dur < 0.12 and v17 / 0.12 or v17 > 0.88 and 1 - (v17 - 0.88) / 0.12 or 1
	v19 = v16.lengthFactor or 0.75
	v21 = v16.opaqueAlphaThresh ~= nil and v16.opaqueAlphaThresh or 0.9
	v22 = v16.minOpaqueRunY or 6
	v23 = {
		1,
		0.45,
		0.2
	}
	v24 = {
		1,
		0.55,
		0.25
	}
	v25 = v16.alphaBottom or 0.65
	v26 = v16.alphaTop or 0
	v27 = v16.widthScale or 1
	v28 = v16.widthPaddingPx or 0
	v29 = v16.additiveBlend ~= false
	v30 = v16.sparkCount or 4
	v31 = v16.enableSparks ~= false
	v32 = math.floor(p1.x + 0.5)
	v33 = p1.y - p8 / 2 + p8 - 1 + 1
	v35 = p3 and select(3, p3:getViewport()) or unit and unit.frameW or p8

	if v16.useOpaqueWidth ~= false and unit and unit.image and p3 then
		v36 = nil

		if v16.preciseWidth then
			v36 = getExactOpaqueWidth(unit.image, unit.imageData, p3, v16.preciseAlphaThresh or v21 * 0.6)
		end

		if (v36 or getOpaqueWidth(unit.image, unit.imageData, p3, v21, v22)) and v36 > 2 then
			v35 = v36

			if v16.widthEdgePadPx then
				v35 = math.max(1, v35 - v16.widthEdgePadPx * 2)
			end
		end
	end

	v39 = math.floor(v32 - math.max(2, math.floor(math.floor(v35 * math.abs(p6) * v27 + 0.5) + v28 + 0.5)) / 2 + 0.5)
	v40 = math.floor(v33 - math.floor(p8 * v19 + 0.5) + 0.5)
	v41 = p1.id or 0
	v44 = v25 * v18 * (0.7 + 0.3 * (0.5 + 0.5 * math.sin(v11 * 11 + v41))) * (0.85 + 0.15 * (0.5 + 0.5 * math.sin(v11 * 23 + v41 * 0.37)))
	v45 = v26
	v46 = v23[1]
	v47 = v23[2]
	v48 = v23[3]
	v49 = nil

	if v29 then
		v49 = love.graphics.getBlendMode()

		love.graphics.setBlendMode("add", "alphamultiply")
	end

	if getSharedBeamMesh() then
		v50:setTexture(nil)
		love.graphics.setColor(v46, v47, v48, v44)
		love.graphics.draw(v50, v39, v40, 0, v37, v38)
	end

	if v16.debugWidth then
		love.graphics.setColor(0, 0, 0, 0.35)
		love.graphics.rectangle("line", v39 + 0.5, v40 + 0.5, v37 - 1, v38 - 1)
		love.graphics.setColor(1, 1, 1, 1)
	end

	if v31 and v30 > 0 then
		for v53 = 1, v30 do
			v56 = (v11 * (1 + v53 * 0.2) + v41 * 0.13 + v53 * 0.77) % 1

			if v16.sparkDirection == "up" or v16.sparkUp == true then
				v56 = 1 - v56
			end

			v57 = math.floor(v56 * (v38 - 6))
			v59 = math.floor(math.sin(v41 + v53 * 12.345) * 43758.5453 % 1 * (v37 - 4))

			if (1 - math.abs(v54 * 2 - 1)) * v44 * 0.85 > 0.01 then
				love.graphics.setColor(v24[1], v24[2], v24[3], v60)
				love.graphics.rectangle("fill", v39 + v59 + 2, v40 + v57 + 2, 2, 6)
			end
		end
	end

	if v29 then
		love.graphics.setBlendMode(v49)
	end

	love.graphics.setColor(1, 1, 1, 1)
end

local drawBrickShield = function(p1, unit, p3, p4, p5, p6, p7, p8, p9)
	local v9, v10, v11, v12, v13, v14, v15, v16
	local v18, v19, v20, v21, v22, v23, v24, v25
	local v26, v27, v28, v29, v30, v32, v33, v34
	local v35, v36, v37, v38, v41, v42, v43, v44
	local v45, v46, v47, v50, v51, v53, v54, v56
	local v57
	v9 = p9 and p9.itemBuffs

	if not v9 or not v9.global or not v9.global.brickShield or not v10.active or not v10.t0 or not v10.dur then
		return
	end

	p4, p5, p6, p7 = drawAwakeningBasicVisual(p1, p3, p4, p5, p6, p7)

	if love.timer.getTime() - v10.t0 < 0 or v10.dur <= v12 then
		return
	end

	v13 = ui and ui.battle and ui.battle.primeStrengthBeam or {}
	v15 = nil
	v15 = v12 / v10.dur < 0.12 and v14 / 0.12 or v14 > 0.88 and 1 - (v14 - 0.88) / 0.12 or 1
	v16 = v13.lengthFactor or 0.75
	v18 = v13.opaqueAlphaThresh ~= nil and v13.opaqueAlphaThresh or 0.9
	v19 = v13.minOpaqueRunY or 6
	v20 = {
		0.2,
		1,
		0.2
	}
	v21 = {
		0.4,
		1,
		0.4
	}
	v22 = v13.alphaBottom or 0.65
	v23 = v13.alphaTop or 0
	v24 = v13.widthScale or 1
	v25 = v13.widthPaddingPx or 0
	v26 = v13.additiveBlend ~= false
	v27 = v13.sparkCount or 4
	v28 = v13.enableSparks ~= false
	v29 = math.floor(p1.x + 0.5)
	v30 = p1.y - p8 / 2 + p8 - 1 + 1
	v32 = p3 and select(3, p3:getViewport()) or unit and unit.frameW or p8

	if v13.useOpaqueWidth ~= false and unit and unit.image and p3 then
		v33 = nil

		if v13.preciseWidth then
			v33 = getExactOpaqueWidth(unit.image, unit.imageData, p3, v13.preciseAlphaThresh or v18 * 0.6)
		end

		if (v33 or getOpaqueWidth(unit.image, unit.imageData, p3, v18, v19)) and v33 > 2 then
			v32 = v33

			if v13.widthEdgePadPx then
				v32 = math.max(1, v32 - v13.widthEdgePadPx * 2)
			end
		end
	end

	v36 = math.floor(v29 - math.max(2, math.floor(math.floor(v32 * math.abs(p6) * v24 + 0.5) + v25 + 0.5)) / 2 + 0.5)
	v37 = math.floor(v30 - math.floor(p8 * v16 + 0.5) + 0.5)
	v38 = p1.id or 0
	v41 = v22 * v15 * (0.7 + 0.3 * (0.5 + 0.5 * math.sin(v11 * 11 + v38))) * (0.85 + 0.15 * (0.5 + 0.5 * math.sin(v11 * 23 + v38 * 0.37)))
	v42 = v23
	v43 = v20[1]
	v44 = v20[2]
	v45 = v20[3]
	v46 = nil

	if v26 then
		v46 = love.graphics.getBlendMode()

		love.graphics.setBlendMode("add", "alphamultiply")
	end

	if getSharedBeamMesh() then
		v47:setTexture(nil)
		love.graphics.setColor(v43, v44, v45, v41)
		love.graphics.draw(v47, v36, v37, 0, v34, v35)
	end

	if v13.debugWidth then
		love.graphics.setColor(0, 0, 0, 0.35)
		love.graphics.rectangle("line", v36 + 0.5, v37 + 0.5, v34 - 1, v35 - 1)
		love.graphics.setColor(1, 1, 1, 1)
	end

	if v28 and v27 > 0 then
		for v50 = 1, v27 do
			v53 = (v11 * (1 + v50 * 0.2) + v38 * 0.13 + v50 * 0.77) % 1

			if v13.sparkDirection == "up" or v13.sparkUp == true then
				v53 = 1 - v53
			end

			v54 = math.floor(v53 * (v35 - 6))
			v56 = math.floor(math.sin(v38 + v50 * 12.345) * 43758.5453 % 1 * (v34 - 4))

			if (1 - math.abs(v51 * 2 - 1)) * v41 * 0.85 > 0.01 then
				love.graphics.setColor(v21[1], v21[2], v21[3], v57)
				love.graphics.rectangle("fill", v36 + v56 + 2, v37 + v54 + 2, 2, 6)
			end
		end
	end

	if v26 then
		love.graphics.setBlendMode(v46)
	end

	love.graphics.setColor(1, 1, 1, 1)
end
getSweepShader = function ()
		local v1, v2
		if caches.sweepShader ~= nil then
			return caches.sweepShader or nil
		end

		v1, v2 = pcall(love.graphics.newShader, [[
    extern number u_yTop;   // screen-space top Y of sprite
    extern number u_yBot;   // screen-space bottom Y of sprite
    extern number u_pos;    // 0..1 sweep progress (0 bottom -> 1 top)
    extern number u_band;   // band thickness as fraction of sprite height (e.g., 0.25)
    extern vec3   u_color;  // glow color
    extern number u_alpha;  // overall intensity multiplier
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 px = Texel(tex, tc) * color;
      if (px.a <= 0.001) return vec4(0.0);
      float top = float(u_yTop);
      float bot = float(u_yBot);
      float h = max(1.0, bot - top);
      // Center of band, moving bottom -> top
      float cy = bot - clamp(u_pos, 0.0, 1.0) * h;
      float dy = abs(sc.y - cy);
      float halfW = max(1.0, h * clamp(u_band, 0.02, 1.0) * 0.5);
      // Soft profile: 1 at center, fades to 0 at |dy|>=halfW
      float t = clamp(1.0 - dy / halfW, 0.0, 1.0);
      // Sharpen the peak slightly
      float glow = pow(t, 1.5);
      // Multiply by source alpha so only sprite area glows
      float a = glow * px.a * clamp(u_alpha, 0.0, 2.0);
      return vec4(u_color * a, a);
    }
  ]])
		caches.sweepShader = v1 and v2 or false

		return caches.sweepShader or nil
	end

_G.__slotDrawAbsorbSweepSprite = function(p1, p2, p3, p4, p5, p6, p7, p8)
	local v8, v9, v10, v12, v13, v14, v15
	v8 = getSweepShader()

	if not v8 or not p1 or not p2 or not p8 then
		return false
	end

	v9 = math.max(0, math.min(1, (p8.t or 0) / (p8.dur or 0.6)))
	v10 = math.max(0, math.sin(math.pi * v9))
	v12 = (p8.alpha or 1) * (1 + (p8.breatheAlphaAmp or 0.18) * v10)
	v13 = p8.color or {
		1,
		0.93,
		0.55
	}

	love.graphics.setShader(v8)

	v14 = _G.Render2 and _G.Render2.getCurrentTargetDPIScale and _G.Render2.getCurrentTargetDPIScale() or 1

	v8:send("u_yTop", p4 * v14)
	v8:send("u_yBot", (p4 + p7) * v14)
	v8:send("u_pos", v9)
	v8:send("u_band", (p8.band or 0.28) * (1 + (p8.breatheBandAmp or 0.22) * v10 * v10))
	v8:send("u_color", {
		v13[1] or 1,
		v13[2] or 0.93,
		v13[3] or 0.55
	})
	v8:send("u_alpha", v12)
	v15 = love.graphics.getBlendMode()
	love.graphics.setBlendMode("add", "alphamultiply")
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(p1, p2, p3, p4, 0, p5, p6)
	love.graphics.setBlendMode(v15)
	love.graphics.setShader()

	return true
end

local getGoldOutlinePulseShader = function()
	if caches.goldOutlinePulseShader then
		return caches.goldOutlinePulseShader
	end

	caches.goldOutlinePulseShader = love.graphics.newShader([[
    extern number u_time;   // seconds
    extern number u_freq;   // Hz
    extern vec3  u_base;    // base dark-gold
    extern vec3  u_peak;    // peak gold
    extern number u_lumaThresh; // luminance threshold (0..1, pixels darker than this get recolored)
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      vec4 px = Texel(tex, tc) * color;
      if (px.a <= 0.001) return vec4(0.0);
      // Calculate luminance (perceived brightness)
      float luma = dot(px.rgb, vec3(0.299, 0.587, 0.114));
      // Only recolor very dark pixels (outline), keep bright pixels (eyes, highlights) unchanged
      if (luma < u_lumaThresh) {
        float s = 0.5 + 0.5 * sin(6.2831853 * u_freq * u_time);
        // Stronger pulse: blend from base to peak more aggressively
        vec3 gold = mix(u_base, u_peak, s * 0.85);
        return vec4(gold, px.a);
      }
      return px;
    }
  ]])

	return caches.goldOutlinePulseShader
end

_G.__slotGetCavalryAssaultWeaponShader = function()
	if caches.cavalryAssaultWeaponShader then
		return caches.cavalryAssaultWeaponShader
	end

	caches.cavalryAssaultWeaponShader = love.graphics.newShader([[
    extern number u_alpha;
    extern vec3 u_color;
    extern vec3 u_palette0;
    extern vec3 u_palette1;
    extern vec3 u_palette2;
    extern vec3 u_palette3;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 px = Texel(tex, tc);
      if (px.a <= 0.05) discard;
      vec3 rgb = floor(px.rgb * 255.0 + 0.5);
      vec3 p0 = floor(u_palette0 * 255.0 + 0.5);
      vec3 p1 = floor(u_palette1 * 255.0 + 0.5);
      vec3 p2 = floor(u_palette2 * 255.0 + 0.5);
      vec3 p3 = floor(u_palette3 * 255.0 + 0.5);
      bool hit0 = all(equal(rgb, p0));
      bool hit1 = all(equal(rgb, p1));
      bool hit2 = all(equal(rgb, p2));
      bool hit3 = all(equal(rgb, p3));
      if (!(hit0 || hit1 || hit2 || hit3)) discard;
      return vec4(u_color, px.a * u_alpha) * color;
    }
  ]])

	return caches.cavalryAssaultWeaponShader
end

_G.__slotGetHighElfBarrierPaletteFlashShader = function()
	if caches.highElfBarrierPaletteFlashShader then
		return caches.highElfBarrierPaletteFlashShader
	end

	caches.highElfBarrierPaletteFlashShader = love.graphics.newShader([[
    extern vec3 u_target;
    extern vec3 u_flash;
    extern number u_alpha;
    extern number u_tolerance;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 px = Texel(tex, tc);
      if (px.a <= 0.05) discard;
      float d = distance(px.rgb, u_target);
      if (d > u_tolerance) discard;
      float edge = 1.0 - smoothstep(u_tolerance * 0.45, u_tolerance, d);
      vec3 outColor = mix(px.rgb, u_flash, 0.86);
      return vec4(outColor, px.a * u_alpha * edge) * color;
    }
  ]])

	return caches.highElfBarrierPaletteFlashShader
end

_G.__slotGetOrcArchRagePaletteShader = function()
	if caches.orcArchRagePaletteShader then
		return caches.orcArchRagePaletteShader
	end

	caches.orcArchRagePaletteShader = love.graphics.newShader([[
    extern number u_blend;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 px = Texel(tex, tc);
      if (px.a <= 0.05) discard;
      vec3 rgb = floor(px.rgb * 255.0 + 0.5);
      bool hit0 = all(equal(rgb, vec3(32.0, 152.0, 48.0)));
      bool hit1 = all(equal(rgb, vec3(24.0, 104.0, 32.0)));
      if (!(hit0 || hit1)) discard;
      vec3 rage = vec3(0.86, 0.12, 0.08);
      if (hit1) {
        rage = vec3(0.50, 0.05, 0.06);
      }
      vec3 outColor = mix(px.rgb, rage, clamp(u_blend, 0.0, 1.0));
      return vec4(outColor, px.a * clamp(u_blend, 0.0, 1.0)) * color;
    }
  ]])

	return caches.orcArchRagePaletteShader
end

local getJudgementTintShader = function()
	if caches.judgementTintShader then
		return caches.judgementTintShader
	end

	caches.judgementTintShader = love.graphics.newShader([[
    extern number u_strength;    // global fade 0..1
    extern number u_weight;      // per-layer intensity weight 0..1
    extern number u_targetHue;   // 0..1 hue target (red moon ~0.0 or slightly shifted)
    extern number u_hueBlend;    // how strongly to move hue toward target
    extern number u_satGain;     // additive saturation gain scaled by strength
    extern number u_valDarken;   // darken factor for shadows
  extern number u_highlightPreserve; // 0..1 preserve highlight brightness
  extern number u_greenGuard;  // reduce shift on pure greens (0..1)
  extern number u_redBias;     // extra red lift for midtones (0..1)
  extern vec3  u_fogColor;     // red fog color
  extern number u_fogAmt;      // 0..1 fog blending amount
  extern number u_desat;       // 0..1 desaturate non-red hues

  extern number u_poisonStrength;
  extern number u_chillStrength;
  extern number u_grayscale;
  extern bool u_ts_active;
  extern vec2 u_ts_center;
  extern number u_ts_radius;
  extern number u_ts_softness;

    vec3 rgb2hsv(vec3 c){
      float maxc = max(c.r, max(c.g, c.b));
      float minc = min(c.r, min(c.g, c.b));
      float delta = maxc - minc;
      float h = 0.0;
      if (delta > 1e-5){
        if (maxc == c.r){ h = mod((c.g - c.b) / delta, 6.0); }
        else if (maxc == c.g){ h = ((c.b - c.r) / delta) + 2.0; }
        else { h = ((c.r - c.g) / delta) + 4.0; }
        h /= 6.0;
        if (h < 0.0) h += 1.0;
      }
      float s = (maxc <= 0.0) ? 0.0 : (delta / maxc);
      float v = maxc;
      return vec3(h,s,v);
    }
    vec3 hsv2rgb(vec3 h){
      float H = h.x * 6.0;
      float C = h.z * h.y;
      float X = C * (1.0 - abs(mod(H,2.0)-1.0));
      vec3 rgb = vec3(0.0);
      if (0.0 <= H && H < 1.0) rgb = vec3(C,X,0.0);
      else if (1.0 <= H && H < 2.0) rgb = vec3(X,C,0.0);
      else if (2.0 <= H && H < 3.0) rgb = vec3(0.0,C,X);
      else if (3.0 <= H && H < 4.0) rgb = vec3(0.0,X,C);
      else if (4.0 <= H && H < 5.0) rgb = vec3(X,0.0,C);
      else if (5.0 <= H && H < 6.0) rgb = vec3(C,0.0,X);
      float m = h.z - C;
      return rgb + m;
    }
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      vec4 src = Texel(tex, tc) * color;
      if (src.a < 0.001) return vec4(0.0);
      float strength = u_strength * u_weight;
      vec3 outRGB = src.rgb;
      if (strength > 0.0001) {
        vec3 hsv = rgb2hsv(src.rgb);
        // Guard greens: reduce hue shift for strong green midtones to prevent unnatural magenta
        float greenness = clamp(src.g - max(src.r, src.b), 0.0, 1.0); // >0 if g dominates
        float guard = mix(1.0, 1.0 - u_greenGuard, greenness);
        // Shift hue toward target
        float hueDiff = u_targetHue - hsv.x;
        // wrap shortest path
        if (hueDiff > 0.5) hueDiff -= 1.0; else if (hueDiff < -0.5) hueDiff += 1.0;
        hsv.x += hueDiff * u_hueBlend * strength * guard;
        if (hsv.x < 0.0) hsv.x += 1.0; else if (hsv.x > 1.0) hsv.x -= 1.0;
        // Saturation shaping: boost slightly, but desaturate hues far from target (prevents harsh greens/blues)
        // angular distance in hue space (wrapped)
        float diff = u_targetHue - hsv.x;
        if (diff > 0.5) diff -= 1.0; else if (diff < -0.5) diff += 1.0;
        float ad = abs(diff);
        // k near 1.0 for colors far from red, 0.0 for near red
        float k = smoothstep(0.12, 0.38, ad);
        float desatAmt = u_desat * strength * k;
        hsv.y = clamp(hsv.y + u_satGain * strength - desatAmt, 0.0, 1.0);
        // Avoid contrast boost: minimal value shaping, preserve highlights strongly
        float preserve = smoothstep(0.0, 1.0, hsv.z);
        // tiny lift toward mid to prevent crushed shadows (reduces contrast)
        float lift = 0.03 * strength * (1.0 - preserve * u_highlightPreserve);
        hsv.z = clamp(mix(hsv.z, 0.6, lift), 0.0, 1.0);
        outRGB = hsv2rgb(hsv);
        // Add slight red grade to midtones to ensure perceptible "red moon" feel
        float lumaOut = dot(outRGB, vec3(0.299, 0.587, 0.114));
        float redLift = u_redBias * strength * smoothstep(0.15, 0.85, 1.0 - lumaOut);
        outRGB.r = clamp(outRGB.r + redLift, 0.0, 1.0);
        // Red fog blend to lower contrast and unify palette
        float fogF = u_fogAmt * strength;
        outRGB = mix(outRGB, u_fogColor, fogF);
        // Keep some original detail, but lighter mix to avoid washing out the tint
        float detailMix = 0.06 * strength;
        outRGB = mix(outRGB, src.rgb, detailMix);
      }

      // Poison Tint (Sickly Muddy Green)
      if (u_poisonStrength > 0.001) {
        vec3 sicklyGreen = vec3(0.22, 0.42, 0.10);
        vec3 multiplied = outRGB * sicklyGreen * 1.5;
        outRGB = mix(outRGB, multiplied, u_poisonStrength * 0.85);
        outRGB.g += u_poisonStrength * 0.06;
      }

      // Chill Tint (Blue Filter)
      if (u_chillStrength > 0.001) {
        vec3 chillColor = vec3(0.1, 0.35, 1.0);
        vec3 tinted = outRGB * chillColor * 2.1;
        outRGB = mix(outRGB, tinted, u_chillStrength * 0.7);
      }

      // Time Stop Grayscale (Radial Wave)
      float tsMask = 1.0;
      if (u_ts_active) {
        float dist = distance(sc, u_ts_center);
        float edge = smoothstep(u_ts_radius, u_ts_radius + u_ts_softness, dist);
        tsMask = 1.0 - edge;
      }
      float grayAmt = u_grayscale * tsMask;
      if (grayAmt > 0.001) {
        float gray = dot(outRGB, vec3(0.299, 0.587, 0.114));
        outRGB = mix(outRGB, vec3(gray), grayAmt);
      }

      return vec4(outRGB, src.a);
    }
  ]])

	return caches.judgementTintShader
end

local getJudgementSkyShader = function()
	if caches.judgementSkyShader then
		return caches.judgementSkyShader
	end

	caches.judgementSkyShader = love.graphics.newShader([[
    extern number u_strength;      // judgement global strength (0..1)
    extern vec3 u_dark;            // dark red
    extern vec3 u_mid;             // mid red
    extern vec3 u_light;           // light red/pink
  extern number u_strengthMul;   // extra multiplier from config
  extern number u_mixKeep;       // fraction of original color to keep (post gradient)
  extern number u_blueCut;       // how strongly to suppress residual blue/cyan components
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      vec4 src = Texel(tex, tc) * color;
      if (src.a < 0.001) return vec4(0.0);
  float str = clamp(u_strength * u_strengthMul, 0.0, 1.0);
  if (str <= 0.0001) return src; // no change if inactive
      // Use luminance of original pixel to choose gradient position
      float lum = dot(src.rgb, vec3(0.299,0.587,0.114));
      // Three-point gradient: dark -> mid -> light (piecewise blend)
      vec3 target;
      if (lum < 0.5){
        float t = lum / 0.5; // 0..1
        target = mix(u_dark, u_mid, t);
      } else {
        float t = (lum - 0.5) / 0.5; // 0..1
        target = mix(u_mid, u_light, t);
      }
      // Preserve subtle details by partial mix with original based on strength
      // First blend strongly toward target (linear strength for smooth transition)
      vec3 outRGB = mix(src.rgb, target, clamp(str, 0.0, 1.0));
      // Suppress remaining blue/cyan so 하늘색 느낌 제거
      float cut = u_blueCut * str;
      outRGB.b = outRGB.b * (1.0 - 0.85 * cut);
      // Cyan suppression: if G is notably higher than R, pull it slightly toward R
      float cy = max(0.0, (outRGB.g - outRGB.r));
      outRGB.g -= cy * 0.55 * cut;
      // Slight additional red push for near-horizon bright pixels
      float horizonBoost = smoothstep(0.55, 0.95, lum) * (0.10 * str);
      outRGB.r = clamp(outRGB.r + horizonBoost, 0.0, 1.0);
      // Reintroduce tiny portion of original to avoid flat banding
      float keep = clamp(u_mixKeep, 0.0, 1.0);
      outRGB = mix(outRGB, src.rgb, keep * (1.0 - str));
      return vec4(outRGB, src.a);
    }
  ]])

	return caches.judgementSkyShader
end

local drawJudgement = function(p1, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11, p12, p13, p14)
	local v14, v15, v16, v17, v18, v19
	if not p1 or not p2 then
		return
	end

	p7 = p7 or 0
	p10 = p10 or 0
	p11 = p11 or 0
	p12 = p12 or 0
	p13 = p13 or 0

	if (p14 or 0) == 0 and p9 and (p9.timeStopT or 0) > 0 then
		p14 = 1
	end

	v14 = p9 and p9.judgement
	v15 = p9 and p9.judgeTransition
	v18 = v14 and not v14.active and (v14 and v14.strength or 0) > 0 or v15 and v15.active and (v15.progress or 0) > 0.3

	if p9 and p9.gameOver then
		v18 = false
	end

	if v18 then
		if v17 <= 0 and v16 then
			v17 = ((v15.progress or 0) - 0.3) / 0.7
		end

		if v17 == nil or v17 <= 0 then
			if v14 then
				v19 = math.max(0, math.min(1, (v14.t or 0) / math.max(0.0001, v14.durIn or v14.durOut or 1)))
				v17 = v19 * v19 * (3 - 2 * v19)
			else
				v17 = 0
			end
		end

		if v17 and v17 > 0.001 or p14 > 0.001 then
			v19 = getJudgementTintShader()

			love.graphics.setShader(v19)
			v19:send("u_strength", math.max(0.0001, v17))
			v19:send("u_weight", p8 or 0.55)
			v19:send("u_targetHue", 0.985)
			v19:send("u_hueBlend", 0.58)
			v19:send("u_satGain", 0.18)
			v19:send("u_highlightPreserve", 0.95)
			v19:send("u_greenGuard", 0.55)
			v19:send("u_redBias", 0.05)
			v19:send("u_fogColor", {
				0.6,
				0.09,
				0.09
			})
			v19:send("u_fogAmt", 0.36)
			v19:send("u_desat", 0.28)

			if v19:hasUniform("u_poisonStrength") then
				v19:send("u_poisonStrength", p12)
			end

			if v19:hasUniform("u_chillStrength") then
				v19:send("u_chillStrength", p13)
			end

			if v19:hasUniform("u_grayscale") then
				v19:send("u_grayscale", p14)
			end

			if _G.Render2 and _G.Render2.applyTimeStopWaveUniforms then
				_G.Render2.applyTimeStopWaveUniforms(v19, p9 and p9.area or nil, p9)
			end

			love.graphics.draw(p1, p2, p3, p4, p7, p5, p6, p10, p11)
			love.graphics.setShader()

			if _G.__slotDrawVoltSawCharge then
				_G.__slotDrawVoltSawCharge(ru, p1, p2, p3, p4, p5, p6, p10, p11)
			end

			return
		end
	end

	if p12 > 0.001 or p13 > 0.001 or p14 > 0.001 then
		v19 = getJudgementTintShader()

		love.graphics.setShader(v19)
		v19:send("u_strength", 0.01)
		v19:send("u_weight", 1)
		v19:send("u_targetHue", 0)
		v19:send("u_hueBlend", 0)
		v19:send("u_satGain", 0)
		v19:send("u_highlightPreserve", 1)
		v19:send("u_greenGuard", 0)
		v19:send("u_redBias", 0)
		v19:send("u_fogColor", {
			0,
			0,
			0
		})
		v19:send("u_fogAmt", 0)
		v19:send("u_desat", 0)

		if v19:hasUniform("u_poisonStrength") then
			v19:send("u_poisonStrength", p12)
		end

		if v19:hasUniform("u_chillStrength") then
			v19:send("u_chillStrength", p13)
		end

		if v19:hasUniform("u_grayscale") then
			v19:send("u_grayscale", p14)
		end

		if _G.Render2 and _G.Render2.applyTimeStopWaveUniforms then
			_G.Render2.applyTimeStopWaveUniforms(v19, p9 and p9.area or nil, p9)
		end

		love.graphics.draw(p1, p2, p3, p4, p7, p5, p6, p10, p11)
		love.graphics.setShader()

		if _G.__slotDrawVoltSawCharge then
			_G.__slotDrawVoltSawCharge(ru, p1, p2, p3, p4, p5, p6, p10, p11)
		end

		return
	end

	love.graphics.draw(p1, p2, p3, p4, p7, p5, p6, p10, p11)

	if _G.__slotDrawVoltSawCharge then
		_G.__slotDrawVoltSawCharge(ru, p1, p2, p3, p4, p5, p6, p10, p11)
	end
end

__slotDrawStage4MarshSpriteFilter = function(unit, p2, p3, p4, p5, p6, p7, p8, p9, p10)
	local v10, v11, v12
	if math.max(0, math.min(1, tonumber(unit and unit._stage4PuddleSinkVisual) or 0)) <= 0.001 or not p2 or not p3 then
		return
	end

	v11 = tostring(unit and unit.kind or "")
	v12 = tostring(unit and unit.skin or "")

	if unit and (v11 == "Lizard Guard" or v11 == "리자드 수호병" or v11 == "리자드 수호병 (Lizard Guard)" or v12 == "Lizard Guard" or v12 == "리자드 수호병 (Lizard Guard)") then
		return
	end

	require("src.ui.render2").drawSlowDebuffOverlay(p2, p3, p4, p5, p6, p7, p8, p9 or 0, p10 or 0, v10 * v10 * (3 - 2 * v10), "observer")
end

getLizardGuardMudShieldShader = function()
	if rawget(_G, "__slotLizardGuardMudShieldShader") then
		return _G.__slotLizardGuardMudShieldShader
	end

	_G.__slotLizardGuardMudShieldShader = love.graphics.newShader([[
    extern vec2 u_texel;
    extern vec2 u_uvMin;
    extern vec2 u_uvMax;
    extern number u_alpha;
    extern number u_time;
    extern number u_hit;
    extern number u_hitSide;

    float spriteAlpha(Image tex, vec2 uv) {
      if (uv.x < u_uvMin.x || uv.y < u_uvMin.y
          || uv.x >= u_uvMax.x || uv.y >= u_uvMax.y) return 0.0;
      return Texel(tex, uv).a;
    }

    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      float a0 = spriteAlpha(tex, tc);
      vec2 s = u_texel;
      float l = spriteAlpha(tex, tc + vec2(-s.x, 0.0));
      float r = spriteAlpha(tex, tc + vec2( s.x, 0.0));
      float u = spriteAlpha(tex, tc + vec2(0.0, -s.y));
      float d = spriteAlpha(tex, tc + vec2(0.0,  s.y));
      float n1 = max(max(l, r), max(u, d));
      n1 = max(n1, max(
        max(spriteAlpha(tex, tc + vec2(-s.x, -s.y)),
            spriteAlpha(tex, tc + vec2( s.x, -s.y))),
        max(spriteAlpha(tex, tc + vec2(-s.x,  s.y)),
            spriteAlpha(tex, tc + vec2( s.x,  s.y)))));
      float pulse = 0.5 + 0.5 * sin(u_time * 2.7);
      if (a0 <= 0.01) {
        if (n1 > 0.01)
          return vec4(mix(vec3(0.39, 0.82, 0.84), vec3(0.92, 0.98, 1.00), u_hit),
            n1 * u_alpha * (0.42 + pulse * 0.10 + u_hit * 0.34));
        return vec4(0.0);
      }

      vec2 frameSize = max(u_uvMax - u_uvMin, vec2(0.00001));
      vec2 localUv = (tc - u_uvMin) / frameSize;
      float edge = 1.0 - min(min(l, r), min(u, d));
      float sweepCenter = mod(u_time * 0.19, 1.55) - 0.25;
      float sweepDistance = abs(localUv.x + localUv.y * 0.32 - sweepCenter);
      float sweep = 1.0 - smoothstep(0.035, 0.105, sweepDistance);
      float impactX = mix(0.20, 0.80, step(0.0, u_hitSide));
      float impactZone = 1.0 - smoothstep(0.08, 0.48, abs(localUv.x - impactX));
      float impactLine = 1.0 - smoothstep(0.025, 0.085,
        abs((localUv.y - 0.46) + (localUv.x - impactX) * 0.55));
      float steelHit = u_hit * (0.42 + impactZone * 0.58);
      vec3 shieldColor = mix(vec3(0.10, 0.42, 0.47),
        vec3(0.76, 1.00, 1.00), clamp(edge * 0.62 + sweep, 0.0, 1.0));
      shieldColor = mix(shieldColor, vec3(0.93, 0.98, 1.00),
        clamp(steelHit + impactLine * u_hit * 0.42, 0.0, 1.0));
      float shieldAlpha = a0 * u_alpha
        * (0.075 + edge * 0.11 + sweep * 0.12 + pulse * 0.02
          + steelHit * 0.36 + impactLine * u_hit * 0.16);
      return vec4(shieldColor, shieldAlpha);
    }
  ]])

	return _G.__slotLizardGuardMudShieldShader
end

__slotDrawLizardGuardMudShield = function(unit, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11)
	local v11, v12, v14, v15, v16, v17, v18, v21
	local v22, v23, v24, v25, v26, v27, v28, v30
	local v31, v32, v33, v34, v35
	if not unit then
		return false
	end

	v11 = tostring(unit.kind or "")
	v12 = tostring(unit.skin or "")

	if not (v11 == "Lizard Guard" or v11 == "리자드 수호병" or v11 == "리자드 수호병 (Lizard Guard)" or v12 == "Lizard Guard" or v12 == "리자드 수호병 (Lizard Guard)") then
		return false
	end

	if not p2 or not p3 then
		return false
	end

	v14 = love.timer and love.timer.getTime and love.timer.getTime() or 0
	v15 = 0
	v17 = math.max(0.001, tonumber(unit._lizardGuardSteelHitDur) or 0.22)

	if tonumber(unit._lizardGuardSteelHitStart) and v16 <= v14 and v14 < v16 + v17 then
		v18 = math.max(0, math.min(1, (v14 - v16) / v17))
		v15 = (1 - v18) * (1 - v18)
	end

	v18 = math.max(0, math.min(1, tonumber(unit._stage4PuddleSinkVisual) or 0))

	if math.max(0, math.min(1, tonumber(p11) or 1)) * math.max(unit._stage4MarshActive == true and v18 * v18 * (3 - 2 * v18) or 0, v15) <= 0.001 then
		return false
	end

	v22, v23 = p2:getDimensions()
	v24, v25, v26, v27 = p3:getViewport()
	v28 = getLizardGuardMudShieldShader()
	v30, v31 = love.graphics.getBlendMode()
	v32, v33, v34, v35 = love.graphics.getColor()

	love.graphics.setShader(v28)
	love.graphics.setBlendMode("alpha", "alphamultiply")
	love.graphics.setColor(1, 1, 1, 1)
	v28:send("u_texel", {
		1 / v22,
		1 / v23
	})
	v28:send("u_uvMin", {
		v24 / v22,
		v25 / v23
	})
	v28:send("u_uvMax", {
		(v24 + v26) / v22,
		(v25 + v27) / v23
	})
	v28:send("u_alpha", v21)
	v28:send("u_time", v14)
	v28:send("u_hit", v15)
	v28:send("u_hitSide", (tonumber(unit._lizardGuardSteelHitSide) or 1) < 0 and -1 or 1)
	love.graphics.draw(p2, p3, p4, p5, p6 or 0, p7 or 1, p8 or 1, p9 or 0, p10 or 0)
	love.graphics.setShader(love.graphics.getShader())
	love.graphics.setBlendMode(v30, v31)
	love.graphics.setColor(v32, v33, v34, v35)

	return true
end

local drawCustomImage = function(ui, unit, p3, p4, p5, p6, p7, p8, p9, p10, p11, p12, p13)
	local v13, v14, v15, v16, v17, v19, v20, v21
	local v22, v23, v24, v25, v26, v27, v28, v29
	local v30, v31, v32, v34, v35
	if unit and unit.customImage then
		p3 = unit.customImage
	end

	if not p3 or not p4 then
		return
	end

	v13, v14, v15, v16 = love.graphics.getColor()
	v17 = false

	if unit and unit.color then
		love.graphics.setColor(unit.color[1] * v13, unit.color[2] * v14, unit.color[3] * v15, (unit.color[4] or 1) * v16)

		v17 = true
	end

	if unit and unit.isShadowMinion then
		-- Nothing
	end

	p5, p6, p7, p8, p12, p13 = drawAwakeningBasicVisual(unit, p4, p5, p6, p7, p8, p12, p13)

	if unit and (unit._nightmareFlurryFx or unit._callOfTheDeadFx) then
		require("src.ui.effects").nightmare_flurry.drawBody(unit, false, p4, p5, p6, p7, p8, p12, p13)
	end

	if unit and (unit._lifestealGlow or unit._lifestealIntake) then
		require("src.ui.effects").lifesteal.drawBody(unit, p3, p4, p5, p6, p7, p8, p12, p13)
	end

	if unit and unit._salvationFx then
		require("src.ui.effects").salvation_arrow.drawBody(unit, p3, p4, p5, p6, p7, p8, p12, p13)
	end

	if _G.Render2 and _G.Render2.drawUnitOverdrivePre then
		_G.Render2.drawUnitOverdrivePre(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13)
	end

	v19 = gradePalettes[unit and unit.grade or "normal"]
	v20 = unit and (unit.sym or unit.symbol)
	v21 = false
	v22 = p11 or ui and ui.battlefield
	v23 = v22 and v22.classSelect or ui and ui._promotionSelect and ui._promotionSelect.active
	v24 = v22 and v22.judgement
	v25 = v22 and v22.judgeTransition
	v28 = v24 and not v24.active and (v24 and v24.strength or 0) > 0 or v25 and v25.active and (v25.progress or 0) > 0.3

	if v22 and v22.gameOver then
		v28 = false
	end

	v29 = false

	if unit and (unit._oathHelmStone or unit._caveBasiliskPetrified) and _G.Render2 and _G.Render2.drawCaveBasiliskPetrifiedUnit then
		v29 = _G.Render2.drawCaveBasiliskPetrifiedUnit(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13, v22) == true
	elseif unit and unit._succubusCharm and _G.Render2 and _G.Render2.drawSuccubusTemptedUnit then
		v29 = _G.Render2.drawSuccubusTemptedUnit(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13) == true
	elseif unit and (unit._wastelandPiperCharm or unit._tricksterCharm) and _G.Render2 and _G.Render2.drawWastelandPiperCharmedUnit then
		v29 = _G.Render2.drawWastelandPiperCharmedUnit(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13) == true
	end

	if v29 then
		__slotDrawStage4MarshSpriteFilter(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13)

		if _G.__slotDrawFirebreatherBurnSprite then
			_G.__slotDrawFirebreatherBurnSprite(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13)
		end

		if unit._skeletonDragonSoulBackflow then
			require("src.ui.effects").soul_backflow_flame.draw(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13, v22)
		end

		if unit.doomDragonBurn then
			require("src.ui.effects").doom_dragon_fx.drawBurn(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13, v22)
		end

		if _G.Render2.drawUnitOverdrivePost then
			_G.Render2.drawUnitOverdrivePost(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13)
		end

		if unit._lifestealIntake then
			require("src.ui.effects").lifesteal.drawOver(unit, p3, p4, p5, p6, p7, p8, p12, p13)
		end

		if _G.__slotDrawBiteMarkOverlay then
			_G.__slotDrawBiteMarkOverlay(unit, p3, p4, p5, p6, p9 or 0, p7, p8, p12 or 0, p13 or 0, v22)
		end

		if unit.side == "enemy" and _G.__slotDrawHealSpriteTint then
			_G.__slotDrawHealSpriteTint(unit, p3, p4, p5, p6, p7, p8, p12, p13)
		end

		if v17 then
			love.graphics.setColor(v13, v14, v15, v16)
		end

		return
	end

	v30 = not v23 and unit and countImprints(unit, "colossus_descent")
	v31 = 0

	if unit and (unit.poison and (unit.poison.dur or 0) > 0 or (unit._poisonVisualT or 0) > 0) then
		v31 = math.min(1, 0.35 + ((unit.poison and unit.poison.stacks or 1) - 1) * 0.15) * (0.85 + 0.15 * math.sin(love.timer.getTime() * 4.5))
	end

	v32 = 0

	if unit and unit.chill and (unit.chill.dur or 0) > 0 then
		v32 = 1
	end

	if unit and unit._gazerGazeCasting == true and (unit.skin == "Gazer" or unit.kind == "Gazer" or unit.kind == "응시자" or unit.kind == "응시자 (Gazer)") and unit.anim and unit.anim.name == "attack" then
		love.graphics.setShader(getGazerGazePaletteShader())
		love.graphics.draw(p3, p4, p5, p6, p9 or 0, p7, p8, p12 or 0, p13 or 0)
		love.graphics.setShader()
	elseif v21 and v19 then
		v34 = unitColorSwapShader()

		love.graphics.setShader(v34)
		v34:send("u_swapClothesH", true)
		v34:send("u_srcClothesH", {
			0.596,
			0.847,
			0.973
		})
		v34:send("u_dstClothesH", v19.clothesH or v19.clothes)

		if v20 ~= "D" then
			v34:send("u_swapCloak", false)

			v35 = {
				0,
				0,
				0
			}

			v34:send("u_srcCloakH", v35)
			v34:send("u_srcCloakC", v35)
			v34:send("u_dstCloakH", v35)
			v34:send("u_dstCloakC", v35)
		elseif not v19.cloakH then
			v34:send("u_swapCloak", false)

			v35 = {
				0,
				0,
				0
			}

			v34:send("u_srcCloakH", v35)
			v34:send("u_srcCloakC", v35)
			v34:send("u_dstCloakH", v35)
			v34:send("u_dstCloakC", v35)
		else
			v34:send("u_swapCloak", true)
			v34:send("u_srcCloakH", {
				0.816,
				0.063,
				0
			})
			v34:send("u_srcCloakC", {
				0.565,
				0.063,
				0
			})
			v34:send("u_dstCloakH", v19.cloakH)
			v34:send("u_dstCloakC", v19.cloak)
		end

		v34:send("u_srcClothes", {
			0.376,
			0.596,
			0.91
		})
		v34:send("u_srcShadow", {
			0.251,
			0.345,
			0.753
		})
		v34:send("u_dstClothes", v19.clothes)
		v34:send("u_dstShadow", v19.shadow)

		if v30 then
			v34:send("u_swapSkin", true)
			v34:send("u_srcSkinH", {
				0.9725,
				0.7529,
				0.5647
			})
			v34:send("u_srcSkinC", {
				0.7843,
				0.5333,
				0.3137
			})
			v34:send("u_dstSkinH", {
				0.5333,
				0.5333,
				0.5686
			})
			v34:send("u_dstSkinC", {
				0.4,
				0.4,
				0.4314
			})
		else
			v34:send("u_swapSkin", false)

			v35 = {
				0,
				0,
				0
			}

			v34:send("u_srcSkinH", v35)
			v34:send("u_srcSkinC", v35)
			v34:send("u_dstSkinH", v35)
			v34:send("u_dstSkinC", v35)
		end

		if not v19.ironHighlight then
			v34:send("u_swapIron", false)

			v35 = {
				0,
				0,
				0
			}

			v34:send("u_srcIronH", v35)
			v34:send("u_srcIronC", v35)
			v34:send("u_srcIronS", v35)
			v34:send("u_dstIronH", v35)
			v34:send("u_dstIronC", v35)
			v34:send("u_dstIronS", v35)
		else
			v34:send("u_swapIron", true)
			v34:send("u_srcIronH", {
				0.71,
				0.839,
				0.871
			})
			v34:send("u_srcIronC", {
				0.549,
				0.678,
				0.776
			})
			v34:send("u_srcIronS", {
				0.353,
				0.482,
				0.58
			})
			v34:send("u_dstIronH", v19.ironHighlight)
			v34:send("u_dstIronC", v19.ironColor)
			v34:send("u_dstIronS", v19.ironShadow)
		end

		v34:send("u_tolerance", 0.01)

		if v34:hasUniform("u_poisonStrength") then
			v34:send("u_poisonStrength", v31)
		end

		if v34:hasUniform("u_chillStrength") then
			v34:send("u_chillStrength", v32)
		end

		if v34:hasUniform("u_grayscale") then
			v35 = 0

			if v22 and (v22.timeStopT or 0) > 0 and (not unit or not countImprints(unit, "timeless")) then
				v35 = 1
			end

			v34:send("u_grayscale", v35)
		end

		if _G.Render2 and _G.Render2.applyTimeStopWaveUniforms then
			_G.Render2.applyTimeStopWaveUniforms(v34, v22 and v22.area or nil, v22)
		end

		if not v28 then
			v34:send("u_judgementActive", false)
		else
			if v27 <= 0 and v26 then
				v27 = ((v25.progress or 0) - 0.3) / 0.7
			end

			if v27 == nil or v27 <= 0 then
				if not v24 then
					v27 = 0
				else
					v35 = math.max(0, math.min(1, (v24.t or 0) / math.max(0.0001, v24.durIn or v24.durOut or 1)))
					v27 = v35 * v35 * (3 - 2 * v35)
				end
			end

			if not v27 or v27 <= 0.001 then
				v34:send("u_judgementActive", false)
			else
				v34:send("u_judgementActive", true)
				v34:send("u_strength", v27)
				v34:send("u_weight", p10 or 0.55)
				v34:send("u_targetHue", 0.985)
				v34:send("u_hueBlend", 0.58)
				v34:send("u_satGain", 0.18)
				v34:send("u_highlightPreserve", 0.95)
				v34:send("u_greenGuard", 0.55)
				v34:send("u_redBias", 0.05)
				v34:send("u_fogColor", {
					0.6,
					0.09,
					0.09
				})
				v34:send("u_fogAmt", 0.36)
				v34:send("u_desat", 0.28)
			end
		end

		love.graphics.draw(p3, p4, p5, p6, p9 or 0, p7, p8, p12 or 0, p13 or 0)
		love.graphics.setShader()

		if _G.__slotDrawVoltSawCharge then
			_G.__slotDrawVoltSawCharge(unit, p3, p4, p5, p6, p7, p8, p12, p13)
		end
	else
		v34 = 0

		if v22 and (v22.timeStopT or 0) > 0 and (not unit or not countImprints(unit, "timeless")) then
			v34 = 1
		end

		drawJudgement(p3, p4, p5, p6, p7, p8, p9, p10, v22, p12, p13, v31, v32, v34)
	end

	__slotDrawStage4MarshSpriteFilter(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13)

	if _G.__slotDrawFirebreatherBurnSprite then
		_G.__slotDrawFirebreatherBurnSprite(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13)
	end

	if unit and unit._skeletonDragonSoulBackflow then
		require("src.ui.effects").soul_backflow_flame.draw(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13, v22)
	end

	if unit and unit.doomDragonBurn then
		require("src.ui.effects").doom_dragon_fx.drawBurn(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13, v22)
	end

	if _G.Render2 and _G.Render2.drawUnitOverdrivePost then
		_G.Render2.drawUnitOverdrivePost(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13)
	end

	if unit and unit._lifestealIntake then
		require("src.ui.effects").lifesteal.drawOver(unit, p3, p4, p5, p6, p7, p8, p12, p13)
	end

	if _G.__slotDrawBiteMarkOverlay then
		_G.__slotDrawBiteMarkOverlay(unit, p3, p4, p5, p6, p9 or 0, p7, p8, p12 or 0, p13 or 0, v22)
	end

	if unit and unit.side == "enemy" and _G.__slotDrawHealSpriteTint then
		_G.__slotDrawHealSpriteTint(unit, p3, p4, p5, p6, p7, p8, p12, p13)
	end

	require("src.ui.effects").awakening_combat.drawPreparedWeapon(unit, p3, p4, p5, p6, p9, p7, p8, p12, p13, v22)

	if v17 then
		love.graphics.setColor(v13, v14, v15, v16)
	end
end

local rankTrophyIcons = {
	nil,
	"src/sprites/icons/menu/trophy_silver.png",
	"src/sprites/icons/menu/trophy_bronze.png",
	"src/sprites/icons/menu/trophy_plain.png"
}

local drawFireman = function(ui, p2, p3, p4, p5)
	local v5, v6, v7, v8, v12, v13, v14, v15
	local v16, v19, v20, v26, v27, v28
	if not p4 and not p5 and _G.fireman and fireman.image then
		v5 = fireman.frameW or 20
		v7 = ui and ui.fireman or {}
		v12 = math.floor(p2.x + (v7.offsetX or 16) + (ui and ui.firemanShake and ui.firemanShake.jx or 0) + 0.5)
		v13 = math.floor(p2.y + p2.h + (v7.offsetY or -16) - (fireman.frameH or 20) * math.max(1, math.floor(v7.scaleStep or 2)) + 0.5)
		v14 = fireman.animations and (fireman.animations[fireman.anim and fireman.anim.name] or fireman.animations.onidle) or nil
		v15 = v14 and v14.row or 3
		v16 = fireman.rows and fireman.rows[v15] and #fireman.rows[v15] or 1

		if fireman.rows and fireman.rows[v15] and fireman.rows[v15][math.max(1, math.min(fireman.anim and fireman.anim.frame or 1, math.max(1, math.min(v14 and v14.frames or v16, v16))))] then
			love.graphics.setColor(1, 1, 1, 1)

			v20 = false

			if p3 and ui and ui.maxUnit and (p3.getOwnedUnitCount and p3:getOwnedUnitCount() or 0) > 5 + (upgrade.getMaxUnitBonus and upgrade.getMaxUnitBonus() or 0) then
				v20 = true
			end

			if ui and ui._coreSelect and ui._coreSelect.active then
				v20 = false
			end

			if v20 then
				v26 = v8 * (1 + math.sin(love.timer.getTime() * 10) * 0.06)
				v27 = math.floor(v5 * 0.5)
				v28 = math.floor(v6 * 0.5)

				love.graphics.draw(fireman.image, v19, math.floor(v12 + v27 * v8), math.floor(v13 + v28 * v8), 0, v26, v26, v27, v28)
			else
				love.graphics.draw(fireman.image, v19, v12, v13, 0, v8, v8)
			end

			if Controller and Controller.badge and (not p3 or p3.mode ~= "battle") then
				Controller.badge("absorb", fireman.image, v12, v13, v8, v8, {
					corner = "br",
					quad = v19
				})
			end
		end
	end
end

local drawStoneUnit = function(ui, p2, ui2, p4, p5)
	local v5, v6, v7, v10, v11, v12, v13, v14
	local v17, v18, v20, v21, v22, v23, v25, v26
	local v27, v28, v29, v30, v31, v32, v33, v34
	local v36, v37, v38, v49, v50, v51, v52, v53
	local v54, v55, v56, v57, v58, v59, v60, v61
	local v62, v63, v64, v65, v67
	v5 = ui and ui._stoneMode or false

	if not ui2 or not ui or not p2 then
		return
	end

	if ui2.mode == "battle" then
		return
	end

	if p5 or v5 then
		return
	end

	if ui2.awakeningModal and ui2.awakeningModal.doors then
		return
	end

	v6 = ui2 and ui2.waveTimer
	v10 = nil

	if not ((not (v6 and v6.disabled == true) and v6 and v6.dur and v6.dur > 0 and v6.dur <= (v6.t or 0) or (v6 and v6.state == "fading" or false)) and p4 and p4.ui and (p4.ui.battleReadyOpen or p4.ui.battleReadyClosed) or p4 and p4.ui and (p4.ui.battleReadyClosed or p4.ui.battleReadyOpen)) then
		return
	end

	v13 = 32
	v14 = math.floor(10 * ui.scale)
	v17 = nil
	v18 = p4 and p4.units and (p4.units.MiniSwordMan or p4.units.MiniArcherMan or p4.units.MiniSpearMan)
	v20 = ((not ui.battle or not ui.battle.allySize32 or ui.battle.allySize32 <= 0 or math.max(v13, math.floor(ui.battle.allySize32 / v13) * v13)) and v13 * math.max(1, math.ceil(math.floor(math.min(p2.w - v14 * 2, p2.h - v14 * 2 - math.floor(22 * ui.scale)) * 0.12 * (ui.battle and ui.battle.unitScale or 1)) / v13))) / math.max(1, v18 and v18.frameW or v13)
	v21 = ui.battle and ui.battle.readyIcon or {}
	v22 = math.floor((v21.padX ~= nil and v21.padX or 8) * ui.scale)
	v23 = math.floor((v21.padY ~= nil and v21.padY or 12) * ui.scale)
	v25 = math.floor(v10:getWidth() * v20 + 0.5)
	v26 = math.floor(v10:getHeight() * v20 + 0.5)
	v27, v28 = nil

	if (v21.anchor or "bottom-right") ~= "bottom-right" then
		v27 = math.floor(p2.x + p2.w - v25 - v22 + 0.5)
		v28 = math.floor(p2.y + math.max(0, math.floor(p2.h * 0.12)) + 0.5)
	else
		v27 = math.floor(p2.x + p2.w - v25 - v22 + 0.5)
		v28 = math.floor(p2.y + p2.h - v26 - v23 + 0.5)
	end

	if _G.Render2 and _G.Render2.battleReadyShiftX then
		v27 = v27 + _G.Render2.battleReadyShiftX(ui, p4, v27 + v25)
	end

	v27 = v27 + require("src.ui.effects").core_selection.shakeX(ui, love.timer.getTime())

	if Controller and Controller.mark and (not _G.Render2 or not _G.Render2.hitTestDpsTab or not _G.Render2.hitTestDpsTab(ui, p2, p4, ui2, v27 + v25 * 0.5, v28 + v26 * 0.5)) then
		Controller.mark("hud", "ready", v27, v28, v25, v26, {
			action = "battle"
		})
	end

	if not v6 or not v6.dur or v6.dur <= 0 then
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(v10, math.floor(v27 + v25 / 2 + 0.5), math.floor(v28 + v26 / 2 + 0.5), 0, v20, v20, v11 / 2, v12 / 2)
	else
		v29 = (v6.hidden or v7) and 1 or clamp((v6.t or 0) / v6.dur, 0, 1)
		v31 = 1

		if v6.state == "fading" then
			v32 = v6.fadeDur or 0.6
			v31 = clamp(1 - clamp(v6.fadeT or 0, 0, v32) / v32, 0, 1)
		end

		v32 = 1

		if not v30 then
			v33 = v6.appearDur or 0.35
			v32 = clamp(clamp(v6.appearT or 0, 0, v33) / v33, 0, 1)
		end

		v33 = v30 and v31 or v32
		v34 = love.timer.getTime()
		v38 = (function (p1, p2, p3)
			local v3
			v3 = clamp((p3 - p1) / (p2 - p1), 0, 1)

			return v3 * v3 * (3 - 2 * v3)
		end)(0.7, 1, v29) > 0.02 and not v30 and not v7 and not coreSelect.hasPending(ui) and 1 or 0
		v49 = math.floor(v38 * 0.42 * (math.sin(2 * math.pi * (0.9 + 1.1 * v36) * v34) + 0.5 * math.sin(2 * math.pi * (1.2 + 0.8 * v36) * v34)) + 0.5)
		v50 = math.floor(v38 * 0.42 * (math.cos(2 * math.pi * (1 + 1 * v36) * v34) + 0.5 * math.sin(2 * math.pi * (1.4 + 0.6 * v36) * v34)) + 0.5)
		v51 = v27 + math.floor(v25 / 2 + 0.5)
		v52 = v28 + math.floor(v26 / 2 + 0.5)
		v53 = v51 - math.floor(2.5 * v20 + 0.5) + v49
		v54 = v52 + v50
		v55 = math.floor(math.max(v25, v26) * 0.24 + 1 + 0.5)
		v56 = math.max(2, math.floor(2 * v20 + 0.2))
		v57 = v51 + v49
		v58 = v52 + v50
		v59 = false

		if (not ui2 or not ui2.classSelect) and (not ui or not ui._coreSelect or not ui._coreSelect.active) and (not ui2 or not ui2.gameOver) and (not ui or not ui.pauseOverlayState or not ui.pauseOverlayState.active and not ui.pauseOverlayState.settingsMode) and (not ui2 or not ui2.imprintModal or not ui2.imprintModal.active) and (not ui or not ui._stoneActivated or not ui._stoneActivated.active) and (not ui or not ui.tooltip or not _G.Render2 or not _G.Render2.overSideWindow or not _G.Render2.overSideWindow(ui, p4, ui.tooltip.mouseX, ui.tooltip.mouseY)) and ui and ui.tooltip and ui.tooltip.mouseX and ui.tooltip.mouseY and v33 > 0.05 then
			v61 = ui.tooltip.mouseX
			v62 = ui.tooltip.mouseY
			v63 = nil

			if p4 and p4.ui then
				v63 = v10 == (p4.ui.battleReadyOpen or false) and (p4.ui.battleReadyOpenData or p4.ui.battleReadyClosedData) or v10 == (p4.ui.battleReadyClosed or false) and (p4.ui.battleReadyClosedData or p4.ui.battleReadyOpenData) or p4.ui.battleReadyOpenData or p4.ui.battleReadyClosedData
			end

			if not v63 or not ui.tooltip.hitTestImageAlpha then
				v65 = math.floor(v58 - v26 / 2 + 0.5)

				if math.floor(v57 - v25 / 2 + 0.5) <= v61 and v61 < v64 + v25 and v65 <= v62 and v62 < v65 + v26 then
					v59 = true
				end
			else
				v59 = ui.tooltip:hitTestImageAlpha(v63, v57, v58, v20, v20, v11 / 2, v12 / 2, v61, v62, 0.05)
			end
		end

		if v60 and ui and ui.tooltip and ui.tooltip.mouseX and ui.tooltip.mouseY and v33 > 0.05 then
			v61 = ui.tooltip.mouseX
			v62 = ui.tooltip.mouseY

			if not v59 then
				v63 = v61 - v53
				v64 = v62 - v54
				v67 = v55 + v56 * 0.5

				if math.max(0, v55 - v56 * 0.5) <= math.sqrt(v63 * v63 + v64 * v64) and v65 <= v67 then
					v59 = true
				end
			end
		end

		if v59 and ui and ui.tooltip and ui.tooltip.drawOutlineImage then
			v61 = {
				1,
				1,
				1,
				v33
			}

			if not v6.hidden then
				ui.tooltip:drawOutlineImage(v10, v57, v58, v20, v20, v11 / 2, v12 / 2, v61, true, v53, v54, math.max(0, v55 - v56 * 0.5), v55 + v56 * 0.5)
			else
				ui.tooltip:drawOutlineImage(v10, v57, v58, v20, v20, v11 / 2, v12 / 2, v61, true)
			end
		end

		if not v6.hidden then
			love.graphics.setLineStyle("rough")
			love.graphics.setLineWidth(v56)
			love.graphics.setColor(0.78, 0.282, 0.282, 0.95 * v33)

			v61 = -math.pi / 2

			love.graphics.arc("line", "open", v53, v54, v55, v61, v61 + 2 * math.pi * (v30 and (v6 and v6.manualStart and v29 or 1) or v29))
			love.graphics.setColor(1, 1, 1, 1)
		end

		love.graphics.setColor(1, 1, 1, v33)
		love.graphics.draw(v10, math.floor(v57 + 0.5), math.floor(v58 + 0.5), 0, v20, v20, v11 / 2, v12 / 2)
		love.graphics.setColor(1, 1, 1, 1)

		if Controller and Controller.badge then
			Controller.badge("battle", v10, math.floor(v57 + 0.5), math.floor(v58 + 0.5), v20, v20, {
				corner = "tl",
				keyCenter = true,
				ox = v11 / 2,
				oy = v12 / 2,
				alpha = v33
			})
		end
	end

	if ui2.sandboxMode == true and v6 and v6.dur and v6.dur > 0 then
		v30 = tostring(math.ceil(math.max(0, (v6.dur or 0) - (v6.t or 0)))) .. "초"

		if require("src.data.font_resolver").developerFont(ui and (ui.fontTitle or ui.font) or love.graphics.getFont()) then
			love.graphics.setFont(v32)
		end

		v33 = math.max(1, math.floor((ui and ui.scale or 1) + 0.5))
		v36 = math.floor(v27 + v25 * 0.5 - v32:getWidth(v30) * v33 * 0.5 + 0.5)
		v37 = math.floor(v28 - v32:getHeight() * v33 - math.max(4, math.floor(4 * (ui and ui.scale or 1))) + 0.5)

		love.graphics.setColor(0, 0, 0, 0.85)
		love.graphics.print(v30, v36 + 1, v37 + 1, 0, v33, v33)
		love.graphics.setColor(1, 0.92, 0.35, 1)
		love.graphics.print(v30, v36, v37, 0, v33, v33)
		love.graphics.setColor(1, 1, 1, 1)

		if v31 then
			love.graphics.setFont(v31)
		end
	end
end

local tumbleweedRadius = 20
local puddleShapePowers = {
	1.6,
	2,
	2.6
}
local puddleTargetRatios = {
	1.7,
	1.9,
	2.1,
	2.3,
	2.4
}
local puddleMinX = 42
local puddleMaxX = 148

local powCurve = function(p1, p2, p3, p4)
	local v5
	v5 = tonumber(p4) or 2

	return math.max(1, math.floor(p1 * math.pow(math.max(0, 1 - math.pow(math.abs(p3) / math.max(1, p2 + 0.75), v5)), 1 / v5) + 0.5))
end

local splitWidths = function(p1, p2, p3, p4, p5)
	local v5, v6, v9, v10, v11, v12, v14
	v5 = {}

	for v9 = -p4, p4 do
		v5[#v5 + 1] = {
			shift = 0,
			y = p2 + v9,
			half = powCurve(p3, p4, v9, p5)
		}
	end

	v6 = {}

	for v10, v11 in ipairs(v5) do
		v12 = {}

		if v10 ~= 1 and v10 ~= #v5 then
			v14 = math.max(1, v11.half - math.min(v5[v10 - 1].half, v5[v10 + 1].half))
			v12[1] = {
				x = p1 - v11.half,
				width = v14
			}
			v12[2] = {
				x = p1 + v11.half - v14 + 1,
				width = v14
			}
		else
			v12[1] = {
				x = p1 - v11.half,
				width = v11.half * 2 + 1
			}
		end

		v6[v10] = {
			y = v11.y,
			spans = v12
		}
	end

	return {
		cx = p1,
		cy = p2,
		radiusX = p3,
		radiusY = p4,
		shapePower = p5,
		rows = v5,
		borderSpans = v6
	}
end

local nearestOf = function(p1, p2, p3)
	local v3, v4, v8, v9, v10, v13
	v3 = 6
	v4 = math.huge

	for v8 = 6, 55 do
		v9 = 0

		for v13 = -p2, p2 do
			v9 = v9 + powCurve(v8, p2, v13, p3) * 2 + 1
		end

		if math.abs(v9 - p1) < v4 then
			v4 = v10
			v3 = v8
		end
	end

	return v3
end

local puddleRowWidth = function(p1, p2, p3)
	local v3, v7
	v3 = 0

	for v7 = -p2, p2 do
		v3 = v3 + powCurve(p1, p2, v7, p3) * 2 + 1
	end

	return v3
end

local fitEllipseShape = function(p1, p2, p3, p4)
	local v4, v5, v6, v10, v11, v12, v13, v14
	local v16
	v4 = puddleShapePowers[p1:random(1, #puddleShapePowers)]
	v10 = #puddleTargetRatios
	v5 = puddleTargetRatios[p1:random(1, v10)]
	v6 = nil

	for v10 = p3, p4 do
		v11 = nearestOf(p2, v10, v4)
		v12 = puddleRowWidth(v11, v10, v4)
		v13 = v11 / math.max(1, v10)
		v14 = math.abs(v13 - v5) * 100

		if v13 < 1.55 or v13 > 2.65 then
			v14 = v14 + 1000
		end

		v16 = v14 + math.abs(v12 - p2) * 0.1

		if not v6 or v16 < v6.score then
			v6 = {
				radiusX = v11,
				radiusY = v10,
				shapePower = v4,
				score = v16
			}
		end
	end

	v6.score = nil

	return v6
end

local randomPuddleRoll = function(p1, p2)
	return p1:random(91 + p2, 117 - p2)
end

local getStage4PuddleLayout = function(p1)
	local v3, v4, v5, v6, v7, v8, v9, v10
	local v11, v12, v16
	if p1._stage4PuddleLayout then
		return p1._stage4PuddleLayout
	end

	v3 = love.math.newRandomGenerator(math.max(1, math.floor((love.timer and love.timer.getTime and love.timer.getTime() or os.clock()) * 1000000 % 2147483646)))
	v4 = v3:random(520, 575)
	v5 = {}

	if v3:random() >= 0.5 then
		v6 = v3:random(40, 60) / 100
		v7 = fitEllipseShape(v3, math.floor(v4 * v6 + 0.5), 4, 8)
		v8 = fitEllipseShape(v3, math.floor(v4 * (1 - v6) + 0.5), 4, 8)
		v9, v10, v11, v12 = nil

		for v16 = 1, 24 do
			v11 = randomPuddleRoll(v3, v7.radiusY)
			v12 = randomPuddleRoll(v3, v8.radiusY)

			if math.abs(v3:random(math.max(puddleMinX, v7.radiusX + 8), math.min(puddleMaxX, 182 - v7.radiusX)) - v3:random(math.max(puddleMinX, v8.radiusX + 8), math.min(puddleMaxX, 182 - v8.radiusX))) >= v7.radiusX + v8.radiusX + 8 then
				break
			end

			v10 = nil
			v9 = nil
		end

		if not v9 then
			v9 = puddleMinX
			v10 = puddleMaxX
			v11 = randomPuddleRoll(v3, v7.radiusY)
			v12 = randomPuddleRoll(v3, v8.radiusY)
		end

		v5[1] = splitWidths(v9, v11, v7.radiusX, v7.radiusY, v7.shapePower)
		v5[2] = splitWidths(v10, v12, v8.radiusX, v8.radiusY, v8.shapePower)
	else
		v6 = fitEllipseShape(v3, v4, 7, 10)
		v5[1] = splitWidths(v3:random(math.max(puddleMinX + 8, v6.radiusX + 10), math.min(puddleMaxX - 8, 180 - v6.radiusX)), randomPuddleRoll(v3, v6.radiusY), v6.radiusX, v6.radiusY, v6.shapePower)
	end

	p1._stage4PuddleLayout = v5

	return v5
end

local getStage4ActivePuddles = function(p1)
	local v1, v2, v3, v4, v5, v9, v10
	v1 = getStage4PuddleLayout(p1)
	v2 = p1 and p1._stage4TemporaryPuddles

	if not p1 or not p1._stage4TemporaryPuddles or #v2 <= 0 then
		if p1 then
			p1._stage4ActivePuddleLayoutCache = nil
			p1._stage4ActivePuddleLayoutBase = nil
			p1._stage4ActivePuddleLayoutTemp = nil
			p1._stage4ActivePuddleLayoutRevision = nil
		end

		return v1
	end

	v3 = tonumber(p1._stage4TemporaryPuddleRevision) or 0

	v4 = p1._stage4ActivePuddleLayoutCache

	if p1._stage4ActivePuddleLayoutCache and p1._stage4ActivePuddleLayoutBase == v1 and p1._stage4ActivePuddleLayoutTemp == v2 and p1._stage4ActivePuddleLayoutRevision == v3 then
		return v4
	end

	v5 = {}

	for v9, v10 in ipairs(v1) do
		v5[#v5 + 1] = v10
	end

	for v9, v10 in ipairs(v2) do
		if v10 and (v10.life == nil or (v10.life or 0) > 0) then
			v5[#v5 + 1] = v10
		end
	end

	p1._stage4ActivePuddleLayoutCache = v5
	p1._stage4ActivePuddleLayoutBase = v1
	p1._stage4ActivePuddleLayoutTemp = v2
	p1._stage4ActivePuddleLayoutRevision = v3

	return v5
end

__slotStage4PuddleActiveLayout = function(p1)
	return getStage4ActivePuddles(p1)
end

__slotStage4PuddleInteriorAt = function(ui, p2, p3, p4)
	local v5, v6, v10, v11, v12, v13, v14, v15
	local v16, v18, v19, v20
	if not ui or not p2 or not p2.w or not p2.h or p2.w <= 0 or p2.h <= 0 then
		return false
	end

	if (tonumber(ui.stage or ui.currentStage or ui.selectedStage or 1) or 1) ~= 4 then
		return false
	end

	v5 = math.floor((p3 - p2.x) / p2.w * 190)
	v6 = math.floor((p4 - p2.y) / p2.h * 130)
	v11 = ui

	for v10, v11 in ipairs(getStage4ActivePuddles(v11)) do
		if v11.rows[v6 - (v11.cy - v11.radiusY) + 1] and v5 >= v11.cx - v13.half and v5 <= v11.cx + v13.half then
			v14 = false
			v16 = ipairs
			v18 = v11.borderSpans[v12] and v15.spans or {}

			for v19, v20 in v16(v18) do
				if v20.x <= v5 and v5 < v20.x + v20.width then
					v14 = true

					break
				end
			end

			if not v14 then
				return true
			end
		end
	end

	return false
end

__slotStage4PuddleContactAt = function(ui, p2, p3, p4)
	local v5, v6, v10, v11, v13
	if not ui or not p2 or not p2.w or not p2.h or p2.w <= 0 or p2.h <= 0 then
		return false
	end

	if (tonumber(ui.stage or ui.currentStage or ui.selectedStage or 1) or 1) ~= 4 then
		return false
	end

	v5 = math.floor((p3 - p2.x) / p2.w * 190)
	v6 = math.floor((p4 - p2.y) / p2.h * 130)
	v11 = ui

	for v10, v11 in ipairs(getStage4ActivePuddles(v11)) do
		if v11.rows[v6 - (v11.cy - v11.radiusY) + 1] and v5 >= v11.cx - v13.half and v5 <= v11.cx + v13.half then
			return true
		end
	end

	return false
end

__slotStage4PuddleFootprintInside = function(p1, p2, p3, p4, p5, p6)
	local v6, v9, v13, v14, v15, v16, v20, v21
	if not p2 or not p2.w or not p2.h or p2.w <= 0 or p2.h <= 0 then
		return false
	end

	if p6 then
		if type(rawget(_G, "__slotStage4PuddleContactAt")) ~= "function" then
			v6 = __slotStage4PuddleInteriorAt
		end

		return __slotStage4PuddleInteriorAt(p1, p2, p3, p4) or v6(p1, p2, p3, p4) == true
	end

	v6 = p2.w / 190
	v9 = math.max(v6 * 1.1, math.min(v6 * 3, math.max(1, tonumber(p5) or 32) * 0.2))
	v13 = -(p2.h / 130) * 0.5

	for v13, v14 in ipairs({
		0,
		v13
	}) do
		v15 = p4 + v14
		v16 = true
		v20 = v9 * 0.5

		for v20, v21 in ipairs({
			-v9,
			-v9 * 0.5,
			0,
			v20,
			v9
		}) do
			if not __slotStage4PuddleInteriorAt(p1, p2, p3 + v21, v15) then
				v16 = false

				break
			end
		end

		if v16 then
			return true
		end
	end

	return false
end

__slotStage4NearestPuddleCenter = function(ui, p2, p3, p4, p5)
	local v6, v7, v8, v9, v10, v14, v15, v16
	local v17, v18, v19, v20, v21
	if not ui or not p2 or not p2.w or not p2.h or p2.w <= 0 or p2.h <= 0 then
		return nil, nil
	end

	if (tonumber(ui.stage or ui.currentStage or ui.selectedStage or 1) or 1) ~= 4 then
		return nil, nil
	end

	v6, v7, v8, v9, v10 = nil
	v15 = ui

	for v14, v15 in ipairs(getStage4ActivePuddles(v15)) do
		v18 = p2.x + (v15.cx + 0.5) / 190 * p2.w - (tonumber(p3) or 0)
		v19 = p2.y + (v15.cy + 0.5) / 130 * p2.h - (tonumber(p4) or 0)
		v20 = p5 and v18 * v18 or v18 * v18 + v19 * v19

		if not v8 or v20 < v8 then
			v8 = v20
			v7 = v17
			v6 = v16
			v21 = math.max(1, (v15.radiusX or 2) - 2) * p2.w / 190
			v9 = math.max(v16 - v21, math.min(v16 + v21, tonumber(p3) or v16))
			v10 = v17
		end
	end

	return v6, v7, v9, v10
end

__slotUpdateStage4PuddleSinkEntity = function(ui, p2, p3, p4, p5)
	local v5, v6, v7, v9, v10, v11, v12, v13
	local v14, v15
	if not p3 then
		return
	end

	v5 = 0
	v6 = nil
	v7 = false

	if (tonumber(ui and (ui.stage or ui.currentStage or ui.selectedStage) or 1) or 1) == 4 and ui.entitySpriteBoundsWorld then
		v9, v10, v11, v12 = ui:entitySpriteBoundsWorld(p3, p4)

		if v9 and v10 and v11 and v12 then
			v14 = v9 + v11 * 0.5
			v15 = v10 + v12

			if ui.entityMarshFootPoint then
				v14, v15 = ui:entityMarshFootPoint(p3, p4)
			end

			v6 = v13
			p3._stage4PuddleOpaqueTop = v10
			v7 = __slotStage4PuddleFootprintInside(ui, p2, v14, v15 + 1, p4, false)
		end
	end

	v9 = math.max(0, tonumber(p5) or 0)

	if p3._stage4MarshContactManaged then
		v5 = p3._stage4MarshActive and not p3._stage4MarshHardened and 1 or 0
	else
		if not v7 then
			p3._stage4PuddleVisualContactT = 0
		else
			p3._stage4PuddleVisualContactT = 0.12
		end

		p3._stage4PuddleVisualActive = v7 and p3._stage4PuddleVisualContactT >= 0.12 and true or nil
		v5 = p3._stage4PuddleVisualActive and 1 or 0
	end

	p3._stage4MarshAnimationActive = v5 > 0 and true or nil
	v10 = math.max(0, math.min(1, tonumber(p3._stage4PuddleSinkVisual) or 0))
	v12 = math.min(math.abs(v5 - v10), v9 * (v10 < v5 and 1.25 or 3))

	if v10 < v5 then
		v10 = v10 + v12
	else
		v10 = v10 - v12
	end

	if v10 < 0.0001 then
		v10 = 0
	end

	p3._stage4PuddleSinkVisual = v10
	p3._stage4PuddleOpaqueBottom = v6
end

__slotUpdateStage4PuddleSinkList = function(p1, p2, p3, p4, p5)
	local v5, v6, v8, v9, v10
	v5 = 0.016666666666666666

	if love.timer and love.timer.getDelta then
		v5 = math.max(0, math.min(0.05, love.timer.getDelta()))
	end

	v8 = p3 or {}

	for v9, v10 in ipairs(v8) do
		if v10.kind == "ally" then
			__slotUpdateStage4PuddleSinkEntity(p1, p2, v10.ref, p4, v5)
		elseif v10.kind ~= "vfx" and v10.kind ~= "condemning_glow" then
			__slotUpdateStage4PuddleSinkEntity(p1, p2, v10.ref, p5, v5)
		end
	end
end

__slotUpdateStage4PuddleSinkRoster = function(p1, p2, p3, p4)
	local v4, v5, v7, v8, v9
	v4 = 0.016666666666666666

	if love.timer and love.timer.getDelta then
		v4 = math.max(0, math.min(0.05, love.timer.getDelta()))
	end

	v7 = p3 or {}

	for v8, v9 in ipairs(v7) do
		__slotUpdateStage4PuddleSinkEntity(p1, p2, v9.ru, p4, v4)
	end
end

__slotStage4PuddleShadowAlpha = function(p1)
	local v1
	v1 = math.max(0, math.min(1, tonumber(p1 and p1._stage4PuddleSinkVisual) or 0))

	return 1 - v1 * v1 * (3 - 2 * v1)
end

__slotBeginStage4PuddleSprite = function(p1, p2, p3)
	local v3, v4, v5, v7, v9, v10, v11, v12
	local v13, v14
	if p1 then
		p1._stage4PuddleDrawState = nil
	end

	v3 = math.max(0, math.min(1, tonumber(p1 and p1._stage4PuddleSinkVisual) or 0))
	v4 = tonumber(p1 and p1._stage4PuddleOpaqueBottom)
	v5 = require("src.ui.effects").drowned_scepter.depth(p1)

	if require("src.ui.effects").wasteland_camel.begin(p1, p3, v3) then
		return
	end

	if v3 <= 0.0001 and v5 <= 0 or not p1 or not p2 or not v4 then
		return
	end

	v7 = math.max(1, (tonumber(p3) or 32) / 32)
	v9, v10, v11, v12 = love.graphics.getScissor()
	v13 = v9 or math.floor(p2.x + 0.5)
	v14 = v10 or math.floor(p2.y + 0.5)

	love.graphics.push()
	love.graphics.translate(0, math.max(1, math.floor(v7 * (3 * v3 * v3 * (3 - 2 * v3) + require("src.ui.effects").drowned_scepter.extra(p1, v5, v7)) + 0.5)))
	love.graphics.setScissor(v13, v14, math.max(0, (v9 and v9 + v11 or math.floor(p2.x + p2.w + 0.5)) - v13), math.max(0, math.min(v10 and v10 + v12 or math.floor(p2.y + p2.h + 0.5), math.floor(v4 + 0.5)) - v14))

	p1._stage4PuddleDrawState = {
		x = v9,
		y = v10,
		w = v11,
		h = v12
	}
end

__slotEndStage4PuddleSprite = function(p1)
	local v1
	if require("src.ui.effects").wasteland_camel.finish(p1) then
		return
	end

	if not (p1 and p1._stage4PuddleDrawState) then
		return
	end

	p1._stage4PuddleDrawState = nil

	love.graphics.pop()

	if not v1.x then
		love.graphics.setScissor()
	else
		love.graphics.setScissor(v1.x, v1.y, v1.w, v1.h)
	end
end

__slotBattleSpriteAirLift = function(unit, p2)
	local v2, v3, v4, v5, v6, v7, v8, v9
	local v10, v11, v12
	if not unit then
		return 0
	end

	if (unit._watchtowerSeatLift or 0) > 0 then
		return unit._watchtowerSeatLift
	end

	v2 = tonumber(unit._watchtowerSeatLift) or 0
	v3 = math.max(1, (tonumber(p2) or 32) / 32)

	if unit.hoverHeight then
		v2 = require("src.game.combat").stage6_rift.hoverLift(unit, math.max(1, math.floor((tonumber(p2) or 32) / 32 + 0.5)))
	end

	v2 = v2 + require("src.game.unit_abilities").cleansing_wave.hopLift(unit, v3) + require("src.game.unit_abilities").chain_spear.dragLift(unit, v3)

	if unit._burstThrustAir then
		v2 = v2 + require("src.game.unit_abilities").burst_thrust.airLift(unit, v3)
	end

	if unit._starJudgeScaleLift then
		v2 = math.max(v2, unit._starJudgeScaleLift * math.max(1, math.floor((tonumber(p2) or 32) / 32 + 0.5)))
	end

	v2 = math.max(v2, require("src.game.combat").skyward_strike.lift(unit, v3))

	if unit._marshDriveAir then
		v6 = math.max(0, math.min(1, (tonumber(v4.t) or 0) / math.max(0.05, tonumber(v4.dur) or 0.48)))
		v2 = math.max(v2, math.max(0, tonumber(v4.height) or 10) * v3 * 4 * v6 * (1 - v6))
	end

	if unit._spaceCavalryGravityJump then
		v8 = math.max(0, math.min(1, (tonumber(v5.t) or 0) / (math.max(0.02, tonumber(unit.spaceCavalryGravityJumpFrameDur) or 0.35) * 3)))
		v2 = math.max(v2, math.max(0, tonumber(v5.height) or 18) * v3 * 4 * v8 * (1 - v8))
	end

	if unit._spaceWizardExchangeMotion then
		v2 = math.max(v2, math.max(0, tonumber(v6.lift) or 0) * v3)
	end

	if unit._hellEnforcerExecution and v7.phase == "leap" then
		v2 = math.max(v2, math.max(0, tonumber(unit.hellEnforcerExecutionLeapHeight) or 24) * v3 * math.sin(math.pi * math.max(0, math.min(1, (tonumber(v7.t) or 0) / math.max(0.05, tonumber(unit.hellEnforcerExecutionLeapDur) or 0.6)))))
	end

	v8 = unit.anim
	v9 = false

	if type(rawget(_G, "__slotIsLizardBrute")) == "function" then
		v9 = v10(unit) == true
	else
		v11 = tostring(unit.kind or "")
		v12 = tostring(unit.skin or "")
		v9 = v11 == "Lizard Brute" or v11 == "거대 리자드" or v11 == "거대 리자드 (Lizard Brute)" or v12 == "Lizard Brute" or v12 == "거대 리자드 (Lizard Brute)"
	end

	if v9 and v8 and v8.name == "jump" then
		v2 = math.max(v2, math.max(0, tonumber(unit.marshDriveJumpHeight) or 9) * v3 * math.sin(math.pi * math.max(0, math.min(1, ((tonumber(v8.frame) or 1) - 1 + math.max(0, math.min(1, (tonumber(v8.t) or 0) / 0.12))) / math.max(1, 5 - 1)))))
	end

	return math.floor(v2 + 0.5)
end

local unitSpriteCache = {}

local getSubclassDef = function(unit, p2)
	local v2, v3, v5
	if not unit then
		return nil
	end

	if unit.unit then
		return unit.unit
	end

	if not p2 or not p2.units then
		return nil
	end

	if (unit.subclassKey or unit.subclassName or unit.subclass) and p2.units[v2] then
		return p2.units[v2]
	end

	if unit.sym and miniUnitSprite and miniUnitSprite(p2, v3, tonumber(unit.rank or unit.star or 1) or 1, v2) then
		return v5
	end

	if v3 and p2.units[v3] then
		return p2.units[v3]
	end

	return nil
end

local drawUnitSprite = function(unit, p2, p3)
	local v3, v4, v5, v6, v7, v8, v9, v11
	local v12, v13, v14, v15, v16, v17, v18, v19
	local v22, v26, v27, v28, v29, v30, v31, v32
	if not unit then
		return nil
	end

	if unitSpriteCache[tostring(unit) .. ":" .. (p2 or "idle") .. ":" .. tostring(tonumber(p3) or 1)] ~= nil then
		return unitSpriteCache[v5] or nil
	end

	if unit.bounds and unit.bounds[v3] and unit.bounds[v3][v4] and unit.bounds[v3][v4] and v6.w and v6.h and v6.w > 0 and v6.h > 0 then
		unitSpriteCache[v5] = v6

		return v6
	end

	if unit.imageData then
		v7 = tonumber(unit.frameW) or 32
		v8 = tonumber(unit.frameH) or 32
		v9 = unit.animations and (unit.animations[v3] or unit.animations.idle) or {}
		v11 = (v4 - 1) * v7
		v12 = tonumber(v9.y) or (math.max(1, tonumber(v9.row) or 1) - 1) * v8
		v13, v14 = v6:getDimensions()
		v15 = v7
		v16 = v8
		v17 = -1
		v18 = -1

		for v22 = 0, v8 - 1 do
			for v26 = 0, v7 - 1 do
				v28 = v12 + v22

				if v11 + v26 >= 0 and v28 >= 0 and v27 < v13 and v28 < v14 then
					v29, v30, v31, v32 = v6:getPixel(v27, v28)

					if v32 and v32 > 0.05 then
						if v26 < v15 then
							v15 = v26
						end

						if v22 < v16 then
							v16 = v22
						end

						if v17 < v26 then
							v17 = v26
						end

						if v18 < v22 then
							v18 = v22
						end
					end
				end
			end
		end

		if v15 <= v17 and v16 <= v18 then
			v19 = {
				x = v15,
				y = v16,
				w = v17 - v15 + 1,
				h = v18 - v16 + 1
			}
			unitSpriteCache[v5] = v19

			return v19
		end
	end

	unitSpriteCache[v5] = false

	return nil
end

local paletteColors = {
	white = {
		1,
		1,
		1
	},
	bright = {
		0.85,
		0.95,
		1
	},
	cyan = {
		0.35,
		0.9,
		1
	},
	violet = {
		0.75,
		0.4,
		1
	}
}
local stagePalettes = {
	{
		{
			0,
			0,
			1,
			1,
			"bright"
		}
	},
	{
		{
			0,
			0,
			1,
			1,
			"white"
		},
		{
			-1,
			0,
			1,
			1,
			"cyan"
		},
		{
			1,
			0,
			1,
			1,
			"cyan"
		},
		{
			0,
			-1,
			1,
			1,
			"cyan"
		},
		{
			0,
			1,
			1,
			1,
			"cyan"
		}
	},
	{
		{
			0,
			0,
			1,
			1,
			"white"
		},
		{
			-1,
			0,
			1,
			1,
			"white"
		},
		{
			1,
			0,
			1,
			1,
			"white"
		},
		{
			0,
			-1,
			1,
			1,
			"white"
		},
		{
			0,
			1,
			1,
			1,
			"white"
		},
		{
			-2,
			0,
			1,
			1,
			"cyan"
		},
		{
			2,
			0,
			1,
			1,
			"cyan"
		},
		{
			0,
			-2,
			1,
			1,
			"cyan"
		},
		{
			0,
			2,
			1,
			1,
			"cyan"
		},
		{
			-1,
			-1,
			1,
			1,
			"violet"
		},
		{
			1,
			-1,
			1,
			1,
			"violet"
		},
		{
			-1,
			1,
			1,
			1,
			"violet"
		},
		{
			1,
			1,
			1,
			1,
			"violet"
		}
	},
	{
		{
			-1,
			-1,
			3,
			3,
			"white"
		},
		{
			-3,
			0,
			2,
			1,
			"cyan"
		},
		{
			2,
			0,
			2,
			1,
			"cyan"
		},
		{
			0,
			-3,
			1,
			2,
			"cyan"
		},
		{
			0,
			2,
			1,
			2,
			"cyan"
		},
		{
			-2,
			-2,
			1,
			1,
			"violet"
		},
		{
			2,
			-2,
			1,
			1,
			"violet"
		},
		{
			-2,
			2,
			1,
			1,
			"violet"
		},
		{
			2,
			2,
			1,
			1,
			"violet"
		}
	},
	{
		{
			0,
			0,
			1,
			1,
			"cyan"
		},
		{
			-1,
			0,
			1,
			1,
			"violet"
		},
		{
			1,
			0,
			1,
			1,
			"violet"
		},
		{
			0,
			-1,
			1,
			1,
			"violet"
		},
		{
			0,
			1,
			1,
			1,
			"violet"
		}
	}
}

local drawPatternCells = function(p1, p2, p3, p4, p5)
	local v6, v10, v11, v12
	if not stagePalettes[(math.floor(p3) - 1) % #stagePalettes + 1] then
		return
	end

	for v10, v11 in ipairs(v6) do
		v12 = paletteColors[v11[5]] or paletteColors.cyan

		love.graphics.setColor(v12[1], v12[2], v12[3], p5)
		love.graphics.rectangle("fill", p1 + v11[1] * p4, p2 + v11[2] * p4, v11[3] * p4, v11[4] * p4)
	end
end

local drawPortalGlow = function(p1, p2, p3, p4, p5, p6, p7, p8)
	local v9, v10, v11, v14, v15, v16, v17, v18
	local v19
	v9 = math.max(6, math.floor(p3 + 0.5))
	v10 = math.max(8, math.floor(p4 + (p7 or 0) + 0.5))

	love.graphics.setColor(0.35, 0.12, 0.65, 0.22 * p6)

	for v14 = -v10 + 1, v10 - 1 do
		v15 = math.abs(v14) / math.max(1, v10)

		if math.floor(math.sqrt(math.max(0, 1 - v15 * v15)) * (v9 - 1) + 0.5) > 0 then
			love.graphics.rectangle("fill", p1 - v17 * p5, p2 + v14 * p5, (v17 * 2 + 1) * p5, p5)
		end
	end

	love.graphics.setColor(0.35, 0.9, 1, (0.75 + 0.2 * math.sin((p8 or 0) * 8)) * p6)

	v11 = v9

	for v15 = 0, v10 do
		v16 = v15 / math.max(1, v10)
		v18 = math.floor(math.sqrt(math.max(0, 1 - v16 * v16)) * v9 + 0.5)
		v19 = math.max(1, v11 - v18 + 1)

		love.graphics.rectangle("fill", p1 + v18 * p5, p2 - v15 * p5, v19 * p5, p5)
		love.graphics.rectangle("fill", p1 - (v18 + v19 - 1) * p5, p2 - v15 * p5, v19 * p5, p5)

		if v15 > 0 then
			love.graphics.rectangle("fill", p1 + v18 * p5, p2 + v15 * p5, v19 * p5, p5)
			love.graphics.rectangle("fill", p1 - (v18 + v19 - 1) * p5, p2 + v15 * p5, v19 * p5, p5)
		end

		v11 = math.max(0, v18 - 1)
	end

	v14 = p1 - math.floor(v9 * 0.45) * p5
	v15 = p2 - math.floor(v10 * 0.45) * p5

	love.graphics.setColor(1, 1, 1, 0.9 * p6)
	love.graphics.rectangle("fill", v14 - 1 * p5, v15 - 1 * p5, 3 * p5, 1 * p5)
	love.graphics.rectangle("fill", v14 - 2 * p5, v15, 1 * p5, 2 * p5)
	love.graphics.rectangle("fill", v14 - 1 * p5, v15, 1 * p5, 1 * p5)
end

__slotDrawSpaceWizardCastingVfx = function(unit, p2, p3, p4, p5, p6, p7, p8, p9, p10)
	local v10, v11, v13, v14, v15, v19, v20, v21
	local v22, v24
	if not unit or p3 ~= "attack2" then
		return
	end

	v10 = tostring(unit.skin or "")
	v11 = tostring(unit.kind or "")

	if not (v10 == "Space Wizard" or v10 == "우주 마법사" or v10 == "우주 마법사 (Space Wizard)" or v11 == "Space Wizard" or v11 == "우주 마법사" or v11 == "우주 마법사 (Space Wizard)") then
		return
	end

	if require("src.ui.effects").space_wizard.replaces(unit) then
		return
	end

	v15 = 1
	v19 = tonumber(p4) or 1
	v14 = love.timer and love.timer.getTime and love.timer.getTime() or 0
	v15 = math.max(1, math.floor(math.abs(p8) + 0.5))
	v19 = math.floor((p5 + ((p7 < 0 and -1 or 1) > 0 and 7 or -7) * v15) / v15 + 0.5) * v15
	v20 = math.floor((p6 + -9 * v15) / v15 + 0.5) * v15
	v21, v22 = love.graphics.getBlendMode()

	love.graphics.setBlendMode("add")

	if math.max(v15, math.min(11, v19)) <= 3 then
		drawPatternCells(v19, v20, 1, v15, 0.85)
	elseif v13 <= 6 then
		drawPatternCells(v19, v20, 2, v15, 1)

		v24 = math.floor(v14 * 10) % 4 * math.pi * 0.5

		love.graphics.setColor(0.8, 0.4, 1, 0.9)
		love.graphics.rectangle("fill", math.floor((v19 + math.cos(v24) * 3 * v15) / v15 + 0.5) * v15, math.floor((v20 + math.sin(v24) * 2 * v15) / v15 + 0.5) * v15, v15, v15)
	elseif v13 == 7 then
		drawPatternCells(v19, v20, 4, v15, 1)
	else
		drawPatternCells(v19, v20, 5, v15, (11 - v13) / 4)
	end

	love.graphics.setBlendMode(v21, v22)
	love.graphics.setColor(1, 1, 1, 1)
end

__slotDrawSpaceWizardExchangeAura = function(p1, p2, p3, p4)
	local v4, v5, v6, v7, v8, v9, v10, v11
	local v12, v13, v14, v15, v16, unit, v20, v21
	local v22, v23, v24, v25, v26, v27, v28, v29
	local v30, v31, v32, v34, v35, v36, v39, v40
	local v41, v42, v43, v44, v45, v46, v47, v48
	local v49, v51, v52, v53, v54
	if not p1 or not p1._spaceWizardExchangeMotion or not love or not love.graphics then
		return
	end

	if require("src.ui.effects").space_wizard.replaces(p1) then
		return
	end

	v6 = math.max(1, math.floor(math.max(1, tonumber(p2) or 32) / 32 + 0.5))
	v8 = math.max(0, tonumber(v4.lift) or 0) * v5 / 32
	v9 = math.min(1, math.max(0, tonumber(v4.t) or 0) / 0.1)
	v10 = 1
	v11 = 0

	if v4.phase == "lower" then
		v10 = math.max(0.05, math.min(1, v8 / math.max(1, v5 * 0.18)))

		if v8 <= v5 * 0.15 then
			v11 = 1 - v8 / math.max(1, v5 * 0.15)
		end
	end

	if v9 * v10 <= 0.001 and v11 <= 0.01 then
		return
	end

	v13 = tonumber(p1.x) or 0
	v14 = tonumber(p1.y) or 0
	v16 = (tonumber(p3) or v14) - v14
	unit = getSubclassDef(p1, p4)
	v20 = drawUnitSprite(unit, p1.anim and p1.anim.name or "idle", p1.anim and p1.anim.frame or 1) or drawUnitSprite(unit, "idle", 1)
	v21 = tonumber(unit and unit.frameW) or 32
	v23 = v5 / math.max(1, tonumber(unit and unit.frameH) or 32)
	v24, v25, v26, v27 = nil
	v29 = tonumber(p1.colY)
	v30 = tonumber(p1.colW)
	v31 = tonumber(p1.colH)

	if tonumber(p1.colX) and v29 and v30 and v31 and v30 > 0 and v31 > 0 then
		v24 = v28 + v30 * 0.5
		v25 = v29 + v31 * 0.5 - v16
		v27 = v31
		v26 = v30
	elseif v20 then
		v24 = v13 + (v20.x + v20.w * 0.5 - v21 * 0.5) * v23
		v25 = v14 + (v20.y + v20.h * 0.5 - v22 * 0.5) * v23
		v27 = v20.h * v23
		v26 = v20.w * v23
	else
		v25 = v14
		v24 = v13
		v27 = v5 * 0.69
		v26 = v5 * 0.56
	end

	v34 = math.floor((v15 + v5 * 0.4) / v6 + 0.5) * v6
	v35 = math.floor(v24 + 0.5)
	v36 = math.floor(v25 + 0.5)
	v39 = math.max(7, math.floor((v26 * 0.5 + math.max(3, v23 * 3)) / v6 + 0.5))
	v40 = math.max(9, math.floor((v27 * 0.5 + math.max(3.5, v23 * 3.5)) / v6 + 0.5))
	v41, v42 = love.graphics.getBlendMode()

	love.graphics.setBlendMode("alpha", "alphamultiply")

	v48 = 0.45 * v12

	love.graphics.setColor(0.12, 0.05, 0.2, v48)

	v43 = math.floor(v39 * 0.85 + 0.5)
	v44 = math.max(2, math.floor(v39 * 0.28 + 0.5))

	for v48 = -v44, v44 do
		v49 = math.abs(v48) / v44

		if math.floor(math.sqrt(math.max(0, 1 - v49 * v49)) * v43 + 0.5) > 0 then
			love.graphics.rectangle("fill", v32 - v51 * v6, v34 + v48 * v6, (v51 * 2 + 1) * v6, v6)
		end
	end

	love.graphics.setBlendMode("add")

	if v11 > 0.05 then
		v45 = (1 - v11) * v9
		v46 = math.floor(v11 * 6 + 0.5) * v6

		for v51, v52 in ipairs({
			{
				-1,
				-1
			},
			{
				0,
				-1
			},
			{
				1,
				-1
			},
			{
				-1,
				0
			},
			{
				1,
				0
			},
			{
				-1,
				1
			},
			{
				0,
				1
			},
			{
				1,
				1
			}
		}) do
			v53 = v35 + v52[1] * (v39 * v6 + v46)
			v54 = v36 + v52[2] * (v40 * v6 + v46)

			love.graphics.setColor(1, 1, 1, v45)
			love.graphics.rectangle("fill", v53, v54, 2 * v6, 2 * v6)
			love.graphics.setColor(0.35, 0.9, 1, v45 * 0.8)
			love.graphics.rectangle("fill", v53 - v6, v54, v6, v6)
			love.graphics.rectangle("fill", v53 + 2 * v6, v54, v6, v6)
		end
	else
		v46 = math.floor(v7 * 8) % 2 == 0 and 0 or 1

		drawPortalGlow(v35, v36 + v46 * v6, v39, v40, v6, v12, v46, v7)

		for v51 = 1, 3 do
			drawPatternCells(v35 + math.floor(math.cos(v7 * 2.5 + v51 * 2.1) * v39 * 0.55) * v6, v47 + math.floor(math.sin(v7 * 2.5 + v51 * 2.1) * v40 * 0.55) * v6, ((math.floor(v7 * 6) + v51 * 2) % 5 + 1) % 3 + 1, v6, 0.85 * v12)
		end
	end

	if v4.phase == "cross" and v11 <= 0.05 then
		v45 = v4.exchangeRole == "upper" and 1 or -1

		for v49 = 1, 4 do
			drawPatternCells(v35 - v45 * v49 * 3 * v6, v36 + math.floor(math.sin(v7 * 6 + v49) * 1.5) * v6, v49, v6, (1 - v49 * 0.22) * 0.6 * v12)
		end
	end

	love.graphics.setBlendMode(v41, v42)
	love.graphics.setColor(1, 1, 1, 1)
end

__slotAirShadowModifiers = function(p1, p2, p3)
	local v3, v4, v5, v6, v8
	if not p1 then
		return 1, 1
	end

	if p1._deadRising then
		return require("src.game.unit_abilities").call_of_the_dead.shadow(p1)
	end

	v3 = 0

	v4 = rawget(_G, "__slotBattleSpriteAirLift")

	if type(v4) == "function" then
		v3 = math.max(v3, tonumber(v4(p1, p2)) or 0)
	end

	v5 = tonumber(p3)
	v6 = tonumber(p1.y)

	if v5 and v6 then
		v3 = math.max(v3, v5 - v6)
	end

	if v3 <= 0 then
		return 1, 1
	end

	v8 = math.max(0, math.min(1, v3 / math.max(12, math.max(1, tonumber(p2) or 32) * 0.75)))

	return 1 - 0.25 * v8, 1 - 0.4 * v8
end

local drawLizardWarlord = function(p1, p2)
	local v2, v3, v4, v5, v6, v7, v8, v9
	local v10, v11, v12, v13, v14, v15, v16, v17
	local v18, v19, v20, v21, v22, v23, v24, v25
	local v26, v27, v28, v29, v30, v31, v32, v33
	local v34, v35, v36, v37, v38, v42, v43, v44
	local v47, v48, v49, v50
	if not p1 or not p2 then
		return
	end

	v2 = p1.w / 190
	v3 = p1.h / 130
	v4 = getStage4ActivePuddles(p2)
	v5 = love.timer and love.timer.getTime and love.timer.getTime() or os.clock()
	v8 = 0
	v9 = 0
	v10 = 0
	v11 = 0

	if (tonumber(p2._lizardWarlordRoarT) or 0) > 0 then
		v10 = 0.5 + 0.5 * math.sin(v5 * 5.5)
	end

	if v7 then
		v13 = tonumber(p2._lizardWarlordRoarBlendT) or math.max(0, math.max(0.1, tonumber(p2._lizardWarlordRoarDur) or 4) - v6)
		v8 = math.min(math.max(0, math.min(1, v13 / 0.55)), math.max(0, math.min(1, v6 / 0.45)))
		v8 = v8 * v8 * (3 - 2 * v8)
		v19 = math.max(0, math.min(1, v13 / 0.34))
		v9 = math.sin(v19 * math.pi) * (1 - v19 * 0.35)
	end

	v12 = function(p1)
		local v1, v3, v8, v9
		if (tonumber(p1 and p1._dragonkinBoilingT) or 0) <= 0 then
			return 0, 0, 0
		end

		v3 = tonumber(p1._dragonkinBoilingAge) or math.max(0, math.max(0.1, tonumber(p1._dragonkinBoilingDur) or 4) - v1)
		v8 = math.min(math.max(0, math.min(1, v3 / 0.3)), math.max(0, math.min(1, v1 / 0.34)))
		v9 = math.max(0, math.min(1, v3 / 0.32))

		return v8 * v8 * (3 - 2 * v8), math.sin(v9 * math.pi) * (1 - v9 * 0.25), 0.5 + 0.5 * math.sin(v5 * 8.3 + (p1.cx or 0) * 0.17)
	end

	for v16, v17 in ipairs(v4) do
		v19 = (v17.bodyColor or {
			0.19215686274509805,
			0.2196078431372549,
			0.1607843137254902,
			1
		})[4] or 1

		if v17.life and v17.dur and v17.dur > 0 then
			v19 = v19 * math.max(0, math.min(1, v17.life / v17.dur))
		end

		v20 = v18[1] or 1
		v21 = v18[2] or 1
		v22 = v18[3] or 1

		if v8 > 0 then
			v20 = v20 + (0.023529411764705882 + v10 * 3 / 255 - v20) * v8
			v21 = v21 + (0.0784313725490196 + v10 * 8 / 255 - v21) * v8
			v22 = v22 + (0.07058823529411765 + v10 * 7 / 255 - v22) * v8
		end

		v23, v24, v25 = v12(v17)

		if v23 > 0 then
			v20 = v20 + (0.1568627450980392 + v25 * 12 / 255 - v20) * v23
			v21 = v21 + (0.050980392156862744 + v25 * 5 / 255 - v21) * v23
			v22 = v22 + (0.023529411764705882 - v22) * v23
			v19 = math.min(1, v19 * (1 + v23 * 0.08))
		end

		v29 = v21
		v30 = v22

		love.graphics.setColor(v20, v29, v30, v19)

		for v29, v30 in ipairs(v17.rows) do
			love.graphics.rectangle("fill", p1.x + (v17.cx + v30.shift - v30.half) * v2, p1.y + v30.y * v3, (v30.half * 2 + 1) * v2, v3)
		end
	end

	for v16, v17 in ipairs(v4) do
		v19 = (v17.borderColor or {
			0.30196078431372547,
			0.3215686274509804,
			0.23921568627450981,
			1
		})[4] or 1

		if v17.life and v17.dur and v17.dur > 0 then
			v19 = v19 * math.max(0, math.min(1, v17.life / v17.dur))
		end

		v20 = v18[1] or 1
		v21 = v18[2] or 1
		v22 = v18[3] or 1

		if v8 > 0 then
			v20 = v20 + (0.07058823529411765 + v10 * 7 / 255 - v20) * v8
			v21 = v21 + (0.2901960784313726 + v10 * 13 / 255 - v21) * v8
			v22 = v22 + (0.22745098039215686 + v10 * 11 / 255 - v22) * v8
		end

		v23, v24, v25 = v12(v17)

		if v23 > 0 then
			v20 = v20 + (0.5294117647058824 + v25 * 36 / 255 - v20) * v23
			v21 = v21 + (0.1568627450980392 + v25 * 16 / 255 - v21) * v23
			v22 = v22 + (0.0392156862745098 - v22) * v23
			v19 = math.min(1, v19 * (1 + v23 * 0.1))
		end

		v29 = v21
		v30 = v22

		love.graphics.setColor(v20, v29, v30, v19)

		for v29, v30 in ipairs(v17.borderSpans) do
			for v34, v35 in ipairs(v30.spans) do
				love.graphics.rectangle("fill", p1.x + v35.x * v2, p1.y + v30.y * v3, v35.width * v2, v3)
			end
		end
	end

	require("src.ui.effects").hardening_powder.draw(p2, p1, v4, v2, v3, v5)

	if v9 > 0.01 then
		love.graphics.setBlendMode("add")

		for v16, v17 in ipairs(v4) do
			v18 = 0.42 * v9

			if v17.life and v17.dur and v17.dur > 0 then
				v18 = v18 * math.max(0, math.min(1, v17.life / v17.dur))
			end

			v22 = 0.82
			v23 = 0.66

			love.graphics.setColor(0.48, v22, v23, v18)

			for v22, v23 in ipairs(v17.borderSpans) do
				for v27, v28 in ipairs(v23.spans) do
					love.graphics.rectangle("fill", p1.x + v28.x * v2, p1.y + v23.y * v3, v28.width * v2, v3)
				end
			end
		end

		love.graphics.setBlendMode("alpha")
	end

	v13 = false

	for v17, v18 in ipairs(v4) do
		if (tonumber(v18 and v18._dragonkinBoilingT) or 0) > 0 then
			v13 = true

			break
		end
	end

	if v13 then
		v14, v15 = love.graphics.getBlendMode()

		for v19, v20 in ipairs(v4) do
			v21, v22 = v12(v20)

			if v21 > 0 then
				if 0.48 * v21 * v22 > 0.01 then
					love.graphics.setBlendMode("add", "alphamultiply")

					v27 = 0.34
					v28 = 0.06

					love.graphics.setColor(1, v27, v28, v23)

					for v27, v28 in ipairs(v20.borderSpans) do
						for v32, v33 in ipairs(v28.spans) do
							love.graphics.rectangle("fill", p1.x + v33.x * v2, p1.y + v28.y * v3, v33.width * v2, v3)
						end
					end
				end

				if #(v20.rows or {}) > 0 then
					v25 = math.max
					v27 = 2
					v28 = math.min
					v30 = 4
					v31 = math.floor
					v33 = v20.radiusX or 8

					for v29 = 1, v25(v27, v28(v30, v31(v33 / 4))) do
						v31 = (v20.cx or 0) * 0.173 + (v20.cy or 0) * 0.307 + v29 * 1.913
						v32 = v5 * (0.68 + v29 * 0.09) + v31
						v33 = math.floor(v32)
						v34 = v32 - v33
						v35 = math.sin(v33 * 19.19 + v31 * 47.11) * 43758.5453
						v36 = math.sin(v33 * 31.73 + v31 * 73.17) * 24634.6345
						v36 = v36 - math.floor(v36)

						if v24[1 + math.floor((v35 - math.floor(v35)) * #v24)] then
							v38 = math.min(2, math.max(0, (v37.half or 0) - 1))
							v42 = p1.x + ((v20.cx or 0) + (v37.shift or 0) - (v37.half or 0) + v38 + math.floor(v36 * math.max(1, (v37.half or 0) * 2 + 1 - v38 * 2))) * v2
							v43 = p1.y + (v37.y + 0.35) * v3

							if v34 < 0.62 then
								v44 = v34 / 0.62
								v47 = 0.45 + math.sin(v44 * math.pi * 0.5) * 1.05
								v48 = math.max(1, v47 * v2)
								v49 = math.max(1, v47 * v3 * 0.48)
								v50 = v21 * (1 - math.max(0, (v44 - 0.82) / 0.18))

								love.graphics.setBlendMode("alpha")
								love.graphics.setColor(0.055, 0.012, 0.006, v50 * 0.82)
								love.graphics.ellipse("fill", v42, v43, v48, v49)
								love.graphics.setLineWidth(math.max(1, math.min(v2, v3) * 0.24))
								love.graphics.setColor(0.62, 0.105, 0.018, v50 * 0.78)
								love.graphics.ellipse("line", v42, v43, v48, v49)
								love.graphics.setBlendMode("add", "alphamultiply")
								love.graphics.setColor(1, 0.34, 0.055, v50 * 0.34)
								love.graphics.rectangle("fill", math.floor(v42 - v48 * 0.45), math.floor(v43 - v49 * 0.55), math.max(1, v2 * 0.42), math.max(1, v3 * 0.28))
							else
								v44 = (v34 - 0.62) / 0.38

								love.graphics.setBlendMode("add", "alphamultiply")
								love.graphics.setLineWidth(math.max(1, math.min(v2, v3) * 0.2))
								love.graphics.setColor(0.92, 0.22, 0.035, v21 * (1 - v44) * (1 - v44) * 0.48)
								love.graphics.ellipse("line", v42, v43, (0.72 + v44 * 1.85) * v2, (0.3 + v44 * 0.62) * v3)

								if v44 < 0.28 then
									v49 = (0.25 + v44 * 1.4) * v3

									love.graphics.setColor(1, 0.42, 0.075, v21 * (1 - v44 / 0.28) * 0.55)
									love.graphics.rectangle("fill", math.floor(v42 - v2 * 0.65), math.floor(v43 - v49), math.max(1, v2 * 0.35), math.max(1, v3 * 0.3))
									love.graphics.rectangle("fill", math.floor(v42 + v2 * 0.35), math.floor(v43 - v49 * 0.75), math.max(1, v2 * 0.3), math.max(1, v3 * 0.25))
								end
							end
						end
					end
				end
			end
		end

		love.graphics.setLineWidth(1)
		love.graphics.setBlendMode(v14, v15)
	end

	if v8 > 0 then
		v13 = math.floor(v11 * 2.5)

		for v17, v18 in ipairs(v4) do
			v19 = v8

			if v18.life and v18.dur and v18.dur > 0 then
				v19 = v19 * math.max(0, math.min(1, v18.life / v18.dur))
			end

			for v23, v24 in ipairs(v18.rows) do
				v25 = v24.half * 2 + 1
				v26 = v18.cx + v24.shift - v24.half

				if 0.5 + 0.5 * math.sin(v11 * 2.1 + v24.y * 0.58 + v18.cx * 0.11) > 0.64 then
					v28 = math.max(1, math.floor(v25 * (0.18 + (v27 - 0.64) * 0.32)))

					love.graphics.setColor(0.2, 0.58, 0.47, 0.13 * v19 * math.min(1, (v27 - 0.64) / 0.36))
					love.graphics.rectangle("fill", p1.x + (v26 + math.floor((v24.y + v18.cy + v13) % 9 / 8 * math.max(0, v25 - v28) + 0.5)) * v2, p1.y + v24.y * v3, v28 * v2, v3)
				end

				if math.abs((v24.y or 0) - (v18.cy or v24.y)) / math.max(1, tonumber(v18.radiusY) or 1) > 0.45 then
					love.graphics.setColor(0, 0.025, 0.02, 0.16 * v19 * math.min(1, (v28 - 0.45) / 0.55))
					love.graphics.rectangle("fill", p1.x + v26 * v2, p1.y + v24.y * v3, v25 * v2, v3)
				end
			end
		end
	end

	love.graphics.setColor(1, 1, 1, 1)
end

local drawTumbleweed = function(p1, p2, p3, p4)
	local v4, v5, v6, v7, v8, v9, v10, v11
	local v12, v13, v14, v15, v16
	if not p4 or not p4.tumbleweed or not p4.tumbleweed.image or not p2 or not p3 then
		return
	end

	if not p3._stage3Tumbleweed then
		p3._stage3Tumbleweed = {
			active = false,
			wait = 8 + love.math.random() * 14
		}
	end

	v6 = 0.016666666666666666

	if love.timer and love.timer.getDelta then
		v6 = math.min(0.05, math.max(0, love.timer.getDelta()))
	end

	v7 = p2.x
	v8 = p2.y
	v9 = p2.w
	v10 = p2.h
	v13 = v4:getHeight()
	v15 = v4:getWidth() * (p1 and p1.scale or 1) * (1.85 + (v5.scaleJitter or 0))

	if v5.active then
		v5.t = (v5.t or 0) + v6
		v5.x = (v5.x or 0) + (v5.vx or 0) * v6
		v5.rot = (v5.rot or 0) + (v5.rotSpeed or 0) * v6

		if v5.x < v7 - (v15 + 10) or v5.x > v7 + v9 + v16 then
			v5.active = false
			v5.wait = 12 + love.math.random() * 24
		end
	else
		v5.wait = (v5.wait or 0) - v6

		if v5.wait <= 0 then
			v16 = love.math.random() < 0.5 and -1 or 1
			v5.active = true
			v5.t = 0
			v5.dir = v16
			v5.scaleJitter = love.math.random() * 0.35
			v15 = v12 * v11 * (1.85 + v5.scaleJitter)
			v5.x = v16 < 0 and v7 + v9 + v15 or v7 - v15
			v5.y = v8 + v10 * 0.65
			v5.vx = v16 * (58 + love.math.random() * 38) * v11
			v5.rot = love.math.random() * math.pi * 2
			v5.rotSpeed = v16 * (4.5 + love.math.random() * 2.5)
		end
	end

	if not v5.active then
		return
	end

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(v4, math.floor((v5.x or v7) + 0.5), math.floor((v5.y or v8 + v10 * 0.74) + math.sin((v5.t or 0) * 13) * 1.5 * v11 - tumbleweedRadius + 0.5), v5.rot or 0, v14, v14, v12 * 0.5, v13 * 0.5)
	love.graphics.setColor(1, 1, 1, 1)
end

_G.__slotDrawStage3ForegroundLayer = function(p1, ui, p3)
	local v3, v5, v6, v7, v12, v13
	if (tonumber(ui and (ui.stage or ui.currentStage or ui.selectedStage) or 1) or 1) ~= 3 and v3 ~= 4 and v3 ~= 5 then
		return
	end

	v5 = p3 and p3.backgrounds and p3.backgrounds[v3 == 5 and "battlefield5" or v3 == 4 and "battlefield4" or "battlefield3"]
	v6 = v5 and v5.layers and v5.layers[5]

	if not v6 or not v6.image or not p1 then
		return
	end

	v13 = v7:getHeight()

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(v7, p1.x, p1.y, 0, p1.w / (v7:getWidth() > 0 and v12 or 1), p1.h / (v13 > 0 and v13 or 1))
	love.graphics.setColor(1, 1, 1, 1)
end

local drawStageBackdrop = function(p1, p2, ui, p4)
	local v4, v6, v7, v8, v9, v10, fn285, v12
	local v13, v14, v15, v16, v17, v18, v19, v20
	local v21, v22, v23, v24, v25, v26, v27, v28
	local v29, v30, v32
	v4 = tonumber(ui and (ui.stage or ui.currentStage or ui.selectedStage) or 1) or 1
	v6 = p4 and p4.backgrounds and (p4.backgrounds[v4 == 6 and "battlefield6" or v4 == 5 and "battlefield5" or v4 == 4 and "battlefield4" or v4 == 3 and "battlefield3" or v4 == 2 and "battlefield2" or "battlefield1"] or p4.backgrounds.battlefield1)
	v7 = p2.x
	v8 = p2.y
	v9 = p2.w
	v10 = p2.h

	fn285 = function(p1, p2, p3)
		local v3, v4, v5, v62, v72, v82, v92, v102
		local v11, v12, v13, v14, v15, v16, v17, v18
		local v19, v20, v21, v22, v23, v24, v25, v26
		local v27, v28, v29, v30, v33, v36, v37, v38
		if not v6 or not v6.layers or not v6.layers[p1] then
			return
		end

		if not (p3 or v6.layers[p1].image) then
			return
		end

		p2 = tonumber(p2) or 0
		v4 = v3:getWidth()
		v5 = v3:getHeight()
		v72 = v9 / (v4 > 0 and v4 or 1)
		v82 = v10 / (v5 > 0 and v5 or 1)
		v92 = 190
		v102 = 130
		v11 = 2
		v12 = nil

		if p1 == 1 then
			v12 = getCloudQuad(v3, v92, v102)
		end

		v14 = ui and ui.judgeTransition
		v15 = v14 and v14.active and (v14.progress or 0) > 0.3
		v16 = nil
		v17 = p1 and p1.judgementSky
		v18 = v17 and v17.previewAlways == true

		if ui and ui.judgement and (v13.active or v13.strength and v13.strength > 0) or v18 or v15 then
			if (v13 and v13.strength or 0) <= 0 and v15 then
				v19 = ((v14.progress or 0) - 0.3) / 0.7
			end

			if v19 == nil then
				if not v13 then
					v19 = 0
				else
					v20 = math.max(0, math.min(1, (v13.t or 0) / math.max(0.0001, v13.durIn or v13.durOut or 1)))
					v19 = v20 * v20 * (3 - 2 * v20)
				end
			end

			if v18 and (not v19 or v19 <= 0) then
				v19 = 1
			end

			if v19 > 0 then
				v20 = 0.6
				v21 = 0.985
				v22 = 0.62
				v23 = 0.22
				v24 = 0.95
				v25 = 0.6
				v26 = 0.07
				v27 = {
					0.63,
					0.09,
					0.09
				}
				v28 = 0.42
				v29 = 0.3

				if p1 == 0 then
					if not v17 or not v17.enabled then
						v20 = 0.56
						v22 = 0.58
						v23 = 0.2
						v24 = 0.96
						v25 = 0.45
						v26 = 0.05
						v28 = 0.4
						v29 = 0.28
					else
						v30 = getJudgementSkyShader()

						love.graphics.setShader(v30)
						v30:send("u_strength", v19)
						v30:send("u_dark", v17.dark or {
							0.28,
							0.02,
							0.05
						})
						v30:send("u_mid", v17.mid or {
							0.45,
							0.08,
							0.1
						})
						v30:send("u_light", v17.light or {
							0.8,
							0.35,
							0.38
						})
						v30:send("u_strengthMul", v17.strengthMul or 1)
						v30:send("u_mixKeep", v17.mixKeep or 0.12)
						v30:send("u_blueCut", v17.blueCut or 0.18)
						love.graphics.setColor(1, 1, 1, 1)
						love.graphics.draw(v3, v7, v8, 0, v72, v82)
						love.graphics.setShader()

						return
					end
				elseif p1 == 1 then
					if v17 and v17.enabled then
						v30 = getJudgementSkyShader()

						love.graphics.setShader(v30)
						v30:send("u_strength", v19)
						v30:send("u_dark", {
							0.4,
							0.15,
							0.16
						})
						v30:send("u_mid", {
							0.65,
							0.28,
							0.3
						})
						v30:send("u_light", {
							0.9,
							0.55,
							0.55
						})
						v30:send("u_strengthMul", (v17.strengthMul or 1) * 0.9)
						v30:send("u_mixKeep", 0.2)
						v30:send("u_blueCut", 0.4)
						love.graphics.setColor(1, 1, 1, 1)

						if v62 then
							v33 = v92 * (p1 and p1.cloudScroll and p1.cloudScroll.scale or v11)
							v36 = v7 - math.floor((love.timer and love.timer.getTime and love.timer.getTime() or 0) * (p1 and p1.cloudScroll and p1.cloudScroll.speedPx or 4) % v33 + 0.5)
							v37 = v8 + math.floor((v10 - v102 * (p1 and p1.cloudScroll and p1.cloudScroll.scale or v11)) / 2 + 0.5)
							v38 = p1 and p1.cloudScroll and p1.cloudScroll.scale or v11

							love.graphics.draw(v3, v12, v36, v37, 0, v38, v38)
							love.graphics.draw(v3, v12, v36 + v33, v37, 0, v38, v38)
						else
							love.graphics.draw(v3, v7, v8, 0, v72, v82)
						end

						love.graphics.setShader()

						return
					else
						v20 = 0.52
						v22 = 0.56
						v23 = 0.22
						v24 = 0.97
						v25 = 0.45
						v26 = 0.05
						v28 = 0.4
						v29 = 0.28
					end
				elseif p1 == 2 then
					v20 = 0.74
					v22 = 0.66
					v23 = 0.26
					v24 = 0.93
					v25 = 0.55
					v26 = 0.09
					v28 = 0.46
					v29 = 0.34
				elseif p1 == 3 then
					v20 = 0.82
					v22 = 0.7
					v23 = 0.28
					v24 = 0.93
					v25 = 0.55
					v26 = 0.11
					v28 = 0.5
					v29 = 0.36
				elseif p1 == 4 then
					v20 = 0.78
					v22 = 0.62
					v23 = 0.24
					v24 = 0.95
					v25 = 0.66
					v26 = 0.09
					v28 = 0.44
					v29 = 0.36
				end

				v16 = getJudgementTintShader()

				love.graphics.setShader(v16)
				v16:send("u_strength", v19)
				v16:send("u_weight", v20)
				v16:send("u_targetHue", v21)
				v16:send("u_hueBlend", v22)
				v16:send("u_satGain", v23)
				v16:send("u_highlightPreserve", v24)
				v16:send("u_greenGuard", v25)
				v16:send("u_redBias", v26)
				v16:send("u_fogColor", v27)
				v16:send("u_fogAmt", v28)
				v16:send("u_desat", v29)
			end
		end

		love.graphics.setColor(1, 1, 1, 1)

		if v62 then
			v21 = v92 * (p1 and p1.cloudScroll and p1.cloudScroll.scale or v11)
			v24 = v7 - math.floor((love.timer and love.timer.getTime and love.timer.getTime() or 0) * (p1 and p1.cloudScroll and p1.cloudScroll.speedPx or 4) % v21 + 0.5)
			v25 = v8 + math.floor((v10 - v102 * (p1 and p1.cloudScroll and p1.cloudScroll.scale or v11)) / 2 + 0.5)
			v26 = p1 and p1.cloudScroll and p1.cloudScroll.scale or v11

			love.graphics.draw(v3, v12, v24, v25, 0, v26, v26)
			love.graphics.draw(v3, v12, v24 + v21, v25, 0, v26, v26)
		else
			love.graphics.draw(v3, v7, v8 + p2, 0, v72, v82)
		end

		if v16 then
			love.graphics.setShader()
		end
	end

	if ui then
		ui._watchtowerForegroundPass = nil

		if require("src.game.combat").wooden_watchtower.item(ui) then
			ui._watchtowerForegroundPass = function()
				local v0
				if not require("src.game.combat").wooden_watchtower.rect(ui, p2) then
					return
				end

				love.graphics.push("all")
				love.graphics.intersectScissor(v0.x - 4, v0.y, v0.w + 8, v0.h)
				require("src.ui.effects").wooden_watchtower.draw(ui, p2, true)
				fn285(4)
				love.graphics.pop()
			end
		end
	end

	if v6 and v6.layers then
		love.graphics.setScissor(v7, v8, v9, v10)
		fn285(0)

		if v4 == 6 then
			__slotDrawStage6SkyEffects(p1, p2, ui, v6.layers[0] and v6.layers[0].image)
		end

		if v4 == 3 or v4 == 4 or v4 == 5 or v4 == 6 then
			fn285(1)

			if v4 == 6 then
				v12 = p1 and p1.battle and p1.battle.stage6PlanetIdle or {}

				fn285(2.5, math.floor(math.max(0, tonumber(v12.amplitudePx) or 3) * math.sin((love.timer and love.timer.getTime and love.timer.getTime() or 0) * 2 * math.pi / math.max(0.1, tonumber(v12.cycleSec) or 8) + (tonumber(v12.phase) or 0)) + 0.5))
			elseif v4 ~= 5 then
				v12 = ui and ui.judgeTransition
				v14 = p1 and p1.battle and p1.battle.moonRise or {}
				v15 = v14.riseSpanPx or 100
				v16 = v14.extraStartPx or 150
				v17 = v14.finalLiftPx ~= nil and v14.finalLiftPx or -80
				v18 = math.max(0, ((v12 and v12.progress or 0) - 0.3) / 0.7)

				if v6.moon and v6.moon.image and v18 > 0 then
					v21 = v19:getHeight()
					v22 = v9 / (v19:getWidth() > 0 and v20 or 1)
					v23 = v10 / (v21 > 0 and v21 or 1)
					v26 = (1 - v18) * (v16 + v15) * v23 + v18 * v17 * v23
					v27 = p1 and p1.judgementSky

					if v27 and v27.enabled and getJudgementSkyShader() or nil then
						v30 = v18

						if (v14.strengthEase or "smoothstep") == "smoothstep" then
							v30 = v30 * v30 * (3 - 2 * v30)
						end

						love.graphics.setShader(v28)
						v28:send("u_strength", v30)
						v28:send("u_dark", v27.dark or {
							0.28,
							0.02,
							0.05
						})
						v28:send("u_mid", v27.mid or {
							0.45,
							0.08,
							0.1
						})
						v28:send("u_light", v27.light or {
							0.8,
							0.35,
							0.38
						})
						v28:send("u_strengthMul", v27.strengthMul or 1)
						v28:send("u_mixKeep", v27.mixKeep or 0.12)
						v28:send("u_blueCut", v27.blueCut or 0.18)
					end

					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(v19, v7, v8 + v26, 0, v22, v23)

					if v28 then
						love.graphics.setShader()
					end
				end
			end

			fn285(3)
			require("src.ui.effects").wooden_watchtower.draw(ui, p2)
			fn285(4)

			if v4 == 4 then
				drawLizardWarlord(p2, ui)
			end

			if v4 == 3 then
				drawTumbleweed(p1, p2, ui, v6)
			end

			if v4 == 6 and v6.splitFrames then
				v12 = love.timer and love.timer.getTime and love.timer.getTime() or 0

				if ui._stage6SplitStartedAt == nil then
					ui._stage6SplitStartedAt = v12
					ui._stage6CrackSoundPlayed = false
				end

				if math.max(0, v12 - ui._stage6SplitStartedAt) - 1 >= 0 and not ui._stage6CrackSoundPlayed then
					if p4 and p4.audio and p4.audio.stage6Crack then
						require("src.audio.procedural_audio").setBattleGain(v15, p1, p4.audioBaseGain and p4.audioBaseGain.stage6Crack or 1)

						if v15.isPlaying and v15:isPlaying() then
							v15:stop()
						end

						if v15.play then
							v15:play()
						end
					end

					ui._stage6CrackSoundPlayed = true
				end

				v15 = v14 >= 0 and math.min(3, math.floor(v14 / 0.45) + 1) or 0
				v16 = v15 and v6.splitFrames[v15]

				if v16 and v16.image then
					fn285(4, 0, v17)
				end
			end

			if _G.Render2 and _G.Render2.drawEarthquakeAnimation then
				_G.Render2.drawEarthquakeAnimation(p2, ui)
			end

			love.graphics.setScissor()

			return
		end

		v12 = ui and ui.judgeTransition
		v13 = v12 and v12.progress or 0
		v14 = p1 and p1.battle and p1.battle.moonRise or {}
		v15 = v14.sunDropPx or 120
		v16 = v14.riseSpanPx or 100
		v17 = v14.extraStartPx or 150
		v18 = v14.finalLiftPx ~= nil and v14.finalLiftPx or -80
		v19 = v13
		v20 = math.max(0, (v13 - 0.3) / 0.7)

		if v6.layers[2] and v6.layers[2].image then
			v21 = v6.layers[2].image
			v23 = v21:getHeight()
			v25 = v10 / (v23 > 0 and v23 or 1)

			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(v21, v7, v8 + v19 * v15 * v25, 0, v9 / (v21:getWidth() > 0 and v22 or 1), v25)
		end

		if v6.moon and v6.moon.image and v20 > 0 then
			v23 = v21:getHeight()
			v24 = v9 / (v21:getWidth() > 0 and v22 or 1)
			v25 = v10 / (v23 > 0 and v23 or 1)
			v28 = (1 - v20) * (v17 + v16) * v25 + v20 * v18 * v25
			v29 = p1 and p1.judgementSky

			if v29 and v29.enabled and getJudgementSkyShader() or nil then
				v32 = v20

				if (v14.strengthEase or "smoothstep") == "smoothstep" then
					v32 = v32 * v32 * (3 - 2 * v32)
				end

				love.graphics.setShader(v30)
				v30:send("u_strength", v32)
				v30:send("u_dark", v29.dark or {
					0.28,
					0.02,
					0.05
				})
				v30:send("u_mid", v29.mid or {
					0.45,
					0.08,
					0.1
				})
				v30:send("u_light", v29.light or {
					0.8,
					0.35,
					0.38
				})
				v30:send("u_strengthMul", v29.strengthMul or 1)
				v30:send("u_mixKeep", v29.mixKeep or 0.12)
				v30:send("u_blueCut", v29.blueCut or 0.18)
			end

			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(v21, v7, v8 + v28, 0, v24, v25)

			if v30 then
				love.graphics.setShader()
			end
		end

		fn285(1)
		fn285(3)
		require("src.ui.effects").wooden_watchtower.draw(ui, p2)
		fn285(4)

		if _G.Render2 and _G.Render2.drawEarthquakeAnimation then
			_G.Render2.drawEarthquakeAnimation(p2, ui)
		end

		love.graphics.setScissor()
	end
end

local getFrameSize = function(unit)
	return unit and unit.frameW == 66 and unit.frameH == 32
end

local getShadowBaseWidth = function(unit, p2)
	local v2, v3, v4, v5, v7, v8, v9
	if not unit then
		return 16
	end

	if unit.shadowBaseWidth then
		return unit.shadowBaseWidth
	end

	v2 = tostring(unit.image)
	v3 = caches.battlefieldUnitFootprints[v2]

	if v3 then
		return v3
	end

	v4 = nil

	if unit.bounds and unit.bounds.idle and unit.bounds.idle[1] and unit.bounds.idle[1].w then
		v4 = unit.bounds.idle[1].w
	else
		v5 = pairs
		v7 = unit.bounds or {}

		for v8, v9 in v5(v7) do
			if type(v9) == "table" and v9[1] and v9[1].w then
				v4 = v9[1].w

				break
			end
		end
	end

	v4 = v4 or unit.frameW or 16

	if getFrameSize(unit) then
		v4 = math.max(1, math.floor(v4 * (p2 and p2.magnusWidthMul or 0.82) + 0.5))
	end

	caches.battlefieldUnitFootprints[v2] = v4

	return v4
end

local getUnitShadowSize = function(unit, p2)
	local v2, v3, v4, v5, v6, v7, v8, v9
	if not unit then
		return 11, 7
	end

	v2 = tostring(unit.image)
	v3 = caches.battlefieldShadowSizes[v2]

	if v3 then
		return v3.w, v3.h
	end

	v4 = getShadowBaseWidth(unit, p2)
	v5 = p2 and p2.widthMul or 0.75

	if unit.shadowScale then
		v5 = v5 * unit.shadowScale
	end

	v6 = tonumber(unit.shadowWidthPx)
	v7 = v6 and math.floor(v6 + 0.5) or math.floor(v4 * v5 + 0.5)

	if not v6 then
		if not unit.shadowScale and (unit.frameW and unit.frameW >= 48 or unit.frameH and unit.frameH >= 48) then
			v7 = math.floor(v7 * (p2 and p2.largeUnitWidthMul or 1.25) + 0.5)
		end

		if p2 and p2.minWidthPx then
			v7 = math.max(v7, p2.minWidthPx)
		end

		if p2 and p2.maxWidthPx and p2.maxWidthPx > 0 then
			v7 = math.min(v7, p2.maxWidthPx)
		end
	end

	if v7 % 2 == 0 then
		v7 = (v6 or not p2 or not p2.maxWidthPx or v7 + 1 <= p2.maxWidthPx or math.max(1, v7 - 1)) and v7 + 1
	end

	if v7 < 1 then
		v7 = 1
	end

	v8 = tonumber(unit.shadowHeightPx)
	v9 = v8 and math.floor(v8 + 0.5) or math.floor(v7 * (p2 and p2.heightRatio or 0.4) + 0.5)

	if not v8 then
		if p2 and p2.minHeightPx then
			v9 = math.max(v9, p2.minHeightPx)
		end

		if p2 and p2.maxHeightPx and p2.maxHeightPx > 0 then
			v9 = math.min(v9, p2.maxHeightPx)
		end
	end

	if v9 % 2 == 0 then
		v9 = (v8 or not p2 or not p2.maxHeightPx or v9 + 1 <= p2.maxHeightPx) and v9 + 1 or math.max(1, v9 - 1)
	end

	if v9 < 1 then
		v9 = 1
	end

	caches.battlefieldShadowSizes[v2] = {
		w = v7,
		h = v9
	}

	return v7, v9
end

local shadowParams = function(p1, p2, p3, p4, p5, p6, p7)
	local v7, v9, v10
	if not p1 or not p2 or p2 <= 0 then
		return
	end

	v7 = p5 and (p7 and p7.dyingStrength or p7 and p7.strength or 0.9) or p7 and p7.strength or 0.9

	if p6 then
		v7 = v7 * p6
	end

	v9, v10 = getUnitShadowSize(p1, p7)

	shadow.draw(p3 + (tonumber(p1.shadowOffsetXPx) or 0) * p2, p4 + (p7 and p7.yOffsetPx or 0) + (tonumber(p1.shadowOffsetYPx) or 0) * p2, v9, v10, p2, v7, nil, p1.shadowPower or p7 and p7.powerDefault or 2)
end

__slotDrawFerretCourierUnitShadow = function(p1, p2, p3, p4, p5, p6)
	return shadowParams(p1, p2, p3, p4, false, p5, p6)
end

__slotUnitShadowSize = function(p1, p2)
	return getUnitShadowSize(p1, p2)
end

__slotDrawBattlefieldDepthVfx = function(unit, p2, p3)
	local unit2, v4, v5, v6, v7, v8, v9, v10
	local v11, v15
	if unit and unit.drawDepthPart then
		unit:drawDepthPart()

		return
	end

	if not unit or __slotDrawBossSkillDepthVfx(unit, p3) then
		return
	end

	if not unit.sprite or not p2 or not p2.projectiles or not p2.projectiles[unit.sprite] then
		return
	end

	unit2 = p2.projectiles[unit.sprite]

	if not (unit2.quads and unit2.quads[unit.anim and unit.anim.frame or 1]) then
		return
	end

	v6 = math.floor((unit.x or 0) + 0.5)
	v7 = math.floor((unit.y or 0) + 0.5)
	v8 = unit.originX or (unit2.frameW or 32) / 2
	v9 = nil
	v9 = (unit.originY == nil or unit.originY) and (unit.centerAnchor and (unit2.frameH or 32) / 2 or unit.opaqueBottomAnchor and unit2.bounds and (unit2.bounds[v4] and (v10.y or 0) + (v10.h or unit2.frameH or 32) or unit2.frameH or 32) or unit.sprite == "EarthCrushProjectile" and (unit2.frameH or 32) / 2 or unit2.frameH or 32)
	v10 = unit.scale or 2
	v11 = (unit.flipX == true or (unit.facing or 1) < 0) and -v10 or v10

	love.graphics.setColor(1, 1, 1, 1)

	if unit.awakeningForward and unit._damageSource and require("src.game.awakening").isV7(unit._damageSource) then
		for v15 = math.ceil(unit.awakeningForward), 1, -1 do
			love.graphics.draw(unit2.image, v5, v6 + v15 * (v11 < 0 and -1 or 1), v7, 0, v11, v10, v8, v9)
		end
	end

	love.graphics.draw(unit2.image, v5, v6, v7, 0, v11, v10, v8, v9)
end

local getFirebreatherBurnSpriteShader = function()
	local v0, v1
	if caches.firebreatherBurnSpriteShader ~= nil then
		return caches.firebreatherBurnSpriteShader or nil
	end

	v0, v1 = pcall(love.graphics.newShader, [[
    extern number u_time;
    extern number u_intensity;
    extern vec4 u_frameUV;

    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 src = Texel(tex, tc);
      if (src.a <= 0.001) return vec4(0.0);

      vec2 uv = (tc - u_frameUV.xy) / max(u_frameUV.zw, vec2(0.00001));
      float swayA = 0.5 + 0.5 * sin(uv.x * 21.0 + u_time * 5.1
        + sin(uv.y * 13.0 - u_time * 3.4) * 1.35);
      float swayB = 0.5 + 0.5 * sin(uv.x * 37.0 - u_time * 4.2
        + sin(uv.y * 19.0 + u_time * 2.7));
      float flow = fract(uv.y * 1.75 + u_time * 0.92
        + (swayA - 0.5) * 0.20 + (swayB - 0.5) * 0.09);
      float riseBand = smoothstep(0.82, 0.34, flow) * smoothstep(0.03, 0.20, flow);
      float tongue = smoothstep(0.36, 0.78, swayA * 0.68 + swayB * 0.32);
      float flicker = 0.82 + 0.18 * sin(u_time * 11.0 + uv.x * 15.0 - uv.y * 9.0);
      float heat = clamp(0.18 + riseBand * (0.48 + 0.52 * tongue), 0.0, 1.0) * flicker;

      vec3 ember = vec3(0.78, 0.055, 0.012);
      vec3 orange = vec3(1.00, 0.27, 0.025);
      vec3 gold = vec3(1.00, 0.80, 0.16);
      vec3 flame = mix(ember, orange, smoothstep(0.20, 0.62, heat));
      flame = mix(flame, gold, smoothstep(0.62, 0.94, heat));
      float luminance = dot(src.rgb, vec3(0.299, 0.587, 0.114));
      flame = mix(flame, flame * (0.72 + luminance * 0.42), 0.34);

      float overlayAlpha = src.a * color.a * u_intensity * (0.30 + heat * 0.58);
      return vec4(flame, overlayAlpha);
    }
  ]])
	caches.firebreatherBurnSpriteShader = v0 and v1 and v1 or false

	return caches.firebreatherBurnSpriteShader or nil
end

__slotDrawFirebreatherBurnSprite = function(p1, p2, p3, p4, p5, p6, p7, p8, p9, p10)
	local v10, v11, v12, v13, v17, v18, v19, v20
	local v21, v22, v24, v25, v26, v27, v28, v29
	v10 = p1 and (p1.firebreatherBurn or p1._flameEruptionBurn)
	v11 = p1 and p1.dragonkinBurn

	if p1 and p1.dragonkinBurn and (tonumber(v11.t) or 0) > 0 and (not v10 or (tonumber(v10.t) or 0) <= 0 or (tonumber(v11.stacks) or 1) > 1) then
		v10 = v11
	end

	if not p1 or not p1.alive or p1.dying or not v10 or (tonumber(v10.t) or 0) <= 0 or not p2 or not p3 then
		return false
	end

	if not getFirebreatherBurnSpriteShader() then
		return false
	end

	v17 = 1
	v18 = math.max
	v20 = 0
	v21 = tonumber(v10.t) or 0
	v17, v18, v19, v20 = p3:getViewport()
	v21, v22 = p2:getDimensions()
	v24, v25 = love.graphics.getBlendMode()
	v26, v27, v28, v29 = love.graphics.getColor()

	love.graphics.setShader(v12)
	v12:send("u_time", v13)
	v12:send("u_frameUV", {
		v17 / math.max(1, v21),
		v18 / math.max(1, v22),
		v19 / math.max(1, v21),
		v20 / math.max(1, v22)
	})
	love.graphics.setBlendMode("alpha", "alphamultiply")
	love.graphics.setColor(1, 1, 1, v29)
	v12:send("u_intensity", math.min(1, math.max(0, tonumber(v10.visualT) or 0) / 0.12) * math.min(v17, v18(v20, v21) / 0.22) * 0.82 * (v10 == v11 and math.min(1.18, 0.76 + math.max(1, tonumber(v10.stacks) or 1) * 0.14) or 1))
	love.graphics.draw(p2, p3, p4, p5, p6 or 0, p7, p8, p9 or 0, p10 or 0)
	love.graphics.setShader(love.graphics.getShader())
	love.graphics.setBlendMode(v24, v25)
	love.graphics.setColor(v26, v27, v28, v29)

	return true
end

local barHeight = 4
local barWidth = 20
local barInset = 1

local unitImageKey = function(p1)
	if p1 > 0.6 then
		return 0.416, 0.824, 0.541
	elseif p1 > 0.3 then
		return 0.89, 0.776, 0.353
	else
		return 0.843, 0.42, 0.482
	end
end

local imageCacheKey = function(p1)
	if not p1 or not p1.image then
		return tostring(p1)
	end

	return tostring(p1.image)
end

local computeUnitBounds = function(unit)
	local v1, v5, v6
	if not unit or not unit.bounds then
		return 0
	end

	v1 = nil

	if unit.bounds.idle and type(unit.bounds.idle) == "table" and unit.bounds.idle[1] and unit.bounds.idle[1].y ~= nil then
		v1 = unit.bounds.idle[1].y
	else
		for v5, v6 in pairs(unit.bounds) do
			if type(v6) == "table" and v6[1] and v6[1].y ~= nil then
				v1 = v1 == nil and v6[1].y or math.min(v1, v6[1].y)
			end
		end
	end

	return math.floor((v1 or 0) + 0.5)
end

local getHeadOffset = function(p1, p2)
	local v2, v3
	if not p1 or not p1.frameH then
		return 0
	end

	M._headOffsetCache = M._headOffsetCache or {}

	if M._headOffsetCache[imageCacheKey(p1) .. "|idle1"] == nil then
		M._headOffsetCache[v2] = computeUnitBounds(p1)
	end

	return math.floor((v3 or 0) * math.max(1, math.floor(p2 / (p1.frameH or 32) + 0.5)) + 0.5)
end

local analyzeSprite = function(p1)
	local v2, v3, v4, v5, v6, v7, v8, v9
	local v10, v12, v13, v14, v17, v18, v19, v20
	local v21
	if not p1 then
		return 0
	end

	if not p1.imageData or not p1.quads or not p1.quads.idle or not p1.quads.idle[1] then
		return computeUnitBounds(p1)
	end

	v2, v3, v4, v5 = p1.quads.idle[1]:getViewport()
	v6 = p1.imageData
	v7 = 0
	v8 = {}

	for v12 = 0, v5 - 1 do
		v13 = 0

		for v17 = 0, v4 - 1 do
			v18, v19, v20, v21 = v6:getPixel(v2 + v17, v3 + v12)

			if v21 and v21 > 0.05 then
				v13 = v13 + 1
			end
		end

		v8[v12] = v13

		if v7 < v13 then
			v7 = v13
		end
	end

	if v7 <= 0 then
		return computeUnitBounds(p1)
	end

	v9 = v7 * 0.35
	v10 = nil

	for v14 = 0, v5 - 2 do
		if v9 <= (v8[v14] or 0) and v9 <= (v8[v14 + 1] or 0) then
			v10 = v14

			break
		end
	end

	if v10 == nil then
		for v14 = 0, v5 - 1 do
			if v9 <= (v8[v14] or 0) then
				v10 = v14

				break
			end
		end
	end

	if v10 == nil then
		v10 = computeUnitBounds(p1)
	end

	return math.floor((v10 or 0) + 0.5)
end

local getHeadAnchor = function(p1, p2)
	local v2, v3
	if not p1 or not p1.frameH then
		return 0
	end

	M._headAnchorCache = M._headAnchorCache or {}

	if M._headAnchorCache[imageCacheKey(p1) .. "|headAnchor|idle1"] == nil then
		M._headAnchorCache[v2] = analyzeSprite(p1)
	end

	return math.floor((v3 or 0) * math.max(1, math.floor(p2 / (p1.frameH or 32) + 0.5)) + 0.5)
end

local symbolSubclassDef = function(unit)
	local v2, v3
	if not unit then
		return false
	end

	v2 = tonumber(unit.rank or 1) or 1
	v3 = unit.subclassKey or unit.subclassName or unit.subclass

	if unit.sym == "M" and v2 >= 3 then
		return true
	end

	if v3 == "대주술사" or v3 == "치유술사" or v3 == "대사제" or v3 == "루나 현자" or v3 == "엘프 현자" or v3 == "원시법사" or v3 == "현자 엘프" or v3 == "암흑술사" or v3 == "본메이지" or v3 == "안틀러" then
		return true
	end

	return false
end

local drawSubclassMark = function(unit, p2, p3)
	local v3
	if not p2 then
		return 0
	end

	if symbolSubclassDef(unit) then
		v3 = getHeadAnchor(p2, p3)

		if unit and (unit.subclass == "안틀러" or unit.subclassName == "안틀러" or unit.subclassKey == "안틀러") then
			return v3 - math.max(1, math.floor(2 * p3 / 32 + 0.5))
		end

		if unit and (unit.subclass == "대사제" or unit.subclassName == "대사제" or unit.subclassKey == "대사제") then
			return v3 - math.max(1, math.floor(4 * p3 / 32 + 0.5))
		end

		return v3
	end

	return getHeadOffset(p2, p3)
end

local drawShieldBar = function(p1, p2, p3)
	local v3, v4, v5, v6, v7, v8
	p1 = math.floor(p1 + 0.5)
	p2 = math.floor(p2 + 0.5)
	v3 = barWidth
	v4 = barHeight

	love.graphics.setColor(0.133, 0.133, 0.133, 0.6)
	love.graphics.rectangle("fill", p1, p2, v3, v4)

	v5 = math.max(0, math.max(0, math.floor(v3 * math.max(0, math.min(1, p3)) + 0.5)) - barInset * 2)
	v6, v7, v8 = unitImageKey(p3)

	love.graphics.setColor(v6, v7, v8, 1)
	love.graphics.rectangle("fill", p1 + barInset, p2 + barInset, v5, v4 - barInset * 2)
	love.graphics.setColor(1, 1, 1, 1)
end

__slotGetFactionShieldOverlayGeometry = function(p1, p2, p3, p4)
	local v4, v5, v6, v7, v8, v9, v10, v11, v12
	local v13
	v4 = math.max(0, tonumber(p4 and p4._factionShieldMax) or 0)
	v5 = math.max(0, tonumber(p4 and p4._factionShieldHP) or 0)
	v4 = v4 + (p4 and p4._holyBarrierShield and p4._holyBarrierShield.max or 0)
	v5 = v5 + (p4 and p4._holyBarrierShield and p4._holyBarrierShield.hp or 0)
	v4 = v4 + (p4 and p4._sturdyShield and p4._sturdyShield.max or 0)
	v5 = v5 + (p4 and p4._sturdyShield and p4._sturdyShield.hp or 0)
	v4 = v4 + (p4 and p4._solitaryOathShield and p4._solitaryOathShield.max or 0)
	v5 = v5 + (p4 and p4._solitaryOathShield and p4._solitaryOathShield.hp or 0)
	v4 = v4 + (p4 and p4._brokenShield and p4._brokenShield.max or 0)
	v5 = v5 + (p4 and p4._brokenShield and p4._brokenShield.hp or 0)
	v4 = v4 + (p4 and p4._escapeCloakShield and p4._escapeCloakShield.max or 0)
	v5 = v5 + (p4 and p4._escapeCloakShield and p4._escapeCloakShield.hp or 0)
	v4 = v4 + (p4 and p4._chaliceShield and p4._chaliceShield.max or 0)
	v5 = v5 + (p4 and p4._chaliceShield and p4._chaliceShield.hp or 0)
	v6, v7 = require("src.game.unit_abilities").guardian_oath.shieldStats(p4)
	v5 = v5 + v6
	v4 = v4 + v7

	if v4 <= 0 or v5 <= 0 then
		return nil
	end

	v8 = math.floor((p1 or 0) + 0.5)
	v9 = math.floor((p2 or 0) + 0.5)
	v10 = math.max(1, tonumber(p4 and p4.maxhp) or 1)
	v11 = math.max(0, barWidth - barInset * 2)
	v12 = math.max(0, math.floor(barWidth * math.max(0, math.min(1, tonumber(p3) or 0)) + 0.5) - barInset * 2)
	v13 = 0

	if v5 > 0 and v11 > 0 then
		v13 = math.min(math.max(1, math.floor(v11 * math.min(1, v5 / v10) + 0.5)), v11)
	end

	if v13 <= 0 then
		return nil
	end

	return {
		x = v8 + barInset + math.min(v12, v11 - v13),
		y = v9 + barInset,
		w = v13,
		h = barHeight - barInset * 2
	}
end

__slotDrawBarWithFactionShield = function(p1, p2, p3, p4)
	local v4, v6
	drawShieldBar(p1, p2, p3)

	v4 = __slotGetFactionShieldOverlayGeometry(p1, p2, p3, p4)

	if not v4 then
		return
	end

	v6 = math.max(0, math.min(1, math.max(0, tonumber(p4 and p4._factionShieldHitT) or 0) / 0.35))

	love.graphics.setColor(0.34 + 0.32 * v6, 0.72 + 0.22 * v6, 1, 1)
	love.graphics.rectangle("fill", v4.x, v4.y, v4.w, v4.h)
	love.graphics.setColor(1, 1, 1, 1)
end

local drawBlendRect = function(p1, p2, p3, p4, p5)
	local v5, v9, v13
	v5 = math.max(1, math.floor((p3 or 1) + 0.5))
	v9 = {
		{
			0,
			0
		},
		{
			-v5,
			0
		},
		{
			v5,
			0
		},
		{
			0,
			-v5
		},
		{
			0,
			v5
		}
	}

	love.graphics.setBlendMode("add")
	love.graphics.setColor(p4 and p4[1] or 0.55, p4 and p4[2] or 0.95, p4 and p4[3] or 0.7, p5 or 0.7)

	for v13 = 1, #v9 do
		love.graphics.rectangle("fill", math.floor(p1 + v9[v13][1] - v5 / 2 + 0.5), math.floor(p2 + v9[v13][2] - v5 / 2 + 0.5), v5, v5)
	end

	love.graphics.setBlendMode("alpha")
	love.graphics.setColor(1, 1, 1, 1)
end

local getHealSpriteShader = function()
	local v1, v2
	if caches.healSpriteShader ~= nil then
		return caches.healSpriteShader or nil
	end

	v1, v2 = pcall(love.graphics.newShader, [[
    extern vec4 u_frameUV;
    extern vec2 u_framePx;
    extern number u_u;
    extern number u_alpha;
    extern vec3 u_color;

    vec4 effect(vec4 color, Image tex, vec2 texCoord, vec2 screenCoord)
    {
      vec4 base = Texel(tex, texCoord);
      if (base.a < 0.08) {
        discard;
      }

      vec2 localUv = (texCoord - u_frameUV.xy) / max(u_frameUV.zw, vec2(0.0001));
      vec2 pix = floor(localUv * u_framePx);
      number sweep = fract(localUv.y * 3.0 + u_u * 2.2);
      number band = smoothstep(0.00, 0.12, sweep) * (1.0 - smoothstep(0.18, 0.34, sweep));
      number sparkleSeed = fract(sin(dot(pix + floor(u_u * 16.0), vec2(12.9898, 78.233))) * 43758.5453);
      number sparkle = step(0.965, sparkleSeed) * smoothstep(0.10, 0.55, localUv.y) * (1.0 - smoothstep(0.98, 1.0, localUv.y));
      number edgePulse = step(0.88, fract((pix.x + pix.y) * 0.25 - u_u * 5.0)) * 0.12;
      number a = clamp((band * 0.55 + sparkle * 0.85 + edgePulse) * u_alpha, 0.0, 0.9) * base.a;
      vec3 col = mix(u_color, vec3(0.95, 1.0, 0.45), sparkle * 0.75);
      return vec4(col, a) * color;
    }
  ]])
	caches.healSpriteShader = v1 and v2 and v2 or false

	return caches.healSpriteShader or nil
end

_G.__slotDrawHealSpriteTint = function(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	local v9, v10, v11, v12, v13, v14, v15, v16
	local v17, v18, v19, v20, v21
	if not p1 or not p1.healPlus or not p1.healPlus.t or not p1.healPlus.dur or not p1.healPlus.spriteTint then
		return false
	end

	if (type(p2) ~= "table" or not p2.image) and not p2 or not p3 then
		return false
	end

	if not getHealSpriteShader() then
		return false
	end

	if (p1.healPlus.spriteAlpha or 0.85) * math.pow(1 - math.max(0, math.min(1, (p1.healPlus.t or 0) / (p1.healPlus.dur or 0.14))), 0.45) <= 0.01 then
		return true
	end

	v13 = p1.healPlus.spriteColor or {
		0.38,
		1,
		0.5
	}
	v14, v15, v16, v17 = p3:getViewport()
	v19 = v9:getHeight()
	v20, v21 = love.graphics.getBlendMode()

	love.graphics.setShader(v10)
	v10:send("u_frameUV", {
		v9:getWidth() > 0 and v14 / v18 or 0,
		v19 > 0 and v15 / v19 or 0,
		v18 > 0 and v16 / v18 or 0,
		v19 > 0 and v17 / v19 or 0
	})
	v10:send("u_framePx", {
		math.max(1, v16),
		math.max(1, v17)
	})
	v10:send("u_u", v11)
	v10:send("u_alpha", v12)
	v10:send("u_color", {
		v13[1] or 0.38,
		v13[2] or 1,
		v13[3] or 0.5
	})
	love.graphics.setBlendMode("add", "alphamultiply")
	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(v9, p3, p4, p5, 0, p6, p7, p8 or 0, p9 or 0)
	love.graphics.setBlendMode(v20, v21)
	love.graphics.setShader()
	love.graphics.setColor(1, 1, 1, 1)

	return true
end

local getVoltSawShader = function()
	local v1, v2
	if caches.voltSawShader ~= nil then
		return caches.voltSawShader or nil
	end

	v1, v2 = pcall(love.graphics.newShader, [[
    extern vec4 u_frameUV;
    extern vec2 u_framePx;
    extern number u_u;
    extern number u_alpha;

    number colorNear(vec3 a, vec3 b)
    {
      vec3 d = abs(a - b);
      return step(max(max(d.r, d.g), d.b), 0.055);
    }

    vec4 effect(vec4 color, Image tex, vec2 texCoord, vec2 screenCoord)
    {
      vec4 base = Texel(tex, texCoord);
      if (base.a < 0.08) {
        discard;
      }

      vec3 c = base.rgb;
      number sawMask = max(colorNear(c, vec3(0.145, 0.137, 0.133)),
        max(colorNear(c, vec3(0.545, 0.671, 0.765)), colorNear(c, vec3(0.702, 0.827, 0.855))));
      if (sawMask < 0.5) {
        discard;
      }

      vec2 localUv = (texCoord - u_frameUV.xy) / max(u_frameUV.zw, vec2(0.0001));
      vec2 pix = floor(localUv * u_framePx);
      number flickerSeed = fract(sin(dot(pix + floor(u_u * 18.0), vec2(12.9898, 78.233))) * 43758.5453);
      number stripe = step(0.50, fract((pix.x + pix.y * 0.6) * 0.23 + u_u * 9.0));
      number spark = step(0.86, flickerSeed);
      number pulse = 0.55 + 0.45 * step(0.5, fract(u_u * 14.0));
      number lit = clamp((stripe * 0.45 + spark * 0.85) * pulse, 0.0, 1.0);
      vec3 yellow = vec3(0.969, 0.969, 0.341);
      vec3 white = vec3(1.0, 1.0, 1.0);
      vec3 outCol = mix(yellow, white, spark * 0.75);
      return vec4(outCol, clamp((0.55 + lit * 0.45) * u_alpha, 0.0, 1.0) * base.a) * color;
    }
  ]])
	caches.voltSawShader = v1 and v2 and v2 or false

	return caches.voltSawShader or nil
end

local voltSawWindupActive = function(p1)
	if not p1 or not p1._pendingDuelistHit or not p1._pendingDuelistHit.voltSawWindup or not p1.anim then
		return false
	end

	return p1.anim.name == "attack"
end

local drawAdditiveSprite = function(p1, p2, p3, p4, p5, p6)
	local v6, v7, v8, v9, v10, v11, v12, v13
	local v15
	p4 = math.max(1, math.floor((p4 or 2) + 0.5))

	if math.floor(p3 + 0.5) <= math.floor(p2 + 0.5) then
		return
	end

	v6 = {
		{
			0.969,
			0.969,
			0.341
		},
		{
			1,
			1,
			1
		}
	}
	v8 = math.floor(p1 + (math.floor((p5 or 0) * 24) % 3 - 1) * p4 + 0.5)
	v9 = p2
	v10 = p4 * 2
	v11, v12 = love.graphics.getBlendMode()

	love.graphics.setBlendMode("add", "alphamultiply")

	while v9 < p3 do
		v13 = math.floor((v9 - p2) / v10)
		v15 = v6[(v13 + v7) % 2 + 1]

		love.graphics.setColor(v15[1], v15[2], v15[3], p6 or 0.9)
		love.graphics.rectangle("fill", v8 + ((v13 + v7) % 3 - 1) * p4, v9, p4, p4)

		if (v13 + v7) % 4 == 1 then
			love.graphics.rectangle("fill", v8 + p4, v9, p4, p4)
		end

		if p3 > v9 + p4 then
			love.graphics.rectangle("fill", v8, v9, p4, p4)
		end

		v9 = v9 + p4
	end

	love.graphics.setBlendMode(v11, v12)
end

local drawSpriteGlow = function(p1, p2, p3, p4, p5, p6)
	local v8, v9, v10, v11, v12, v13, v14, v15
	local v16, v17, v18, v19, v23, v24, v25, v28
	local v29, v31
	p4 = math.max(1, math.floor((p4 or 1) + 0.5))
	p1 = math.floor(p1 + 0.5)

	if math.floor(p3 + 0.5) <= math.floor(p2 + 0.5) then
		return
	end

	if p2 + (p3 - p2) * math.min(1, p5 / 0.34) <= p2 + (p3 - p2) * (p5 <= 0.34 and 0 or math.min(1, (p5 - 0.34) / 0.38)) + p4 then
		return
	end

	v10, v11 = love.graphics.getBlendMode()
	v12 = love.graphics.getLineWidth()

	love.graphics.setBlendMode("add", "alphamultiply")

	v14 = {
		0.968627,
		0.968627,
		0.341176
	}
	v15 = {
		1,
		0.96,
		0.38
	}

	love.graphics.setLineWidth(math.max(p4 + 1, 3))

	v17 = p1 + p4 * 4
	v18 = p2
	v19 = math.floor(p5 * 17)

	for v23 = 1, 13 do
		v24 = v23 / v16
		v25 = p2 + (p3 - p2) * v24
		v28 = p1 + ((v23 % 3 - 1) * p4 * 2 + ((v23 * 7 + v19) % 5 - 2) * p4) * (1 - v24) + (v23 % 2 == 0 and p4 or -p4)

		if v23 == v16 then
			v25 = p3
			v28 = p1
		end

		v29 = math.min(v18, v25)

		if v9 <= math.max(v18, v25) and v29 <= v8 then
			v31 = p6 * (0.35 + 0.65 * (1 - math.max(0, v9 - v29) / math.max(1, p3 - p2)))

			if (v23 + v19) % 4 == 0 then
				love.graphics.setColor(v15[1], v15[2], v15[3], v31 * 0.42)
			else
				love.graphics.setColor(v14[1], v14[2], v14[3], v31 * 1.08)
			end

			love.graphics.line(math.floor(v17 + 0.5), math.floor(v18 + 0.5), math.floor(v28 + 0.5), math.floor(v25 + 0.5))

			if v23 % 2 == 1 then
				love.graphics.setColor(v14[1], v14[2], v14[3], v31 * 0.58)
				love.graphics.rectangle("fill", math.floor(v28 + ((v23 + v19) % 2 == 0 and -1 or 1) * (v13 + p4) + 0.5), math.floor(v25 + 0.5), math.max(p4, 2), p4)
			end

			if v23 == 4 or v23 == 8 then
				love.graphics.setColor(v14[1], v14[2], v14[3], v31 * 0.42)
				love.graphics.rectangle("fill", math.floor(v28 + (v23 % 2 == 0 and v13 * 2 or -v13 * 2) + 0.5), math.floor(v25 + 0.5), v13, p4)
			end
		end

		v18 = v25
		v17 = v28
	end

	love.graphics.setLineWidth(v12)
	love.graphics.setBlendMode(v10, v11)
end

_G.__slotDrawVoltSawCharge = function(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	local v9, v10, v13, v14, v15, v16, v17, v18
	local v19, v20, v21, v22, v23, v25, v26, v27
	local v28, v29, v30, v31, v35, v36
	if not voltSawWindupActive(p1) then
		return false
	end

	if (not p2 or not p2.image) and not p2 or not p3 then
		return false
	end

	v10 = p1._pendingDuelistHit or {}
	v14 = 0.82 + 0.18 * (1 - math.abs(0.5 - math.max(0, math.min(1, (v10.windupHoldT or 0) / math.max(0.001, v10.windupHoldDur or 0.34))) * 3 % 1) * 2)
	v15, v16, v17, v18 = p3:getViewport()
	v19 = v9:getWidth()
	v20 = v9:getHeight()

	if getVoltSawShader() then
		v22, v23 = love.graphics.getBlendMode()

		love.graphics.setShader(v21)
		v21:send("u_frameUV", {
			v19 > 0 and v15 / v19 or 0,
			v20 > 0 and v16 / v20 or 0,
			v19 > 0 and v17 / v19 or 0,
			v20 > 0 and v18 / v20 or 0
		})
		v21:send("u_framePx", {
			math.max(1, v17),
			math.max(1, v18)
		})
		v21:send("u_u", v13)
		v21:send("u_alpha", v14)
		love.graphics.setBlendMode("add", "alphamultiply")
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(v9, p3, p4, p5, 0, p6, p7, p8 or 0, p9 or 0)
		love.graphics.setBlendMode(v22, v23)
		love.graphics.setShader()
	end

	v25 = math.floor
	v27 = math.abs
	v29 = p6 or 1
	v25 = p4 + (12 - (p8 or 0)) * (p6 or 1)
	v26 = p5 + (13 - (p9 or 0)) * (p7 or 1)
	v27, v28 = love.graphics.getBlendMode()
	v29 = love.graphics.getLineWidth()

	love.graphics.setBlendMode("add", "alphamultiply")
	love.graphics.setLineWidth(math.max(1, math.max(1, v25(v27(v29) + 0.5))))

	v30 = math.floor(v13 * 24) % 2 == 0 and 1 or 0.72

	for v35 = 1, #{
		{
			0,
			0,
			1
		},
		{
			-1,
			1,
			0
		},
		{
			1,
			1,
			0
		},
		{
			0,
			2,
			1
		},
		{
			-2,
			2,
			0
		},
		{
			2,
			3,
			0
		},
		{
			1,
			4,
			1
		}
	} do
		if v31[v35][3] ~= 1 then
			love.graphics.setColor(0.969, 0.969, 0.341, v14 * v30)
		else
			love.graphics.setColor(1, 1, 1, v14 * v30)
		end

		love.graphics.rectangle("fill", math.floor(v25 + v36[1] * v22 + 0.5), math.floor(v26 + v36[2] * v22 + 0.5), v22, v22)
	end

	love.graphics.setLineWidth(v29)
	love.graphics.setBlendMode(v27, v28)
	love.graphics.setColor(1, 1, 1, 1)

	return true
end

__slotPassiveSkillBar = function(p1)
	return require("src.game.unit_abilities").passive_bar(p1)
end

local drawRectBar = function(p1, p2, p3, p4)
	local v4, v5, v6, v10, v11, v12
	v4 = barWidth

	love.graphics.setColor(0.133, 0.133, 0.133, 0.6)
	love.graphics.rectangle("fill", math.floor(p1 + 0.5), math.floor(p2 + 0.5), v4, barHeight)

	v6 = math.max(0, math.floor(v4 * math.max(0, math.min(1, p3)) + 0.5))

	if not p4 or not p4.passive then
		love.graphics.setColor(0.353, 0.655, 0.89, 1)
	else
		love.graphics.setColor(0.89, 0.776, 0.353, 1)
	end

	if not p4 or not p4.quarters then
		love.graphics.rectangle("fill", p1 + barInset, p2 + barInset, math.max(0, v6 - barInset * 2), v5 - barInset * 2)
	else
		for v10 = 0, 3 do
			if (v10 == 0 and barInset or math.floor(v4 * v10 / 4 + 0.5) + 1) < math.min(v4 - barInset, math.floor(v4 * (v10 + 1) / 4 + 0.5), v6) then
				love.graphics.rectangle("fill", p1 + v11, p2 + barInset, v12 - v11, v5 - barInset * 2)
			end
		end
	end

	love.graphics.setColor(1, 1, 1, 1)
end

local function drawStoneScene  (p1, p2, p3, p4, p5, p6, p7, p8)
	local v8, v9, v10, v11, v14, unit, v16, unit2
	local v20, v21, v22, v23, v24, v25, v26, v27
	local v28, v29, v30, v31, v32, v33, v34, v35
	local v36, v37, v38, v39, v40, v41, v42, v43
	local v44, v45, v46, v47, v48, v49, v51, v52
	local v53, v54
	v8 = p1 and p1._stoneMode or false

	if p6 or v8 then
		return
	end

	v9 = p4 and p4.units and p4.units.MiniArcherMan
	v10 = nil
	v10 = v9 and (v9.frameW or 0) > 0 and p5 / (v9.frameW or 32) or p5 / 32

	if not p6 and p3 and p3.projectiles and p4 and p4.projectiles then
		for v14, unit in ipairs(p3.projectiles) do
			v16 = unit.renderAboveOwner == true

			if (p8 and unit == p8 and unit._spellEcho and unit._spellEchoDrawing or not p8 and not (not unit._spearCycloneDeflect and (unit.bloodMoonSlash == true or unit.grenadierBomb == true or unit.cleansingWave == true or unit.plainsHorse == true or unit.asset == "DunefangProjectile" or unit.ferretCourier == true or unit.razorscaleBlade == true or unit.starPriestessHammer == true)) and not unit._spellEcho) and (unit.spawnDelay or 0) <= 0 and v16 == (p7 == true) and unit.alive and (unit.kind == "arrow" or unit.kind == "projectile" or unit.kind == "stinger_needle") then
				if unit._spearCycloneDeflect then
					require("src.ui.effects").spear_cyclone.drawDeflected(unit, p4, p5)
				elseif unit.flameDescent then
					require("src.ui.effects").flame_descent.drawProjectile(unit)
				elseif unit.starlightTheftProjectile and require("src.ui.effects").starlight_paladin.drawProjectile(unit, p4, p5) then
					-- Nothing
				elseif unit.starPriestessHammer and require("src.ui.effects").star_priestess.drawProjectile(unit, p4, p5) then
					-- Nothing
				elseif unit.asset == "CosmicSovereignProjectile" and require("src.ui.effects").cosmic_sovereign.drawProjectile(unit, p4, p5) then
					-- Nothing
				elseif unit.ferretCourier then
					__slotDrawFerretCourier(unit, p4, p5, p1.battle and p1.battle.shadow or {})
				elseif require("src.ui.effects").basilisk.hidesLaser(unit) then
					-- Nothing
				elseif unit.asset == "ObserverLaser" then
					unit2, v20 = love.graphics.getBlendMode()

					love.graphics.setBlendMode("alpha")

					v21 = unit.rot or 0
					v23 = unit.startX or unit.x
					v24 = unit.startY or unit.y
					v25, v26 = nil
					v27 = 28 * (unit.scale or p5 / 32)

					if unit.state == "dying" then
						v28 = math.max(0, math.min(1, (unit.laserShrinkT or 0) / (unit.laserShrinkDur or 0.16)))
						v31 = (unit.hitX or unit.x) - v23
						v32 = (unit.hitY or unit.y) - v24

						if v27 < math.sqrt(v31 * v31 + v32 * v32) and v33 > 1e-05 then
							v23 = v29 - v31 / v33 * v27
							v24 = v30 - v32 / v33 * v27
						end

						v23 = v23 + (v29 - v23) * v28
						v24 = v24 + (v30 - v24) * v28
						v26 = v30
						v25 = v29
					elseif unit.anchoredLaser then
						v28 = unit.x - v23
						v29 = unit.y - v24

						if v27 < math.sqrt(v28 * v28 + v29 * v29) and v30 > 1e-05 then
							v23 = v25 - v28 / v30 * v27
							v24 = v26 - v29 / v30 * v27
						end
					else
						v28 = 44 * v22
						v25 = unit.x + math.cos(v21) * v28
						v26 = unit.y + math.sin(v21) * v28
						v24 = unit.y
						v23 = unit.x
					end

					if unit.laserColor then
						love.graphics.setColor(v28[1] or 1, v28[2] or 1, v28[3] or 1, v28[4] or 1)
					else
						love.graphics.setColor(0.815686, 0.062745, 0, 1)
					end

					v30 = math.max(1, math.floor((unit.laserThickness or 1.2) * v22 + 0.5))
					v31 = math.floor(v23 + 0.5)
					v32 = math.floor(v24 + 0.5)
					v33 = math.floor(v25 + 0.5)
					v34 = math.floor(v26 + 0.5)

					if unit.laserStyle == "beholder" or unit.laserStyle == "observer" then
						v35 = v33 - v31
						v36 = v34 - v32

						if math.sqrt(v35 * v35 + v36 * v36) > 0.01 then
							v38 = -v36 / v37
							v39 = v35 / v37

							v40 = function(p1, p2, p3, p4, p5)
								local v5, v6, v7, v8, v9, v10, v11
								v5 = math.max(0.5, p1 * 0.16)
								v6 = p1 * 0.5
								v7 = math.max(0.5, v6 * 0.72)
								v8 = v31 + v35 * 0.14
								v9 = v32 + v36 * 0.14
								v10 = v31 + v35 * 0.86
								v11 = v32 + v36 * 0.86

								love.graphics.setColor(p2, p3, p4, p5)
								love.graphics.polygon("fill", v31 + v38 * v5, v32 + v39 * v5, v8 + v38 * v6, v9 + v39 * v6, v10 + v38 * v7, v11 + v39 * v7, v33 + v38 * v5, v34 + v39 * v5, v33 - v38 * v5, v34 - v39 * v5, v10 - v38 * v7, v11 - v39 * v7, v8 - v38 * v6, v9 - v39 * v6, v31 - v38 * v5, v32 - v39 * v5)
							end

							v41 = v28 and v28[1] or 0.815686
							v42 = v28 and v28[2] or 0.062745
							v43 = v28 and v28[3] or 0
							v44 = unit.laserStyle == "beholder"

							v40(v30 + (v44 and 4 or 2), unit.laserOuterColor and v47[1] or v41 * 0.42, v47 and v47[2] or v42 * 0.35, v47 and v47[3] or v43 * 0.35, v47 and v47[4] or (v44 and 0.42 or 0.34))
							v40(v30, v41, v42, v43, 0.98)

							v52 = love.graphics.getLineWidth()
							v53 = love.graphics.getLineStyle()

							love.graphics.setLineStyle("rough")
							love.graphics.setLineWidth(math.max(1, math.floor(v30 * 0.32 + 0.5)))

							if unit.laserCoreColor then
								love.graphics.setColor(v54[1] or 1, v54[2] or 0.96, v54[3] or 0.42, v54[4] or 0.95)
							else
								love.graphics.setColor(1, 0.38, 0.16, 0.95)
							end

							love.graphics.line(v31, v32, v33, v34)
							love.graphics.setLineWidth(v52)
							love.graphics.setLineStyle(v53)
						end
					else
						v37 = v31 < v33 and 1 or -1
						v38 = v32 < v34 and 1 or -1
						v39 = math.abs(v33 - v31) - math.abs(v34 - v32)

						while true do
							love.graphics.rectangle("fill", v31, v32 - math.floor(v30 / 2), v30, v30)

							if v31 == v33 and v32 == v34 then
								break
							end

							if v39 * 2 > -v36 then
								v39 = v39 - v36
								v31 = v31 + v37
							end

							if v40 < v35 then
								v39 = v39 + v35
								v32 = v32 + v38
							end
						end
					end

					love.graphics.setBlendMode(unit2, v20)
					love.graphics.setColor(1, 1, 1, 1)
				elseif unit.kind == "stinger_needle" then
					unit2, v20 = love.graphics.getBlendMode()

					love.graphics.setBlendMode("alpha")

					v22 = unit.rot or 0
					v23 = math.max(7, math.floor((unit.scale or v10 or 1) * 7 + 0.5))
					v24 = math.max(1, math.floor((unit.scale or v10 or 1) * 1.2 + 0.5))
					v25 = math.floor((unit.x or 0) + 0.5)
					v26 = math.floor((unit.y or 0) + 0.5)
					v27 = math.cos(v22)
					v28 = math.sin(v22)
					v29 = -v28
					v30 = v27
					v31 = v25 + v27 * v23 * 0.55
					v32 = v26 + v28 * v23 * 0.55
					v33 = v25 - v27 * v23 * 0.45
					v34 = v26 - v28 * v23 * 0.45

					love.graphics.setColor(0.22, 0.42, 0.16, unit.alpha or 1)
					love.graphics.polygon("fill", v31, v32, v33 + v29 * v24, v34 + v30 * v24, v33 - v29 * v24, v34 - v30 * v24)
					love.graphics.setLineWidth(math.max(1, v24))
					love.graphics.setColor(0.86, 0.88, 0.83, unit.alpha or 1)
					love.graphics.line(v33, v34, v31 - v27 * 2, v32 - v28 * 2)
					love.graphics.setLineWidth(love.graphics.getLineWidth())
					love.graphics.setBlendMode(unit2, v20)
					love.graphics.setColor(1, 1, 1, 1)
				else
					unit2 = unit.asset and p4.projectiles[unit.asset] or p4.projectiles.HumanArrow

					if unit2 and unit2.quads and unit2.quads[((unit.frame or 1) - 1) % (unit.animFrames or unit2 and unit2.frames or 1) + 1] then
						v23 = unit.scale or v10 or 1
						v24 = v23 * (unit.visualScaleMul or 1)
						v25 = v23 * (unit.visualScaleMul or 1)

						if unit.flipX == true then
							v24 = -math.abs(v24)
						end

						if unit.flipY == true then
							v25 = -math.abs(v25)
						end

						v27, v28 = nil

						if unit2 and unit2.bounds and unit2.bounds[v21] then
							v27 = v26.x + v26.w / 2
							v28 = v26.y + v26.h / 2
						else
							v27 = (unit2 and unit2.frameW or 16) / 2
							v28 = (unit2 and unit2.frameH or 16) / 2
						end

						v30 = 0

						if unit.lizardHunterMarshEmpowered == true and unit2 and unit2.image then
							v32 = math.sin
							v32, v33 = love.graphics.getBlendMode()

							love.graphics.setBlendMode("add")
							love.graphics.setColor(1, 0.06, 0.025, 0.38 + (0.5 + 0.5 * v32((love.timer and love.timer.getTime and love.timer.getTime() or 0) * 22 + (unit.x or 0) * 0.07)) * 0.24)
							drawJudgement(unit2.image, v22, math.floor((unit.x or 0) + 0.5), math.floor((unit.y or 0) + 0.5), v24 * 1.45, v25 * 1.45, unit.rot or 0, nil, p3, v27, v28)

							v34 = unit.rot or 0
							v37 = -math.sin(v34)
							v38 = math.cos(v34)
							v39 = math.max(1, math.floor(math.abs(v23) + 0.5))

							for v43 = 1, 3 do
								v45 = (3 + v43 * 3 + (v31 * (7 + v43) + v43 * 0.37) % 1 * 3) * math.abs(v23)
								v46 = math.sin(v31 * 13 + v43 * 2.4) * v39 * 1.5
								v47 = math.floor((unit.x or 0) - v35 * v45 + v37 * v46 + 0.5)
								v48 = math.floor((unit.y or 0) - v36 * v45 + v38 * v46 + 0.5)

								love.graphics.setColor(1, 0.14 + v43 * 0.07, 0.06, (0.78 - v43 * 0.12) * (0.65 + v30 * 0.35))
								love.graphics.rectangle("fill", v47 - v39, v48, v39 * 3, v39)
								love.graphics.rectangle("fill", v47, v48 - v39, v39, v39 * 3)
							end

							love.graphics.setBlendMode(v32, v33)
						end

						if unit.crescentRaiderDeflected == true and unit2 and unit2.image then
							v34 = (love.timer and love.timer.getTime and love.timer.getTime() or 0) * 24
							v33, v34 = love.graphics.getBlendMode()

							love.graphics.setBlendMode("add")
							love.graphics.setColor(0.18, 0.85, 1, 0.45 + (0.5 + 0.5 * math.sin(v34 + (unit.x or 0) * 0.09)) * 0.3)
							drawJudgement(unit2.image, v22, math.floor((unit.x or 0) + 0.5), math.floor((unit.y or 0) + 0.5), v24 * 1.4, v25 * 1.4, unit.rot or 0, nil, p3, v27, v28)

							v35 = unit.rot or 0
							v38 = -math.sin(v35)
							v39 = math.cos(v35)
							v40 = math.max(1, math.floor(math.abs(v23) + 0.5))

							for v44 = 1, 4 do
								v46 = (4 + v44 * 3.5 + (v31 * (9 + v44 * 1.5) + v44 * 0.28) % 1 * 4) * math.abs(v23)
								v47 = math.sin(v31 * 16 + v44 * 2.1) * v40 * 1.8
								v48 = math.floor((unit.x or 0) - v36 * v46 + v38 * v47 + 0.5)
								v49 = math.floor((unit.y or 0) - v37 * v46 + v39 * v47 + 0.5)
								v51 = v44 % 2 == 0 and {
									1,
									0.88,
									0.35
								} or {
									0.2,
									0.88,
									1
								}

								love.graphics.setColor(v51[1], v51[2], v51[3], (0.85 - v44 * 0.16) * (0.7 + v32 * 0.3))
								love.graphics.rectangle("fill", v48 - v40, v49, v40 * 3, v40)
								love.graphics.rectangle("fill", v48, v49 - v40, v40, v40 * 3)
							end

							love.graphics.setBlendMode(v33, v34)
						end

						if unit.asset == "ShadowSorcererAttack2" and unit.state ~= "dying" then
							v31, v32 = love.graphics.getBlendMode()

							love.graphics.setBlendMode("add")
							love.graphics.setColor(0.451, 0.063, 0.678, 0.8)

							v33 = 1.4

							if unit2 and unit2.image then
								drawJudgement(unit2.image, v22, math.floor(unit.x + 0.5), math.floor(unit.y + 0.5), v24 * v33, v25 * v33, unit.rot or 0, nil, p3, v27, v28)
							end

							love.graphics.setBlendMode(v31, v32)
						end

						if unit.plainsHorse and unit2 and unit2.image then
							if not unit2.plainsHorseShadowUnit then
								unit2.plainsHorseShadowUnit = {
									image = unit2.image,
									frameW = unit2.frameW,
									frameH = unit2.frameH,
									shadowBaseWidth = unit2.bounds and unit2.bounds[1] and unit2.bounds[1].w
								}
							end

							shadowParams(unit2.plainsHorseShadowUnit, math.abs(v23), unit.x, unit.groundLockedY or unit.y, false, unit.alpha or 1, p1 and p1.battle and p1.battle.shadow)
						end

						v31 = unit.x
						v32 = unit.y

						if unit.opaqueBottomAnchor then
							v35 = unit.rot or 0
							v32 = (unit.groundLockedY or unit.y) - (math.abs(math.sin(v35)) * (v26 and v26.w or unit2 and unit2.frameW or 16) * math.abs(v24) * 0.5 + math.abs(math.cos(v35)) * (v26 and v26.h or unit2 and unit2.frameH or 16) * math.abs(v25) * 0.5)

							if v26 and unit2.floorRow and unit2.floorRow[v21] then
								v32 = (unit.groundLockedY or unit.y) - (v39 - (v26.y + v26.h * 0.5)) * math.abs(v25)
							end
						end

						if p1 and p1.battle and p1.battle.warlordEffectOffset and unit.asset == "WarlordAttackEffect" then
							v31 = v31 + (v33.x or 0)
							v32 = v32 + (v33.y or 0)
						end

						if v29 then
							love.graphics.setColor(1, 0.24 + v30 * 0.2, 0.18 + v30 * 0.1, unit.alpha or 1)
						elseif unit.shatterCannon then
							require("src.ui.effects").shatter_cannon.drawProjectile(unit)
							love.graphics.setColor(1, 1, 1, unit.alpha or 1)
						elseif unit.suppressiveRound then
							require("src.ui.effects").suppressive_round.drawTrail(unit)

							v33 = 0.15 + 0.65 * (0.5 + 0.5 * math.sin((unit.suppressiveAge or 0) * math.pi * 16))

							love.graphics.setColor(1, v33, v33, unit.alpha or 1)
						elseif unit.timedKeg and unit.state == "attached" then
							v33 = require("src.game.projectiles").timed_keg.blink(unit)

							love.graphics.setColor(1, 1 - v33 * 0.8, 1 - v33 * 0.9, 1 - v33 * 0.35)
						else
							love.graphics.setColor(1, 1, 1, unit.alpha or 1)
						end

						if unit2 and unit2.image then
							v33 = unit.plainsHorse and require("src.ui.effects").call_of_the_plains.horseImage(unit2, unit.horseCoat or unit.alternateHorseCoat) or unit.shadowTier and require("src.ui.effects").shadow_minion.projectileImage(unit.asset, unit.shadowTier, unit2) or unit2.image
							v35, v36, v37, v38 = nil

							if unit.razorscaleBlade == true and unit.razorscaleState == "grounded" then
								v39, v36, v37, v38 = love.graphics.getScissor()
								v39 = v39 or math.floor(p2.x + 0.5)
								v40 = v36 or math.floor(p2.y + 0.5)

								love.graphics.setScissor(v39, v40, math.max(0, (v35 and v35 + v37 or math.floor(p2.x + p2.w + 0.5)) - v39), math.max(0, math.min(v36 and v36 + v38 or math.floor(p2.y + p2.h + 0.5), math.floor((unit.groundY or unit.y or 0) + 0.5)) - v40))
							end

							if unit.asset == "CupidArrow" or unit.asset == "SharpshooterArrow" or unit.asset == "BoneMageProjectile" or unit.asset == "BoneMageProjectileGone" or unit.asset == "AbyssMageProjectile" or unit.asset == "AbyssMageProjectileGone" or unit.asset == "ArchmageProjectile" or unit.asset == "ArchmageProjectileGone" or unit.asset == "WarlockProjectile" or unit.asset == "WarlockProjectileGone" or unit.asset == "ForbiddenMageProjectile" or unit.asset == "ForbiddenMageProjectileGone" or unit.asset == "DivinerProjectile" or unit.asset == "DivinerProjectileGone" or unit.asset == "LichProjectile" or unit.asset == "LichProjectileGone" or unit.asset == "LichLordProjectile" or unit.asset == "LichLordProjectileGone" or unit.asset == "OracleProjectile" or unit.asset == "OracleProjectileGone" or unit.asset == "DarkMageProjectile" then
								require("src.ui.effects").native_projectile.draw(unit, unit2, v33, v24, v25, drawJudgement, p3)
							elseif unit.exactSpritePosition or unit.cleansingWave or unit.asset == "CannoneerProjectile" or unit.asset == "CannoneerProjectileGone" or unit.asset == "ArcanistProjectile" or unit.asset == "CrystalMageProjectile" or unit.asset == "UndineProjectile" or unit.asset == "FlamecallerProjectile" or unit.asset == "FlamecallerProjectileGone" then
								if unit.waveLook and require("src.ui.effects").cleansing_wave then
									v39.drawBehind(unit, unit2, v31, v32)
								end

								if not v39 or not v39.drawBody(unit, unit2, v31, v32, v24, v25, v27, v28) then
									drawJudgement(v33, v22, v31, v32, v24, v25, unit.rot or 0, nil, p3, v27, v28)
								end

								if v39 then
									v39.drawOver(unit, unit2, v31, v32)
								end
							else
								drawJudgement(v33, v22, math.floor(v31 + 0.5), math.floor(v32 + 0.5), v24, v25, unit.rot or 0, nil, p3, v27, v28)
							end

							if v34 then
								if not v35 then
									love.graphics.setScissor()
								else
									love.graphics.setScissor(v35, v36, v37, v38)
								end
							end
						end

						love.graphics.setColor(1, 1, 1, 1)
					end
				end
			end
		end
	end

	if not p8 and p3 and require("src.ui.effects").spell_echo.any(p3.projectiles) then
		require("src.ui.effects").spell_echo.layer(p3.projectiles, function (p1)
			drawStoneScene(p1, p2, p3, p4, p5, p6, p7, p1)
		end)
	end

	if p8 then
		return
	end

	if p7 then
		return
	end

	if not p6 and p3 and p3.vfx then
		v11 = math.max(1, math.floor(p5 / 32 + 0.5))
		v14 = 5 * v11
		unit = 1 * v11

		for unit2, v20 in ipairs(p3.vfx) do
			if v20.kind == "precisemark_travel" and math.max(0, math.min(1, (v20.t or 0) / math.max(v20.dur or 0.22, 0.0001))) < 0.9 then
				v25 = v20.sx or 0
				v25 = v20.ty or 0
				v26 = v20.sy or 0
				v25 = math.max(unit, math.floor((v20.tw or p5) + 0.5))
				v26 = math.max(unit, math.floor((v20.th or p5) + 0.5))
				v27 = math.floor((v20.sx or 0) + ((v20.tx or 0) - v25) * v21 - v25 / 2 + 0.5)
				v28 = math.floor((v20.sy or 0) + (v25 - v26) * v21 - v26 / 2 + 0.5)
				v29 = v27 + v25 - unit
				v30 = v28 + v26 - unit

				love.graphics.setColor(0.65490196, 0.27843137, 0.24705882, 1)
				love.graphics.rectangle("fill", v27, v28, v14, unit)
				love.graphics.rectangle("fill", v27, v28, unit, v14)
				love.graphics.rectangle("fill", v27 + v25 - v14, v28, v14, unit)
				love.graphics.rectangle("fill", v29, v28, unit, v14)
				love.graphics.rectangle("fill", v27, v30, v14, unit)
				love.graphics.rectangle("fill", v27, v28 + v26 - v14, unit, v14)
				love.graphics.rectangle("fill", v27 + v25 - v14, v30, v14, unit)
				love.graphics.rectangle("fill", v29, v28 + v26 - v14, unit, v14)
				love.graphics.setColor(1, 1, 1, 1)
			end
		end
	end

	drawStoneScene(p1, p2, p3, p4, p5, p6, true)
end

local vfxProgress = function(p1)
	local v2, v3, v4, v5, v6, v7, v8
	if not p1 then
		return
	end

	v3 = 0.72 * (1 - math.max(0, (math.max(0, math.min(1, (p1.t or 0) / math.max(0.001, p1.dur or 1.2))) - 0.7) / 0.3))
	v4 = math.floor((p1.x or 0) + 0.5)
	v5 = math.floor((p1.y or 0) + 0.5)
	v6 = math.max(8, p1.rx or 20)
	v7 = math.max(3, p1.ry or 7)
	v8 = 1 + math.sin(v2 * math.pi * 4) * 0.06

	love.graphics.setBlendMode("add")
	love.graphics.setColor(0.5, 0.16, 1, v3 * 0.22)
	love.graphics.ellipse("fill", v4, v5, v6 * v8, v7 * v8, 32)
	love.graphics.setLineWidth(2)
	love.graphics.setColor(0.78, 0.45, 1, v3)
	love.graphics.ellipse("line", v4, v5, v6 * v8, v7 * v8, 32)
	love.graphics.setLineWidth(1)
	love.graphics.setColor(0.96, 0.82, 1, v3 * 0.5)
	love.graphics.ellipse("line", v4, v5, math.max(1, v6 * 0.72 * v8), math.max(1, v7 * 0.72 * v8), 32)
	love.graphics.setLineWidth(love.graphics.getLineWidth() or 1)
	love.graphics.setBlendMode(love.graphics.getBlendMode())
	love.graphics.setColor(1, 1, 1, 1)
end

_G.__slotDrawBindingCircleRingsBehindUnits = function(p1)
	local v4, v5
	if not p1 or not p1.vfx or #p1.vfx <= 0 then
		return
	end

	for v4, v5 in ipairs(p1.vfx) do
		if v5.kind == "binding_circle_ring" then
			vfxProgress(v5)
		end
	end
end

local function drawVfxLayer  (p1, p2, p3, p4, p5, p6, p7, p8)
	local v11, unit, unit2, v14, v15, v16, unit3, unit4
	local unit5, v20, unit6, v22, v23, v24, v25, v26
	local v27, v28, v29, v30, v31, v32, v33, v34
	local v35, v36, v37, v38, v40, v41, v42, v43
	local v44, v45, v46, v49, v50, v51, v52
	if p7 then
		return
	end

	if not p3 or not p3.vfx or #p3.vfx <= 0 then
		return
	end

	for v11, unit in ipairs(p3.vfx) do
		if not p8 or unit == p8 then
			if not p8 and unit._spellEcho then
				-- Nothing
			elseif unit.kind == "skeleton_dragon_soul_backflow" and require("src.ui.effects").skeleton_dragon.hides() then
				-- Nothing
			elseif unit.sprite and unit.kind ~= "flame_eruption" and unit.sprite ~= "WoodWardenAttack" and unit.sprite ~= "EarthCrushProjectile" and unit.sprite ~= "FrostSpike" and unit.sprite ~= "GlacialShatter" and unit.sprite ~= "DownStrikeGround" and unit.sprite ~= "ArcaneCore" and p4 and p4.projectiles and p4.projectiles[unit.sprite] then
				unit2 = p4.projectiles[unit.sprite]

				if unit2.quads and unit2.quads[unit.anim and unit.anim.frame or 1] then
					v20 = unit.scale or 2

					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(unit2.image, v15, math.floor(unit.x + 0.5), math.floor(unit.y + 0.5), 0, (unit.flipX == true or (unit.facing or 1) < 0) and -v20 or v20, v20, unit.originX or (unit2.frameW or 32) / 2, unit.originY or (unit2.frameH or 32) / 2)
				end
			elseif unit.kind == "spellblade_vortex" then
				require("src.ui.effects").spellblade_vortex.draw(unit)
			elseif unit.kind == "howl_roar" then
				require("src.ui.effects").howl_roar.draw(unit)
			elseif unit.kind == "arch_shot" or unit.kind == "arch_rune" then
				require("src.ui.effects").arch_shaman.draw(unit)
			elseif unit.kind == "basilisk_bite" or unit.kind == "basilisk_gaze" then
				require("src.ui.effects").basilisk.draw(unit)
			elseif unit.kind == "spine_carapace" then
				require("src.ui.effects").spine_tyrant.draw(unit)
			elseif unit.kind == "razor_shot" or unit.kind == "razor_rain" then
				require("src.ui.effects").razorscale.draw(unit)
			elseif unit.kind == "dark_slash" or unit.kind == "dark_strike" then
				require("src.ui.effects").dark_lord.draw(unit)
			elseif unit.kind == "shadow_harvest" then
				require("src.ui.effects").shadow_harvest.draw(unit)
			elseif unit.kind == "arcane_collapse" then
				require("src.ui.effects").arcane_collapse.draw(unit)
			elseif unit.kind == "hollow_arrow" then
				require("src.ui.effects").hollow_arrow.draw(unit)
			elseif unit.kind == "chain_snipe" or unit.kind == "chain_snipe_cast" then
				require("src.ui.effects").chain_snipe.draw(unit)
			elseif unit.kind == "rift_arsenal" or unit.kind == "rift_spear" or unit.kind == "rift_arsenal_charge" then
				require("src.ui.effects").rift_arsenal.draw(unit)
			elseif unit.kind == "lance_thrust" then
				require("src.ui.effects").lance_extension.draw(unit)
			elseif unit.kind == "chain_spear" then
				require("src.ui.effects").chain_spear.draw(unit)
			elseif unit.kind == "spectral_rush" then
				require("src.ui.effects").spectral_rush.draw(unit)
			elseif unit.kind == "abyssal_ray" then
				require("src.ui.effects").abyssal_ray.draw(unit)
			elseif unit.kind == "life_siphon" then
				require("src.ui.effects").life_siphon.draw(unit)
			elseif unit.kind == "life_orb" then
				require("src.ui.effects").life_siphon.drawOrb(unit)
			elseif unit.kind == "nightmare_flurry" then
				require("src.ui.effects").nightmare_flurry.draw(unit)
			elseif unit.kind == "moon_bolt" then
				require("src.ui.effects").moon_bolt.draw(unit)
			elseif unit.kind == "white_wave" then
				require("src.ui.effects").white_wave.draw(unit)
			elseif unit.kind == "cleansing_wave" then
				require("src.ui.effects").cleansing_wave.draw(unit)
			elseif unit.kind == "moonlit_memory" then
				require("src.ui.effects").moonlit_memory.draw(unit)
			elseif unit.kind == "spell_echo" then
				require("src.ui.effects").spell_echo.draw(unit)
			elseif unit.kind == "shadow_step" then
				require("src.ui.effects").shadow_step.draw(unit)
			elseif unit.kind == "shrink_ray" then
				require("src.ui.effects").shrink_ray.draw(unit)
			elseif unit.kind == "reapers_dance" then
				require("src.ui.effects").reapers_dance.draw(unit)
			elseif unit.kind == "bramble_prison" then
				require("src.ui.effects").bramble_prison.draw(unit)
			elseif unit.kind == "dimensional_duel" then
				require("src.ui.effects").dimensional_duel.draw(unit)
			elseif unit.kind == "heavens_judgment" then
				require("src.ui.effects").heavens_judgment.draw(unit)
			elseif unit.kind == "rupturing_descent" then
				require("src.ui.effects").rupturing_descent.draw(unit)
			elseif unit.kind == "flash_slash" then
				require("src.ui.effects").flash_slash.draw(unit)
			elseif unit.kind == "guardian_swordfall" or unit.kind == "guardian_sword" then
				require("src.ui.effects").guardian_sword.draw(unit)
			elseif unit.kind == "salvation_arrow" then
				require("src.ui.effects").salvation_arrow.draw(unit)
			elseif unit.kind == "suppressive_launch" or unit.kind == "suppressive_impact" then
				require("src.ui.effects").suppressive_round.draw(unit)
			elseif unit.kind == "combustion_launch" then
				require("src.ui.effects").combustion_blast.drawLaunch(unit)
			elseif unit.kind == "flame_descent_burst" then
				require("src.ui.effects").flame_descent.drawBurst(unit)
			elseif unit.kind == "fire_spirit_burst" then
				require("src.ui.effects").fire_spirit_burst.draw(unit)
			elseif unit.kind == "combustion_burst" then
				require("src.ui.effects").combustion_blast.draw(unit)
			elseif unit.kind == "self_destruct_blast" then
				require("src.ui.effects").self_destruct.drawBlast(unit)
			elseif unit.kind == "imp_explosion" then
				if (_G.Render2 or Render2 or require("src.ui.render2")) and unit2.drawImpExplosion then
					unit2.drawImpExplosion(unit)
				end

				if p3.sandboxMode == true and unit2 and unit2.drawImpExplosionDebug then
					unit2.drawImpExplosionDebug(unit)
				end
			elseif unit.kind == "darkharvest" then
				unit2 = unit.tint or p1 and p1.battle and p1.battle.darkHarvestColor or {
					0.317,
					0.219,
					0.345
				}

				if unit.particles and #unit.particles > 0 then
					for unit3, unit4 in ipairs(unit.particles) do
						if (unit4.age or 0) <= (unit4.life or 0.6) then
							love.graphics.setBlendMode("add")
							love.graphics.setColor(unit2[1] or 0.7, unit2[2] or 0.4, unit2[3] or 1, 0.8 * (1 - math.max(0, math.min(1, unit5 / v20))))

							v23 = math.max(2, unit4.size or 1)

							love.graphics.rectangle("fill", math.floor((unit4.x or 0) - v23 / 2 + 0.5), math.floor((unit4.y or 0) - v23 / 2 + 0.5), v23, v23)
							love.graphics.setBlendMode("alpha")
						end
					end

					love.graphics.setColor(1, 1, 1, 1)
				end
			elseif unit.kind == "relentless_burst" then
				v14 = 1 - math.max(0, math.min(1, (unit.t or 0) / (unit.dur or 0.15)))
				v15 = unit.stacks or 1
				v16 = math.floor(unit.x + 0.5)
				unit3 = math.floor(unit.y + 0.5)
				unit4 = nil

				if unit.side ~= "ally" then
					if p4 and p4.units and unit.skin then
						unit4 = p4.units[unit.skin]
					end
				else
					unit4 = miniUnitSprite(p4, unit.sym, unit.rank, unit.subclass)
				end

				if unit4 and unit4.bounds and unit4.bounds.idle and unit4.bounds.idle[1] then
					v22 = (unit.side == "ally" and p5 or p6) / (unit4.frameW or 32)
					v16 = v16 + (unit5.x + unit5.w * 0.5 - unit4.frameW * 0.5) * v22
					unit3 = unit3 + (unit5.y + unit5.h * 0.5 - unit4.frameH * 0.5) * v22
				end

				unit5 = love.graphics.getBlendMode()

				love.graphics.setBlendMode("add")
				love.graphics.setLineWidth(1)

				for v24 = 1, 1 + math.floor(v15 / 3) do
					v25 = (v24 * 2.5 + unit.t * 15) % (math.pi * 2)
					v27 = (6 + v15 * 0.5) * (0.5 + unit2 * 0.5) + 4 + v15 * 0.3

					love.graphics.setColor(1, v15 >= 7 and 0.8 or 0.4, v15 >= 7 and 0.4 or 0.1, v14 * 0.9)
					love.graphics.line(v16 + math.cos(v25) * v26, unit3 + math.sin(v25) * v26, v16 + math.cos(v25) * v27, unit3 + math.sin(v25) * v27)
				end

				for v25 = 1, 3 + math.floor(v15 / 2) do
					v26 = v25 / unit6 * math.pi * 2 + unit.t * 5
					v27 = (8 + v15 * 1.2) * unit2 * 3

					love.graphics.setColor(1, 0.8, 0.2, v14)

					v30 = v25 % 2 == 0 and 2 or 3

					love.graphics.rectangle("fill", math.floor(v16 + math.cos(v26) * v27 - v30 / 2), math.floor(unit3 + math.sin(v26) * v27 - v30 / 2), v30, v30)
				end

				if v15 >= 5 then
					v22 = math.max(3, math.floor((6 + v15 * 0.6) * (1 - unit2) + 0.5))

					love.graphics.setColor(1, 0.4, 0, v14 * 0.45)
					love.graphics.rectangle("fill", math.floor(v16 - v22 / 2), math.floor(unit3 - v22 / 2), v22, v22)
				end

				love.graphics.setBlendMode(unit5)
				love.graphics.setColor(1, 1, 1, 1)
			elseif unit.kind == "arch_shaman_splash" then
				require("src.ui.effects").arch_shaman.drawSplash(unit)
			elseif unit.kind == "binding_circle_ring" then
				-- Nothing
			elseif unit.kind == "brace_impact" then
				v14 = 1 - math.max(0, math.min(1, (unit.t or 0) / (unit.dur or 0.4)))
				v15 = (unit.scale or 1.1) * (1 + unit2 * 0.5)
				v16 = math.floor(unit.x + 0.5)
				unit3 = math.floor(unit.y + 0.5)

				if unit.target and unit.target.alive then
					unit5 = nil

					if unit.target.side == "ally" then
						unit5 = miniUnitSprite(p4, unit4.sym, unit4.rank, unit4.subclass or unit4.subclassName or unit4.subclassKey)
					elseif p4 and p4.units and unit4.skin then
						unit5 = p4.units[unit4.skin]
					end

					if unit5 and unit5.bounds and unit5.bounds.idle and unit5.bounds.idle[1] then
						v22 = (unit4.side == "ally" and p5 or p6) / (unit5.frameW or 32)
						v16 = v16 + (v20.x + v20.w * 0.5 - unit5.frameW * 0.5) * v22
						unit3 = unit3 + (v20.y + v20.h * 0.5 - unit5.frameH * 0.5) * v22
					end
				end

				unit4 = love.graphics.getBlendMode()

				love.graphics.setBlendMode("add")
				love.graphics.setColor(1, 1, 1, v14 * 0.8)
				love.graphics.circle("fill", v16, unit3, 8 * v15)
				love.graphics.setColor(0.8, 0.9, 1, v14 * 0.6)
				love.graphics.setLineWidth(2)

				v23 = v16

				love.graphics.circle("line", v23, unit3, 12 * v15 * (0.5 + unit2 * 0.5))
				love.graphics.setLineWidth(love.graphics.getLineWidth())

				for v23 = 0, 3 do
					v24 = v23 / 4 * math.pi * 2 + unit2 * 0.5
					v25 = 16 * v15 * (1 - unit2 * 0.5)

					love.graphics.line(v16 + math.cos(v24) * v25 * 0.2, unit3 + math.sin(v24) * v25 * 0.2, v16 + math.cos(v24) * v25, unit3 + math.sin(v24) * v25)
				end

				love.graphics.setBlendMode(unit4)
				love.graphics.setColor(1, 1, 1, 1)
			elseif unit.kind == "bash_impact" then
				v14 = 1 - math.max(0, math.min(1, (unit.t or 0) / (unit.dur or 0.3)))
				v15 = math.floor(unit.x + 0.5)
				v16 = math.floor(unit.y + 0.5)
				unit3 = nil

				if p4 and p4.units and unit.skin then
					unit3 = p4.units[unit.skin]
				end

				if unit3 and unit3.bounds and unit3.bounds.idle and unit3.bounds.idle[1] then
					unit6 = (unit.side == "ally" and p5 or p6) / (unit3.frameW or 32)
					v15 = v15 + (unit4.x + unit4.w * 0.5 - unit3.frameW * 0.5) * unit6
					v16 = v16 + (unit4.y + unit4.h * 0.5 - unit3.frameH * 0.5) * unit6
				end

				unit4 = love.graphics.getBlendMode()

				love.graphics.setBlendMode("add")

				unit5 = math.max(4, math.floor(12 * (1 - unit2) + 0.5))

				love.graphics.setColor(1, 1, 1, v14 * 0.8)

				v23 = math.floor(v15 - unit5 / 2)

				love.graphics.rectangle("fill", v23, math.floor(v16 - unit5 / 2), unit5, unit5)

				for v23 = 1, 4 do
					v24 = v23 / 4 * math.pi * 2 + unit2 * 2
					v25 = 12 * unit2

					love.graphics.setColor(1, 0.8, 0.2, v14)

					v26 = 2

					love.graphics.rectangle("fill", math.floor(v15 + math.cos(v24) * v25 - v26 / 2), math.floor(v16 + math.sin(v24) * v25 - v26 / 2), v26, v26)
				end

				love.graphics.setBlendMode(unit4)
				love.graphics.setColor(1, 1, 1, 1)
			elseif unit.kind == "iron_on" or unit.kind == "iron_off" then
				unit2 = unit.col or {
					0.78,
					0.86,
					1
				}
				v14 = math.max(0, math.min(1, (unit.t or 0) / math.max(0.001, unit.dur or 0.25)))
				v16 = math.max(math.max(1, unit.r0 or 4), unit.r1 or v15 + 12)
				unit3, unit4 = nil

				if unit.kind ~= "iron_on" then
					unit3 = v16 - (v16 - v15) * v14
					unit4 = 0.55 * (1 - v14)
				else
					unit3 = v15 + (v16 - v15) * v14
					unit4 = 0.65 * (1 - v14)
				end

				if (unit4 or 0) > 0.02 and unit.cx and unit.cy then
					love.graphics.setBlendMode("add")
					love.graphics.setColor(unit2[1] or 0.78, unit2[2] or 0.86, unit2[3] or 1, unit4)
					love.graphics.setLineWidth(1)
					love.graphics.circle("line", math.floor(unit.cx + 0.5), math.floor(unit.cy + 0.5), unit3)
					love.graphics.setLineWidth(love.graphics.getLineWidth() or 1)
					love.graphics.setBlendMode("alpha")
					love.graphics.setColor(1, 1, 1, 1)
				end
			elseif unit.kind == "roar_shockwave" then
				unit2 = math.max(0, math.min(1, (unit.t or 0) / math.max(0.001, unit.dur or 0.45)))

				if (0.8 * (1 - unit2 * unit2) or 0) > 0.02 and unit.x and unit.y then
					v15 = math.floor(unit.x + 0.5)
					v16 = math.floor(unit.y + 0.5)
					unit3 = unit.radius or 16
					unit4 = unit.col or {
						1,
						0.9,
						0.3
					}
					unit5 = unit.fillCol or {
						1,
						0.8,
						0.2
					}

					love.graphics.setBlendMode("add")

					if math.min(1, unit2 * 1.5) > 0 and v20 < 1 then
						love.graphics.setLineWidth(3)
						love.graphics.setColor(unit4[1] or 1, unit4[2] or 0.9, unit4[3] or 0.3, v14 * (1 - v20))
						love.graphics.circle("line", v15, v16, v20 * unit3)

						if unit.darkRing then
							love.graphics.setLineWidth(1)
							love.graphics.setColor(0, 0.025, 0.02, v22 * 0.85)
							love.graphics.circle("line", v15, v16, unit6 * 0.68)
							love.graphics.circle("line", v15, v16, unit6 * 1.16)
						end

						love.graphics.setColor(unit5[1] or 1, unit5[2] or 0.8, unit5[3] or 0.2, v22 * 0.16)
						love.graphics.circle("fill", v15, v16, unit6)
					end

					love.graphics.setLineWidth(1)
					love.graphics.setBlendMode("alpha")
					love.graphics.setColor(1, 1, 1, 1)
				end
			elseif unit.kind == "dragonkin_boiling_cast" then
				if (1 - math.max(0, math.min(1, (unit.t or 0) / math.max(0.001, unit.dur or 0.65)))) * 0.75 > 0.02 and unit.x and unit.y then
					v15 = math.floor(unit.x + 0.5)
					v16 = math.floor(unit.y + 0.5)

					love.graphics.setBlendMode("add")

					for v20 = 1, 3 do
						if math.max(0, math.min(1, unit2 * 1.25 - (v20 - 1) * 0.16)) > 0 and unit6 < 1 then
							love.graphics.setColor(0.92, 0.12, 0.025, v14 * (1 - unit6) * (0.9 - v20 * 0.13))
							love.graphics.circle("line", v15, v16, 8 + unit6 * (20 + v20 * 4))
						end
					end

					love.graphics.setColor(1, 0.38, 0.08, v14 * 0.38)
					love.graphics.circle("fill", v15, v16, 5 + unit2 * 7)
					love.graphics.setBlendMode("alpha")
					love.graphics.setColor(1, 1, 1, 1)
				end
			elseif unit.kind == "dragonkin_mud_hit" then
				if (1 - math.max(0, math.min(1, (unit.t or 0) / math.max(0.001, unit.dur or 0.42)))) * 0.9 > 0.02 and unit.x and unit.y then
					love.graphics.setBlendMode("add")
					love.graphics.setColor(1, 0.24, 0.04, v14 * 0.5)

					unit6 = math.floor(unit.y + 0.5)
					v22 = 5 + unit2 * 9

					love.graphics.circle("fill", math.floor(unit.x + 0.5), unit6, v22)

					for unit6, v22 in ipairs({
						{
							-6,
							-3
						},
						{
							-3,
							-7
						},
						{
							2,
							-6
						},
						{
							6,
							-2
						},
						{
							-5,
							3
						},
						{
							4,
							4
						}
					}) do
						v23 = unit2 * (5 + unit6 % 3 * 2)

						love.graphics.setColor(1, 0.45, 0.08, v14 * (0.82 - unit6 * 0.08))
						love.graphics.rectangle("fill", math.floor(v15 + v22[1] * unit2 + (v22[1] >= 0 and v23 or -v23) + 0.5), math.floor(v16 + v22[2] * unit2 - v23 * 0.35 + 0.5), 2, 2)
					end

					love.graphics.setBlendMode("alpha")
					love.graphics.setColor(1, 1, 1, 1)
				end
			elseif unit.kind == "healing_aura_pop" then
				unit2 = math.max(0, math.min(1, (unit.t or 0) / (unit.dur or 0.8)))

				if (unit.t or 0) >= 0 then
					v15 = (unit.drift or 16) * unit2
					v16 = 1 - unit2 * unit2
					unit4 = math.max(1, math.floor((unit.scale or 2) * 1.35))
					unit5 = tonumber(unit.x)
					v20 = tonumber(unit.y)

					if unit.target and unit.target.alive then
						v22 = unit.target.side == "ally"
						v23 = v22 and p5 or p6
						v24 = math.floor(unit6.x + 0.5)
						v25 = nil
						v25 = v22 and math.floor(unit6.y) - math.floor(v23 / 2) or math.floor(unit6.y + 0.5) - math.floor(v23 / 2)
						v26 = nil

						if not v22 then
							if p4 and p4.units and unit6.skin then
								v26 = p4.units[unit6.skin]
							end
						elseif p4 and p4.units then
							if unit6.sym == "W" then
								if (tonumber(unit6.rank or 1) or 1) >= 3 and p4.units.MiniSwordMan03 then
									v26 = p4.units.MiniSwordMan03
								elseif v27 >= 2 and p4.units.MiniSwordMan02 then
									v26 = p4.units.MiniSwordMan02
								else
									v26 = p4.units.MiniSwordMan
								end
							elseif unit6.sym == "A" then
								if (tonumber(unit6.rank or 1) or 1) >= 3 and p4.units.MiniArcherMan03 then
									v26 = p4.units.MiniArcherMan03
								elseif v27 >= 2 and p4.units.MiniArcherMan02 then
									v26 = p4.units.MiniArcherMan02
								else
									v26 = p4.units.MiniArcherMan
								end
							elseif unit6.sym == "S" then
								if (tonumber(unit6.rank or 1) or 1) >= 3 and p4.units.MiniSpearMan03 then
									v26 = p4.units.MiniSpearMan03
								elseif v27 >= 2 and p4.units.MiniSpearMan02 then
									v26 = p4.units.MiniSpearMan02
								else
									v26 = p4.units.MiniSpearMan
								end
							elseif unit6.sym == "M" then
								if (tonumber(unit6.rank or 1) or 1) >= 3 and p4.units["현자 엘프"] then
									v26 = p4.units["현자 엘프"]
								elseif v27 >= 2 and p4.units["주술사"] then
									v26 = p4.units["주술사"]
								else
									v26 = p4.units.MiniMage
								end
							elseif unit6.sym == "H" then
								if (tonumber(unit6.rank or 1) or 1) >= 3 and p4.units.MiniHorseMan03 then
									v26 = p4.units.MiniHorseMan03
								elseif v27 >= 2 and p4.units.MiniHorseMan02 then
									v26 = p4.units.MiniHorseMan02
								else
									v26 = p4.units.MiniHorseMan
								end
							elseif unit6.sym == "D" then
								v27 = tonumber(unit6.rank or 1) or 1
								v26 = (v27 < 3 or not p4.units.WoodWarden or p4.units.WoodWarden) and (v27 < 2 or not p4.units.MiniDuelist02 or p4.units.MiniDuelist02) and p4.units.MiniDuelist
							end

							if unit6.subclass and p4.units[unit6.subclass] then
								v26 = p4.units[unit6.subclass]
							end
						end

						unit5 = v24
						v20 = v25 + (v26 and getHeadOffset(v26, v23) or 0) - (4 + (p1.battle and p1.battle.hpbarGap or 5)) + 8

						if v22 and ((unit6.rank or 1) >= 3 or unit6.subclass == "검황" or unit6.subclass == "암흑장군" or unit6.subclass == "WoodWarden") then
							v20 = v20 - v30
						end

						v32 = tonumber(unit.offsetY)

						if tonumber(unit.offsetX) then
							unit5 = unit5 and unit5 + v31
						end

						if v32 then
							v20 = v20 and v20 + v32
						end
					end

					if unit5 ~= nil and v20 ~= nil then
						drawBlendRect(unit5, v20 - v15, unit4, unit.color, v16)
					end
				end
			elseif unit.kind == "volt_saw_charge" or unit.kind == "overload_discharge_charge" then
				unit3 = math.min
				unit3 = unit.t or 0
				unit3 = unit.kind == "overload_discharge_charge"

				drawSpriteGlow(unit.x or 0, math.floor((p2 and p2.y or 0) + 2), unit.y or 0, 1, v14, math.min(1, 1 - math.max(0, math.max(0, unit3(1, (unit.t or 0) / math.max(0.001, unit.dur or 0.6))) - 0.72) / 0.28) * 0.95)

				v22, v23 = love.graphics.getBlendMode()

				love.graphics.setBlendMode("add", "alphamultiply")

				v24 = math.floor(((unit.phase or 0) + unit3) * 18) % 2 == 0 and 1 or 0.72

				for v29 = 1, #{
					{
						0,
						0,
						0
					},
					{
						-2,
						1,
						0
					},
					{
						2,
						-1,
						1
					},
					{
						-4,
						-1,
						0
					},
					{
						4,
						1,
						0
					},
					{
						-1,
						-3,
						1
					},
					{
						3,
						-3,
						0
					},
					{
						-5,
						3,
						1
					},
					{
						5,
						-2,
						1
					}
				} do
					if v25[v29][3] == 1 then
						if not unit3 then
							love.graphics.setColor(1, 1, 1, v15 * v24)
						else
							love.graphics.setColor(1, 0.96, 0.38, v15 * v24 * 0.42)
						end
					else
						love.graphics.setColor(0.968627, 0.968627, 0.341176, v15 * v24)
					end

					love.graphics.rectangle("fill", math.floor(unit5 + v30[1] + 0.5), math.floor(v20 + v30[2] + 0.5), unit4, unit4)
				end

				love.graphics.setBlendMode(v22, v23)
				love.graphics.setColor(1, 1, 1, 1)
			elseif unit.kind == "down_strike_slash" then
				v16 = 0
				unit3 = math.min
				v15 = math.floor((unit.x or 0) + (unit.vx or 110) * (unit.t or 0) + 0.5)
				v16 = math.floor((unit.y or 0) + 0.5)
				unit3 = unit.facing or 1

				if math.max(0, (1 - math.max(v16, unit3(1, (unit.t or 0) / math.max(0.001, unit.dur or 0.55))))^1.4) > 0.02 then
					love.graphics.push()
					love.graphics.setBlendMode("add")

					unit5 = 1
					v22 = math.pi * 0.3 * unit3
					v25 = -math.sin(v22)
					v26 = math.cos(v22)
					v27 = {
						1,
						0.95,
						0.55
					}
					v28 = {
						0.7,
						0.6,
						0.1
					}
					v29 = {
						0.95,
						0.85,
						0.3
					}

					for v33 = 0, math.max(6, math.floor(18 * (1 - v14 * 0.2) + 0.5)) - 1 do
						v34 = v33 / math.max(1, unit6 - 1)
						v37 = unit4 * (0.25 + 0.75 * (1 - v34)^0.6) * (0.85 + 0.15 * (1 - v34^0.55))
						v38 = math.max(1, math.floor(2 - v34 + 0.5))
						v41 = math.floor(v15 + v23 * v33 + 0.5)
						v42 = math.floor(v16 + v24 * v33 + 0.5)

						for v46 = -v38, v38 do
							v49 = v41 + math.floor(v25 * v46 + 0.5)
							v50 = v42 + math.floor(v26 * v46 + 0.5)
							v51 = nil
							v51 = v46 == 0 and v27 or v46 < 0 and v28 or v29
							v52 = v37 * (v46 == 0 and 1 or 0.72)

							if v46 ~= 0 and v38 >= 2 and math.abs(v46) == v38 and v34 > 0.35 then
								v52 = v52 * 0.85
							end

							if v52 > 0.02 then
								love.graphics.setColor(v51[1], v51[2], v51[3], v52)
								love.graphics.rectangle("fill", v49, v50, unit5, unit5)
							end
						end

						if v33 % 2 == 0 and v37 > 0.05 then
							v43 = 1

							if unit3 < 0 then
								v43 = -1
							end

							love.graphics.setColor(v29[1], v29[2], v29[3], v37 * 0.45)
							love.graphics.rectangle("fill", v41 + math.floor(v25 * v43 + 0.5), v42 + math.floor(v26 * v43 + 0.5), unit5, unit5)
						end

						if v14 < 0.75 and v33 % 4 == 0 and v34 < 0.65 then
							v43 = v41 + math.floor(v25 * -v38 * 0.7 + 0.5)
							v44 = v42 + math.floor(v26 * -v38 * 0.7 + 0.5)

							if unit4 * (0.15 + 0.25 * v36) > 0.02 then
								love.graphics.setColor(v28[1], v28[2], v28[3], v45)
								love.graphics.rectangle("fill", v43, v44, unit5, unit5)
							end
						end
					end

					v30 = unit6 - 1

					love.graphics.setColor(v27[1], v27[2], v27[3], unit4 * 0.92)
					love.graphics.rectangle("fill", math.floor(v15 + v23 * v30 + 0.5), math.floor(v16 + v24 * v30 + 0.5), unit5 * 2, unit5 * 2)

					if v14 < 0.7 and unit4 * (1 - v14) * 0.75 > 0.02 then
						for v40, v41 in ipairs({
							{
								0,
								0
							},
							{
								1,
								-1
							},
							{
								-1,
								-2
							},
							{
								2,
								-2
							},
							{
								-2,
								-1
							},
							{
								1,
								0
							},
							{
								-1,
								-1
							}
						}) do
							v42 = v33 + v41[1] * unit3 + math.floor(v25 * (v40 % 2) + 0.5)
							v43 = v34 + v41[2] + math.floor(v26 * (v40 % 3) + 0.5)

							if v35 * (0.9 - (v40 - 1) * 0.08) > 0.02 then
								v45 = v40 % 2 == 0 and v29 or v27

								love.graphics.setColor(v45[1], v45[2], v45[3], v44)
								love.graphics.rectangle("fill", v42, v43, unit5, unit5)
							end
						end
					end

					love.graphics.setBlendMode("alpha")
					love.graphics.pop()
					love.graphics.setColor(1, 1, 1, 1)
				end
			elseif unit.kind == "crescent_deflect" then
				unit2 = math.max(0, math.min(1, (unit.t or 0) / math.max(0.001, unit.dur or 0.24)))

				if 1 - unit2 * unit2 > 0.02 and unit.x and unit.y then
					v15 = math.floor(unit.x + 0.5)
					v16 = math.floor(unit.y + 0.5)
					unit3 = unit.ang or 0
					unit4 = 2

					love.graphics.push()
					love.graphics.setBlendMode("add")

					unit5 = math.max(1, math.floor(4 * (1 - unit2) + 0.5))
					v20 = (unit5 * 2 + 1) * unit4

					love.graphics.setColor(1, 1, 1, v14 * 0.95)
					love.graphics.rectangle("fill", v15 - unit5 * unit4, v16, v20, unit4)
					love.graphics.rectangle("fill", v15, v16 - unit5 * unit4, unit4, v20)

					unit6 = math.max(1, math.floor(unit5 * 0.7 + 0.5))

					love.graphics.setColor(0.2, 0.88, 1, v14 * 0.85)

					for v25 = -unit6, unit6 do
						if v25 ~= 0 then
							love.graphics.rectangle("fill", v15 + v25 * unit4, v16 + v25 * unit4, unit4, unit4)
							love.graphics.rectangle("fill", v15 + v25 * unit4, v16 - v25 * unit4, unit4, unit4)
						end
					end

					v22 = math.floor(unit2 * 22 + 4 + 0.5)

					if v14 * (1 - unit2) > 0.02 then
						v27 = 0.95

						love.graphics.setColor(0.7, v27, 1, v23 * 0.75)

						for v27 = 0, 7 do
							v28 = unit3 + (v27 - 3.5) * 0.35

							love.graphics.rectangle("fill", v15 + math.floor(math.cos(v28) * v22 + 0.5), v16 + math.floor(math.sin(v28) * v22 + 0.5), unit4, unit4)
						end
					end

					for v28 = 1, 6 do
						v29 = unit3 + (v28 - 3.5) * 0.42 + math.sin(v28 * 2.3) * 0.2
						v30 = unit2 * (18 + v28 * 3)
						v31 = v15 + math.floor(math.cos(v29) * v30 + 0.5)
						v32 = v16 + math.floor(math.sin(v29) * v30 + 0.5)

						if v23 * (0.9 - v28 * 0.1) > 0.02 then
							v34 = v28 % 2 == 0 and {
								1,
								0.88,
								0.32
							} or {
								0.2,
								0.88,
								1
							}

							love.graphics.setColor(v34[1], v34[2], v34[3], v33)
							love.graphics.rectangle("fill", v31, v32, unit4, unit4)
						end
					end

					v26 = math.floor(math.floor(16 * (1 - unit2 * 0.5) + 0.5) / 2 + 0.5)

					love.graphics.translate(v15, v16)
					love.graphics.rotate(unit3 + math.pi * 0.5)
					love.graphics.setColor(1, 1, 1, v14 * 0.9)
					love.graphics.polygon("fill", -v26, 0, 0, -unit4, v26, 0, 0, unit4)
					love.graphics.setColor(0.2, 0.88, 1, v14 * 0.5)
					love.graphics.polygon("fill", -v26, 0, 0, -unit4 * 2, v26, 0, 0, unit4 * 2)
					love.graphics.setBlendMode("alpha")
					love.graphics.pop()
					love.graphics.setColor(1, 1, 1, 1)
				end
			elseif unit.kind == "riposte_chop" then
				unit2 = unit.col or {
					0.78,
					0.86,
					1
				}
				v14 = math.max(0, math.min(1, (unit.t or 0) / math.max(0.001, unit.dur or 0.14)))

				if 0.95 * (1 - v14 * v14) > 0.02 and unit.x and unit.y then
					v22 = math.max(1, math.floor(math.max(1, math.floor((unit.w or 3) * (1 - 0.6 * v14) + 0.5)) / 2 + 0.5))

					love.graphics.push()
					love.graphics.translate(math.floor(unit.x + 0.5), math.floor(unit.y + 0.5))
					love.graphics.rotate(unit.ang or -math.pi * 0.25)
					love.graphics.setBlendMode("add")
					love.graphics.setColor(unit2[1], unit2[2], unit2[3], v15)

					v23 = math.floor((unit.len or 18) / 2 + 0.5)

					love.graphics.polygon("fill", -v23, 0, 0, -v22, v23, 0, 0, v22)
					love.graphics.setColor(unit2[1], unit2[2], unit2[3], v15 * 0.45)

					v24 = v22 + 1

					love.graphics.polygon("fill", -v23, 0, 0, -v24, v23, 0, 0, v24)
					love.graphics.setBlendMode("alpha")
					love.graphics.pop()
					love.graphics.setColor(1, 1, 1, 1)
				end
			elseif unit.kind == "curse_doll" then
				if unit.sprite and p4 and p4.projectiles and p4.projectiles[unit.sprite] then
					love.graphics.setColor(1, 1, 1, 1)
				else
					v15 = math.floor((unit.x or 0) + 0.5)
					v16 = math.floor((unit.y or 0) + 0.5)

					love.graphics.setBlendMode("add")

					if not (unit._exploded == true or (unit.fuse or 1) <= (unit.t or 0)) then
						unit5 = math.floor(math.sin(unit2 * 10) * 2 + 0.5)
						v20 = 0.72 + 0.22 * (0.5 + 0.5 * math.sin(unit2 * 18))

						love.graphics.setColor(0.32, 0.03, 0.42, v20 * 0.55)
						love.graphics.circle("fill", v15, v16 + unit5, 8)
						love.graphics.setColor(0.86, 0.18, 0.98, v20)
						love.graphics.circle("line", v15, v16 + unit5, 8)
						love.graphics.setColor(0.92, 0.7, 1, v20)
						love.graphics.circle("fill", v15, v16 - 4 + unit5, 3)
						love.graphics.rectangle("fill", v15 - 3, v16 - 1 + unit5, 6, 7)
						love.graphics.setColor(0.16, 0.01, 0.22, v20)
						love.graphics.line(v15 - 6, v16 + 1 + unit5, v15 + 6, v16 + 1 + unit5)
						love.graphics.line(v15 - 3, v16 + 8 + unit5, v15 - 6, v16 + 12 + unit5)
						love.graphics.line(v15 + 3, v16 + 8 + unit5, v15 + 6, v16 + 12 + unit5)
					else
						unit4 = math.max(0, math.min(1, (unit2 - v14) / math.max(0.001, (unit.dur or 1.22) - v14)))
						unit5 = 1 - unit4

						love.graphics.setColor(0.92, 0.1, 1, unit5 * 0.75)
						love.graphics.circle("line", v15, v16, 6 + 18 * unit4)
						love.graphics.setColor(0.45, 0.02, 0.54, unit5 * 0.38)
						love.graphics.circle("fill", v15, v16, 4 + 12 * unit4)
					end

					love.graphics.setBlendMode("alpha")
					love.graphics.setColor(1, 1, 1, 1)
				end
			elseif unit.kind == "earth_smash" then
				if 1 - math.max(0, math.min(1, (unit.t or 0) / math.max(0.001, unit.dur or 0.5))) > 0 and unit.x and unit.y then
					v15 = math.floor(unit.x + 0.5)
					v16 = math.floor(unit.y + 0.5)

					love.graphics.setBlendMode("add")

					for v20 = 1, 3 do
						if math.max(0, math.min(1, unit2 * 1.5 - (v20 - 1) * 0.25)) > 0 and unit6 < 1 then
							v22 = unit6 * 48
							v23 = (1 - unit6) * v14

							love.graphics.setColor(0.85, 0.7, 0.45, v23 * 0.75)
							love.graphics.setLineWidth(3 * (1 - unit6) + 1)
							love.graphics.circle("line", v15, v16, v22)
							love.graphics.setColor(0.8, 0.65, 0.4, v23 * 0.25)
							love.graphics.circle("fill", v15, v16, v22)
						end
					end

					love.graphics.setLineWidth(1)
					love.graphics.setBlendMode("alpha")
					love.graphics.setColor(1, 1, 1, 1)
				end
			elseif unit.kind == "riposte_hit" then
				unit2 = unit.col or {
					0.78,
					0.86,
					1
				}
				v14 = math.max(0, math.min(1, (unit.t or 0) / math.max(0.001, unit.dur or 0.2)))
				unit3 = v15 + (math.max(math.max(1, unit.r0 or 3), unit.r1 or 10) - v15) * v14

				if 0.85 * (1 - v14) > 0.02 and unit.x and unit.y then
					love.graphics.setBlendMode("add")
					love.graphics.setColor(unit2[1], unit2[2], unit2[3], unit4)
					love.graphics.setLineWidth(1)
					love.graphics.circle("line", math.floor(unit.x + 0.5), math.floor(unit.y + 0.5), unit3)
					love.graphics.setLineWidth(love.graphics.getLineWidth() or 1)
					love.graphics.setBlendMode("alpha")
					love.graphics.setColor(1, 1, 1, 1)
				end
			elseif unit.kind == "sanctified_flash" then
				v14 = nil

				if math.max(0, math.min(1, (math.max(0, math.min(1, (unit.t or 0) / math.max(0.001, unit.dur or 0.4))) < 0.2 and unit2 / 0.2 or unit2 < 0.8 and 1 or (1 - unit2) / 0.2) * 0.98)) > 0.02 and unit.x and unit.y then
					v15 = math.floor(unit.x + 0.5)
					v16 = math.floor(unit.y + 0.5)
					unit4 = unit.th

					if not unit.len or not unit4 then
						unit5 = math.max(16, math.floor((unit.s or p5) + 0.5))

						if math.max(8, math.floor(unit5 * 0.34 + 0.5)) < math.max(3, math.floor(unit5 * 0.14 + 0.5)) then
							unit4 = math.max(2, unit3 - 1)
						end
					end

					love.graphics.setBlendMode("alpha")
					love.graphics.setColor(1, 1, 1, v14)
					love.graphics.rectangle("fill", v15 - unit3, v16 - math.floor(unit4 / 2), unit3 * 2 + 1, unit4)
					love.graphics.rectangle("fill", v15 - math.floor(unit4 / 2), v16 - unit3, unit4, unit3 * 2 + 1)
					love.graphics.setBlendMode("alpha")
					love.graphics.setColor(1, 1, 1, 1)
				end
			end
		end
	end

	if not p8 and require("src.ui.effects").spell_echo.any(p3.vfx) then
		require("src.ui.effects").spell_echo.layer(p3.vfx, function (p1)
			drawVfxLayer(p1, p2, p3, p4, p5, p6, p7, p1)
		end)
	end
end

local drawWaveStartLabel = function(p1, p2, p3, p4, p5, p6)
	local v6, v7, v8, v9, v10, v11, v13, v14
	local v15, unit, v19, v20, v21, v23, v24, v29
	local v30, v33, v35
	v7 = p3 and v6.wave and (v6.wave.id or 0) % 10 == 0 and v6.mode == "battle"

	if not p4 and v7 then
		v8 = true
		v10 = p1 and p1.waveLabel and p1.waveLabel.hideAfterSec or p1 and p1.waveCounter and p1.waveCounter.hideAfterSec or 5
		v11 = love.timer.getTime()

		if p1._waveStartLabel and v9.waveId == (v6.wave.id or 0) and v9.startT and v10 > v11 - v9.startT then
			v8 = false
		end

		if v8 then
			v9 = 0
			v10 = 0
			v11 = nil

			if v6 and v6.enemies then
				for v15, unit in ipairs(v6.enemies) do
					if unit.alive and not unit.dying and unit.isBoss == true then
						v9 = v9 + (unit.hp or 0)
						v10 = v10 + (unit.maxhp or unit.hp or 0)
						v11 = v11 or language.getEnemyName(unit.kind, unit.displayName, _G.currentGameLang or "ko")
					end
				end
			end

			if v10 > 0 then
				v14 = math.max(60, math.floor(p2.w * 0.6 + 0.5))
				v15 = math.max(p5, 8)
				v19 = math.floor(p2.x + math.floor(p2.w / 2 + 0.5) - v14 / 2 + 0.5)
				v20 = math.floor(p2.y + math.floor(p2.h * 0.5 + 0.5) + ((p1 and p1.bossBar or {}).yOffsetPx or -120) - v15 / 2 + 0.5)

				love.graphics.setColor(0.1, 0.1, 0.1, 0.7 * require("src.ui.effects").dimensional_duel.hudFade(v6, v19, v20 - 30, v14, v15 + 30))
				love.graphics.rectangle("fill", v19, v20, v14, v15)

				v23 = math.max(0, math.max(0, math.floor(v14 * math.max(0, math.min(1, v9 / v10)) + 0.5)) - p6 * 2)

				if v9 > 0 and v23 < 1 then
					v23 = 1
				end

				v24 = v13.color or {
					1,
					0,
					0,
					1
				}

				love.graphics.setColor(v24[1] or 1, v24[2] or 0, v24[3] or 0, (v24[4] or 1) * v21)
				love.graphics.rectangle("fill", v19 + p6, v20 + p6, v23, v15 - p6 * 2)
				love.graphics.setColor(1, 1, 1, 1)

				v29 = v11 or "Boss"

				if p1.fontTitle or love.graphics.getFont() then
					love.graphics.setFont(v30)
				end

				v33 = math.floor(unit - (v30 and v30:getWidth(v29) or 0) / 2 + 0.5)
				v35 = v20 - math.floor((v30 and v30:getHeight() or 0) + (v13.nameGapPx or 10) + 0.5)

				love.graphics.setColor(0, 0, 0, 0.7 * v21)
				love.graphics.print(v29, v33 - 1, v35)
				love.graphics.print(v29, v33 + 1, v35)
				love.graphics.print(v29, v33, v35 - 1)
				love.graphics.print(v29, v33, v35 + 1)
				love.graphics.setColor(0.95, 0.95, 0.95, v21)
				love.graphics.print(v29, v33, v35)
				love.graphics.setColor(1, 1, 1, 1)
			end
		end
	end
end

local drawDebugSkillHUD = function(p1, p2, p3, p4)
	local v4, v5, v6, v7, v9, v10, unit, v12
	local v13, v14, v16
	if false and not p4 and p3 and p3.debugSkillHUD == true then
		v5 = p2.y + 8

		love.graphics.setFont(p1.font)
		love.graphics.setColor(0.95, 0.95, 0.75, 1)
		love.graphics.print("[DEBUG] 3★ Skill States", p2.x + 8, v5)

		v6 = v5 + p1.font:getHeight() + 2
		v7 = ipairs
		v9 = p3.allies or {}

		for v10, unit in v7(v9) do
			if unit.alive and (unit.rank or 1) >= 3 and unit.skill then
				v12 = unit.subclassName or unit.subclass or unit.sym or "?"
				v14 = nil

				if (unit.skill.kind or "?") == "ShieldWall" or v13 == "CounterStance" then
					v16 = unit.skill.active and "ACTIVE" or "idle"
					v14 = string.format("%s | %s | %s%s", tostring(v12), v13 == "CounterStance" and "CounterStance" or "ShieldWall", string.format("cd:%0.1f/%0.1f", unit.skill.cdT or 0, unit.skill.cd or 6), unit.skill.active and string.format(" t:%0.1f/%0.1f", unit.skill.activeT or 0, unit.skill.dur or 2) or "")

					if unit.skill.active then
						v14 = v14 .. " | " .. v16
					end
				else
					v14 = (v13 ~= "DarkHarvest" or string.format("%s | DarkHarvest | %s | %s", tostring(v12), string.format("cd:%0.1f/%0.1f", unit.skill.cdT or 0, unit.skill.cd or 6), unit.skill.ready and "READY" or "charging")) and (v13 ~= "HolyWardAura" or string.format("%s | HolyWardAura | radius:%d | DR:%d%%", tostring(v12), unit.auraRadius or 120, math.floor((unit.auraDR or 0) * 100 + 0.5))) and string.format("%s | %s", tostring(v12), tostring(v13))
				end

				love.graphics.print(v14, v4, v6)

				v6 = v6 + p1.font:getHeight() + 1
			end
		end

		love.graphics.setColor(1, 1, 1, 1)
	end
end

__slotDrawEnemyBerserkAuraBlink = function(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	local v9, v13, v14, v15, v16
	if not p1._berserkAuraBlink or not p1._berserkAuraBlink.t or not p1._berserkAuraBlink.dur then
		return
	end

	v9 = math.max(0, math.min(1, (p1._berserkAuraBlink.t or 0) / math.max(0.001, p1._berserkAuraBlink.dur or 0.48)))

	if (0.1 + 0.42 * (0.5 + 0.5 * math.sin(v9 * (p1._berserkAuraBlink.flashes or 3) * math.pi * 2))) * math.max(0, math.min(1, 1 - math.max(0, v9 - 0.82) / 0.18)) > 0.035 then
		v14, v15 = love.graphics.getBlendMode()

		if getAlphaMaskTintShader() then
			love.graphics.setShader(v16)
			v16:send("u_tint", {
				0.8156862745098039,
				0.06274509803921569,
				0
			})
			v16:send("u_alpha", v13)
			love.graphics.setBlendMode("alpha")
			love.graphics.draw(p2, p3, p4, p5, 0, p6, p7, p8, p9)
			love.graphics.setShader()
			love.graphics.setBlendMode(v14, v15)
			love.graphics.setColor(1, 1, 1, 1)
		end
	end
end

__slotDrawEffectGrounds = function(p1)
	require("src.ui.effects").cleansing_wave.drawGround(p1)
	require("src.ui.effects").shadow_step.drawGround(p1)
	require("src.ui.effects").tunnel.drawGround(p1)
	require("src.ui.effects").reapers_dance.drawGround(p1)
	require("src.ui.effects").guardian_sword.drawGround(p1)
	require("src.ui.effects").salvation_arrow.drawGround(p1)
	require("src.ui.effects").corpse_slam.drawGround(p1)
	require("src.ui.effects").call_of_the_dead.drawGround(p1)
	require("src.ui.effects").bramble_prison.drawGround(p1)
	require("src.ui.effects").dimensional_duel.drawGround(p1)
	require("src.ui.effects").heavens_judgment.drawGround(p1)
	require("src.ui.effects").rupturing_descent.drawGround(p1)
	require("src.ui.effects").arch_shaman.drawGround(p1)
	require("src.ui.effects").spine_tyrant.drawGround(p1)
	require("src.ui.effects").razorscale.drawGround(p1)
	require("src.ui.effects").skeleton_dragon.drawGround(p1)
	require("src.ui.effects").space_hunter.drawGround(p1)
	require("src.ui.effects").space_cavalry.drawGround(p1)
	require("src.ui.effects").space_wizard.drawGround(p1)
	require("src.ui.effects").star_priestess.drawGround(p1)
	require("src.ui.effects").twin_star_lords.drawGround(p1)
	require("src.ui.effects").star_judge.drawGround(p1)
	require("src.ui.effects").cosmic_sovereign.drawGround(p1)
end

__slotDrawEnemyBehind = function(p1, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11)
	local v11, v12
	v11 = require("src.ui.effects")
	v11.cosmic_pressure.drawBossBehind(p1, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11)

	v12 = p1 and p1.assets and p1.assets.units

	v11.howl_roar.drawBehind(p2, p3, p4, p5, p6, p7, p8, p9, p10, p11, v12 and v12[p2.skin], nil, p1 and p1._waveTimeAcc)
	v11.spine_tyrant.drawBehind(p2, p3, p4, p5, p6, p7, p8, p9, p10, v12 and v12[p2.skin])
	v11.dark_lord.drawBehind(p2, p3, p4, p5, p6, p7, p8, p9, p10, v12 and v12[p2.skin])
	v11.space_guardian.drawBehind(p2, p3, p4, p5, p6, p7, p8, p9, p10, v12 and v12[p2.skin])
	v11.space_knight.drawBehind(p2, p3, p4, p5, p6, p7, p8, p9, p10)
	v11.space_cavalry.drawBehind(p2, p3, p4, p5, p6, p7, p8, p9, p10)
	v11.space_wizard.drawBehind(p2, p3, p4, p5, p6, p7, p8, p9, p10)
	v11.crystal_guard.drawBehind(p2, p3, p4, p5, p6, p7, p8, p9, p10)
	v11.starlight_paladin.drawBehind(p2, p3, p4, p5, p6, p7, p8, p9, p10)
	v11.star_priestess.drawBehind(p2, p3, p4, p5, p6, p7, p8, p9, p10)
	v11.twin_star_lords.drawBehind(p2, p3, p4, p5, p6, p7, p8, p9, p10)
	v11.star_judge.drawBehind(p2, p3, p4, p5, p6, p7, p8, p9, p10)
	v11.cosmic_sovereign.drawBehind(p2, p3, p4, p5, p6, p7, p8, p9, p10)
end

__slotDrawEnemyOver = function(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	__slotDrawEnemyBerserkAuraBlink(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").howl_roar.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").arch_shaman.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").basilisk.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").spine_tyrant.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").dark_lord.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").space_guardian.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").space_knight.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").space_cavalry.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").space_wizard.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").crystal_guard.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").starlight_paladin.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").star_priestess.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").twin_star_lords.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").star_judge.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
	require("src.ui.effects").cosmic_sovereign.drawFront(p1, p2, p3, p4, p5, p6, p7, p8, p9)
end

__slotBuildBattleDrawList = function(p1, p2, p3, p4)
	local v4, v5, v6, v8, v9, unit
	v4 = __slotBeginBattleDrawScratch(p1)
	v5 = 0
	v6 = ipairs
	v8 = p1.allies or {}

	for v9, unit in v6(v8) do
		if unit.alive and (not unit._venomMawSwallowed or unit._venomMawTransition) and not unit._tunnelHidden and not unit._shadowWingHidden and not unit._miracleHidden then
			__slotPushBattleDrawEntry(p1, v4, v5 + 1, unit.y, "ally", unit)
		end
	end

	v6 = p1._decoyDummy

	if p1._decoyDummy and not v6.alive and v6._decoyVanishT then
		__slotPushBattleDrawEntry(p1, v4, v5 + 1, v6.y, "ally", v6)
	end

	v6 = ipairs
	v8 = p1.enemies or {}

	for v9, unit in v6(v8) do
		if unit.alive or unit._shadowConsumed then
			__slotPushBattleDrawEntry(p1, v4, v5 + 1, unit.y, "enemy", unit)
		end
	end

	v5 = __slotAppendDepthSortedProjectiles(p1, v4, v5)
	p1._sortUnitsByBattleYForGroundVfx = false

	if p1 and p1.vfx then
		for v9, unit in ipairs(p1.vfx) do
			if unit.sprite == "WoodWardenAttack" or unit.sprite == "EarthCrushProjectile" or unit.sprite == "FrostSpike" or unit.sprite == "GlacialShatter" or unit.kind == "flame_eruption" or __slotIsBossSkillDepthVfx(unit) then
				if unit.sortAgainstUnitY then
					p1._sortUnitsByBattleYForGroundVfx = true
				end

				__slotPushBattleDrawEntry(p1, v4, v5 + 1, unit.depthY or unit.y, "vfx", unit)
			end
		end
	end

	v9 = v4
	unit = require("src.ui.effects").condemning_strike.appendDepthEntries(p1, v4, v5, p2, p3, __slotPushBattleDrawEntry)
	v5 = require("src.ui.effects").depth_parts.append(p1, v9, unit, __slotPushBattleDrawEntry, p3)

	for v9, unit in ipairs(v4) do
		unit._depth = __slotBattleDrawEntryDepth(p1, unit, p2, p3, p4, p1._hasDepthSortedProjectileDraw)
	end

	if #v4 > 1 then
		table.sort(v4, __slotBattleDrawDepthLess)
	end

	require("src.ui.effects").wooden_watchtower.prioritizeRider(p1, v4)

	return v4
end

local loadUiImageCached = function(p1, p2, p3)
	local v3, v4
	if not p1 or not p3 or p3 == "" then
		return nil
	end

	p1.ui = p1.ui or {}

	if p1.ui[p2] ~= nil then
		return p1.ui[p2] or nil
	end

	v3, v4 = pcall(function ()
		local v0
		v0 = love.graphics.newImage(p3)

		v0:setFilter("nearest", "nearest")

		return v0
	end)

	if v3 and v4 then
		p1.ui[p2] = v4

		return v4
	end

	p1.ui[p2] = false

	return nil
end

local loadUiImageCachedNested = function(p1, p2, p3)
	local v3, v4, v5
	if not p1 or not p3 or p3 == "" then
		return nil
	end

	p1.ui = p1.ui or {}
	p1.ui[p2] = p1.ui[p2] or {}

	if p1.ui[p2][p3] ~= nil then
		return v3[p3] or nil
	end

	v4, v5 = pcall(function ()
		local v0
		v0 = love.graphics.newImage(p3)

		v0:setFilter("nearest", "nearest")

		return v0
	end)

	if v4 and v5 then
		v3[p3] = v5

		return v5
	end

	v3[p3] = false

	return nil
end

local getClassCardSkillIcon = function(p1, p2)
	return loadUiImageCachedNested(p1, "classCardSkillIcons", p2 and p2.skillIcon)
end

local getRandomOptionIcon = function(p1, p2)
	return loadUiImageCachedNested(p1, "randomOptionIcons", randomoption and randomoption.getIconPath and randomoption.getIconPath(p2) or p2 and p2.icon)
end

_G.Render = M

M.drawItemBoardName = function(p1, p2, p3, p4, p5)
	local textFit, v6, v7
	textFit = require("src.ui.widgets").text_fit
	v6 = p4 and p4.nameMaxWidth or 94
	v7 = love.graphics.getFont()

	textFit.draw(textFit.fit(p1, v6, v7, {
		scale = p5
	}), p2, p3, v6, math.ceil(v7:getHeight() * p5), {
		key = "item_name:" .. tostring(p1)
	})
end

M.drawShopRerollPrice = function(p1, p2, p3, p4, p5, p6)
	local v8, v9, v10, v11, v12, v13, v14, v15
	v8 = p1 and p1._itemRerollCost or math.max(0, 2 - math.max(0, math.floor(tonumber(upgrade and upgrade.getShopFirstRerollDiscount and upgrade.getShopFirstRerollDiscount() or 0) or 0)))
	v9 = p5 + math.floor((p2.priceOffsetY or 38) + 0.5)
	v10 = love.graphics.getFont()

	if p2.priceFont then
		love.graphics.setFont(p2.priceFont)
	end

	v11 = love.graphics.getFont()
	v12 = p2.priceColor or {
		0.95,
		0.92,
		0.35,
		1
	}
	v13 = p1 and p1._freeRerollPending == true

	if p1._deleteMode then
		love.graphics.setColor(v12[1] * 0.6, v12[2] * 0.6, v12[3] * 0.6, v12[4] or 1)
	else
		require("src.ui.widgets").shop_funds.setPriceColor(p1, "reroll" .. p6, v13 and 0 or v8, v12)
	end

	v14 = p2.priceScale or 1
	v15 = v13 and "0" or tostring(v8)

	if v13 then
		love.graphics.setColor(0.2, 0.75, 0.3, 1)
	end

	love.graphics.print(v15, p4 + math.floor((p3 - v11:getWidth(v15) * v14) * 0.5 + (p2.priceOffsetX or 0) + 0.5), v9, 0, v14, v14)

	if p2.priceFont and v10 then
		love.graphics.setFont(v10)
	end
end

M.getItemShopSlotRects = function(p1, p2)
	local v2, v3, v4, v5, v6, v8, v9, v12
	local v13, v14, v18, v19, v23, v24, v25, v26
	if not p1 or not p1._shopMode or not p2 or not p2.ui or not p2.ui.itemSlot then
		return nil
	end

	v2 = p1.itemShop and p1.itemShop.slots or {}
	v3 = p2.ui.itemSlot
	v4 = v3:getWidth()
	v5 = v3:getHeight()
	v6 = v2.scale or 1
	v9 = v2.baseX or 40
	v8 = math.floor((v2.baseY or 170) + 0.5)
	v9 = math.floor((v2.spacingPx or 15) + 0.5)
	v12 = {
		{
			"sell",
			math.max(1, math.floor(v2.countSell or 3)),
			0
		},
		{
			"delete",
			math.max(0, math.floor(v2.countDelete or 1)),
			math.floor((v2.deleteGapPx or 30) + 0.5) - v9
		},
		{
			"reroll",
			math.max(0, math.floor(v2.countReroll or 1)),
			math.floor((v2.rerollGapPx or 40) + 0.5) - v9
		}
	}
	v13 = {}
	v14 = math.floor(v9 + 0.5)

	for v18, v19 in ipairs(v12) do
		v14 = v14 + v19[3]

		for v23 = 1, v19[2] do
			v24 = v3

			if v19[1] == "sell" then
				v25 = p1._itemOffers and p1._itemOffers[v23]

				if (v25 and v25.rarity) == "U" and p2.ui.itemSlotUncommon then
					v24 = p2.ui.itemSlotUncommon
				elseif v26 == "R" and p2.ui.itemSlotRare then
					v24 = p2.ui.itemSlotRare
				elseif v26 == "L" and p2.ui.itemSlotLegend then
					v24 = p2.ui.itemSlotLegend
				end
			end

			v13[#v13 + 1] = {
				kind = v19[1],
				index = v23,
				x = v14,
				y = v8,
				w = math.floor(v24:getWidth() * v6 + 0.5),
				h = math.floor(v24:getHeight() * v6 + 0.5)
			}
			v14 = v14 + math.floor(v4 * v6 + v9 + 0.5)
		end
	end

	return v13
end

M.getCoreSelectPadTargets = function(ui, p2, p3)
	local v3, v4, v6, v7, v8
	p3 = p3 or {}
	v3 = ui and ui._coreSelect

	if not ui or not ui._coreSelect or not v3.active then
		return p3
	end

	v3._padCardRects = nil
	v3._padButtonRects = nil

	M.hitTestCoreSelectChoice(ui, p2, -9999, -9999)
	M.hitTestCoreSelectButtons(ui, p2, -9999, -9999)

	v4 = ipairs
	v6 = v3._padCardRects or {}

	for v7, v8 in v4(v6) do
		p3[#p3 + 1] = {
			group = "modal",
			id = "core_card" .. v8.offerIdx,
			x = v8.x,
			y = v8.y,
			w = v8.w,
			h = v8.h,
			order = v8.offerIdx == 2 and 1 or 2,
			default = v8.offerIdx == 2
		}
	end

	if v3._padButtonRects then
		v4 = v3._padButtonRects

		if v4.back then
			p3[#p3 + 1] = {
				id = "core_back",
				group = "modal",
				order = 5,
				x = v4.back.x,
				y = v4.back.y,
				w = v4.back.w,
				h = v4.back.h
			}
		end

		if v4.right then
			p3[#p3 + 1] = {
				id = "core_right",
				group = "modal",
				order = 6,
				x = v4.right.x,
				y = v4.right.y,
				w = v4.right.w,
				h = v4.right.h
			}
		end

		if v4.skip then
			p3[#p3 + 1] = {
				id = "core_skip",
				group = "modal",
				order = 7,
				x = v4.skip.x,
				y = v4.skip.y,
				w = v4.skip.w,
				h = v4.skip.h
			}
		end
	end

	return p3
end

M._warmShaderGetters = {
	getPixelTextTintShader,
	getAlphaMaskTintShader,
	getPrismBorderShader
}

M.localizedText = function (p1, ...)
		local v1
		v1 = language.getText(p1, _G.currentGameLang or "ko")

		return select("#", ...) > 0 and string.format(v1, ...) or v1
	end
M.sandboxText = function (p1, ...)
		local v1
		v1 = language.getText(p1, "ko")

		return select("#", ...) > 0 and string.format(v1, ...) or v1
	end
M.sandboxEnemyLabel = function (p1, p2)
		return M.sandboxText("sandbox_spawn_name_fmt", language.getEnemyName(p2, p1.getSandboxEnemyName and p1:getSandboxEnemyName(p2), "ko"))
	end
M.handleItemDescriptionWheel = function (ui, p2)
		local v2, v3, v5, v6, v7, v11, v12
		if not ui or ui.pauseOverlayState and ui.pauseOverlayState.active or ui._coreSelect and ui._coreSelect.active then
			return false
		end

		v2 = nil

		if ui._shopMode then
			if not ui._itemHoverDef then
				v3 = pairs
				v5 = ui._itemShopHover or {}

				for v6, v7 in v3(v5) do
					for v11, v12 in pairs(v7) do
						if v12.hard and v12._descriptionScroll then
							v2 = v12._descriptionScroll
						end
					end
				end
			else
				v2 = ui._itemShopTypeState and ui._itemShopTypeState._descriptionScroll
			end
		elseif ui._itemHoverDef then
			v2 = ui._itemInfoDescriptionScroll
		end

		if not v2 or love.timer.getTime() - (v2.lastDraw or 0) > 0.25 then
			return false
		end

		return require("src.ui.widgets").scrolling_text.wheel(v2, p2)
	end
M.drawSuddenDeathAlertBanner = function (p1, p2, p3)
		local v3, v4, v5, v6, v7, v8, v9, v10
		local v11, v12, v13, v16, v17, v18, v19, v20
		local v21, v22, v23, v24, v25, v26, v28, v29
		local v30, v31, v32, v33, v34, v35, v36, v37
		local v39, v43
		v3 = p1 and p1._suddenDeathAlertBanner

		if not p1 or not p1._suddenDeathAlertBanner or not v3.active then
			return
		end

		v4 = p1 and p1.suddenDeathAlert or {}
		v5 = v4.text or {}
		v6 = p3 and p3.ui and p3.ui.judgementAlert
		v7 = p3 and p3.ui and p3.ui.alertIcon

		if not p3 or not p3.ui or not p3.ui.judgementAlert or not v7 then
			return
		end

		v8 = 0

		if p1 and p1.suddenDeathAlertState and p1.suddenDeathAlertState.y then
			v8 = math.floor((p1.suddenDeathAlertState.y or 0) + 0.5)
		end

		v9 = p1 and p1.virtual and p1.virtual.W or love.graphics.getWidth()
		v10 = v5.scale or 1

		if v5.integerScale ~= false then
			v10 = math.max(1, math.floor(v10 + 0.5))
		end

		v11 = p3 and p3.ui and p3.ui.informationRope

		if v4.ropeEnabled ~= false and p3 and p3.ui and p3.ui.informationRope then
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(v11, 0, v8 + (v4.ropeYOffsetPx ~= nil and v4.ropeYOffsetPx or p1 and p1.infoOverlay and p1.infoOverlay.ropeYOffsetPx or 0))
		end

		love.graphics.push("all")
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(v6, 0, v8)

		if v5.font or p1 and p1.infoOverlay and p1.infoOverlay.text and (p1.infoOverlay.text.titleFont or p1.infoOverlay.text.bodyFont) or p1 and (p1.fontTitle or p1.font) or love.graphics.getFont() then
			love.graphics.setFont(v11)
		end

		v12 = _G.currentGameLang or "ko"
		v16 = math.max(0, tonumber(v3.wavesLeft or 0) or 0)
		v17 = v3.kind == "boss" and language.getText("wave_countdown_boss", v12) or language.getText("wave_countdown_judge", v12)
		v18 = language.getText("wave_countdown_until", v12)
		v19 = tostring(v16)
		v20 = language.getText("wave_countdown_left", v12)
		v21, v22 = language.getPlural("wave_countdown_fmt", v16, v12)
		v23, v24 = tostring(v22 or ""):match("^(.-){n}(.*)$")

		if v23 then
			v20 = v24
			v18 = v23
		end

		v22 = math.floor((v5.titleX or 0) + (v12 == "en" and (tonumber(v5.titleXOffsetEn or 0) or 0) or 0) + 0.5)
		v23 = v8 + math.floor((v5.titleY or 0) + 0.5)
		v24 = v5.colors or {}
		v25 = v24.base or {
			1,
			1,
			1,
			1
		}
		v28 = v24.numberBlink or {
			1,
			0.2,
			0.2,
			1
		}
		v29 = v13 == "boss" and (v24.boss or v25) or (v24.judge or v25)
		v30 = v5.titleNumberBlink or {}
		v31 = v30.enabled == true

		v32 = tonumber(v30.freqHz or 3) or 3

		if v32 <= 0 then
			v32 = 3
		end

		v34 = math.sin(2 * math.pi * v32 * (love.timer and love.timer.getTime and love.timer.getTime() or 0))
		v35 = nil
		v35 = not v31 and 0 or v30.square ~= false and (v34 >= 0 and 1 or 0) or (v34 + 1) * 0.5

		love.graphics.setColor(v29[1], v29[2], v29[3], v29[4] or 1)
		love.graphics.print(v17, v22, v23, 0, v10, v10)

		v36 = v22 + math.floor(v11:getWidth(v17) * v10 + 0.5)

		love.graphics.setColor(v25[1], v25[2], v25[3], v25[4] or 1)
		love.graphics.print(v18, v36, v23, 0, v10, v10)

		v37 = v36 + math.floor(v11:getWidth(v18) * v10 + 0.5)

		love.graphics.setColor(v25[1] + (v28[1] - v25[1]) * v35, v25[2] + (v28[2] - v25[2]) * v35, v25[3] + (v28[3] - v25[3]) * v35, (v25[4] or 1) + ((v28[4] or 1) - (v25[4] or 1)) * v35)
		love.graphics.print(v19, v37, v23, 0, v10, v10)
		love.graphics.setColor(v25[1], v25[2], v25[3], v25[4] or 1)
		love.graphics.print(v20, v37 + math.floor(v11:getWidth(v19) * v10 + 0.5), v23, 0, v10, v10)

		v29 = tonumber(v5.dangerLabelYOffsetPx or 0) or 0
		v28 = language.getText("wave_power_gap_label", v12)
		local dangerLabelY = v8 + math.floor((v5.dangerY or 0) + 0.5) + math.floor(v29)
		v29 = v5.colors or {}
		v31 = v29.powerGap or (v29.base or {
			1,
			1,
			1,
			1
		})

		love.graphics.setColor(v31[1], v31[2], v31[3], v31[4] or 1)
		love.graphics.print(v28, math.floor((v5.dangerX or 0) + (v12 == "en" and (tonumber(v5.dangerXOffsetEn or 0) or 0) or 0) + 0.5), dangerLabelY, 0, v10, v10)

		if math.max(0, math.floor(tonumber(v3.dangerCount or 0) or 0)) > 0 then
			v33 = v25 + math.floor(v11:getWidth(v28) * v10 + math.floor((v5.iconStartGapPx or 10) * v10 + 0.5) + 0.5)
			v34 = v26
			v35 = math.max(1, math.floor((v5.iconScale or 1) * v10 + 0.5))
			v36 = math.floor((v5.iconGapPx or 4) * v10 + 0.5)
			v37 = v7:getWidth() * v35
			v39 = math.floor((v11:getHeight() * v10 - v7:getHeight() * v35) / 2 + 0.5)

			for v43 = 1, v32 do
				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.draw(v7, v33 + (v43 - 1) * (v37 + v36), v34 + v39, 0, v35, v35)
			end
		end

		love.graphics.pop()
	end
M.drawJudgementWavesLeftHud = function (p1, p2, p3, p4)
		local v4, v5, v6, v7, v8, v9, v10, v11
		local v12, v13, v14, v15, v16, v17, v18, v19
		local v20, v21, v22, v25, v26, v28, v29, v30
		local v31, v32, v33, v34, textFit, v37, v38, v39
		local v40, v41, v42, v43
		if not p4 then
			return
		end

		v4 = p1 and (p1.judgementCountdownText or p1.judgementWavesLeftHud)

		if not p1 or not p1.judgementCountdownText and not p1.judgementWavesLeftHud or v4.enabled == false then
			return
		end

		v5 = p2

		if not p2 or not v5.getNextSuddenDeathWaveInfo then
			return
		end

		v6 = v5.wave and tonumber(v5.wave.id) or 0
		v7, v8, v9 = nil

		if v5.mode == "battle" and v6 > 0 and v6 % 10 == 5 then
			v9 = true
			v8 = 0
			v7 = "judgement"
		elseif v5.mode == "battle" and v6 > 0 and v6 % 10 == 0 then
			v9 = true
			v8 = 0
			v7 = "boss"
		else
			v10 = v5:getNextSuddenDeathWaveInfo()

			if not v10 then
				return
			end

			v7 = v10.kind
			v8 = math.max(0, (tonumber(v10.waveId) or 0) - (tonumber(v6) or 0))
			v9 = false
		end

		v10 = p1 and p1.infoOverlay and p1.infoOverlay.text and (p1.infoOverlay.text.titleFont or p1.infoOverlay.text.bodyFont) or p1 and (p1.fontTitle or p1.font) or love.graphics.getFont()

		if v10 then
			love.graphics.setFont(v10)
		end

		v11 = v4.scale or 1

		if v4.integerScale ~= false then
			v11 = math.max(1, math.floor(v11 + 0.5))
		end

		v12 = _G.currentGameLang or "ko"
		v13 = language.getText("wave_countdown_until", v12)
		v14 = tostring(v8)
		v15 = language.getText("wave_countdown_left", v12)
		v16, v17 = language.getPlural("wave_countdown_fmt", v8, v12)
		v18, v19 = tostring(v17 or ""):match("^(.-){n}(.*)$")

		if v18 then
			v15 = v19
			v13 = v18
		end

		v16 = math.floor((v4.x or 0) + 0.5)
		v17 = math.floor((v4.y or 0) + 0.5)
		v18 = v4.colors or {}
		v19 = v18.base or {
			1,
			1,
			1,
			1
		}
		v20 = v18.judge or v19
		v21 = v18.numberBlink or {
			1,
			0.2,
			0.2,
			1
		}
		v22 = v4.blink or {}
		v25 = v22.enabled ~= false and (tonumber(v22.min) or 1) <= v8 and v8 <= (tonumber(v22.max) or 2)

		v26 = tonumber(v22.freqHz or 3) or 3

		if v26 <= 0 then
			v26 = 3
		end

		v28 = math.sin(2 * math.pi * v26 * (love.timer and love.timer.getTime and love.timer.getTime() or 0))
		v29 = nil
		v29 = not v25 and 0 or v22.square ~= false and (v28 >= 0 and 1 or 0) or (v28 + 1) * 0.5

		love.graphics.push("all")

		v31 = v16

		v30 = p3 and p3.ui and (v7 == "boss" and (p3.ui.waveBossIconSmall or p3.ui.waveBossIcon) or p3.ui.waveBattleIconSmall or p3.ui.waveBattleIcon)

		if not (p3 and p3.ui and (v7 == "boss" and (p3.ui.waveBossIconSmall or p3.ui.waveBossIcon) or p3.ui.waveBattleIconSmall or p3.ui.waveBattleIcon)) then
			v32 = v7 == "boss" and language.getText("wave_countdown_boss", v12) or language.getText("wave_countdown_judge", v12)
			v33 = v7 == "boss" and (v18.boss or v19) or v20

			love.graphics.setColor(v33[1], v33[2], v33[3], v33[4] or 1)
			love.graphics.print(v32, v16, v17, 0, v11, v11)

			v31 = v16 + math.floor(v10:getWidth(v32) * v11 + 0.5)
		else
			v32 = (tonumber(v4.iconScale or 1) or 1) * v11

			if v4.integerScale ~= false then
				v32 = math.max(1, math.floor(v32 + 0.5))
			end

			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(v30, v16, v17, 0, v32, v32)

			v31 = v16 + math.floor(v30:getWidth() * v32 + (tonumber(v9 and v4.inWaveIconGapPx or v4.iconGapPx or 6) or 6) * v11 + 0.5)
		end

		v33 = nil

		if v31 - v16 + (not v9 and (v10:getWidth(v13) + v10:getWidth(v14) + v10:getWidth(v15)) * v11 or v10:getWidth(v9 and language.getText("wave_in_progress", v12) or nil) * v11) > (tonumber(v4.maxW) or 80) then
			v34, textFit = require("src.ui.widgets").text_fit.smallFont(v12, v10)

			if v34 then
				v17 = v17 + math.floor((v10:getHeight() * v11 - v34:getHeight() * textFit) * 0.5 + 0.5) + 1
				v11 = textFit
				v10 = v34

				love.graphics.setFont(v34)
			end
		end

		if not v9 then
			love.graphics.setColor(v19[1], v19[2], v19[3], v19[4] or 1)
			love.graphics.print(v13, v31, v17, 0, v11, v11)

			v33 = v31 + math.floor(v10:getWidth(v13) * v11 + 0.5)
			v34 = v20[4] or 1

			love.graphics.setColor(v20[1], v20[2], v20[3], v34 - (v34 - v34 * 0.35) * v29)

			p1._wavesLeftCountImpact = p1._wavesLeftCountImpact or {}

			CountImpact.track(p1._wavesLeftCountImpact, v8, p1)

			v37, v38, v39 = CountImpact.getPunch(p1._wavesLeftCountImpact)
			v40 = v11 * v37
			v41 = v11 * v38
			v42 = v10:getWidth(v14)
			v43 = v10:getHeight()

			love.graphics.print(v14, math.floor(v33 + (v42 * v11 - v42 * v40) * 0.5 + v39 + 0.5), math.floor(v17 + (v43 * v11 - v43 * v41) * 0.5 + 0.5), 0, v40, v41)
			love.graphics.setColor(v19[1], v19[2], v19[3], v19[4] or 1)
			love.graphics.print(v15, v33 + math.floor(v10:getWidth(v14) * v11 + 0.5), v17, 0, v11, v11)
		else
			love.graphics.setColor(v19[1], v19[2], v19[3], v19[4] or 1)
			love.graphics.print(v32, v31, v17, 0, v11, v11)
		end

		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.pop()
	end
M.isCoreMessageVisible = function (p1)
		return p1 and p1._coreMsg and p1._coreMsg.phase and p1._coreMsg.phase ~= "idle"
	end
M.hitTestCoreScroll = function (p1, p2, p3, p4)
		local v4, v5, v6, v7, v8, v9, v10, v11
		local v12
		if not (p2 and p2.ui and p2.ui.coreScrollData) then
			return false
		end

		v4 = p2 and p2.ui and p2.ui.coreScrollData
		v5 = math.floor(p3 + 0.5)
		v6 = math.floor(p4 + 0.5)
		v7, v8 = v4:getDimensions()

		if math.floor(p3 + 0.5) < 0 or v6 < 0 or v7 <= v5 or v8 <= v6 then
			return false
		end

		v9, v10, v11, v12 = v4:getPixel(v5, v6)

		return (v12 or 0) > 0.05
	end
M.codexSectionRect = function (ui, p2, p3)
		local v3, v4, v5, v6, v7, v8, v9
		v3 = ui and ui.battlefieldSections
		v4 = p3 and p3.ui and p3.ui.codexSectionDark

		if not ui or not ui.battlefieldSections or not v3.enabled or not p2 or not v4 then
			return nil
		end

		v5 = rawget(_G, "phase")

		if v5 ~= "spin" and v5 ~= "prep" and v5 ~= "battle" then
			return nil
		end

		v6 = package.loaded["src.ui.mainmenu"]

		if type(v6) ~= "table" or not v6.isCollectionAvailable or not v6.isCollectionAvailable() then
			return nil
		end

		v7 = rawget(_G, "__slotCodexTabLive")
		v8 = v3.codex or {}
		v9 = v8.scale or 1

		return {
			x = p2.x + (v8.x or 382),
			y = p2.y + (require("src.game.stone").isSystemUnlocked(ui.battlefield) and (v8.y or 122) or v3.stone and v3.stone.y or 158),
			w = math.floor(v4:getWidth() * v9 + 0.5),
			h = math.floor(v4:getHeight() * v9 + 0.5),
			scale = v9,
			img = v4,
			live = type(v7) == "function" and v7() == true
		}
	end
M.hitTestCodexSection = function (p1, p2, p3, p4, p5)
		local v5, v6
		if not p4 or not p5 or not M.codexSectionRect(p1, p2, p3) or not v5.live then
			return false
		end

		if _G.Render2 and _G.Render2.overSideWindow and (v6(p1, p3, p4, p5) or v6(p1, p3, v5.x + v5.w * 0.5, v5.y + v5.h * 0.5)) then
			return false
		end

		return v5.x <= p4 and p4 < v5.x + v5.w and v5.y <= p5 and p5 < v5.y + v5.h
	end
M.shopRestockWaves = function (p1)
		local v1, v2, v3, v4
		if not p1 or not p1.wave or p1.gameOver then
			return nil
		end

		v1 = math.floor(tonumber(p1.wave.id) or 0)

		if (p1.wave.active == true and v1 or v1 + 1) < 1 then
			return nil
		end

		if (rawget(_G, "getVictoryClearWaveForDifficulty") and tonumber(v4(p1.difficulty)) or math.huge) < v2 + (v2 % 2 == 1 and 2 or 1) then
			return nil
		end

		return v3
	end
M.shopSectionImage = function (ui, p2, p3)
		local v3, v4
		if not (p2 and p2.ui and p3 and M.shopRestockWaves(ui and ui.battlefield)) then
			return p3
		end

		if p3 == v3.shopSectionDark then
			return v3["shopSectionDarkRestock" .. v4] or p3
		end

		if p3 == v3.shopSection then
			return v3["shopSectionRestock" .. v4] or p3
		end

		return p3
	end
M.drawBattlefieldSectionIcons = function (ui, p2, p3)
		local ui2, v4, v5, v6, isSystemUnlocked, v8, v9, v10
		ui2 = ui and ui.battlefieldSections
		local v11, v12, v13, v14, fn86, v16, v17, v18
		local v19, v20, v21, v22, v23, v24, v25, v26
		local v27, v28, v29, v30, v31, v32, v33
		if not ui or not ui.battlefieldSections or not ui2.enabled or not p2 or not p3 then
			return nil
		end

		v4 = ui2.alpha or 1

		if ui and ui._shopMode or false then
			ui._shopRefreshAnim = nil
		end

		v6 = ui and ui._stoneMode or false
		isSystemUnlocked = require("src.game.stone").isSystemUnlocked(ui and ui.battlefield)

		if ui and ui._promotionSelect and ui._promotionSelect.active then
			v5 = false
			v6 = false
		end

		v9 = ui2.preBattleLockSecs or 3
		v10 = nil
		v8 = ui and ui._waveTimer or ui and ui.battlefield and ui.battlefield.waveTimer

		if v8 and v8.dur and v8.dur > 0 then
			v10 = (v8.dur or 0) - (v8.t or 0)
		end

		v11 = v10 and v10 <= v9
		v12, v13, v14 = nil

		if p3.ui then
			if v6 then
				v12 = p3.ui.battlefieldSectionDark or p3.ui.battlefieldSection
				v13 = p3.ui.shopSectionDark or p3.ui.shopSection
				v14 = p3.ui.stoneSection or p3.ui.stoneSectionDark
			elseif v5 then
				v12 = p3.ui.battlefieldSectionDark or p3.ui.battlefieldSection
				v13 = p3.ui.shopSection or p3.ui.shopSectionDark
				v14 = p3.ui.stoneSectionDark or p3.ui.stoneSection
			else
				v12 = p3.ui.battlefieldSection or p3.ui.battlefieldSectionDark
				v13 = p3.ui.shopSectionDark or p3.ui.shopSection
				v14 = p3.ui.stoneSectionDark or p3.ui.stoneSection
			end
		end

		if not isSystemUnlocked then
			v14 = nil
		end

		fn86 = function(p1, p2)
			local v2, v3, v4, v5, v6, v7, v8
			if not p1 then
				return nil
			end

			v2 = p1.anchor or "battlefield-top-left"
			v3 = p2.x
			v4 = p2.y
			v5 = p2.w
			v6 = p2.h
			v7, v8 = nil

			return v7, v2 == "battlefield-top-left" and v4 + (p1.y or 0) or v2 == "battlefield-top-right" and v4 + (p1.y or 0) or v2 == "battlefield-bottom-left" and v4 + v6 - (p2 and p2:getHeight() or 0) * (p1.scale or 1) - (p1.y or 0) or v2 == "battlefield-bottom-right" and v4 + v6 - (p2 and p2:getHeight() or 0) * (p1.scale or 1) - (p1.y or 0) or v4 + (p1.y or 0)
		end

		ui._bfSecHover = ui._bfSecHover or {
			battlefield = {
				u = 0,
				hard = false
			},
			shop = {
				u = 0,
				hard = false
			},
			stone = {
				u = 0,
				hard = false
			}
		}
		v16 = isSystemUnlocked and not v6 and require("src.game.stone").readyCount(ui) > 0

		v17 = function(p1, p2, p3, p4)
			local v42, v52, v62, v7, v8, v9, v12, v13
			local v14, v15, v162, v17, v18, v22, v23, v24
			local v25, v26, v27, v28, v29, v30
			if not p1 or not p2 then
				return
			end

			v42 = p2.scale or 1
			v52, v62 = fn86(p2, p1)

			if not v52 then
				return
			end

			v7 = ui._bfSecHover[p3]
			v8 = ui and ui.tooltip and ui.tooltip.mouseX or -9999
			v9 = ui and ui.tooltip and ui.tooltip.mouseY or -9999
			v14 = _G.Render2 and _G.Render2.overSideWindow and _G.Render2.overSideWindow(ui, p3, v52 + math.floor(p1:getWidth() * v42 + 0.5) * 0.5, v62 + math.floor(p1:getHeight() * v42 + 0.5) * 0.5)
			v15 = nil
			v162 = false

			if Controller and Controller.mark then
				if not (ui.battlefield and ui.battlefield.mode == "battle") then
					if p3 == "shop" then
						v162 = "shop"
						v15 = "shop"
					elseif p3 == "stone" then
						v162 = "stone"
						v15 = "fastforward"
					elseif v5 or v6 then
						v162 = v5 and "shop" or "stone"
						v15 = "back"
					end
				end

				if p3 == "codex" then
					v162 = p2.live and "codex" or nil or false

					if not p2.live then
						v14 = true
					end
				end

				Controller.mark("hud", "section_" .. p3, v52, v62, v12, v13, {
					action = v15,
					noFocus = v14 or nil
				})
			end

			v17 = false
			v18 = false

			if ui then
				if ui._coreSelect and ui._coreSelect.active then
					v18 = true
				end

				if ui._promotionSelect and ui._promotionSelect.active then
					v18 = true
				end

				if ui.pauseOverlayState and (ui.pauseOverlayState.settingsMode or ui.pauseOverlayState.active) then
					v18 = true
				end

				if ui._infoOverlayUnit then
					v18 = true
				end

				if ui.battlefield and ui.battlefield.gameOver then
					v18 = true
				end

				if ui.battlefield and ui.battlefield.imprintModal and ui.battlefield.imprintModal.active then
					v18 = true
				end

				if p3 == "codex" then
					v18 = not p2.live
				end
			end

			if v8 ~= -9999 and not v18 and not v14 and v52 <= v8 and v8 < v52 + v12 and v62 <= v9 and v9 < v62 + v13 and (not _G.Render2 or not _G.Render2.overSideWindow or not _G.Render2.overSideWindow(ui, p3, v8, v9)) then
				v17 = true
			end

			if v18 then
				v17 = false
				v7.hard = false
				v7.u = 0
			end

			v7.hard = v17
			v7.u = (v7.u or 0) + ((v17 and 1 or 0) - (v7.u or 0)) * 0.25
			v22 = v52 - math.floor((p4 and (ui2.hover and ui2.hover.shiftLeftPx or 4) or 0) * (v7.u or 0) + 0.5)
			v23 = v62
			v24 = 1
			v25 = 1

			if p3 == "shop" and p4 and ui and ui._shopRefreshAnim then
				v27 = love.timer.getTime()

				if v27 - (ui._shopRefreshAnim.startT or v27) <= (v26.duration or 4) then
					v24 = 1 + 0.15 * math.abs(math.sin(v28 * 3))
					v25 = 0.5 + 0.5 * math.abs(math.sin(v28 * 10))
				else
					ui._shopRefreshAnim = nil
				end
			end

			v26 = (p3 == "shop" or p3 == "stone") and p3 or nil

			if v26 and ui._bfSecDenyShake and ui._bfSecDenyShake[v26] and v27.t0 and v27.dur then
				if love.timer.getTime() - (v27.t0 or 0) <= (v27.dur or 0) then
					v23 = v62 + math.floor(math.sin(2 * math.pi * (v27.freq or 14) * v29) * (v27.amp or 3) * (1 - math.max(0, math.min(1, v29 / math.max(0.0001, v27.dur)))) + 0.5)
				elseif ui._bfSecDenyShake then
					ui._bfSecDenyShake[v26] = nil
				end
			end

			love.graphics.setColor(1, 1, 1, v4 * v25)

			v28 = v42 * v24
			v29 = v22
			v30 = v23

			if v24 ~= 1 then
				v29 = v22 + v12 / 2 - p1:getWidth() * v28 / 2
				v30 = v23 + v13 / 2 - p1:getHeight() * v28 / 2
			end

			love.graphics.draw(p1, math.floor(v29 + 0.5), math.floor(v30 + 0.5), 0, v28, v28)

			if p3 == "stone" and v16 then
				require("src.ui.effects").stone_ready.draw(p1, math.floor(v29 + 0.5), math.floor(v30 + 0.5), v28, love.timer.getTime(), v4 * v25)
			end

			if v15 and Controller.badge and not v14 then
				Controller.badge(v15, p1, math.floor(v29 + 0.5), math.floor(v30 + 0.5), v28, v28, {
					corner = "tr",
					alpha = v4,
					keyAction = v162
				})
			end
		end

		v18 = p3.ui and v12 == p3.ui.battlefieldSectionDark or false
		v19 = p3.ui and v13 == p3.ui.shopSectionDark or false
		v20 = p3.ui and v14 == p3.ui.stoneSectionDark or false
		v21 = 382
		v22 = 382
		v23 = 382

		if v6 then
			v23 = 376
		elseif v5 then
			v22 = 376
		else
			v21 = 376
		end

		v26 = ui2.stone
		v24 = ui2.battlefield and {
			anchor = v24.anchor,
			x = v21,
			y = v24.y,
			scale = v24.scale
		}
		v25 = ui2.shop and {
			anchor = v25.anchor,
			x = v22,
			y = v25.y,
			scale = v25.scale or 1
		}

		if isSystemUnlocked then
			v26 = v26 and {
				anchor = v26.anchor,
				x = v23,
				y = v26.y,
				scale = v26.scale
			}
		end

		v17(v12, v24, "battlefield", v18)
		v17(M.shopSectionImage(ui, p3, v13), v25, "shop", v19)

		if isSystemUnlocked then
			v17(v14, v26, "stone", v20)
		end

		if M.codexSectionRect(ui, p2, p3) then
			ui._bfSecHover.codex = ui._bfSecHover.codex or {
				u = 0,
				hard = false
			}

			v17(v27.img, {
				anchor = "battlefield-top-left",
				x = v27.x - p2.x,
				y = v27.y - p2.y,
				scale = v27.scale,
				live = v27.live
			}, "codex", true)
		elseif ui._bfSecHover.codex then
			ui._bfSecHover.codex.hard = false
			ui._bfSecHover.codex.u = 0
		end

		if not v12 and ui2.battlefield then
			v27 = ui2.battlefield.scale or 1
			v28, v29 = fn86(ui2.battlefield, nil)
			v30 = 64 * v27
			v31 = 24 * v27

			love.graphics.setColor(0.18, 0.16, 0.14, v4 * 0.9)
			love.graphics.rectangle("fill", v28, v29, v30, v31, 4, 4)
			love.graphics.setColor(0.42, 0.3, 0.17, v4)
			love.graphics.rectangle("line", v28 + 0.5, v29 + 0.5, v30 - 1, v31 - 1, 4, 4)

			if ui and ui.fontTitle or love.graphics.getFont() then
				v33 = M.localizedText("section_battlefield")

				love.graphics.print(v33, math.floor(v28 + (v30 - v32:getWidth(v33)) / 2 + 0.5), math.floor(v29 + (v31 - v32:getHeight()) / 2 + 0.5))
			end
		end

		if not v13 and ui2.shop then
			v27 = ui2.shop.scale or 1
			v28, v29 = fn86(ui2.shop, nil)
			v30 = 64 * v27
			v31 = 24 * v27

			love.graphics.setColor(0.18, 0.16, 0.14, v4 * 0.9)
			love.graphics.rectangle("fill", v28, v29, v30, v31, 4, 4)
			love.graphics.setColor(0.42, 0.3, 0.17, v4)
			love.graphics.rectangle("line", v28 + 0.5, v29 + 0.5, v30 - 1, v31 - 1, 4, 4)

			if ui and ui.fontTitle or love.graphics.getFont() then
				v33 = M.localizedText("section_shop")

				love.graphics.print(v33, math.floor(v28 + (v30 - v32:getWidth(v33)) / 2 + 0.5), math.floor(v29 + (v31 - v32:getHeight()) / 2 + 0.5))
			end
		end

		if isSystemUnlocked and not v14 and ui2.stone then
			v27 = ui2.stone.scale or 1
			v28, v29 = fn86(ui2.stone, nil)
			v30 = 64 * v27
			v31 = 24 * v27

			love.graphics.setColor(0.18, 0.16, 0.14, v4 * 0.9)
			love.graphics.rectangle("fill", v28, v29, v30, v31, 4, 4)
			love.graphics.setColor(0.42, 0.3, 0.17, v4)
			love.graphics.rectangle("line", v28 + 0.5, v29 + 0.5, v30 - 1, v31 - 1, 4, 4)

			if ui and ui.fontTitle or love.graphics.getFont() then
				v33 = M.localizedText("stone_panel_title")

				love.graphics.print(v33, math.floor(v28 + (v30 - v32:getWidth(v33)) / 2 + 0.5), math.floor(v29 + (v31 - v32:getHeight()) / 2 + 0.5))
			end
		end

		love.graphics.setColor(1, 1, 1, 1)
	end
M.hitTestBattlefieldSectionIcons = function (ui, p2, p3, p4, p5)
		local ui2, v6, fn89, v8, v9, isSystemUnlocked, v11, v12
		ui2 = ui and ui.battlefieldSections
		local v13, v14, v16, v17, v18, v19, v20, v21
		local v22, v23, v24, v25, v26, v28, v31
		if not ui or not ui.battlefieldSections or not ui2.enabled or not p2 or not p3 or not p3.ui then
			return nil
		end

		if _G.Render2 and _G.Render2.overSideWindow and _G.Render2.overSideWindow(ui, p3, p4, p5) then
			return nil
		end

		if ui and ui._tutorialBlockNonSlot and not ui._tutorialShopIntroFocus and not ui._tutorialBattleReturnFocus then
			return nil
		end

		if ui and ui.pauseOverlayState and (ui.pauseOverlayState.settingsMode or ui.pauseOverlayState.active) then
			return nil
		end

		if ui and ui._coreSelect and ui._coreSelect.active then
			return nil
		end

		if ui and ui._promotionSelect and ui._promotionSelect.active then
			return nil
		end

		if ui and ui.battlefield and ui.battlefield.gameOver then
			return nil
		end

		v6 = ui and ui._coinPopupsActive

		fn89 = function(p1, p2)
			local v2, v3, v4, v5, v6, v7, v8
			if not p1 then
				return nil
			end

			v2 = p1.anchor or "battlefield-top-left"
			v3 = p2.x
			v4 = p2.y
			v5 = p2.w
			v6 = p2.h
			v7, v8 = nil

			return v7, v2 == "battlefield-top-left" and v4 + (p1.y or 0) or v2 == "battlefield-top-right" and v4 + (p1.y or 0) or v2 == "battlefield-bottom-left" and v4 + v6 - (p2 and p2:getHeight() or 0) * (p1.scale or 1) - (p1.y or 0) or v2 == "battlefield-bottom-right" and v4 + v6 - (p2 and p2:getHeight() or 0) * (p1.scale or 1) - (p1.y or 0) or v4 + (p1.y or 0)
		end

		v8 = ui and ui._shopMode or false
		v9 = ui and ui._stoneMode or false
		isSystemUnlocked = require("src.game.stone").isSystemUnlocked(ui and ui.battlefield)

		if ui and ui._promotionSelect and ui._promotionSelect.active then
			v8 = false
			v9 = false
		end

		v12 = ui2.preBattleLockSecs or 3
		v13 = nil

		v11 = ui and ui._waveTimer or ui and ui.battlefield and ui.battlefield.waveTimer

		if v11 and v11.dur and v11.dur > 0 then
			v13 = (v11.dur or 0) - (v11.t or 0)
		end

		v14 = v13 and v13 <= v12
		v16 = ui and ui._shopModeLockUntil and love.timer.getTime() <= ui._shopModeLockUntil or false
		v17, v18, v19 = nil
		if v9 then
			v17 = p3.ui.battlefieldSectionDark or p3.ui.battlefieldSection
			v18 = p3.ui.shopSectionDark or p3.ui.shopSection
			v19 = p3.ui.stoneSection or p3.ui.stoneSectionDark
		elseif v8 then
			v17 = p3.ui.battlefieldSectionDark or p3.ui.battlefieldSection
			v18 = p3.ui.shopSection or p3.ui.shopSectionDark
			v19 = p3.ui.stoneSectionDark or p3.ui.stoneSection
		else
			v17 = p3.ui.battlefieldSection or p3.ui.battlefieldSectionDark
			v18 = p3.ui.shopSectionDark or p3.ui.shopSection
			v19 = p3.ui.stoneSectionDark or p3.ui.stoneSection
		end

		if not isSystemUnlocked then
			v19 = nil
		end

		v20 = function(p1, p2)
			local v2, v3, v4, v7, v8
			if not p1 or not p2 then
				return false
			end

			v2 = p2.scale or 1
			v3, v4 = fn89(p2, p1)

			if not v3 then
				return false
			end

			v7 = math.floor(p1:getWidth() * v2 + 0.5)
			v8 = math.floor(p1:getHeight() * v2 + 0.5)

			if _G.Render2 and _G.Render2.overSideWindow and _G.Render2.overSideWindow(ui, p3, v3 + v7 * 0.5, v4 + v8 * 0.5) then
				return false
			end

			return v3 <= p4 and p4 < v3 + v7 and v4 <= p5 and p5 < v4 + v8
		end

		v21 = 382
		v22 = 382
		v23 = 382

		if v9 then
			v23 = 376
		elseif v8 then
			v22 = 376
		else
			v21 = 376
		end

		v26 = ui2.stone
		v24 = ui2.battlefield and {
			anchor = v24.anchor,
			x = v21,
			y = v24.y,
			scale = v24.scale
		}
		v25 = ui2.shop and {
			anchor = v25.anchor,
			x = v22,
			y = v25.y,
			scale = v25.scale or 1
		}

		if isSystemUnlocked then
			v26 = v26 and {
				anchor = v26.anchor,
				x = v23,
				y = v26.y,
				scale = v26.scale
			}
		end

		if v20(v17, v24) then
			return "battlefield"
		end

		if v6 then
			return nil
		end

		v28 = v20(v19, v26)

		if ui and ui._stoneActivated and ui._stoneActivated.active then
			return nil
		end

		if (v16 or v14) and v28 then
			ui._bfSecDenyShake = ui._bfSecDenyShake or {}
			v31 = ui2.preBattleClickShakeHz or 10
			ui._bfSecDenyShake.stone = {
				t0 = love.timer.getTime(),
				dur = math.max(0.05, (ui2.preBattleClickShakeCycles or 2) / math.max(0.001, v31)),
				amp = ui2.preBattleClickShakeAmp or 2,
				freq = v31
			}

			return nil
		end

		if v28 then
			return "stone"
		end

		if (v16 or v14) and v20(v18, v25) then
			ui._bfSecDenyShake = ui._bfSecDenyShake or {}
			v31 = ui2.preBattleClickShakeHz or 10
			ui._bfSecDenyShake.shop = {
				t0 = love.timer.getTime(),
				dur = math.max(0.05, (ui2.preBattleClickShakeCycles or 2) / math.max(0.001, v31)),
				amp = ui2.preBattleClickShakeAmp or 2,
				freq = v31
			}

			return nil
		end

		if not ui or not ui._promotionSelect or not ui._promotionSelect.active then
			if v20(v18, v25) then
				return "shop"
			end
		elseif v20(v18, v25) then
			ui._bfSecDenyShake = ui._bfSecDenyShake or {}
			v31 = ui2.preBattleClickShakeHz or 10
			ui._bfSecDenyShake.shop = {
				t0 = love.timer.getTime(),
				dur = math.max(0.05, (ui2.preBattleClickShakeCycles or 2) / math.max(0.001, v31)),
				amp = ui2.preBattleClickShakeAmp or 2,
				freq = v31
			}

			return nil
		end

		return nil
	end
M.isCoreSelectAtCapacity = function (p1)
		return coreSelect.isFull(p1, cores)
	end
M.drawCoreSelectModal = function (ui, p2)
		local fn94, unit, v4, v5, v6, v7, v8, v9
		local v10, v11, v12, v13, v15, v16, v18, v19
		local v20, fn96, v22, v23, v24, v25, v26, v27
		local v28, v29, v30, v31, v32, v33, v34, v35
		local v36, v37, v38, v39, coreButton, v41, v42, v43
		local v44, v45, v46, fn117, v48, v49, v50, textFit
		local v52, v53, v54, v55, v56, v57, v58, v59
		local v60, v61, v62, v63, v64, v65, v66, v70
		local v71, v72, fn121, v74, v75
		if not ui or not ui._coreSelect or not ui._coreSelect.active then
			if ui then
				ui._coreJokerTooltipState = nil
			end

			return
		end

		fn94 = function(p1, p2)
			local v2
			if type(p1) == "string" or v2 == "number" then
				return tostring(p1)
			end

			return tostring(p2 or "")
		end

		unit = p2 and p2.ui and p2.ui.scrollScreen

		if not (p2 and p2.ui and p2.ui.scrollScreen) then
			return
		end

		if ui._coreMsg and ui._coreMsg.phase == "idle" and (not ui._coreSelect or ui._coreSelect.mode ~= "detail" and not ui._coreSelect.fromCountdown) then
			ui._coreSelect = nil

			return
		end

		love.graphics.setScissor()
		love.graphics.push("all")
		love.graphics.setColor(0, 0, 0, 0.65)
		love.graphics.rectangle("fill", 0, 0, ui and ui.virtual and ui.virtual.W or love.graphics.getWidth(), ui and ui.virtual and ui.virtual.H or love.graphics.getHeight())

		v4 = ui and ui.virtual and ui.virtual.W or love.graphics.getWidth()
		v5 = ui and ui.virtual and ui.virtual.H or love.graphics.getHeight()
		v6 = love.timer.getTime()
		v7 = ui._coreSelect
		v7.speed = v7.speed or (ui and ui.coreSelect or {}).animationFrameSec or 0.07
		v7.frames = unit.frames or 4

		if v7.mode ~= "detail" then
			v7.left = v7.left or {
				frame = 1,
				done = false,
				started = v7.startT or v6
			}
			v7.mid = v7.mid or {
				frame = 1,
				done = false
			}
			v7.right = v7.right or {
				frame = 1,
				done = false
			}
		else
			v7.left = nil
			v7.right = nil
			v7.mid = v7.mid or {
				frame = 1,
				done = false,
				started = v7.startT or v6
			}
		end

		v9 = function(p1)
			local v2
			if not p1.started then
				return 1
			end

			if v7.frames <= math.min(v7.frames, math.floor(math.max(0, v6 - (p1.started or v6)) / math.max(1e-06, v7.speed)) + 1) then
				v2 = v7.frames
				p1.done = true
			end

			p1.frame = v2

			return v2
		end

		if v7.mode ~= "detail" then
			if v7.left and not v7.left.done then
				v9(v7.left)
			end

			if v7.left and v7.left.done and not v7.mid.started then
				v7.mid.started = v6
			end

			if v7.mid and v7.mid.started and not v7.mid.done then
				v9(v7.mid)
			end

			if v7.mid and v7.mid.done and not v7.right.started then
				v7.right.started = v6
			end

			if v7.right and v7.right.started and not v7.right.done then
				v9(v7.right)
			end
		elseif v7.mid and v7.mid.started and not v7.mid.done then
			v9(v7.mid)
		end

		v8 = ui and ui.coreSelect or {}
		v10 = unit.frameW
		v12 = v8.scale or 2
		v13 = v8.gap or 8
		v15 = math.floor((v4 - (v10 * v12 * 3 + v13 * 2)) / 2 + 0.5)
		v16 = math.floor((v5 - unit.frameH * v12) / 2 + 0.5) + math.floor((v8.yOffsetPx or 0) + 0.5)
		v18 = v15
		v19 = v15 + v10 * v12 + v13
		v20 = v15 + (v10 * v12 + v13) * 2

		fn96 = function(p1, p2)
			local v2, v5
			if not p1 or not p1.started or p1.done then
				return 0, 0
			end

			v2 = v6
			v5 = 1

			return math.floor(v5 * math.sin(2 * math.pi * 2.2 * v2 + p2) + 0.5), math.floor(v5 * math.sin(2 * math.pi * 3.3 * v2 + p2 * 0.7) + 0.5)
		end

		love.graphics.setColor(1, 1, 1, 1)

		v22 = function(p1, p2, p3)
			local v3, v4, v5, v6, v72, v8, v9, v102
			local v112, v122, v13, v14, v15, v162, v17, v182
			local v192, v24, v25, v26, v27, v28, v29, v32
			local v33, v40, v41, v42, v43
			if unit.quads[math.max(1, math.min(v7.frames, p1.frame or 1))] then
				v7._hoverState = v7._hoverState or {
					left = {
						u = 0,
						hard = false
					},
					mid = {
						u = 0,
						hard = false
					},
					right = {
						u = 0,
						hard = false
					}
				}
				v5 = ui and ui.coreSelect and ui.coreSelect.hover or ui and ui.classCard and ui.classCard.hover or {
					liftPx = 6,
					leaveExpandPx = 2,
					insetEnterPx = 6
				}
				v6 = v5.liftPx or 6
				v72 = v5.insetEnterPx or 6
				v8 = v5.leaveExpandPx or 2
				v9 = ui and ui.tooltip and ui.tooltip.mouseX or -9999
				v102 = ui and ui.tooltip and ui.tooltip.mouseY or -9999
				v112 = false
				v13 = v7._hoverState[p2 == v18 and "left" or p2 == v19 and "mid" or "right"]
				v14, v15 = fn96(p1, p3)
				v162 = p2 + v14
				v17 = v16 + v15
				v182 = v7 and (v7.disableHover or v7.mode == "detail") and true or false

				if #(cores.getActive and v192() or {}) >= (ui and ui.coreCountDisplay and ui.coreCountDisplay.max or 8) then
					v182 = true
				end

				if v7.offers and v7.offers[v122 == "left" and 1 or v122 == "mid" and 2 or 3] and v24.greyed then
					v182 = true
				end

				if not v182 and p1.done and unit.imageData and v9 ~= -9999 then
					v25 = v10 * v12
					v26 = v11 * v12

					v28 = function(p1, p2, p3, p4, p5, p6)
						return p3 <= p1 and p1 < p3 + p5 and p4 <= p2 and p2 < p4 + p6
					end

					if not (v13.hard and true or false) and v28(v9, v102, v162 + v72, v17 + v72, v25 - v72 * 2, v26 - v72 * 2) or v28(v9, v102, v162 - v8, v17 - v8, v25 + v8 * 2, v26 + v8 * 2) then
						v33 = (v102 - v17) / v12

						if (v9 - v162) / v12 >= 0 and v33 >= 0 and v32 < v10 and v33 < v11 then
							v40, v41, v42, v43 = unit.imageData:getPixel((v3 - 1) * v10 + math.floor(v32 + 0), 0 + math.floor(v33 + 0))

							if (v43 or 0) > 0.05 then
								v112 = true
							end
						end
					end
				end

				v13.hard = v112
				v13.u = (v13.u or 0) + ((v112 and p1.done and 1 or 0) - (v13.u or 0)) * 0.25
				v26 = -math.floor(v6 * (v13.u or 0) + 0.5)

				if v7._denyShake and v27.which == v122 and v27.t0 and v27.dur and v27.amp and v27.freq then
					if math.max(0, love.timer.getTime() - (v27.t0 or 0)) > (v27.dur or 0.35) then
						v7._denyShake = nil
					else
						v162 = v162 + math.floor(math.sin(2 * math.pi * (v27.freq or 14) * v29) * (v27.amp or 3) * (1 - v29 / math.max(0.0001, v27.dur)) + 0.5)
					end
				end

				love.graphics.draw(unit.image, v4, v162, v17 + v26, 0, v12, v12)

				v7._cardPos = v7._cardPos or {
					left = {},
					mid = {},
					right = {}
				}
				v7._cardPos[v122].x = v162
				v7._cardPos[v122].y = v17 + v26
				v7._cardPos[v122].done = p1.done and true or false

				if not v182 and (v13.u or 0) > 0.01 and getImageOutlineShader() then
					love.graphics.setShader(v27)
					v27:send("texelStep", {
						1 / ((unit.iw or unit.image:getWidth()) * v12),
						1 / ((unit.ih or unit.image:getHeight()) * v12)
					})
					v27:send("outlineColor", {
						0.9294117647058824,
						0.9019607843137255,
						0.9529411764705882,
						1
					})
					v27:send("threshold", 0.01)
					v27:send("radiusPx", v5.outlineRadiusPx or 2)
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(unit.image, v4, v162, v17 + v26, 0, v12, v12)
					love.graphics.setShader()
				end
			end
		end

		if v7.left then
			v22(v7.left, v18, 0.61)
		end

		if v7.mid then
			v22(v7.mid, v19, 1.73)
		end

		if v7.right then
			v22(v7.right, v20, 2.47)
		end

		v23 = ui._coreSelect.offers or {}
		v24 = {
			{
				idx = 1,
				slot = v7.left,
				x = v18
			},
			{
				idx = 2,
				slot = v7.mid,
				x = v19
			},
			{
				idx = 3,
				slot = v7.right,
				x = v20
			}
		}
		v25 = nil
		v26 = ui and ui.tooltip and ui.tooltip.mouseX or -9999
		v27 = ui and ui.tooltip and ui.tooltip.mouseY or -9999

		v28 = function(item, p2, p3, p4)
			local v4, v5, v6, v72, v8, v9, item2, v112
			local v12, v13, v14, v15, v162, v17, v18, v19
			local v20, v21, v22, v23, v24, v252, v262, v272
			local v28, v29, v30, v31, v32, v33, v34, v35
			local fn99, fn114, fn101, fn102, fn103, fn110, v42, v43
			local v44, v45, v46, v47, v48, v49, textFit, v51
			local v52, v53, v54, v55, v56
			if not item then
				return
			end

			if not p3 or not p3.done then
				return
			end

			v4 = ui and ui.coreSelect or {}
			v5 = v4.scale or 2
			v72 = v7._cardPos and p4 and v6[p4]
			item2 = v4.content or {}
			v112 = item2.padPx ~= nil and item2.padPx or 8 * v5
			v12 = (v72 and v72.x or p2) + v112
			v13 = (v72 and v72.y or v16) + v112
			v14 = v10 * v5 - v112 * 2
			v15 = v11 * v5 - v112 * 2

			if cores.getIcon(item) then
				v17 = item2.icon or {}
				v18 = v17.sizePx or 16 * v5
				v20 = v8 + math.floor((v10 * v5 - v18) / 2 + 0.5) + (v17.x or 0)
				v262, v272 = cores.getRarity(item)

				require("src.ui.widgets").core_rim.draw(item, v20, v13 + (v17.y or 0), v18 / math.max(1, v162:getWidth()), v18 / math.max(1, v162:getHeight()), 0, 0, v272 or {
					1,
					1,
					1,
					1
				}, 1)
				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.draw(v162, v20, v21, 0, v24, v252)
				require("src.ui.flow").machine_select.drawFavoriteMark(item, v20, v21, v18)
			end

			v162 = item2.name or {}

			if ui and ui.fontTitle or love.graphics.getFont() then
				love.graphics.setFont(v17)
			end

			love.graphics.setColor(v162.color or {
				0.1843137255,
				0.1843137255,
				0.1843137255,
				1
			})

			v19 = v13 + (v162.y or 0)

			if not (item and item.key and language.getCoreName(item.key, item.nameKo or item.name, _G.currentGameLang or "ko") or nil) then
				v21 = item and (item.nameKo or item.name) or item.key or language.getText("keyword_core", v20)

				if (not item or not item.nameKo) and v21 and tostring(v21):match("^(.-)%s*%b()%s*$") and #v22 > 0 then
					v21 = v22:gsub("%s+$", "")
				end
			end

			v21 = fn94(v21, item and item.key or language.getText("keyword_core", v20))
			v22 = v10 * v5
			v23 = v162.maxW or v22 - 97
			v252 = v162.x or 0
			v252 = require("src.ui.widgets").text_fit
			v262 = v17 or love.graphics.getFont()

			v252.draw(v252.fit(v21, v23, v262, {}), v8 + math.floor(v22 / 2 + 0.5) + v252 - math.floor(v23 / 2 + 0.5), v19, v23, slotMeasureUiTextHeight(v262), {
				align = "center",
				key = "core_name:" .. v21
			})

			v22, v23 = cores.getRarity(item)
			v252, v262 = nil

			if (item2.rarity or {}).y ~= nil then
				v262 = v9 + (v24.y or 0)
			else
				v272 = v24.gapPx ~= nil and v24.gapPx or 2 * v5

				if slotMeasureUiTextHeight(v17) <= 0 then
					v28 = 12
				end

				v262 = v19 + v28 + v272
			end

			v252 = v8 + math.floor(v10 * v5 / 2 + 0.5) - math.floor(slotMeasureUiTextWidth(v17 or love.graphics.getFont(), fn94(v22, item and item.rarity or "")) / 2 + 0.5) + (v24.x or 0)

			love.graphics.setColor(v23 or {
				1,
				1,
				1,
				1
			})
			love.graphics.print(v31, v252 - 1, v262)
			love.graphics.print(v31, v252 + 1, v262)
			love.graphics.print(v31, v252, v262 - 1)
			love.graphics.print(v31, v252, v262 + 1)
			love.graphics.setColor(v24.color or {
				1,
				1,
				1,
				1
			})
			love.graphics.print(v31, v252, v262)

			if v24.y == nil then
				if slotMeasureUiTextHeight(v17) <= 0 then
					v29 = 12
				end

				v13 = v262 + v29 + 2 * v5
			end

			v22 = item2.desc or {}

			if ui and ui.font or love.graphics.getFont() then
				love.graphics.setFont(v23)
			end

			v24 = v22.color or {
				0.1843137255,
				0.1843137255,
				0.1843137255,
				1
			}
			v252 = v22.numberColor or item2.numberColor or {
				0.8431372549,
				0.6941176471,
				0.2901960784,
				1
			}
			v262 = v22.numberShadow
			v272 = _G.currentGameLang or "ko"
			v28 = tostring(language.getCoreDesc(item and item.key, tostring(item and item.desc or ""), v272) or ""):gsub("(%{[%w_%-]+%.png%})%s+([%+%-]?%d)", "%1%2")
			v29 = item and item.descHighlights
			v31 = {}
			v32 = {}
			v33 = v22.symbolColor or {
				0.027450980392156862,
				0.37254901960784315,
				0.47843137254901963,
				1
			}
			v34 = ipairs
			fn99 = ({
				ko = {
					"심볼"
				},
				en = {
					"symbols",
					"symbol"
				},
				ja = {
					"シンボル"
				},
				zh = {
					"符号"
				},
				["zh-Hant"] = {
					"符號"
				}
			})[v272] or {}

			for fn114, fn101 in v34(fn99) do
				v31[#v31 + 1] = fn101
				v32[fn101] = v33
			end

			v34 = ipairs
			fn99 = v29 and v29[v272] or {}

			for fn114, fn101 in v34(fn99) do
				v31[#v31 + 1] = fn101
				v32[fn101] = v29.color or v33
			end

			v34 = {
				["gold.png"] = p2 and p2.tooltipStatIcons and p2.tooltipStatIcons.gold or nil,
				["essence.png"] = p2 and p2.tooltipStatIcons and p2.tooltipStatIcons.essence or nil,
				["pwr.png"] = p2 and p2.tooltipStatIcons and p2.tooltipStatIcons.pwr or nil,
				["middle.png"] = p2 and p2.tooltipStatIcons and p2.tooltipStatIcons.middle or nil,
				["joker_tooltip.png"] = p2 and p2.tooltipStatIcons and p2.tooltipStatIcons.joker_tooltip or nil
			}
			v35 = {
				["middle.png"] = true
			}

			fn99 = function(p1)
				local v1
				if not p1 then
					return 1
				end

				if slotMeasureUiTextHeight(v23) <= 0 then
					v1 = 12
				end

				return math.max(1, math.floor(math.max(1, v1 * 1.18) / math.max(1, p1:getHeight()) + 0.5))
			end

			fn114 = function(p1)
				local v1, v2, v3, v4, v5
				if v34[p1] then
					return math.floor(v1:getWidth() * fn99(v1) + 0.5) + iconGapPx
				end

				v2 = "{" .. tostring(p1 or "") .. "}"
				v3 = rawget(_G, "measureChineseMixedTextWidth")

				if v23 and type(v3) == "function" then
					v4, v5 = pcall(v3, v2, v23)

					if v4 and type(v5) == "number" then
						return v5
					end
				end

				return v23 and v23:getWidth(v2) or 0
			end

			fn101 = function(p1)
				local v1, v2, v3
				p1 = tostring(p1 or "")
				v1 = rawget(_G, "measureChineseMixedTextWidth")

				if v23 and type(v1) == "function" then
					v2, v3 = pcall(v1, p1, v23)

					if v2 and type(v3) == "number" then
						return v3
					end
				end

				return v23 and v23:getWidth(p1) or 0
			end

			fn102 = function(p1)
				local v1, v2, v3, v4, v5
				v1 = 0
				v2 = 1

				while v2 <= #p1 do
					v3, v4, v5 = string.find(p1, "{([%w_%-]+%.png)}", v2)

					if not v3 then
						v1 = v1 + fn101(p1:sub(v2))

						break
					end

					if v2 < v3 then
						v1 = v1 + fn101(p1:sub(v2, v3 - 1))
					end

					v1 = v1 + fn114(v5)
					v2 = v4 + 1
				end

				return v1
			end

			fn103 = function(p1, p2, p3)
				return require("src.ui.widgets").text_wrap.wrap(p2, p3, fn102, true)
			end

			fn110 = function(p1, p2, p3)
				local v3, v4, fn104, fn105, fn106, fn107, fn108, v10
				local v11, v12, v13, v14, v15, v16, v17, v18
				local v19, v20, v21, v232, v242, v252, v262, v272
				if p1 == "" then
					return
				end

				v3, v4 = nil

				fn104 = function(p1)
					return tostring(p1 or ""):match("[%z-\\xc2-\\xf4][\\x80-\\xbf]*")
				end

				fn105 = function(p1)
					local v1, v2, v4, v5
					v1 = nil
					v2 = tostring
					v4 = p1 or ""
					v5 = "[%z-\\xc2-\\xf4][\\x80-\\xbf]*"

					for v5 in v2(v4):gmatch(v5) do
						v1 = v5
					end

					return v1
				end

				fn106 = function(p1)
					if type(p1) ~= "string" or p1 == "" then
						return nil
					end

					if #p1 ~= 1 or p1:byte() > 127 then
						return "nonAscii"
					end

					if p1:match("%s") then
						return "space"
					end

					return "ascii"
				end

				fn107 = function(p1)
					local v1
					if not require("src.data.font_resolver").isChinese() then
						return 0
					end

					v1 = fn106(fn104(p1))

					if not v3 or not v1 or v1 == "space" then
						return 0
					end

					if v3 ~= "nonAscii" ~= (v1 ~= "nonAscii") then
						return 2
					end

					if v4 == "%" then
						return 2
					end

					return 0
				end

				fn108 = function(p1, p2, p3)
					if p1 == "" then
						return
					end

					p2 = p2 + fn107(p1)

					if p3 and p3.color then
						love.graphics.setColor(p3.color)
						love.graphics.print(p1, p2 + (p3.dx or 1), p3 + (p3.dy or 1))
					end

					love.graphics.setColor(p2)
					love.graphics.print(p1, p2, p3)

					p2 = p2 + fn101(p1)
					v4 = fn105(p1) or v4
					v3 = fn106(v4) or v3
				end

				v10 = function(p1, p2, p3)
					local v3, v4, v5, v6, v10, v11, v12, v13
					if p1 == "" then
						return
					end

					if p2 ~= v24 or not v33 or not v31 or #v31 == 0 then
						fn108(p1, p2, p3)

						return
					end

					v3 = 1

					while v3 <= #p1 do
						v4, v5, v6 = nil

						for v10, v11 in ipairs(v31) do
							v12, v13 = string.find(p1, v11, v3, true)

							if v12 and (not v4 or v12 < v4 or v12 == v4 and v5 < v13) then
								v6 = v11
								v5 = v13
								v4 = v12
							end
						end

						if not v4 then
							fn108(p1:sub(v3), v24, p3)

							break
						end

						if v3 < v4 then
							fn108(p1:sub(v3, v4 - 1), v24, p3)
						end

						fn108(p1:sub(v4, v5), v32[v6] or v33, nil)

						v3 = v5 + 1
					end
				end

				v11 = 1

				while v11 <= #p1 do
					v12, v13, v14 = string.find(p1, "{([%w_%-]+%.png)}", v11)
					v15, v16 = string.find(p1, "[%+%-]?%d[%d,%.]*", v11)

					if not v12 and not v15 then
						v10(p1:sub(v11), v24)

						break
					end

					v17 = v12 and (not v15 or v12 < v15)
					v19 = v17 and v13 or v16

					if v11 < (v17 and v12 or v15) then
						v10(p1:sub(v11, v18 - 1), v24)
					end

					if not v17 then
						v10(p1:sub(v18, v19), v25, v26)
					elseif v34[v14] then
						v21 = type(rawget(_G, "getChineseLatinFallbackFont")) == "function" and _G.getChineseLatinFallbackFont(v23) or v23
						v242 = math.floor(p2 + 0.5)
						v252 = p3 + math.floor(((v21 and v21:getHeight() or v23 and v23:getHeight() or 12) - v20:getHeight() * fn99(v20)) * 0.5 + 0.5) + 1

						if not v35[v14] then
							v262 = love.graphics.getShader()

							if getCoreResourceOutlineShader() then
								love.graphics.setShader(v272)
								v272:send("texelStep", {
									1 / math.max(1, v20:getWidth() * v232),
									1 / math.max(1, v20:getHeight() * v232)
								})
								v272:send("outlineColor", {
									0.3,
									0.22,
									0.1,
									1
								})
								v272:send("threshold", 0.02)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(v20, v242, v252, 0, v232, v232)
								love.graphics.setShader(v262)
							end
						end

						love.graphics.setColor(1, 1, 1, 1)
						love.graphics.draw(v20, v242, v252, 0, v232, v232)

						v262 = math.floor(v20:getWidth() * v232 + 0.5)
						v272 = math.floor(v20:getHeight() * v232 + 0.5)

						if v14 == "joker_tooltip.png" and v242 <= v26 and v26 <= v242 + v262 and v252 <= v27 and v27 <= v252 + v272 then
							v25 = {
								x = v242,
								y = v252,
								w = v262,
								h = v272
							}
						end

						p2 = p2 + v262 + iconGapPx
						v3, v4 = nil
					else
						v10(p1:sub(v18, v19), v24)
					end

					v11 = v19 + 1
				end
			end

			v42 = v22.wrapW or v14
			v43 = v12 + (v22.x or 0)
			v44 = v13 + (v22.y or 0)
			v45 = v22.lineGapPx ~= nil and v22.lineGapPx or 2 * v5
			v46 = item2.duration or {}
			v48 = v46.y ~= nil and v9 + v46.y or v9 + v11 * v5 - math.max(1, slotMeasureUiTextHeight(ui and ui.font or v23)) - (v46.bottomPadPx ~= nil and v46.bottomPadPx or 6 * v5)

			if coreSelect.isManualUse(item) or item and item.targetSelect then
				v48 = v48 - v47 - (v46.manualHintGapPx ~= nil and v46.manualHintGapPx or 3 * v5)
			end

			v49 = math.max(12, v48 - 6 - v44)
			textFit = require("src.ui.widgets").text_fit
			v7._descriptionFits = v7._descriptionFits or {}

			if not v7._descriptionFits[p4] then
				v7._descriptionFits[p4] = {
					wrap = function (p1, p2, p3)
						return v51.currentWrap(p1, p2, p3)
					end
				}
			end

			v51.currentWrap = function(p1, p2, p3)
				v23 = p3 and p3.font or v23
				v23 = v23

				return fn103(v23, p1, p2 / (p3 and p3.scale or 1))
			end

			v55 = textFit.fitBlock(v28, v42, v49, v23, {
				inkBottomPx = 3,
				allowSmall = false,
				lineH = math.max(1, slotMeasureUiTextHeight(v23)) + math.max(0, math.floor(v45 + 0.5)),
				lang = v272,
				wrap = v51.wrap
			})

			while v55.scroll and v53 > 2 do
				v54.lineH = v52 + v53 - 1
				v55 = textFit.fitBlock(v28, v42, v49, v23, v54)
			end

			if v55.scroll then
				v54.allowSmall = true
				v55 = textFit.fitBlock(v28, v42, v49, v23, v54)
			end

			textFit.drawBlock(v55, v43, v44, v42, v49, {
				key = "core_description:" .. tostring(item.key) .. ":" .. v272,
				draw = function (p1, p2, p3, p4)
					v23 = p4.font or v23

					love.graphics.push("all")
					love.graphics.setFont(v23)
					love.graphics.translate(p2, p3)
					love.graphics.scale(p4.scale or 1, p4.scale or 1)
					fn110(p1, 0, 0)
					love.graphics.pop()

					v23 = v23
				end
			})

			v22 = item2.duration or {}

			if ui and ui.font or love.graphics.getFont() then
				love.graphics.setFont(v23)
			end

			v24 = v22.labelColor or {
				0.5411764706,
				0.4784313725,
				0.3725490196,
				1
			}
			v252 = v22.valueColor or {
				0.3098039216,
				0.2705882353,
				0.2156862745,
				1
			}
			v262 = _G.currentGameLang or "ko"
			v272 = fn94(language.getText("core_trigger_label", v262), "")
			v28 = fn94(language.getCoreTrigger(item and item.key, tostring(item.triggerText or "상시"), v262), item and item.triggerText or "")

			if (ui._coreSelect and ui._coreSelect.mode == "detail" and item and require("src.game.cores").echo_shell.targetKey() == item.key and item.key ~= "MercContract" or false) and v28:find("1", 1, true) then
				v28 = fn94(language.getText(item.key == "JokerGrin" and "echo_shell_trigger_twice_units" or "echo_shell_trigger_twice", v262), v28)
			end

			v30 = nil

			if not rawget(_G, "Controller") or not v31.isPad or not v31.isPad() or not v31.glyphRowSize then
				v31 = nil
			end

			if item and item.targetSelect then
				v30 = fn94(language.getText(v31 and "echo_shell_select_hint_pad" or "echo_shell_select_hint", v262), "")
			elseif coreSelect.isManualUse(item) then
				v30 = fn94(language.getText(v31 and "core_manual_use_hint_pad" or "core_manual_use_hint", v262), "")
			end

			v32, v33 = nil

			if v22.y == nil then
				v34 = v22.bottomPadPx ~= nil and v22.bottomPadPx or 6 * v5

				if slotMeasureUiTextHeight(v23) <= 0 then
					v35 = 12
				end

				v33 = v9 + v11 * v5 - v35 - v34
			else
				v33 = v9 + (v22.y or 0)
			end

			v35 = math.max(1, v10 * v5 - (item2.padPx or 8 * v5) * 2 - 40)
			fn99 = {
				scale = 1,
				outline = false,
				iconOffsetY = 2,
				font = v23,
				assets = p2,
				bodyColor = v252,
				numberColor = v252,
				iconGapPx = iconGapPx
			}

			if v29 then
				fn99.numberColor = {
					0.8,
					0.34,
					0.12,
					1
				}

				if not v28:find("%d") then
					fn99.bodyColor = fn114
				end
			end

			fn101 = function(p1, p2)
				local v2, v4, v5, v9
				p1 = tostring(p1 or "")

				if not v23 or not v23.getWidth or fn114(p1) <= p2 then
					return p1
				end

				v4 = math.max(0, p2 - fn114(".."))
				v5 = ""
				v9 = "[%z-\\xc2-\\xf4][\\x80-\\xbf]*"

				for v9 in p1:gmatch(v9) do
					if v4 < fn114(v5 .. v9) then
						break
					end

					v5 = v5 .. v9
				end

				if v5 == "" then
					return v2
				end

				return v5 .. v2
			end

			fn103 = 1
			fn110 = nil

			if v35 < slotMeasureUiTextWidth(v23, v272) + (function (p1)
				return __slotRichTextWidthWithStatIcons(p1, fn99)
			end)(v28) then
				v42, v43 = require("src.ui.widgets").text_fit.smallFont(v262, v23)
				v44 = false
				v48 = {
					v42,
					v43,
					""
				}

				for v48, v49 in ipairs({
					{
						v23,
						1,
						""
					},
					{
						v42,
						v43,
						v272
					},
					v48
				}) do
					if v49[1] then
						fn99.scale = v49[2]
						fn99.font = v49[1]

						if v35 >= slotMeasureUiTextWidth(v49[1], v49[3]) * v49[2] + fn114(v28) then
							if v49[1] ~= v23 then
								v33 = v33 + 1
							end

							v272 = v49[3]
							fn103 = v49[2]
							v23 = v49[1]
							v44 = true

							break
						end
					end
				end

				if not v44 then
					fn99.scale = 1
					fn99.font = v23
					v272 = ""

					if v28:find("{", 1, true) then
						v28 = fn101(v28, v35)
					else
						fn110 = v35
					end
				end

				love.graphics.setFont(v23)

				fn102 = math.floor(slotMeasureUiTextWidth(v23, v272) * fn103 + 0.5)
			end

			v43 = fn102 + fn114(v28)
			v44 = v8 + math.floor(v34 / 2 + 0.5)

			if v30 then
				v45 = ui and ui.font or love.graphics.getFont()
				v46 = {}

				for textFit, v51 in pairs(fn99) do
					v46[textFit] = v51
				end

				v46.scale = 1
				v46.font = v45
				v47 = 0
				v48 = 0

				if v31 then
					v49, v48 = v31.glyphRowSize({
						"@inspect"
					})
					v47 = v49 + 3
				end

				v49 = __slotRichTextWidthWithStatIcons(v30, v46) + v47

				if slotMeasureUiTextHeight(v45) <= 0 then
					textFit = 12
				end

				v51 = v33 - textFit - (v22.manualHintGapPx ~= nil and v22.manualHintGapPx or 3 * v5)

				if v35 < v49 then
					v52, v53 = require("src.ui.widgets").text_fit.smallFont(v262, v45)

					if v52 then
						v46.scale = v53
						v46.font = v52
						v49 = __slotRichTextWidthWithStatIcons(v30, v46) + v47
						v51 = v51 + 1
					end
				end

				love.graphics.setFont(v46.font)

				v52 = v44 - math.floor(v49 / 2 + 0.5) + (v22.x or 0)

				if v31 then
					v53, v54, v55, v56 = love.graphics.getColor()

					v31.drawGlyphRow({
						"@inspect"
					}, v52, v51 + math.floor((slotMeasureUiTextHeight(v46.font) - v48) / 2 + 0.5))
					love.graphics.setColor(v53, v54, v55, v56)
				end

				__slotDrawRichTextWithStatIcons(v30, v52 + v47, v51, v46)
				love.graphics.setFont(v23)
			end

			love.graphics.setColor(v24)
			love.graphics.print(v272, v44 - math.floor(v43 / 2 + 0.5) + (v22.x or 0), v33, 0, fn103, fn103)

			if fn110 then
				v45 = require("src.ui.widgets").text_fit

				love.graphics.setColor(v252)
				v45.draw(v45.fit(v28, fn110, v23, {}), v44 - math.floor(fn110 / 2 + 0.5) + (v22.x or 0), v33, fn110, slotMeasureUiTextHeight(v23), {
					key = "core_trigger:" .. v28
				})
			else
				__slotDrawRichTextWithStatIcons(v28, v32 + fn102, v33, fn99)
			end
		end

		for v32, v33 in ipairs(v24) do
			v28(v23[v33.idx], v33.x, v33.slot, v33.idx == 1 and "left" or v33.idx == 2 and "mid" or "right")
		end

		v30 = p2 and p2.ui and p2.ui.coreScrollButtonData

		if p2 and p2.ui and p2.ui.coreScrollButton then
			v31 = ui and ui.coreSelect and ui.coreSelect.buttons or {}
			v32 = v29:getWidth()
			v33 = v29:getHeight()
			v34 = v31.scale or 1
			v35 = v7 and v7.mode == "detail"
			v37 = coreSelect.getButtonMode(ui, cores, v7 and v7.mode) == "capacity"
			v38 = true
			v39 = v31.gapPx or v8.gap or 8
			coreButton = require("src.ui.widgets").core_button
			v42 = v31.labelScale or 1
			v43, v44 = nil
			v45 = 0

			if v31.font or ui and ui.fontTitle or love.graphics.getFont() then
				v46 = _G.currentGameLang or "ko"

				fn117 = function(p1, p2, p3)
					return p1:getWidth(fn94(language.getText(p3, v46), "")) * p2
				end

				if (function (p1, p2)
					local v2, v3, v4, v5, v6
					v2 = fn117(p1, p2, "btn_back")

					if v35 then
						return math.max(v2, fn117(p1, p2, "btn_discard"), fn117(p1, p2, "btn_confirm"))
					end

					v4 = 0

					if p2 and p2.tooltipStatIcons and p2.tooltipStatIcons.essence then
						v5, v6 = v3:getDimensions()
						v4 = v5 * math.max(1, math.floor(math.max(8, math.floor(p1:getHeight() * p2 * 0.82 + 0.5)) / math.max(1, v6) + 0.5))
					end

					v5 = math.max(3, math.floor(4 * p2 + 0.5))
					v2 = math.max(v2, fn117(p1, p2, "btn_reroll") + v5 + v4 + math.max(2, v5 - 1) + p1:getWidth(tostring(math.max(10, math.floor(tonumber(v7.rerollCost or ui and ui._coreSelectRerollCost or 0) or 0)))) * p2)

					if v37 then
						v2 = math.max(v2, fn117(p1, p2, "btn_skip"))
					end

					return v2
				end)(v41, v42) + 16 > 31 * v34 * 1.6 then
					v50, textFit = require("src.ui.widgets").text_fit.smallFont(v46, v41)

					if v50 then
						v43 = v50
						v49 = v48(v50, v42 * textFit)
					end
				end

				v45 = coreButton.extraFor(v49, v34)
			end

			v7._btnExtraSrc = v45
			v46 = (v32 + v45) * v34
			fn117 = v37 and 3 or v38 and 2 or 1
			v49 = math.floor((v4 - (v46 * fn117 + v39 * (fn117 - 1))) / 2 + 0.5)
			v50 = v16 + v11 * v12 + (v31.yOffsetPx or 10)
			v52 = v38 and v49 + v46 + v39 or v49
			v7._btnHoverState = v7._btnHoverState or {}
			v7._btnHoverState.reroll = v7._btnHoverState.reroll or {
				u = 0,
				hard = false
			}
			v7._btnHoverState.back = v7._btnHoverState.back or {
				u = 0,
				hard = false
			}
			v7._btnHoverState.skip = v7._btnHoverState.skip or {
				u = 0,
				hard = false
			}
			v54 = ui and ui.coreSelect and ui.coreSelect.buttons and ui.coreSelect.buttons.hover or ui and ui.coreSelect and ui.coreSelect.hover or {
				liftPx = 6,
				outlineRadiusPx = 2,
				leaveExpandPx = 2,
				insetEnterPx = 6
			}
			v55 = v54.liftPx or 6
			v56 = v54.insetEnterPx or 6
			v57 = v54.leaveExpandPx or 2
			v58 = ui and ui.tooltip and ui.tooltip.mouseX or -9999
			v59 = ui and ui.tooltip and ui.tooltip.mouseY or -9999

			v60 = function(p1, p2, p3)
				local v5, v6, v72, v11, v12, v15, v16, v17
				local v18
				if not v30 or v58 == -9999 then
					return false
				end

				v5 = function(p1, p2, p3, p4, p5, p6)
					return p3 <= p1 and p1 < p3 + p5 and p4 <= p2 and p2 < p4 + p6
				end

				v6 = v46
				v72 = v33 * v34

				if not (not (v7._btnHoverState[p1].hard and true or false) and v5(v58, v59, p2 + v56, p3 + v56, v6 - v56 * 2, v72 - v56 * 2) or v5(v58, v59, p2 - v57, p3 - v57, v6 + v57 * 2, v72 + v57 * 2)) then
					return false
				end

				v12 = (v59 - p3) / v34

				if (v58 - p2) / v34 < 0 or v12 < 0 or v11 >= v32 + v45 or v33 <= v12 then
					return false
				end

				v15, v16, v17, v18 = v30:getPixel(math.floor(coreButton.sourceX(v11, v45) + 0), math.floor(v12 + 0))

				return (v18 or 0) > 0.05
			end

			v61 = v7._btnHoverState.back
			v62 = v38 and v60("back", v49, v50) or false
			v61.hard = v62
			v61.u = (v61.u or 0) + ((v62 and 1 or 0) - (v61.u or 0)) * 0.25
			v63 = v7._btnHoverState.reroll
			v63.hard = v60("reroll", v52, v50)
			v63.u = (v63.u or 0) + ((v64 and 1 or 0) - (v63.u or 0)) * 0.25
			v65 = v7._btnHoverState.skip
			v66 = v37 and v60("skip", v37 and v52 + v46 + v39 or nil, v50) or false
			v65.hard = v66
			v65.u = (v65.u or 0) + ((v66 and 1 or 0) - (v65.u or 0)) * 0.25
			v71 = v65.u or 0

			love.graphics.setColor(1, 1, 1, 1)

			v70 = v50 + -math.floor(v55 * (v61.u or 0) + 0.5)
			v71 = v50 + -math.floor(v55 * (v63.u or 0) + 0.5)
			v72 = v50 + -math.floor(v55 * v71 + 0.5)

			if v38 then
				coreButton.draw(v29, textFit, v70, v34, v45)
			end

			coreButton.draw(v29, v52, v71, v34, v45)

			if v37 then
				coreButton.draw(v29, v53, v72, v34, v45)
			end

			if v38 and (v61.u or 0) > 0.01 and getImageOutlineShader() then
				love.graphics.setShader(fn121)
				fn121:send("texelStep", {
					1 / (v32 * v34),
					1 / (v33 * v34)
				})
				fn121:send("outlineColor", {
					0.9294117647058824,
					0.9019607843137255,
					0.9529411764705882,
					1
				})
				fn121:send("threshold", 0.01)
				fn121:send("radiusPx", v54.outlineRadiusPx or 2)
				love.graphics.setColor(1, 1, 1, 1)
				coreButton.draw(v29, textFit, v70, v34, v45)
				love.graphics.setShader()
			end

			if (v63.u or 0) > 0.01 and getImageOutlineShader() then
				love.graphics.setShader(fn121)
				fn121:send("texelStep", {
					1 / (v29:getWidth() * v34),
					1 / (v29:getHeight() * v34)
				})
				fn121:send("outlineColor", {
					0.9294117647058824,
					0.9019607843137255,
					0.9529411764705882,
					1
				})
				fn121:send("threshold", 0.01)
				fn121:send("radiusPx", v54.outlineRadiusPx or 2)
				love.graphics.setColor(1, 1, 1, 1)
				coreButton.draw(v29, v52, v71, v34, v45)
				love.graphics.setShader()
			end

			if v37 and (v65.u or 0) > 0.01 and getImageOutlineShader() then
				love.graphics.setShader(fn121)
				fn121:send("texelStep", {
					1 / (v32 * v34),
					1 / (v33 * v34)
				})
				fn121:send("outlineColor", {
					0.9294117647058824,
					0.9019607843137255,
					0.9529411764705882,
					1
				})
				fn121:send("threshold", 0.01)
				fn121:send("radiusPx", v54.outlineRadiusPx or 2)
				love.graphics.setColor(1, 1, 1, 1)
				coreButton.draw(v29, v53, v72, v34, v45)
				love.graphics.setShader()
			end

			if v41 then
				love.graphics.setFont(v41)
			end

			fn121 = function()
				if v43 then
					return v43, v44
				end

				return v41, v42
			end

			v74 = function(p1, p2, p3, p4)
				local v4, v5, v6, v8, v9
				v4, v5 = fn121()
				v6 = v4 and v4:getWidth(fn94(p1, "")) or 0
				v8 = p3 + (v33 * v34 - (v4 and v4:getHeight() or 0) * v5) / 2 + (v31.labelYOffsetPx or 0)

				love.graphics.setColor(p4 or v31.labelColor or {
					0.12,
					0.12,
					0.12,
					1
				})

				v9 = love.graphics.getFont()

				if v4 then
					love.graphics.setFont(v4)
				end

				love.graphics.print(p1, math.floor(p2 + (v46 - v6 * v5) / 2 + 0.5), math.floor(v8 + 0.5), 0, v5, v5)

				if v9 then
					love.graphics.setFont(v9)
				end
			end

			v75 = function(p1, p2)
				local v2, v3, v4, v5, v6, v72, v8, v9
				local v10, v11, v12, v13, v14, v15, v16, v17
				local v18, v19, v20, v21, v22, v23, v24, v25
				v2 = fn94(language.getText("btn_reroll", _G.currentGameLang or "ko"), "")
				v3 = math.max(0, math.floor(tonumber(v7.rerollCost or ui and ui._coreSelectRerollCost or 0) or 0))
				v4 = love.graphics.getFont()
				v5, v6 = fn121()

				if v5 then
					love.graphics.setFont(v5)
				end

				v8 = v5 and v5:getWidth(v2) or 0
				v10 = v5 and v5:getWidth(tostring(v3)) or 0
				v11 = v5 and v5:getHeight() or 0
				v12 = 1
				v13 = 0
				v14 = 0

				if p2 and p2.tooltipStatIcons and p2.tooltipStatIcons.essence then
					v15, v16 = v72:getDimensions()
					v12 = math.max(1, math.floor(math.max(8, math.floor(v11 * v6 * 0.82 + 0.5)) / math.max(1, v16) + 0.5))
					v14 = v16 * v12
					v13 = v15 * v12
				end

				v15 = math.max(3, math.floor(4 * v6 + 0.5))
				v17 = math.floor(p1 + (v46 - (v8 * v6 + v15 + v13 + math.max(2, v15 - 1) + v10 * v6)) / 2 + 0.5)
				v20 = p2 + (v33 * v34 - v11 * v6) / 2
				v19 = v7._rerollDenyT and love.timer.getTime() - v7._rerollDenyT or nil
				v20 = v3 > (ui and tonumber(ui.jungsuBalanceTarget or ui.jungsuBalance or 0) or 0)

				love.graphics.setColor(v31.labelColor or {
					0.12,
					0.12,
					0.12,
					1
				})
				love.graphics.print(v2, v17, math.floor(v20 + (v31.labelYOffsetPx or 0) + 0.5), 0, v6, v6)

				v22 = v17 + v8 * v6 + v15

				if v72 then
					v23 = math.floor(p2 + (v33 * v34 - v14) / 2 + (v31.labelYOffsetPx or 0) + 1.5)
					v24 = love.graphics.getShader()

					if getCoreResourceOutlineShader() then
						love.graphics.setShader(v25)
						v25:send("texelStep", {
							1 / math.max(1, v72:getWidth() * v12),
							1 / math.max(1, v72:getHeight() * v12)
						})
						v25:send("outlineColor", {
							0.3,
							0.22,
							0.1,
							v20 and 0.72 or 1
						})
						v25:send("threshold", 0.02)
						love.graphics.setColor(1, 1, 1, v20 and 0.72 or 1)
						love.graphics.draw(v72, v22, v23, 0, v12, v12)
						love.graphics.setShader(v24)
					end

					love.graphics.setColor(1, 1, 1, v20 and 0.72 or 1)
					love.graphics.draw(v72, v22, v23, 0, v12, v12)

					v22 = v22 + v13 + math.max(2, v15 - 1)
				end

				if not v20 then
					love.graphics.setColor(v21)
				else
					v23 = v19 and v19 < 0.35 and (0.35 - v19) / 0.35 or 0

					love.graphics.setColor(0.54 + 0.22 * v23, 0.18, 0.2, 1)
				end

				love.graphics.print(v9, math.floor(v22 + 0.5), v18, 0, v6, v6)

				if v4 then
					love.graphics.setFont(v4)
				end
			end

			if v35 then
				v74(language.getText("btn_back", _G.currentGameLang or "ko"), textFit, v70)

				if v7 and v7._discardConfirm == true then
					v74(language.getText("btn_confirm", _G.currentGameLang or "ko"), v52, v71, v31.confirmColor or {
						0.62,
						0.1,
						0.08,
						1
					})
				else
					v74(language.getText("btn_discard", _G.currentGameLang or "ko"), v52, v71)
				end
			elseif v36 == "capacity" then
				v74(language.getText("btn_back", _G.currentGameLang or "ko"), textFit, v70)
				v75(v52, v71)
				v74(language.getText("btn_skip", _G.currentGameLang or "ko"), v53, v72)
			else
				v74(language.getText("btn_back", _G.currentGameLang or "ko"), textFit, v70)
				v75(v52, v71)
			end

			v7._btnRects = {
				back = v38 and {
					x = textFit,
					y = v70,
					w = v46,
					h = v33 * v34
				} or nil,
				discard = v36 == "detail" and {
					x = v52,
					y = v71,
					w = v46,
					h = v33 * v34
				} or nil,
				skip = v36 == "capacity" and {
					x = v53,
					y = v72,
					w = v46,
					h = v33 * v34
				} or nil,
				reroll = (v36 == "normal" or v36 == "capacity") and {
					x = v52,
					y = v71,
					w = v46,
					h = v33 * v34
				} or nil
			}
		end

		ui._coreJokerTooltipState = ui._coreJokerTooltipState or {
			fade = 0
		}
		v29 = ui._coreJokerTooltipState

		if v25 ~= nil then
			v29.rect = v25
		end

		v32 = 0.15
		v33 = math.max(0, love.timer.getDelta() or 0)

		if v29.fade < (v30 and 1 or 0) then
			v29.fade = math.min(1, v29.fade + v33 / v32)
		elseif v31 < v29.fade then
			v29.fade = math.max(0, v29.fade - v33 / v32)
		end

		if v29.fade <= 0 then
			v29.rect = nil
		end

		if v29.rect and v29.fade > 0.001 then
			v36 = ui.tooltip and ui.tooltip.font or ui.font or love.graphics.getFont()

			if fn94(language.getText("joker_symbol_tooltip", _G.currentGameLang or "ko"), "") and v36 then
				love.graphics.setFont(v36)

				v37 = 4
				v41 = math.floor(v34.x + v34.w * 0.5 - math.floor(slotMeasureUiTextWidth(v36, v35) + v37 * 2 + 0.5) * 0.5 + 0.5)

				if math.floor(v34.y - math.floor(slotMeasureUiTextHeight(v36) + v37 * 2 + 0.5) - 4 + 0.5) < 0 then
					v42 = math.floor(v34.y + v34.h + v38 + 0.5)
				end

				v41 = math.max(0, math.min(v41, v4 - v39))
				v42 = math.max(0, math.min(v42, v5 - coreButton))

				if ui.tooltip and ui.tooltip.drawPixelRoundedRect then
					ui.tooltip:drawPixelRoundedRect(v41, v42, v39, coreButton, {
						0,
						0,
						0,
						0.95 * v29.fade
					}, nil)
				else
					love.graphics.setColor(0, 0, 0, 0.95 * v29.fade)
					love.graphics.rectangle("fill", v41, v42, v39, coreButton)
				end

				love.graphics.setColor(1, 1, 1, v29.fade)
				love.graphics.print(v35, v41 + v37, v42 + v37 - 1)
				love.graphics.setColor(1, 1, 1, 1)
			end
		end

		love.graphics.pop()
	end
M.hitTestCoreSelectChoice = function (ui, p2, p3, p4)
		local unit, v5, v6, v7, v9, v10, v11, v12
		local v13, v17, v18, v20, v21, v22, v23, v26
		local v27, v28, v29, v31, v32, v33, v34, v35
		local v43, v44, v45, v46
		if not ui or not ui._coreSelect or not ui._coreSelect.active then
			return nil
		end

		if not (p2 and p2.ui and p2.ui.scrollScreen) then
			return nil
		end

		unit = p2 and p2.ui and p2.ui.scrollScreen
		v5 = unit.imageData
		v7 = ui._coreSelect.offers or {}

		if not (function (p1)
			if not p1 then
				return false
			end

			if p1.mode == "detail" then
				return (p1.mid and p1.mid.done) == true
			end

			return (p1.left and p1.left.done) == true and (p1.mid and p1.mid.done) == true and (p1.right and p1.right.done) == true
		end)(v6) then
			return nil
		end

		v11 = ui and ui.coreSelect or {}
		v12 = v11.scale or 2
		v17 = math.floor(((ui and ui.virtual and ui.virtual.W or love.graphics.getWidth()) - (unit.frameW * v12 * 3 + (v11.gap or 8) * 2)) / 2 + 0.5)
		v18 = math.floor(((ui and ui.virtual and ui.virtual.H or love.graphics.getHeight()) - unit.frameH * v12) / 2 + 0.5) + math.floor((v11.yOffsetPx or 0) + 0.5)
		v21 = math.floor(p3 + 0.5)
		v22 = math.floor(p4 + 0.5)
		v23 = {}

		for v27, v28 in ipairs({
			{
				key = "left",
				offerIdx = 1,
				x = v17,
				y = v18,
				w = v9 * v12,
				h = v10 * v12,
				item = v6.left
			},
			{
				key = "mid",
				offerIdx = 2,
				x = v17 + v9 * v12 + v13,
				y = v18,
				w = v9 * v12,
				h = v10 * v12,
				item = v6.mid
			},
			{
				key = "right",
				offerIdx = 3,
				x = v17 + (v9 * v12 + v13) * 2,
				y = v18,
				w = v9 * v12,
				h = v10 * v12,
				item = v6.right
			}
		}) do
			if v7[v28.offerIdx] ~= nil and v28.item and v28.item.done then
				v29 = v6._cardPos and v28.key and v6._cardPos[v28.key]
				v23[#v23 + 1] = {
					x = v29 and v29.x or v28.x,
					y = v29 and v29.y or v28.y,
					w = v28.w,
					h = v28.h,
					offerIdx = v28.offerIdx
				}
			end
		end

		v6._padCardRects = v23

		for v26, v27 in ipairs(v20) do
			v28 = v27.item

			if (v7[v27.offerIdx] ~= nil and v28 and v28.done) == true then
				v31 = v6._cardPos and v27.key and v6._cardPos[v27.key]
				v33 = v31 and v31.y or v27.y

				if (v31 and v31.x or v27.x) <= v21 and v21 < v32 + v27.w and v33 <= v22 and v22 < v33 + v27.h then
					if v5 and v28 and v28.done then
						v35 = (v22 - v33) / v12

						if (v21 - v32) / v12 >= 0 and v35 >= 0 and v34 < v9 and v35 < v10 then
							v43, v44, v45, v46 = v5:getPixel((math.max(1, math.min(unit.frames or #unit.quads or 1, v28.frame or 1)) - 1) * v9 + math.floor(v34 + 0), 0 + math.floor(v35 + 0))

							if (v46 or 0) > 0.05 then
								return v26
							end
						end
					else
						return v26
					end
				end
			end
		end

		return nil
	end
M.hitTestCoreSelectButtons = function (ui, p2, p3, p4)
		local unit, v5, v6, v8, v9, v10, v12, v15
		local v18, v19, v20, v21, v22, v23, v24, v25
		local coreButton, v27, v28, v29, v31, v32, v34, v35
		local v42, v43, v44, v45, v46, v47, v48, v49
		local v50, v51, v52, v53, v54
		if not ui or not ui._coreSelect or not ui._coreSelect.active then
			return nil
		end

		v5 = p2 and p2.ui and p2.ui.coreScrollButton
		v6 = p2 and p2.ui and p2.ui.coreScrollButtonData

		if not p2 or not p2.ui or not p2.ui.scrollScreen or not v5 then
			return nil
		end

		unit = p2 and p2.ui and p2.ui.scrollScreen
		v8 = unit.frameH
		v9 = ui and ui.coreSelect or {}
		v10 = v9.scale or 2
		v12 = ui and ui.virtual and ui.virtual.W or love.graphics.getWidth()
		v15 = math.floor((v12 - (unit.frameW * v10 * 3 + (v9.gap or 8) * 2)) / 2 + 0.5)
		v18 = ui and ui.coreSelect and ui.coreSelect.buttons or {}
		v20 = v5:getHeight()
		v21 = v18.scale or 1
		v23 = coreSelect.getButtonMode(ui, cores, ui._coreSelect.mode) == "capacity"
		v24 = true
		v25 = v18.gapPx or v9.gap or 8
		coreButton = require("src.ui.widgets").core_button
		v28 = (v5:getWidth() + (ui._coreSelect._btnExtraSrc or 0)) * v21
		v29 = v23 and 3 or v24 and 2 or 1
		v31 = math.floor((v12 - (v28 * v29 + v25 * (v29 - 1))) / 2 + 0.5)
		v32 = math.floor(((ui and ui.virtual and ui.virtual.H or love.graphics.getHeight()) - v8 * v10) / 2 + 0.5) + math.floor((v9.yOffsetPx or 0) + 0.5) + v8 * v10 + (v18.yOffsetPx or 10)
		v34 = (ui and ui.coreSelect and ui.coreSelect.buttons and ui.coreSelect.buttons.hover or ui and ui.coreSelect and ui.coreSelect.hover or {
			liftPx = 6
		}).liftPx or 6
		v35 = ui and ui._coreSelect and ui._coreSelect._btnHoverState
		v42 = v24 and v31 + v28 + v25 or v31
		v43 = {
			back = v24 and {
				x = v31,
				y = v32 - math.floor(v34 * (v35 and v35.back and v35.back.u or 0) + 0.5),
				w = v28,
				h = v20 * v21
			} or nil,
			right = {
				x = v42,
				y = v32 - math.floor(v34 * (v35 and v35.reroll and v35.reroll.u or 0) + 0.5),
				w = v28,
				h = v20 * v21
			},
			skip = v23 and {
				x = v42 + v28 + v25,
				y = v32 - math.floor(v34 * (v35 and v35.skip and v35.skip.u or 0) + 0.5),
				w = v28,
				h = v20 * v21
			} or nil
		}
		ui._coreSelect._padButtonRects = v43
		v44 = math.floor(p3 + 0.5)
		v45 = math.floor(p4 + 0.5)

		v46 = v43.back

		if v6 then
			if v43.back and v43.back.x <= v44 and v44 < v46.x + v46.w and v46.y <= v45 and v45 < v46.y + v46.h then
				v48 = (v45 - v46.y) / v21

				if (v44 - v46.x) / v21 >= 0 and v48 >= 0 and v47 < v19 + v27 and v48 < v20 then
					v49, v50, v51, v52 = v6:getPixel(math.floor(coreButton.sourceX(v47, v27)), math.floor(v48))

					if (v52 or 0) > 0.05 then
						return "back"
					end
				end
			end

			if v43.skip and v43.skip.x <= v44 and v44 < v46.x + v46.w and v46.y <= v45 and v45 < v46.y + v46.h then
				v48 = (v45 - v46.y) / v21

				if (v44 - v46.x) / v21 >= 0 and v48 >= 0 and v47 < v19 + v27 and v48 < v20 then
					v49, v50, v51, v52 = v6:getPixel(math.floor(coreButton.sourceX(v47, v27)), math.floor(v48))

					if (v52 or 0) > 0.05 then
						return "skip"
					end
				end
			end

			if v43.right.x <= v44 and v44 < v46.x + v46.w and v46.y <= v45 and v45 < v46.y + v46.h then
				v48 = (v45 - v46.y) / v21

				if (v44 - v46.x) / v21 >= 0 and v48 >= 0 and v47 < v19 + v27 and v48 < v20 then
					v51, v52, v53, v54 = v6:getPixel(math.floor(coreButton.sourceX(v47, v27) + 0), math.floor(v48 + 0))

					if (v54 or 0) > 0.05 then
						if v22 == "detail" then
							return "discard"
						end

						return "reroll"
					end
				end
			end
		else
			if v43.back and v43.back.x <= v44 and v44 < v43.back.x + v43.back.w and v43.back.y <= v45 and v45 < v43.back.y + v43.back.h then
				return "back"
			end

			if v43.skip and v43.skip.x <= v44 and v44 < v43.skip.x + v43.skip.w and v43.skip.y <= v45 and v45 < v43.skip.y + v43.skip.h then
				return "skip"
			end

			if v43.right.x <= v44 and v44 < v43.right.x + v43.right.w and v43.right.y <= v45 and v45 < v43.right.y + v43.right.h then
				if v22 == "detail" then
					return "discard"
				end

				return "reroll"
			end
		end

		return nil
	end
M.drawPanel = function (p1, p2, p3, p4, p5, p6)
		p6 = p6 or 8
		p2 = floored(p2)
		p3 = floored(p3)
		p4 = floored(p4)
		p5 = floored(p5)

		love.graphics.setColor(p1.colors.panel)
		love.graphics.rectangle("fill", p2, p3, p4, p5, p6, p6)
		love.graphics.setColor(p1.colors.subtle)
		love.graphics.setLineWidth(1)
		love.graphics.setLineStyle("rough")
		love.graphics.rectangle("line", p2 + 1, p3 + 1, p4 - 2, p5 - 2, p6 - 1, p6 - 1)
	end
M.drawSymbol = function (p1, p2, p3, p4, p5, p6, p7)
		local v7, v8, v9, v10, v11, v12, v13, v16
		local v17
		p6 = math.max(0, math.min(1, tonumber(p6 or 1) or 1))

		if isTexture(p5, p1) then
			v8 = v7:getWidth()
			v9 = v7:getHeight()
			v10 = math.floor(p4 * 0.1)
			v11 = p4 - v10 * 2
			v12 = p4 - v10 * 2
			v13 = math.max(1, math.min(math.floor(v11 / v8), math.floor(v12 / v9)))
			v16 = p2 + v10 + math.floor((v11 - v8 * v13) / 2)
			v17 = p3 + v10 + math.floor((v12 - v9 * v13) / 2)

			if p7 then
				love.graphics.setColor(p7[1] or 1, p7[2] or 1, p7[3] or 1, p6)
			else
				love.graphics.setColor(1, 1, 1, p6)
			end

			love.graphics.draw(v7, math.floor(v16 + 0.5), math.floor(v17 + 0.5), 0, v13, v13)

			return
		end

		v9 = p4 - math.floor(p4 * 0.18) * 2

		if p1 == "W" then
			love.graphics.setColor(0.95, 0.55, 0.55, p6)
			love.graphics.rectangle("fill", p2 + v8, p3 + v8, v9, v9)
			love.graphics.setColor(0.2, 0.2, 0.2, 0.25 * p6)
			love.graphics.rectangle("line", p2 + v8, p3 + v8, v9, v9)
		elseif p1 == "A" then
			love.graphics.setColor(0.55, 0.85, 0.55, p6)
			love.graphics.circle("fill", p2 + v8 + math.floor(v9 / 2), p3 + v8 + math.floor(v9 / 2), math.floor(v9 / 2))
			love.graphics.setColor(0.2, 0.2, 0.2, 0.25 * p6)
			love.graphics.circle("line", p2 + v8 + math.floor(v9 / 2), p3 + v8 + math.floor(v9 / 2), math.floor(v9 / 2))
		elseif p1 == "S" then
			love.graphics.setColor(0.55, 0.65, 0.95, p6)
			love.graphics.polygon("fill", p2 + v8, p3 + v8 + v9, p2 + v8, p3 + v8 + math.floor(v9 * 0.35), p2 + v8 + math.floor(v9 * 0.5), p3 + v8, p2 + v8 + v9, p3 + v8 + math.floor(v9 * 0.35), p2 + v8 + v9, p3 + v8 + v9)
			love.graphics.setColor(0.2, 0.2, 0.2, 0.25 * p6)
			love.graphics.polygon("line", p2 + v8, p3 + v8 + v9, p2 + v8, p3 + v8 + math.floor(v9 * 0.35), p2 + v8 + math.floor(v9 * 0.5), p3 + v8, p2 + v8 + v9, p3 + v8 + math.floor(v9 * 0.35), p2 + v8 + v9, p3 + v8 + v9)
		elseif p1 == "M" then
			love.graphics.setColor(0.75, 0.55, 0.95, p6)
			love.graphics.polygon("fill", p2 + v8 + math.floor(v9 * 0.5), p3 + v8, p2 + v8 + v9, p3 + v8 + math.floor(v9 * 0.5), p2 + v8 + math.floor(v9 * 0.5), p3 + v8 + v9, p2 + v8, p3 + v8 + math.floor(v9 * 0.5))
			love.graphics.setColor(0.2, 0.2, 0.2, 0.25 * p6)
			love.graphics.polygon("line", p2 + v8 + math.floor(v9 * 0.5), p3 + v8, p2 + v8 + v9, p3 + v8 + math.floor(v9 * 0.5), p2 + v8 + math.floor(v9 * 0.5), p3 + v8 + v9, p2 + v8, p3 + v8 + math.floor(v9 * 0.5))
		end
	end
M.drawGreedyTailSpinSparksOverlay = function (p1, p2, p3)
		local v3, v4, v5, v7, v8, v9, v10, v11
		local v12, v13, v14, v15, v16, v17, v18, v19
		local v20, v24, v25
		if not p1 or not p1.slot or not p2 or not p3 then
			return
		end

		v3 = p1.slot
		v4 = p2.x
		v5 = p2.y
		v8 = p2.w / math.max(1, v3.cols or 3)
		v9 = p2.h / math.max(1, v3.rows or 3)
		v10 = v3.gridFX or nil
		v11 = v10 and v10.active == true
		v12 = v10 and v10.sx or 1
		v13 = v10 and v10.sy or 1
		v14 = v10 and v10.jx or 0
		v15 = v10 and v10.jy or 0
		v16 = v10 and v10.ax or 0
		v17 = v10 and v10.ay or 0
		v18 = v3.rightmostColOffsetPx or 0
		v19 = p1 and p1.coreEquipped and p1.coreEquipped.greedyTailSparkPositions or nil

		v20 = function(p1, p2)
			if not v11 then
				return p1, p2
			end

			return v16 + (p1 - v16) * v12 + v14, v17 + (p2 - v17) * v13 + v15
		end

		for v24 = 1, v3.cols do
			v25 = v4 + (v24 - 1) * v8

			if v24 == v3.cols and v18 ~= 0 then
				v25 = v25 + v18
			end

			drawSpinSparkState(p3[v24], v25, v8, v5, v7, v9, v20, v19)
		end
	end
M.drawGrid = function (p1, p2, p3, p4, p5, p6, p7, p8)
		local v8, v9, v10, v12, v13, v14, v15, v16
		local v17, v18, v19, v20, v21, fn146, v23, v24
		local v25, cellMoves, v27, v28, v29, v30, v31, v32
		local v33, v36, v37, v38, v39, v40, v41, v42
		local v43, v44, v45, v46, v47, v48, v49, v50
		local v51, fn147, v53, v54, v55, v56, v57, v58
		local v59, v60, v61, v62, v63, v64, v65, v66
		local v67, v68, blastAssist, v70, v71, v72, v73, v74
		local v75, v76, v77, v78, v79, v80, v81, v82
		local v83, v84, v85, v86, v87, v88, v89, v90
		local v91, v92
		v9 = p2.x
		v10 = p2.y
		v14 = p1 and p1.slot and p1.slot.gridFX or nil
		v15 = v14 and v14.active == true or false
		v16 = v14 and v14.sx or 1
		v17 = v14 and v14.sy or 1
		v18 = v14 and v14.jx or 0
		v19 = v14 and v14.jy or 0
		v20 = v14 and v14.ax or 0
		v21 = v14 and v14.ay or 0

		fn146 = function(p1, p2)
			if not v15 then
				return p1, p2
			end

			return v20 + (p1 - v20) * v16 + v18, v21 + (p2 - v21) * v17 + v19
		end

		v8 = p1.slot
		v24 = math.floor(math.min(p2.w / p1.slot.cols, p2.h / v8.rows) * 0.72)

		v25 = p1 and p1.slot and p1.slot.crookedFangSwap

		if p1 and p1.slot and p1.slot.crookedFangSwap and v25.active ~= true then
			v25 = nil
		end

		cellMoves = require("src.ui.effects").cell_moves
		v27 = false

		for v31 = 1, v8.cols do
			if p5 and p5[v31] and p5[v31].spinning then
				v27 = true

				break
			end
		end

		v28 = p1 and p1._manualCoreTargetingKey or nil
		v29 = p1 and p1.coreEquipped and p1.coreEquipped.manualTarget or {}

		if not p1 or not p1._blastAim or not v30.active or not v30.eligible or p7 and p7.active then
			v30 = nil
		end

		v31 = p1 and p1.slot and p1.slot.banStampSymbol and not v27
		v32 = p1 and p1.slot and p1.slot.rightmostColOffsetPx or 0

		for v36 = 1, v8.cols do
			v37 = v9 + (v36 - 1) * v13

			if v36 == v8.cols and v32 ~= 0 then
				v37 = v37 + v32
			end

			v38 = math.floor(v37 + 0.5)
			v39 = math.floor(v10 + 0.5)
			v40 = math.floor(v13 + 0.5)
			v41 = math.floor(v12 + 0.5)

			if v15 then
				v42 = v20 + (v37 - v20) * v16 + v18
				v43 = v20 + (v37 + v13 - v20) * v16 + v18
				v44 = v21 + (v10 - v21) * v17 + v19
				v45 = v21 + (v10 + v12 - v21) * v17 + v19
				v46 = math.min(v42, v43)
				v48 = math.min(v44, v45)
				v38 = math.floor(v46 + 0.5)
				v39 = math.floor(v48 + 0.5)
				v40 = math.max(0, math.floor(math.max(v42, v43) - v46 + 0.5))
				v41 = math.max(0, math.floor(math.max(v44, v45) - v48 + 0.5))
			end

			love.graphics.setScissor(v38, v39, v40, v41)

			if p5 and p5[v36] and p5[v36].spinning then
				v42 = p5[v36]
				v43 = v42.sequence
				v44 = v42.sequenceLen or v43 and #v43 or 0

				if v43 and v44 > 0 then
					v45 = math.floor(v37 + v13 / 2 + 0.5)
					v46 = v42.pos or 0
					v48 = v46 - math.floor(v46)
					v49 = 1
					v50 = 1

					if v42.hit then
						v49 = v42.hit.squashX or 1
						v50 = v42.hit.squashY or 1
					end

					v51 = 0

					if v42.hit and v42.hit.active then
						v51 = (v42.hit.offset or 0) * v23
					end

					fn147 = function(p1, p2)
						return (p1 - 1) % p2 + 1
					end

					v53 = function(p1)
						if p1 >= 1 and p1 <= v44 then
							return v43[p1]
						end

						if v42.strip and v42.stripLen and v42.stripStart then
							return v42.strip[fn147(v42.stripStart + p1 - 1, v42.stripLen)]
						end

						return nil
					end

					for v59 = math.ceil(-v46), math.floor(v8.rows + 1 - v46) + 1 do
						if v53(v59) then
							v63 = v45
							v64 = v10 + (v59 - 1 + v46 + 0.5) * v23 + v51

							if v15 then
								v63, v64 = fn146(v45, v62)
							end

							v65 = math.floor(v63 - v24 / 2 + 0.5)

							if math.floor(v64 - v24 / 2 + 0.5) + v24 >= v39 - v23 and v66 <= v39 + v41 + v23 then
								love.graphics.push()
								love.graphics.translate(v63, v64)
								love.graphics.scale((v49 or 1) * (v15 and v16 or 1), (v50 or 1) * (v15 and v17 or 1))
								love.graphics.translate(-v63, -v64)
								M.drawSymbol(v60, v65, v66, v24, p4)

								if p8 and tonumber(p8.col) == v36 and (v42.hammerFate and v42.hammerGoldIndex and (v42.stripStart + v59 - 2) % v42.stripLen + 1 == v42.hammerGoldIndex or not v42.hammerFate and v42.targetShift ~= nil and v59 == tonumber(p8.row) - tonumber(v42.targetShift)) then
									if p8.revealed ~= true then
										p8.revealed = true
										p8.revealTime = love.timer and love.timer.getTime and love.timer.getTime() or 0
									end

									gridCellRect(v60, v65, v66, v24, p4, 1, p8.revealTime)
								end

								drawBanStamp(p1, v60, v65, v66, v24, v42.banStampMarkedSequence and v42.banStampMarkedSequence[v59] == true or false)
								love.graphics.pop()
							end
						end
					end
				end
			else
				v42 = nil
				v43 = 0
				v44 = 1
				v45 = 1
				v46 = nil

				if p5 and p5[v36] then
					if p5[v36].finalSymbols then
						v42 = p5[v36].finalSymbols
					end

					if p5[v36].nudge then
						v46 = p5[v36].nudge
					end

					if p5[v36].hit then
						if p5[v36].hit.active then
							v43 = (p5[v36].hit.offset or 0) * v23
						end

						v44 = p5[v36].hit.squashX or 1
						v45 = p5[v36].hit.squashY or 1
					end
				end

				if not v46 or not v46.active or not v46.oldSymbols then
					for v50 = 1, v8.rows do
						v51 = math.floor(v37 + v13 / 2 + 0.5)
						fn147 = math.floor(v10 + (v50 - 0.5) * v23 + 0.5 + v43)
						v53 = 1
						v54 = 1
						v55 = 1
						v56 = 0
						v57 = 0
						v58 = 0

						if p7 and p7.active then
							v59 = p7.targetCells and p7.targetCells[tostring(v50) .. ":" .. tostring(v36)]

							if p7.phase == "fuse" and v59 then
								v60 = require("src.ui.effects").blast_burst.fuseLook(p7.t or 0, p7.fuseDur or 0.4, v50 * 3 + v36)
								v55 = v60.scale
								v54 = v60.scale
								v51 = v51 + v60.dx
								v57 = v60.dy
								v58 = v60.tint
							elseif p7.phase == "vanish" and v59 and p7.kind == "blast" then
								v60 = require("src.ui.effects").blast_burst.cellLook(p7, v50, v36)
								v55 = v60.scale
								v54 = v60.scale
								v53 = v60.alpha
								v58 = v60.tint
								v51 = v51 + v60.dx
							elseif p7.phase == "vanish" and v59 then
								if math.max(0, math.min(1, (p7.t or 0) / math.max(0.01, p7.vanishDur or 0.3))) < 0.28 then
									v62 = math.sin(v60 / 0.28 * math.pi * 0.5) * 0.09
									v55 = 1 + v62
									v54 = 1 + v62
								else
									v61 = (v60 - 0.28) / 0.72
									v62 = v61 * v61 * (3 - 2 * v61)
									v53 = 1 - v62
									v54 = 1.09 - v62 * 0.62
									v55 = 1.09 - v62 * 0.78
									v57 = -math.floor(v23 * 0.16 * v62 + 0.5)
									v56 = v61
								end
							elseif p7.phase == "drop" and p7.dropMap and p7.dropMap[v36] and p7.dropMap[v36][v50] then
								fn147 = math.floor(v10 + ((v60.fromRow or v50) + (v50 - (v60.fromRow or v50)) * math.min(1, (math.max(0, math.min(1, ((p7.t or 0) - (v36 - 1) * (p7.dropStagger or 0.075)) / math.max(0.01, p7.dropTravelDur or 0.42))) / math.max(0.01, p7.dropContactRatio or 0.76))^1.35) - 0.5) * v23 + 0.5)
							end
						end

						v59 = v51
						v60 = fn147 + v57

						if v15 then
							v59, v60 = fn146(v51, fn147)
						end

						v61 = math.floor(v59 - v24 / 2 + 0.5)
						v62 = math.floor(v60 - v24 / 2 + 0.5)
						v63 = nil
						v64 = cellMoves.hides(p1, v25, v50, v36) or require("src.ui.effects").witch_torch.hides(p1, v50, v36)

						if (p7 and p7.active and p7.phase == "vanish" and p7.oldGrid and p7.oldGrid[v50] and p7.oldGrid[v50][v36] or p7 and p7.active and (p7.phase == "drop" or p7.phase == "impact") and p7.finalGrid and p7.finalGrid[v50] and p7.finalGrid[v50][v36] or v42 and v42[v50] or p3 and p3[v50] and p3[v50][v36]) and not v64 then
							v65 = v24
							v66 = false
							v67 = 0
							blastAssist = require("src.ui.flow").blast_assist.marked(v30, v50, v36)

							if v28 == "CrookedFang" and (v50 ~= 2 or v36 ~= 2) or (v28 == "BanStamp" or v28 == "OldCrown") and (v63 == "W" or v63 == "A" or v63 == "S" or v63 == "M" or v63 == "H" or v63 == "D") or v30 ~= nil and require("src.ui.flow").blast_assist.selectable(v30, v50, v36, v63) then
								v71 = p1 and p1.tooltip and p1.tooltip.mouseY

								if p1 and p1.tooltip and p1.tooltip.mouseX and v71 and math.abs(v70 - v59) <= v13 * 0.5 and math.abs(v71 - v60) <= v23 * 0.5 then
									blastAssist = true
								end
							end

							v71 = 1
							v72 = 1
							v73 = 1
							v74 = 0

							if (p5 and p5[v36] and p5[v36].cellMorph and p5[v36].cellMorph.row == v50 and p5[v36].cellMorph or nil) and v70.active then
								if v70.phase == "cycle" then
									v76 = math.max(0, math.min(1, (v70.t or 0) / math.max(0.001, tonumber(v70.dur or 0.5) or 0.5)))
									v71 = 1 + 0.045 * math.abs(math.sin((v70.t or 0) * 58)) + 0.04 * v76 * v76
								elseif v70.phase == "windup" then
									v76 = math.max(0, math.min(1, (v70.t or 0) / math.max(0.001, tonumber(v70.windupDur or 0.28) or 0.28)))
									v77 = 1 - (1 - v76) * (1 - v76) * (1 - v76)
									v71 = 1 + 0.48 * v77
									v74 = math.floor(-22 * v77 + 0.5)
								elseif v70.phase == "slam" then
									v76 = math.max(0, math.min(1, (v70.t or 0) / math.max(0.001, tonumber(v70.slamDur or 0.22) or 0.22)))
									v77 = v76 * v76
									v71 = 1.48 - 0.24 * v77
									v74 = math.floor(-22 * (1 - v77) + 0.5)
								elseif v70.phase == "impact" then
									if math.max(0, math.min(1, (v70.t or 0) / math.max(0.001, tonumber(v70.impactDur or 0.3) or 0.3))) < 0.18 then
										v77 = v76 / 0.18
										v78 = math.sin(math.pi * v77)
										v71 = 1.24 - 0.24 * v77
										v72 = 1 + 0.1 * v78
										v73 = 1 - 0.12 * v78
									else
										v77 = (v76 - 0.18) / 0.82
										v71 = 1 + 0.08 * math.sin(math.pi * v77) * (1 - v77)
									end

									v74 = math.floor(4 * (1 - v76) + 0.5)
								end
							end

							if p6 and p6.active and p6.cells and p6.cells[v50] and p6.cells[v50][v36] then
								v76 = p6.d or 0.35
								v65 = math.floor(v24 * (1 + (p1 and p1.slot and p1.slot.winPulse and p1.slot.winPulse.amp or 0.08) * math.sin((v76 and v76 > 0 and math.min(1, (p6.t or 0) / v76) or 1) * math.pi)))
								v66 = true
								v80 = p1 and p1.slot and p1.slot.winSymbolWobble or {}
								v82 = v80.freq or 8

								if (v80.ampPx or 0) and v81 > 0 and v82 and v82 > 0 then
									v83 = 1

									if v80.decay ~= false and v76 and v76 > 0 then
										v83 = math.max(0, 1 - math.min(1, (v75 or 0) / v76))
									end

									v84 = v81 * v83 * math.sin(2 * math.pi * v82 * (v75 or 0))
									v62 = math.floor(v60 + (v80.quantize == false and v84 or math.floor(v84 + 0.5)) - v65 / 2 + 0.5)
								end
							end

							if v71 * require("src.ui.effects").slot_cell_fx.cellScale(v50, v36) ~= 1 then
								v65 = math.floor(v65 * v71 + 0.5)
							end

							v61 = math.floor(v59 - v65 / 2 + 0.5)
							v62 = math.floor(v60 + v67 + v74 - v65 / 2 + 0.5)
							v75 = (v44 or 1) * (v15 and v16 or 1) * v72 * v54
							v76 = (v45 or 1) * (v15 and v17 or 1) * v73 * v55
							v79 = math.floor(v59 - math.floor(v65 * v75 + 0.5) / 2 + 0.5)
							v80 = math.floor(v60 - math.floor(v65 * v76 + 0.5) / 2 + 0.5)

							love.graphics.push()

							v81 = v60 + v67 + v74

							love.graphics.translate(v59, v81)
							love.graphics.scale(v75, v76)
							love.graphics.translate(-v59, -v81)
							require("src.ui.effects").slot_cell_fx.drawSymbol("back", p1, v50, v36, v63, v61, v62, v65, p4)
							M.drawSymbol(v63, v61, v62, v65, p4, v53)
							require("src.ui.effects").slot_cell_fx.drawSymbol("front", p1, v50, v36, v63, v61, v62, v65, p4)

							if v58 > 0.001 then
								v82, v83 = love.graphics.getBlendMode()

								love.graphics.setBlendMode("add", "alphamultiply")
								M.drawSymbol(v63, v61, v62, v65, p4, v58 * v53, require("src.ui.effects").blast_burst.TINT)
								love.graphics.setBlendMode(v82, v83)
								love.graphics.setColor(1, 1, 1, 1)
							end

							if p8 and p8.revealed == true and tonumber(p8.row) == v50 and tonumber(p8.col) == v36 then
								gridCellRect(v63, v61, v62, v65, p4, v53, p8.revealTime)
							end

							drawBanStamp(p1, v63, v61, v62, v65, v31 and p1.slot.banStampSymbol == v63)
							love.graphics.pop()

							if v56 > 0 then
								v82 = math.sin(v56 * math.pi)
								v83 = v24 * (0.12 + v56 * 0.34)
								v89 = v24 * 0.045 + 0.5
								v84 = math.max(1, math.floor(v89))

								for v89, v90 in ipairs({
									{
										-0.92,
										-0.38
									},
									{
										-0.72,
										0.62
									},
									{
										-0.1,
										-1
									},
									{
										0.2,
										0.96
									},
									{
										0.76,
										-0.62
									},
									{
										0.94,
										0.3
									}
								}) do
									v91 = math.floor(v59 + v90[1] * v83 + 0.5)
									v92 = math.floor(v60 + v90[2] * v83 + 0.5)

									if v89 % 2 == 0 then
										love.graphics.setColor(1, 0.78, 0.28, 0.92 * v82)
									else
										love.graphics.setColor(1, 0.96, 0.76, 0.96 * v82)
									end

									love.graphics.rectangle("fill", v91 - v84, v92 - v84, v84 * 2, v84 * 2)
								end

								love.graphics.setColor(1, 1, 1, 1)
							end

							if v68 then
								corePadRect(p1, v59, v60, v24, v75, v76, blastAssist)
							end

							if v66 then
								v82, v83, v84, v85, v86 = symbolSourceRect(p1, v59, v60, v24, v75, v76, 2)
								v88 = nil
								v89 = false

								if (p6 and p6.winGrade or "normal") == "prism" then
									v89 = true
								else
									v88 = (v87 ~= "legendary" or {
										0.9215686274509803,
										0.5725490196078431,
										0.16862745098039217,
										1
									}) and (v87 ~= "special" or {
										0.9411764705882353,
										0.30980392156862746,
										0.8470588235294118,
										1
									}) and (v87 ~= "rare" or {
										0.44,
										0.68,
										0.96,
										1
									}) and (v87 ~= "advanced" or {
										0.55,
										0.85,
										0.55,
										1
									}) and {
										0.92,
										0.82,
										0.45,
										1
									}
								end

								if v89 then
									if not getPrismBorderShader() then
										love.graphics.setColor(0.7, 0.65, 0.75, 1)
									else
										v90:send("u_time", love.timer.getTime() % 10000)
										v90:send("u_targetDpi", _G.Render2 and _G.Render2.getCurrentTargetDPIScale and _G.Render2.getCurrentTargetDPIScale() or 1)
										love.graphics.setShader(v90)
										love.graphics.setColor(1, 1, 1, 1)
									end
								else
									love.graphics.setColor(v88[1] or 1, v88[2] or 1, v88[3] or 1, v88[4] or 1)
								end

								love.graphics.rectangle("fill", v82 + v86, v83, math.max(0, v84 - 2 * v86), v86)
								love.graphics.rectangle("fill", v82 + v86, v83 + v85 - v86, math.max(0, v84 - 2 * v86), v86)
								love.graphics.rectangle("fill", v82, v83 + v86, v86, v85 - 2 * v86)
								love.graphics.rectangle("fill", v82 + v84 - v86, v83 + v86, v86, v85 - 2 * v86)

								if v89 then
									love.graphics.setShader()
								end

								love.graphics.setColor(1, 1, 1, 1)
							end
						end
					end
				else
					v47 = v46.oldSymbols
					v48 = v46.dur or 0.18
					v51 = (v48 > 0 and math.max(0, math.min(1, (v46.t or 0) / v48)) or 1) * v23 * (v46.direction == -1 and -1 or 1)

					if v46.kind == "magic_lamp" then
						v51 = require("src.ui.effects").magic_lamp.slideOffset(v46, v23, v50)
					end

					fn147 = (v44 or 1) * (v15 and v16 or 1)
					v53 = (v45 or 1) * (v15 and v17 or 1)
					v54 = v50 == 1 and 0 or 1
					v55 = v50 == 1 and v8.rows or v8.rows + 1

					for v57 = v54, v55 do
						v58 = nil

						if (v57 == 0 or v57 == v8.rows + 1) and (v46.newSymbol or v47[v50 == 1 and v8.rows or 1]) or v47[v57] then
							v61 = math.floor(v37 + v13 / 2 + 0.5)
							v62 = math.floor(v10 + (v57 - 0.5) * v23 + 0.5 + v43 + v51)

							if v15 then
								v61, v62 = fn146(v59, v60)
							end

							v63 = v24

							love.graphics.push()
							love.graphics.translate(v61, v62)
							love.graphics.scale(fn147, v53)
							love.graphics.translate(-v61, -v62)
							M.drawSymbol(v58, math.floor(v61 - v63 / 2 + 0.5), math.floor(v62 - v63 / 2 + 0.5), v63, p4)

							if p8 and p8.revealed == true and tonumber(p8.col) == v36 and (tonumber(p8.row) == v57 or v46.cycle and v50 == 1 and v57 == 0 and tonumber(p8.row) == v8.rows or v46.cycle and v50 == -1 and v57 == v8.rows + 1 and tonumber(p8.row) == 1) then
								gridCellRect(v58, v64, v65, v63, p4, 1, p8.revealTime)
							end

							drawBanStamp(p1, v58, v64, v65, v63, v31 and p1.slot.banStampSymbol == v58)
							love.graphics.pop()
						end
					end
				end
			end

			love.graphics.setScissor()
		end

		v33 = function(p1, p2)
			return fn146(math.floor(v9 + (p2 - 1) * v13 + (p2 == v8.cols and v32 or 0) + v13 / 2 + 0.5), math.floor(v10 + (p1 - 0.5) * v23 + 0.5))
		end

		if v25 or cellMoves.cubeTurn(p1) then
			cellMoves.draw(p1, v25, p8, v23, v33, function (p1, p2, p3, p4, p5)
				local v5, v6, v7
				if not p1 then
					return
				end

				v5 = math.max(1, math.floor(v24 * p4 + 0.5))

				M.drawSymbol(p1, math.floor(p2 - v5 * 0.5 + 0.5), math.floor(p3 - v5 * 0.5 + 0.5), v5, p4)

				if p5 then
					gridCellRect(p1, v6, v7, v5, p4, 1, p8.revealTime)
				end
			end)
		end
	end
M.drawCubeFrame = function (p1, p2, p3)
		local v3, v5, v6, v7, v12, v13
		if not p1 or not p1.slot or not p2 or p1._manualCoreTargetingKey ~= "TricksterCube" then
			return
		end

		v3 = ipairs
		v5 = p3 or {}

		for v6, v7 in v3(v5) do
			if v7 and v7.spinning then
				return
			end
		end

		if not require("src.game.cores").trickster_cube.pick(p2, p1.tooltip and p1.tooltip.mouseX, p1.tooltip and p1.tooltip.mouseY) then
			return
		end

		v12 = v6.rightmostColOffsetPx or 0
		v13 = v6.gridFX

		love.graphics.push("all")
		require("src.ui.effects").cell_moves.drawFrame(p1, math.floor(math.min(p2.w / (p1.slot.cols or 3), p2.h / (v6.rows or 3)) * 0.72), function (p1, p2)
			local v2, v3
			v2 = math.floor(p2.x + (p2 - 1) * v9 + (p2 == v7 and v12 or 0) + v9 / 2 + 0.5)
			v3 = math.floor(p2.y + (p1 - 0.5) * v10 + 0.5)

			if v13 and v13.active then
				v2 = (v13.ax or 0) + (v2 - (v13.ax or 0)) * (v13.sx or 1) + (v13.jx or 0)
				v3 = (v13.ay or 0) + (v3 - (v13.ay or 0)) * (v13.sy or 1) + (v13.jy or 0)
			end

			return v2, v3
		end, v5.row, v5.col)
		love.graphics.pop()
	end
M.drawLuckyNailOverlay = function (p1, p2, p3)
		local v5, v6, v7, v9, v10, v11, v13, v14
		local v15, v16, v17, v18, v19, v20, v21, v22
		local v23, v24, v25, v26, v27, v28
		if not p1 or not p2 or not p3 or not p3.active then
			return
		end

		v5 = 1
		v5 = p2.w / math.max(1, tonumber(p1.slot and p1.slot.cols or 3) or 3)
		v6 = p2.h / math.max(v5, tonumber(p1.slot and p1.slot.rows or 3) or 3)
		v7 = math.max(1, math.floor((p1.scale or 1) + 0.5))
		v9 = 0.66 + 0.24 * (0.5 + 0.5 * math.sin((love.timer and love.timer.getTime and love.timer.getTime() or 0) * math.pi * 3.2))

		v10 = function(p1)
			return p2.x + (p1.col - 0.5) * v5, p2.y + (p1.row - 0.5) * v6
		end

		love.graphics.push("all")

		if p3.phase == "choose" then
			v11 = ipairs
			v13 = p3.candidates or {}

			for v14, v15 in v11(v13) do
				v16 = v15.cells or {}
				v18 = v16[#v16]

				if v16[1] and v18 then
					v19, v20 = v10({
						row = v17[1] or v17.row,
						col = v17[2] or v17.col
					})
					v21, v22 = v10({
						row = v18[1] or v18.row,
						col = v18[2] or v18.col
					})

					love.graphics.setLineWidth(v7)
					love.graphics.setColor(1, 0.78, 0.24, 0.42 * v9)
					love.graphics.line(math.floor(v19 + 0.5), math.floor(v20 + 0.5), math.floor(v21 + 0.5), math.floor(v22 + 0.5))
				end

				v19 = ipairs
				v21 = v15.lockedCells or {}

				for v22, v23 in v19(v21) do
					v24, v25 = v10(v23)
					v26 = v5 * 0.34
					v27 = v6 * 0.34
					v28 = math.max(v7 * 3, math.floor(math.min(v5, v6) * 0.13 + 0.5))

					love.graphics.setColor(1, 0.9, 0.43, v9)
					love.graphics.rectangle("fill", math.floor(v24 - v26), math.floor(v25 - v27), v28, v7)
					love.graphics.rectangle("fill", math.floor(v24 - v26), math.floor(v25 - v27), v7, v28)
					love.graphics.rectangle("fill", math.floor(v24 + v26 - v28), math.floor(v25 - v27), v28, v7)
					love.graphics.rectangle("fill", math.floor(v24 + v26 - v7), math.floor(v25 - v27), v7, v28)
					love.graphics.rectangle("fill", math.floor(v24 - v26), math.floor(v25 + v27 - v7), v28, v7)
					love.graphics.rectangle("fill", math.floor(v24 - v26), math.floor(v25 + v27 - v28), v7, v28)
					love.graphics.rectangle("fill", math.floor(v24 + v26 - v28), math.floor(v25 + v27 - v7), v28, v7)
					love.graphics.rectangle("fill", math.floor(v24 + v26 - v7), math.floor(v25 + v27 - v28), v7, v28)
				end
			end

			if not language.getText("lucky_nail_choose_line", _G.currentGameLang or "ko") or v11 == "lucky_nail_choose_line" then
				v11 = "라인 선택"
			end

			love.graphics.setFont(p1 and p1.font or love.graphics.getFont())
			love.graphics.setColor(0.12, 0.08, 0.05, 0.78)
			love.graphics.printf(v11, p2.x + 1, p2.y + p2.h * 0.45 + 1, p2.w, "center")
			love.graphics.setColor(1, 0.9, 0.48, 1)
			love.graphics.printf(v11, p2.x, p2.y + p2.h * 0.45, p2.w, "center")
		end

		love.graphics.pop()
	end
M.reverse_nudge = {
		draw = function (p1, p2, p3, p4, p5, p6, p7, p8, p9, p10)
			local v10, v11, v12, v13, v14, v16, v17, v18
			local v19, v20
			v11 = p4.ui.nudgeRockerButtonQuads

			if not p4.ui.nudgeRockerButton or not v11 then
				return false
			end

			v14 = p5 and p5.active and p5.half or nil

			drawShadedSprite(v10, v11[not p6 and 4 or v14 == "up" and 2 or v14 == "down" and 3 or 1], math.floor(p3.x + p7 + 0.5), math.floor(p3.y + p8 + 0.5) + require("src.ui.screen").reverse_nudge.DRAW_Y, p9, p10, p6, v14 == nil)

			if p6 and p10.hoverIdx == p2 and p10.hoverHalf or nil then
				v18 = v11[(v14 and 7 or 5) + (v16 == "up" and 0 or 1)]

				if getImageOutlineShader and getImageOutlineShader() then
					love.graphics.setShader(v17)
					v17:send("texelStep", {
						1 / (v10:getWidth() * p9),
						1 / (v10:getHeight() * p9)
					})
					v17:send("outlineColor", {
						0.9294117647058824,
						0.9019607843137255,
						0.9529411764705882,
						1
					})
					v17:send("threshold", 0.01)
					v17:send("radiusPx", 2)
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(v10, v18, v12, v13, 0, p9, p9)
					love.graphics.setShader(love.graphics.getShader())
				end

				if v14 == nil then
					v19, v20 = love.graphics.getBlendMode()

					love.graphics.setBlendMode("add", "alphamultiply")
					love.graphics.setColor(1, 1, 1, 0.1)
					love.graphics.draw(v10, v18, v12, v13, 0, p9, p9)
					love.graphics.setBlendMode(v19, v20)
					love.graphics.setColor(1, 1, 1, 1)
				end
			end

			return true
		end
	}
M.drawNudgeButtons = function (p1, p2, p3, p4, p5)
		local v5, v6, v7, v8, v9, v10, v11, v12
		local v13, v14, v15, v16, v17, v18, v19, v20
		local v21, v22, v23, v24, v25, v26, v30, v31
		local v32, v33, v34, v35, v36, v37, v38, v39
		local v40, v41, v42, v43, v44, v45
		if not p2 or not p3 or not p3.ui or not p3.ui.nudgeButton or not p3.ui.nudgeButtonQuads then
			return
		end

		v5 = p3.ui.nudgeButton
		v6 = p3.ui.nudgeButtonQuads
		v7 = math.max(1, math.floor((p1 and p1.scale or 1) + 0.5))
		v8 = p1 and p1.slot and p1.slot.gridFX or nil
		v10 = v8 and v8.sx or 1
		v11 = v8 and v8.sy or 1
		v12 = v8 and v8.ax or 0
		v13 = v8 and v8.ay or 0
		v14 = p5 and p5.dx or 0
		v15 = p5 and p5.dy or 0
		v19 = p5 and p5.enabledByIndex or nil
		v24 = tonumber(p5 and p5.luckyNailCol)
		v25 = p5 and p5.reverse == true
		v26 = {
			dim = math.max(0, math.min(1, p5 and p5.disabledDimMul or 0.72 or 0.72)),
			pulseAlpha = (p5 and p5.nudgeEnabled == true or false) and p5 and p5.pulseAlpha or 0 or 0,
			pulseCol = p5 and p5.pulseCol or {
				1,
				1,
				1
			},
			blinkAlpha = p5 and p5.blinkAlpha or 0,
			blinkCol = p5 and p5.blinkCol or {
				1,
				0,
				0
			},
			hoverIdx = p5 and p5.hoverIdx or 0,
			hoverHalf = p5 and p5.hoverHalf
		}

		love.graphics.setColor(1, 1, 1, 1)

		if v8 and v8.active == true or false then
			love.graphics.push()
			love.graphics.translate(v12, v13)
			love.graphics.scale(v10, v11)
			love.graphics.translate(-v12, -v13)
		end

		for v30, v31 in ipairs(p2) do
			v32 = (p5 and p5.stopAll or v24 == v30) and p3.ui.stopButton and p3.ui.stopButtonQuads
			v33 = v32 and p3.ui.stopButton or v5
			v34 = v32 and p3.ui.stopButtonQuads or v6
			v35 = v18

			if v19 then
				v35 = v19[v30] == true
			end

			v36 = p4 and p4[v30]
			v37 = nil
			v38 = v34[not v35 and 2 or v36 and v36.active and 2 or 1]

			if v25 and not v32 and M.reverse_nudge.draw(p1, v30, v31, p3, v36, v35, v14, v15, v7, v26) then
				-- Nothing
			elseif v38 then
				v39 = math.floor(v31.x + v14 + 0.5)
				v40 = math.floor(v31.y + v15 + 0.5)

				if v35 then
					love.graphics.setColor(1, 1, 1, 1)
				else
					v41 = math.max(0, math.min(1, v22 or 0.72))

					if not not love.graphics.getShader() then
						love.graphics.setColor(1, 1, 1, 1)
					else
						love.graphics.setColor(v41, v41, v41, 0.95)
					end
				end

				love.graphics.draw(v33, v38, v39, v40, 0, v7, v7)

				if v35 and v23 == v30 and getImageOutlineShader and getImageOutlineShader() then
					v42 = love.graphics.getShader()

					love.graphics.setShader(v41)

					v43 = v33:getWidth()
					v44 = v33:getHeight()

					if (tonumber(v7) or 1) <= 0 then
						v45 = 1
					end

					v41:send("texelStep", {
						1 / (v43 * v45),
						1 / (v44 * v45)
					})
					v41:send("outlineColor", {
						0.9294117647058824,
						0.9019607843137255,
						0.9529411764705882,
						1
					})
					v41:send("threshold", 0.01)
					v41:send("radiusPx", 2)
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(v33, v38, v39, v40, 0, v7, v7)
					love.graphics.setShader(v42)
				end

				if v35 and v20 > 0 and (not v36 or not v36.active) then
					v41, v42 = love.graphics.getBlendMode()

					love.graphics.setBlendMode("add", "alphamultiply")
					love.graphics.setColor(v21[1] or 1, v21[2] or 1, v21[3] or 1, v20)
					love.graphics.draw(v33, v38, v39, v40, 0, v7, v7)
					love.graphics.setBlendMode(v41, v42)
					love.graphics.setColor(1, 1, 1, 1)
				end

				if v16 > 0 then
					love.graphics.setColor(v17[1], v17[2], v17[3], v16)
					love.graphics.draw(v33, v38, v39, v40, 0, v7, v7)
				end

				if v35 and not v32 and Controller and Controller.badge then
					Controller.badge("nudge" .. v30, v33, v39, v40, v7, v7, {
						corner = "tr",
						quad = v38
					})
				end
			end
		end

		if v9 then
			love.graphics.pop()
		end
	end
M.drawBlastButton = function (p1, p2, p3, p4, p5)
		local v5, v6, v7, v8, v9, v10, v11, v12
		local v14, v15, v16, v17, fn160, v19, v20, v21
		local v22, v23, v24, v25, v26
		if not p2 or not p4 or not p4.button or not p4.buttonQuads then
			return
		end

		p5 = p5 or {}
		v5 = math.max(1, math.floor((p1 and p1.scale or 1) + 0.5))
		v6 = p1 and p1.slot and p1.slot.gridFX or nil
		v7 = v6 and v6.active == true or false
		v8 = p5.dx or 0
		v9 = p5.dy or 0
		v10 = love.timer.getTime()
		v11 = tonumber(p5.luckyNailCol)
		v12 = p1 and p1._blastNailFX or {
			p = 0
		}

		if p1 then
			p1._blastNailFX = v12
		end

		if v11 then
			v12.col = v11
		end

		v12.last = v10
		v12.p = math.max(0, math.min(1, v12.p + (v11 and 1 or -1) * math.max(0, math.min(0.1, v10 - (v12.last or v10))) / 0.36))
		v14 = math.max(0, math.min(1, v12.p / 0.5))
		v15 = v14 * v14
		v16 = 1 - (1 - math.max(0, math.min(1, (v12.p - 0.5) / 0.5)))^2

		v17 = function(p1, p2, p3)
			local v3, v4, v5, v6
			if not p3 then
				return p2()
			end

			v3, v4, v5, v6 = love.graphics.getScissor()

			love.graphics.intersectScissor(-100000, -100000, 200000, math.floor(p1) + 100000)
			p2()

			if not v3 then
				love.graphics.setScissor()
			else
				love.graphics.setScissor(v3, v4, v5, v6)
			end
		end

		if v7 then
			love.graphics.push()
			love.graphics.translate(v6.ax or 0, v6.ay or 0)
			love.graphics.scale(v6.sx or 1, v6.sy or 1)
			love.graphics.translate(-(v6.ax or 0), -(v6.ay or 0))
		end

		fn160 = function(p1)
			return math.floor(p1.x + v8 + 0.5), math.floor(p1.y + v9 + 0.5)
		end

		v21 = p2[2]
		v19, v20 = love.graphics.getBlendMode()

		if p2[2] and v15 < 1 then
			v22, v23 = fn160(v21)

			v17(v23 + 24, function ()
				local v0, v1, v2, v4, v52, v6, v7, v8
				local blastPlunger, v102, v112, v12, v14, v17
				v0 = 1
				v1 = p5.enabled == true and not v11 and v15 <= 0
				v4 = v1 and not (p5.armed == true) and not (p5.pressT and v10 - p5.pressT < 0.16) and 1 or 2
				v52 = p4.buttonQuads[v4]
				v6, v7 = fn160(v21)
				v7 = v7 + math.floor(26 * v15 + 0.5)
				blastPlunger = require("src.ui.effects").blast_plunger.update(p1, v4 == 2, p5.pressT, v10)

				v102 = function()
					if blastPlunger.moving then
						v8.drawSprite(p4.button, v6, v7, v5, blastPlunger.d, blastPlunger.cap)
					else
						love.graphics.draw(p4.button, v5, v6, v7, 0, v5, v5)
					end
				end

				if not v1 and not v2 then
					v112 = math.max(0, math.min(1, p5.disabledDimMul or 0.72))

					love.graphics.setColor(v112, v112, v112, 0.95 * v0)
				else
					love.graphics.setColor(1, 1, 1, v0)
				end

				v102()
				v8.drawDust(blastPlunger, v6, v7, v5, v10)

				if v2 then
					love.graphics.setBlendMode("add", "alphamultiply")
					love.graphics.setColor(1, 0.62, 0.22, (0.16 + 0.14 * (0.5 + 0.5 * math.sin(v10 * math.pi * 2 * 1))) * v0)
					v102()
					love.graphics.setBlendMode(v19, v20)
				elseif v1 then
					if p5.hover and not blastPlunger.moving and getImageOutlineShader and getImageOutlineShader() then
						love.graphics.setShader(v112)
						v112:send("texelStep", {
							1 / (p4.button:getWidth() * v5),
							1 / (p4.button:getHeight() * v5)
						})
						v112:send("outlineColor", {
							0.9294117647058824,
							0.9019607843137255,
							0.9529411764705882,
							1
						})
						v112:send("threshold", 0.01)
						v112:send("radiusPx", 2)
						love.graphics.setColor(1, 1, 1, 1)
						love.graphics.draw(p4.button, v52, v6, v7, 0, v5, v5)
						love.graphics.setShader(love.graphics.getShader())
					end

					if (p1 and p1.nudgeButtons and p1.nudgeButtons.enabledPulse or {}).enabled ~= false then
						v14 = tonumber(v12.alphaMin or 0.06) or 0.06
						v17 = v12.alphaMax or 0.2
						v17 = v12.color or {
							1,
							1,
							1
						}

						love.graphics.setBlendMode("add", "alphamultiply")
						love.graphics.setColor(v17[1] or 1, v17[2] or 1, v17[3] or 1, v14 + ((tonumber(v17) or 0.2) - v14) * (0.5 + 0.5 * math.sin(2 * math.pi * (tonumber(v12.freqHz or 1.15) or 1.15) * v10)))
						v102()
						love.graphics.setBlendMode(v19, v20)
					end
				end

				if (p5.blinkAlpha or 0) > 0 then
					v112 = p5.blinkCol or {
						1,
						0,
						0
					}

					love.graphics.setColor(v112[1], v112[2], v112[3], p5.blinkAlpha * v0)
					v102()
				end
			end, v15 > 0)
		end

		v24 = p3 and p3.ui

		if v12.col and p2[v22] and v16 > 0 and v24 and v24.stopButton and v24.stopButtonQuads then
			v25, v26 = fn160(v23)

			v17(v26 + 26, function ()
				local v0, v1, v2, v3, v4, v52, v6
				v0 = v11 ~= nil and p5.enabledByIndex and p5.enabledByIndex[v22] == true
				v1 = p5.anims and p5.anims[v22]
				v3 = v24.stopButtonQuads[v0 and not (v1 and v1.active) and 1 or 2]
				v4, v52 = fn160(v23)
				v52 = v52 + math.floor(28 * (1 - v16) + 0.5)

				if not v0 then
					v6 = math.max(0, math.min(1, p5.disabledDimMul or 0.72))

					love.graphics.setColor(v6, v6, v6, 0.95)
				else
					love.graphics.setColor(1, 1, 1, 1)
				end

				love.graphics.draw(v24.stopButton, v3, v4, v52, 0, v5, v5)

				if v0 and v16 >= 1 and (p5.hoverIdx or 0) == v22 and getImageOutlineShader and getImageOutlineShader() then
					love.graphics.setShader(v6)
					v6:send("texelStep", {
						1 / (v24.stopButton:getWidth() * v5),
						1 / (v24.stopButton:getHeight() * v5)
					})
					v6:send("outlineColor", {
						0.9294117647058824,
						0.9019607843137255,
						0.9529411764705882,
						1
					})
					v6:send("threshold", 0.01)
					v6:send("radiusPx", 2)
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(v24.stopButton, v3, v4, v52, 0, v5, v5)
					love.graphics.setShader(love.graphics.getShader())
				end

				if v0 and not v2 and (p5.pulseAlpha or 0) > 0 then
					v6 = p5.pulseCol or {
						1,
						1,
						1
					}

					love.graphics.setBlendMode("add", "alphamultiply")
					love.graphics.setColor(v6[1] or 1, v6[2] or 1, v6[3] or 1, p5.pulseAlpha)
					love.graphics.draw(v24.stopButton, v3, v4, v52, 0, v5, v5)
					love.graphics.setBlendMode(v19, v20)
				end
			end, v16 < 1)
		end

		love.graphics.setColor(1, 1, 1, 1)

		if v7 then
			love.graphics.pop()
		end
	end
M.drawIncomingSymbolPreview = function (p1, p2, p3, p4, p5, p6)
		if not p1 or not p1.slot or not p2 or not p3 or p6 and p6.cycle then
			return nil
		end

		if not p4 and not p5 then
			return nil
		end

		return require("src.ui.effects").incoming_preview.draw(p1, p2, p3, p4, p5, p6, isTexture, getAlphaMaskTintShader())
	end
M.drawOracleHandMirrorPreview = function (p1, p2, p3, p4)
		local v4, v5, v9
		v4 = p1 and p1._blastAim and p1._blastAim.active and p4 and p4.firstIncomingByCol
		v5 = M._oraclePreviewVisuals or {}

		for v9 = 1, 3 do
			v5[v9] = M.drawIncomingSymbolPreview(p1, p2, p3, v4 and v4[v9] and {
				col = v9,
				symbol = v4[v9]
			} or nil, v5[v9], {
				direction = p1 and p1._blastAim and p1._blastAim.options and p1._blastAim.options.rise and -1 or 1
			})
		end

		M._oraclePreviewVisuals = next(v5) and v5 or nil
	end
M.drawResonoscopeNudgePreview = function (p1, p2, p3, p4, p5)
		M._resonoscopePreviewVisual = M.drawIncomingSymbolPreview(p1, p2, p3, p4, M._resonoscopePreviewVisual, p5)
	end
M.drawGridBlinkOverlay = function (p1, p2, p3, p4, p5, p6, p7)
		local v7, v8, v9, v11, v12, v13, v14, v15
		local v16, v17, v18, v19, v20, v21, v22, v23
		local v24, v25, v26, v27, v28, v29, v33, v34
		local v35, v36, v37, v38, v39, v40, v41, v42
		local v43, fn169, v45, v46, v47, v48, v49, v50
		local v51, v52, v53, v54, v55, v56, v57, v58
		local v59, v60, v61, v62, v63, v64, v65, v68
		if not p1 or not p2 or not p4 then
			return
		end

		if not p1.slot then
			return
		end

		v8 = p2.x
		v9 = p2.y
		v7 = p1.slot
		v14 = math.floor(math.min(p2.w / v7.cols, p2.h / v7.rows) * 0.72)

		if (p6 or 0) <= 0 then
			return
		end

		v15 = p7 and p7[1] or 1
		v16 = p7 and p7[2] or 1
		v17 = p7 and p7[3] or 1
		v18 = p1 and p1.slot and p1.slot.gridFX or nil
		v19 = v18 and v18.active == true or false
		v20 = v18 and v18.sx or 1
		v21 = v18 and v18.sy or 1
		v22 = v18 and v18.jx or 0
		v23 = v18 and v18.jy or 0
		v24 = v18 and v18.ax or 0
		v25 = v18 and v18.ay or 0

		v26 = function(p1, p2)
			if not v19 then
				return p1, p2
			end

			return v24 + (p1 - v24) * v20 + v22, v25 + (p2 - v25) * v21 + v23
		end

		if not (getAlphaMaskTintShader or M and M.getAlphaMaskTintShader) then
			return
		end

		v27 = getAlphaMaskTintShader or M and M.getAlphaMaskTintShader
		v28 = v27()

		if not v28 then
			return
		end

		love.graphics.setShader(v28)
		v28:send("u_tint", {
			v15,
			v16,
			v17
		})
		v28:send("u_alpha", p6)
		love.graphics.setColor(1, 1, 1, 1)

		v29 = p1 and p1.slot and p1.slot.rightmostColOffsetPx or 0

		for v33 = 1, v7.cols do
			v34 = v8 + (v33 - 1) * v12

			if v33 == v7.cols and v29 ~= 0 then
				v34 = v34 + v29
			end

			v35 = math.floor(v34 + 0.5)
			v36 = math.floor(v9 + 0.5)
			v37 = math.floor(v12 + 0.5)
			v38 = math.floor(v11 + 0.5)

			if v19 then
				v39 = v24 + (v34 - v24) * v20 + v22
				v40 = v24 + (v34 + v12 - v24) * v20 + v22
				v41 = v25 + (v9 - v25) * v21 + v23
				v42 = v25 + (v9 + v11 - v25) * v21 + v23
				v43 = math.min(v39, v40)
				v45 = math.min(v41, v42)
				v35 = math.floor(v43 + 0.5)
				v36 = math.floor(v45 + 0.5)
				v37 = math.max(0, math.floor(math.max(v39, v40) - v43 + 0.5))
				v38 = math.max(0, math.floor(math.max(v41, v42) - v45 + 0.5))
			end

			love.graphics.setScissor(v35, v36, v37, v38)

			if p5 and p5[v33] and p5[v33].spinning then
				v39 = p5[v33]
				v40 = v39.sequence
				v41 = v39.sequenceLen or v40 and #v40 or 0

				if v40 and v41 > 0 then
					v42 = math.floor(v34 + v12 / 2 + 0.5)
					v43 = v39.pos or 0

					fn169 = function(p1, p2)
						return (p1 - 1) % p2 + 1
					end

					v45 = function(p1)
						if p1 >= 1 and p1 <= v41 then
							return v40[p1]
						end

						if v39.strip and v39.stripLen and v39.stripStart then
							return v39.strip[fn169(v39.stripStart + p1 - 1, v39.stripLen)]
						end

						return nil
					end

					v46 = 0

					if v39.hit and v39.hit.active then
						v46 = (v39.hit.offset or 0) * v13
					end

					v47 = 1
					v48 = 1

					if v39.hit then
						v47 = v39.hit.squashX or 1
						v48 = v39.hit.squashY or 1
					end

					for v54 = math.ceil(-v43), math.floor(v7.rows + 1 - v43) + 1 do
						if v45(v54) then
							v58 = v42
							v59 = v9 + (v54 - 1 + v43 + 0.5) * v13 + v46

							if v19 then
								v58, v59 = v26(v42, v57)
							end

							v60 = math.floor(v58 - v14 / 2 + 0.5)
							v61 = math.floor(v59 - v14 / 2 + 0.5)

							if isTexture(p4, v55) then
								love.graphics.push()
								love.graphics.translate(v58, v59)
								love.graphics.scale((v47 or 1) * (v19 and v20 or 1), (v48 or 1) * (v19 and v21 or 1))
								love.graphics.translate(-v58, -v59)

								v65 = math.floor(v14 * 0.1)
								v68 = math.max(1, math.min(math.floor((v14 - v65 * 2) / v62:getWidth()), math.floor((v14 - v65 * 2) / v62:getHeight())))

								love.graphics.draw(v62, v60, v61, 0, v68, v68)
								love.graphics.pop()
							else
								v63 = math.floor(v14 * 0.18)
								v64 = v14 - v63 * 2

								love.graphics.setShader()
								love.graphics.setColor(v15, v16, v17, p6)
								love.graphics.rectangle("fill", v60 + v63, v61 + v63, v64, v64)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.setShader(v28)
							end
						end
					end
				end
			else
				v39 = nil
				v40 = 0
				v41 = 1
				v42 = 1

				if p5 and p5[v33] then
					if p5[v33].finalSymbols then
						v39 = p5[v33].finalSymbols
					end

					if p5[v33].hit then
						if p5[v33].hit.active then
							v40 = (p5[v33].hit.offset or 0) * v13
						end

						v41 = p5[v33].hit.squashX or 1
						v42 = p5[v33].hit.squashY or 1
					end
				end

				for v46 = 1, v7.rows do
					v49 = math.floor(v34 + v12 / 2 + 0.5)
					v50 = math.floor(v9 + (v46 - 0.5) * v13 + 0.5 + v40)

					if v19 then
						v49, v50 = v26(v47, v48)
					end

					v51 = math.floor(v49 - v14 / 2 + 0.5)
					v52 = math.floor(v50 - v14 / 2 + 0.5)

					if v39 and v39[v46] or p3 and p3[v46] and p3[v46][v33] then
						if not isTexture(p4, v53) then
							v55 = math.floor(v14 * 0.18)
							v56 = v14 - v55 * 2

							love.graphics.setShader()
							love.graphics.setColor(v15, v16, v17, p6)
							love.graphics.rectangle("fill", v51 + v55, v52 + v55, v56, v56)
							love.graphics.setColor(1, 1, 1, 1)
							love.graphics.setShader(v28)
						else
							love.graphics.push()
							love.graphics.translate(v49, v50)
							love.graphics.scale((v41 or 1) * (v19 and v20 or 1), (v42 or 1) * (v19 and v21 or 1))
							love.graphics.translate(-v49, -v50)

							v57 = math.floor(v14 * 0.1)
							v60 = math.max(1, math.min(math.floor((v14 - v57 * 2) / v54:getWidth()), math.floor((v14 - v57 * 2) / v54:getHeight())))

							love.graphics.setColor(1, 1, 1, 1)
							love.graphics.draw(v54, v51, v52, 0, v60, v60)
							love.graphics.setColor(1, 1, 1, 1)
							love.graphics.pop()
						end
					end
				end
			end

			love.graphics.setScissor()
		end

		love.graphics.setShader()
	end
M.drawEffectSpawnSprite = function (p1, p2, p3, p4, p5, p6)
		local v6, v7, v8, v9, v10, v11
		if p5 < 0 then
			return
		end

		if not p6._spawnSprite then
			v6, v7 = p1:getDimensions()
			p6._spawnSprite = {
				entity = {
					grade = "normal",
					facing = 1,
					spawnVFX = {
						dur = {
							0.2,
							0.35,
							0.25
						},
						tint = {
							0.61,
							0.73,
							0.78
						}
					}
				},
				unit = {
					image = p1,
					frameW = v6,
					frameH = v7
				},
				quad = love.graphics.newQuad(0, 0, v6, v7, v6, v7)
			}
		end

		p6._spawnSprite.entity.spawnVFX.spawnAnchor = nil

		if p5 < 0.2 then
			v7.t = p5
			v7.phase = 1
		elseif p5 < 0.55 then
			v7.t = p5 - 0.2
			v7.phase = 2
		else
			v7.t = p5 - 0.55
			v7.phase = 3
		end

		v8, v9, v10, v11 = spawnVfxProgress(v6.entity)

		love.graphics.push("all")
		love.graphics.setShader()
		love.graphics.setBlendMode("alpha", "alphamultiply")
		love.graphics.setColor(1, 1, 1, v8)
		love.graphics.draw(p1, p2, p3, 0, p4, p4)
		drawCustomSpawnImage(v6.entity, v6.unit, v6.quad, p2, p3, v6.unit.frameH * p4, p4, p4, v9, v10, v11)
		love.graphics.pop()
	end
M.getWhiteFlashShader = getWhiteFlashShader
M.getAlphaMaskTintShader = getAlphaMaskTintShader
M.warmShaders = function ()
		local v0, v2, v3, v4
		v0 = ipairs
		v2 = M._warmShaderGetters or {}

		for v3, v4 in v0(v2) do
			pcall(v4)
		end
	end
M.getSweepShader = getSweepShader
M.gameOverRevealSec = 2.5
M.formatRunTime = function (p1)
		local v1, v2, v3
		p1 = math.max(0, math.floor(tonumber(p1) or 0))
		v2 = math.floor(p1 % 3600 / 60)
		v3 = p1 % 60

		if math.floor(p1 / 3600) > 0 then
			return string.format("%d:%02d:%02d", v1, v2, v3)
		end

		return string.format("%02d:%02d", v2, v3)
	end
M.runTimeIcon = function ()
		local v0, v1
		if M._runTimeIcon == nil then
			v0, v1 = pcall(love.graphics.newImage, "src/sprites/icons/imprinticons/shortsicons/hourglass.png")

			if v0 and v1 then
				v1:setFilter("nearest", "nearest")
			end

			M._runTimeIcon = v0 and v1 or false
		end

		return M._runTimeIcon or nil
	end
M.rankIcon = function (p1)
		local v1, v2, v3
		if tonumber(p1) and rankTrophyIcons[math.min(4, math.floor(p1))] then
			M._rankMedals = M._rankMedals or {}

			if M._rankMedals[v1] == nil then
				v2, v3 = pcall(love.graphics.newImage, v1)

				if v2 and v3 then
					v3:setFilter("nearest", "nearest")
				end

				M._rankMedals[v1] = v2 and v3 or false
			end

			if M._rankMedals[v1] then
				return M._rankMedals[v1]
			end
		end

		if M._rankIcon == nil then
			v2, v3 = pcall(love.graphics.newImage, "src/sprites/icons/menu/trophy.png")

			if v2 and v3 then
				v3:setFilter("nearest", "nearest")
			end

			M._rankIcon = v2 and v3 or false
		end

		return M._rankIcon or nil
	end
M.RANK_LINE_GAP = 11
M.RANK_ICON_GAP = 4
M.RANK_LINE_MAX_W = 176
M.RANK_STATE_KEYS = {
		queued = "endless_rank_later",
		failed = "endless_rank_none",
		sending = "endless_rank_sending",
		not_ranked = "endless_rank_none",
		unsent = "endless_rank_none",
		review = "endless_rank_review",
		pending = "endless_rank_later"
	}
M.rankLine = function (p1, p2)
		local v2, v3
		if type(p1) ~= "table" then
			return nil
		end

		v2 = tonumber(p1.rank)

		if p1.state == "ranked" then
			if not v2 or v2 < 1 then
				return nil
			end

			v3 = tonumber(p1.previousRank)

			return {
				link = true,
				text = string.format(language.getText("endless_rank_global_fmt", p2), v2),
				color = p1.best and {
					1,
					0.86,
					0.45
				} or {
					1,
					1,
					1
				},
				up = v3 and v2 < v3 and v3 - v2 or nil,
				place = v2
			}
		end

		if not M.RANK_STATE_KEYS[p1.state] then
			return nil
		end

		return {
			dim = true,
			text = language.getText(v3, p2),
			color = {
				0.8,
				0.8,
				0.8
			}
		}
	end
M.drawRunTimeLine = function (p1, p2, p3, p4, p5, p6, p7, p8)
		local v8, v9, fn235, v11, v12, v13, v14, v15
		local v16, v17, v18, v19, v20, v21, textFit, v23
		local v24, v25, v26, v27, v28
		v8 = M.runTimeIcon()
		v9 = rawget(_G, "measureChineseMixedTextWidth")
		fn235 = function(p1, p2)
			return v9 and v9(p2, p1) or p1:getWidth(p2)
		end
		v11 = v8 and 9 or 0
		v12 = v8 and 3 or 0
		v13 = v11 + v12 + fn235(p1, p2)
		v14 = p7 and M.rankIcon(p7.place) or nil
		v15 = p1
		v16 = 1
		v17 = 0
		v18 = 0

		if p7 then
			v19 = p7.up and tostring(p7.up) or nil
			v17 = (function (p1, p2)
				v18 = v19 and 10 + math.floor(fn235(p1, v19) * p2 + 0.5) or 0

				return (v14 and 14 + M.RANK_ICON_GAP or 0) + math.floor(fn235(p1, p7.text) * p2 + 0.5) + v18 + (p7.link and 6 or 0)
			end)(p1, 1)

			if p8 and p8 < v13 + M.RANK_LINE_GAP + v17 then
				v21, textFit = require("src.ui.widgets").text_fit.smallFont(_G.currentGameLang or "ko", p1)

				if v21 then
					v15 = v21
					v17 = v20(v21, textFit or 1)
				end
			end
		end

		v20 = math.floor(p3 - (v13 + (p7 and M.RANK_LINE_GAP + v17 or 0)) / 2 + 0.5)
		p4 = math.floor(p4)
		v21 = love.graphics.getFont()

		love.graphics.setFont(p1)

		if v8 then
			love.graphics.setColor(1, 1, 1, p6)
			love.graphics.draw(v8, v20 - 4, p4)
		end

		love.graphics.setColor(p5[1], p5[2], p5[3], p6)
		love.graphics.print(p2, v20 + v11 + v12, p4 + 1)

		textFit = nil

		if p7 then
			v24 = v20 + v13 + M.RANK_LINE_GAP

			if v14 then
				love.graphics.setColor(1, 1, 1, p6 * (p7.dim and 0.45 or 1))
				love.graphics.draw(v14, v23 - 1, p4 - 1 - (p7.hover and 1 or 0))

				v23 = v23 + 14 + M.RANK_ICON_GAP
			end

			v25 = p4 + 2

			if v15 ~= p1 then
				v25 = v25 + math.floor((p1:getHeight() - v15:getHeight() * v16) * 0.5 + 0.5)
			end

			love.graphics.setFont(v15)

			v26 = p7.color

			love.graphics.setColor(v26[1], v26[2], v26[3], p6)
			love.graphics.print(p7.text, v23, v25, 0, v16, v16)

			if p7.up then
				v27 = v23 + math.floor(fn235(v15, p7.text) * v16 + 0.5) + 3
				v28 = p4 + 6

				love.graphics.setColor(0.48, 0.82, 0.56, p6)
				love.graphics.rectangle("fill", v27 + 2, v28, 1, 1)
				love.graphics.rectangle("fill", v27 + 1, v28 + 1, 3, 1)
				love.graphics.rectangle("fill", v27, v28 + 2, 5, 1)
				love.graphics.print(tostring(p7.up), v27 + 7, v25, 0, v16, v16)
			end

			if p7.link then
				v27 = v23 + math.floor(fn235(v15, p7.text) * v16 + 0.5)

				if p7.up then
					v27 = v27 + 3 + 7 + math.floor(fn235(v15, tostring(p7.up)) * v16 + 0.5)
				end

				require("src.ui.ranking").drawChevron(v27 + 3 + (p7.hover and 1 or 0), p4 + 5, p7.hover and {
					1,
					0.86,
					0.45
				} or p5, p6, false)

				textFit = {
					h = 16,
					x = v24 - 3,
					y = p4 - 2,
					w = v27 + 3 + 3 + 3 - (v24 - 3)
				}
			end
		end

		if v21 then
			love.graphics.setFont(v21)
		end

		return textFit
	end
M.drawGameOverScreen = function (p1, p2, ui, p4)
		local v4, v5, v6, v7, v8, v10, v11, v14
		local v15, v16, v21, v22, v23, v24, v25, v26
		local v27, v28, v29, v30, v31, v32, v33, v34
		local v35, v36, v37, v38, lastResult, v40, v41, v42
		local v43, v44, v45, v46, v47, v48, v49, v50
		local v51, v52, v53, v54, v55, v56, v57, v58
		local v59, v60, v61, unit2, v63, v64, unit3, v66
		local v67, v68, v69, v70, v71, v72, v73, v74
		local v75, v76, v77, v78, v79, v80, v81, v82
		local v83, v84, v85, v86, v87, v88, v89, v90
		local v91, v92, ranking, v94, v96, v97, v99, v102
		local v103, v104, v105, v106, v107, v108, v109, v110
		if not ui.gameOver then
			return
		end

		p1._gameOverBestUnitRect = nil
		p1._gameOverRankLineRect = nil
		v4 = ui.gameClear == true
		v5 = p4 and p4.ui or {}
		v6, v7 = nil

		if p1 and p1.virtual then
			v7 = p1.virtual.H
			v6 = p1.virtual.W
		else
			v6, v7 = love.graphics.getDimensions()
		end

		v8 = ui.gameOverT or 0

		love.graphics.setColor(0, 0, 0, math.min(0.65, v8 * 4))
		love.graphics.rectangle("fill", 0, 0, v6, v7)

		if math.min(1, math.max(0, (v8 - 0.1) * 4)) > 0 then
			love.graphics.setColor(1, 1, 1, v10)

			v14 = math.max(240, math.min(560, v6 - 24))
			v15 = math.max(180, math.min(320, v7 - 24))

			if not v4 and v5.gameOverDefeatScreen or v5.gameOverScreen then
				v14, v15 = v11:getDimensions()
			end

			v16 = 1
			v21 = math.floor(v6 / 2 - v14 / 2)
			v22 = math.floor(v7 / 2 - v15 / 2 + math.floor((1 - v10) * 50) + (p1.gameOver and p1.gameOver.windowOffsetY or 0))

			if not v11 then
				love.graphics.setColor(0.07058823529411765, 0.0784313725490196, 0.10588235294117647, 0.96 * v10)
				love.graphics.rectangle("fill", v21, v22, v14, v15, 8, 8)
				love.graphics.setColor(0.3843137254901961, 0.3333333333333333, 0.396078431372549, v10)
				love.graphics.setLineWidth(2)
				love.graphics.rectangle("line", v21, v22, v14, v15, 8, 8)
			else
				love.graphics.setColor(1, 1, 1, v10)
				love.graphics.draw(v11, v21, v22, 0, v16, v16)
			end

			v24 = v21 + v14 / 2
			v25 = 2
			v26 = 1.3
			v27 = 1.1
			v28 = 0.25
			v29 = 0.6
			v30 = 0.95
			v31 = 1.3
			v32 = 1.65
			v33 = 2
			v34 = 2.1
			v35 = 2.2

			v36 = function(p1)
				local v1, v2, v3
				if v8 - p1 < 0 then
					return 0, 1
				end

				v2 = v10
				v3 = 1

				if v1 < 0.1 then
					v3 = 1 + 0.5 * math.exp(-30 * v1)
				end

				return v2, v3
			end

			v37 = function(p1)
				return math.min(1, math.max(0, (v8 - p1) * 4)) * v10
			end

			v38 = function(p1, p2, p3)
				local v3
				v3 = p1:getHeight()

				return (v3 * p2 - v3 * p3) / 2
			end

			lastResult = require("src.game.endless").lastResult(ui)
			v40 = v4 and require("src.game.run_report").finishedCampaign(ui) or nil
			v41 = v40 and v40.result.cleared and v40.result or nil

			if v10 > 0 then
				love.graphics.setFont(p1.fontGameOver)

				v43 = _G.currentGameLang or "ko"
				v44 = v4 and language.getText("victory_title", v43) or language.getText("defeat_title", v43)
				v48 = p1.fontGameOver:getHeight() * v25
				v50 = v22 + (p1.gameOver and p1.gameOver.titleY or 30) + 0 + (v48 - (v48 + 20)) / 2 + 2.5

				if lastResult or v41 then
					v45 = v45 - (p1.gameOver and p1.gameOver.endlessTitleLift or 5)
					v49 = v49 + 12
					v50 = v50 - 3
				end

				v52 = v23 * 0.2
				v53 = v21 + (p1.gameOver and p1.gameOver.titleCenterX or v23 * 0.5)
				v58 = getSharedHorizontalFadeMesh()

				love.graphics.setColor(0, 0, 0, 0.8 * v42)
				love.graphics.draw(v58, v53, v50, 0, v52, v49)

				v60, v61, unit2 = unpack({
					0.3843137254901961,
					0.3333333333333333,
					0.396078431372549
				})
				v64 = 1

				love.graphics.setColor(v60, v61, unit2, 1 * v42)
				love.graphics.draw(v58, v53, v50, 0, v52, v64)
				love.graphics.draw(v58, v53, v50 + v49 - v64, 0, v52, v64)

				if v4 then
					love.graphics.setColor(0.48, 0.82, 0.56, v42)
				else
					love.graphics.setColor(0.8, 0.4, 0.45, v42)
				end

				love.graphics.print(v44, math.floor(v51 - p1.fontGameOver:getWidth(v44) * v46 / 2 + 0.5), math.floor(v45 + v47 + 0.5), 0, v46, v46)

				if lastResult then
					if package.loaded["src.leaderboard"] and M.rankLine(v66.status(lastResult.runId), v43) and v67.link then
						v67.link = require("src.ui.ranking").available() or nil
						v68 = p1.gameOverButtonState and p1.gameOverButtonState.rankLine
						v67.hover = v67.link and v68 and v68.hover or nil
					end

					p1._gameOverRankLineRect = M.drawRunTimeLine(p1.fontGameOver, M.formatRunTime(p1.sessionPlayTimeSec), v51, v45 + (p1.gameOver and p1.gameOver.endlessCaptionY or 25), {
						0.8,
						0.8,
						0.8
					}, v42, v67, M.RANK_LINE_MAX_W)
				elseif v41 then
					v66 = require("src.ui.ranking")
					v67 = package.loaded["src.leaderboard"]
					v68 = nil

					if v41.eligible then
						if v67 and M.rankLine(v67.status(v40.runId), v43) and v68.link then
							v68.link = v66.available() or nil
							v69 = p1.gameOverButtonState and p1.gameOverButtonState.rankLine
							v68.hover = v68.link and v69 and v69.hover or nil
						end
					elseif v66.available() then
						v69 = ipairs
						v71 = v41.why or {}

						for v72, v73 in v69(v71) do
							if v73 == "resumed" or v73 == "partial" then
								v68 = {
									dim = true,
									text = language.getText("speedrun_unranked", v43),
									color = {
										0.8,
										0.8,
										0.8
									}
								}
							elseif v73 == "rewound" then
								v68 = {
									dim = true,
									text = language.getText("speedrun_rewound", v43),
									color = {
										0.8,
										0.8,
										0.8
									}
								}
							end
						end
					end

					p1._gameOverRankLineRect = M.drawRunTimeLine(p1.fontGameOver, v66.formatClear(v41.time), v51, v45 + (p1.gameOver and p1.gameOver.endlessCaptionY or 25), {
						0.8,
						0.8,
						0.8
					}, v42, v68, M.RANK_LINE_MAX_W)
				end
			end

			v43 = v22 + (p1.gameOver and p1.gameOver.waveY or 140)
			v44 = v22 + (p1.gameOver and p1.gameOver.playTimeLabelY or 190)
			v45 = v22 + (p1.gameOver and p1.gameOver.playTimeValueY or 210)
			v46 = v22 + (p1.gameOver and p1.gameOver.bestUnitLabelY or 140)
			v47 = v22 + (p1.gameOver and p1.gameOver.sharedInfoY or 240)
			v48 = v22 + (p1.gameOver and p1.gameOver.unitNameY or 240)
			v49 = p1.gameOver and p1.gameOver.leftColRatio or 0.25
			v50 = p1.gameOver and p1.gameOver.rightColRatio or 0.75
			v51 = v21 + v23 * v49
			v52 = v21 + v23 * v50
			v53 = math.max(24, v23 * math.abs(v50 - v49) - 12)

			v54 = function(p1, p2, p3, p4, p5, p6, p7)
				local v7, v8, v9, textFit, v11
				love.graphics.setColor(p4[1], p4[2], p4[3], p5)

				v8 = love.graphics.getFont()

				if v53 < p1.fontGameOver:getWidth(p1) * v27 then
					v9, textFit = require("src.ui.widgets").text_fit.smallFont(_G.currentGameLang or "ko", v7)

					if v9 then
						p3 = p3 + math.floor((v7:getHeight() - v9:getHeight() * textFit) * p6 * 0.5 + 0.5)
						p6 = p6 * textFit
						v7 = v9

						love.graphics.setFont(v9)
					end
				end

				love.graphics.print(p1, math.floor(p2 - v7:getWidth(p1) * p6 / 2), math.floor(p3), 0, p6, p6)

				if p7 then
					require("src.ui.widgets").unit_name_sweep.draw(p1, textFit, v11, p6, p6, p7, p5, v7)
				end

				if v8 and v7 ~= p1.fontGameOver then
					love.graphics.setFont(v8)
				end
			end

			v55, v56 = v36(v29)

			if v55 > 0 then
				v59 = v26 * v56

				v54(string.format(language.getText("wave_label_fmt", _G.currentGameLang or "ko"), ui.wave and ui.wave.id or 0), v51, v43 + v38(p1.fontGameOver, v26, v59), {
					0.8,
					0.8,
					0.8
				}, v55, v59)
			end

			v57 = language.getText("play_time_label", _G.currentGameLang or "ko")
			v58 = string.format("%02d:%02d", math.floor((p1.sessionPlayTimeSec or 0) / 60), math.floor((p1.sessionPlayTimeSec or 0) % 60))
			v59 = {
				1,
				1,
				1
			}

			if lastResult then
				v57 = language.getText("endless_best_label", _G.currentGameLang or "ko")

				if not lastResult.newBest then
					v58 = tostring(lastResult.best.wave)
				else
					v59 = {
						1,
						0.86,
						0.45
					}
					v58 = language.getText("endless_new_record", v60)
				end
			elseif v41 then
				v57 = language.getText("campaign_best_label", _G.currentGameLang or "ko")

				if not v41.newBest then
					v58 = v41.bestTime and require("src.ui.ranking").formatClear(v41.bestTime) or "-"
				else
					v59 = {
						1,
						0.86,
						0.45
					}
					v58 = language.getText("endless_new_record", v60)
				end
			end

			v60, v61 = v36(v30)

			if v60 > 0 then
				unit2 = v27 * v61
				v63 = v38(p1.fontGameOver, v27, unit2)

				v54(v57, v51, v44 + v63, {
					0.7,
					0.7,
					0.7
				}, v60, unit2)
				v54(v58, v51, v45 + v63, v59, v60, unit2)
			end

			v63 = "-"
			v64 = {
				1,
				1,
				1,
				1
			}
			unit3 = nil

			v66 = function(p1)
				local v1, v4, v6
				if not p1 then
					return {
						1,
						1,
						1,
						1
					}
				end

				if p1.jackpot5th == true or p1.grade == "prism" then
					v4 = (p1 and p1.battle and (p1.battle.jackpotFoil or p1.battle.jackpotRainbow) or {}).cycleSec or 4
					v6 = getPhasedSweepTime(love.timer.getTime(), p1, v4) / v4 * 2 * math.pi

					return {
						clamp(0.7 + 0.3 * math.sin(v6 + 0), 0, 1),
						clamp(0.65 + 0.35 * math.sin(v6 + 2.1), 0, 1),
						clamp(0.75 + 0.25 * math.sin(v6 + 4.2), 0, 1),
						1
					}
				end

				if v1 == "special" then
					return {
						0.9411764705882353,
						0.30980392156862746,
						0.8470588235294118,
						1
					}
				elseif v1 == "advanced" then
					return {
						0.52,
						0.88,
						0.62,
						1
					}
				elseif v1 == "rare" then
					return {
						0.44,
						0.68,
						0.96,
						1
					}
				elseif v1 == "legendary" then
					return {
						0.9215686274509803,
						0.5725490196078431,
						0.16862745098039217,
						1
					}
				end

				return {
					1,
					1,
					1,
					1
				}
			end

			if require("src.game.combat").battle_results.bestUnit(ui) then
				v68 = _G.currentGameLang or "ko"

				if not unit2.subclassName or v67 == "?" or v67 == "" then
					v69 = unit2.sym
					v70 = tonumber(unit2.rank or 1) or 1
					v71 = unit2.subclass
					v67 = v69 == "W" and (v70 == 1 and (unit2.grade == "prism" or unit2.jackpot5th == true) and "슬레이어" or v70 == 1 and unit2.grade == "legendary" and "해골 투사" or v70 == 1 and unit2.grade == "rare" and "투사" or v70 == 1 and unit2.grade == "advanced" and "철퇴병" or v70 >= 3 and "기사" or v70 >= 2 and "병사" or "전사") or v69 == "A" and (v70 == 1 and (unit2.grade == "prism" or unit2.jackpot5th == true) and "명궁" or v70 == 1 and (unit2.grade == "legendary" or unit2.grade == "legend" or unit2.grade == "l") and "해골궁수" or v70 >= 3 and "명궁" or v70 >= 2 and "석궁수" or "궁수") or v69 == "S" and (v70 == 1 and (unit2.grade == "prism" or unit2.jackpot5th == true) and "랜서" or v70 == 1 and (unit2.grade == "legendary" or unit2.grade == "legend" or unit2.grade == "l") and "백골 창병" or v70 >= 3 and "근위병" or v70 >= 2 and "창위병" or "창병") or v69 == "M" and (v70 == 3 and (unit2.grade == "prism" or unit2.jackpot5th == true) and "예언자" or v70 == 2 and (unit2.grade == "prism" or unit2.jackpot5th == true) and "예지술사" or v70 == 1 and (unit2.grade == "prism" or unit2.jackpot5th == true) and "금단술사" or v70 == 1 and (unit2.grade == "legendary" or unit2.grade == "legend" or unit2.grade == "l") and "해골술사" or v70 >= 3 and "대마법사" or v70 >= 2 and "주술사" or v70 == 1 and unit2.grade == "advanced" and "마도사" or "마법사") or v69 == "H" and (v70 == 3 and (unit2.grade == "prism" or unit2.jackpot5th == true) and "숲의 심장" or v70 == 2 and (unit2.grade == "prism" or unit2.jackpot5th == true) and "실반" or v70 == 1 and (unit2.grade == "prism" or unit2.jackpot5th == true) and "환수기병" or v70 == 1 and (unit2.grade == "legendary" or unit2.grade == "legend" or unit2.grade == "l") and "사령기병" or v70 == 1 and unit2.grade == "advanced" and "철기병" or v70 >= 3 and "중기병" or v70 >= 2 and "돌격병" or "기병") or v69 == "D" and (v71 == "엔트" and "엔트" or v71 == "빅터" and "빅터" or v71 == "엔트로드" and "엔트로드" or v71 == "프랑켄슈타인" and "프랑켄슈타인" or v71 == "드루이드" and "드루이드" or v70 >= 2 and "황제" or v70 == 1 and (unit2.grade == "prism" or unit2.jackpot5th == true) and "천사" or v70 == 1 and (unit2.grade == "legendary" or unit2.grade == "legend" or unit2.grade == "l") and "셰이드" or v70 == 1 and unit2.grade == "rare" and "수호자" or v70 == 1 and unit2.grade == "advanced" and "드루이드" or "결투사") or "유닛"
				end

				v63 = language.translateUnitName(v67, v68)
				v64 = v66(unit2)

				if p4 and p4.units then
					if unit2.subclassKey and p4.units[unit2.subclassKey] then
						unit3 = p4.units[unit2.subclassKey]
					elseif unit2.subclassName and p4.units[unit2.subclassName] then
						unit3 = p4.units[unit2.subclassName]
					elseif unit2.subclass and p4.units[unit2.subclass] then
						unit3 = p4.units[unit2.subclass]
					end
				end

				if not unit3 and unit2.sym == "D" and tonumber(unit2.rank or 1) == 1 and p4 and p4.units then
					if (unit2.grade == "prism" or unit2.jackpot5th == true) and p4.units["천사"] then
						unit3 = p4.units["천사"]
					elseif (unit2.grade == "legendary" or unit2.grade == "legend" or unit2.grade == "l") and p4.units["셰이드"] then
						unit3 = p4.units["셰이드"]
					elseif unit2.grade == "rare" and p4.units["수호자"] then
						unit3 = p4.units["수호자"]
					elseif unit2.grade == "advanced" and p4.units["드루이드"] then
						unit3 = p4.units["드루이드"]
					end
				end

				if not unit3 and unit2.sym == "H" and tonumber(unit2.rank or 1) == 1 and p4 and p4.units and unit2.grade == "advanced" and p4.units["철기병"] then
					unit3 = p4.units["철기병"]
				end

				if not unit3 and unit2.sym == "W" and tonumber(unit2.rank or 1) == 1 and p4 and p4.units then
					if (unit2.grade == "prism" or unit2.jackpot5th == true) and p4.units["슬레이어"] then
						unit3 = p4.units["슬레이어"]
					elseif unit2.grade == "legendary" and p4.units["해골 투사"] then
						unit3 = p4.units["해골 투사"]
					elseif unit2.grade == "rare" and p4.units["투사"] then
						unit3 = p4.units["투사"]
					elseif unit2.grade == "advanced" and p4.units["철퇴병"] then
						unit3 = p4.units["철퇴병"]
					end
				end

				unit3 = unit3 or miniUnitSprite(p4, unit2.sym, unit2.rank, unit2.subclass, unit2.grade)
			end

			v67, v68 = v36(v31)

			if v67 > 0 then
				v54(language.translateUnitName("최고 유닛", _G.currentGameLang or "ko"), v52, v46 + v38(p1.fontGameOver, v27, v27 * v68), {
					1,
					0.85,
					0.4
				}, v67, v69)

				v71 = false

				if unit3 and unit3.image then
					v72 = 2.15 * v68
					v73 = v72
					v74 = v72
					v75 = unit3.animations and unit3.animations.idle or {
						speed = 0.15,
						frames = 1
					}
					v76 = nil
					v78 = v75.speed or 0.15
					v79 = love.timer.getTime()
					v80 = 1

					if (v75.frames or 1) and v77 > 1 and v78 and v78 > 0 then
						v80 = 1 + math.floor(v79 / v78) % v77
					end

					if unit3.quads.idle and unit3.quads.idle[v80] or unit3.quads.idle and unit3.quads.idle[1] then
						v71 = true
						v84 = math.floor(v52 - unit3.frameW * v73 / 2 - require("src.ui.widgets").sprite_anchor.footOffsetX(unit3, v73, unit2._turnShiftPx and 1 or unit2.facing) + 0.5 + (p1.gameOver and p1.gameOver.spriteOffsetX or 0))
						v85 = math.floor(v48 - unit3.frameH * v74 + (p1.gameOver and p1.gameOver.spriteOffsetY or -10))
						v86 = p1.battle and p1.battle.shadow or {}
						v87 = unit3.frameW or 16

						if unit3.shadowBaseWidth then
							v87 = unit3.shadowBaseWidth
						elseif unit3.bounds and unit3.bounds.idle and unit3.bounds.idle[1] and unit3.bounds.idle[1].w then
							v87 = unit3.bounds.idle[1].w
						end

						v88 = v86.widthMul or 0.75

						if unit3.shadowScale then
							v88 = v88 * unit3.shadowScale
						end

						v89 = math.floor(v87 * v88 + 0.5)

						if v86.minWidthPx then
							v89 = math.max(v89, v86.minWidthPx)
						end

						if v86.maxWidthPx and v86.maxWidthPx > 0 then
							v89 = math.min(v89, v86.maxWidthPx)
						end

						if v89 % 2 == 0 then
							v89 = (not v86.maxWidthPx or v89 + 1 <= v86.maxWidthPx) and v89 + 1 or math.max(1, v89 - 1)
						end

						if v89 < 1 then
							v89 = 1
						end

						v91 = math.floor(v89 * (v86.heightRatio or 0.4) + 0.5)

						if v86.minHeightPx then
							v91 = math.max(v91, v86.minHeightPx)
						end

						if v86.maxHeightPx and v86.maxHeightPx > 0 then
							v91 = math.min(v91, v86.maxHeightPx)
						end

						if v91 % 2 == 0 then
							v91 = (not v86.maxHeightPx or v91 + 1 <= v86.maxHeightPx or math.max(1, v91 - 1)) and v91 + 1
						end

						if v91 < 1 then
							v91 = 1
						end

						if unit2.shadow then
							v89 = unit2.shadow.w or v89
							v91 = unit2.shadow.h or v91
						end

						v94 = v86.yOffsetPx or 0

						shadow.draw(v84 + unit3.frameW * v73 / 2 + v83, v85 + unit3.frameH * v74 + v94, v89, v91, v73, v67 * (v86.strength or 0.9), nil, unit3.shadowPower)
						love.graphics.setColor(1, 1, 1, v67)
						drawLanceExtension(p1, unit2, unit3.image, v76, v84, v85, v73, v74)
						drawCustomImage(p1, unit2, unit3.image, v76, v84, v85, v73, v74, 0, nil, ui)
						drawTimelessEffect(p1, unit2, unit3.image, v76, v84, v85, v73, v74)
						drawLegendarySpriteEffects(p1, unit2, unit3.image, v76, v84, v85, v73, v74)

						p1._gameOverBestUnitRect = {
							x = v84,
							y = v85,
							w = unit3.frameW * v73,
							h = unit3.frameH * v74,
							unit = unit2,
							imageData = unit3.imageData,
							quad = v76,
							sx = v73,
							sy = v74
						}

						v54(v63, v52, v48 + v94, v64, v67, v69, unit2 and ((unit2.jackpot5th or unit2.grade == "prism") and "prism" or unit2.grade))

						if unit2 and (unit2.jackpot5th == true or unit2.grade == "prism") and getPrismFoilShader() then
							v97 = p1 and p1.battle and (p1.battle.jackpotFoil or p1.battle.jackpotRainbow) or {}

							love.graphics.setShader(v96)

							v99 = (v97.angleDeg or 20) * math.pi / 180
							v102 = v97.cycleSec or 4

							v96:send("u_time", getPhasedSweepTime(love.timer.getTime(), unit2, v102))
							v96:send("u_alpha", (v97.alpha ~= nil and v97.alpha or 0.32) * v67)
							v96:send("u_dir", {
								math.cos(v99),
								math.sin(v99)
							})
							v96:send("u_cycle", v102)
							v96:send("u_scale", v97.scale or 2.5)

							v103 = v97.grain or {}
							v104 = v97.film or {}

							v96:send("u_grainScale", v103.scale or 3)
							v96:send("u_grainAmp", v103.amp or 0.2)
							v96:send("u_filmFreq", v104.freq or 2)
							v96:send("u_filmAmp", v104.amp or 0.25)
							v96:send("u_specular", v97.specular or 0.35)
							v96:send("u_fresnelPow", v97.fresnelPow or 2.5)
							v96:send("u_colorGain", v97.colorGain or 1)
							v96:send("u_saturation", v97.saturation or 1)
							v96:send("u_mixBP", v97.mixBP or 0.55)

							v105, v106, v107, v108 = v76:getViewport()
							v110 = unit3.image:getHeight()

							v96:send("u_frameUV", {
								unit3.image:getWidth() > 0 and v105 / v109 or 0,
								v110 > 0 and v106 / v110 or 0,
								v109 > 0 and v107 / v109 or 0,
								v110 > 0 and v108 / v110 or 0
							})
							love.graphics.setColor(1, 1, 1, v67)
							love.graphics.setBlendMode("add", "alphamultiply")
							require("src.ui.effects").grade_filter.draw(unit2, unit3.image, v76, v84, v85, v73, v74, drawAwakeningBasicVisual)
							love.graphics.setBlendMode(love.graphics.getBlendMode())
							love.graphics.setShader()
						end
					end
				end

				if not v71 then
					v54(v63, v52, v48 + v70, v64, v67, v69, unit2 and ((unit2.jackpot5th or unit2.grade == "prism") and "prism" or unit2.grade))
				end
			end

			v69, v70 = v36(v32)

			if v69 > 0 then
				v78 = v47
				v79 = v27 * v70
				v88 = math.floor(v51 - ((v5.originiteIcon and v80:getWidth() * 1.5 * v70 or 0) + 5 + p1.fontGameOver:getWidth("+") * v79 + 1 * v70 + p1.fontGameOver:getWidth(tostring(math.floor(math.max(0, math.floor(tonumber(ui.originiteEarnedThisRun) or 0)) * (1 - math.pow(1 - math.min(1, math.max(0, v8 - v32) / 0.5), 4))))) * v79) / 2 + (p1.gameOver and p1.gameOver.rewardBlockOffsetX or 0))

				if v80 then
					love.graphics.setColor(1, 1, 1, v69)
					love.graphics.draw(v80, math.floor(v88 + (p1.gameOver and p1.gameOver.rewardIconOffsetX or 0)), math.floor(v78 - 4 + (p1.gameOver and p1.gameOver.rewardIconOffsetY or 0)), 0, v81, v81)
				end

				love.graphics.setColor(1, 1, 1, v69)
				love.graphics.print(v76, math.floor(v88 + v82 + 5), math.floor(v78), 0, v79, v79)
				love.graphics.print(v77, math.floor(v88 + v82 + 5 + v83 + v85), math.floor(v78), 0, v79, v79)
			end

			v71 = v22 + v15 + (p1.gameOver and p1.gameOver.buttonYOffset or -70)
			v72 = 96
			v73 = 28

			if v5.gameOverAgainButton then
				v72 = v5.gameOverAgainButton:getWidth()
				v73 = v5.gameOverAgainButton:getHeight()
			elseif v5.replayButton then
				v72 = v5.replayButton:getWidth()
				v73 = v5.replayButton:getHeight()
			end

			v74 = p1.gameOver and p1.gameOver.buttonGap or 20
			v75 = v24 - v72 * 1.5 - v74
			v76 = v24 - v72 / 2
			v77 = v24 + v72 / 2 + v74

			if v4 then
				v78 = p1.gameOver and p1.gameOver.clearButtonShiftX or 0
				v76 = v24 - v72 - v74 / 2 + v78
				v77 = v24 + v74 / 2 + v78
			end

			v79 = nil

			if ((lastResult and not v4 or v41) and require("src.ui.ranking").available() and require("src.ui.ranking").crownImage() or nil) and v41 then
				v80 = v24 - (3 * v72 + 16) / 2
				v79 = v80 + 2 * (v72 + 8)
				v77 = v80 + v72 + 8
				v76 = v80
			elseif v78 then
				v80 = v24 - (4 * v72 + 24) / 2
				v79 = v80 + 3 * (v72 + 8)
				v77 = v80 + 2 * (v72 + 8)
				v76 = v80 + v72 + 8
				v75 = v80
			end

			if v33 >= v8 then
				p1.gameOverButtons = nil
			else
				p1.gameOverButtons = {
					replay = not v4 and {
						x = v75,
						y = v71,
						w = v72,
						h = v73
					} or nil,
					upgrade = {
						x = v76,
						y = v71,
						w = v72,
						h = v73
					},
					main = {
						x = v77,
						y = v71,
						w = v72,
						h = v73
					},
					rank = v79 and {
						x = v79,
						y = v71,
						w = v72,
						h = v73
					} or nil,
					rankLine = p1._gameOverRankLineRect
				}
			end

			v80, v81 = love.mouse.getPosition()

			v82 = function(p1)
				return p1 and p1.x <= v80 and v80 < p1.x + p1.w and p1.y <= v81 and v81 < p1.y + p1.h
			end

			v83 = p1.gameOverButtons and p1.gameOverButtons.replay
			v84 = p1.gameOverButtons and p1.gameOverButtons.upgrade
			v85 = p1.gameOverButtons and p1.gameOverButtons.main

			v86 = function(p1, p2, p3, p4, p5)
				local v5, v6, v7, v8, v9, v10
				v5 = v72 * p4
				v6 = v73 * p4
				v7 = p2 - v5 / 2
				v8 = p3 - v6 / 2

				love.graphics.setColor(0.13333333333333333, 0.1450980392156863, 0.18823529411764706, 0.98 * p5)
				love.graphics.rectangle("fill", v7, v8, v5, v6, 4, 4)
				love.graphics.setColor(0.6274509803921569, 0.592156862745098, 0.6588235294117647, p5)
				love.graphics.setLineWidth(1)
				love.graphics.rectangle("line", v7, v8, v5, v6, 4, 4)

				v9 = p1.fontGameOver or love.graphics.getFont()

				love.graphics.setFont(v9)

				v10 = math.min(1, math.max(0.5, (v5 - 8) / math.max(1, v9:getWidth(p1))))

				love.graphics.setColor(1, 1, 1, p5)
				love.graphics.print(p1, math.floor(p2 - v9:getWidth(p1) * v10 / 2 + 0.5), math.floor(p3 - v9:getHeight() * v10 / 2 + 0.5), 0, v10, v10)
			end

			v87 = v37(v33)

			if not v4 and v87 > 0 then
				love.graphics.setColor(1, 1, 1, v87)

				v88 = v16

				if p1.gameOverButtonState and p1.gameOverButtonState.replay then
					v88 = v16 * (p1.gameOverButtonState.replay.scale or 1)
				end

				v89 = v75 + v72 / 2
				v90 = v71 + v73 / 2

				if v5.gameOverAgainButton then
					love.graphics.draw(v5.gameOverAgainButton, v89, v90, 0, v88, v88, v72 / 2, v73 / 2)
				elseif v82(v83) and v5.replayButtonDark then
					love.graphics.draw(v5.replayButtonDark, v89, v90, 0, v88, v88, v72 / 2, v73 / 2)
				elseif v5.replayButton then
					love.graphics.draw(v5.replayButton, v89, v90, 0, v88, v88, v72 / 2, v73 / 2)
				else
					v86(M.localizedText("gameover_retry"), v89, v90, v88, v87)
				end
			end

			if v37(v34) > 0 then
				love.graphics.setColor(1, 1, 1, v88)

				v89 = v16

				if p1.gameOverButtonState and p1.gameOverButtonState.upgrade then
					v89 = v16 * (p1.gameOverButtonState.upgrade.scale or 1)
				end

				v90 = v76 + v72 / 2
				v91 = v71 + v73 / 2

				if not v5.gameOverUpgradeButton then
					v86(M.localizedText("upgrade_title"), v90, v91, v89, v88)
				else
					love.graphics.draw(v5.gameOverUpgradeButton, v90, v91, 0, v89, v89, v72 / 2, v73 / 2)
				end
			end

			if v37(v35) > 0 then
				love.graphics.setColor(1, 1, 1, v89)

				v90 = v16

				if p1.gameOverButtonState and p1.gameOverButtonState.main then
					v90 = v16 * (p1.gameOverButtonState.main.scale or 1)
				end

				v91 = v77 + v72 / 2
				v92 = v71 + v73 / 2

				if v5.gameOverNextButton then
					love.graphics.draw(v5.gameOverNextButton, v91, v92, 0, v90, v90, v72 / 2, v73 / 2)
				elseif v82(v85) and v5.toMainMenuButtonDark then
					love.graphics.draw(v5.toMainMenuButtonDark, v91, v92, 0, v90, v90, v72 / 2, v73 / 2)
				elseif v5.toMainMenuButton then
					love.graphics.draw(v5.toMainMenuButton, v91, v92, 0, v90, v90, v72 / 2, v73 / 2)
				else
					v86(M.localizedText("gameover_menu"), v91, v92, v90, v89)
				end
			end

			if v79 and v37(v35 + 0.1) > 0 then
				v91 = p1.gameOverButtonState and p1.gameOverButtonState.rank
				v92 = v16 * (v91 and v91.scale or 1)

				love.graphics.setColor(1, 1, 1, v90)
				love.graphics.draw(v78, v79 + v72 / 2, v71 + v73 / 2, 0, v92, v92, v72 / 2, v73 / 2)

				ranking = require("src.ui.ranking")

				ranking.drawCrownGlyph(v78, v79 + v72 / 2, v71 + v73 / 2, v92, v72 / 2, v73 / 2, v41 and ranking.myPlace(v40.stage, v40.difficulty) or not v41 and ranking.myPlace(ui.stage or ui.currentStage) or nil, v90)
			end
		end

		love.graphics.setColor(1, 1, 1, 1)
	end
M.drawSandboxControls = function (p1, p2, p3)
		local v3, v4, v6, v7, v8, v9, v10, v11
		local v13, v14, v15, v16, v17, v18, v19, v20
		local v21, v22, v23, v24, v25, v26, v27, v28
		local v29, v31, v32, v33, v34, v35, v36, v37
		local v38, v39, v40, v42, v43, v44, v45, v46
		local v47, v48
		v3 = math.floor(10 * p1.scale)
		v4 = math.floor(6 * p1.scale)
		v6 = p3 and p3.mode == "battle"

		if not (p3 and p3.sandboxMode == true) then
			return
		end

		love.graphics.setFont(require("src.data.font_resolver").developerFont(p1.font or love.graphics.getFont()))

		v9 = math.floor(70 * p1.scale)
		v10 = math.floor(22 * p1.scale)
		v14 = p2.y - v10 - v4 - v10 - math.floor(6 * p1.scale)
		v15 = p2.x + v3

		v16 = function(p1, p2, p3, p4)
			local v4, v5
			love.graphics.setColor(p4[1], p4[2], p4[3], 0.9)
			love.graphics.rectangle("fill", p1, p2, v9, v10, 4, 4)
			love.graphics.setColor(1, 1, 1, 0.9)
			love.graphics.setLineWidth(1)
			love.graphics.rectangle("line", p1, p2, v9, v10, 4, 4)
			love.graphics.setColor(1, 1, 1, 1)

			v4 = v8:getWidth(p3)
			v5 = math.min(1, (v9 - 6) / math.max(1, v4))

			love.graphics.print(p3, math.floor(p1 + (v9 - v4 * v5) / 2 + 0.5), math.floor(p2 + (v10 - v8:getHeight() * v5) / 2 + 0.5), 0, v5, v5)
		end

		if not v6 then
			v16(v15, v14, "W +1", {
				0.85,
				0.45,
				0.45
			})
			v16(v15 + v9 + v11, v14, "A +1", {
				0.45,
				0.75,
				0.45
			})
			v16(v15 + (v9 + v11) * 2, v14, "S +1", {
				0.45,
				0.55,
				0.85
			})
			v16(v15 + (v9 + v11) * 3, v14, "M +1", {
				0.75,
				0.55,
				0.95
			})
			v16(v15, v13, "H +1", {
				0.85,
				0.65,
				0.45
			})
			v16(v15 + v9 + v11, v13, "J +1", {
				0.94,
				0.31,
				0.85
			})
			v16(v15 + (v9 + v11) * 2, v13, "D +1", {
				0.65,
				0.45,
				0.85
			})
			v16(v15 + (v9 + v11) * 3, v13, M.sandboxText("sandbox_reset_units"), {
				0.55,
				0.55,
				0.6
			})
		end

		v17 = v15 + (v9 + v11) * 4 + v11
		v19 = p2.y + v4
		v20 = v9
		v21 = v10
		v22 = v11
		v25 = p2.x + p2.w - v3 - v20 - (v20 + v22) - (v20 + v22)
		v26 = p3 and p3.sandboxCoreMsgToggle == true
		v27 = M.sandboxText(v26 and "sandbox_message_on" or "sandbox_message_off")

		love.graphics.setColor(v26 and 0.3 or 0.35, v26 and 0.7 or 0.35, v26 and 0.35 or 0.4, 0.9)
		love.graphics.rectangle("fill", v23, v19, v20, v21, 4, 4)
		love.graphics.setColor(1, 1, 1, 0.9)
		love.graphics.setLineWidth(1)
		love.graphics.rectangle("line", v23, v19, v20, v21, 4, 4)
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.print(v27, math.floor(v23 + (v20 - v8:getWidth(v27)) / 2 + 0.5), math.floor(v19 + (v21 - v8:getHeight()) / 2 + 0.5))

		v31 = p3 and p3.sandboxBattleSpeedMultiplier or 1
		v32 = M.sandboxText("sandbox_speed_fmt", v31)

		love.graphics.setColor(0.45, 0.45, 0.5, 0.9)
		love.graphics.rectangle("fill", v24, v19, v20, v21, 4, 4)
		love.graphics.setColor(1, 1, 1, 0.9)
		love.graphics.setLineWidth(1)
		love.graphics.rectangle("line", v24, v19, v20, v21, 4, 4)
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.print(v32, math.floor(v24 + (v20 - v8:getWidth(v32)) / 2 + 0.5), math.floor(v19 + (v21 - v8:getHeight()) / 2 + 0.5))

		v36 = p3 and p3.sandboxPermanentDeathEnabled == true
		v37 = M.sandboxText(v36 and "sandbox_death_on" or "sandbox_death_off")

		love.graphics.setColor(v36 and 0.78 or 0.35, v36 and 0.25 or 0.35, v36 and 0.25 or 0.4, 0.9)
		love.graphics.rectangle("fill", v25, v19, v20, v21, 4, 4)
		love.graphics.setColor(1, 1, 1, 0.9)
		love.graphics.setLineWidth(1)
		love.graphics.rectangle("line", v25, v19, v20, v21, 4, 4)
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.print(v37, math.floor(v25 + (v20 - v8:getWidth(v37)) / 2 + 0.5), math.floor(v19 + (v21 - v8:getHeight()) / 2 + 0.5))

		v44 = string.format("%d%%", math.floor((95 + ((upgrade and upgrade.getBattleSpeedMultiplier and upgrade.getBattleSpeedMultiplier() or 1) - 1) * 100) * v31 + 0.5))

		love.graphics.setColor(1, 1, 1, 0.95)
		love.graphics.print(v44, math.floor(v24 + (v20 - v8:getWidth(v44)) / 2 + 0.5), v19 + v21 + math.floor(4 * p1.scale))
		love.graphics.setColor(1, 1, 1, 1)

		p3._sandboxQuickRects = {
			msg = {
				x = v23,
				y = v19,
				w = v20,
				h = v21
			},
			spd = {
				x = v24,
				y = v19,
				w = v20,
				h = v21
			},
			death = {
				x = v25,
				y = v19,
				w = v20,
				h = v21
			}
		}

		__slotDrawSandboxStatusForceControls(p1, p2, p3)

		if not v6 then
			v18 = p3 and p3.sandboxFoilToggle == true

			v16(v17, v14, M.sandboxText(v18 and "sandbox_foil_on" or "sandbox_foil_off"), v18 and {
				0.3,
				0.7,
				0.35
			} or {
				0.35,
				0.35,
				0.4
			})
			v16(v17 + v9 + v11, v14, M.sandboxText("sandbox_rank_fmt", p3 and p3.sandboxSpawnRank or 1), {
				0.4,
				0.45,
				0.6
			})

			v21 = M.sandboxText("sandbox_imprint_fmt", M.sandboxText("sandbox_random"))

			if (p3 and p3.sandboxSpawnRandomOptionIndex or 0) > 0 and randomoption and randomoption.catalog and randomoption.catalog[v20] then
				v21 = M.sandboxText("sandbox_imprint_fmt", language.getImprintName(v22.id, v22.name, "ko"))
			end

			v16(v17 + v9 + v11, v13, v21, {
				0.4,
				0.45,
				0.6
			})

			v20 = p3 and p3.sandboxSpawnGrade or "auto"

			v16(v17, v13, M.sandboxText("sandbox_grade_fmt", v20 == "auto" and M.sandboxText("sandbox_auto") or language.getGradeLabel(v20, v20, "ko")), {
				0.4,
				0.45,
				0.6
			})
		end

		if not v6 and p3 and p3.getSandboxClassOptions then
			v18 = p3 and p3.sandboxSpawnRank or 1
			v19 = {
				{
					sym = "W",
					label = "전사"
				},
				{
					sym = "S",
					label = "창병"
				},
				{
					sym = "A",
					label = "궁수"
				},
				{
					sym = "H",
					label = "기병"
				},
				{
					sym = "M",
					label = "마법사"
				},
				{
					sym = "D",
					label = "결투사"
				},
				{
					sym = "Joker",
					label = "광대"
				}
			}
			v20 = p2.x + v3
			v21 = p2.y + v4 + v10 + v11
			v23 = math.floor(4 * p1.scale)
			v24 = math.floor(40 * p1.scale)
			v25 = math.floor(120 * p1.scale)
			v26 = math.floor(6 * p1.scale)
			v27 = math.floor(16 * p1.scale)
			v28 = math.floor((math.floor(20 * p1.scale) - 2) / 2)

			v29 = function(p1, p2, p3, p4, p5, p6)
				local v6
				v6 = p6 and {
					0.35,
					0.35,
					0.45
				} or {
					0.22,
					0.22,
					0.26
				}

				love.graphics.setColor(v6[1], v6[2], v6[3], 0.9)
				love.graphics.rectangle("fill", p1, p2, p3, p4, 3, 3)
				love.graphics.setColor(1, 1, 1, 0.9)
				love.graphics.rectangle("line", p1, p2, p3, p4, 3, 3)
				love.graphics.print(p5, math.floor(p1 + (p3 - v8:getWidth(p5)) / 2 + 0.5), math.floor(p2 + (p4 - v8:getHeight()) / 2 + 0.5))
			end

			p3._sandboxClassRects = p3._sandboxClassRects or {}

			for v33, v34 in ipairs(v19) do
				v35 = v21 + (v33 - 1) * (v22 + v23)
				v36 = p3:getSandboxClassOptions(v34.sym, v18) or {}
				v37, v38 = nil

				if p3.getSandboxClassSelection then
					v37, v38 = p3:getSandboxClassSelection(v34.sym, v18)
				end

				v39 = v37 and language.translateUnitName(v37.name, "ko") or "-"

				if #v36 > 1 then
					v39 = v39 .. " (" .. tostring(v38 or 1) .. "/" .. tostring(#v36) .. ")"
				end

				v40 = v20 + v24

				love.graphics.setColor(0.25, 0.25, 0.3, 0.85)
				love.graphics.rectangle("fill", v40, v35, v25, v22, 4, 4)
				love.graphics.setColor(1, 1, 1, 1)

				v42 = language.translateUnitName(v34.label, "ko")
				v43 = math.min(1, (v24 - 4) / math.max(1, v8:getWidth(v42)))
				v44 = math.min(1, (v25 - 12) / math.max(1, v8:getWidth(v39)))

				love.graphics.print(v42, v20, math.floor(v35 + (v22 - v8:getHeight() * v43) / 2 + 0.5), 0, v43, v43)
				love.graphics.print(v39, v40 + 6, math.floor(v35 + (v22 - v8:getHeight() * v44) / 2 + 0.5), 0, v44, v44)

				v45 = v40 + v25 + v26
				v46 = v35
				v47 = v35 + v28 + 2
				v48 = #v36 > 1

				v29(v45, v46, v27, v28, "^", v48)
				v29(v45, v47, v27, v28, "v", v48)

				p3._sandboxClassRects[v34.sym] = {
					up = {
						x = v45,
						y = v46,
						w = v27,
						h = v28
					},
					down = {
						x = v45,
						y = v47,
						w = v27,
						h = v28
					},
					rank = v18
				}
			end
		end

		v18 = p3 and p3.sandboxCoreMsgToggle == true

		v16(v17 + (v9 + v11) * 2, v14, M.sandboxText(v18 and "sandbox_message_on" or "sandbox_message_off"), v18 and {
			0.3,
			0.7,
			0.35
		} or {
			0.35,
			0.35,
			0.4
		})

		v21 = p3 and p3._sandboxSkillFireCooldown or 0

		v16(v20, v13, v21 > 0 and M.sandboxText("sandbox_skill_cooldown_fmt", v21) or M.sandboxText("sandbox_skill_ready"), v21 > 0 and {
			0.3,
			0.22,
			0.38
		} or {
			0.45,
			0.28,
			0.65
		})
		v16(v17 + (v9 + v11) * 3, v14, M.sandboxText("sandbox_speed_fmt", p3 and p3.sandboxBattleSpeedMultiplier or 1), {
			0.45,
			0.45,
			0.5
		})

		if not v6 then
			v20 = p2.y + p2.h - v10 - v4
			v21 = p2.x + p2.w - v3 - v9
			v22 = v21 - (v9 + v11)
			v23 = v22 - (v9 + v11)
			v24 = v23 - (v9 + v11)

			v25 = function(p1, p2, p3)
				love.graphics.setColor(p3[1], p3[2], p3[3], 0.9)
				love.graphics.rectangle("fill", p1, v20, v9, v10, 4, 4)
				love.graphics.setColor(1, 1, 1, 0.9)
				love.graphics.setLineWidth(1)
				love.graphics.rectangle("line", p1, v20, v9, v10, 4, 4)
				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.print(p2, math.floor(p1 + (v9 - v8:getWidth(p2)) / 2 + 0.5), math.floor(v20 + (v10 - v8:getHeight()) / 2 + 0.5))
			end

			v25(v24, M.sandboxText("sandbox_wave_decrease"), {
				0.4,
				0.4,
				0.45
			})
			v25(v23, M.sandboxText("sandbox_wave_fmt", p3 and p3.sandboxWaveTarget or 1), {
				0.28,
				0.3,
				0.34
			})
			v25(v22, M.sandboxText("sandbox_wave_increase"), {
				0.4,
				0.4,
				0.45
			})
			v25(v21, M.sandboxText("sandbox_start"), {
				0.3,
				0.55,
				0.3
			})

			p3._waveBtnRects = {
				minus = {
					x = v24,
					y = v20,
					w = v9,
					h = v10
				},
				label = {
					x = v23,
					y = v20,
					w = v9,
					h = v10
				},
				plus = {
					x = v22,
					y = v20,
					w = v9,
					h = v10
				},
				start = {
					x = v21,
					y = v20,
					w = v9,
					h = v10
				}
			}
		end

		love.graphics.setFont(v7)
	end
M.drawShopKeeper = function (p1)
		local unit, unit2, v3, v4, v5, v6, v7, v8
		unit = _G.shopkeeper

		if not p1 or not p1._shopMode or not unit or not unit.image or not unit.quads then
			return
		end

		unit2 = p1.shopKeeper or {}
		v3 = tonumber(unit2.frameW) or unit.frameW or 63
		v4 = tonumber(unit2.frameH) or unit.frameH or 68
		v5 = math.max(1, math.floor((tonumber(unit2.drawScale) or 2) + 0.5))
		v6 = math.max(1, tonumber(unit2.frameCount) or unit.frameCount or 4)

		if (unit.anim and unit.anim.frame or 1) < 1 then
			v7 = 1
		end

		if v6 < v7 then
			v7 = (v7 - 1) % v6 + 1
		end

		if not unit.quads[v7] then
			return
		end

		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(unit.image, v8, math.floor((tonumber(unit2.x) or 28) + (tonumber(unit2.offsetX) or 0) + 0.5), math.floor((tonumber(unit2.y) or 132) + (tonumber(unit2.offsetY) or 0) + 0.5), 0, v5, v5)
	end
M.drawSandboxAttackRange = function (ui, p2, p3)
		local v3, v4, v5, v6, v7, v8, v9, v10
		local v11, v12, v13, v14, v15, v16, v17, v18
		local v19, v20, v21, v22
		if not ui or not p2 or not p3 or p3.sandboxMode ~= true then
			return
		end

		if ui._shopMode or ui._stoneMode then
			return
		end

		v4 = ui.tooltip and (v3.candidate or v3.locked == true and v3.target) or nil

		if (not v4 or not v4.ref) and not nil or not v5.x or not v5.y then
			return
		end

		if p3.mode == "battle" and (v5.alive == false or v5.dying == true) then
			return
		end

		if require("src.game.unit_abilities").lance_extension.guideRange(v5, (tonumber(v5.distance or v5.stats and v5.stats.distance) or 0) + require("src.game.combat").anchored_stance.bonus(v5)) <= 0 then
			return
		end

		v7 = math.max(0.1, math.min(1, tonumber(ui.battle and ui.battle.rangeEllipseYScale) or 0.5))
		v8 = v5.x
		v9 = v5.y

		if p3.entityGroundPoint then
			v11, v12 = p3:entityGroundPoint(v5, tonumber(ui.battle and ui.battle.allySize32) or 64)
			v9 = v12 or v9
		end

		v10, v11, v12, v13 = love.graphics.getColor()
		v14 = love.graphics.getLineWidth()
		v15, v16, v17, v18 = love.graphics.getScissor()

		love.graphics.setScissor(math.floor(p2.x + 0.5), math.floor(p2.y + 0.5), math.floor(p2.w + 0.5), math.floor(p2.h + 0.5))

		v19 = v4.kind == "enemy" or v5.side == "enemy"
		v20 = v19 and 1 or 0.3
		v21 = v19 and 0.35 or 0.75
		v22 = v19 and 0.25 or 1

		love.graphics.setColor(v20, v21, v22, 0.08)
		love.graphics.ellipse("fill", v8, v9, v6, v6 * v7)
		love.graphics.setColor(v20, v21, v22, 0.8)
		love.graphics.setLineWidth(1)
		love.graphics.ellipse("line", v8, v9, v6, v6 * v7)

		if v15 then
			love.graphics.setScissor(v15, v16, v17, v18)
		else
			love.graphics.setScissor()
		end

		love.graphics.setLineWidth(v14)
		love.graphics.setColor(v10, v11, v12, v13)
	end
M.drawSandboxStage6BlockedRect = function (ui, p2, p3)
		local v3, v4, v5, v6, v7, v8, v9, v10
		local v11, v12, v13
		if not ui or not p2 or not p3 or p3.sandboxMode ~= true or ui._shopMode or ui._stoneMode then
			return
		end

		if not (require("src.game.combat").stage6_rift and v3.blockedRect(p3, p2)) then
			return
		end

		v5, v6, v7, v8 = love.graphics.getColor()
		v9 = love.graphics.getLineWidth()
		v10, v11, v12, v13 = love.graphics.getScissor()

		love.graphics.setScissor(math.floor(p2.x + 0.5), math.floor(p2.y + 0.5), math.floor(p2.w + 0.5), math.floor(p2.h + 0.5))
		love.graphics.setColor(1, 0.05, 0.05, 0.18)
		love.graphics.rectangle("fill", v4.x, v4.y, v4.w, v4.h)
		love.graphics.setColor(1, 0.08, 0.08, 0.95)
		love.graphics.setLineWidth(math.max(1, math.floor((ui.scale or 1) * 2 + 0.5)))
		love.graphics.rectangle("line", v4.x, v4.y, v4.w, v4.h)

		if not v10 then
			love.graphics.setScissor()
		else
			love.graphics.setScissor(v10, v11, v12, v13)
		end

		love.graphics.setLineWidth(v9)
		love.graphics.setColor(v5, v6, v7, v8)
	end
M.drawSandboxHammerRainRegions = function (ui, p2, p3)
		local v3, v4, v5, v6, v7, unit, v9, v10
		local v11, v12, v13, v14, v15, v16, v17, v18
		local v21, v22, v23, v24, v25, v26, v27, v28
		local v29, v30, v31
		if not ui or not p2 or not p3 or p3.sandboxMode ~= true or ui._shopMode or ui._stoneMode then
			return
		end

		v3 = false
		v4 = ipairs
		v6 = p3.enemies or {}

		for v7, unit in v4(v6) do
			v9 = tostring(unit and unit.kind or "")
			v10 = tostring(unit and unit.skin or "")

			if unit and unit.alive ~= false and not unit.dying and (v9 == "Star Priestess" or v9 == "별의 여사제" or v9 == "별의 여사제 (Star Priestess)" or v10 == "Star Priestess" or v10 == "별의 여사제" or v10 == "별의 여사제 (Star Priestess)") then
				v3 = true

				break
			end
		end

		if not v3 then
			return
		end

		v5, v6, v7 = require("src.game.projectiles").star_priestess_hammer.getLandingRegions(p3)
		unit, v9, v10, v11 = love.graphics.getColor()
		v12 = love.graphics.getLineWidth()
		v14, v15, v16, v17 = love.graphics.getScissor()

		love.graphics.setScissor(math.floor(p2.x + 0.5), math.floor(p2.y + 0.5), math.floor(p2.w + 0.5), math.floor(p2.h + 0.5))
		love.graphics.setLineWidth(math.max(1, math.floor((tonumber(ui.scale) or 1) * 2 + 0.5)))
		love.graphics.setFont(require("src.data.font_resolver").developerFont(ui.font or love.graphics.getFont()))

		for v21, v22 in ipairs(v5) do
			v23 = v21 % 2 == 1
			v24 = v23 and 0.15 or 1
			v25 = v23 and 0.78 or 0.62
			v26 = v23 and 1 or 0.12
			v27 = v22.minX
			v28 = v22.minY
			v29 = math.max(0, v22.maxX - v22.minX)
			v30 = math.max(0, v22.maxY - v22.minY)

			love.graphics.setColor(v24, v25, v26, 0.18)
			love.graphics.rectangle("fill", v27, v28, v29, v30)
			love.graphics.setColor(v24, v25, v26, 0.95)
			love.graphics.rectangle("line", v27, v28, v29, v30)

			v31 = string.format("망치비 영역 %d  X %.0f..%.0f  Y %.0f..%.0f", v21, v22.minX, v22.maxX, v22.minY, v22.maxY)

			love.graphics.setColor(0, 0, 0, 0.85)
			love.graphics.print(v31, v27 + 5, v28 + 5 + 1)
			love.graphics.setColor(v24, v25, v26, 1)
			love.graphics.print(v31, v27 + 5, v28 + 5)
		end

		love.graphics.setColor(0, 0, 0, 0.88)
		love.graphics.print(string.format("망치비: 영역 %d개  균열 여유 %.1f  상단 여백 %.1f", #v5, tonumber(v6) or 0, tonumber(v7) or 0), p2.x + 9, p2.y + 9)
		love.graphics.setColor(#v5 >= 2 and 0.3 or 1, #v5 >= 2 and 1 or 0.25, 0.3, 1)
		love.graphics.print(v18, p2.x + 8, p2.y + 8)

		if v14 then
			love.graphics.setScissor(v14, v15, v16, v17)
		else
			love.graphics.setScissor()
		end

		love.graphics.setFont(v13)
		love.graphics.setLineWidth(v12)
		love.graphics.setColor(unit, v9, v10, v11)
	end
M.drawSandboxDarkLordGroundRegions = function (ui, p2, p3)
		local darkLord, v4, v5, v7, v8, unit, v10, v11
		local v12, v13, v14, v15, v16, v17, v18, v19
		local v20, v23, v24
		if not ui or not p2 or not p3 or p3.sandboxMode ~= true or ui._shopMode or ui._stoneMode then
			return
		end

		darkLord = require("src.game.enemy_skills").dark_lord
		v4 = false
		v5 = ipairs
		v7 = p3.enemies or {}

		for v8, unit in v5(v7) do
			if darkLord.matches(unit) and unit.alive ~= false and not unit.dying and (tonumber(unit.hp) or 0) > 0 then
				v4 = true

				break
			end
		end

		if not v4 then
			return
		end

		v5 = love.graphics

		v5.push("all")
		v5.setShader()
		v5.setBlendMode("alpha", "alphamultiply")
		v5.setLineWidth(1)
		v5.setFont(require("src.data.font_resolver").developerFont(ui.font or v5.getFont()))

		v10 = p3

		for unit, v10 in ipairs(darkLord.getGroundRegions(v10)) do
			v11 = p2.x
			v14 = v10.maxY - v10.minY

			if p2.w > 0 and v14 > 0 then
				v15 = darkLord.getGroundFadeInset(p3, v10)

				v5.setColor(0.72, 0.36, 1, 0.06)
				v5.rectangle("fill", v11, v12, v13, v14)
				v5.setColor(0.8, 0.48, 1, 0.9)
				v5.line(v11, v12, v11 + v13, v12)
				v5.line(v11, v12 + v14, v11 + v13, v12 + v14)

				v16 = v11
				v17 = v12 + v15
				v19 = v14 - v15 * 2

				if v13 > 0 and v19 > 0 then
					v23 = 0.76

					v5.setColor(0.94, v23, 1, 0.7)

					for v23 = 0, v18, 8 do
						v24 = math.min(4, v18 - v23)

						v5.line(v16 + v23, v17, v16 + v23 + v24, v17)
						v5.line(v16 + v23, v17 + v19, v16 + v23 + v24, v17 + v19)
					end
				end

				v20 = "암흑 군주 효과 | 양옆 개방 | 점선: 페이드"

				v5.setColor(0, 0, 0, 0.85)
				v5.print(v20, v11 + 5, v12 + 6)
				v5.setColor(0.94, 0.76, 1, 1)
				v5.print(v20, v11 + 4, v12 + 5)
			end
		end

		v5.pop()
	end
M.drawHudWaveText = function (p1, p2, p3)
		local v3, v6, v7, v8, v9, v10, v11, v12
		local v13, v14, v15, v16, v17
		if not p3 or p3.enabled == false or not p2 then
			return
		end

		v3 = p2.wave and p2.wave.id or 0

		if p2.wave and not p2.wave.active and not p2.gameOver then
			v3 = v3 + 1
		end

		v6 = (p3.difficultyMaxWaves or {
			10,
			20,
			30
		})[p2.difficulty or 1] or 10

		if require("src.game.endless").isActive(p2) then
			v6 = math.huge
		end

		if v3 < 1 then
			v3 = 1
		end

		if v6 < v3 then
			v3 = v6
		end

		v8 = p3.font or p1 and p1.coreMessage and p1.coreMessage.font or p1 and p1.font or love.graphics.getFont()

		love.graphics.setFont(v8)

		v9, v10 = nil
		v11 = p3.x or 0
		v12 = p3.y or 0
		v13 = p3.scale or 1
		v14 = v13
		v15 = p3.align or "left"
		v16 = v8:getWidth((not v7 or v11.strengthText(v11.strengthAt(p2, v3), v8.hasGlyphs and v8:hasGlyphs("×") and "×" or "x")) and string.format("%d/%d", v3, v6))
		v17 = nil
		v17 = v15 == "left" and v11 or v15 == "center" and v11 - math.floor(v16 * v13 / 2 + 0.5) or v11 - math.floor(v16 * v13 + 0.5)

		if v7 then
			require("src.ui.effects").endless_heat.draw(v9, math.floor(v17 + 0.5), math.floor(v12 + 0.5), v13, v10, love.timer and love.timer.getTime and love.timer.getTime() or 0)
		else
			love.graphics.setColor(p3.color or {
				1,
				1,
				1,
				1
			})
			love.graphics.print(v9, math.floor(v17 + 0.5), math.floor(v12 + 0.5), 0, v13, v14)
		end

		love.graphics.setColor(1, 1, 1, 1)
	end
M.drawBattlefield = function (ui, p2, p3, p4, p5)
		local v5, v6, v7, v8, v9, ui2, v11, v12
		local v13, v14, v15, v16, unit2, unit3, v19, v20
		local fn362, fn363, fn364, v24, v25, fn344, v27, v28
		local v29, fn347, v31, v32, v33, v34, fn369, fn370
		local fn375, v38, v39, v40, v41, unit4, v43, v44
		local unit5, unit6, unit7, v48, unit8, unit9, unit10, unit11
		local v53, v54, v55, v56, unit, v58, v59, v60
		local unit12, unit13, v63, v64, v65, v66, v67, v68
		local v69, v70, v71, v72, v73, v74, v75, v76
		local v77, unit14, v79, v80, v81, v82, v83, v84
		local v85, v86, v87, v88, v89, v90, v91, v92
		local v93, v94, v95, v96, v97
		-- An empty closure is defined first on purpose: it keeps LuaJIT from
		-- needing a return fixup in this very large function (its jump
		-- offset would overflow; see lj_parse.c fs_fixup_ret).
		local _returnFixupGuard = function() end

		if p3 then
			p3._geoEpoch = (p3._geoEpoch or 0) + 1
		end

		v5 = ui and ui._shopMode or false
		v6 = ui and ui._stoneMode or false

		if not p3 then
			return
		end

		if p4 and not p3.assets then
			p3.assets = p4
		end

		if SlotPopupTextAtlas and SlotPopupTextAtlas.prepare then
			SlotPopupTextAtlas.prepare(ui, p3)
		end

		v7 = 0

		v8 = p3 and p3.cameraShake

		if p3.cameraShake and v8.t and v8.dur and v8.ampY and require("src.ui.screen").shake.enabled() and math.floor((v8.ampY or 2) * (1 - math.max(0, math.min(1, (v8.t or 0) / math.max(0.001, v8.dur or 0.12)))) + 0.5) > 0 then
			v7 = ui2 * (math.floor((v8.t or 0) * 60) % 2 == 0 and -1 or 1)
		end

		if v7 ~= 0 then
			love.graphics.push()
			love.graphics.translate(0, v7)
		end

		if not v5 and not v6 then
			drawStageBackdrop(ui, p2, p3, p4)
			require("src.ui.effects").item_ground.draw(p3, p2)
		end

		if p4 and p4.ui and p4.ui.battlefieldTitle then
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(v8, 0, 0)
		end

		if not v5 and not v6 and p4 and p4.ui and p4.ui.waveCounter then
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(v8, 0, 0)

			ui._waveCounterBounds = ui._waveCounterBounds or nil
			v9 = p4 and p4.ui and p4.ui.waveCounterData

			if not ui._waveCounterBounds then
				v12 = v8:getWidth()
				v13 = -1
				v14 = v8:getHeight()
				v15 = -1
				v16 = 0.05

				if v9 then
					for v20 = 0, v11 - 1 do
						for v24 = 0, ui2 - 1 do
							v25, fn344, v27, v28 = v9:getPixel(v24, v20)

							if v28 and v16 < v28 then
								if v24 < v12 then
									v12 = v24
								end

								if v13 < v24 then
									v13 = v24
								end

								if v20 < v14 then
									v14 = v20
								end

								if v15 < v20 then
									v15 = v20
								end
							end
						end
					end
				end

				if v13 < v12 or v15 < v14 then
					v15 = v11 - 1
					v13 = ui2 - 1
					v14 = 0
					v12 = 0
				end

				ui._waveCounterBounds = {
					minX = v12,
					maxX = v13,
					minY = v14,
					maxY = v15,
					iw = ui2,
					ih = v11
				}
			end

			if ui._waveCounterBounds then
				v12 = p3 and v11.wave and tonumber(v11.wave.id or 0) or 0
				v14 = v11 and v11.wave and v11.wave.active == true and v12 or v12 + 1

				if v11 and v11.gameOver then
					v14 = v12
				end

				if v14 < 1 then
					v14 = 1
				end

				unit2 = (ui and ui.waveCounter and ui.waveCounter.difficultyMaxWaves or {
					10,
					20,
					30
				})[v11 and tonumber(v11.difficulty or 1) or 1] or 10

				if require("src.game.endless").isActive(v11) then
					unit2 = math.huge
				end

				if unit2 < v14 then
					v14 = unit2
				end

				if ui and ui.fontTitle or ui and ui.font or love.graphics.getFont() then
					love.graphics.setFont(unit3)
				end

				v20 = ui2.maxY - ui2.minY + 1
				fn362 = math.floor((ui2.minX + ui2.maxX) / 2 + 0.5)
				fn363 = math.floor((ui2.minY + ui2.maxY) / 2 + 0.5)
				v24 = 10
				v25 = math.floor(v24 / 2) + 1
				fn344 = (ui2.maxX - ui2.minX + 1) / v24

				if math.max(1, (ui and ui.config and ui.config.waveCounter or ui and ui.waveCounter or {
					spacing = 0,
					offsetX = 0,
					offsetY = 0,
					scaleOther = 1,
					scaleCurrent = 2,
					slideDuration = 0.3
				}).visibleSlots or 5) % 2 == 0 then
					v27 = v27 + 1
				end

				v28 = math.floor(v27 / 2)
				v29 = math.floor(fn363 + v20 * 0.18 + 0.5) + (fn364.offsetY or 0)
				fn347 = fn364.colorCurrent or {
					0.9,
					0.92,
					0.95,
					1
				}
				v31 = fn364.colorOther or {
					0.65,
					0.67,
					0.7,
					0.85
				}
				ui._waveSlide = ui._waveSlide or {
					active = false,
					startT = 0,
					cur = v14,
					prev = v14,
					dur = fn364.slideDuration or 0.3
				}
				v32 = love.timer.getTime()

				if v14 ~= ui._waveSlide.cur then
					if v14 ~= ui._waveSlide.cur + 1 then
						ui._waveSlide.prev = v14
						ui._waveSlide.cur = v14
						ui._waveSlide.active = false
						ui._waveSlide.dir = "none"
					else
						ui._waveSlide.prev = ui._waveSlide.cur
						ui._waveSlide.cur = v14
						ui._waveSlide.startT = v32
						ui._waveSlide.active = true
						ui._waveSlide.dir = "left"
						ui._waveSlide.dur = fn364.slideDuration or ui._waveSlide.dur
					end
				end

				v33 = v14
				v34 = 0

				if ui._waveSlide.active then
					v34 = ui._waveSlide.dir ~= "left" and 0 or -fn344 * (1 - (1 - math.max(0, math.min(1, math.max(0, v32 - (ui._waveSlide.startT or v32)) / (ui._waveSlide.dur or 0.3))))^3)
					v33 = ui._waveSlide.prev

					if fn375 >= 1 then
						ui._waveSlide.active = false
						ui._waveSlide.prev = ui._waveSlide.cur
						v33 = ui._waveSlide.cur
						v34 = 0
					end
				end

				v34 = v34 + (fn364.offsetX or 0)
				fn369 = p4 and p4.ui and p4.ui.m6x11

				fn370 = function(p1, p2, p3)
					return p1 + (p2 - p1) * p3
				end

				fn375 = function(p1, p2, p3)
					return {
						fn370(p1[1] or 1, p2[1] or 1, p3),
						fn370(p1[2] or 1, p2[2] or 1, p3),
						fn370(p1[3] or 1, p2[3] or 1, p3),
						fn370(p1[4] or 1, p2[4] or 1, p3)
					}
				end

				v38 = function(p1, p2, p3, p4, p5, p6)
					local v6, v8, v9, v11
					if not p1 then
						return
					end

					v6 = fn364.outline or ui.waveCounter and ui.waveCounter.outline

					if (p5 and v6 or fn364.outlineOther or v6) and v8.enabled ~= false then
						v9 = v8.color or {
							0.227,
							0.161,
							0.223,
							1
						}
						v11 = (v8.basePx or 1) * (v8.scaleWith ~= false and p4 or 1)

						if not fn369 then
							love.graphics.setColor(v9)
							love.graphics.print(p1, p2 - v11, p3, 0, p4, p4)
							love.graphics.print(p1, p2 + v11, p3, 0, p4, p4)
							love.graphics.print(p1, p2, p3 - v11, 0, p4, p4)
							love.graphics.print(p1, p2, p3 + v11, 0, p4, p4)
						else
							love.graphics.setColor(v9)
							fn369:draw(p1, p2 - v11, p3, {
								scale = p4,
								spacing = fn364.spacing or 0
							})
							fn369:draw(p1, p2 + v11, p3, {
								scale = p4,
								spacing = fn364.spacing or 0
							})
							fn369:draw(p1, p2, p3 - v11, {
								scale = p4,
								spacing = fn364.spacing or 0
							})
							fn369:draw(p1, p2, p3 + v11, {
								scale = p4,
								spacing = fn364.spacing or 0
							})
						end
					end

					love.graphics.setColor(p6 or p5 and fn347 or v31)

					if not fn369 then
						love.graphics.print(p1, p2, p3, 0, p4, p4)
					else
						fn369:draw(p1, p2, p3, {
							scale = p4,
							spacing = fn364.spacing or 0
						})
					end
				end

				v39 = function(p1, p2, p3, p4, p5, p6)
					local v6, v8, v9, v10, v13
					if not p1 then
						return
					end

					v6 = fn364.outline or ui.waveCounter and ui.waveCounter.outline
					v9 = p1:getWidth()
					v10 = p1:getHeight()

					if (p5 and v6 or fn364.outlineOther or v6) and v8.enabled ~= false then
						v13 = (v8.basePx or 1) * (v8.scaleWith ~= false and p4 or 1)

						love.graphics.setColor(v8.color or {
							0.227,
							0.161,
							0.223,
							1
						})
						love.graphics.draw(p1, p2 - v13, p3 - 0, 0, p4, p4)
						love.graphics.draw(p1, p2 + v13, p3 - 0, 0, p4, p4)
						love.graphics.draw(p1, p2 - 0, p3 - v13, 0, p4, p4)
						love.graphics.draw(p1, p2 - 0, p3 + v13, 0, p4, p4)
					end

					love.graphics.setColor(p6 or p5 and fn347 or v31)
					love.graphics.draw(p1, p2, p3, 0, p4, p4)
				end

				v40, v41 = nil

				if ui._waveSlide and ui._waveSlide.active then
					v41 = 1 - (1 - math.max(0, math.min(1, math.max(0, v32 - (ui._waveSlide.startT or v32)) / (ui._waveSlide.dur or 0.3))))^3

					if ui._waveSlide.dir ~= "left" then
						v40 = v33
					elseif v41 < 0.5 then
						v40 = v33
					else
						v40 = ui._waveSlide.cur
					end
				else
					v40 = v14
				end

				for unit5 = v25 - v28, v25 + v28 do
					if (v33 + unit5 - v25 >= 1 and unit6 <= unit2 and tostring(unit6) or nil) and #unit7 >= 3 and math.abs(unit5 - v25) >= 2 then
						unit7 = nil
					end

					v48 = unit6 == (ui._waveSlide and ui._waveSlide.prev)
					unit8 = unit6 == (ui._waveSlide and ui._waveSlide.cur)
					unit9 = ui._waveSlide and ui._waveSlide.active and unit6 == v33 or unit6 == v14
					unit10, unit11 = nil

					if ui._waveSlide and ui._waveSlide.active then
						unit = 1 - (1 - math.max(0, math.min(1, math.max(0, v32 - (ui._waveSlide.startT or v32)) / (ui._waveSlide.dur or 0.3))))^3

						if v48 then
							unit10 = (fn364.scaleCurrent or 2) - unit * ((fn364.scaleCurrent or 2) - (fn364.scaleOther or 1))
							unit11 = fn375(fn347, v31, unit)
						elseif unit8 then
							unit10 = (fn364.scaleOther or 1) + unit * ((fn364.scaleCurrent or 2) - (fn364.scaleOther or 1))
							unit11 = fn375(v31, fn347, unit)
						else
							unit10 = fn364.scaleOther or 1
						end
					else
						unit10 = unit6 == v14 and (fn364.scaleCurrent or 2) or fn364.scaleOther or 1
					end

					v53 = p4 and p4.ui and p4.ui.waveBattleIcon
					v54 = p4 and p4.ui and p4.ui.waveBossIcon
					v55 = false
					v56 = false

					if unit6 and unit6 >= 1 and unit6 <= unit2 then
						if v53 and unit6 % 10 == 5 then
							v55 = true
						end

						if v54 and unit6 % 10 == 0 then
							v56 = true
						end
					end

					unit, v58 = nil

					if v56 and v54 then
						unit = v54:getWidth() * unit10
						v58 = v54:getHeight() * unit10
					elseif v55 and v53 then
						unit = v53:getWidth() * unit10
						v58 = v53:getHeight() * unit10
					elseif fn369 and unit7 then
						unit, v58 = fn369:measure(unit7, {
							scale = unit10,
							spacing = fn364.spacing or 0
						})
					else
						v59 = unit7 and unit3 and unit3:getWidth(unit7) or 0
						v58 = (unit3 and unit3:getHeight() or 0) * unit10
						unit = v59 * unit10
					end

					v59 = math.floor(ui2.minX + (unit5 - 0.5) * fn344 + 0.5)

					if (fn364.waveGapPx or 0) + (unit2 == math.huge and v33 >= 99 and 7 or 0) ~= 0 then
						v59 = v59 + (unit5 - v25) * v60
					end

					if (fn364.centerNeighborGapPx or 0) ~= 0 then
						unit12 = v25 - v28
						unit13 = v25 + v28

						if unit5 == v25 - 1 then
							v59 = v59 - v60 / 2
						elseif unit5 == v25 + 1 then
							v59 = v59 + v60 / 2
						elseif unit5 == v25 then
							-- Nothing
						end
					end

					unit12 = math.floor(v29 - v58 / 2 + 0.5)
					v60 = math.floor(v59 - unit / 2 + 0.5) + math.floor(v34 + 0.5)

					if v55 and v53 or v56 and v54 or unit7 then
						if not v40 or unit6 ~= v40 then
							if v56 and v54 then
								v39(v54, v60, unit12, unit10, unit9, unit11)
							elseif v55 and v53 then
								v39(v53, v60, unit12, unit10, unit9, unit11)
							else
								v38(unit7, v60, unit12, unit10, unit9, unit11)
							end
						else
							deferredCenter = deferredCenter or {}
							deferredCenter.useBattleIcon = v55 and v53 ~= nil
							deferredCenter.useBossIcon = v56 and v54 ~= nil
							deferredCenter.label = unit7
							deferredCenter.dx = v60
							deferredCenter.dy = unit12
							deferredCenter.scale = unit10
							deferredCenter.color = unit11
							deferredCenter.isCenterNow = unit9
						end
					end
				end

				if deferredCenter and (deferredCenter.useBattleIcon or deferredCenter.useBossIcon or deferredCenter.label) then
					unit4 = ui._waveCounterCenter or {}
					unit4.scale = deferredCenter.scale
					unit4.dy = deferredCenter.dy
					unit4.dx = deferredCenter.dx
					ui._waveCounterCenter = unit4

					if (deferredCenter.useBossIcon or deferredCenter.useBattleIcon) and require("src.ui.effects").wave_banner.holdsCounterIcon(ui) then
						-- Nothing
					elseif deferredCenter.useBossIcon and p4 and p4.ui and p4.ui.waveBossIcon then
						v39(p4.ui.waveBossIcon, deferredCenter.dx, deferredCenter.dy, deferredCenter.scale, deferredCenter.isCenterNow or true, deferredCenter.color)
					elseif deferredCenter.useBattleIcon and p4 and p4.ui and p4.ui.waveBattleIcon then
						v39(p4.ui.waveBattleIcon, deferredCenter.dx, deferredCenter.dy, deferredCenter.scale, deferredCenter.isCenterNow or true, deferredCenter.color)
					else
						v38(deferredCenter.label, deferredCenter.dx, deferredCenter.dy, deferredCenter.scale, deferredCenter.isCenterNow or true, deferredCenter.color)
					end
				end
			end
		end

		if p4 and p4.ui and p4.ui.maxUnit then
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(v8, 0, 0)

			if p4 and p4.ui and p4.ui.maxUnitIcon then
				ui2 = 0

				if p3 then
					ui2 = v11.getOwnedUnitCount and v11:getOwnedUnitCount() or 0
				end

				v11 = ui and ui.maxUnit or {
					max = 10,
					overColor = {
						1,
						0,
						0,
						1
					}
				}

				if 5 + (upgrade.getMaxUnitBonus and upgrade.getMaxUnitBonus() or 0) < 1 then
					v12 = 1
				end

				if ui2 < 0 then
					ui2 = 0
				end

				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.draw(v9, math.floor((v11.iconOffsetX or 0) + 0.5), math.floor((v11.iconOffsetY or 0) + 0.5))

				if v12 < ui2 then
					v16 = v11 and v11.iconFilter or {}
					unit2 = v16.color or v11.overColor or {
						1,
						0,
						0,
						1
					}
					unit3 = unit2[1] or 1
					v19 = unit2[2] or 0
					v20 = unit2[3] or 0
					fn362 = v16.alpha ~= nil and v16.alpha or 0.45
					fn364, v24 = love.graphics.getBlendMode()

					if (v16.blend or "alpha") ~= "alpha" then
						love.graphics.setBlendMode(fn363, "alphamultiply")
					end

					if getAlphaMaskTintShader() then
						love.graphics.setShader(v25)
						v25:send("u_tint", {
							unit3,
							v19,
							v20
						})
						v25:send("u_alpha", fn362)
						love.graphics.setColor(1, 1, 1, 1)
						love.graphics.draw(v9, v14, v15)
						love.graphics.setShader()
					end

					if fn363 ~= "alpha" then
						love.graphics.setBlendMode(fn364 or "alpha", v24 or "alphamultiply")
					end
				end
			end

			v9 = 0

			if p3 then
				v9 = ui2.getOwnedUnitCount and ui2:getOwnedUnitCount() or 0
			end

			ui2 = ui and ui.maxUnit or {
				max = 10,
				scale = 1,
				align = "left",
				y = 0,
				x = 0,
				color = {
					1,
					1,
					1,
					1
				},
				overColor = {
					1,
					0,
					0,
					1
				}
			}

			if 5 + (upgrade.getMaxUnitBonus and upgrade.getMaxUnitBonus() or 0) < 1 then
				v11 = 1
			end

			if v9 < 0 then
				v9 = 0
			end

			v13 = tostring(v9) .. "/" .. tostring(v11)
			v14 = ui2.font or ui and ui.coreMessage and ui.coreMessage.font or ui and ui.font or love.graphics.getFont()

			love.graphics.setFont(v14)

			v15 = ui2.x or 0
			unit2 = v14:getWidth(v13)
			unit3 = v14:getHeight()
			v19 = ui2.scale or 1
			fn362 = ui2.align or "left"
			fn363 = nil

			love.graphics.setColor(v11 < v9 and (ui2.overColor or {
				1,
				0,
				0,
				1
			}) or ui2.color or {
				1,
				1,
				1,
				1
			})
			love.graphics.print(v13, math.floor((fn362 == "left" and v15 or fn362 == "center" and v15 - math.floor(unit2 * v19 / 2 + 0.5) or v15 - math.floor(unit2 * v19 + 0.5)) + 0.5), math.floor((ui2.y or 0) + 0.5), 0, v19, v19)
			love.graphics.setColor(1, 1, 1, 1)
			M.drawHudWaveText(ui, p3, ui2.waveText)
		end

		drawGoldCounter(ui)
		drawJungsuCounter(ui)

		v8 = ui and ui.heartNumber or {}

		if (p3 and p3.baseHP) ~= nil then
			ui2 = tostring(math.max(0, math.floor(v9 + 0.5)))
			v11 = (v8.x or 0) + (v8.offsetX or 0)
			v12 = (v8.y or 0) + (v8.offsetY or 0)
			v13, v14, v15, v16 = nil

			if v8.useFont then
				if v8.font or ui and ui.font or love.graphics.getFont() then
					love.graphics.setFont(unit2)
				end

				unit3 = unit2 and unit2:getHeight() or 1
				v20 = unit3 > 0 and (v8.targetH or unit3) / unit3 or 1

				if v8.integerScale then
					v20 = math.max(1, math.floor(v20 + 0.5))
				end

				fn362 = unit2 and unit2:getWidth(ui2) or 0
				fn363 = nil
				fn364 = v8.align or "center"
				ui._hpCountImpact = ui._hpCountImpact or {}

				CountImpact.track(ui._hpCountImpact, v9, ui)

				v24, v25, fn344 = CountImpact.getPunch(ui._hpCountImpact)
				v27 = v20 * v24
				v28 = v20 * v25
				v14 = v12 + (unit2:getHeight() * v20 - unit2:getHeight() * v28) * 0.5
				v13 = (fn364 == "left" and v11 or fn364 == "right" and v11 - fn362 * v20 or v11 - math.floor(fn362 * v20 / 2 + 0.5)) + (fn362 * v20 - fn362 * v27) * 0.5 + fn344
				v16 = unit2:getHeight() * v28
				v15 = fn362 * v27
				v31 = v8.color or {
					1,
					1,
					1,
					1
				}

				love.graphics.setColor(v31[1] or 1, v31[2] or 1, v31[3] or 1, v31[4] or 1)
				love.graphics.print(ui2, math.floor(v29 + 0.5), math.floor(fn347 + 0.5), 0, v27, v28)
				love.graphics.setColor(1, 1, 1, 1)
			else
				unit2 = p4 and p4.ui and p4.ui.hpDigitsHeartRed
				v19 = not unit2 and (p4 and p4.ui and p4.ui.hpDigitsDark) and true or false
				v20, fn362, fn363, fn364 = nil

				if unit2 then
					fn364 = unit2.quads
					fn363 = unit2.image
					fn362 = unit2.frameH
					v20 = unit2.frameW
				elseif unit3 then
					fn364 = unit3.quads
					fn363 = unit3.image
					fn362 = unit3.frameH
					v20 = unit3.frameW

					if ui2 == "0" then
						ui2 = "-"
					end
				end

				if not fn363 or not fn364 or not v20 or not fn362 then
					if ui and ui.font then
						love.graphics.setFont(v24)
					end

					love.graphics.setColor(1, 1, 1, 1)

					v25 = v24 and v24:getWidth(ui2) or 0
					fn344 = v24 and v24:getHeight() or 0
					v27 = v11

					if (v8.align or "center") == "center" then
						v27 = v11 - math.floor((v25 or 0) / 2 + 0.5)
					elseif (v8.align or "center") == "right" then
						v27 = v11 - (v25 or 0)
					end

					v14 = v12
					v13 = v27
					v16 = fn344 or 0
					v15 = v25 or 0

					love.graphics.print(ui2, math.floor(v27 + 0.5), math.floor(v12 + 0.5))
				else
					v25 = fn362 > 0 and (v8.targetH or 8) / fn362 or 1

					if v8.integerScale then
						v25 = math.max(1, math.floor(v25 + 0.5))
					end

					fn344 = 0

					for fn347 = 1, #ui2 do
						fn344 = fn344 + v20 * v25
					end

					v28 = v11

					if (v8.align or "center") == "center" then
						v28 = v11 - math.floor(fn344 / 2 + 0.5)
					elseif v27 == "right" then
						v28 = v11 - fn344
					end

					v14 = v12
					v13 = v28
					v16 = fn362 * v25
					v15 = fn344
					v32 = 1

					love.graphics.setColor(1, v32, 1, 1)

					for v32 = 1, #ui2 do
						v34 = nil

						if fn364[ui2:sub(v32, v32) == "-" and 11 or v33 == "0" and 10 or tonumber(v33)] then
							love.graphics.draw(fn363, fn369, math.floor(v28 + 0.5), math.floor(v12 + 0.5), 0, v25, v25)

							v28 = v28 + v20 * v25
						end
					end
				end
			end

			unit2, unit3 = CountImpact.getDamageSlice(ui._hpCountImpact)

			if unit2 > 0 and v13 and v14 and v15 and v16 and v15 > 0 and v16 > 0 then
				v20 = math.floor(v13 - 3 + 0.5)
				fn362 = math.floor(v14 + v16 + 2 + 0.5)
				fn363 = math.floor(v13 + v15 + 3 + 0.5)
				fn364 = math.floor(v14 - 2 + 0.5)
				v24 = unit3 or 0

				love.graphics.setLineWidth(3)
				love.graphics.setColor(0.18, 0.02, 0.02, 0.75 * unit2)
				love.graphics.line(v20 + v24, fn362, fn363 + v24, fn364)
				love.graphics.setLineWidth(1)
				love.graphics.setColor(1, 0.2, 0.16, unit2)
				love.graphics.line(v20 + v24, fn362, fn363 + v24, fn364)
				love.graphics.setLineWidth(love.graphics.getLineWidth and love.graphics.getLineWidth() or 1)
				love.graphics.setColor(1, 1, 1, 1)
			end

			drawCombatNumber(ui._hpPopups, v8.popupFont or v8.font or ui and ui.font or love.graphics.getFont(), v8.popupScale or 1, v11, v12, v8.align or "center", 4, function (p1)
				if not p1 then
					return 1, 0.42, 0.37
				else
					return 0.6274509803921569, 0.9019607843137255, 0.6274509803921569
				end
			end, ui)
		end

		v8 = false

		if not ui or not ui._suddenDeathAlertBanner or not ui._suddenDeathAlertBanner.active then
			ui2 = p3
			v11 = ui and ui.coreMessage or nil

			if p4 and p4.ui and p4.ui.coreScrollMessage and v11 then
				v12 = require("utf8")

				v13 = function(p1, p2)
					local v2, v3, v4, v5
					if not p1 then
						return ""
					end

					if not p2 or p2 <= 0 then
						return ""
					end

					v2 = 1
					v3 = #p1
					v4 = 1

					while v2 <= p2 and v4 <= v3 do
						if not v12.offset(p1, 2, v4) then
							v4 = v3 + 1

							break
						end

						v4 = v5
						v2 = v2 + 1
					end

					return p1:sub(1, v4 - 1)
				end

				ui._coreMsg = ui._coreMsg or {
					phase = "idle",
					typeLen = 0,
					shownWaveId = -1,
					typeCPS = 0,
					y = 0,
					floatSalt = 0,
					startT = 0
				}
				v14 = ui._coreMsg

				if ui2 and ui2.mode == "battle" or false then
					v14.phase = "idle"
					v14.y = 0
				end

				v16 = ui2 and ui2.wave and ui2.wave.active == true or false
				v14.prevWaveActive = v16

				if (v14.prevWaveActive == nil and v16 or v14.prevWaveActive) and not v16 and ui2 and ui2.wave and (tonumber(ui2.wave.id or 0) or 0) > 0 and v14.shownWaveId ~= unit3 then
					v19 = math.max(1, tonumber(v11.everyWave) or 3)

					if unit3 % 2 == 0 and ui and not v15 then
						v20, fn362 = pcall(require, "src.game.item")

						if v20 and fn362 and fn362.offer then
							ui._itemOffers = fn362.offer(3, unit3 + 1, ui._itemPurchased, nil, ui2.stage or ui2.currentStage) or {}
							ui._itemShopPurchased = {}
							ui._itemRerollCost = math.max(0, 2 - math.max(0, math.floor(tonumber(upgrade and upgrade.getShopFirstRerollDiscount and upgrade.getShopFirstRerollDiscount() or 0) or 0)))
							ui._itemOfferCycleId = math.floor((fn363 - 1) / 2)
							ui._shopRefreshAnim = not ui._shopMode and {
								duration = 4,
								startT = love.timer.getTime()
							} or nil
						end
					end

					if unit3 % v19 == 0 then
						if not v15 then
							v14.phase = "enter"
							v14.startT = love.timer.getTime()
							v14.y = v11.hiddenY ~= nil and v11.hiddenY or 0 + (v11.appearOffsetPx ~= nil and v11.appearOffsetPx or -12)
						end

						v20, fn362 = pcall(require, "src.game.promotion")

						if v20 and fn362 and type(fn362.getRandomWaveMessage) == "function" then
							v14.text, v14.messageIndex = fn362.getRandomWaveMessage(unit3)
						else
							v14.text = nil
						end
					end

					v14.shownWaveId = unit3
				end

				v15 = function(p1)
					local v1, v2
					v1, v2 = pcall(require, "src.game.promotion")

					if v1 and v2 and type(v2.getRandomWaveMessage) == "function" then
						return v2.getRandomWaveMessage(p1)
					end

					return nil
				end

				v16 = ui2 and ui2.sandboxMode and ui2.sandboxCoreMsgToggle == true or false

				if ui2 and ui2.mode == "battle" then
					v16 = false
				end

				v14._prevForceOn = v14._prevForceOn == nil and v16 or v14._prevForceOn

				if v16 and (v14.phase == "idle" or v14.phase == "leave") then
					v14.phase = "enter"
					v14.startT = love.timer.getTime()

					if not v14.text or #tostring(v14.text) == 0 then
						v14.text, v14.messageIndex = v15(ui2 and ui2.wave and ui2.wave.id or 0)
					end
				end

				if not v16 and v14._prevForceOn == true and (v14.phase == "hold" or v14.phase == "enter") then
					v14.phase = "leave"
					v14.startT = love.timer.getTime()
				end

				v14._prevForceOn = v16
				unit2 = ui and ui._coreSelect and ui._coreSelect.active or false

				if v14.phase ~= "idle" and not unit2 then
					unit3 = love.timer.getTime()
					v19 = unit3 - (v14.startT or unit3)
					v20 = v11.appearDur or 0.45
					fn362 = v11.hold or 10
					fn363 = v11.leaveDur or 0.5
					v24 = v11.hiddenY ~= nil and v11.hiddenY or 0 + (v11.appearOffsetPx ~= nil and v11.appearOffsetPx or -12)
					v25 = 0

					fn344 = function(p1, p2, p3)
						if p1 < p2 then
							return p2
						elseif p3 < p1 then
							return p3
						else
							return p1
						end
					end

					v27 = function(p1)
						p1 = fn344(p1, 0, 1)

						return 1 - (1 - p1) * (1 - p1) * (1 - p1)
					end

					v28 = function(p1)
						p1 = fn344(p1, 0, 1)

						return p1 * p1 * p1
					end

					if v14.phase == "enter" then
						v14.y = math.floor(v24 + (v25 - v24) * v27(v20 > 0 and fn344(v19 / v20, 0, 1) or 1) + 0.5)

						if v20 <= v19 then
							v14.phase = "hold"
							v14.startT = unit3
							v14.y = v25
							v14.typeStartT = unit3
							v14.typeCPS = v11 and v11.typeCharsPerSec or 14

							if not v14.text or #tostring(v14.text) == 0 then
								v14.text, v14.messageIndex = v15(ui2 and ui2.wave and ui2.wave.id or 0)
							end

							v14.typeLen = v14.text and v12.len(v14.text) or #v14.text or 0
							v31 = 0
							fn370 = #(v14.text or "")

							for fn370 = 1, math.min(fn370, 64) do
								v31 = (v31 * 131 + string.byte(v32, fn370)) % 1048573
							end

							v14.floatSalt = v31 * 0.001 + (ui2 and ui2.wave and ui2.wave.id or 0) * 0.123
						end
					elseif v14.phase == "hold" then
						v14.y = v25

						if not v16 and fn362 <= v19 then
							v14.phase = "leave"
							v14.startT = unit3
						end
					elseif v14.phase == "leave" then
						v14.y = math.floor(v25 + (v24 - v25) * v28(fn363 > 0 and fn344(v19 / fn363, 0, 1) or 1) + 0.5)

						if fn363 <= v19 then
							v14.phase = "idle"
							v14.y = v24
						end
					end
				end

				if v14.phase ~= "idle" then
					v8 = true

					love.graphics.push("all")
					love.graphics.translate(0, v14.y or 0)

					if not v11 or v11.showSprite ~= false then
						love.graphics.setColor(1, 1, 1, 1)
						love.graphics.draw(v9, 0, 0)
					end

					if (v14.messageIndex and require("src.game.promotion").getWaveMessage(v14.messageIndex) or v14.text) and #unit3 > 0 and (not v11 or v11.showText ~= false) and (not v11 or v11.showSprite ~= false) then
						v20 = v11 and v11.color or {
							0.898,
							0.886,
							0.941,
							1
						}
						fn362 = v11 and v11.scale or 1
						fn363 = v11 and (v11.align or v11.textAlign) or "left"
						fn364, v24 = nil
						v24 = (not v11 or not v11.x and not v11.y or math.floor((v11.y or 0) + 0.5)) and math.floor((ui.virtual.H or love.graphics.getHeight()) * 0.5 + (v11.yOffsetPx or 0) + 0.5)

						if v11 and v11.font or ui.infoOverlay and ui.infoOverlay.text and ui.infoOverlay.text.titleFont or ui.fontTitle then
							love.graphics.setFont(v19)
						end

						love.graphics.setColor(v20)

						v25 = unit3

						if v14.phase == "enter" then
							v25 = ""
						elseif v14.typeStartT and v14.phase == "hold" then
							v27 = nil
							v27 = ((ui and ui._coreSelect and ui._coreSelect.active or false) and ui and ui._coreSelect and ui._coreSelect.typeElapsed or love.timer.getTime()) and (v14.typeStartT or 0) + ui._coreSelect.typeElapsed
							fn347 = 0
							v31 = v14.typeStartT or v27
							v29 = v14.typeCPS or v11 and v11.typeCharsPerSec or 14
							fn347 = v12.len(unit3) or #unit3
							v31 = nil
							v25 = v13(unit3, (not v29 or v29 <= 0) and fn347 or math.min(fn347, math.floor(math.max(fn347, v27 - v31) * v29 + 0.0001)))
						end

						love.graphics.translate(fn364, v24)
						love.graphics.scale(fn362, fn362)

						v29 = -math.floor((v19 and v19:getHeight() or 0) / 2)

						fn347 = function(p1)
							return p1 - math.floor(p1)
						end

						v31 = fn363 == "left" and 0 or -math.floor((v19 and v19:getWidth(v25) or 0) / 2)
						v32 = true
						v33 = v11 and v11.jitter or nil

						if v33 and v33.enabled ~= false and (v33 and (v33.ampPx or 0) or 0) > 0 and v12.len(v25 or "") and (v12.len(v25) or 0) > 0 then
							fn370 = love.timer.getTime()
							fn375 = v33.speedHz or 9
							v38 = v33.ampJitter or 0.4
							v39 = v33.freqJitter or 0.15
							v40 = v33.minAmpPx or 0
							v41 = v33.axis or "y"
							unit4 = v33.quantize ~= false
							v43 = math.max(1, math.floor((v33.pixelStep or 1) + 0.5))
							v44 = v14.floatSalt or 0

							unit5 = function(p1)
								return fn347(math.sin(p1 * 12.9898 + v44 * 78.233) * 43758.5453)
							end

							unit6 = 1
							unit7 = #v25
							v48 = 0

							while unit6 and unit6 <= unit7 do
								unit9 = v25:sub(unit6, v12.offset(v25, 2, unit6) and unit8 - 1 or unit7)
								v48 = v48 + 1
								v55 = v34 * (1 - v38 + v38 * unit5(v48 + 2000))
								v56 = math.max(v40, v55)
								unit = math.max(v40, v55)
								v59 = 2 * math.pi * fn375 * (1 + (unit5(v48 + 1000) - 0.5) * 2 * v39) * fn370 + unit5(v48) * 2 * math.pi
								v60 = 0
								unit12 = 0

								if v41 == "xy" then
									unit12 = math.sin(v59) * unit
									v60 = math.sin(v59 + 1.0472) * v56
								elseif v41 == "x" then
									v60 = math.sin(v59) * v56
								else
									unit12 = math.sin(v59) * unit
								end

								if unit4 then
									v60 = v43 * math.floor(v60 / v43 + 0.5)
									unit12 = v43 * math.floor(unit12 / v43 + 0.5)
								end

								love.graphics.print(unit9, v31 + v60, v29 + unit12)

								if v19 then
									v31 = v31 + v19:getWidth(unit9)
								end

								if not unit8 then
									break
								end

								unit6 = unit8
							end

							v32 = false
						end

						if v32 then
							fn370 = v11 and v11.float or nil

							if not fn370 or fn370.enabled == false or (fn370 and (fn370.ampPx or 0) or 0) <= 0 or not v12.len(v25 or "") or (v12.len(v25) or 0) <= 0 then
								love.graphics.print(v25, v28, v29)
							else
								v39 = fn370.speedHz or 1
								v40 = love.timer.getTime()
								v41 = v14.floatSalt or 0

								unit4 = function(p1)
									return fn347(math.sin(p1 * 12.9898 + v41 * 78.233) * 43758.5453)
								end

								v43 = 1
								v44 = #v25
								unit5 = 0

								while v43 and v43 <= v44 do
									unit5 = unit5 + 1

									love.graphics.print(v25:sub(v43, v12.offset(v25, 2, v43) and unit6 - 1 or v44), v31, v29 + math.sin(v40 * 2 * math.pi * v39 * (0.9 + 0.2 * unit4(unit5 + 1000)) + unit4(unit5) * 2 * math.pi) * fn375 * (0.6 + 0.4 * unit4(unit5 + 2000)))

									if v19 then
										v31 = v31 + v19:getWidth(unit7)
									end

									if not unit6 then
										break
									end

									v43 = unit6
								end
							end
						end
					end

					love.graphics.pop()

					if v5 and p4 and p4.ui and p4.ui.shopInfoBackground then
						love.graphics.setColor(1, 1, 1, 1)
						love.graphics.draw(p4.ui.shopInfoBackground, 0, 0)
					end
				end
			end
		end

		if false then
			v9 = true

			if p4 and p4.ui and p4.ui.informationRope then
				love.graphics.setColor(1, 1, 1, 1)

				v11 = 0

				if ui and ui.infoOverlayState and ui.infoOverlayState.y then
					v11 = math.floor((ui.infoOverlayState.y or 0) + 0.5)
				end

				love.graphics.draw(ui2, 0, v11 + (ui and ui.infoOverlay and ui.infoOverlay.ropeYOffsetPx or 0))
			end

			ui2 = p4 and p4.ui and p4.ui.informationHitOrder or p4 and p4.ui and p4.ui.information
			v11 = 0

			if ui and ui.infoOverlayState and ui.infoOverlayState.y then
				v11 = math.floor((ui.infoOverlayState.y or 0) + 0.5)
			end

			if ui2 then
				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.draw(ui2, 0, v11)
			end

			v12 = nil
			v13 = false

			if ui and ui.tooltip and ui.tooltip.candidate and ui.tooltip.candidate.kind == "roster" then
				v13 = ui.tooltip.candidate.ref ~= nil
			end

			if not v12 and ui and ui._infoOverlayUnit then
				v12 = ui._infoOverlayUnit
			end

			v14 = {
				"가까운",
				"먼",
				"약한",
				"강한"
			}
			v15 = v12 and (v12._uiAttackTargetDisplay or v12.attackTarget) or "가까운"
			v16 = false

			for v20, fn362 in ipairs(v14) do
				if fn362 == v15 then
					v16 = true

					break
				end
			end

			if not v16 then
				v15 = "가까운"
			end

			if v13 and v12 then
				ui._infoOverlayUnit = v12
			end

			unit2 = ui and ui.infoOverlay and ui.infoOverlay.hiddenY or -(ui and ui.virtual and ui.virtual.H or 128)
			unit3 = 0

			if ui and ui.infoOverlayState and ui.infoOverlayState.y then
				unit3 = math.floor((ui.infoOverlayState.y or 0) + 0.5)
			end

			if unit3 <= unit2 + 0.5 then
				ui._infoOverlayUnit = nil
			end

			unit2 = _G.currentGameLang or "ko"
			unit3 = language.getText("attack_target_prefix", unit2)
			v19 = "<"
			v20 = ">"
			fn363 = language.getText(({
				["약한"] = "attack_target_weakest",
				["먼"] = "attack_target_farthest",
				["가까운"] = "attack_target_nearest",
				["강한"] = "attack_target_strongest"
			})[v15] or "attack_target_nearest", unit2)
			fn364 = ui and ui.infoOverlay and ui.infoOverlay.targetLabel or {}
			v24 = fn364.x or math.floor(ui.virtual.W * 0.5)
			v25 = nil
			v25 = v9 and (fn364.y or math.floor(ui.virtual.H * 0.17)) + v11 or v11 + (ui2 and ui2.getHeight and ui2:getHeight() or ui.virtual.H) - (fn364.bottomPadPx or 22) + (fn364.tier3YOffsetPx or 0)
			fn344 = fn364.scale or 1
			v27 = fn364.color or {
				0.949,
				0.902,
				0.788,
				1
			}

			if ui and ui.infoOverlay and ui.infoOverlay.text and (ui.infoOverlay.text.titleFont or ui.fontTitle) or ui.fontTitle or ui.font then
				love.graphics.setFont(v28)
			end

			v29 = function(p1)
				return (v28 and v28:getWidth(p1) or 0) * fn344
			end

			fn347 = 0

			for v34, fn369 in ipairs(v14) do
				if fn347 < v29(fn369) then
					fn347 = fn370
				end
			end

			v31 = v29(" ")
			v32 = v29(unit3)
			v33 = v29(v19)
			fn369 = v31
			fn375 = fn369 + fn347 + v31
			v38 = v29("  ")
			v41 = v24 - math.floor((v32 + v38 + v33 + fn375 + v29(v20)) / 2 + 0.5)
			unit4 = v41 + v32 + v38

			love.graphics.setColor(v27)
			love.graphics.print(unit3, math.floor(v41 + 0.5), math.floor(v25 + 0.5), 0, fn344, fn344)
			love.graphics.print(v19, math.floor(unit4 + 0.5), math.floor(v25 + 0.5), 0, fn344, fn344)
			love.graphics.print(fn363, math.floor(unit4 + v33 + fn369 + math.floor((fn347 - v29(fn363)) / 2 + 0.5) + 0.5), math.floor(v25 + 0.5), 0, fn344, fn344)
			love.graphics.print(v20, math.floor(unit4 + v33 + fn375 + 0.5), math.floor(v25 + 0.5), 0, fn344, fn344)
			love.graphics.setColor(1, 1, 1, 1)
		end

		v9 = false

		if ui and ui.shopOverlayState then
			v9 = ui._shopMode == true or (ui.shopOverlayState.y or 0) > (ui and ui.shopOverlay and ui.shopOverlay.hiddenY or ui and ui.infoOverlay and ui.infoOverlay.hiddenY or -(ui and ui.virtual and ui.virtual.H or 0)) + 0.5
		end

		if v9 then
			ui2 = math.floor(tonumber(ui and ui.shopOverlay and ui.shopOverlay.offsetX) or 0)
			v11 = 0

			if ui and ui.shopOverlayState and ui.shopOverlayState.y then
				v11 = math.floor((ui.shopOverlayState.y or 0) + 0.5)
			end

			if (ui and ui.shopOverlay and ui.shopOverlay.bob or {}).enabled ~= false then
				v16 = math.sin(2 * math.pi * (v12.freqHz or 0.18) * love.timer.getTime()) * (v12.ampPx or 2)

				if v12.quantize ~= false then
					unit2 = math.max(1, v12.pixelStep or 1)
					v16 = math.floor(v16 / unit2 + 0.5) * unit2
				end

				v11 = v11 + v16
			end

			if p4 and p4.ui and p4.ui.shopRope then
				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.draw(v12, ui2, v11 + (ui and ui.infoOverlay and ui.infoOverlay.ropeYOffsetPx or 0))
			end

			if p4 and p4.ui and p4.ui.shopTitle then
				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.draw(v12, ui2, v11)
			end

			v13 = ui and ui.shopOverlay and ui.shopOverlay.text or {}

			if ui and ui.fontShopTitle or ui and ui.fontTitle or ui and ui.font then
				love.graphics.setFont(v14)
			end

			v15 = ui and ui.fontShopTitleScale or 1
			v16 = v13.value or "SHOP"
			unit2 = math.floor((v13.x or 0) + ui2 + 0.5)
			unit3 = math.floor((v13.y or 0) + v11 + 0.5)

			love.graphics.setColor(v13.color or {
				1,
				1,
				1,
				1
			})

			fn362 = (v13.piano or {}).enabled ~= false

			if v14 and fn362 and v16 and #v16 > 0 then
				v25 = v20.ampPx or 8
				fn344 = v20.quantize ~= false
				v27 = math.max(1, v20.pixelStep or 1)
				v32 = love.timer.getTime() % math.max(0.001, ((utf8 and utf8.len and utf8.len(v16) or #v16) - 1) * (v20.perCharDelaySec or 0.08) + (v20.bounceDurSec or 0.26) + (v20.restDurSec or 0))
				v33 = 1
				v34 = 0
				fn369 = unit2

				while v33 and v33 <= v29 do
					fn370 = nil
					fn370 = (not utf8 or not utf8.offset or utf8.offset(v16, 2, v33)) and v33 + 1
					fn375 = v16:sub(v33, fn370 and fn370 - 1 or v29)
					v39 = 0

					if v34 * fn363 <= v32 and v32 <= v38 + fn364 then
						unit4 = -v25 * math.sin(math.pi * (v32 - v38) / fn364)
						v39 = not fn344 and unit4 or -math.floor(math.abs(unit4) / v27 + 0.5) * v27
					end

					love.graphics.print(fn375, fn369, unit3 + v39, 0, v15, v15)

					if v14 then
						fn369 = fn369 + v14:getWidth(fn375) * (v15 or 1)
					end

					if not fn370 then
						break
					end

					v33 = fn370
					v34 = v34 + 1
				end
			else
				love.graphics.print(v16, unit2, unit3, 0, v15, v15)
			end

			love.graphics.setColor(1, 1, 1, 1)
		end

		v9 = function()
			local v0, v1, v2, v3, v4, v5, v6, v7
			local v8, def, v10, v11, v12, v13, v16, v17
			local v18, v19, v20, v21, v22, v23, v24, v25
			local v26, v27, v28, v29, v30, v31, v32, v33
			local v34, v35, v36, v37, v38, v39, v40, v41
			local v42, v43, v44, v45, v46, v47, v48, v50
			local v51, v52, v53, v54, v55, v56, v57
			if ui then
				if (ui._itemHoverDef and true or false) and not ui._itemInfoTextHovered then
					ui._itemInfoDescriptionScroll = nil
				end

				ui._itemInfoTextHovered = v0
			end

			v0 = false
			v1 = 0
			v2 = ui and ui._coreSelect and ui._coreSelect.active and true or false

			if ui and ui.itemInfoOverlayState and ui.itemInfoOverlayState.y then
				v1 = math.floor((ui.itemInfoOverlayState.y or 0) + 0.5)
				v3 = ui and ui.itemInfoOverlay and ui.itemInfoOverlay.hiddenY or -(ui and ui.virtual and ui.virtual.H or 128)

				if ui and ui._itemHoverDef or v1 > v3 + 0.5 then
					if ui then
						v0 = not ui._shopMode
					end
				else
					v0 = false

					if false then
						v0 = true
					end
				end
			elseif ui and ui._itemHoverDef and (not ui or not ui._shopMode) then
				v0 = true
			else
				v0 = false
			end

			if v2 then
				v0 = false
			end

			if v0 then
				if p4 and p4.ui and p4.ui.informationRope then
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(v3, 0, v1 + (ui and ui.itemInfoOverlay and ui.itemInfoOverlay.ropeYOffsetPx or 0))
				end

				if p4 and p4.ui and (p4.ui.itemInformation or p4.ui.information) then
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(v3, 0, v1)
				end

				v3 = ui and (ui._itemHoverDef or ui._itemHoverDefLast)

				if ui and ui._itemHoverDef then
					ui._itemHoverDefLast = ui._itemHoverDef
				end

				v4 = ui and ui.itemInfoOverlay and ui.itemInfoOverlay.text or ui and ui.infoOverlay and ui.infoOverlay.text or {}
				v5 = ui and ui.itemShop and ui.itemShop.itemLayout or {}
				v6 = _G.currentGameLang or "ko"
				v7 = ""
				v8 = ""

				if v3 and v3.machineId then
					def = require("src.game.machines").def(v3.machineId)
					v7 = language.getText(def.nameKey, v6)
					v8 = language.getText(def.descKey, v6)
				elseif v3 then
					def = tostring(v3.name or ""):gsub("%s*%([^)]*%)", "")
					v10 = v3.id and tostring(v3.id):match("^stone_(.+)$")
					v7 = (not v10 or language.getStoneName(v10, def, v6)) and language.getItemName(v3.id, def, v6)
					v8 = language.getItemEffect(v3.id, require("src.game.item").levelOf(v3), tostring(v3.effect or ""), v6)
				end

				def = p4 and p4.ui and p4.ui.itemSlot
				v10 = def and def:getWidth() or 40
				v11 = ui and ui.itemShop and ui.itemShop.slots and ui.itemShop.slots.scale or 1
				v18 = v4.lineSpacingMul ~= nil and v4.lineSpacingMul or 1.45
				v19 = (v4.x or math.floor((ui.virtual.W or 640) * 0.28)) - (v5.effectOffsetX or v10 * v11 + 8) + math.floor((v5.nameOffsetX or v10 * v11 + 8) + 0.5)
				v20 = (v4.y or math.floor((ui.virtual.H or 360) * 0.22)) + v1 - (v5.effectOffsetY or 18) + math.floor((v5.nameOffsetY or 4) + 0.5)
				v21 = love.graphics.getFont()

				if v5.nameFont then
					love.graphics.setFont(v5.nameFont)
				elseif v4.titleFont then
					love.graphics.setFont(v4.titleFont)
				end

				love.graphics.setColor(unpack(v3 and v5.nameRarityColors and v5.nameRarityColors[v3.rarity] or v5.nameColor or v4.titleColor or {
					0.95,
					0.95,
					0.97,
					1
				}))
				M.drawItemBoardName(v7, v19, v20, v5, v5.nameScale or v4.titleScale or 1)

				if (v5.nameFont or v4.titleFont) and v21 then
					love.graphics.setFont(v21)
				end

				v19 = v16 + math.floor(v12 + 0.5)
				v20 = v17 + math.floor(v13 + 0.5)
				v22 = v20 + -2
				v23 = v20
				v24 = v5.effectScale or v4.bodyScale or 1
				v25 = love.graphics.getFont()

				if v5.effectFont then
					love.graphics.setFont(v5.effectFont)
				elseif v4.bodyFont then
					love.graphics.setFont(v4.bodyFont)
				end

				ui._itemInfoDescriptionScroll = require("src.ui.widgets").scrolling_text.draw(ui._itemInfoDescriptionScroll, tostring(v3 and v3.id) .. ":" .. v6, v8, v19, v22, math.max(32, math.floor((v5.descMaxWidth or v4.descWrapWidthPx or v4.w or 120) + 0.5)), v4.descViewportHeightPx or v5.descViewportHeightPx or 80, {
					font = love.graphics.getFont(),
					scale = v24,
					lineGapPx = v5.descLineGapPx ~= nil and v5.descLineGapPx or v4.lineGapPx or 2,
					bodyColor = v5.effectColor or v4.bodyColor or {
						0.82,
						0.84,
						0.86,
						1
					},
					numberColor = v4.numberColor or {
						1,
						0.839,
						0.353,
						1
					},
					assets = p4,
					wrap = __slotWrapRichTextWithStatIcons,
					draw = __slotDrawRichTextWithStatIcons
				})
				v31 = v22 + #ui._itemInfoDescriptionScroll.lines * ui._itemInfoDescriptionScroll.lineStep - v21

				if (v5.effectFont or v4.bodyFont) and v25 then
					love.graphics.setFont(v25)
				end

				if not (v3 and v3.id and type(v3.id) == "string" and v3.id:sub(1, 6) == "stone_") then
					v25 = v5.cooldown or {}
					v26 = nil
					v27 = v25.scale or v4.bodyScale or 1
					v28 = love.graphics.getFont()

					if v25.font or v5.effectFont or v4.bodyFont then
						love.graphics.setFont(v29)
					end

					v30, v31 = nil

					if v25.fixedLines and type(v25.fixedLines) == "number" then
						v32 = v5.effectScale or v4.bodyScale or 1
						v33 = love.graphics.getFont()

						if v5.effectFont or v4.bodyFont then
							love.graphics.setFont(v34)
						end

						v30 = v19
						v31 = v23 + math.floor((love.graphics.getFont():getHeight() * v32 + (v5.descLineGapPx ~= nil and v5.descLineGapPx or v4.lineGapPx or 2)) * v25.fixedLines + (v25.gapPx or 2) + 0.5)

						if (v5.effectFont or v4.bodyFont) and v33 then
							love.graphics.setFont(v33)
						end
					else
						v31 = v25.absolute and v17 + math.floor((v25.offsetY or 18) + 0.5) or v22 + math.floor((v25.gapPx or 2) + 0.5)
					end

					if v26 and v26 ~= "" then
						love.graphics.setColor(unpack(v25.color or v4.numberColor or {
							1,
							0.839,
							0.353,
							1
						}))
						love.graphics.print(v26, v30, v31, 0, v27, v27)
					end

					if v29 and v28 then
						love.graphics.setFont(v28)
					end
				else
					v26 = require("src.game.stone")

					if v26.effectiveProbs(v26.get(v3.id:sub(7)) and v27.effect and v27.effect.type == "unit_spawn_probability" and v27.effect.probabilities or nil) then
						v29 = constants and constants.unitGrades or {}
						v30 = v29.order or {
							"normal",
							"advanced",
							"rare",
							"legendary",
							"prism"
						}
						v31 = v29.labels or {}
						v32 = v29.colors or {}
						v34 = love.graphics.getFont()

						if v5.effectFont or v4.bodyFont or love.graphics.getFont() then
							love.graphics.setFont(v33)
						end

						v35 = love.graphics.getFont()
						v36 = v5.effectScale or v4.bodyScale or 1
						v37 = ui.scale or 1
						v38 = ui and ui.slotBookIcon and ui.slotBookIcon.tooltipRowGapPx or math.floor(4 * v37 + 0.5)
						v39 = v22 - 12
						v40 = ui and ui.slotBookIcon and ui.slotBookIcon.tooltipIconGapPx or math.floor(12 * v37 + 0.5)
						v41 = p4 and p4.ui and p4.ui.slotLock
						v42 = ui and ui.slotBookIcon and ui.slotBookIcon.tooltipLockScale or 1
						v43 = v41 and math.floor(v41:getWidth() * v42 + 0.5) or math.max(7, math.floor((v35 and v35:getHeight() or 8) * v36 * 0.8 + 0.5))
						v44 = v41 and math.floor(v41:getHeight() * v42 + 0.5) or math.max(8, math.floor((v35 and v35:getHeight() or 8) * v36 * 0.9 + 0.5))
						v45 = 0
						v46 = {}

						for v50, v51 in ipairs(v30) do
							v52 = tonumber(v28[v51]) or 0
							v53 = v52 <= 0
							v54 = string.format("%.1f%%", v52 * 100)

							if v52 * 100 == math.floor(v52 * 100) then
								v54 = string.format("%d%%", v52 * 100)
							end

							if v45 < (v35 and math.floor(v35:getWidth(language.getGradeLabel(v51, v31[v51] or language.getGradeLabel(v51, v51, "en") or v51, _G.currentGameLang or "ko")) * v36 + 0.5) or 30) then
								v45 = v56
							end

							v46[#v46 + 1] = {
								key = v51,
								label = v55,
								pct = v54,
								locked = v53
							}
						end

						v47 = v35 and v35:getHeight() or 8

						v48 = function(p1, p2)
							local v2, v3, v4, v5, v6, v7, v8
							if v41 then
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(v41, math.floor(p1 + 0.5), math.floor(p2 + 0.5), 0, v42, v42)

								return
							end

							v2 = v43
							v3 = v44
							v4 = math.max(5, math.floor(v2 * 0.86 + 0.5))
							v5 = math.max(4, math.floor(v3 * 0.52 + 0.5))
							v6 = math.floor(p1 + (v2 - v4) * 0.5 + 0.5)
							v7 = math.floor(p2 + v3 - v5 + 0.5)
							v8 = math.max(4, v4 - 2)

							love.graphics.setColor(0.48, 0.48, 0.48, 1)
							love.graphics.rectangle("line", math.floor(p1 + (v2 - v8) * 0.5 + 0.5), math.floor(p2 + 1 + 0.5), v8, math.max(3, math.floor(v3 * 0.45 + 0.5)), 2, 2)
							love.graphics.rectangle("fill", v6, v7, v4, v5)
							love.graphics.setColor(0.28, 0.28, 0.28, 1)
							love.graphics.rectangle("fill", v6 + math.floor(v4 * 0.5), v7 + 2, 1, math.max(1, v5 - 3))
						end

						for v52, v53 in ipairs(v46) do
							v54 = v32[v53.key] or {
								1,
								1,
								1,
								1
							}

							if v53.key == "prism" then
								v56 = (love.timer.getTime() or 0) * 0.5 % 1
								v57 = 2 * math.pi

								love.graphics.setColor(0.7 + 0.3 * math.cos(v57 * (v56 + 0)), 0.7 + 0.3 * math.cos(v57 * (v56 + 0.33)), 0.7 + 0.3 * math.cos(v57 * (v56 + 0.66)), 1)
							else
								love.graphics.setColor(v54[1] or 1, v54[2] or 1, v54[3] or 1, 1)
							end

							if not require("src.ui.effects").rarity_text.draw(v53.label, v19, v39, v53.key, 1, v36, v36) then
								love.graphics.print(v53.label, v19, v39, 0, v36, v36)
							end

							v55 = v19 + v45 + v40

							if not v53.locked then
								love.graphics.setColor(0.6, 1, 0.6, 1)
								love.graphics.print(v53.pct, v55, v39, 0, v36, v36)
							else
								v48(v55, v39 + math.floor((v47 * v36 - v44) * 0.5 + 0.5))
							end

							v39 = v39 + math.floor(v47 * v36 + v38 + 0.5)
						end

						if v34 then
							love.graphics.setFont(v34)
						end
					end
				end

				love.graphics.setColor(1, 1, 1, 1)

				if v1 <= (ui and ui.itemInfoOverlay and ui.itemInfoOverlay.hiddenY or -(ui and ui.virtual and ui.virtual.H or 128)) + 0.5 then
					ui._itemHoverDefLast = nil
				end
			end
		end

		if ui and not ui._shopMode and ui._itemShopHover then
			for v13, v14 in pairs(ui._itemShopHover) do
				for unit3, v19 in pairs(v14) do
					v19._descriptionScroll = nil
				end
			end
		end

		if ui and ui._shopMode and p4 and p4.ui and p4.ui.itemSlot then
			ui2 = ui.itemShop and ui.itemShop.slots or {}
			v11 = ui.itemShop and ui.itemShop.itemLayout or {}
			v12 = p4.ui.itemSlot
			v13 = v12:getWidth()
			v14 = v12:getHeight()
			v15 = ui2.scale or 1
			v16 = math.floor((ui2.baseX or 40) + 0.5)
			unit2 = math.floor((ui2.baseY or 170) + 0.5)
			unit3 = math.floor((ui2.spacingPx or 15) + 0.5)
			v19 = math.floor((ui2.deleteGapPx or 30) + 0.5)
			v20 = math.floor((ui2.rerollGapPx or 40) + 0.5)
			fn362 = math.max(1, math.floor(ui2.countSell or 3))
			fn363 = math.max(0, math.floor(ui2.countDelete or 1))
			fn364 = math.max(0, math.floor(ui2.countReroll or 1))
			v24 = ui2 and ui2.hover or {
				liftPx = 4,
				outlineThreshold = 0.5,
				outlineRadiusPx = 2
			}
			fn344 = (function ()
				local v0
				if v24.useUnitPixelThickness then
					v0 = nil

					if ui and ui.battle and ui.battle.allySize32 and ui.battle.allySize32 > 0 then
						v0 = math.max(1, math.floor((ui.battle.allySize32 or 32) / 32 + 0.5))
					elseif ui and ui.battle and ui.battle.unitScale then
						v0 = math.max(1, math.floor((ui.battle.unitScale or 1) + 0.5))
					end

					if v0 and v0 > 0 then
						return v0
					end
				end

				return v24.outlineRadiusPx or 2
			end)()
			ui._itemShopHover = ui._itemShopHover or {
				sell = {},
				delete = {},
				reroll = {}
			}
			ui._tutorialShopOfferRects = {}
			v27 = ui and ui.pauseOverlayState and (ui.pauseOverlayState.settingsMode or ui.pauseOverlayState.active) and true or false

			if ui and ui._coreSelect and ui._coreSelect.active then
				v27 = true
			end

			if v27 then
				for v31, v32 in pairs(ui._itemShopHover) do
					for fn370, fn375 in pairs(v32) do
						if fn375 then
							fn375.u = 0
							fn375.hard = false
							fn375._typeStart = nil
							fn375._typeStartCD = nil
							fn375._descriptionScroll = nil
						end
					end
				end

				ui._itemHoverDef = nil
				ui._itemHoverSlotIdx = nil
				ui._itemHoverSource = nil
				ui._itemShopTypeState = nil
				ui._itemShopCDState = nil
			end

			v28 = ui and ui.tooltip and ui.tooltip.mouseX or -9999
			v29 = ui and ui.tooltip and ui.tooltip.mouseY or -9999

			if ui and ui.pauseOverlayState and (ui.pauseOverlayState.settingsMode or ui.pauseOverlayState.active) then
				v28 = -9999
				v29 = -9999
			end

			fn347 = v16

			love.graphics.setColor(1, 1, 1, 1)

			v31 = ui._itemOffers
			v32 = ui._itemShopPurchased or {}

			for fn370 = 1, fn362 do
				v38 = v12

				if v31 and v31[fn370] and fn375.rarity then
					if fn375.rarity == "U" and p4.ui.itemSlotUncommon then
						v38 = p4.ui.itemSlotUncommon
					elseif v39 == "R" and p4.ui.itemSlotRare then
						v38 = p4.ui.itemSlotRare
					elseif v39 == "L" and p4.ui.itemSlotLegend then
						v38 = p4.ui.itemSlotLegend
					end
				end

				v39 = fn347

				if ui._itemShopDenyShake and ui._itemShopDenyShake[fn370] then
					v40 = ui._itemShopDenyShake[fn370]

					if v40.t < v40.dur then
						v40.t = v40.t + love.timer.getDelta()
						v39 = v39 + math.sin(v40.t * (v40.freq or 15) * math.pi * 2) * (v40.amp or 5) * (1 - v40.t / v40.dur)
					else
						ui._itemShopDenyShake[fn370] = nil
					end
				end

				v40 = ui._itemShopHover.sell[fn370] or {
					u = 0,
					hard = false
				}
				ui._itemShopHover.sell[fn370] = v40
				v41 = v32[fn370] and true or false
				v43 = unit2 + -math.floor((v24.liftPx or 0) * (v41 and 0 or v40.u or 0) + 0.5)
				v44 = math.floor((v38:getWidth() or v13) * v15 + 0.5)
				unit5 = math.floor((v38:getHeight() or v14) * v15 + 0.5)
				unit6 = false

				if not v41 and v28 ~= -9999 then
					unit7 = math.max(0, math.floor((v24.insetEnterPx or 3) + 0.5))
					v48 = math.max(0, math.floor((v24.leaveExpandPx or 2) + 0.5))
					unit6 = v40.hard and v39 - v48 <= v28 and v28 < v39 + v44 + v48 and v43 - v48 <= v29 and v29 < v43 + unit5 + v48 or v39 + unit7 <= v28 and v28 < v39 + v44 - unit7 and v43 + unit7 <= v29 and v29 < v43 + unit5 - unit7
				end

				v40.hard = unit6
				unit7 = unit6 and 1 or 0

				if v41 then
					v40.u = 0
				else
					v40.u = (v40.u or 0) + (unit7 - (v40.u or 0)) * 0.25
				end

				ui._tutorialShopOfferRects[fn370] = {
					x = v39,
					y = unit2 - math.floor((v24.liftPx or 0) * (v40.u or 0) + 0.5),
					w = v44,
					h = unit5
				}

				if v32[fn370] then
					if ui._deleteMode then
						love.graphics.setColor(0.3, 0.3, 0.3, 1)
					else
						love.graphics.setColor(0.6, 0.6, 0.6, 1)
					end
				elseif ui._deleteMode then
					love.graphics.setColor(0.5, 0.5, 0.5, 1)
				else
					love.graphics.setColor(1, 1, 1, 1)
				end

				love.graphics.draw(v38, v39, v48, 0, v15, v15)

				if (v40.u or 0) > 0.01 and not v32[fn370] and getImageOutlineShader() then
					love.graphics.setShader(unit8)
					unit8:send("texelStep", {
						1 / (v38:getWidth() * v15),
						1 / (v38:getHeight() * v15)
					})

					v53 = v24.outlineColor or {
						0.9294117647058824,
						0.9019607843137255,
						0.9529411764705882,
						1
					}

					if ui._deleteMode then
						v53 = {
							unit11[1] * 0.5,
							unit11[2] * 0.5,
							unit11[3] * 0.5,
							unit11[4] or 1
						}
					end

					unit8:send("outlineColor", v53)
					unit8:send("threshold", v24.outlineThreshold ~= nil and v24.outlineThreshold or 0.5)
					unit8:send("radiusPx", fn344)
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(v38, v39, v48, 0, v15, v15)
					love.graphics.setShader()
				end

				if fn375 then
					unit8 = v32[fn370]
					unit9 = nil

					if ui._itemPurchased then
						for v54, v55 in ipairs(ui._itemPurchased) do
							if v55.id == fn375.id then
								unit9 = v55

								break
							end
						end
					end

					if item.getIcon(fn375) then
						v55 = nil
						v55 = v11.centerIcon and v39 + math.floor((v13 * v15 - unit10:getWidth() * (fn375 and fn375.iconScale or v11.iconScale or 1)) / 2 + (v11.iconOffsetX or 0) + 0.5) or v39 + math.floor((v11.iconOffsetX or 4) + 0.5)
						v56 = v48 + math.floor((v11.iconOffsetY or 4) + 3 + 0.5)

						if unit8 and ui._deleteMode then
							love.graphics.setColor(0.25, 0.25, 0.25, 1)
						elseif unit8 or ui._deleteMode then
							love.graphics.setColor(0.55, 0.55, 0.55, 1)
						else
							love.graphics.setColor(1, 1, 1, 1)
						end

						love.graphics.draw(unit10, v55, v56, 0, unit11, unit11)

						if ui._itemPurchased and p4.ui.itemUpgradeIcon then
							unit = false

							if unit9 then
								if unit8 then
									if (unit9.level or 1) > 1 then
										unit = true
									end
								else
									unit = true
								end
							end

							if unit then
								if unit8 and ui._deleteMode then
									love.graphics.setColor(0.25, 0.25, 0.25, 1)
								elseif unit8 or ui._deleteMode then
									love.graphics.setColor(0.55, 0.55, 0.55, 1)
								else
									love.graphics.setColor(1, 1, 1, 1)
								end

								love.graphics.draw(p4.ui.itemUpgradeIcon, v55, v56, 0, unit11, unit11)
							end
						end
					end

					unit11 = nil
					v53 = fn375 and fn375.price

					if fn375 and type(fn375.prices) == "table" then
						v54 = nil
						v53 = fn375.prices[(not unit8 or not unit9) and (unit9 and unit9.level or 0) + 1 or math.max(1, math.floor(tonumber(unit9.level or 1) or 1))] or fn375.prices[#fn375.prices] or fn375.price
					end

					if v53 and not unit8 and __slotShopDiscountFor then
						v53 = __slotShopDiscountFor(v53)
					end

					if v53 then
						unit11 = tostring(v53)
					end

					if unit11 then
						v54 = v48 + math.floor((v11.priceOffsetY or 38) + 0.5)
						v55 = love.graphics.getFont()

						if v11.priceFont then
							love.graphics.setFont(v11.priceFont)
						end

						v56 = love.graphics.getFont()
						unit = v11.priceColor or {
							0.95,
							0.92,
							0.35,
							1
						}

						if unit8 and ui._deleteMode then
							love.graphics.setColor((unit[1] or 1) * 0.3, (unit[2] or 1) * 0.3, (unit[3] or 1) * 0.3, unit[4] or 1)
						elseif unit8 or ui._deleteMode then
							love.graphics.setColor((unit[1] or 1) * 0.6, (unit[2] or 1) * 0.6, (unit[3] or 1) * 0.6, unit[4] or 1)
						else
							require("src.ui.widgets").shop_funds.setPriceColor(ui, "sell" .. fn370, v53, unit)
						end

						v58 = v11.priceScale or 1

						love.graphics.print(unit11, v39 + math.floor((v13 * v15 - v56:getWidth(unit11) * v58) * 0.5 + (v11.priceOffsetX or 0) + 0.5), v54, 0, v58, v58)

						if v11.priceFont and v55 then
							love.graphics.setFont(v55)
						end
					end

					if unit6 then
						ui._itemHoverSlotIdx = fn370
						ui._itemHoverSource = "shop"
					end

					if not unit6 or not not unit8 then
						v40._descriptionScroll = nil
						v40._typeStart = nil
						v40._typeStartCD = nil
					else
						v54 = _G.currentGameLang or "ko"
						v55 = ""
						v56 = fn375.name or ""

						if v11.stripEnglishParen then
							v56 = v56:gsub("%s*%([^)]*%)", "")
						end

						unit = fn375.id and tostring(fn375.id):match("^stone_(.+)$")
						v55 = (not unit or language.getStoneName(unit, v56, v54)) and language.getItemName(fn375.id, v56, v54)
						v56 = v16 + math.floor((v11.nameOffsetX or v13 * v15 + 8) + 0.5)
						unit = unit2 + math.floor((v11.nameOffsetY or 4) + 0.5)
						v58 = love.graphics.getFont()

						if v11.nameFont then
							love.graphics.setFont(v11.nameFont)
						end

						love.graphics.setColor(unpack(v11.nameRarityColors and v11.nameRarityColors[fn375.rarity] or v11.nameColor or {
							0.95,
							0.95,
							0.97,
							1
						}))
						M.drawItemBoardName(v55, v56, unit, v11, v11.nameScale or 1)

						if v11.nameFont and v58 then
							love.graphics.setFont(v58)
						end

						unit12 = language.getItemEffect(fn375.id, fn375.level or 1, fn375.effect or "", _G.currentGameLang or "ko")

						if ui._itemPurchased then
							unit13 = v32[fn370]
							v63 = false

							for v67, v68 in ipairs(ui._itemPurchased) do
								if v68.id == fn375.id then
									v63 = true
									v70 = v68.level or 1

									if not unit13 then
										v70 = v70 + 1
									end

									if v70 > (fn375.maxLevel or 5) then
										v70 = v71
									end

									unit12 = language.getItemEffect(fn375.id, v70, fn375.getEffectDescription and fn375:getEffectDescription(v70) or unit12, v60)

									break
								end
							end

							if not v63 and unit13 then
								unit12 = language.getItemEffect(fn375.id, 1, fn375.getEffectDescription and fn375:getEffectDescription(1) or unit12, v60)
							end
						end

						if unit12 ~= "" then
							unit13 = v16 + math.floor((v11.effectOffsetX or v13 * v15 + 8) + 0.5)
							v63 = unit2 + math.floor((v11.effectOffsetY or 18) + 0.5)
							v64 = love.graphics.getFont()

							if v11.effectFont then
								love.graphics.setFont(v11.effectFont)
							end

							v40._descriptionScroll = require("src.ui.widgets").scrolling_text.draw(v40._descriptionScroll, tostring(fn375.id) .. ":" .. v60, unit12, unit13, v63, math.max(32, math.floor((v11.descMaxWidth or 120) + 0.5)), v11.descViewportHeightPx or 80, {
								font = love.graphics.getFont(),
								scale = v11.effectScale or 1,
								lineGapPx = v11.descLineGapPx or 2,
								bodyColor = v11.effectColor or {
									0.82,
									0.84,
									0.86,
									1
								},
								numberColor = ((ui.infoOverlay or {}).text or {}).numberColor or {
									1,
									0.839,
									0.353,
									1
								},
								assets = p4,
								typeCharsPerSec = ui.itemShop.typeCharsPerSec or 70,
								wrap = __slotWrapRichTextWithStatIcons,
								draw = __slotDrawRichTextWithStatIcons
							})

							if v11.effectFont and v64 then
								love.graphics.setFont(v64)
							end
						else
							v40._descriptionScroll = nil
						end
					end

					love.graphics.setColor(1, 1, 1, 1)
				end

				fn347 = fn347 + math.floor(v13 * v15 + unit3 + 0.5)
			end

			fn347 = fn347 + v19 - unit3

			for fn370 = 1, fn363 do
				fn375 = ui._itemShopHover.delete[fn370] or {
					u = 0,
					hard = false
				}
				ui._itemShopHover.delete[fn370] = fn375
				v39 = unit2 + -math.floor((v24.liftPx or 0) * (fn375.u or 0) + 0.5)
				v40 = math.floor(v13 * v15 + 0.5)
				v41 = math.floor(v14 * v15 + 0.5)
				unit4 = false

				if v28 ~= -9999 then
					v43 = math.max(0, math.floor((v24.insetEnterPx or 3) + 0.5))
					v44 = math.max(0, math.floor((v24.leaveExpandPx or 2) + 0.5))
					unit4 = fn375.hard and fn347 - v44 <= v28 and v28 < fn347 + v40 + v44 and v39 - v44 <= v29 and v29 < v39 + v41 + v44 or fn347 + v43 <= v28 and v28 < fn347 + v40 - v43 and v39 + v43 <= v29 and v29 < v39 + v41 - v43
				end

				fn375.hard = unit4
				fn375.u = (fn375.u or 0) + ((unit4 and 1 or 0) - (fn375.u or 0)) * 0.25
				v44 = unit2 - math.floor((v24.liftPx or 0) * (fn375.u or 0) + 0.5)

				if not ui._deleteMode then
					love.graphics.setColor(1, 1, 1, 1)
				else
					love.graphics.setColor(1, 1, 1, 1)
				end

				love.graphics.draw(v12, fn347, v44, 0, v15, v15)
				love.graphics.setColor(1, 1, 1, 1)

				if (fn375.u or 0) > 0.01 and getImageOutlineShader() then
					love.graphics.setShader(unit5)
					unit5:send("texelStep", {
						1 / (v13 * v15),
						1 / (v14 * v15)
					})
					unit5:send("outlineColor", {
						0.7568627450980392,
						0.23137254901960785,
						0.23137254901960785,
						1
					})
					unit5:send("threshold", v24.outlineThreshold ~= nil and v24.outlineThreshold or 0.5)
					unit5:send("radiusPx", fn344)
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(v12, fn347, v44, 0, v15, v15)
					love.graphics.setShader()
				end

				if p4 and p4.ui and p4.ui.itemDeleteIcon then
					unit5 = p4.ui.itemDeleteIcon
					unit6 = v11.iconScale or 1
					unit8 = nil

					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(unit5, v11.centerIcon and fn347 + math.floor((v13 * v15 - unit5:getWidth() * unit6) / 2 + (v11.iconOffsetX or 0) + 0.5) or fn347 + math.floor((v11.iconOffsetX or 4) + 0.5), v44 + math.floor((v11.iconOffsetY or 4) + 3 + 0.5), 0, unit6, unit6)
				end

				unit5 = v44 + math.floor((v11.priceOffsetY or 38) + 0.5)
				unit6 = love.graphics.getFont()

				if v11.priceFont then
					love.graphics.setFont(v11.priceFont)
				end

				love.graphics.setColor(unpack(v11.priceColor or {
					0.95,
					0.92,
					0.35,
					1
				}))

				unit8 = v11.priceScale or 1

				love.graphics.print("0", fn347 + math.floor((v13 * v15 - love.graphics.getFont():getWidth("0") * unit8) * 0.5 + (v11.priceOffsetX or 0) + 0.5), unit5, 0, unit8, unit8)

				if v11.priceFont and unit6 then
					love.graphics.setFont(unit6)
				end

				if not unit4 then
					fn375._descriptionScroll = nil
					fn375._typeStart = nil
				else
					unit5 = v16 + math.floor((v11.nameOffsetX or v13 * v15 + 8) + 0.5)
					unit6 = unit2 + math.floor((v11.nameOffsetY or 4) + 0.5)
					unit7 = love.graphics.getFont()

					if v11.nameFont then
						love.graphics.setFont(v11.nameFont)
					end

					love.graphics.setColor(unpack(v11.nameColor or {
						0.95,
						0.95,
						0.97,
						1
					}))
					M.drawItemBoardName(language.getText("delete_mode_name", _G.currentGameLang or "ko"), unit5, unit6, v11, v11.nameScale or 1)

					if v11.nameFont and unit7 then
						love.graphics.setFont(unit7)
					end

					unit10 = language.getText((upgrade.getItemRefundRate and upgrade.getItemRefundRate() or 0.5) >= 0.8 and "delete_mode_desc_upgraded" or "delete_mode_desc", _G.currentGameLang or "ko")
					unit11 = v16 + math.floor((v11.effectOffsetX or v13 * v15 + 8) + 0.5)
					v53 = unit2 + math.floor((v11.effectOffsetY or 18) + 0.5)
					v54 = love.graphics.getFont()

					if v11.effectFont then
						love.graphics.setFont(v11.effectFont)
					end

					fn375._descriptionScroll = require("src.ui.widgets").scrolling_text.draw(fn375._descriptionScroll, _G.currentGameLang or "ko", unit10, unit11, v53, math.max(32, math.floor((v11.descMaxWidth or 120) + 0.5)), v11.descViewportHeightPx or 80, {
						font = love.graphics.getFont(),
						scale = v11.effectScale or 1,
						lineGapPx = v11.descLineGapPx or 2,
						bodyColor = v11.effectColor or {
							0.82,
							0.84,
							0.86,
							1
						},
						numberColor = ((ui.infoOverlay or {}).text or {}).numberColor or {
							1,
							0.839,
							0.353,
							1
						},
						assets = p4,
						typeCharsPerSec = ui.itemShop.typeCharsPerSec or 70,
						wrap = __slotWrapRichTextWithStatIcons,
						draw = __slotDrawRichTextWithStatIcons
					})

					if v11.effectFont and v54 then
						love.graphics.setFont(v54)
					end
				end

				fn347 = fn347 + math.floor(v13 * v15 + unit3 + 0.5)
			end

			fn347 = fn347 + v20 - unit3

			for fn370 = 1, fn364 do
				fn375 = ui._itemShopHover.reroll[fn370] or {
					u = 0,
					hard = false
				}
				ui._itemShopHover.reroll[fn370] = fn375
				v39 = unit2 + -math.floor((v24.liftPx or 0) * (fn375.u or 0) + 0.5)
				v40 = math.floor(v13 * v15 + 0.5)
				v41 = math.floor(v14 * v15 + 0.5)
				unit4 = false

				if v28 ~= -9999 then
					v43 = math.max(0, math.floor((v24.insetEnterPx or 3) + 0.5))
					v44 = math.max(0, math.floor((v24.leaveExpandPx or 2) + 0.5))
					unit4 = not fn375.hard and fn347 + v43 <= v28 and v28 < fn347 + v40 - v43 and v39 + v43 <= v29 and v29 < v39 + v41 - v43 or fn347 - v44 <= v28 and v28 < fn347 + v40 + v44 and v39 - v44 <= v29 and v29 < v39 + v41 + v44
				end

				fn375.hard = unit4
				fn375.u = (fn375.u or 0) + ((unit4 and 1 or 0) - (fn375.u or 0)) * 0.25
				v44 = unit2 - math.floor((v24.liftPx or 0) * (fn375.u or 0) + 0.5)

				if ui._deleteMode then
					love.graphics.setColor(0.5, 0.5, 0.5, 1)
				else
					love.graphics.setColor(1, 1, 1, 1)
				end

				love.graphics.draw(v12, fn347, v44, 0, v15, v15)
				love.graphics.setColor(1, 1, 1, 1)

				if (fn375.u or 0) > 0.01 and getImageOutlineShader() then
					love.graphics.setShader(unit5)
					unit5:send("texelStep", {
						1 / (v13 * v15),
						1 / (v14 * v15)
					})

					unit7 = v24.outlineColor or {
						0.9294117647058824,
						0.9019607843137255,
						0.9529411764705882,
						1
					}

					if ui._deleteMode then
						unit7 = {
							unit6[1] * 0.5,
							unit6[2] * 0.5,
							unit6[3] * 0.5,
							unit6[4] or 1
						}
					end

					unit5:send("outlineColor", unit7)
					unit5:send("threshold", v24.outlineThreshold ~= nil and v24.outlineThreshold or 0.5)
					unit5:send("radiusPx", fn344)
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(v12, fn347, v44, 0, v15, v15)
					love.graphics.setShader()
				end

				if p4 and p4.ui and p4.ui.itemRerollIcon then
					unit8 = nil
					unit8 = v11.centerIcon and fn347 + math.floor((v13 * v15 - p4.ui.itemRerollIcon:getWidth() * (v11.iconScale or 1)) / 2 + (v11.iconOffsetX or 0) + 0.5) or fn347 + math.floor((v11.iconOffsetX or 4) + 0.5)
					unit9 = v44 + math.floor((v11.iconOffsetY or 4) + 3 + 0.5)

					if not ui._deleteMode then
						love.graphics.setColor(1, 1, 1, 1)
					else
						love.graphics.setColor(0.55, 0.55, 0.55, 1)
					end

					love.graphics.draw(unit5, unit8, unit9, 0, unit6, unit6)
				end

				M.drawShopRerollPrice(ui, v11, v13 * v15, fn347, v44, fn370)

				if Controller and Controller.badge and not ui._deleteMode then
					Controller.badge("reroll", v12, fn347, v44, v15, v15, {
						corner = "tr"
					})
				end

				if unit4 then
					unit5 = v16 + math.floor((v11.nameOffsetX or v13 * v15 + 8) + 0.5)
					unit6 = unit2 + math.floor((v11.nameOffsetY or 4) + 0.5)
					unit7 = love.graphics.getFont()

					if v11.nameFont then
						love.graphics.setFont(v11.nameFont)
					end

					love.graphics.setColor(unpack(v11.nameColor or {
						0.95,
						0.95,
						0.97,
						1
					}))
					M.drawItemBoardName(language.getText("reroll_name", _G.currentGameLang or "ko"), unit5, unit6, v11, v11.nameScale or 1)

					if v11.nameFont and unit7 then
						love.graphics.setFont(unit7)
					end

					unit8 = language.getText("reroll_desc", _G.currentGameLang or "ko")
					unit9 = v16 + math.floor((v11.effectOffsetX or v13 * v15 + 8) + 0.5)
					unit10 = unit2 + math.floor((v11.effectOffsetY or 18) + 0.5)
					unit11 = love.graphics.getFont()

					if v11.effectFont then
						love.graphics.setFont(v11.effectFont)
					end

					fn375._descriptionScroll = require("src.ui.widgets").scrolling_text.draw(fn375._descriptionScroll, _G.currentGameLang or "ko", unit8, unit9, unit10, math.max(32, math.floor((v11.descMaxWidth or 120) + 0.5)), v11.descViewportHeightPx or 80, {
						font = love.graphics.getFont(),
						scale = v11.effectScale or 1,
						lineGapPx = v11.descLineGapPx or 2,
						bodyColor = v11.effectColor or {
							0.82,
							0.84,
							0.86,
							1
						},
						numberColor = ((ui.infoOverlay or {}).text or {}).numberColor or {
							1,
							0.839,
							0.353,
							1
						},
						assets = p4,
						typeCharsPerSec = ui.itemShop.typeCharsPerSec or 70,
						wrap = __slotWrapRichTextWithStatIcons,
						draw = __slotDrawRichTextWithStatIcons
					})

					if v11.effectFont and unit11 then
						love.graphics.setFont(unit11)
					end
				else
					fn375._descriptionScroll = nil
					fn375._typeStart = nil
				end

				fn347 = fn347 + math.floor(v13 * v15 + unit3 + 0.5)
			end

			love.graphics.setColor(1, 1, 1, 1)
		end

		if not ui or not ui._shopMode or ui.pauseOverlayState and (ui.pauseOverlayState.settingsMode or ui.pauseOverlayState.active) or not ui._itemHoverDef or not p4 or not p4.ui or not p4.ui.itemSlot then
			if ui then
				ui._itemShopTypeState = nil
				ui._itemShopCDState = nil
			end
		else
			ui2 = ui.itemShop and ui.itemShop.slots or {}
			v12 = p4.ui.itemSlot
			v13 = v12:getWidth()
			v14 = v12:getHeight()
			v15 = ui2.scale or 1
			unit2 = math.floor((ui2.baseY or 170) + 0.5)
			unit3 = math.floor((ui2.baseX or 40) + 0.5)
			v19 = ui._itemHoverDef
			v20 = _G.currentGameLang or "ko"
			fn362 = ""
			fn363 = v19 and (v19.name or "") or ""

			if (ui.itemShop and ui.itemShop.itemLayout or {}).stripEnglishParen and fn363 ~= "" then
				fn363 = fn363:gsub("%s*%([^)]*%)", "")
			end

			if v19 then
				fn364 = v19.id and tostring(v19.id):match("^stone_(.+)$")
				fn362 = (fn364 or language.getItemName(v19.id, fn363, v20)) and language.getStoneName(fn364, fn363, v20)
			end

			fn363 = unit3 + math.floor((v11.nameOffsetX or v13 * v15 + 8) + 0.5)
			fn364 = unit2 + math.floor((v11.nameOffsetY or 4) + 0.5)
			v24 = love.graphics.getFont()

			if v11.nameFont then
				love.graphics.setFont(v11.nameFont)
			end

			love.graphics.setColor(unpack(v19 and v11.nameRarityColors and v11.nameRarityColors[v19.rarity] or v11.nameColor or {
				0.95,
				0.95,
				0.97,
				1
			}))
			M.drawItemBoardName(fn362, fn363, fn364, v11, v11.nameScale or 1)

			if v11.nameFont and v24 then
				love.graphics.setFont(v24)
			end

			fn364 = v19 and language.getItemEffect(v19.id, v19.level or 1, v19.effect or "", _G.currentGameLang or "ko") or ""

			if ui._itemPurchased and ui._itemHoverSource == "shop" then
				v24 = false

				if ui._itemHoverSlotIdx and ui._itemShopPurchased and ui._itemShopPurchased[v25] then
					v24 = true
				end

				fn344 = false

				for fn347, v31 in ipairs(ui._itemPurchased) do
					if v31.id == v19.id then
						fn344 = true
						v33 = v31.level or 1

						if not v24 then
							v33 = v33 + 1
						end

						if v33 > (v19.maxLevel or 5) then
							v33 = v34
						end

						fn364 = language.getItemEffect(v19.id, v33, v19.getEffectDescription and v19:getEffectDescription(v33) or fn364, fn363)

						break
					end
				end

				if not fn344 and v24 then
					fn364 = language.getItemEffect(v19.id, 1, v19.getEffectDescription and v19:getEffectDescription(1) or fn364, fn363)
				end
			end

			if (ui._itemShopTypeState or {}).key ~= table.concat({
				tostring(v19 and (v19.id or v19.key)),
				fn363,
				tostring(fn364),
				tostring(ui._itemHoverSource),
				tostring(ui._itemHoverSlotIdx)
			}, ":") then
				v24.key = v25
				v24.t0 = love.timer.getTime()
				v24._descriptionScroll = nil
			end

			ui._itemShopTypeState = v24
			v27 = love.timer.getTime()
			v29 = math.max(0, math.floor(math.max(0, v27 - (v24.t0 or v27)) * (ui and ui.itemShop and ui.itemShop.typeCharsPerSec or ui and ui.coreMessage and ui.coreMessage.typeCharsPerSec or 14) + 0.0001))
			fn347 = tostring(fn364)

			v31 = function(p1, p2)
				local v2, v3, v4
				if not rawget(_G, "utf8") then
					v3, v4 = pcall(require, "utf8")

					if v3 then
						v2 = v4
					end
				end

				if not v2 or not v2.offset then
					return p1:sub(1, p2)
				end

				if p2 <= 0 then
					return ""
				end

				if not v2.offset(p1, p2 + 1) then
					return p1
				else
					return p1:sub(1, v3 - 1)
				end
			end

			if not rawget(_G, "utf8") then
				v33, v34 = pcall(require, "utf8")

				if v33 then
					v32 = v34
				end
			end

			v33 = function(p1)
				return v32 and v32.len and v32.len(p1) or #p1
			end

			v34 = unit3 + math.floor((v11.effectOffsetX or v13 * v15 + 8) + 0.5)
			fn369 = unit2 + math.floor((v11.effectOffsetY or 18) + 0.5)
			fn370 = math.max(32, math.floor((v11.descMaxWidth or 120) + 0.5))
			fn375 = v11.descLineGapPx ~= nil and v11.descLineGapPx or 2
			v38 = v11.effectScale or 1
			v39 = love.graphics.getFont()

			if v11.effectFont then
				love.graphics.setFont(v11.effectFont)
			end

			v40 = love.graphics.getFont()

			if v19 and v19.id and type(v19.id) == "string" and v19.id:sub(1, 6) == "stone_" then
				v43 = require("src.game.stone")

				if v43.effectiveProbs(v43.get(v19.id:sub(7)) and v44.effect and v44.effect.type == "unit_spawn_probability" and v44.effect.probabilities or nil) then
					unit6 = constants and constants.unitGrades or {}
					unit7 = unit6.order or {
						"normal",
						"advanced",
						"rare",
						"legendary",
						"prism"
					}
					v48 = unit6.labels or {}
					unit8 = unit6.colors or {}
					unit9 = v38
					unit10 = ui.scale or 1
					unit11 = ui and ui.slotBookIcon and ui.slotBookIcon.tooltipRowGapPx or math.floor(4 * unit10 + 0.5)
					v53 = ui and ui.slotBookIcon and ui.slotBookIcon.tooltipIconGapPx or math.floor(12 * unit10 + 0.5)
					v54 = p4 and p4.ui and p4.ui.slotLock
					v55 = ui and ui.slotBookIcon and ui.slotBookIcon.tooltipLockScale or 1
					v56 = v54 and math.floor(v54:getWidth() * v55 + 0.5) or math.max(7, math.floor((v40 and v40:getHeight() or 8) * unit9 * 0.8 + 0.5))
					unit = v54 and math.floor(v54:getHeight() * v55 + 0.5) or math.max(8, math.floor((v40 and v40:getHeight() or 8) * unit9 * 0.9 + 0.5))
					v58 = 0
					v59 = {}

					for v63, v64 in ipairs(unit7) do
						v65 = tonumber(unit5[v64]) or 0
						v66 = v65 <= 0
						v67 = string.format("%.1f%%", v65 * 100)

						if v65 * 100 == math.floor(v65 * 100) then
							v67 = string.format("%d%%", v65 * 100)
						end

						if v58 < math.floor(v40:getWidth(language.getGradeLabel(v64, v48[v64] or language.getGradeLabel(v64, v64, "en") or v64, _G.currentGameLang or "ko")) * unit9 + 0.5) then
							v58 = v69
						end

						v59[#v59 + 1] = {
							key = v64,
							label = v68,
							pct = v67,
							locked = v66
						}
					end

					v60 = v40:getHeight()

					unit12 = function(p1, p2)
						local v2, v3, v4, v5, v6, v7, v8
						if v54 then
							love.graphics.setColor(1, 1, 1, 1)
							love.graphics.draw(v54, math.floor(p1 + 0.5), math.floor(p2 + 0.5), 0, v55, v55)

							return
						end

						v2 = v56
						v3 = unit
						v4 = math.max(5, math.floor(v2 * 0.86 + 0.5))
						v5 = math.max(4, math.floor(v3 * 0.52 + 0.5))
						v6 = math.floor(p1 + (v2 - v4) * 0.5 + 0.5)
						v7 = math.floor(p2 + v3 - v5 + 0.5)
						v8 = math.max(4, v4 - 2)

						love.graphics.setColor(0.48, 0.48, 0.48, 1)
						love.graphics.rectangle("line", math.floor(p1 + (v2 - v8) * 0.5 + 0.5), math.floor(p2 + 1 + 0.5), v8, math.max(3, math.floor(v3 * 0.45 + 0.5)), 2, 2)
						love.graphics.rectangle("fill", v6, v7, v4, v5)
						love.graphics.setColor(0.28, 0.28, 0.28, 1)
						love.graphics.rectangle("fill", v6 + math.floor(v4 * 0.5), v7 + 2, 1, math.max(1, v5 - 3))
					end

					unit13 = fn369
					v63 = v29

					for v67, v68 in ipairs(v59) do
						if v63 <= 0 then
							break
						end

						v70 = v33(v68.pct)
						v72 = v31(v68.label, math.min(v63, v33(v68.label)))
						v73 = unit8[v68.key] or {
							1,
							1,
							1,
							1
						}

						if v68.key == "prism" then
							v75 = (love.timer.getTime() or 0) * 0.5 % 1
							v76 = 2 * math.pi

							love.graphics.setColor(0.7 + 0.3 * math.cos(v76 * (v75 + 0)), 0.7 + 0.3 * math.cos(v76 * (v75 + 0.33)), 0.7 + 0.3 * math.cos(v76 * (v75 + 0.66)), 1)
						else
							love.graphics.setColor(v73[1] or 1, v73[2] or 1, v73[3] or 1, 1)
						end

						if not require("src.ui.effects").rarity_text.draw(v72, v34, unit13, v68.key, 1, unit9, unit9) then
							love.graphics.print(v72, v34, unit13, 0, unit9, unit9)
						end

						if v63 - v69 > 0 and v63 - 1 > 0 then
							if v68.locked then
								unit12(v34 + v58 + v53, unit13 + math.floor((v60 * unit9 - unit) * 0.5 + 0.5))
							else
								love.graphics.setColor(0.6, 1, 0.6, 1)
								love.graphics.print(v31(v68.pct, math.min(v63, v70)), v34 + v58 + v53, unit13, 0, unit9, unit9)
							end

							v63 = v63 - v70
						end

						if v63 > 0 then
							v63 = v63 - 1
						end

						unit13 = unit13 + math.floor(v60 * unit9 + unit11 + 0.5)
					end
				end
			else
				v24._descriptionScroll = require("src.ui.widgets").scrolling_text.draw(v24._descriptionScroll, tostring(v19.id) .. ":" .. fn363, fn347, v34, fn369, fn370, v11.descViewportHeightPx or 80, {
					font = v40,
					scale = v38,
					lineGapPx = fn375,
					bodyColor = v11.effectColor or {
						0.82,
						0.84,
						0.86,
						1
					},
					numberColor = ((ui.infoOverlay or {}).text or {}).numberColor or {
						1,
						0.839,
						0.353,
						1
					},
					assets = p4,
					typeCharsPerSec = fn344,
					wrap = __slotWrapRichTextWithStatIcons,
					draw = __slotDrawRichTextWithStatIcons
				})
			end

			if v11.effectFont and v39 then
				love.graphics.setFont(v39)
			end

			love.graphics.setColor(1, 1, 1, 1)
		end

		M.hitTestItemShopSlots = function(p1, p2, p3, p4)
			local v4, v5, v6, v7, v8, v10, v11, v12
			local v13, v14, v15, v16, v17, v18, v19, v20
			local v24, v25, v26, v27, v28, v29, v30
			if not p1 or not p1._shopMode or not p2 or not p2.ui or not p2.ui.itemSlot then
				return nil
			end

			if p1 and p1.pauseOverlayState and (p1.pauseOverlayState.settingsMode or p1.pauseOverlayState.active) then
				return nil
			end

			v4 = p1.itemShop and p1.itemShop.slots or {}
			v5 = p2.ui.itemSlot
			v6 = v5:getWidth()
			v7 = v5:getHeight()
			v8 = v4.scale or 1
			v11 = v4.baseX or 40
			v10 = math.floor((v4.baseY or 170) + 0.5)
			v11 = math.floor((v4.spacingPx or 15) + 0.5)
			v12 = math.floor((v4.deleteGapPx or 30) + 0.5)
			v13 = math.floor((v4.rerollGapPx or 40) + 0.5)
			v14 = math.max(1, math.floor(v4.countSell or 3))
			v15 = math.max(0, math.floor(v4.countDelete or 1))
			v16 = math.max(0, math.floor(v4.countReroll or 1))
			v17 = v4 and v4.hover or {
				liftPx = 4
			}
			v18 = math.floor(v11 + 0.5)
			v19 = math.floor(p3 + 0.5)
			v20 = math.floor(p4 + 0.5)

			for v24 = 1, v14 do
				v25 = v5

				if p1._itemOffers and v26[v24] and v27.rarity then
					if v27.rarity == "U" and p2.ui.itemSlotUncommon then
						v25 = p2.ui.itemSlotUncommon
					elseif v28 == "R" and p2.ui.itemSlotRare then
						v25 = p2.ui.itemSlotRare
					elseif v28 == "L" and p2.ui.itemSlotLegend then
						v25 = p2.ui.itemSlotLegend
					end
				end

				v26 = p1._itemShopHover and p1._itemShopHover.sell and p1._itemShopHover.sell[v24]
				v28 = v10 - math.floor((v17.liftPx or 0) * (v26 and v26.u or 0) + 0.5)
				v29 = math.floor((v25:getWidth() or v6) * v8 + 0.5)
				v30 = math.floor((v25:getHeight() or v7) * v8 + 0.5)

				if v18 <= v19 and v19 < v18 + v29 and v28 <= v20 and v20 < v28 + v30 then
					if p1._deleteMode then
						return nil
					end

					return {
						kind = "sell",
						index = v24
					}
				end

				v18 = v18 + math.floor(v6 * v8 + v11 + 0.5)
			end

			v18 = v18 + v12 - v11

			for v24 = 1, v15 do
				v25 = p1._itemShopHover and p1._itemShopHover.delete and p1._itemShopHover.delete[v24]
				v27 = v10 - math.floor((v17.liftPx or 0) * (v25 and v25.u or 0) + 0.5)
				v28 = math.floor(v6 * v8 + 0.5)
				v29 = math.floor(v7 * v8 + 0.5)

				if v18 <= v19 and v19 < v18 + v28 and v27 <= v20 and v20 < v27 + v29 then
					return {
						kind = "delete",
						index = v24
					}
				end

				v18 = v18 + math.floor(v6 * v8 + v11 + 0.5)
			end

			v18 = v18 + v13 - v11

			for v24 = 1, v16 do
				v25 = p1._itemShopHover and p1._itemShopHover.reroll and p1._itemShopHover.reroll[v24]
				v27 = v10 - math.floor((v17.liftPx or 0) * (v25 and v25.u or 0) + 0.5)
				v28 = math.floor(v6 * v8 + 0.5)
				v29 = math.floor(v7 * v8 + 0.5)

				if v18 <= v19 and v19 < v18 + v28 and v27 <= v20 and v20 < v27 + v29 then
					if p1._deleteMode then
						return nil
					end

					return {
						kind = "reroll",
						index = v24
					}
				end

				v18 = v18 + math.floor(v6 * v8 + v11 + 0.5)
			end

			return nil
		end

		ui2 = function()
			local v0, v1, unit, v4, v5, v6, v7, v8
			local v9, v10, v11, v13, v14, v15, v16, v17
			local v18, v19, v20, v21, v23, v24, v25, v26
			local v27, v28, v29, v30, v31, v32, v33, v34
			local v35, v39, v40
			if not ui or not ui.tooltip or not ui.tooltip.candidate then
				return
			end

			if not p3 or v0.mode == "battle" or not not v0.classSelect then
				return
			end

			if ui.tooltip.candidate.kind ~= "roster" or not v1.ref then
				return
			end

			if (v1.ref.rank or unit.star or 1) < 3 then
				return
			end

			v4 = promotion.getPromotionOptions(unit) or {}
			v5 = unit.subclassKey or unit.subclass or nil
			v6 = unit.subclassName or nil
			v7, v8 = nil
			v9 = _G.currentGameLang or "ko"

			if (unit.primarySkillDef or unit.skillDefs and unit.skillDefs[1]) and v10.name and (v10.description or v10.desc) then
				v7 = language.getSkillName(v10.id, v10.name, v9)
				v8 = language.getSkillDesc(v10.id, v10.description or v10.desc, v9)
			end

			if not v7 or not v8 or v7 == "" or v8 == "" then
				for v13, v14 in ipairs(v4) do
					v15 = v14.id
					v16 = v14.name
					v17 = v14.asset or v14.id

					if v5 and (v15 == v5 or v17 == v5) or v6 and (v16 == v6 or v15 == v6) then
						v18 = v14.skillId or v14.skillKey or v15
						v7 = language.getSkillName(v18, v14.skillName, v9)
						v8 = language.getSkillDesc(v18, v14.skillDesc, v9)

						break
					end
				end
			end

			if not v7 or not v8 then
				return
			end

			v10 = 0

			if ui and ui.infoOverlayState and ui.infoOverlayState.y then
				v10 = math.floor((ui.infoOverlayState.y or 0) + 0.5)
			end

			v11 = ui.infoOverlay and ui.infoOverlay.text or {}
			v16 = v11.y or ui.virtual.H * 0.22
			v16 = math.floor((v11.descOffsetX or 0) + 0.5)
			v17 = math.max(1, math.floor((v11.descWrapWidthPx or math.floor(v11.w or ui.virtual.W * 0.54)) + 0.5))
			v18 = v11.titleScale ~= nil and v11.titleScale or 1
			v19 = v11.bodyScale ~= nil and v11.bodyScale or 1
			v20 = v11.lineGapPx ~= nil and v11.lineGapPx or 2
			v21 = v11.lineSpacingMul ~= nil and v11.lineSpacingMul or 1.45
			v23 = v11.bodyColor or {
				1,
				1,
				1,
				1
			}
			v25 = v11.descOffsetY or 6

			v26 = function(p1, p2, p3, p4)
				p4 = p4 or 1

				return require("src.ui.widgets").text_wrap.wrap(p2, p3, function (p1)
					local v1, v2, v3
					p1 = tostring(p1 or "")

					if type(rawget(_G, "measureChineseMixedTextWidth")) == "function" then
						v2, v3 = pcall(v1, p1, p1)

						if v2 and type(v3) == "number" then
							return v3 * p4
						end
					end

					return p1:getWidth(p1) * p4
				end)
			end

			love.graphics.setFont(v11.titleFont or v11.font or ui.fontTitle or ui.font)
			love.graphics.setColor(v11.titleColor or {
				1,
				1,
				1,
				1
			})
			love.graphics.print(tostring(v7), math.floor((v11.x or ui.virtual.W * 0.28) + math.floor((v11.xOffsetPx or 0) + 0.5)), math.floor(v16) + v10 + (v11.titleOffsetY or 0), 0, v18, v18)
			love.graphics.setFont(v11.bodyFont or v11.font or ui.font)

			v29 = {}
			v31 = 1
			v35 = "([^\n]*)\n?"

			for v35 in tostring(v8):gmatch(v35) do
				if v35 == "" and v31 > #v30 then
					break
				end

				table.insert(v29, v35)

				v31 = v31 + #v35 + 1
			end

			if #v29 == 0 then
				table.insert(v29, v30)
			end

			v30 = {}

			for v34 = 1, #v29 do
				v39 = v17
				v40 = v19

				for v39, v40 in ipairs(v26(v28, v29[v34], v39, v40)) do
					table.insert(v30, v40)
				end

				if v34 < #v29 then
					table.insert(v30, "")
				end
			end

			love.graphics.setColor(v23)

			v31 = v14 + v24 + math.floor(v27:getHeight() * v18 + v25)
			v33 = math.max(0, math.floor(v28:getHeight() * v19 * (v21 - 1) + 0.5) + v20)
			v34 = v11.numberColor or {
				1,
				0.839,
				0.353,
				1
			}

			v35 = function(p1, p2, p3)
				local v3, v4, v5, v6, v7, v8, v9
				if p1 == "" then
					return
				end

				v3 = 1
				v4 = #p1

				while v3 <= v4 do
					v5, v6 = string.find(p1, "[%+%-]?%d[%d,%.]*", v3)

					if not v5 then
						v7 = p1:sub(v3)

						love.graphics.setColor(v23)
						love.graphics.print(v7, p2, p3, 0, v19, v19)

						p2 = p2 + math.floor(v28:getWidth(v7) * v19 + 0.5)

						break
					end

					if v3 < v5 then
						v7 = p1:sub(v3, v5 - 1)

						love.graphics.setColor(v23)
						love.graphics.print(v7, p2, p3, 0, v19, v19)

						p2 = p2 + math.floor(v28:getWidth(v7) * v19 + 0.5)
					end

					v7 = v6

					if p1:sub(v7 + 1, v7 + 1) == "%" or v8 == "x" or v8 == "X" then
						v7 = v7 + 1
					end

					v9 = p1:sub(v5, v7)

					love.graphics.setColor(v34)
					love.graphics.print(v9, p2, p3, 0, v19, v19)

					p2 = p2 + math.floor(v28:getWidth(v9) * v19 + 0.5)
					v3 = v7 + 1
				end
			end

			for v39 = 1, #v30 do
				if v30[v39] ~= "" then
					v35(v40, v13 + v16, v31)
				end

				v31 = v31 + math.floor(v32 + v33)
			end

			love.graphics.setColor(1, 1, 1, 1)
		end

		love.graphics.setColor(ui.colors.text)
		love.graphics.setFont(ui.fontTitle)

		v11 = ui.fontTitleScale or 1
		v12 = math.floor(p2.y + 8 + 0.5)
		v13 = math.floor(10 * ui.scale)
		v14 = p2.x + v13
		v15 = p2.y + v13 + math.floor(22 * ui.scale)
		v16 = p2.w - v13 * 2
		unit2 = p2.h - v13 * 2 - math.floor(22 * ui.scale)
		unit3 = v15 + math.floor(unit2 * 0.6)
		v19 = v15 + math.floor(unit2 * 0.92)
		v20 = ui.battle and ui.battle.shadow or {}

		fn362 = function(p1)
			return getUnitShadowSize(p1, v20)
		end

		fn363 = function(p1, p2, p3, p4, p5, p6)
			return shadowParams(p1, p2, p3, p4, p5, p6, v20)
		end

		fn364 = function(p1, p2, p3)
			return drawSubclassMark(p1, p2, p3)
		end

		v24 = function(p1, p2, p3)
			return drawShieldBar(p1, p2, p3)
		end

		v25 = function(p1, p2, p3, p4, p5)
			return drawBlendRect(p1, p2, p3, p4, p5)
		end

		fn344 = function(p1, p2, p3, p4)
			return drawRectBar(p1, p2, p3, p4)
		end

		v27 = barHeight
		v28 = barWidth
		v29 = barInset
		fn347 = ui.battle and ui.battle.hpbarGap or 5
		v31 = p3.mode or "spin"

		if p5 == nil and p3 then
			v32 = p3.mode == "spin" or p3.mode == "prep" or p3.mode == "battle"
		end

		M.drawJudgementWavesLeftHud(ui, p3, p4, v32)
		M.drawSandboxHammerRainRegions(ui, p2, p3)
		M.drawSandboxDarkLordGroundRegions(ui, p2, p3)
		M.drawSandboxStage6BlockedRect(ui, p2, p3)
		M.drawSandboxAttackRange(ui, p2, p3)
		M.drawSandboxControls(ui, p2, p3)
		love.graphics.setScissor(math.floor(p2.x + 0.5), math.floor(p2.y + 0.5), math.floor(p2.w + 0.5), math.floor(p2.h + 0.5))

		if p3 and p3.sandboxMode == true then
			love.graphics.setFont(require("src.data.font_resolver").developerFont(ui.font or love.graphics.getFont()))

			v34 = math.floor(70 * ui.scale)
			fn370 = math.floor(6 * ui.scale)
			v39 = p2.y + p2.h - math.floor(22 * ui.scale) - math.floor(6 * ui.scale) + math.floor(2 * ui.scale)
			unit6 = p2.x + p2.w - math.floor(10 * ui.scale) - v34 - (v34 + fn370) - (v34 + fn370) - (v34 + fn370) - fn370 - (v34 * 3 + fn370 * 2)

			unit7 = function(p1, p2, p3)
				love.graphics.setColor(p3[1], p3[2], p3[3], 0.9)
				love.graphics.rectangle("fill", p1, v39, v34, fn369, 4, 4)
				love.graphics.setColor(1, 1, 1, 0.9)
				love.graphics.setLineWidth(1)
				love.graphics.rectangle("line", p1, v39, v34, fn369, 4, 4)
				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.print(p2, math.floor(p1 + (v34 - v33:getWidth(p2)) / 2 + 0.5), math.floor(v39 + (fn369 - v33:getHeight()) / 2 + 0.5))
			end

			v48 = unit6
			unit9 = unit6 + v34 + fn370 + v34 + fn370

			if #(p3.getSandboxEnemyKinds and p3:getSandboxEnemyKinds() or p3.sandboxEnemyKinds or {
				"Goblin"
			}) == 0 then
				unit10 = {
					"Goblin"
				}
			end

			v54 = M.sandboxEnemyLabel(p3, unit10[((p3.sandboxEnemyIndex or 1) - 1) % #unit10 + 1])
			v55 = v33

			love.graphics.setColor(1, 1, 1, 0.95)
			love.graphics.print(v54, math.floor(unit8 + (v34 - v55:getWidth(v54)) / 2 + 0.5), math.floor(v39 - v55:getHeight() - math.floor(6 * ui.scale) + 0.5))
			love.graphics.setColor(1, 1, 1, 1)
			unit7(v48, "<", {
				0.35,
				0.35,
				0.4
			})
			unit7(unit8, M.sandboxText("sandbox_spawn"), {
				0.3,
				0.55,
				0.3
			})
			unit7(unit9, ">", {
				0.35,
				0.35,
				0.4
			})
			love.graphics.setFont(v32)
		end

		if p3 and v32.mode == "battle" and v32.wave and v32.wave.active == true and (tonumber(v32.wave.id or 0) or 0) > 0 then
			if (ui._waveStartLabel or {}).waveId ~= v33 then
				v34.waveId = v33
				v34.startT = love.timer.getTime()
			end

			ui._waveStartLabel = v34

			if v34.startT ~= nil and (ui and ui.waveLabel and ui.waveLabel.hideAfterSec or ui and ui.waveCounter and ui.waveCounter.hideAfterSec or 5) > love.timer.getTime() - v34.startT and require("src.ui.effects").wave_banner.draw(ui, p2, v32, p4, v33, fn370 - v34.startT, fn369, nil, true) then
				fn375 = false
			end

			if fn375 then
				v39 = string.format(language.getText("wave_label_fmt", _G.currentGameLang or "ko"), v33)

				if (ui.waveLabel or {}).font or ui.fontTitle or ui.font or love.graphics.getFont() then
					love.graphics.setFont(v41)
				end

				unit4 = v40.integerScale == false and (v40.scale or 1) or math.floor((v40.scale or 1) + 0.5)
				v43 = math.floor(10 * ui.scale)
				v44 = p2.x + v43
				unit5 = p2.y + v43 + math.floor(22 * ui.scale)
				unit6 = p2.w - v43 * 2
				unit7 = p2.h - v43 * 2 - math.floor(22 * ui.scale)
				v48 = v41 and v41:getWidth(v39) or 0

				if type(rawget(_G, "measureChineseMixedTextWidth")) == "function" then
					unit9, unit10 = pcall(unit8, v39, v41)

					if unit9 and type(unit10) == "number" then
						v48 = unit10
					end
				end

				unit9 = v48 * unit4
				v54 = math.floor(math.floor(v44 + unit6 / 2 + 0.5) - unit9 / 2 + 0.5)
				v55 = math.floor(math.floor(unit5 + unit7 * 0.18 + 0.5) - (v41 and v41:getHeight() or 0) * unit4 / 2 + 0.5)
				v56 = math.floor((v40.offsetX or 0) + 0.5)
				unit = math.floor((v40.offsetY or 0) + 0.5)
				v64 = v40.padX ~= nil and v40.padX or math.floor(8 * ui.scale)
				v65 = v40.padY ~= nil and v40.padY or math.floor(4 * ui.scale)
				v66 = v40.cornerRadiusPx or ui.tooltip and ui.tooltip.cornerRadiusPx or 6

				love.graphics.setColor(0, 0, 0, 0.55)
				love.graphics.rectangle("fill", v54 + v56 + math.floor((v40.bgOffsetX or 0) + 0.5) - v64, v55 + unit + math.floor((v40.bgOffsetY or 0) + 0.5) - v65, unit9 + v64 * 2, unit10 + v65 * 2, v66, v66)
				love.graphics.setColor(1, 1, 1, 0.95)
				love.graphics.print(v39, v54 + v56 + math.floor((v40.textOffsetX or 0) + 0.5), v55 + unit + math.floor((v40.textOffsetY or 0) + 0.5), 0, unit4, unit4)
				love.graphics.setColor(1, 1, 1, 1)
			end
		end

		if v31 == "spin" then
			v32 = 32
			v33 = nil
			v33 = (not ui.battle or not ui.battle.allySize32 or ui.battle.allySize32 <= 0 or math.max(v32, math.floor(ui.battle.allySize32 / v32) * v32)) and v32 * math.max(1, math.ceil(math.floor(math.min(v16, unit2) * 0.12 * (ui.battle and ui.battle.rosterScale or 1)) / v32))
			v34 = __slotBeginBattleDrawScratch(p3)

			fn369 = function(p1, p2, p3, p4, p5, p6, p7, p8)
				return p5 < p1 + p3 and p1 < p5 + p7 and p6 < p2 + p4 and p2 < p6 + p8
			end

			fn370 = function(p1, p2, unit)
				if p1 == "Joker" or p1 == "J" then
					if unit and unit.subclassKey and p4 and p4.units and p4.units[unit.subclassKey] then
						return p4.units[unit.subclassKey]
					end

					if unit and unit.subclassName and p4 and p4.units and p4.units[unit.subclassName] then
						return p4.units[unit.subclassName]
					end

					if unit and unit.subclass and p4 and p4.units and p4.units[unit.subclass] then
						return p4.units[unit.subclass]
					end

					if (tonumber(p2 or 1) or 1) >= 3 and p4 and p4.units and p4.units.Illusionist then
						return p4.units.Illusionist
					end

					if (tonumber(p2 or 1) or 1) >= 2 and p4 and p4.units and p4.units.Trickster then
						return p4.units.Trickster
					end

					return p4 and p4.units and (p4.units.Jester or p4.units.Joker or p4.units.J)
				elseif p1 == "W" then
					return p4 and p4.units and p4.units.MiniSwordMan
				elseif p1 == "A" then
					return p4 and p4.units and p4.units.MiniArcherMan
				elseif p1 == "S" then
					return miniUnitSprite(p4, p1, p2, unit and (unit.subclassKey or unit.subclassName or unit.subclass), unit and unit.grade)
				elseif p1 == "H" then
					return miniUnitSprite(p4, p1, p2, unit and (unit.subclassKey or unit.subclassName or unit.subclass), unit and unit.grade)
				elseif type(p1) == "string" and p1:find("ENEMY_") then
					return miniUnitSprite(p4, p1)
				end

				return nil
			end

			fn375 = function(unit, p2, p3, p4, p5, p6, p7)
				local v7
				if not unit or not unit.bounds then
					return p4, p5 - (p7 or 0), (unit and unit.frameW or v33) * p6, (unit and unit.frameH or v33) * p6
				end

				if not (unit.bounds[p2] and unit.bounds[p2][p3]) then
					return p4, p5 - (p7 or 0), unit.frameW * p6, unit.frameH * p6
				end

				return p4 + math.floor(v7.x * p6 + 0.5), p5 - (p7 or 0) + math.floor(v7.y * p6 + 0.5), math.max(1, math.floor(v7.w * p6 + 0.5)), math.max(1, math.floor(v7.h * p6 + 0.5))
			end

			v38 = function(unit, p2, p3, p4, p5, p6)
				local v6, v7, v8, v9, v10, v11, v12, v16
				local unit2, v18, v19, v20, v21, v22, v25, v26
				local v27, v28
				if p3 and p3.classSelect then
					return false
				end

				if p3 and p3.gameOver then
					return false
				end

				if ui and ui._coreSelect and ui._coreSelect.active then
					return false
				end

				if p3 and p3.imprintModal and p3.imprintModal.active then
					return false
				end

				if not p3 or not p3.absorbMode then
					return false
				end

				if not unit or not unit._held then
					return false
				end

				if not p3 or not p3.rosterUnits or not p3.rosterSymbols then
					return false
				end

				if unit and unit.isShadowMinion then
					return false
				end

				v8 = p2
				v7 = unit.anim and unit.anim.name or "idle"
				v8 = unit.anim and unit.anim.frame or 1

				if fn370(v8, unit.rank or unit.star, unit) and v6.animations and v6.animations[v7] then
					v9 = v6.animations[v7].frames or 1

					if v8 < 1 then
						v8 = 1
					elseif v9 < v8 then
						v8 = v9
					end
				end

				v16 = p5
				unit2 = p6
				v9, v10, v11, v12 = fn375(v6, v7, v8, p3, p4, v16, unit2)

				for v16, unit2 in ipairs(p3.rosterUnits) do
					if unit2 and unit2 ~= unit and unit2.x and unit2.y and not unit2.isShadowMinion then
						v21 = p3.rosterSymbols[v16]
						v20 = unit2.anim and unit2.anim.name or "idle"
						v21 = unit2.anim and unit2.anim.frame or 1

						if fn370(v21, unit2.rank or unit2.star, unit2) and v19.animations and v19.animations[v20] then
							v22 = v19.animations[v20].frames or 1

							if v21 < 1 then
								v21 = 1
							elseif v22 < v21 then
								v21 = v22
							end
						end

						v25, v26, v27, v28 = fn375(v19, v20, v21, math.floor(unit2.x - v33 / 2), math.floor(unit2.y - v33 / 2), v33 / (v19 and v19.frameW or v32), 0)

						if fn369(v9, v10, v11, v12, v25, v26, v27, v28) then
							if not p3.areRosterSpritesTouching then
								return true
							elseif p3:areRosterSpritesTouching(unit, p2, unit2, v18) then
								return true
							end
						end
					end
				end

				return false
			end

			v39 = 0
			v40 = ipairs
			unit4 = p3.rosterSymbols or {}

			for v43, v44 in v40(unit4) do
				unit6, unit7 = nil

				if p3.rosterUnits and p3.rosterUnits[v43] then
					unit7 = unit5.y
					unit6 = unit5.x
				end

				if not unit6 or not unit7 then
					unit6 = v14 + math.floor(v16 * 0.12)
					unit7 = math.floor(unit3 + (v19 - unit3) * 0.5)
				end

				if not unit5 or not unit5.spawnHold then
					__slotPushRosterDrawEntry(p3, v34, v39 + 1, unit7 or unit3, unit6 or v14, v44, unit5, v43)
				end
			end

			if require("src.game.combat").guardian_golem.preparation(p3, 0, p2) then
				__slotPushRosterDrawEntry(p3, v34, v39 + 1, v40.y, v40.x, v40.sym, v40, nil)
			end

			if #v34 > 1 then
				table.sort(v34, __slotRosterDrawDepthLess)
			end

			require("src.ui.effects").wooden_watchtower.prioritizeRider(p3, v34)

			if v5 or v6 then
				__slotClearBattleDrawScratch(v34)
			end

			v44 = v34
			unit5 = v33

			__slotUpdateStage4PuddleSinkRoster(p3, p2, v44, unit5)
			;(function ()
				local v3, v4, v5, v6, v7, unit, v9, v10
				local v11, v12, v13, unit2, v15, v16, spriteAnchor, v18
				local v19, v20, v21, v23, v24, v25, v26
				for v3, v4 in ipairs(v34) do
					v5 = v4.x
					v6 = v4.y
					v7 = v4.sym

					if v4.ru and unit.promoteVis and unit.promoteVis.prevX and unit.promoteVis.prevY then
						v5 = unit.promoteVis.prevX
						v6 = unit.promoteVis.prevY
					end

					v9 = math.floor(v5 - v33 / 2)
					v10 = math.floor(v6 - v33 / 2)
					v11 = 1
					v12 = unit and unit.lift and unit.lift.shadowScaleMul or 1
					v13 = unit and unit.lift and unit.lift.shadowAlphaMul or 1
					unit2 = nil

					if (v7 ~= "W" or (unit and unit.promoteVis and (unit.promoteVis.t or 0) < (unit.promoteVis.hold or 0.45) or (unit and unit.subclass and p4.units[unit.subclass] or miniUnitSprite(p4, v7, unit and unit.rank)) and p4.units[unit.subclass]) and (unit.promoteVis.prevSubclass and p4.units[unit.promoteVis.prevSubclass] or miniUnitSprite(p4, v7, unit and (unit.promoteVis.prevRank or unit.rank))) and p4.units[unit.promoteVis.prevSubclass]) and (v7 ~= "A" or (not unit or not unit.promoteVis or (unit.promoteVis.t or 0) >= (unit.promoteVis.hold or 0.45) or (not unit.promoteVis.prevSubclassKey or not p4.units[unit.promoteVis.prevSubclassKey] or p4.units[unit.promoteVis.prevSubclassKey]) and (not unit.promoteVis.prevSubclassName or not p4.units[unit.promoteVis.prevSubclassName] or p4.units[unit.promoteVis.prevSubclassName]) and (not unit.promoteVis.prevSubclass or not p4.units[unit.promoteVis.prevSubclass] or p4.units[unit.promoteVis.prevSubclass]) and miniUnitSprite(p4, "A", unit and (unit.promoteVis.prevRank or unit.rank))) and (not unit or not unit.subclassKey or not p4.units[unit.subclassKey] or p4.units[unit.subclassKey]) and (not unit or not unit.subclassName or not p4.units[unit.subclassName] or p4.units[unit.subclassName]) and miniUnitSprite(p4, "A", unit and unit.rank)) and (v7 ~= "S" or (unit and unit.promoteVis and (unit.promoteVis.t or 0) < (unit.promoteVis.hold or 0.45) or (not unit or not unit.subclassKey or not p4.units[unit.subclassKey] or p4.units[unit.subclassKey]) and (not unit or not unit.subclassName or not p4.units[unit.subclassName] or p4.units[unit.subclassName]) and (not unit or not unit.subclass or not p4.units[unit.subclass] or p4.units[unit.subclass]) and miniUnitSprite(p4, "S", unit and unit.rank)) and (not unit.promoteVis.prevSubclassKey or not p4.units[unit.promoteVis.prevSubclassKey] or p4.units[unit.promoteVis.prevSubclassKey]) and (not unit.promoteVis.prevSubclassName or not p4.units[unit.promoteVis.prevSubclassName] or p4.units[unit.promoteVis.prevSubclassName]) and (not unit.promoteVis.prevSubclass or not p4.units[unit.promoteVis.prevSubclass] or p4.units[unit.promoteVis.prevSubclass]) and miniUnitSprite(p4, "S", unit and (unit.promoteVis.prevRank or unit.rank))) and (v7 ~= "M" or (not unit or not unit.promoteVis or (unit.promoteVis.t or 0) >= (unit.promoteVis.hold or 0.45) or (not unit.promoteVis.prevSubclassKey or not p4.units[unit.promoteVis.prevSubclassKey] or p4.units[unit.promoteVis.prevSubclassKey]) and (not unit.promoteVis.prevSubclassName or not p4.units[unit.promoteVis.prevSubclassName] or p4.units[unit.promoteVis.prevSubclassName]) and (not unit.promoteVis.prevSubclass or not p4.units[unit.promoteVis.prevSubclass] or p4.units[unit.promoteVis.prevSubclass]) and miniUnitSprite(p4, "M", unit and (unit.promoteVis.prevRank or unit.rank))) and (not unit or not unit.subclassKey or not p4.units[unit.subclassKey] or p4.units[unit.subclassKey]) and (not unit or not unit.subclassName or not p4.units[unit.subclassName] or p4.units[unit.subclassName]) and (not unit or not unit.subclass or not p4.units[unit.subclass] or p4.units[unit.subclass]) and miniUnitSprite(p4, "M", unit and unit.rank)) and (v7 ~= "H" or (not unit or not unit.subclassKey or not p4.units[unit.subclassKey] or p4.units[unit.subclassKey]) and (not unit or not unit.subclassName or not p4.units[unit.subclassName] or p4.units[unit.subclassName]) and (not unit or not unit.subclass or not p4.units[unit.subclass] or p4.units[unit.subclass]) and miniUnitSprite(p4, "H", unit and unit.rank)) and (v7 ~= "D" or (unit and unit.promoteVis and (unit.promoteVis.t or 0) < (unit.promoteVis.hold or 0.45) or (unit and unit.subclass and p4.units[unit.subclass] or miniUnitSprite(p4, "D", unit and unit.rank, unit and unit.subclass, unit and unit.grade)) and p4.units[unit.subclass]) and (unit.promoteVis.prevSubclass and p4.units[unit.promoteVis.prevSubclass] or miniUnitSprite(p4, "D", unit and (unit.promoteVis.prevRank or unit.rank), unit and unit.subclass, unit and unit.grade)) and p4.units[unit.promoteVis.prevSubclass]) and (not unit or not unit.promoteVis or (unit.promoteVis.t or 0) >= (unit.promoteVis.hold or 0.45) or miniUnitSprite(p4, v7, unit.promoteVis.prevRank or unit.rank, unit.promoteVis.prevSubclassKey or unit.promoteVis.prevSubclassName or unit.promoteVis.prevSubclass, unit.grade)) and miniUnitSprite(p4, v7, unit and unit.rank, unit and (unit.subclassKey or unit.subclassName or unit.subclass), unit and unit.grade) and unit2.frameW then
						v15 = nil
						v16 = v9

						if type(v7) == "string" and v7:find("ENEMY_") then
							spriteAnchor = require("src.ui.widgets").sprite_anchor.enemyScale(v33)
							v19 = unit2.frameW * spriteAnchor
							v16 = v9 + math.floor((v33 - v19) / 2 + 0.5) + -math.floor((unit2.frameW * spriteAnchor * v11 - v19) / 2 + 0.5)
						elseif require("src.ui.widgets").sprite_anchor.quantized(v7, unit2) then
							spriteAnchor = v33 / (unit2.frameW > 0 and unit2.frameW or 32)
							v18 = nil
							v18 = ((not unit2.frameW or unit2.frameW < 48) and (not unit2.frameH or unit2.frameH < 48) or math.max(1, math.ceil(spriteAnchor - 1e-06))) and math.max(1, math.floor(spriteAnchor + 0.5))
							v21 = unit2.frameW * v18
							v16 = v9 + math.floor((v33 - v21) / 2 + 0.5) + -math.floor((unit2.frameW * (v18 or 1) * v11 - v21) / 2 + 0.5)
						else
							v16 = v9 + -math.floor(v33 * (v11 - 1) / 2 + 0.5) + math.floor((v33 - unit2.frameW * (getUniformSpriteAnchor(v33, unit2) or 1) * v11) / 2 + 0.5)

							if unit2.pixelScaleBase then
								v16 = v9 + v20
							end
						end

						v18 = v16 + unit2.frameW * (v15 or 1) * v11 * 0.5

						if unit2.shadowFromIdleFoot then
							v18 = v18 + require("src.ui.widgets").sprite_anchor.footOffsetX(unit2, spriteAnchor, unit and unit.facing)
						end

						v19 = ui.battle and ui.battle.shadow and ui.battle.shadow.yOffsetPx or 0
						v20, v21 = fn362(unit2)
						v23 = clamp((ui.battle and ui.battle.shadow and ui.battle.shadow.strength or 0.9) * v13, 0, 1) * __slotStage4PuddleShadowAlpha(unit)
						v24 = math.abs(spriteAnchor) * v12
						v25 = v10 + v33 - 1 + 1
						v26 = v7 == "H" and ui.battle and ui.battle.shadow and ui.battle.shadow.cavalryOffsetXPx or 0

						if unit and unit.facing == -1 then
							v26 = -v26
						end

						if not require("src.ui.effects").wooden_watchtower.ownsShadow(p3, unit) then
							shadow.draw(v18 + v26, v25 + v19, v20, v21, v24, v23, nil, unit2.shadowPower)
						end

						require("src.ui.effects").awakening_burst.drawGround(p3, unit, v18 + v26, v25 + v19, v24, v20, v21)
					end
				end
			end)()
			require("src.ui.effects").unit_spawn.drawDescentBeam()

			for v44, unit5 in ipairs(v34) do
				require("src.ui.effects").roster_sprite.step(p3, unit5, p2)

				unit6 = unit5.x
				unit7 = unit5.y
				v48 = unit5.sym

				if unit5.ru and unit8.promoteVis and unit8.promoteVis.prevX and unit8.promoteVis.prevY then
					unit6 = unit8.promoteVis.prevX
					unit7 = unit8.promoteVis.prevY
				end

				unit9 = math.floor(unit6 - v33 / 2)
				unit10 = math.floor(unit7 - v33 / 2)

				__slotBeginStage4PuddleSprite(unit8, p2, v33)

				unit11 = false
				v53 = 1
				v54 = "idle"

				if unit8 and unit8.anim then
					v53 = unit8.anim.frame or 1
				end

				v55 = 1
				v56 = 0
				unit = 0
				v58 = false
				v59 = ui and ui.battle and ui.battle.absorbJitter or {}
				v60 = v59.axis or "x"
				unit12 = math.max(0, math.floor((v59.ampPx or 1) + 0))
				unit13 = v59.peakThreshold or 0.94

				if unit8 and unit8.absorbPulse and not unit8.absorbPulse.steady and unit13 < math.abs(math.sin(math.pi * (unit8.absorbPulse.beats or 1) * clamp(math.max(0, math.min(1, (unit8.absorbPulse.t or 0) / (unit8.absorbPulse.dur or 0.5))), 0, 1))) and unit12 > 0 then
					v67 = math.floor((unit8.absorbPulse.t or 0) * 60) % 2 == 0 and 1 or -1

					if v60 == "y" then
						unit = v67 * unit12
						v56 = 0
					elseif v60 == "xy" then
						unit = 0
						v56 = v67 * unit12
					else
						unit = 0
						v56 = v67 * unit12
					end

					v58 = true
				end

				if not v58 and unit8 and not unit8.absorbPulse and unit8.absorbFlash and unit8.absorbFlash.mode == "promote" and math.max(0, math.floor((v59.flashAmpPx or 0) + 0)) > 0 then
					v64 = clamp((unit8.absorbFlash.t or 0) / (unit8.absorbFlash.dur or 0.5), 0, 1)
					v65 = 0.4
					v66 = 0.6

					if v59.flashWindow and v59.flashWindow[1] and v59.flashWindow[2] then
						v66 = v59.flashWindow[2]
						v65 = v59.flashWindow[1]
					end

					v67 = 1 - math.abs((v64 - 0.5) * 2)
					v68 = v59.flashTriThreshold or 0.9

					if v65 < v64 and v64 < v66 and v68 < v67 then
						v70 = math.floor((unit8.absorbFlash.t or 0) * 60) % 2 == 0 and 1 or -1

						if v60 == "y" then
							unit = v70 * v63
							v56 = 0
						elseif v60 == "xy" then
							unit = 0
							v56 = v70 * v63
						else
							unit = 0
							v56 = v70 * v63
						end
					end
				end

				v58 = (unit8 and unit8.lift and unit8.lift.offset and math.floor(unit8.lift.offset + 0.5) or 0) + (unit8 and unit8._watchtowerSeatLift or 0)
				v59 = unit8 and unit8.lift and unit8.lift.shadowScaleMul or 1
				v60 = unit8 and unit8.lift and unit8.lift.shadowAlphaMul or 1

				if v48 == "W" and p4 and p4.units and (p4.units.MiniSwordMan or p4.units.MiniSwordMan02 or p4.units.MiniSwordMan03) then
					unit12 = nil
					unit12 = (not unit8 or not unit8.promoteVis or (unit8.promoteVis.t or 0) >= (unit8.promoteVis.hold or 0.45) or (not unit8.promoteVis.prevSubclass or not p4.units[unit8.promoteVis.prevSubclass] or p4.units[unit8.promoteVis.prevSubclass]) and miniUnitSprite(p4, v48, unit8.promoteVis.prevRank or unit8 and unit8.rank)) and (unit8 and unit8.subclass and p4.units[unit8.subclass] or miniUnitSprite(p4, v48, unit8 and unit8.rank, unit8 and (unit8.subclassKey or unit8.subclassName), unit8 and unit8.grade)) and p4.units[unit8.subclass]

					if unit12.quads[v54] and unit12.quads[v54][math.max(1, math.min(v53, (unit12.animations[v54] or unit12.animations.idle).frames))] then
						v65, v66 = getUniformSpriteAnchor(v33, unit12)
						v67 = v65 * v55
						v68 = v66 * v55
						v71 = nil
						v71 = (unit13 or getUnitSubclass(unit8, unit12, p4)) and p4 and p4.units and p4.units["마그누스"] and unit12 == p4.units["마그누스"]
						v75 = unit9 + -math.floor(v33 * (v55 - 1) / 2 + 0.5) + v56 + math.floor((v33 - unit12.frameW * v67) / 2 + 0.5) - (v71 and idleCenterOffsetX(unit12, v67) or 0)
						v76 = unit10 + -math.floor(v33 * (v55 - 1) / 2 + 0.5) - v58 + unit

						if v71 then
							v77 = unit10 + v33

							if getUnitBounds(unit12, v68) then
								v76 = math.floor(v77 - unit14 + 0.5) - v58 + unit
							end

							v79, v80 = getMagnusSpriteOffset(ui, math.abs(v67))
							v75 = v75 + v79
							v76 = v76 + v80
						end

						v77 = v75 + unit12.frameW * v67 * 0.5
						unit14 = v76 + unit12.frameH * v68 * 0.5

						if not unit8 then
							love.graphics.setColor(1, 1, 1, 1)
						else
							v79, v80, v81, v82 = spawnVfxProgress(unit8)

							emptyDraw(unit8, v33, v80, v81, v82, v77, unit14)
							love.graphics.setColor(1, 1, 1, v79)
						end

						drawLanceExtension(ui, unit8, unit12.image, v64, v75, v76, v67, v68)
						drawCustomImage(ui, unit8, unit12.image, v64, v75, v76, v67, v68, 0, 0.55, ui.battlefield)
						drawTimelessEffect(ui, unit8, unit12.image, v64, v75, v76, v67, v68)
						drawLegendarySpriteEffects(ui, unit8, unit12.image, v64, v75, v76, v67, v68)
						love.graphics.setColor(1, 1, 1, 1)

						if (unit8 and unit8.jackpot5th) == true and unit12 and unit12.image and v64 then
							v80 = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}

							if (v80.alpha ~= nil and v80.alpha or 0.32) > 0 and getPrismFoilShader() or nil then
								love.graphics.setShader(v82)

								v83 = (v80.angleDeg or 20) * math.pi / 180
								v86 = v80.cycleSec or 4

								v82:send("u_time", getPhasedSweepTime(love.timer.getTime(), unit8, v86))
								v82:send("u_alpha", v81)
								v82:send("u_dir", {
									math.cos(v83),
									math.sin(v83)
								})
								v82:send("u_cycle", v86)
								v82:send("u_scale", v80.scale or 2.5)

								v87 = v80.grain or {}
								v88 = v80.film or {}

								v82:send("u_grainScale", v87.scale or 3)
								v82:send("u_grainAmp", v87.amp or 0.2)
								v82:send("u_filmFreq", v88.freq or 2)
								v82:send("u_filmAmp", v88.amp or 0.25)
								v82:send("u_specular", v80.specular or 0.35)
								v82:send("u_fresnelPow", v80.fresnelPow or 2.5)
								v82:send("u_colorGain", v80.colorGain or 1)
								v82:send("u_saturation", v80.saturation or 1)
								v82:send("u_mixBP", v80.mixBP or 0.55)

								v89, v90, v91, v92 = v64:getViewport()
								v94 = unit12.image:getHeight()

								v82:send("u_frameUV", {
									unit12.image:getWidth() > 0 and v89 / v93 or 0,
									v94 > 0 and v90 / v94 or 0,
									v93 > 0 and v91 / v93 or 0,
									v94 > 0 and v92 / v94 or 0
								})
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.setBlendMode("add", "alphamultiply")
								require("src.ui.effects").grade_filter.draw(unit8, unit12.image, v64, v75, v76, v67, v68, drawAwakeningBasicVisual)
								love.graphics.setBlendMode(love.graphics.getBlendMode())
								love.graphics.setShader()
							end
						end

						if unit8 then
							v80, v81, v82, v83 = spawnVfxProgress(unit8)

							drawCustomSpawnImage(unit8, unit12, v64, v75, v76, v33, v67, v68, v81, v82, v83, v77, unit14)
						end

						drawRelentlessEffect(ui, unit8, unit12, v54, v53, v75, v76, v67, v68)
						drawFortifyEffect(ui, unit8, unit12, v54, v53, v75, v76, v67, v68)

						v80 = false

						if unit8 and unit8.absorbSweep then
							_G.__slotDrawAbsorbSweepSprite(unit12.image, v64, v75, unit10 + v70 - v58 + unit, v67, v68, v33 * v68 / v66, unit8.absorbSweep)
						elseif unit8 and unit8.absorbFlash then
							v81 = clamp((unit8.absorbFlash.t or 0) / (unit8.absorbFlash.dur or 0.5), 0, 1)
							v82 = nil

							if unit8.absorbFlash.mode ~= "promote" then
								v84 = v81 * (unit8.absorbFlash.flashes or 1)
								v82 = (1 - v81) * (1 - math.abs(v84 - math.floor(v84) - 0.5) * 2)
							else
								v82 = math.pow(v81, 0.6)
							end

							if v82 > 0.001 and getWhiteFlashShader() then
								love.graphics.setShader(v83)
								v83:send("u_intensity", v82)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(unit12.image, v64, v75, v76, 0, v67, v68)
								love.graphics.setShader()
							end
						end

						if unit8 and unit8.promoteVis then
							v84 = math.pow(clamp((unit8.promoteVis.t or 0) / (unit8.promoteVis.dur or 1.8), 0, 1), 0.75) * (ui and ui.battle and ui.battle.promoteClimaxMaxAlpha or 0.85)

							if getWhiteFlashShader() and v84 > 0.001 then
								love.graphics.setShader(v81)
								v81:send("u_intensity", v84)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(unit12.image, v64, v75, v76, 0, v67, v68)
								love.graphics.setShader()
							end
						end

						if unit8 and unit8.promoteVis then
							v84, v85 = fn362(unit12)

							pulseScale(math.floor(unit9 + v33 * 0.5 + v56 + 0.5), unit10 + v33 - 1 + 1, v33, unit8.promoteVis, unit8.rank or 1, {
								w = v84,
								h = v85,
								s = math.abs(v67) * v59,
								yoff = ui.battle and ui.battle.shadow and ui.battle.shadow.yOffsetPx or 0
							})
						end

						unit11 = true
					end
				elseif v48 == "A" and p4 and p4.units and (p4.units.MiniArcherMan or p4.units.MiniArcherMan02 or p4.units.MiniArcherMan03) then
					unit12 = nil
					unit12 = (not (unit8 and unit8.promoteVis and (unit8.promoteVis.t or 0) < (unit8.promoteVis.hold or 0.45)) or (not unit8.promoteVis.prevSubclassKey or not p4.units[unit8.promoteVis.prevSubclassKey] or p4.units[unit8.promoteVis.prevSubclassKey]) and (not unit8.promoteVis.prevSubclassName or not p4.units[unit8.promoteVis.prevSubclassName] or p4.units[unit8.promoteVis.prevSubclassName]) and (not unit8.promoteVis.prevSubclass or not p4.units[unit8.promoteVis.prevSubclass] or p4.units[unit8.promoteVis.prevSubclass]) and miniUnitSprite(p4, "A", unit8.promoteVis.prevRank or unit8 and unit8.rank)) and (not unit8 or not unit8.subclassKey or not p4.units[unit8.subclassKey] or p4.units[unit8.subclassKey]) and (not unit8 or not unit8.subclassName or not p4.units[unit8.subclassName] or p4.units[unit8.subclassName]) and miniUnitSprite(p4, "A", unit8 and unit8.rank)

					if unit12.quads[v54] and unit12.quads[v54][math.max(1, math.min(v53, (unit12.animations[v54] or unit12.animations.idle).frames))] then
						v65, v66 = getUniformSpriteAnchor(v33, unit12)
						v67 = v65 * v55
						v68 = v66 * v55
						v69 = -math.floor(v33 * (v55 - 1) / 2 + 0.5)
						v70 = -math.floor(v33 * (v55 - 1) / 2 + 0.5)

						if unit12.pixelScaleBase then
							v69 = math.floor((v33 - unit12.frameW * v67) * 0.5 + 0.5)
							v70 = v33 - unit12.frameH * v66 - math.floor(unit12.frameH * v66 * (v55 - 1) * 0.5 + 0.5)
						end

						v73 = unit9 + v69 + v56 + unit12.frameW * v67 * 0.5
						v74 = unit10 + v70 - v58 + unit + unit12.frameH * v68 * 0.5

						if unit8 then
							v75, v76, v77, unit14 = spawnVfxProgress(unit8)

							emptyDraw(unit8, v33, v76, v77, unit14, v73, v74)
							love.graphics.setColor(1, 1, 1, v75)
						else
							love.graphics.setColor(1, 1, 1, 1)
						end

						drawLanceExtension(ui, unit8, unit12.image, v64, v71, v72, v67, v68)
						drawCustomImage(ui, unit8, unit12.image, v64, v71, v72, v67, v68, 0, 0.55, ui.battlefield)
						drawTimelessEffect(ui, unit8, unit12.image, v64, v71, v72, v67, v68)
						drawLegendarySpriteEffects(ui, unit8, unit12.image, v64, v71, v72, v67, v68)

						if (unit8 and unit8.jackpot5th) == true and unit12 and unit12.image and v64 then
							v76 = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}

							if (v76.alpha ~= nil and v76.alpha or 0.32) > 0 and getPrismFoilShader() or nil then
								love.graphics.setShader(unit14)

								v79 = (v76.angleDeg or 20) * math.pi / 180
								v82 = v76.cycleSec or 4

								unit14:send("u_time", getPhasedSweepTime(love.timer.getTime(), unit8, v82))
								unit14:send("u_alpha", v77)
								unit14:send("u_dir", {
									math.cos(v79),
									math.sin(v79)
								})
								unit14:send("u_cycle", v82)
								unit14:send("u_scale", v76.scale or 2.5)

								v83 = v76.grain or {}
								v84 = v76.film or {}

								unit14:send("u_grainScale", v83.scale or 3)
								unit14:send("u_grainAmp", v83.amp or 0.2)
								unit14:send("u_filmFreq", v84.freq or 2)
								unit14:send("u_filmAmp", v84.amp or 0.25)
								unit14:send("u_specular", v76.specular or 0.35)
								unit14:send("u_fresnelPow", v76.fresnelPow or 2.5)
								unit14:send("u_colorGain", v76.colorGain or 1)
								unit14:send("u_saturation", v76.saturation or 1)
								unit14:send("u_mixBP", v76.mixBP or 0.55)

								v85, v86, v87, v88 = v64:getViewport()
								v90 = unit12.image:getHeight()

								unit14:send("u_frameUV", {
									unit12.image:getWidth() > 0 and v85 / v89 or 0,
									v90 > 0 and v86 / v90 or 0,
									v89 > 0 and v87 / v89 or 0,
									v90 > 0 and v88 / v90 or 0
								})
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.setBlendMode("add", "alphamultiply")
								require("src.ui.effects").grade_filter.draw(unit8, unit12.image, v64, v71, v72, v67, v68, drawAwakeningBasicVisual)
								love.graphics.setBlendMode(love.graphics.getBlendMode())
								love.graphics.setShader()
							end
						end

						love.graphics.setColor(1, 1, 1, 1)

						if unit8 then
							v76, v77, unit14, v79 = spawnVfxProgress(unit8)

							drawCustomSpawnImage(unit8, unit12, v64, v71, v72, v33, v67, v68, v77, unit14, v79, v73, v74)
						end

						drawRelentlessEffect(ui, unit8, unit12, v54, v53, v71, v72, v67, v68)
						drawFortifyEffect(ui, unit8, unit12, v54, v53, v71, v72, v67, v68)

						v76 = false

						if unit8 and unit8.absorbSweep then
							_G.__slotDrawAbsorbSweepSprite(unit12.image, v64, v71, v72, v67, v68, v33 * v68 / v66, unit8.absorbSweep)
						elseif unit8 and unit8.absorbFlash then
							v77 = clamp((unit8.absorbFlash.t or 0) / (unit8.absorbFlash.dur or 0.5), 0, 1)
							unit14 = nil

							if unit8.absorbFlash.mode ~= "promote" then
								v80 = v77 * (unit8.absorbFlash.flashes or 1)
								unit14 = (1 - v77) * (1 - math.abs(v80 - math.floor(v80) - 0.5) * 2)
							else
								unit14 = math.pow(v77, 0.6)
							end

							if unit14 > 0.001 and getWhiteFlashShader() then
								love.graphics.setShader(v79)
								v79:send("u_intensity", unit14)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(unit12.image, v64, v71, v72, 0, v67, v68)
								love.graphics.setShader()
							end
						end

						if unit8 and unit8.promoteVis then
							v80 = math.pow(clamp((unit8.promoteVis.t or 0) / (unit8.promoteVis.dur or 1.8), 0, 1), 0.75) * (ui and ui.battle and ui.battle.promoteClimaxMaxAlpha or 0.85)

							if getWhiteFlashShader() and v80 > 0.001 then
								love.graphics.setShader(v77)
								v77:send("u_intensity", v80)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(unit12.image, v64, v71, v72, 0, v67, v68)
								love.graphics.setShader()
							end
						end

						if unit8 and unit8.promoteVis then
							v80, v81 = fn362(unit12)

							pulseScale(math.floor(v71 + unit12.frameW * v67 * 0.5 + 0.5), unit10 + v33 - 1 + 1, v33, unit8.promoteVis, unit8.rank or 1, {
								w = v80,
								h = v81,
								s = math.abs(v67) * v59,
								yoff = ui.battle and ui.battle.shadow and ui.battle.shadow.yOffsetPx or 0
							})
						end

						unit11 = true
					end
				elseif v48 == "S" and p4 and p4.units and (p4.units.MiniSpearMan or p4.units.MiniSpearMan02 or p4.units.MiniSpearMan03) then
					unit12 = nil
					unit12 = (unit8 and unit8.promoteVis and (unit8.promoteVis.t or 0) < (unit8.promoteVis.hold or 0.45) or (not unit8 or not unit8.subclassKey or not p4.units[unit8.subclassKey] or p4.units[unit8.subclassKey]) and (not unit8 or not unit8.subclassName or not p4.units[unit8.subclassName] or p4.units[unit8.subclassName]) and (not unit8 or not unit8.subclass or not p4.units[unit8.subclass] or p4.units[unit8.subclass]) and miniUnitSprite(p4, "S", unit8 and unit8.rank)) and (not unit8.promoteVis.prevSubclassKey or not p4.units[unit8.promoteVis.prevSubclassKey] or p4.units[unit8.promoteVis.prevSubclassKey]) and (not unit8.promoteVis.prevSubclassName or not p4.units[unit8.promoteVis.prevSubclassName] or p4.units[unit8.promoteVis.prevSubclassName]) and (not unit8.promoteVis.prevSubclass or not p4.units[unit8.promoteVis.prevSubclass] or p4.units[unit8.promoteVis.prevSubclass]) and miniUnitSprite(p4, "S", unit8.promoteVis.prevRank or unit8 and unit8.rank)

					if unit12.quads[v54] and unit12.quads[v54][math.max(1, math.min(v53, (unit12.animations[v54] or unit12.animations.idle).frames))] then
						v65, v66 = getUniformSpriteAnchor(v33, unit12)
						v67 = v65 * v55
						v75 = unit9 + -math.floor(v33 * (v55 - 1) / 2 + 0.5) + v56 + math.floor((v33 - unit12.frameW * v67) / 2 + 0.5) + unit12.frameW * v67 * 0.5
						v76 = unit10 + -math.floor(v33 * (v55 - 1) / 2 + 0.5) - v58 + unit + unit12.frameH * v66 * v55 * 0.5

						if unit8 then
							v77, unit14, v79, v80 = spawnVfxProgress(unit8)

							emptyDraw(unit8, v33, unit14, v79, v80, v75, v76)
							love.graphics.setColor(1, 1, 1, v77)
						else
							love.graphics.setColor(1, 1, 1, 1)
						end

						drawLanceExtension(ui, unit8, unit12.image, v64, v73, v74, v67, v68)
						drawCustomImage(ui, unit8, unit12.image, v64, v73, v74, v67, v68, 0, 0.55, ui.battlefield)
						drawTimelessEffect(ui, unit8, unit12.image, v64, v73, v74, v67, v68)
						drawLegendarySpriteEffects(ui, unit8, unit12.image, v64, v73, v74, v67, v68)

						v77 = (unit8 and unit8.jackpot5th) == true

						love.graphics.setColor(1, 1, 1, 1)

						if unit8 then
							unit14, v79, v80, v81 = spawnVfxProgress(unit8)

							drawCustomSpawnImage(unit8, unit12, v64, v73, v74, v33, v67, v68, v79, v80, v81, v75, v76)
						end

						drawRelentlessEffect(ui, unit8, unit12, v54, v53, v73, v74, v67, v68)
						drawFortifyEffect(ui, unit8, unit12, v54, v53, v73, v74, v67, v68)

						unit14 = false

						if unit8 and unit8.absorbSweep then
							_G.__slotDrawAbsorbSweepSprite(unit12.image, v64, v73, unit10 + v70 - v58 + unit, v67, v68, v33 * v68 / v66, unit8.absorbSweep)
						elseif unit8 and unit8.absorbFlash then
							v79 = clamp((unit8.absorbFlash.t or 0) / (unit8.absorbFlash.dur or 0.5), 0, 1)
							v80 = nil

							if unit8.absorbFlash.mode ~= "promote" then
								v82 = v79 * (unit8.absorbFlash.flashes or 1)
								v80 = (1 - v79) * (1 - math.abs(v82 - math.floor(v82) - 0.5) * 2)
							else
								v80 = math.pow(v79, 0.6)
							end

							if v80 > 0.001 and getWhiteFlashShader() then
								love.graphics.setShader(v81)
								v81:send("u_intensity", v80)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(unit12.image, v64, v73, v74, 0, v67, v68)
								love.graphics.setShader()
							end
						end

						if unit8 and unit8.promoteVis then
							v82 = math.pow(clamp((unit8.promoteVis.t or 0) / (unit8.promoteVis.dur or 1.8), 0, 1), 0.75) * (ui and ui.battle and ui.battle.promoteClimaxMaxAlpha or 0.85)

							if getWhiteFlashShader() and v82 > 0.001 then
								love.graphics.setShader(v79)
								v79:send("u_intensity", v82)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(unit12.image, v64, v73, v74, 0, v67, v68)
								love.graphics.setShader()
							end
						end

						if unit8 and unit8.promoteVis then
							v82, v83 = fn362(unit12)

							pulseScale(math.floor(v73 + unit12.frameW * v67 * 0.5 + 0.5), unit10 + v33 - 1 + 1, v33, unit8.promoteVis, unit8.rank or 1, {
								w = v82,
								h = v83,
								s = math.abs(v67) * v59,
								yoff = ui.battle and ui.battle.shadow and ui.battle.shadow.yOffsetPx or 0
							})
						end

						if v77 and unit12 and unit12.image and v64 then
							v79 = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}

							if (v79.alpha ~= nil and v79.alpha or 0.32) > 0 and getPrismFoilShader() or nil then
								love.graphics.setShader(v81)

								v82 = (v79.angleDeg or 20) * math.pi / 180
								v85 = v79.cycleSec or 4

								v81:send("u_time", getPhasedSweepTime(love.timer.getTime(), unit8, v85))
								v81:send("u_alpha", v80)
								v81:send("u_dir", {
									math.cos(v82),
									math.sin(v82)
								})
								v81:send("u_cycle", v85)
								v81:send("u_scale", v79.scale or 2.5)

								v86 = v79.grain or {}
								v87 = v79.film or {}

								v81:send("u_grainScale", v86.scale or 3)
								v81:send("u_grainAmp", v86.amp or 0.2)
								v81:send("u_filmFreq", v87.freq or 2)
								v81:send("u_filmAmp", v87.amp or 0.25)
								v81:send("u_specular", v79.specular or 0.35)
								v81:send("u_fresnelPow", v79.fresnelPow or 2.5)
								v81:send("u_colorGain", v79.colorGain or 1)
								v81:send("u_saturation", v79.saturation or 1)
								v81:send("u_mixBP", v79.mixBP or 0.55)

								v88, v89, v90, v91 = v64:getViewport()
								v93 = unit12.image:getHeight()

								v81:send("u_frameUV", {
									unit12.image:getWidth() > 0 and v88 / v92 or 0,
									v93 > 0 and v89 / v93 or 0,
									v92 > 0 and v90 / v92 or 0,
									v93 > 0 and v91 / v93 or 0
								})
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.setBlendMode("add", "alphamultiply")
								require("src.ui.effects").grade_filter.draw(unit8, unit12.image, v64, v73, v74, v67, v68, drawAwakeningBasicVisual)
								love.graphics.setBlendMode(love.graphics.getBlendMode())
								love.graphics.setShader()
							end
						end

						unit11 = true
					end
				elseif v48 == "H" and p4 and p4.units then
					unit12 = nil
					unit12 = (unit8 and unit8.promoteVis and (unit8.promoteVis.t or 0) < (unit8.promoteVis.hold or 0.45) or (not unit8 or not unit8.subclassKey or not p4.units[unit8.subclassKey] or p4.units[unit8.subclassKey]) and (not unit8 or not unit8.subclassName or not p4.units[unit8.subclassName] or p4.units[unit8.subclassName]) and (not unit8 or not unit8.subclass or not p4.units[unit8.subclass] or p4.units[unit8.subclass]) and miniUnitSprite(p4, "H", unit8 and unit8.rank)) and (unit8.promoteVis.prevSubclass and p4.units[unit8.promoteVis.prevSubclass] or miniUnitSprite(p4, "H", unit8.promoteVis.prevRank or unit8 and unit8.rank)) and p4.units[unit8.promoteVis.prevSubclass] or p4.units["기병"]

					if unit12.quads[v54] and unit12.quads[v54][math.max(1, math.min(v53, (unit12.animations[v54] or unit12.animations.idle).frames))] then
						v65, v66 = getUniformSpriteAnchor(v33, unit12)
						v73 = unit9 + -math.floor(v33 * (v55 - 1) / 2 + 0.5) + v56 + unit12.frameW * v65 * v55 * 0.5
						v74 = unit10 + -math.floor(v33 * (v55 - 1) / 2 + 0.5) - v58 + unit + unit12.frameH * v66 * v55 * 0.5

						if unit8 then
							v75, v76, v77, unit14 = spawnVfxProgress(unit8)

							emptyDraw(unit8, v33, v76, v77, unit14, v73, v74)
							love.graphics.setColor(1, 1, 1, v75)
						else
							love.graphics.setColor(1, 1, 1, 1)
						end

						drawLanceExtension(ui, unit8, unit12.image, v64, v71, v72, v67, v68)
						drawCustomImage(ui, unit8, unit12.image, v64, v71, v72, v67, v68, 0, 0.55, ui.battlefield)
						drawTimelessEffect(ui, unit8, unit12.image, v64, v71, v72, v67, v68)
						drawLegendarySpriteEffects(ui, unit8, unit12.image, v64, v71, v72, v67, v68)

						if (unit8 and unit8.jackpot5th) == true and unit12 and unit12.image and v64 then
							v76 = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}

							if (v76.alpha ~= nil and v76.alpha or 0.32) > 0 and getPrismFoilShader() or nil then
								love.graphics.setShader(unit14)

								v79 = (v76.angleDeg or 20) * math.pi / 180
								v82 = v76.cycleSec or 4

								unit14:send("u_time", getPhasedSweepTime(love.timer.getTime(), unit8, v82))
								unit14:send("u_alpha", v77)
								unit14:send("u_dir", {
									math.cos(v79),
									math.sin(v79)
								})
								unit14:send("u_cycle", v82)
								unit14:send("u_scale", v76.scale or 2.5)

								v83 = v76.grain or {}
								v84 = v76.film or {}

								unit14:send("u_grainScale", v83.scale or 3)
								unit14:send("u_grainAmp", v83.amp or 0.2)
								unit14:send("u_filmFreq", v84.freq or 2)
								unit14:send("u_filmAmp", v84.amp or 0.25)
								unit14:send("u_specular", v76.specular or 0.35)
								unit14:send("u_fresnelPow", v76.fresnelPow or 2.5)
								unit14:send("u_colorGain", v76.colorGain or 1)
								unit14:send("u_saturation", v76.saturation or 1)
								unit14:send("u_mixBP", v76.mixBP or 0.55)

								v85, v86, v87, v88 = v64:getViewport()
								v90 = unit12.image:getHeight()

								unit14:send("u_frameUV", {
									unit12.image:getWidth() > 0 and v85 / v89 or 0,
									v90 > 0 and v86 / v90 or 0,
									v89 > 0 and v87 / v89 or 0,
									v90 > 0 and v88 / v90 or 0
								})
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.setBlendMode("add", "alphamultiply")
								require("src.ui.effects").grade_filter.draw(unit8, unit12.image, v64, v71, v72, v67, v68, drawAwakeningBasicVisual)
								love.graphics.setBlendMode(love.graphics.getBlendMode())
								love.graphics.setShader()
							end
						end

						love.graphics.setColor(1, 1, 1, 1)

						if unit8 then
							v76, v77, unit14, v79 = spawnVfxProgress(unit8)

							drawCustomSpawnImage(unit8, unit12, v64, v71, v72, v33, v67, v68, v77, unit14, v79, v73, v74)
						end

						drawRelentlessEffect(ui, unit8, unit12, v54, v53, v71, v72, v67, v68)
						drawFortifyEffect(ui, unit8, unit12, v54, v53, unit9 + v69, unit10 + v70 - v58, v67, v68)

						if unit8 and unit8.absorbSweep then
							_G.__slotDrawAbsorbSweepSprite(unit12.image, v64, unit9 + v69 + v56, unit10 + v70 - v58 + unit, v67, v68, v33 * v68 / v66, unit8.absorbSweep)
						elseif unit8 and unit8.absorbFlash then
							v76 = clamp((unit8.absorbFlash.t or 0) / (unit8.absorbFlash.dur or 0.5), 0, 1)
							v77 = nil

							if unit8.absorbFlash.mode ~= "promote" then
								v79 = v76 * (unit8.absorbFlash.flashes or 1)
								v77 = (1 - v76) * (1 - math.abs(v79 - math.floor(v79) - 0.5) * 2)
							else
								v77 = math.pow(v76, 0.6)
							end

							if v77 > 0.001 and getWhiteFlashShader() then
								love.graphics.setShader(unit14)
								unit14:send("u_intensity", v77)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(unit12.image, v64, unit9 + v69 + v56, unit10 + v70 - v58 + unit, 0, v67, v68)
								love.graphics.setShader()
							end
						end

						if unit8 and unit8.promoteVis then
							v79 = math.pow(clamp((unit8.promoteVis.t or 0) / (unit8.promoteVis.dur or 1.8), 0, 1), 0.75) * (ui and ui.battle and ui.battle.promoteClimaxMaxAlpha or 0.85)

							if getWhiteFlashShader() and v79 > 0.001 then
								love.graphics.setShader(v76)
								v76:send("u_intensity", v79)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(unit12.image, v64, unit9 + v69 + v56, unit10 + v70 - v58 + unit, 0, v67, v68)
								love.graphics.setShader()
							end

							v83, v84 = fn362(unit12)

							pulseScale(math.floor(unit9 + v69 + v56 + unit12.frameW * v67 * 0.5 + 0.5), unit10 + v33 - 1 + 1, v33, unit8.promoteVis, unit8.rank or 1, {
								w = v83,
								h = v84,
								s = math.abs(v67) * v59,
								yoff = ui.battle and ui.battle.shadow and ui.battle.shadow.yOffsetPx or 0
							})
						end

						unit11 = true
					end
				elseif v48 == "M" and p4 and p4.units and p4.units.MiniMage then
					unit12 = nil
					unit12 = (unit8 and unit8.promoteVis and (unit8.promoteVis.t or 0) < (unit8.promoteVis.hold or 0.45) or (not unit8 or not unit8.subclassKey or not p4.units[unit8.subclassKey] or p4.units[unit8.subclassKey]) and (not unit8 or not unit8.subclassName or not p4.units[unit8.subclassName] or p4.units[unit8.subclassName]) and (not unit8 or not unit8.subclass or not p4.units[unit8.subclass] or p4.units[unit8.subclass]) and miniUnitSprite(p4, "M", unit8 and unit8.rank)) and (not unit8.promoteVis.prevSubclassKey or not p4.units[unit8.promoteVis.prevSubclassKey] or p4.units[unit8.promoteVis.prevSubclassKey]) and (not unit8.promoteVis.prevSubclassName or not p4.units[unit8.promoteVis.prevSubclassName] or p4.units[unit8.promoteVis.prevSubclassName]) and (not unit8.promoteVis.prevSubclass or not p4.units[unit8.promoteVis.prevSubclass] or p4.units[unit8.promoteVis.prevSubclass]) and miniUnitSprite(p4, "M", unit8 and (unit8.promoteVis.prevRank or unit8.rank))

					if unit12.quads[v54] and unit12.quads[v54][math.max(1, math.min(v53, (unit12.animations[v54] or unit12.animations.idle).frames))] then
						v65, v66, v67, v68, v69, v70, v71, v72 = nil

						if require("src.ui.widgets").sprite_anchor.quantized("M", unit12) then
							v73 = v33 / (unit12.frameW > 0 and unit12.frameW or 32)
							v74 = nil
							v74 = (unit12.frameW and unit12.frameW >= 48 or unit12.frameH and unit12.frameH >= 48 or math.max(1, math.floor(v73 + 0.5))) and math.max(1, math.ceil(v73 - 1e-06))
							v71 = v74
							v72 = v74
							v77 = unit12.frameW * v74
							unit14 = unit12.frameH * v74
							v67 = unit9 + math.floor((v33 - v77) / 2 + 0.5) + -math.floor((unit12.frameW * v74 * v55 - v77) / 2 + 0.5) + v56
							v68 = unit10 + v33 - unit14 + -math.floor((unit12.frameH * v74 * v55 - unit14) / 2 + 0.5) - v58 + unit
						else
							v73, v74 = getUniformSpriteAnchor(v33, unit12)
							v65 = v73 * v55
							v66 = v74 * v55
							v69 = -math.floor(v33 * (v55 - 1) / 2 + 0.5)
							v70 = -math.floor(v33 * (v55 - 1) / 2 + 0.5)

							if unit12.pixelScaleBase then
								v69, v70 = require("src.ui.widgets").sprite_anchor.rosterOffset(unit12, v33, v72, v55)
							end

							v67 = unit9 + v69 + v56
							v68 = unit10 + v70 - v58 + unit
						end

						v73 = v67 + unit12.frameW * v65 * 0.5
						v74 = v68 + unit12.frameH * v66 * 0.5

						if unit8 then
							v75, v76, v77, unit14 = spawnVfxProgress(unit8)

							emptyDraw(unit8, v33, v76, v77, unit14, v73, v74)
							love.graphics.setColor(1, 1, 1, v75)
						else
							love.graphics.setColor(1, 1, 1, 1)
						end

						drawLanceExtension(ui, unit8, unit12.image, v64, v67, v68, v65, v66)
						drawCustomImage(ui, unit8, unit12.image, v64, v67, v68, v65, v66, 0, 0.55, ui.battlefield)
						drawTimelessEffect(ui, unit8, unit12.image, v64, v67, v68, v65, v66)
						drawLegendarySpriteEffects(ui, unit8, unit12.image, v64, v67, v68, v65, v66)

						v75 = (unit8 and unit8.jackpot5th) == true

						love.graphics.setColor(1, 1, 1, 1)

						if unit8 then
							v76, v77, unit14, v79 = spawnVfxProgress(unit8)

							drawCustomSpawnImage(unit8, unit12, v64, v67, v68, v33, v65, v66, v77, unit14, v79, v73, v74)
						end

						drawRelentlessEffect(ui, unit8, unit12, v54, v53, v67, v68, v65, v66)
						drawFortifyEffect(ui, unit8, unit12, v54, v53, unit9 + v69, unit10 + v70 - v58, v65, v66)

						if unit8 and unit8.absorbSweep then
							_G.__slotDrawAbsorbSweepSprite(unit12.image, v64, unit9 + v69 + v56, unit10 + v70 - v58 + unit, v65, v66, v33 * v66 / v72, unit8.absorbSweep)
						elseif unit8 and unit8.absorbFlash then
							v76 = clamp((unit8.absorbFlash.t or 0) / (unit8.absorbFlash.dur or 0.5), 0, 1)
							v77 = nil

							if unit8.absorbFlash.mode == "promote" then
								v77 = math.pow(v76, 0.6)
							else
								v79 = v76 * (unit8.absorbFlash.flashes or 1)
								v77 = (1 - v76) * (1 - math.abs(v79 - math.floor(v79) - 0.5) * 2)
							end

							if v77 > 0.001 and getWhiteFlashShader() then
								love.graphics.setShader(unit14)
								unit14:send("u_intensity", v77)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(unit12.image, v64, unit9 + v69 + v56, unit10 + v70 - v58 + unit, 0, v65, v66)
								love.graphics.setShader()
							end
						end

						if v75 and unit12 and unit12.image and v64 then
							v76 = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}

							if (v76.alpha ~= nil and v76.alpha or 0.32) > 0 and getPrismFoilShader() or nil then
								love.graphics.setShader(unit14)

								v79 = (v76.angleDeg or 20) * math.pi / 180
								v82 = v76.cycleSec or 4

								unit14:send("u_time", getPhasedSweepTime(love.timer.getTime(), unit8, v82))
								unit14:send("u_alpha", v77)
								unit14:send("u_dir", {
									math.cos(v79),
									math.sin(v79)
								})
								unit14:send("u_cycle", v82)
								unit14:send("u_scale", v76.scale or 2.5)

								v83 = v76.grain or {}
								v84 = v76.film or {}

								unit14:send("u_grainScale", v83.scale or 3)
								unit14:send("u_grainAmp", v83.amp or 0.2)
								unit14:send("u_filmFreq", v84.freq or 2)
								unit14:send("u_filmAmp", v84.amp or 0.25)
								unit14:send("u_specular", v76.specular or 0.35)
								unit14:send("u_fresnelPow", v76.fresnelPow or 2.5)
								unit14:send("u_colorGain", v76.colorGain or 1)
								unit14:send("u_saturation", v76.saturation or 1)
								unit14:send("u_mixBP", v76.mixBP or 0.55)

								v85, v86, v87, v88 = v64:getViewport()
								v90 = unit12.image:getHeight()

								unit14:send("u_frameUV", {
									unit12.image:getWidth() > 0 and v85 / v89 or 0,
									v90 > 0 and v86 / v90 or 0,
									v89 > 0 and v87 / v89 or 0,
									v90 > 0 and v88 / v90 or 0
								})
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.setBlendMode("add", "alphamultiply")
								require("src.ui.effects").grade_filter.draw(unit8, unit12.image, v64, v67, v68, v65, v66, drawAwakeningBasicVisual)
								love.graphics.setBlendMode(love.graphics.getBlendMode())
								love.graphics.setShader()
							end
						end

						if unit8 and unit8.promoteVis then
							v79 = math.pow(clamp((unit8.promoteVis.t or 0) / (unit8.promoteVis.dur or 1.8), 0, 1), 0.75) * (ui and ui.battle and ui.battle.promoteClimaxMaxAlpha or 0.85)

							if getWhiteFlashShader() and v79 > 0.001 then
								love.graphics.setShader(v76)
								v76:send("u_intensity", v79)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(unit12.image, v64, unit9 + v69 + v56, unit10 + v70 - v58 + unit, 0, v65, v66)
								love.graphics.setShader()
							end
						end

						if unit8 and unit8.promoteVis then
							v79, v80 = fn362(unit12)

							pulseScale(math.floor(unit9 + v69 + v56 + unit12.frameW * v65 * 0.5 + 0.5), unit10 + v33 - 1 + 1, v33, unit8.promoteVis, unit8.rank or 1, {
								w = v79,
								h = v80,
								s = math.abs(v65) * v59,
								yoff = ui.battle and ui.battle.shadow and ui.battle.shadow.yOffsetPx or 0
							})
						end

						unit11 = true
					end
				elseif v48 == "D" and p4 and p4.units and p4.units["결투사"] then
					unit12 = nil
					unit12 = (unit8 and unit8.promoteVis and (unit8.promoteVis.t or 0) < (unit8.promoteVis.hold or 0.45) or (unit8 and unit8.subclass and p4.units[unit8.subclass] or miniUnitSprite(p4, "D", unit8 and unit8.rank, unit8 and unit8.subclass, unit8 and unit8.grade)) and p4.units[unit8.subclass]) and (not unit8.promoteVis.prevSubclass or not p4.units[unit8.promoteVis.prevSubclass] or p4.units[unit8.promoteVis.prevSubclass]) and miniUnitSprite(p4, "D", unit8 and (unit8.promoteVis.prevRank or unit8.rank), unit8 and unit8.subclass, unit8 and unit8.grade)

					if unit12.quads[v54] and unit12.quads[v54][math.max(1, math.min(v53, (unit12.animations[v54] or unit12.animations.idle).frames))] then
						v65, v66, v67, v68, v69, v70, v71, v72 = nil

						if (not unit12.frameW or unit12.frameW < 40) and (not unit12.frameH or unit12.frameH < 40) then
							v73, v74 = getUniformSpriteAnchor(v33, unit12)
							v65 = v73 * v55
							v66 = v74 * v55
							v67 = unit9 + -math.floor(v33 * (v55 - 1) / 2 + 0.5) + v56
							v68 = unit10 + -math.floor(v33 * (v55 - 1) / 2 + 0.5) - v58 + unit
						else
							v73 = v33 / (unit12.frameW > 0 and unit12.frameW or 32)
							v74 = nil
							v74 = (unit12.frameW and unit12.frameW >= 48 or unit12.frameH and unit12.frameH >= 48 or math.max(1, math.floor(v73 + 0.5))) and math.max(1, math.ceil(v73 - 1e-06))
							v71 = v74
							v72 = v74
							v77 = unit12.frameW * v74
							unit14 = unit12.frameH * v74
							v67 = unit9 + math.floor((v33 - v77) / 2 + 0.5) + -math.floor((unit12.frameW * v74 * v55 - v77) / 2 + 0.5) + v56
							v68 = unit10 + v33 - unit14 + -math.floor((unit12.frameH * v74 * v55 - unit14) / 2 + 0.5) - v58 + unit
						end

						v73 = v67 + unit12.frameW * v65 * 0.5
						v74 = v68 + unit12.frameH * v66 * 0.5

						if unit8 then
							v75, v76, v77, unit14 = spawnVfxProgress(unit8)

							emptyDraw(unit8, v33, v76, v77, unit14, v73, v74)
							love.graphics.setColor(1, 1, 1, v75)
						else
							love.graphics.setColor(1, 1, 1, 1)
						end

						drawLanceExtension(ui, unit8, unit12.image, v64, v67, v68, v65, v66)
						drawCustomImage(ui, unit8, unit12.image, v64, v67, v68, v65, v66, 0, 0.55, ui.battlefield)
						drawTimelessEffect(ui, unit8, unit12.image, v64, v67, v68, v65, v66)
						drawLegendarySpriteEffects(ui, unit8, unit12.image, v64, v67, v68, v65, v66)

						v75 = (unit8 and unit8.jackpot5th) == true

						love.graphics.setColor(1, 1, 1, 1)

						if unit8 then
							v76, v77, unit14, v79 = spawnVfxProgress(unit8)

							drawCustomSpawnImage(unit8, unit12, v64, v67, v68, v33, v65, v66, v77, unit14, v79, v73, v74)
						end

						drawRelentlessEffect(ui, unit8, unit12, v54, v53, v67, v68, v65, v66)
						drawFortifyEffect(ui, unit8, unit12, v54, v53, unit9 + v69, unit10 + v70 - v58, v65, v66)

						if unit8 and unit8.absorbSweep then
							_G.__slotDrawAbsorbSweepSprite(unit12.image, v64, unit9 + v69 + v56, unit10 + v70 - v58 + unit, v65, v66, v33 * v66 / v72, unit8.absorbSweep)
						elseif unit8 and unit8.absorbFlash then
							v76 = clamp((unit8.absorbFlash.t or 0) / (unit8.absorbFlash.dur or 0.5), 0, 1)
							v77 = nil

							if unit8.absorbFlash.mode ~= "promote" then
								v79 = v76 * (unit8.absorbFlash.flashes or 1)
								v77 = (1 - v76) * (1 - math.abs(v79 - math.floor(v79) - 0.5) * 2)
							else
								v77 = math.pow(v76, 0.6)
							end

							if v77 > 0.001 and getWhiteFlashShader() then
								love.graphics.setShader(unit14)
								unit14:send("u_intensity", v77)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(unit12.image, v64, unit9 + v69 + v56, unit10 + v70 - v58 + unit, 0, v65, v66)
								love.graphics.setShader()
							end
						end

						if v75 and unit12 and unit12.image and v64 then
							v76 = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}

							if (v76.alpha ~= nil and v76.alpha or 0.32) > 0 and getPrismFoilShader() or nil then
								love.graphics.setShader(unit14)

								v79 = (v76.angleDeg or 20) * math.pi / 180
								v82 = v76.cycleSec or 4

								unit14:send("u_time", getPhasedSweepTime(love.timer.getTime(), unit8, v82))
								unit14:send("u_alpha", v77)
								unit14:send("u_dir", {
									math.cos(v79),
									math.sin(v79)
								})
								unit14:send("u_cycle", v82)
								unit14:send("u_scale", v76.scale or 2.5)

								v83 = v76.grain or {}
								v84 = v76.film or {}

								unit14:send("u_grainScale", v83.scale or 3)
								unit14:send("u_grainAmp", v83.amp or 0.2)
								unit14:send("u_filmFreq", v84.freq or 2)
								unit14:send("u_filmAmp", v84.amp or 0.25)
								unit14:send("u_specular", v76.specular or 0.35)
								unit14:send("u_fresnelPow", v76.fresnelPow or 2.5)
								unit14:send("u_colorGain", v76.colorGain or 1)
								unit14:send("u_saturation", v76.saturation or 1)
								unit14:send("u_mixBP", v76.mixBP or 0.55)

								v85, v86, v87, v88 = v64:getViewport()
								v90 = unit12.image:getHeight()

								unit14:send("u_frameUV", {
									unit12.image:getWidth() > 0 and v85 / v89 or 0,
									v90 > 0 and v86 / v90 or 0,
									v89 > 0 and v87 / v89 or 0,
									v90 > 0 and v88 / v90 or 0
								})
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.setBlendMode("add", "alphamultiply")
								require("src.ui.effects").grade_filter.draw(unit8, unit12.image, v64, v67, v68, v65, v66, drawAwakeningBasicVisual)
								love.graphics.setBlendMode(love.graphics.getBlendMode())
								love.graphics.setShader()
							end
						end

						if unit8 and unit8.promoteVis then
							v79, v80 = fn362(unit12)

							pulseScale(math.floor(v67 + unit12.frameW * v65 * 0.5 + 0.5), unit10 + v33 - 1 + 1, v33, unit8.promoteVis, unit8.rank or 1, {
								w = v79,
								h = v80,
								s = math.abs(v65) * v59,
								yoff = ui.battle and ui.battle.shadow and ui.battle.shadow.yOffsetPx or 0
							})
						end

						unit11 = true
					end
				end

				if not unit11 then
					unit13 = nil

					if (not (unit8 and unit8.promoteVis and (unit8.promoteVis.t or 0) < (unit8.promoteVis.hold or 0.45)) or miniUnitSprite(p4, v48, unit8.promoteVis.prevRank or unit8.rank, unit8.promoteVis.prevSubclassKey or unit8.promoteVis.prevSubclassName or unit8.promoteVis.prevSubclass, unit8.grade)) and miniUnitSprite(p4, v48, unit8 and unit8.rank, unit8 and (unit8.subclassKey or unit8.subclassName or unit8.subclass), unit8 and unit8.grade) and unit13.image and unit13.quads[v54] and unit13.quads[v54][math.max(1, math.min(v53, (unit13.animations[v54] or unit13.animations.idle).frames))] then
						v66 = math.max(1, math.floor(v33 / (unit13.frameW > 0 and unit13.frameW or 32) + 0.5))

						if require("src.ui.widgets").sprite_anchor.isEnemySym(v48) then
							v66 = require("src.ui.widgets").sprite_anchor.enemyScale(v33)
						end

						v69 = unit13.frameW * v66 * v55
						v70 = unit13.frameH * v66 * v55
						v71 = unit13.frameW * v66
						v72 = unit13.frameH * v66
						v79 = unit9 + math.floor((v33 - v71) / 2 + 0.5) + -math.floor((v69 - v71) / 2 + 0.5) + v56 + v69 * 0.5
						v80 = unit10 + v33 - v72 + -math.floor((v70 - v72) / 2 + 0.5) - v58 + unit + v70 * 0.5

						if unit8 then
							v81, v82, v83, v84 = spawnVfxProgress(unit8)

							emptyDraw(unit8, v33, v82, v83, v84, v79, v80)
							love.graphics.setColor(1, 1, 1, v81)
						else
							love.graphics.setColor(1, 1, 1, 1)
						end

						drawLanceExtension(ui, unit8, unit13.image, v64, v77, unit14, v67, v68)
						drawCustomImage(ui, unit8, unit13.image, v64, v77, unit14, v67, v68, 0, 0.55, ui.battlefield)
						drawTimelessEffect(ui, unit8, unit13.image, v64, v77, unit14, v67, v68)
						drawLegendarySpriteEffects(ui, unit8, unit13.image, v64, v77, unit14, v67, v68)

						if unit8 then
							v81, v82, v83, v84 = spawnVfxProgress(unit8)

							drawCustomSpawnImage(unit8, unit13, v64, v77, unit14, v33, v67, v68, v82, v83, v84, v79, v80)
						end

						if unit8 and ui.tooltip and ui.tooltip.isHighlighted and ui.tooltip.drawOutlineSprite and ui.tooltip:isHighlighted("roster", unit8) then
							ui.tooltip:drawOutlineSprite(unit13, v54, v53, v77, unit14, v67, v68, symbolGradeColor(ui, unit8), nil, unit8)
						end

						if unit8 and unit8.absorbSweep then
							_G.__slotDrawAbsorbSweepSprite(unit13.image, v64, v77, unit14, v67, v68, (unit13.frameH or 32) * v68, unit8.absorbSweep)
						elseif unit8 and unit8.absorbFlash then
							v81 = clamp((unit8.absorbFlash.t or 0) / (unit8.absorbFlash.dur or 0.5), 0, 1)
							v82 = nil

							if unit8.absorbFlash.mode ~= "promote" then
								v84 = v81 * (unit8.absorbFlash.flashes or 1)
								v82 = (1 - v81) * (1 - math.abs(v84 - math.floor(v84) - 0.5) * 2)
							else
								v82 = math.pow(v81, 0.6)
							end

							if v82 > 0.001 and getWhiteFlashShader() then
								love.graphics.setShader(v83)
								v83:send("u_intensity", v82)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(unit13.image, v64, v77, unit14, 0, v67, v68)
								love.graphics.setShader()
							end
						end

						if unit8 and unit8.promoteVis then
							v84, v85 = fn362(unit13)

							pulseScale(math.floor(v77 + unit13.frameW * v67 * 0.5 + 0.5), unit10 + v33 - 1 + 1, v33, unit8.promoteVis, unit8.rank or 1, {
								w = v84,
								h = v85,
								s = math.abs(v67) * v59,
								yoff = ui.battle and ui.battle.shadow and ui.battle.shadow.yOffsetPx or 0
							})
						end

						unit11 = true
					end
				end

				if not unit11 then
					M.drawSymbol(v48, unit9, unit10, v33, p4)
				end

				__slotEndStage4PuddleSprite(unit8)
				require("src.ui.effects").roster_sprite.after(p3, unit8)

				if ui.tooltip and ui.tooltip.isHighlighted and unit8 and ui.tooltip:isHighlighted("roster", unit8) then
					unit12 = 1
					unit13 = nil
					unit13 = (v48 ~= "W" or not p4 or not p4.units or (not unit8 or not unit8.subclass or not p4.units[unit8.subclass] or p4.units[unit8.subclass]) and (not unit8 or not unit8.subclassName or not p4.units[unit8.subclassName] or p4.units[unit8.subclassName]) and miniUnitSprite(p4, v48, unit8 and unit8.rank)) and (v48 ~= "A" or not p4 or not p4.units or (not unit8 or not unit8.subclassKey or not p4.units[unit8.subclassKey] or p4.units[unit8.subclassKey]) and (not unit8 or not unit8.subclassName or not p4.units[unit8.subclassName] or p4.units[unit8.subclassName]) and miniUnitSprite(p4, "A", unit8 and unit8.rank)) and (v48 ~= "S" or not p4 or not p4.units or (not unit8 or not unit8.subclassKey or not p4.units[unit8.subclassKey] or p4.units[unit8.subclassKey]) and (not unit8 or not unit8.subclassName or not p4.units[unit8.subclassName] or p4.units[unit8.subclassName]) and (not unit8 or not unit8.subclass or not p4.units[unit8.subclass] or p4.units[unit8.subclass]) and miniUnitSprite(p4, "S", unit8 and unit8.rank)) and (v48 ~= "M" or not p4 or not p4.units or (not unit8 or not unit8.subclassKey or not p4.units[unit8.subclassKey] or p4.units[unit8.subclassKey]) and (not unit8 or not unit8.subclassName or not p4.units[unit8.subclassName] or p4.units[unit8.subclassName]) and (not unit8 or not unit8.subclass or not p4.units[unit8.subclass] or p4.units[unit8.subclass]) and miniUnitSprite(p4, "M", unit8 and unit8.rank)) and (v48 ~= "H" or not p4 or not p4.units or (not unit8 or not unit8.subclassKey or not p4.units[unit8.subclassKey] or p4.units[unit8.subclassKey]) and (not unit8 or not unit8.subclassName or not p4.units[unit8.subclassName] or p4.units[unit8.subclassName]) and (not unit8 or not unit8.subclass or not p4.units[unit8.subclass] or p4.units[unit8.subclass]) and miniUnitSprite(p4, "H", unit8 and unit8.rank)) and (v48 ~= "D" or not p4 or not p4.units or (not unit8 or not unit8.subclass or not p4.units[unit8.subclass] or p4.units[unit8.subclass]) and (not unit8 or not unit8.subclassName or not p4.units[unit8.subclassName] or p4.units[unit8.subclassName]) and (not unit8 or not unit8.subclassKey or not p4.units[unit8.subclassKey] or p4.units[unit8.subclassKey]) and miniUnitSprite(p4, "D", unit8 and unit8.rank, unit8 and unit8.subclass, unit8 and unit8.grade)) and miniUnitSprite(p4, v48, unit8 and unit8.rank, unit8 and (unit8.subclassKey or unit8.subclassName or unit8.subclass))
					v63 = math.floor(unit7) - math.floor(v33 / 2)
					v64 = unit13 and fn364(unit8, unit13, v33) or 0

					if unit13 and unit13.pixelScaleBase then
						v65 = unit13.frameH * getUniformSpriteAnchor(v33, unit13)
						v63 = unit10 + v33 - v65
						v64 = fn364(unit8, unit13, v65)
					end

					if unit13 and (unit8.isGuardianGolem or type(v48) == "string" and v48:find("ENEMY_") or require("src.ui.widgets").sprite_anchor.quantized(v48, unit13)) and unit13.frameW and unit13.frameH then
						v65 = v33 / (unit13.frameW > 0 and unit13.frameW or 32)
						v66 = nil
						v67 = (unit13.frameH or 32) * ((v48 ~= "D" and v48 ~= "M" or (not unit13.frameW or unit13.frameW < 48) and (not unit13.frameH or unit13.frameH < 48) or math.max(1, math.ceil(v65 - 1e-06))) and (not require("src.ui.widgets").sprite_anchor.isEnemySym(v48) or require("src.ui.widgets").sprite_anchor.enemyScale(v33)) and math.max(1, math.floor(v65 + 0.5)))
						v63 = math.floor(unit10 + v33 - v67 + 0.5)
						v64 = fn364(unit8, unit13, v67)

						if v48 == "D" then
							v63 = v63 - 4
						end
					end

					if getUnitSubclass(unit8, unit13, p4) then
						v66, v67 = getMagnusSpriteOffset(ui, math.abs(getUniformSpriteAnchor(v33, unit13)))
						v63 = v63 + v67 - 6
					end

					if (unit8.subclass == "크러셔" or unit8.subclassName == "크러셔") and v64 <= 1 then
						v64 = -2 * v33 / 32
					end

					v65 = v63 + v64
					v66 = unit6

					if unit13 and unit13.frameW and unit13.frameH then
						v67 = unit9
						v68 = nil

						if type(v48) ~= "string" or not v48:find("ENEMY_") then
							v67 = unit9 + -math.floor(v33 * (v55 - 1) / 2 + 0.5) + math.floor((v33 - unit13.frameW * getUniformSpriteAnchor(v33, unit13) * v55) / 2 + 0.5)

							if unit13.pixelScaleBase then
								v67 = unit9 + v72
							end
						else
							v69 = require("src.ui.widgets").sprite_anchor.enemyScale(v33)
							v71 = unit13.frameW * v69
							v67 = unit9 + math.floor((v33 - v71) / 2 + 0.5) + -math.floor((unit13.frameW * v69 * v55 - v71) / 2 + 0.5)
						end

						v66 = math.floor(v67 + unit13.frameW * v68 * 0.5 + 0.5)
					end

					v67 = math.floor(v66 - v28 / 2 + 0.5)
					v68 = v65 - (v27 + fn347)

					if unit8 and (unit8.subclass == "글룸" or unit8.subclassName == "글룸" or unit8.subclassKey == "글룸") then
						v68 = v68 - math.floor(4 * v33 / 32 + 0.5)
					end

					if (unit8 and unit8.lift and unit8.lift.offset and math.floor(unit8.lift.offset + 0.5) or 0) + (unit8 and unit8._watchtowerSeatLift or 0) and v69 ~= 0 then
						v68 = v68 - v69
					end

					v24(v67, v68, unit12)
				end
			end

			require("src.ui.effects").roster_sprite.finish(p3, p2, v5 or v6)

			if not v5 and p3 and p3.vfx and #p3.vfx > 0 then
				for v44, unit5 in ipairs(p3.vfx) do
					if unit5.kind == "absorb" then
						unit6 = nil

						if unit5.sym == "W" then
							unit6 = p4 and p4.units and miniUnitSprite(p4, "W", nil)
						elseif unit5.sym == "A" then
							unit6 = p4 and p4.units and miniUnitSprite(p4, "A", nil)
						elseif unit5.sym == "S" then
							unit6 = p4 and p4.units and miniUnitSprite(p4, "S", nil)
						elseif unit5.sym == "M" then
							unit6 = p4 and p4.units and miniUnitSprite(p4, "M", nil)
						elseif unit5.sym == "H" then
							unit6 = p4 and p4.units and miniUnitSprite(p4, "H", nil)
						elseif unit5.sym == "D" then
							unit6 = p4 and p4.units and miniUnitSprite(p4, "D", nil)
						end

						if unit5.particles and #unit5.particles > 0 and unit6 and unit6.frameW then
							for unit9, unit10 in ipairs(unit5.particles) do
								if (unit10.age or 0) <= (unit10.life or 0.6) then
									v54 = math.max(0, math.min(1, unit11 / v53))

									love.graphics.setColor((unit10.r or 1) * (1 - v54) + (unit5.tint and unit5.tint[1] or 1) * v54, (unit10.g or 1) * (1 - v54) + (unit5.tint and unit5.tint[2] or 1) * v54, (unit10.b or 1) * (1 - v54) + (unit5.tint and unit5.tint[3] or 1) * v54, 1 - v54 * 0.8)

									unit13 = math.max(3, (unit10.size or 1) * v33 / (unit6.frameW or 32))

									love.graphics.rectangle("fill", math.floor(unit10.x - unit13 / 2 + 0.5), math.floor(unit10.y - unit13 / 2 + 0.5), unit13, unit13)
								end
							end

							love.graphics.setColor(1, 1, 1, 1)
						end
					elseif unit5.kind == "death" then
						unit7 = unit5.deathDur or 0
						v48 = unit5.t or 0
						unit8 = unit5.y or 0

						if (unit5.fallDur or 0) > 0 and v48 < unit6 then
							unit10 = unit5.startY or unit5.y or 0
							unit8 = unit10 + ((unit5.targetY or unit5.y or 0) - unit10) * clamp(v48 / unit6, 0, 1)
						elseif unit6 > 0 then
							unit8 = unit5.targetY or unit5.y or 0
						end

						unit9 = nil

						if p4 and p4.units then
							unit9 = (not unit5.subclass or not p4.units[unit5.subclass] or p4.units[unit5.subclass]) and miniUnitSprite(p4, unit5.sym, unit5.rank, unit5.subclass)
						end

						if unit9 and unit9.animations and unit9.animations.death and unit9.quads and unit9.quads.death then
							unit10 = unit9.animations.death.frames or 1

							if unit9.quads.death[math.max(1, math.min(unit10, math.floor(clamp(math.max(0, v48 - unit6) / math.max(0.001, unit7), 0, 1) * unit10 + 0.5)))] then
								v56 = nil
								v56 = ((unit5.sym ~= "D" or not ((unit9.frameW or 0) >= 40 or (unit9.frameH or 0) >= 40)) and not require("src.ui.widgets").sprite_anchor.quantized(unit5.sym, unit9) or ((unit9.frameW or 0) < 48 and (unit9.frameH or 0) < 48 or math.max(1, math.ceil(v58 - 1e-06))) and math.max(1, math.floor(v58 + 0.5))) and (not unit9.pixelScaleBase or getUniformSpriteAnchor(v33, unit9)) and (not require("src.ui.widgets").sprite_anchor.isEnemySym(unit5.sym) or require("src.ui.widgets").sprite_anchor.enemyScale(v33)) and math.max(1, math.floor(v33 / (unit9.frameH > 0 and unit9.frameH or 32) + 0.5))
								unit13 = unit9.frameW * v56
								v63 = unit9.frameH * v56
								v72 = math.floor((unit5.x or 0) - v33 / 2 + 0.5) + math.floor((v33 - unit13) / 2 + 0.5) + -math.floor((unit9.frameW * v56 - unit13) / 2 + 0.5)
								v73 = math.floor(unit8 - v33 / 2 + 0.5) + v33 - v63 + -math.floor((unit9.frameH * v56 - v63) / 2 + 0.5)

								if getUnitSubclass(unit5, unit9, p4) then
									v72 = v72 - idleCenterOffsetX(unit9, v56)
								end

								love.graphics.setColor(1, 1, 1, 1)
								drawCustomImage(ui, unit5, unit5.customImage ~= nil and unit5.customImage or unit9.image, v55, v72, v73, v58, v59, 0, nil, p3)
							end
						end
					end
				end
			end

			if p3._massAbsorbFX and not v5 and not v6 then
				require("src.ui.effects").mass_absorb.draw(p3)
			end
		else
			v32 = 32
			v33 = nil
			v33 = (not ui.battle or not ui.battle.allySize32 or ui.battle.allySize32 <= 0) and v32 * math.max(1, math.ceil(math.floor(math.min(v16, unit2) * 0.12 * (ui.battle and ui.battle.unitScale or 1)) / v32)) or math.max(v32, math.floor(ui.battle.allySize32 / v32) * v32)
			fn369 = __slotBuildBattleDrawList(p3, p4, v33, v33)

			if v5 or v6 then
				__slotClearBattleDrawScratch(fn369)
			end

			__slotUpdateStage4PuddleSinkList(p3, p2, fn369, v33, v34)
			__slotDrawBossSkillsBehind(p3)
			require("src.ui.effects").cosmic_pressure.beginFrame(p3)
			;(function ()
				local v3, v4, unit, unit2, v8, v9, v10, v11
				local v12, v13, v14, v15, v16, v17, v18, v19
				for v3, v4 in ipairs(fn369) do
					if v4.kind == "ally" then
						if v4.ref and unit.alive and not unit._venomMawTransition and p4 and p4.units and not require("src.ui.effects").wooden_watchtower.ownsShadow(p3, unit) then
							unit2 = nil

							if (unit.sym ~= "W" or (unit.subclass and p4.units[unit.subclass] or miniUnitSprite(p4, "W", unit.rank)) and p4.units[unit.subclass]) and (unit.sym ~= "A" or (not unit.subclassKey or not p4.units[unit.subclassKey] or p4.units[unit.subclassKey]) and (not unit.subclassName or not p4.units[unit.subclassName] or p4.units[unit.subclassName]) and (not unit.subclass or not p4.units[unit.subclass] or p4.units[unit.subclass]) and miniUnitSprite(p4, "A", unit.rank)) and (unit.sym ~= "S" or (not unit.subclassKey or not p4.units[unit.subclassKey] or p4.units[unit.subclassKey]) and (not unit.subclassName or not p4.units[unit.subclassName] or p4.units[unit.subclassName]) and (not unit.subclass or not p4.units[unit.subclass] or p4.units[unit.subclass]) and miniUnitSprite(p4, "S", unit.rank)) and (unit.sym ~= "M" or (not unit.subclassKey or not p4.units[unit.subclassKey] or p4.units[unit.subclassKey]) and (not unit.subclassName or not p4.units[unit.subclassName] or p4.units[unit.subclassName]) and (not unit.subclass or not p4.units[unit.subclass] or p4.units[unit.subclass]) and miniUnitSprite(p4, "M", unit.rank)) and (unit.sym ~= "H" or (not unit.subclassKey or not p4.units[unit.subclassKey] or p4.units[unit.subclassKey]) and (not unit.subclassName or not p4.units[unit.subclassName] or p4.units[unit.subclassName]) and (not unit.subclass or not p4.units[unit.subclass] or p4.units[unit.subclass]) and miniUnitSprite(p4, "H", unit and unit.rank)) and (unit.sym ~= "D" or (not unit.subclassKey or not p4.units[unit.subclassKey] or p4.units[unit.subclassKey]) and (not unit.subclassName or not p4.units[unit.subclassName] or p4.units[unit.subclassName]) and (not unit.subclass or not p4.units[unit.subclass] or p4.units[unit.subclass]) and miniUnitSprite(p4, "D", unit.rank, unit.subclass or unit.subclassName or unit.subclassKey, unit.grade)) and miniUnitSprite(p4, unit.sym, unit.rank, unit.subclassKey or unit.subclassName or unit.subclass) and unit2.frameW then
								v8 = math.max(1, math.floor(v33 / unit2.frameH + 0.5))

								if (unit.sym == "D" or unit.sym == "M") and (unit2.frameW and unit2.frameW >= 40 or unit2.frameH and unit2.frameH >= 40) then
									v9 = v33 / (unit2.frameW and unit2.frameW > 0 and unit2.frameW or 32)
									v8 = (unit2.frameW and unit2.frameW >= 48 or unit2.frameH and unit2.frameH >= 48 or math.max(1, math.floor(v9 + 0.5))) and math.max(1, math.ceil(v9 - 1e-06))
								end

								if unit.isFlameSpirit then
									v8 = v33 / (unit2.frameH or 32)
								end

								if unit2.pixelScaleBase then
									v8 = getUniformSpriteAnchor(v33, unit2)
								end

								if require("src.ui.widgets").sprite_anchor.isEnemySym(unit.sym) then
									v8 = require("src.ui.widgets").sprite_anchor.enemyScale(v33)
								end

								v9 = unit.sym == "H" and ui.battle and ui.battle.shadow and ui.battle.shadow.cavalryOffsetXPx or 0

								if unit.facing == -1 then
									v9 = -v9
								end

								v10 = 0
								v13 = math.floor((unit.x or 0) - v33 / 2) + v33 * 0.5
								v14 = math.floor((unit.y or 0) - v33 / 2) + v33
								v15 = unit.enlargeScale or 1

								if unit2.shadowFromIdleFoot then
									v13 = v13 + require("src.ui.widgets").sprite_anchor.footOffsetX(unit2, v8 * v15, 1)
								end

								v16 = 1

								if unit._shadowConsumed then
									v16 = math.max(0, 1 - (unit._shadowConsumedT or 0) / 0.8)
								end

								v17, v18 = __slotAirShadowModifiers(unit, v33)

								fn363(unit2, math.abs(v8) * v15 * v17, v13 + v9, v14, unit.dying, v16 * __slotStage4PuddleShadowAlpha(unit) * v18)
							end
						end
					elseif v4.kind == "projectile" and v4.ref and v4.ref.alive and v4.ref.ferretCourier then
						__slotDrawFerretCourierShadow(v4.ref, p4, v33, v20)
					elseif v4.ref and (unit.alive or unit._shadowConsumed) and p4 and p4.units and unit.skin and p4.units[unit.skin] and p4.units[unit.skin] and unit2.frameW then
						v9 = unit2.frameH * math.max(1, math.floor(v34 / 32 + 0.5))
						v10 = math.floor(unit.y + 0.5)
						v11 = unit.x
						v12 = nil

						if unit._greatswordRiderMarshLeap and unit._greatswordRiderMarshLeapGroundY ~= nil then
							v11 = tonumber(unit._greatswordRiderMarshLeapGroundX) or v11
							v10 = math.floor((tonumber(unit._greatswordRiderMarshLeapGroundY) or unit.y or 0) + 0.5)
						elseif unit._clawedDemonLeap and unit._clawedDemonLeapGroundY ~= nil then
							v11 = tonumber(unit._clawedDemonLeapGroundX) or v11
							v10 = math.floor((tonumber(unit._clawedDemonLeapGroundY) or unit.y or 0) + 0.5)
						elseif unit._highDemonDrive and unit._highDemonDriveGroundY ~= nil then
							v11 = tonumber(unit._highDemonDriveGroundX) or v11
							v10 = math.floor((tonumber(unit._highDemonDriveGroundY) or unit.y or 0) + 0.5)
						end

						v13 = math.floor(v10 - v9 / 2) + v9
						v14 = unit.enlargeScale or 1

						if unit2.shadowFootAnchor then
							v16 = -1
							v17 = v8 * v14

							if _G.Render2 and _G.Render2.getUnitVisualScale then
								v17 = v17 * _G.Render2.getUnitVisualScale(unit, v34)
							end

							v11 = v11 + ((tonumber(v15.x) or (unit2.frameW or 32) * 0.5) - (unit2.frameW or 32) * 0.5) * v17 * v16
							v13 = math.floor(v13 + ((tonumber(v15.y) or unit2.frameH or 32) - (unit2.frameH or 32)) * v17 + 0.5)
						end

						v16 = 1

						if unit._shadowConsumed then
							v16 = math.max(0, 1 - (unit._shadowConsumedT or 0) / 0.8)
						end

						v16 = v16 * __slotStage4PuddleShadowAlpha(unit)
						v17, v18 = __slotAirShadowModifiers(unit, v34, v12)
						v19 = v8 * v14 * v17

						if _G.Render2 and _G.Render2.getUnitShadowScale then
							v19 = _G.Render2.getUnitShadowScale(unit, v34, v19)
						end

						if not require("src.ui.endless_look").drawRingShadow(unit, unit2, v19, v11, v13, v16 * v18, v20) then
							fn363(unit2, v19, v11, v13, unit.dying, v16 * v18)
						end
					end
				end
			end)()

			if _G.Render2 and _G.Render2.drawItemEffectsBehind then
				_G.Render2.drawItemEffectsBehind(ui, p3)
			end

			fn375 = love.graphics.getBlendMode()

			love.graphics.setBlendMode("add")

			v38 = love.graphics.getLineWidth()
			v39 = ipairs
			v41 = p3.allies or {}

			for unit4, v43 in v39(v41) do
				if v43.alive and v43._healingRings then
					for unit7, v48 in ipairs(v43._healingRings) do
						unit8 = v48.t or 0

						if math.min(math.min(1, unit8 / 0.25), math.min(1, ((v48.dur or 2) - unit8) / 0.35)) > 0 then
							v56 = math.floor(v48.x + 0.5)
							unit = math.floor(v48.y + v33 * 0.5 + 0.5)
							v58 = 0.9 + 0.1 * math.abs(math.sin(unit8 * 2.5))
							v59 = math.floor(20 * v58 + 0.5)
							v60 = math.floor(6 * v58 + 0.5)

							if v48.kind == "HealingSanctuary" then
								unit12 = v59 * 1.5
								unit13 = v60 * 1.5

								love.graphics.setLineWidth(3)
								love.graphics.setColor(0.9, 0.8, 0.2, 0.5 * v58 * v53)
								love.graphics.ellipse("line", v56, unit, unit12, unit13)
								love.graphics.setLineWidth(1.5)
								love.graphics.setColor(1, 0.95, 0.5, 0.8 * v58 * v53)

								v66 = v56

								love.graphics.ellipse("line", v66, unit, math.floor(unit12 * 0.75 + 0.5), math.floor(unit13 * 0.75 + 0.5))

								for v66 = 0, 7 do
									v67 = v66 / 8 * math.pi * 2 - unit8 * 3
									v68 = v56 + math.cos(v67) * unit12
									v69 = unit + math.sin(v67) * unit13

									love.graphics.setColor(1, 1, 0.7, 0.9 * (0.6 + 0.4 * math.sin(unit8 * 5 + v66)) * v58 * v53)
									love.graphics.rectangle("fill", math.floor(v68 - 1.5), math.floor(v69 - 0.5), 3, 1)
									love.graphics.rectangle("fill", math.floor(v68 - 0.5), math.floor(v69 - 1.5), 1, 3)
								end

								love.graphics.setColor(1, 0.9, 0.3, 0.3 * v58 * v53)
								love.graphics.ellipse("fill", v56, unit, math.floor(unit12 * 0.4 + 0.5), math.floor(unit13 * 0.4 + 0.5))
							else
								love.graphics.setLineWidth(2)
								love.graphics.setColor(0.2, 1, 0.45, 0.4 * v58 * v53)
								love.graphics.ellipse("line", v56, unit, v59, v60)
								love.graphics.setLineWidth(1)
								love.graphics.setColor(0.5, 1, 0.65, 0.7 * v58 * v53)

								v64 = v56

								love.graphics.ellipse("line", v64, unit, math.floor(v59 * 0.7 + 0.5), math.floor(v60 * 0.7 + 0.5))

								for v64 = 0, 5 do
									v65 = v64 / 6 * math.pi * 2 + unit8 * 2

									love.graphics.setColor(0.4, 1, 0.6, 0.75 * (0.5 + 0.5 * math.sin(unit8 * 4 + v64)) * v58 * v53)
									love.graphics.rectangle("fill", math.floor(v56 + math.cos(v65) * v59 - 1), math.floor(unit + math.sin(v65) * v60 - 1), 2, 2)
								end
							end
						end
					end
				end
			end

			love.graphics.setLineWidth(v38)
			love.graphics.setBlendMode(fn375)
			love.graphics.setColor(1, 1, 1, 1)

			if __slotDrawBindingCircleRingsBehindUnits then
				__slotDrawBindingCircleRingsBehindUnits(p3)
			end

			if p3.effects then
				for v41, unit4 in ipairs(fn375) do
					if unit4.kind == "prime_unit" then
						v43 = math.max(0, math.min(1, (unit4.t or 0) / math.max(0.001, unit4.dur or 0.7)))
						unit5 = 1 - v43
						unit6 = (unit4.seed or 0) * 3
						unit7 = unit4.x
						unit8 = (unit4.baseY or unit4.y) - v43 * 22
						unit10 = 6

						love.graphics.setBlendMode("add")

						for v55 = 0, 5 - 1 do
							v58 = 4

							love.graphics.setColor(1, 0.32 + 0.2 * v43, 0.22, 0.85 * unit5)
							love.graphics.rectangle("fill", math.floor(unit7 + (v55 - (unit9 - 1) / 2) * unit10 + math.sin((v43 + v55) * 6 + unit6) * 1.2 - v58 / 2 + 0.5), math.floor(unit8 + math.sin(v43 * 10 + v55) * 1.5 - v58 / 2 + 0.5), v58, v58)
						end

						love.graphics.setColor(1, 0.3, 0.25, 0.3 * unit5)
						love.graphics.rectangle("fill", math.floor(unit7 - 2 + 0.5), math.floor(unit8 - 28 + 0.5), 4, 28)
						love.graphics.setBlendMode("alpha")
					end
				end
			end

			require("src.ui.effects").frontline_armor.drawGround(p3, fn369, v33)
			require("src.ui.effects").piper_mask_mark.drawGround(p3, fn369, v33)

			v40 = fn369
			v41 = v33

			require("src.ui.effects").spear_cyclone.drawBack(p3, v40, v41)
			__slotDrawEffectGrounds(p3)
			require("src.ui.effects").overlord_aura.drawGroundAll(p3)
			require("src.ui.effects").unit_spawn.drawDescentBeam()

			for v40, v41 in ipairs(fn369) do
				if v41.kind == "projectile" then
					drawStoneScene(ui, p2, p3, p4, v33, v5, false, v41.ref)
				elseif v41.kind == "ally" then
					require("src.ui.effects").crown_of_blades.draw(p3, v41.ref, v33, false)

					if _G.Render2 and _G.Render2.drawUnitWrapperPre then
						_G.Render2.drawUnitWrapperPre(unit4, v33)
					end

					__slotBeginStage4PuddleSprite(unit4, p2, v33)
					require("src.ui.effects").shadow_step.beginUnit(unit4)
					require("src.ui.effects").dimensional_duel.beginUnit(unit4)

					v44 = __slotBattleSpriteAirLift(unit4, v33)

					if unit4 and unit4.y and v44 > 0 then
						unit4.y = v43 - v44
					end

					__slotDrawSpaceWizardExchangeAura(unit4, v33, v43, p4)
					require("src.ui.effects").cosmic_pressure.beginUnit(unit4, v33, v44)

					unit5 = false
					unit6 = unit4.dying == true and unit4.anim and unit4.anim.name ~= "death"

					if unit4.sym == "W" and p4 and p4.units and (p4.units.MiniSwordMan or p4.units.MiniSwordMan02 or p4.units.MiniSwordMan03) then
						unit7 = nil

						if unit4.promoteVis and (unit4.promoteVis.t or 0) < (unit4.promoteVis.hold or 0.45) and unit4.promoteVis then
							if unit4.promoteVis.prevSubclassKey and p4.units[unit4.promoteVis.prevSubclassKey] then
								unit7 = p4.units[unit4.promoteVis.prevSubclassKey]
							elseif unit4.promoteVis.prevSubclassName and p4.units[unit4.promoteVis.prevSubclassName] then
								unit7 = p4.units[unit4.promoteVis.prevSubclassName]
							elseif unit4.promoteVis.prevSubclass and p4.units[unit4.promoteVis.prevSubclass] then
								unit7 = p4.units[unit4.promoteVis.prevSubclass]
							end
						end

						if not unit7 then
							v48 = false
							unit7 = (unit4.subclass and p4.units[unit4.subclass] or miniUnitSprite(p4, "W", unit4.rank, unit4.subclassKey or unit4.subclassName, unit4.grade)) and p4.units[unit4.subclass]
						end

						unit8 = unit4.anim and unit4.anim.name or "idle"

						if unit6 then
							unit8 = "death"
						end

						if unit7.quads[unit8] and unit7.quads[unit8][math.max(1, math.min(unit4.anim and unit4.anim.frame or 1, (unit7.animations[unit8] or unit7.animations.idle).frames))] then
							v53, v54 = getUniformSpriteAnchor(v33, unit7)
							v55, v56, unit, v58 = spawnVfxProgress(unit4)
							unit12 = not v48 and getUnitSubclass(unit4, unit7, p4)
							v65 = math.floor((unit4.promoteVis and unit4.promoteVis.prevX or unit4.x or 0) - unit7.frameW * v53 * 0.5 + 0 - (unit12 and idleCenterOffsetX(unit7, v53) or 0))
							v66 = math.floor((unit4.promoteVis and unit4.promoteVis.prevY or unit4.y or 0) - v33 / 2)

							if unit12 then
								v72, v73 = getMagnusSpriteOffset(ui, math.abs(v53))
								v65 = math.floor(v63 - v33 / 2) + math.floor((v33 - v60) / 2 + 0.5) - unit13 + v72
								v66 = ((not getUnitBounds(unit7, v54) or math.floor(math.floor(v64 - v33 / 2) + v33 - v71 + 0.5)) and v68) + v73
							end

							if unit4.hitShake and unit4.hitShake.t and unit4.hitShake.dur and math.floor((unit4.hitShake.amp or 2) * (1 - math.max(0, math.min(1, (unit4.hitShake.t or 0) / (unit4.hitShake.dur or 0.11)))) + 0.5) > 0 then
								v65 = v65 + v68 * (math.floor((unit4.hitShake.t or 0) * 60) % 2 == 0 and -1 or 1)
							end

							emptyDraw(unit4, v33, v56, unit, v58, v65 + unit7.frameW * v53 * 0.5, v66 + unit7.frameH * v54 * 0.5)
							love.graphics.setColor(1, 1, 1, v55)
							drawLanceExtension(ui, unit4, unit7.image, unit11, v65, v66, v53, v54)
							drawCustomImage(ui, unit4, unit7.image, unit11, v65, v66, v53, v54, 0, 0.55, p3)
							drawTimelessEffect(ui, unit4, unit7.image, unit11, v65, v66, v53, v54)
							drawLegendarySpriteEffects(ui, unit4, unit7.image, unit11, v65, v66, v53, v54)

							if (unit4 and unit4.jackpot5th) == true and unit7 and unit7.image and unit11 then
								v70 = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}

								if (v70.alpha ~= nil and v70.alpha or 0.32) > 0 and getPrismFoilShader() or nil then
									love.graphics.setShader(v72)

									v73 = (v70.angleDeg or 20) * math.pi / 180
									v76 = v70.cycleSec or 4

									v72:send("u_time", getPhasedSweepTime(love.timer.getTime(), unit4, v76))
									v72:send("u_alpha", v71)
									v72:send("u_dir", {
										math.cos(v73),
										math.sin(v73)
									})
									v72:send("u_cycle", v76)
									v72:send("u_scale", v70.scale or 2.5)

									v77 = v70.grain or {}
									unit14 = v70.film or {}

									v72:send("u_grainScale", v77.scale or 3)
									v72:send("u_grainAmp", v77.amp or 0.2)
									v72:send("u_filmFreq", unit14.freq or 2)
									v72:send("u_filmAmp", unit14.amp or 0.25)
									v72:send("u_specular", v70.specular or 0.35)
									v72:send("u_fresnelPow", v70.fresnelPow or 2.5)
									v72:send("u_colorGain", v70.colorGain or 1)
									v72:send("u_saturation", v70.saturation or 1)
									v72:send("u_mixBP", v70.mixBP or 0.55)

									v79, v80, v81, v82 = unit11:getViewport()
									v84 = unit7.image:getHeight()

									v72:send("u_frameUV", {
										unit7.image:getWidth() > 0 and v79 / v83 or 0,
										v84 > 0 and v80 / v84 or 0,
										v83 > 0 and v81 / v83 or 0,
										v84 > 0 and v82 / v84 or 0
									})
									love.graphics.setColor(1, 1, 1, 1)
									love.graphics.setBlendMode("add", "alphamultiply")
									require("src.ui.effects").grade_filter.draw(unit4, unit7.image, unit11, v65, v66, v53, v54, drawAwakeningBasicVisual)
									love.graphics.setBlendMode(love.graphics.getBlendMode())
									love.graphics.setShader()
								end
							end

							drawSpiritBlessing(unit4, unit7, unit11, v65, v66, v53, v54, v33, p3)
							drawForestFragment(unit4, unit7, unit11, v65, v66, v53, v54, v33, p3)
							drawBrickShield(unit4, unit7, unit11, v65, v66, v53, v54, v33, p3)
							drawCustomSpawnImage(unit4, unit7, unit11, v65, v66, v33, v53, v54, v56, unit, v58, v67, v68)
							drawFortifyEffect(ui, unit4, unit7, unit8, unit10, v65, v66, v53, v54)
							drawBraceEffect(ui, unit4, unit7, unit8, unit10, v65, v66, v53, v54)
							drawRelentlessEffect(ui, unit4, unit7, unit8, unit10, v65, v66, v53, v54)

							if unit4.dhGlow and unit4.dhGlow.t and unit4.dhGlow.dur and (1 - math.max(0, math.min(1, (unit4.dhGlow.t or 0) / (unit4.dhGlow.dur or 0.12)))) * 0.55 > 0.01 then
								v71 = unit4.dhGlow.color or ui and ui.battle and ui.battle.darkHarvestColor or {
									0.7,
									0.4,
									1
								}

								if getAlphaMaskTintShader() then
									love.graphics.setShader(v72)
									v72:send("u_tint", {
										v71[1] or 0.7,
										v71[2] or 0.4,
										v71[3] or 1
									})
									v72:send("u_alpha", v70)
									love.graphics.setColor(1, 1, 1, v55)
									drawCustomImage(ui, unit4, unit7.image, unit11, v65, v66, v53, v54, 0, 0.58, p3)
									love.graphics.setShader()
								end
							end

							if unit4.healPlus and unit4.healPlus.t and unit4.healPlus.dur and not _G.__slotDrawHealSpriteTint(unit4, unit7, unit11, v65, v66, v53, v54) then
								v70 = math.pow(1 - math.max(0, math.min(1, (unit4.healPlus.t or 0) / (unit4.healPlus.dur or 0.14))), 1.5)
								v71 = math.floor(unit4.x + 0.5)
								v72 = v66 + math.floor(unit7.frameH * v54 * 0.38) - math.floor((unit4.healPlus and unit4.healPlus.drift or 3) * math.pow(v69, 0.7) + 0.5)
								v74 = math.max(1, math.floor(math.abs(v53) + 0.5))

								if unit4.healPlus.scaleMul then
									v74 = math.max(1, math.floor(v74 * unit4.healPlus.scaleMul + 0.5))
								end

								v25(v71, v72, v74, unit4.healPlus.plusColor or {
									0.55,
									0.95,
									0.7
								}, v70)
							end

							if unit4.hitFlash and unit4.hitFlash.t and unit4.hitFlash.dur and (1 - math.max(0, math.min(1, unit4.hitFlash.t / unit4.hitFlash.dur))) * (ui.battle.hitFlashMaxAlpha or 0.6) > 0.001 then
								_G.__slotDrawHitFlashSprite(unit4, unit7.image, unit11, v70, v65, v66, 0, v53, v54)
							end

							if unit4.promoteVis then
								v72 = math.sin(clamp((unit4.promoteVis.t or 0) / (unit4.promoteVis.dur or 1.8), 0, 1) * math.pi) * (ui and ui.battle and ui.battle.promoteClimaxMaxAlpha or 0.85)

								if getWhiteFlashShader() and v72 > 0.001 then
									love.graphics.setShader(v69)
									v69:send("u_intensity", v72)
									love.graphics.setColor(1, 1, 1, 1)

									v73, v74, v75, v76, v77, unit14 = drawAwakeningBasicVisual(unit4, unit11, v65, v66, v53, v54)

									love.graphics.draw(unit7.image, unit11, v73, v74, 0, v75, v76, v77, unit14)
									love.graphics.setShader()
								end
							end

							if unit4.promoteVis then
								v70, v71 = fn362(unit7)

								pulseScale(math.floor(v65 + unit7.frameW * v53 * 0.5 + 0.5), math.floor(v66 + unit7.frameH * v54 + 0.5), v33, unit4.promoteVis, unit4.rank or 1, {
									w = v70,
									h = v71,
									s = math.abs(v53),
									yoff = ui.battle and ui.battle.shadow and ui.battle.shadow.yOffsetPx or 0
								})
							end

							unit5 = true
						end
					elseif unit4.sym == "A" and p4 and p4.units and (p4.units.MiniArcherMan or p4.units.MiniArcherMan02 or p4.units.MiniArcherMan03) then
						unit7 = nil
						unit7 = (not unit4.subclassKey or not p4.units[unit4.subclassKey] or p4.units[unit4.subclassKey]) and (not unit4.subclassName or not p4.units[unit4.subclassName] or p4.units[unit4.subclassName]) and miniUnitSprite(p4, "A", unit4.rank)
						v48 = unit4.anim and unit4.anim.name or "idle"

						if unit6 then
							v48 = "death"
						end

						if unit7.quads[v48] and unit7.quads[v48][math.max(1, math.min(unit4.anim and unit4.anim.frame or 1, (unit7.animations[v48] or unit7.animations.idle).frames))] then
							unit11, v53 = getUniformSpriteAnchor(v33, unit7)
							v54, v55, v56, unit = spawnVfxProgress(unit4)
							v59 = math.floor(unit4.x - v33 / 2 + 0)
							v60 = math.floor(unit4.y - v33 / 2)

							if unit7.pixelScaleBase then
								v59, v60 = require("src.ui.widgets").sprite_anchor.allyFrame(unit4, unit7, v33, ui.battle)
							end

							v59 = v59 + require("src.ui.effects").hollow_arrow.chargeOffset(unit4, unit11)

							if unit4.hitShake and unit4.hitShake.t and unit4.hitShake.dur and math.floor((unit4.hitShake.amp or 2) * (1 - math.max(0, math.min(1, (unit4.hitShake.t or 0) / (unit4.hitShake.dur or 0.11)))) + 0.5) > 0 then
								v59 = v59 + unit13 * (math.floor((unit4.hitShake.t or 0) * 60) % 2 == 0 and -1 or 1)
							end

							emptyDraw(unit4, v33, v55, v56, unit, v59 + unit7.frameW * unit11 * 0.5, v60 + unit7.frameH * v53 * 0.5)
							love.graphics.setColor(1, 1, 1, v54)
							drawLanceExtension(ui, unit4, unit7.image, unit10, v59, v60, unit11, v53)
							drawCustomImage(ui, unit4, unit7.image, unit10, v59, v60, unit11, v53, 0, 0.52, p3)
							drawTimelessEffect(ui, unit4, unit7.image, unit10, v59, v60, unit11, v53)
							drawLegendarySpriteEffects(ui, unit4, unit7.image, unit10, v59, v60, unit11, v53)

							if (unit4 and unit4.jackpot5th) == true and unit7 and unit7.image and unit10 then
								v64 = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}

								if (v64.alpha ~= nil and v64.alpha or 0.32) > 0 and getPrismFoilShader() or nil then
									love.graphics.setShader(v66)

									v67 = (v64.angleDeg or 20) * math.pi / 180
									v70 = v64.cycleSec or 4

									v66:send("u_time", getPhasedSweepTime(love.timer.getTime(), unit4, v70))
									v66:send("u_alpha", v65)
									v66:send("u_dir", {
										math.cos(v67),
										math.sin(v67)
									})
									v66:send("u_cycle", v70)
									v66:send("u_scale", v64.scale or 2.5)

									v71 = v64.grain or {}
									v72 = v64.film or {}

									v66:send("u_grainScale", v71.scale or 3)
									v66:send("u_grainAmp", v71.amp or 0.2)
									v66:send("u_filmFreq", v72.freq or 2)
									v66:send("u_filmAmp", v72.amp or 0.25)
									v66:send("u_specular", v64.specular or 0.35)
									v66:send("u_fresnelPow", v64.fresnelPow or 2.5)
									v66:send("u_colorGain", v64.colorGain or 1)
									v66:send("u_saturation", v64.saturation or 1)
									v66:send("u_mixBP", v64.mixBP or 0.55)

									v73, v74, v75, v76 = unit10:getViewport()
									unit14 = unit7.image:getHeight()

									v66:send("u_frameUV", {
										unit7.image:getWidth() > 0 and v73 / v77 or 0,
										unit14 > 0 and v74 / unit14 or 0,
										v77 > 0 and v75 / v77 or 0,
										unit14 > 0 and v76 / unit14 or 0
									})
									love.graphics.setColor(1, 1, 1, 1)
									love.graphics.setBlendMode("add", "alphamultiply")
									require("src.ui.effects").grade_filter.draw(unit4, unit7.image, unit10, v59, v60, unit11, v53, drawAwakeningBasicVisual)
									love.graphics.setBlendMode(love.graphics.getBlendMode())
									love.graphics.setShader()
								end
							end

							drawSpiritBlessing(unit4, unit7, unit10, v59, v60, unit11, v53, v33, p3)
							drawForestFragment(unit4, unit7, unit10, v59, v60, unit11, v53, v33, p3)
							drawBrickShield(unit4, unit7, unit10, v59, v60, unit11, v53, v33, p3)
							drawCustomSpawnImage(unit4, unit7, unit10, v59, v60, v33, unit11, v53, v55, v56, unit, unit12, unit13)
							drawFortifyEffect(ui, unit4, unit7, v48, unit9, v59, v60, unit11, v53)
							drawBraceEffect(ui, unit4, unit7, v48, unit9, v59, v60, unit11, v53)
							drawRelentlessEffect(ui, unit4, unit7, v48, unit9, v59, v60, unit11, v53)

							if unit4.dhGlow and unit4.dhGlow.t and unit4.dhGlow.dur and (1 - math.max(0, math.min(1, (unit4.dhGlow.t or 0) / (unit4.dhGlow.dur or 0.12)))) * 0.55 > 0.01 then
								v65 = unit4.dhGlow.color or ui and ui.battle and ui.battle.darkHarvestColor or {
									0.7,
									0.4,
									1
								}

								if getAlphaMaskTintShader() then
									love.graphics.setShader(v66)
									v66:send("u_tint", {
										v65[1] or 0.7,
										v65[2] or 0.4,
										v65[3] or 1
									})
									v66:send("u_alpha", v64)
									love.graphics.setColor(1, 1, 1, 1)
									love.graphics.draw(unit7.image, unit10, v59, v60, 0, unit11, v53)
									love.graphics.setShader()
								end
							end

							if unit4.healPlus and unit4.healPlus.t and unit4.healPlus.dur and not _G.__slotDrawHealSpriteTint(unit4, unit7, unit10, v59, v60, unit11, v53) then
								v64 = math.pow(1 - math.max(0, math.min(1, (unit4.healPlus.t or 0) / (unit4.healPlus.dur or 0.14))), 1.5)
								v65 = math.floor(unit4.x + 0.5)
								v66 = v60 + math.floor(unit7.frameH * v53 * 0.38) - math.floor((unit4.healPlus and unit4.healPlus.drift or 3) * math.pow(v63, 0.7) + 0.5)
								v68 = math.max(1, math.floor(math.abs(unit11) + 0.5))

								if unit4.healPlus.scaleMul then
									v68 = math.max(1, math.floor(v68 * unit4.healPlus.scaleMul + 0.5))
								end

								v25(v65, v66, v68, unit4.healPlus.plusColor or {
									0.55,
									0.95,
									0.7
								}, v64)
							end

							if unit4.hitFlash and unit4.hitFlash.t and unit4.hitFlash.dur and (1 - math.max(0, math.min(1, unit4.hitFlash.t / unit4.hitFlash.dur))) * (ui.battle.hitFlashMaxAlpha or 0.6) > 0.001 then
								_G.__slotDrawHitFlashSprite(unit4, unit7.image, unit10, v64, v59, v60, 0, unit11, v53)
							end

							if unit4.promoteVis then
								v66 = math.sin(clamp((unit4.promoteVis.t or 0) / (unit4.promoteVis.dur or 1.8), 0, 1) * math.pi) * (ui and ui.battle and ui.battle.promoteClimaxMaxAlpha or 0.85)

								if getWhiteFlashShader() and v66 > 0.001 then
									love.graphics.setShader(v63)
									v63:send("u_intensity", v66)
									love.graphics.setColor(1, 1, 1, 1)

									v67, v68, v69, v70, v71, v72 = drawAwakeningBasicVisual(unit4, unit10, v59, v60, unit11, v53)

									love.graphics.draw(unit7.image, unit10, v67, v68, 0, v69, v70, v71, v72)
									love.graphics.setShader()
								end
							end

							if unit4.promoteVis then
								v66, v67 = fn362(unit7)

								pulseScale(math.floor(unit4.x + 0.5), unit4.y - v33 / 2 + v33 - 1 + 1, v33, unit4.promoteVis, unit4.rank or 1, {
									w = v66,
									h = v67,
									s = math.abs(unit11),
									yoff = ui.battle and ui.battle.shadow and ui.battle.shadow.yOffsetPx or 0
								})
							end

							unit5 = true
						end
					elseif unit4.sym == "M" and p4 and p4.units and (p4.units.MiniMage or p4.units["암흑술사"] or p4.units["현자 엘프"]) then
						unit7 = nil
						unit7 = (not unit4.subclassKey or not p4.units[unit4.subclassKey] or p4.units[unit4.subclassKey]) and (not unit4.subclassName or not p4.units[unit4.subclassName] or p4.units[unit4.subclassName]) and (not unit4.subclass or not p4.units[unit4.subclass] or p4.units[unit4.subclass]) and miniUnitSprite(p4, "M", unit4.rank)
						v48 = unit4.anim and unit4.anim.name or "idle"

						if unit6 then
							v48 = "death"
						end

						if unit7.quads[v48] and unit7.quads[v48][math.max(1, math.min(unit4.anim and unit4.anim.frame or 1, (unit7.animations[v48] or unit7.animations.idle).frames))] then
							unit11, v53, v54, v55 = nil

							if unit4.isFlameSpirit then
								v56, v53 = getUniformSpriteAnchor(v33, unit7)
								v54 = math.floor(unit4.x - unit7.frameW * v56 * 0.5)
								v55 = math.floor(unit4.y - v33 * 0.5)
							elseif unit7.pixelScaleBase then
								unit11, v53 = getUniformSpriteAnchor(v33, unit7)
								v54, v55 = require("src.ui.widgets").sprite_anchor.allyFrame(unit4, unit7, v33, ui.battle)
							elseif unit7.frameW and unit7.frameW >= 40 or unit7.frameH and unit7.frameH >= 40 then
								v56 = v33 / (unit7.frameW > 0 and unit7.frameW or 32)
								unit = nil
								unit = ((not unit7.frameW or unit7.frameW < 48) and (not unit7.frameH or unit7.frameH < 48) or math.max(1, math.ceil(v56 - 1e-06))) and math.max(1, math.floor(v56 + 0.5))
								v54 = math.floor(unit4.x - unit7.frameW * unit / 2)
								v55 = math.floor(unit4.y - v33 / 2) + v33 - unit7.frameH * unit
							else
								unit11, v53 = getUniformSpriteAnchor(v33, unit7)
								v54 = math.floor(unit4.x - v33 / 2)
								v55 = math.floor(unit4.y - v33 / 2)
							end

							v56, unit, v58, v59 = spawnVfxProgress(unit4)
							v54, v55 = __slotApplyEnemyHitShake(unit4, v54 + require("src.game.unit_abilities").abyssal_ray.sway(unit4, unit11), v55)

							emptyDraw(unit4, v33, unit, v58, v59, v54 + unit7.frameW * unit11 * 0.5, v55 + unit7.frameH * v53 * 0.5)
							love.graphics.setColor(1, 1, 1, v56)
							drawLanceExtension(ui, unit4, unit7.image, unit10, v54, v55, unit11, v53)
							drawCustomImage(ui, unit4, unit7.image, unit10, v54, v55, unit11, v53, 0, 0.52, p3)
							drawTimelessEffect(ui, unit4, unit7.image, unit10, v54, v55, unit11, v53)
							drawLegendarySpriteEffects(ui, unit4, unit7.image, unit10, v54, v55, unit11, v53)

							if (unit4 and unit4.jackpot5th) == true and unit7 and unit7.image and unit10 then
								v63 = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}

								if (v63.alpha ~= nil and v63.alpha or 0.32) > 0 and getPrismFoilShader() or nil then
									love.graphics.setShader(v65)

									v66 = (v63.angleDeg or 20) * math.pi / 180
									v69 = v63.cycleSec or 4

									v65:send("u_time", getPhasedSweepTime(love.timer.getTime(), unit4, v69))
									v65:send("u_alpha", v64)
									v65:send("u_dir", {
										math.cos(v66),
										math.sin(v66)
									})
									v65:send("u_cycle", v69)
									v65:send("u_scale", v63.scale or 2.5)

									v70 = v63.grain or {}
									v71 = v63.film or {}

									v65:send("u_grainScale", v70.scale or 3)
									v65:send("u_grainAmp", v70.amp or 0.2)
									v65:send("u_filmFreq", v71.freq or 2)
									v65:send("u_filmAmp", v71.amp or 0.25)
									v65:send("u_specular", v63.specular or 0.35)
									v65:send("u_fresnelPow", v63.fresnelPow or 2.5)
									v65:send("u_colorGain", v63.colorGain or 1)
									v65:send("u_saturation", v63.saturation or 1)
									v65:send("u_mixBP", v63.mixBP or 0.55)

									v72, v73, v74, v75 = unit10:getViewport()
									v77 = unit7.image:getHeight()

									v65:send("u_frameUV", {
										unit7.image:getWidth() > 0 and v72 / v76 or 0,
										v77 > 0 and v73 / v77 or 0,
										v76 > 0 and v74 / v76 or 0,
										v77 > 0 and v75 / v77 or 0
									})
									love.graphics.setColor(1, 1, 1, 1)
									love.graphics.setBlendMode("add", "alphamultiply")
									require("src.ui.effects").grade_filter.draw(unit4, unit7.image, unit10, v54, v55, unit11, v53, drawAwakeningBasicVisual)
									love.graphics.setBlendMode(love.graphics.getBlendMode())
									love.graphics.setShader()
								end
							end

							drawSpiritBlessing(unit4, unit7, unit10, v54, v55, unit11, v53, v33, p3)
							drawForestFragment(unit4, unit7, unit10, v54, v55, unit11, v53, v33, p3)
							drawBrickShield(unit4, unit7, unit10, v54, v55, unit11, v53, v33, p3)
							drawCustomSpawnImage(unit4, unit7, unit10, v54, v55, v33, unit11, v53, unit, v58, v59, v60, unit12)
							drawFortifyEffect(ui, unit4, unit7, v48, unit9, v54, v55, unit11, v53)
							drawBraceEffect(ui, unit4, unit7, v48, unit9, v54, v55, unit11, v53)
							drawRelentlessEffect(ui, unit4, unit7, v48, unit9, v54, v55, unit11, v53)

							if unit4.dhGlow and unit4.dhGlow.t and unit4.dhGlow.dur and (1 - math.max(0, math.min(1, (unit4.dhGlow.t or 0) / (unit4.dhGlow.dur or 0.12)))) * 0.55 > 0.01 then
								v64 = unit4.dhGlow.color or ui and ui.battle and ui.battle.darkHarvestColor or {
									0.7,
									0.4,
									1
								}

								if getAlphaMaskTintShader() then
									love.graphics.setShader(v65)
									v65:send("u_tint", {
										v64[1] or 0.7,
										v64[2] or 0.4,
										v64[3] or 1
									})
									v65:send("u_alpha", v63)
									love.graphics.setColor(1, 1, 1, 1)
									love.graphics.draw(unit7.image, unit10, v54, v55, 0, unit11, v53)
									love.graphics.setShader()
								end
							end

							if unit4.healPlus and unit4.healPlus.t and unit4.healPlus.dur and not _G.__slotDrawHealSpriteTint(unit4, unit7, unit10, v54, v55, unit11, v53) then
								v63 = math.pow(1 - math.max(0, math.min(1, (unit4.healPlus.t or 0) / (unit4.healPlus.dur or 0.14))), 1.5)
								v64 = math.floor(unit4.x + 0.5)
								v65 = v55 + math.floor(unit7.frameH * v53 * 0.38) - math.floor((unit4.healPlus and unit4.healPlus.drift or 3) * math.pow(unit13, 0.7) + 0.5)
								v67 = math.max(1, math.floor(math.abs(unit11) + 0.5))

								if unit4.healPlus.scaleMul then
									v67 = math.max(1, math.floor(v67 * unit4.healPlus.scaleMul + 0.5))
								end

								v25(v64, v65, v67, unit4.healPlus.plusColor or {
									0.55,
									0.95,
									0.7
								}, v63)
							end

							if unit4.hitFlash and unit4.hitFlash.t and unit4.hitFlash.dur and (1 - math.max(0, math.min(1, unit4.hitFlash.t / unit4.hitFlash.dur))) * (ui.battle.hitFlashMaxAlpha or 0.6) > 0.001 then
								_G.__slotDrawHitFlashSprite(unit4, unit7.image, unit10, v63, v54, v55, 0, unit11, v53)
							end

							if unit4.promoteVis then
								v65 = math.sin(clamp((unit4.promoteVis.t or 0) / (unit4.promoteVis.dur or 1.8), 0, 1) * math.pi) * (ui and ui.battle and ui.battle.promoteClimaxMaxAlpha or 0.85)

								if getWhiteFlashShader() and v65 > 0.001 then
									love.graphics.setShader(unit13)
									unit13:send("u_intensity", v65)
									love.graphics.setColor(1, 1, 1, 1)

									v66, v67, v68, v69, v70, v71 = drawAwakeningBasicVisual(unit4, unit10, v54, v55, unit11, v53)

									love.graphics.draw(unit7.image, unit10, v66, v67, 0, v68, v69, v70, v71)
									love.graphics.setShader()
								end
							end

							if unit4.promoteVis then
								v65, v66 = fn362(unit7)

								pulseScale(math.floor(unit4.x + 0.5), unit4.y - v33 / 2 + v33 - 1 + 1, v33, unit4.promoteVis, unit4.rank or 1, {
									w = v65,
									h = v66,
									s = math.abs(unit11),
									yoff = ui.battle and ui.battle.shadow and ui.battle.shadow.yOffsetPx or 0
								})
							end

							unit5 = true
						end
					elseif unit4.sym == "D" and p4 and p4.units and p4.units["결투사"] then
						unit7 = nil
						unit7 = require("src.ui.effects").fallen_wings.asset(unit4, (not unit4.subclassKey or not p4.units[unit4.subclassKey] or p4.units[unit4.subclassKey]) and (not unit4.subclassName or not p4.units[unit4.subclassName] or p4.units[unit4.subclassName]) and (not unit4.subclass or not p4.units[unit4.subclass] or p4.units[unit4.subclass]) and miniUnitSprite(p4, "D", unit4.rank, unit4.subclass or unit4.subclassName or unit4.subclassKey, unit4.grade))
						v48 = unit4.anim and unit4.anim.name or "idle"

						if unit6 then
							v48 = "death"
						end

						if unit7.quads[v48] and unit7.quads[v48][math.max(1, math.min(unit4.anim and unit4.anim.frame or 1, (unit7.animations[v48] or unit7.animations.idle).frames))] then
							unit11, v53, v54, v55 = nil

							if unit7.pixelScaleBase then
								unit11, v53 = getUniformSpriteAnchor(v33, unit7)
								v54, v55 = require("src.ui.widgets").sprite_anchor.allyFrame(unit4, unit7, v33, ui.battle)
							elseif unit7.frameW and unit7.frameW >= 40 or unit7.frameH and unit7.frameH >= 40 then
								v56 = v33 / (unit7.frameW > 0 and unit7.frameW or 32)
								unit = nil
								unit = ((not unit7.frameW or unit7.frameW < 48) and (not unit7.frameH or unit7.frameH < 48) or math.max(1, math.ceil(v56 - 1e-06))) and math.max(1, math.floor(v56 + 0.5))
								v54 = math.floor(unit4.x - unit7.frameW * unit / 2)
								v55 = math.floor(unit4.y - v33 / 2) + v33 - unit7.frameH * unit
							else
								unit11, v53 = getUniformSpriteAnchor(v33, unit7)
								v54 = math.floor(unit4.x - v33 / 2)
								v55 = math.floor(unit4.y - v33 / 2)
							end

							v56, unit, v58, v59 = spawnVfxProgress(unit4)

							if unit4.hitShake and unit4.hitShake.t and unit4.hitShake.dur and math.floor((unit4.hitShake.amp or 2) * (1 - math.max(0, math.min(1, (unit4.hitShake.t or 0) / (unit4.hitShake.dur or 0.11)))) + 0.5) > 0 then
								v54 = v54 + unit12 * (math.floor((unit4.hitShake.t or 0) * 60) % 2 == 0 and -1 or 1)
							end

							emptyDraw(unit4, v33, unit, v58, v59, v54 + unit7.frameW * unit11 * 0.5, v55 + unit7.frameH * v53 * 0.5)
							love.graphics.setColor(1, 1, 1, v56)
							drawLanceExtension(ui, unit4, unit7.image, unit10, v54, v55, unit11, v53)
							drawCustomImage(ui, unit4, unit7.image, unit10, v54, v55, unit11, v53, 0, 0.52, p3)
							drawTimelessEffect(ui, unit4, unit7.image, unit10, v54, v55, unit11, v53)
							drawLegendarySpriteEffects(ui, unit4, unit7.image, unit10, v54, v55, unit11, v53)

							if (unit4 and unit4.jackpot5th) == true and unit7 and unit7.image and unit10 then
								v63 = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}

								if (v63.alpha ~= nil and v63.alpha or 0.32) > 0 and getPrismFoilShader() or nil then
									love.graphics.setShader(v65)

									v66 = (v63.angleDeg or 20) * math.pi / 180
									v69 = v63.cycleSec or 4

									v65:send("u_time", getPhasedSweepTime(love.timer.getTime(), unit4, v69))
									v65:send("u_alpha", v64)
									v65:send("u_dir", {
										math.cos(v66),
										math.sin(v66)
									})
									v65:send("u_cycle", v69)
									v65:send("u_scale", v63.scale or 2.5)

									v70 = v63.grain or {}
									v71 = v63.film or {}

									v65:send("u_grainScale", v70.scale or 3)
									v65:send("u_grainAmp", v70.amp or 0.2)
									v65:send("u_filmFreq", v71.freq or 2)
									v65:send("u_filmAmp", v71.amp or 0.25)
									v65:send("u_specular", v63.specular or 0.35)
									v65:send("u_fresnelPow", v63.fresnelPow or 2.5)
									v65:send("u_colorGain", v63.colorGain or 1)
									v65:send("u_saturation", v63.saturation or 1)
									v65:send("u_mixBP", v63.mixBP or 0.55)

									v72, v73, v74, v75 = unit10:getViewport()
									v77 = unit7.image:getHeight()

									v65:send("u_frameUV", {
										unit7.image:getWidth() > 0 and v72 / v76 or 0,
										v77 > 0 and v73 / v77 or 0,
										v76 > 0 and v74 / v76 or 0,
										v77 > 0 and v75 / v77 or 0
									})
									love.graphics.setColor(1, 1, 1, 1)
									love.graphics.setBlendMode("add", "alphamultiply")
									require("src.ui.effects").grade_filter.draw(unit4, unit7.image, unit10, v54, v55, unit11, v53, drawAwakeningBasicVisual)
									love.graphics.setBlendMode(love.graphics.getBlendMode())
									love.graphics.setShader()
								end
							end

							drawSpiritBlessing(unit4, unit7, unit10, v54, v55, unit11, v53, v33, p3)
							drawBrickShield(unit4, unit7, unit10, v54, v55, unit11, v53, v33, p3)
							drawCustomSpawnImage(unit4, unit7, unit10, v54, v55, v33, unit11, v53, unit, v58, v59, v60, unit12)
							drawFortifyEffect(ui, unit4, unit7, v48, unit9, v54, v55, unit11, v53)
							drawBraceEffect(ui, unit4, unit7, v48, unit9, v54, v55, unit11, v53)
							drawRelentlessEffect(ui, unit4, unit7, v48, unit9, v54, v55, unit11, v53)

							if unit4.healPlus and unit4.healPlus.t and unit4.healPlus.dur and not _G.__slotDrawHealSpriteTint(unit4, unit7, unit10, v54, v55, unit11, v53) then
								v63 = math.pow(1 - math.max(0, math.min(1, (unit4.healPlus.t or 0) / (unit4.healPlus.dur or 0.14))), 1.5)
								v64 = math.floor(unit4.x + 0.5)
								v65 = v55 + math.floor(unit7.frameH * v53 * 0.38) - math.floor((unit4.healPlus and unit4.healPlus.drift or 3) * math.pow(unit13, 0.7) + 0.5)
								v67 = math.max(1, math.floor(math.abs(unit11) + 0.5))

								if unit4.healPlus.scaleMul then
									v67 = math.max(1, math.floor(v67 * unit4.healPlus.scaleMul + 0.5))
								end

								v25(v64, v65, v67, unit4.healPlus.plusColor or {
									0.55,
									0.95,
									0.7
								}, v63)
							end

							if unit4.hitFlash and unit4.hitFlash.t and unit4.hitFlash.dur and (1 - math.max(0, math.min(1, unit4.hitFlash.t / unit4.hitFlash.dur))) * (ui.battle.hitFlashMaxAlpha or 0.6) > 0.001 then
								_G.__slotDrawHitFlashSprite(unit4, unit7.image, unit10, v63, v54, v55, 0, unit11, v53)
							end

							if unit4.promoteVis then
								v65 = math.sin(clamp((unit4.promoteVis.t or 0) / (unit4.promoteVis.dur or 1.8), 0, 1) * math.pi) * (ui and ui.battle and ui.battle.promoteClimaxMaxAlpha or 0.85)

								if getWhiteFlashShader() and v65 > 0.001 then
									love.graphics.setShader(unit13)
									unit13:send("u_intensity", v65)
									love.graphics.setColor(1, 1, 1, 1)

									v66, v67, v68, v69, v70, v71 = drawAwakeningBasicVisual(unit4, unit10, v54, v55, unit11, v53)

									love.graphics.draw(unit7.image, unit10, v66, v67, 0, v68, v69, v70, v71)
									love.graphics.setShader()
								end
							end

							if unit4.promoteVis then
								v65, v66 = fn362(unit7)

								pulseScale(math.floor(unit4.x + 0.5), unit4.y - v33 / 2 + v33 - 1 + 1, v33, unit4.promoteVis, unit4.rank or 1, {
									w = v65,
									h = v66,
									s = math.abs(unit11),
									yoff = ui.battle and ui.battle.shadow and ui.battle.shadow.yOffsetPx or 0
								})
							end

							unit5 = true
						end
					elseif unit4.sym == "H" and p4 and p4.units then
						unit7 = nil
						unit7 = (not unit4.subclassKey or not p4.units[unit4.subclassKey] or p4.units[unit4.subclassKey]) and (not unit4.subclassName or not p4.units[unit4.subclassName] or p4.units[unit4.subclassName]) and (not unit4.subclass or not p4.units[unit4.subclass] or p4.units[unit4.subclass]) and miniUnitSprite(p4, "H", unit4 and unit4.rank) or p4.units["기병"]
						v48 = unit4.anim and unit4.anim.name or "idle"

						if unit6 then
							v48 = "death"
						end

						if unit7.quads[v48] and unit7.quads[v48][math.max(1, math.min(unit4.anim and unit4.anim.frame or 1, (unit7.animations[v48] or unit7.animations.idle).frames))] then
							unit11, v53 = getUniformSpriteAnchor(v33, unit7)
							v54, v55, v56, unit = spawnVfxProgress(unit4)
							v58 = math.floor(unit4.x - v33 / 2)
							v59 = math.floor(unit4.y - v33 / 2)

							if unit4.hitShake and unit4.hitShake.t and unit4.hitShake.dur and math.floor((unit4.hitShake.amp or 2) * (1 - math.max(0, math.min(1, (unit4.hitShake.t or 0) / (unit4.hitShake.dur or 0.11)))) + 0.5) > 0 then
								v58 = v58 + unit12 * (math.floor((unit4.hitShake.t or 0) * 60) % 2 == 0 and -1 or 1)
							end

							if unit4._assaultStrikeFlashActive and unit4.skill and (unit4.skill.kind == "AssaultStrike" or unit4.skill.kind == "FrenziedAssault") then
								v58 = v58 + (math.floor((unit4._assaultStrikeHoldT or 0) * 36) % 4 == 0 and -1 or unit12 % 4 == 2 and 1 or 0)
								v59 = v59 + (unit12 % 6 == 1 and -1 or unit12 % 6 == 4 and 1 or 0)
							end

							emptyDraw(unit4, v33, v55, v56, unit, v58 + unit7.frameW * unit11 * 0.5, v59 + unit7.frameH * v53 * 0.5)
							love.graphics.setColor(1, 1, 1, v54)
							drawLanceExtension(ui, unit4, unit7.image, unit10, v58, v59, unit11, v53)
							drawCustomImage(ui, unit4, unit7.image, unit10, v58, v59, unit11, v53, 0, 0.55, p3)
							drawTimelessEffect(ui, unit4, unit7.image, unit10, v58, v59, unit11, v53)
							drawLegendarySpriteEffects(ui, unit4, unit7.image, unit10, v58, v59, unit11, v53)

							if (unit4._assaultStrikeFlashActive or unit4._pendingAssaultStrike and unit4.skill and (unit4.skill.kind == "AssaultStrike" or unit4.skill.kind == "FrenziedAssault")) and unit7 and unit7.image and unit10 and _G.__slotGetCavalryAssaultWeaponShader and _G.__slotGetCavalryAssaultWeaponShader() then
								v63:send("u_alpha", math.max(0.48, 0.72 + 0.28 * math.sin((love.timer.getTime() or 0) * 13 + (unit4._assaultStrikeHoldT or 0) * 4)))
								v63:send("u_color", {
									1,
									0,
									0
								})

								if unit4.skill and unit4.skill.kind == "FrenziedAssault" then
									v63:send("u_palette0", {
										0.47843137254901963,
										0.47843137254901963,
										0.47843137254901963
									})
									v63:send("u_palette1", {
										0.9019607843137255,
										0.7137254901960784,
										0.14901960784313725
									})
									v63:send("u_palette2", {
										0.3215686274509804,
										0.3215686274509804,
										0.3215686274509804
									})
									v63:send("u_palette3", {
										0.7215686274509804,
										0.5529411764705883,
										0.043137254901960784
									})
								else
									v63:send("u_palette0", {
										0.4117647058823529,
										0.403921568627451,
										0.403921568627451
									})
									v63:send("u_palette1", {
										0.5450980392156862,
										0.5411764705882353,
										0.5411764705882353
									})
									v63:send("u_palette2", {
										0.6666666666666666,
										0.6588235294117647,
										0.6588235294117647
									})
									v63:send("u_palette3", {
										0.5019607843137255,
										0.5019607843137255,
										0.5019607843137255
									})
								end

								love.graphics.setShader(v63)
								love.graphics.setBlendMode("alpha", "alphamultiply")
								love.graphics.setColor(1, 1, 1, 1)

								v67, v68, v69, v70, v71, v72 = drawAwakeningBasicVisual(unit4, unit10, v58, v59, unit11, v53)

								love.graphics.draw(unit7.image, unit10, v67, v68, 0, v69, v70, v71, v72)
								love.graphics.setBlendMode(love.graphics.getBlendMode())
								love.graphics.setShader()
							end

							if unit4.skill and unit4.skill.kind == "AssaultBarrier" and (unit4.skill.state == "active" or unit4._pendingAssaultGuard) and unit7 and unit7.image and unit10 and _G.__slotGetHighElfBarrierPaletteFlashShader and _G.__slotGetHighElfBarrierPaletteFlashShader() then
								love.graphics.setShader(v63)
								v63:send("u_target", {
									0.16862745098039217,
									0.1607843137254902,
									0.1568627450980392
								})
								v63:send("u_flash", {
									1,
									0.97,
									0.78
								})
								v63:send("u_tolerance", 0.018)
								v63:send("u_alpha", 0.24 + 0.66 * (0.5 + 0.5 * math.sin((love.timer.getTime() or 0) * 10 + (unit4._assaultGuardHoldT or 0) * 4)))
								love.graphics.setColor(1, 1, 1, 1)

								v68, v69, v70, v71, v72, v73 = drawAwakeningBasicVisual(unit4, unit10, v58, v59, unit11, v53)

								love.graphics.draw(unit7.image, unit10, v68, v69, 0, v70, v71, v72, v73)
								love.graphics.setShader()
							end

							if unit4.skill and unit4.skill.kind == "WindSprint" and unit4.skill.active == true and unit7 and unit7.image and unit10 then
								v63 = getGoldOutlinePulseShader()

								love.graphics.setShader(v63)
								v63:send("u_lumaThresh", 0.25)
								v63:send("u_time", getShaderTime())
								v63:send("u_freq", 3)
								v63:send("u_base", {
									0.17,
									0.16,
									0.16
								})
								v63:send("u_peak", {
									0.8,
									0.75,
									0.75
								})
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(unit7.image, unit10, v58, v59, 0, unit11, v53)
								love.graphics.setShader()
							end

							if (unit4 and unit4.jackpot5th) == true and unit7 and unit7.image and unit10 then
								v63 = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}

								if (v63.alpha ~= nil and v63.alpha or 0.32) > 0 and getPrismFoilShader() or nil then
									love.graphics.setShader(v65)

									v66 = (v63.angleDeg or 20) * math.pi / 180
									v69 = v63.cycleSec or 4

									v65:send("u_time", getPhasedSweepTime(love.timer.getTime(), unit4, v69))
									v65:send("u_alpha", v64)
									v65:send("u_dir", {
										math.cos(v66),
										math.sin(v66)
									})
									v65:send("u_cycle", v69)
									v65:send("u_scale", v63.scale or 2.5)

									v70 = v63.grain or {}
									v71 = v63.film or {}

									v65:send("u_grainScale", v70.scale or 3)
									v65:send("u_grainAmp", v70.amp or 0.2)
									v65:send("u_filmFreq", v71.freq or 2)
									v65:send("u_filmAmp", v71.amp or 0.25)
									v65:send("u_specular", v63.specular or 0.35)
									v65:send("u_fresnelPow", v63.fresnelPow or 2.5)
									v65:send("u_colorGain", v63.colorGain or 1)
									v65:send("u_saturation", v63.saturation or 1)
									v65:send("u_mixBP", v63.mixBP or 0.55)

									v72, v73, v74, v75 = unit10:getViewport()
									v77 = unit7.image:getHeight()

									v65:send("u_frameUV", {
										unit7.image:getWidth() > 0 and v72 / v76 or 0,
										v77 > 0 and v73 / v77 or 0,
										v76 > 0 and v74 / v76 or 0,
										v77 > 0 and v75 / v77 or 0
									})
									love.graphics.setColor(1, 1, 1, 1)
									love.graphics.setBlendMode("add", "alphamultiply")
									require("src.ui.effects").grade_filter.draw(unit4, unit7.image, unit10, v58, v59, unit11, v53, drawAwakeningBasicVisual)
									love.graphics.setBlendMode(love.graphics.getBlendMode())
									love.graphics.setShader()
								end
							end

							drawSpiritBlessing(unit4, unit7, unit10, v58, v59, unit11, v53, v33, p3)
							drawForestFragment(unit4, unit7, unit10, v58, v59, unit11, v53, v33, p3)
							drawBrickShield(unit4, unit7, unit10, v58, v59, unit11, v53, v33, p3)
							drawCustomSpawnImage(unit4, unit7, unit10, v58, v59, v33, unit11, v53, v55, v56, unit, v60, unit12)
							drawFortifyEffect(ui, unit4, unit7, v48, unit9, v58, v59, unit11, v53)
							drawBraceEffect(ui, unit4, unit7, v48, unit9, v58, v59, unit11, v53)
							drawRelentlessEffect(ui, unit4, unit7, v48, unit9, v58, v59, unit11, v53)

							if unit4.healPlus and unit4.healPlus.t and unit4.healPlus.dur and not _G.__slotDrawHealSpriteTint(unit4, unit7, unit10, v58, v59, unit11, v53) then
								v63 = math.pow(1 - math.max(0, math.min(1, (unit4.healPlus.t or 0) / (unit4.healPlus.dur or 0.14))), 1.5)
								v64 = math.floor(unit4.x + 0.5)
								v65 = v59 + math.floor(unit7.frameH * v53 * 0.38) - math.floor((unit4.healPlus and unit4.healPlus.drift or 3) * math.pow(unit13, 0.7) + 0.5)
								v67 = math.max(1, math.floor(math.abs(unit11) + 0.5))

								if unit4.healPlus.scaleMul then
									v67 = math.max(1, math.floor(v67 * unit4.healPlus.scaleMul + 0.5))
								end

								v25(v64, v65, v67, unit4.healPlus.plusColor or {
									0.55,
									0.95,
									0.7
								}, v63)
							end

							if unit4.hitFlash and unit4.hitFlash.t and unit4.hitFlash.dur and (1 - math.max(0, math.min(1, unit4.hitFlash.t / unit4.hitFlash.dur))) * (ui.battle.hitFlashMaxAlpha or 0.6) > 0.001 then
								_G.__slotDrawHitFlashSprite(unit4, unit7.image, unit10, v63, v58, v59, 0, unit11, v53)
							end

							if unit4.promoteVis then
								v65 = math.sin(clamp((unit4.promoteVis.t or 0) / (unit4.promoteVis.dur or 1.8), 0, 1) * math.pi) * (ui and ui.battle and ui.battle.promoteClimaxMaxAlpha or 0.85)

								if getWhiteFlashShader() and v65 > 0.001 then
									love.graphics.setShader(unit13)
									unit13:send("u_intensity", v65)
									love.graphics.setColor(1, 1, 1, 1)

									v66, v67, v68, v69, v70, v71 = drawAwakeningBasicVisual(unit4, unit10, v58, v59, unit11, v53)

									love.graphics.draw(unit7.image, unit10, v66, v67, 0, v68, v69, v70, v71)
									love.graphics.setShader()
								end
							end

							if unit4.promoteVis then
								v65, v66 = fn362(unit7)

								pulseScale(math.floor(unit4.x + 0.5), unit4.y - v33 / 2 + v33 - 1 + 1, v33, unit4.promoteVis, unit4.rank or 1, {
									w = v65,
									h = v66,
									s = math.abs(unit11),
									yoff = ui.battle and ui.battle.shadow and ui.battle.shadow.yOffsetPx or 0
								})
							end

							unit5 = true
						end
					elseif unit4.sym == "S" and p4 and p4.units and (p4.units.MiniSpearMan or p4.units.MiniSpearMan02 or p4.units.MiniSpearMan03) then
						unit7 = nil
						unit7 = (not unit4.subclassKey or not p4.units[unit4.subclassKey] or p4.units[unit4.subclassKey]) and (not unit4.subclassName or not p4.units[unit4.subclassName] or p4.units[unit4.subclassName]) and (not unit4.subclass or not p4.units[unit4.subclass] or p4.units[unit4.subclass]) and miniUnitSprite(p4, "S", unit4.rank)
						v48 = unit4.anim and unit4.anim.name or "idle"

						if unit6 then
							v48 = "death"
						end

						if unit7.quads[v48] and unit7.quads[v48][math.max(1, math.min(unit4.anim and unit4.anim.frame or 1, (unit7.animations[v48] or unit7.animations.idle).frames))] then
							unit11, v53 = getUniformSpriteAnchor(v33, unit7)
							v54, v55, v56, unit = spawnVfxProgress(unit4)
							v59 = math.floor(unit4.x - unit7.frameW * unit11 * 0.5)
							v60 = math.floor(unit4.y - v33 / 2)

							if unit4.hitShake and unit4.hitShake.t and unit4.hitShake.dur and math.floor((unit4.hitShake.amp or 2) * (1 - math.max(0, math.min(1, (unit4.hitShake.t or 0) / (unit4.hitShake.dur or 0.11)))) + 0.5) > 0 then
								v59 = v59 + unit13 * (math.floor((unit4.hitShake.t or 0) * 60) % 2 == 0 and -1 or 1)
							end

							emptyDraw(unit4, v33, v55, v56, unit, v59 + unit7.frameW * unit11 * 0.5, v60 + unit7.frameH * v53 * 0.5)

							v63, v64, v65 = require("src.ui.effects").lance_extension.body(unit4, unit7, v48, unit9, unit10, v59, unit11)

							love.graphics.setColor(1, 1, 1, v54)
							drawLanceExtension(ui, unit4, v63, v64, v65, v60, unit11, v53)
							drawCustomImage(ui, unit4, v63, v64, v65, v60, unit11, v53, 0, 0.6, p3)
							drawTimelessEffect(ui, unit4, v63, v64, v65, v60, unit11, v53)
							drawLegendarySpriteEffects(ui, unit4, v63, v64, v65, v60, unit11, v53)

							if (unit4 and unit4.jackpot5th) == true and v63 and v64 then
								v67 = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}

								if (v67.alpha ~= nil and v67.alpha or 0.32) > 0 and getPrismFoilShader() or nil then
									love.graphics.setShader(v69)

									v70 = (v67.angleDeg or 20) * math.pi / 180
									v73 = v67.cycleSec or 4

									v69:send("u_time", getPhasedSweepTime(love.timer.getTime(), unit4, v73))
									v69:send("u_alpha", v68)
									v69:send("u_dir", {
										math.cos(v70),
										math.sin(v70)
									})
									v69:send("u_cycle", v73)
									v69:send("u_scale", v67.scale or 2.5)

									v74 = v67.grain or {}
									v75 = v67.film or {}

									v69:send("u_grainScale", v74.scale or 3)
									v69:send("u_grainAmp", v74.amp or 0.2)
									v69:send("u_filmFreq", v75.freq or 2)
									v69:send("u_filmAmp", v75.amp or 0.25)
									v69:send("u_specular", v67.specular or 0.35)
									v69:send("u_fresnelPow", v67.fresnelPow or 2.5)
									v69:send("u_colorGain", v67.colorGain or 1)
									v69:send("u_saturation", v67.saturation or 1)
									v69:send("u_mixBP", v67.mixBP or 0.55)

									v76, v77, unit14, v79 = v64:getViewport()
									v81 = v63:getHeight()

									v69:send("u_frameUV", {
										v63:getWidth() > 0 and v76 / v80 or 0,
										v81 > 0 and v77 / v81 or 0,
										v80 > 0 and unit14 / v80 or 0,
										v81 > 0 and v79 / v81 or 0
									})
									love.graphics.setColor(1, 1, 1, 1)
									love.graphics.setBlendMode("add", "alphamultiply")
									require("src.ui.effects").grade_filter.draw(unit4, v63, v64, v65, v60, unit11, v53, drawAwakeningBasicVisual)
									love.graphics.setBlendMode(love.graphics.getBlendMode())
									love.graphics.setShader()
								end
							end

							drawSpiritBlessing(unit4, unit7, unit10, v59, v60, unit11, v53, v33, p3)
							drawForestFragment(unit4, unit7, unit10, v59, v60, unit11, v53, v33, p3)
							drawBrickShield(unit4, unit7, unit10, v59, v60, unit11, v53, v33, p3)
							drawCustomSpawnImage(unit4, unit7, unit10, v59, v60, v33, unit11, v53, v55, v56, unit, unit12, unit13)
							drawFortifyEffect(ui, unit4, unit7, v48, unit9, v59, v60, unit11, v53)
							drawBraceEffect(ui, unit4, unit7, v48, unit9, v59, v60, unit11, v53)
							drawRelentlessEffect(ui, unit4, unit7, v48, unit9, v59, v60, unit11, v53)

							if unit4.skill and unit4.skill.kind == "IronFormation" and unit4.skill.active == true and unit7 and unit7.image and unit10 then
								v67 = getGoldOutlinePulseShader()

								love.graphics.setShader(v67)
								v67:send("u_lumaThresh", 0.25)
								v67:send("u_time", getShaderTime())
								v67:send("u_freq", 1.6)
								v67:send("u_base", {
									0.49,
									0.54,
									0.58
								})
								v67:send("u_peak", {
									0.81,
									0.9,
									1
								})
								love.graphics.setColor(1, 1, 1, 1)
								drawCustomImage(ui, unit4, v63, v64, v65, v60, unit11, v53, 0, 0.62, p3)
								love.graphics.setShader()
							end

							if unit4.dhGlow and unit4.dhGlow.t and unit4.dhGlow.dur and (1 - math.max(0, math.min(1, (unit4.dhGlow.t or 0) / (unit4.dhGlow.dur or 0.12)))) * 0.55 > 0.01 then
								v68 = unit4.dhGlow.color or ui and ui.battle and ui.battle.darkHarvestColor or {
									0.7,
									0.4,
									1
								}

								if getAlphaMaskTintShader() then
									love.graphics.setShader(v69)
									v69:send("u_tint", {
										v68[1] or 0.7,
										v68[2] or 0.4,
										v68[3] or 1
									})
									v69:send("u_alpha", v67)
									love.graphics.setColor(1, 1, 1, 1)
									drawCustomImage(ui, unit4, v63, v64, v65, v60, unit11, v53, 0, 0.6, p3)
									love.graphics.setShader()
								end
							end

							if unit4.healPlus and unit4.healPlus.t and unit4.healPlus.dur and not _G.__slotDrawHealSpriteTint(unit4, unit7, unit10, v59, v60, unit11, v53) then
								v67 = math.pow(1 - math.max(0, math.min(1, (unit4.healPlus.t or 0) / (unit4.healPlus.dur or 0.14))), 1.5)
								v68 = math.floor(unit4.x + 0.5)
								v69 = v60 + math.floor(unit7.frameH * v53 * 0.38) - math.floor((unit4.healPlus and unit4.healPlus.drift or 3) * math.pow(v66, 0.7) + 0.5)
								v71 = math.max(1, math.floor(math.abs(unit11) + 0.5))

								if unit4.healPlus.scaleMul then
									v71 = math.max(1, math.floor(v71 * unit4.healPlus.scaleMul + 0.5))
								end

								v25(v68, v69, v71, unit4.healPlus.plusColor or {
									0.55,
									0.95,
									0.7
								}, v67)
							end

							if unit4.hitFlash and unit4.hitFlash.t and unit4.hitFlash.dur and (1 - math.max(0, math.min(1, unit4.hitFlash.t / unit4.hitFlash.dur))) * (ui.battle.hitFlashMaxAlpha or 0.6) > 0.001 then
								_G.__slotDrawHitFlashSprite(unit4, unit7.image, unit10, v67, v59, v60, 0, unit11, v53)
							end

							if unit4.promoteVis then
								v69 = math.sin(clamp((unit4.promoteVis.t or 0) / (unit4.promoteVis.dur or 1.8), 0, 1) * math.pi) * (ui and ui.battle and ui.battle.promoteClimaxMaxAlpha or 0.85)

								if getWhiteFlashShader() and v69 > 0.001 then
									love.graphics.setShader(v66)
									v66:send("u_intensity", v69)
									love.graphics.setColor(1, 1, 1, 1)

									v70, v71, v72, v73, v74, v75 = drawAwakeningBasicVisual(unit4, unit10, v59, v60, unit11, v53)

									love.graphics.draw(unit7.image, unit10, v70, v71, 0, v72, v73, v74, v75)
									love.graphics.setShader()
								end
							end

							if unit4.promoteVis then
								v69, v70 = fn362(unit7)

								pulseScale(math.floor(unit4.x + 0.5), unit4.y - v33 / 2 + v33 - 1 + 1, v33, unit4.promoteVis, unit4.rank or 1, {
									w = v69,
									h = v70,
									s = math.abs(unit11),
									yoff = ui.battle and ui.battle.shadow and ui.battle.shadow.yOffsetPx or 0
								})
							end

							if _foilNow and unit7 and unit7.image and unit10 then
								v66 = ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}

								if (v66.alpha ~= nil and v66.alpha or 0.32) > 0 and getPrismFoilShader() or nil then
									love.graphics.setShader(v68)

									v69 = (v66.angleDeg or 20) * math.pi / 180
									v72 = v66.cycleSec or 4

									v68:send("u_time", getPhasedSweepTime(love.timer.getTime(), unit4, v72))
									v68:send("u_alpha", v67)
									v68:send("u_dir", {
										math.cos(v69),
										math.sin(v69)
									})
									v68:send("u_cycle", v72)
									v68:send("u_scale", v66.scale or 2.5)

									v73 = v66.grain or {}
									v74 = v66.film or {}

									v68:send("u_grainScale", v73.scale or 3)
									v68:send("u_grainAmp", v73.amp or 0.2)
									v68:send("u_filmFreq", v74.freq or 2)
									v68:send("u_filmAmp", v74.amp or 0.25)
									v68:send("u_specular", v66.specular or 0.35)
									v68:send("u_fresnelPow", v66.fresnelPow or 2.5)
									v68:send("u_colorGain", v66.colorGain or 1)
									v68:send("u_saturation", v66.saturation or 1)
									v68:send("u_mixBP", v66.mixBP or 0.55)

									v75, v76, v77, unit14 = unit10:getViewport()
									v80 = unit7.image:getHeight()

									v68:send("u_frameUV", {
										unit7.image:getWidth() > 0 and v75 / v79 or 0,
										v80 > 0 and v76 / v80 or 0,
										v79 > 0 and v77 / v79 or 0,
										v80 > 0 and unit14 / v80 or 0
									})
									love.graphics.setColor(1, 1, 1, 1)
									love.graphics.setBlendMode("add", "alphamultiply")
									require("src.ui.effects").grade_filter.draw(unit4, unit7.image, unit10, v59, v60, unit11, v53, drawAwakeningBasicVisual)
									love.graphics.setBlendMode(love.graphics.getBlendMode())
									love.graphics.setShader()
								end
							end

							unit5 = true
						end
					elseif p4 and p4.units and miniUnitSprite(p4, unit4.sym, unit4.rank, unit4.subclassKey or unit4.subclassName or unit4.subclass) then
						unit7 = miniUnitSprite(p4, unit4.sym, unit4.rank, unit4.subclassKey or unit4.subclassName or unit4.subclass)
						v48 = unit4.anim and unit4.anim.name or "idle"

						if unit6 then
							v48 = "death"
						end

						if unit7.quads[v48] and unit7.quads[v48][math.max(1, math.min(unit4.anim and unit4.anim.frame or 1, (unit7.animations[v48] or unit7.animations.idle).frames))] then
							v53 = math.max(1, math.floor(v33 / (unit7.frameW > 0 and unit7.frameW or 32) + 0.5))

							if require("src.ui.widgets").sprite_anchor.isEnemySym(unit4.sym) then
								v53 = require("src.ui.widgets").sprite_anchor.enemyScale(v33)
							end

							v56 = unit7.frameW * v53
							unit = unit7.frameH * v53
							unit12, unit13, v63, v64 = spawnVfxProgress(unit4)

							emptyDraw(unit4, v33, unit13, v63, v64, math.floor(unit4.x - v56 / 2) + v56 * 0.5, math.floor(unit4.y - v33 / 2) + v33 - unit + unit * 0.5)

							if unit4.hitShake and unit4.hitShake.t and unit4.hitShake.dur and math.floor((unit4.hitShake.amp or 2) * (1 - math.max(0, math.min(1, (unit4.hitShake.t or 0) / (unit4.hitShake.dur or 0.11)))) + 0.5) > 0 then
								v59 = v59 + v68 * (math.floor((unit4.hitShake.t or 0) * 60) % 2 == 0 and -1 or 1)
							end

							love.graphics.setColor(1, 1, 1, unit12)
							drawLanceExtension(ui, unit4, unit7.image, unit10, v59, v60, v54, v55)

							v67, v68, v69, v70, v71, v72 = drawAwakeningBasicVisual(unit4, unit10, v59, v60, v54, v55)

							drawCustomImage(ui, unit4, unit7.image, unit10, v67, v68, v69, v70, 0, 0.6, p3, v71, v72)
							drawTimelessEffect(ui, unit4, unit7.image, unit10, v59, v60, v54, v55)
							drawLegendarySpriteEffects(ui, unit4, unit7.image, unit10, v59, v60, v54, v55)
							drawBraceEffect(ui, unit4, unit7, v48, unit9, v59, v60, v54, v55)

							if unit4.hitFlash and unit4.hitFlash.t and unit4.hitFlash.dur and (1 - math.max(0, math.min(1, unit4.hitFlash.t / unit4.hitFlash.dur))) * (ui.battle.hitFlashMaxAlpha or 0.6) > 0.001 then
								_G.__slotDrawHitFlashSprite(unit4, unit7.image, unit10, v74, v59, v60, 0, v54, v55)
							end

							drawCustomSpawnImage(unit4, unit7, unit10, v59, v60, v33, v54, v55, unit13, v63, v64, v65, v66)

							if ui.tooltip and ui.tooltip.isHighlighted and ui.tooltip.drawOutlineSprite and ui.tooltip:isHighlighted("ally", unit4) then
								ui.tooltip:drawOutlineSprite(unit7, v48, unit9, v59, v60, v54, v55, symbolGradeColor(ui, unit4), nil, unit4)
							end

							unit5 = true
						end
					end

					if not unit5 then
						unit7, v48, unit8, unit9 = spawnVfxProgress(unit4)

						emptyDraw(unit4, v33, v48, unit8, unit9)

						unit10 = math.floor(unit4.x - v33 / 2)
						unit11 = math.floor(unit4.y - v33 / 2)

						love.graphics.setColor(1, 1, 1, unit7)
						M.drawSymbol(unit4.sym or "W", unit10, unit11, v33, p4)
						love.graphics.setColor(1, 1, 1, 1)
						drawCustomSpawnImage(unit4, nil, nil, unit10, unit11, v33, 1, 1, v48, unit8, unit9)
					end

					require("src.ui.effects").awakening_combat.drawUnitShields(unit4, v33, v44, p3, v43)
					love.graphics.pop()
					require("src.ui.effects").dimensional_duel.endUnit(unit4)
					require("src.ui.effects").fallen_wings.drawFront(p3, unit4)
					require("src.ui.effects").shadow_step.endUnit(unit4)
					__slotEndStage4PuddleSprite(unit4)

					if v43 and v44 > 0 then
						unit4.y = v43
					end

					require("src.ui.effects").frontline_armor.drawFront(p3, unit4, v33)
					require("src.ui.effects").piper_mask_mark.drawFront(p3, unit4, v33)
					require("src.ui.effects").spear_cyclone.drawFront(p3, unit4, v33)
					require("src.ui.effects").vanguard_drum.drawFront(p3, unit4, v33)

					if _G.Render2 and _G.Render2.unitCleanup then
						_G.Render2.unitCleanup(unit4)
					end

					require("src.ui.effects").wooden_watchtower.afterRider(p3, unit4)
				elseif v41.kind == "condemning_glow" then
					require("src.ui.effects").condemning_strike.drawDepthPart(v41.ref)
				elseif v41.kind == "vfx" then
					__slotDrawBattlefieldDepthVfx(v41.ref, p4, v33)
				elseif v41.ref and v41.ref.isSoulSplit then
					require("src.ui.effects").soul_split.draw(p3, v41.ref, v34)
				else
					unit4 = v41.ref

					if _G.Render2 and _G.Render2.drawUnitWrapperPre then
						_G.Render2.drawUnitWrapperPre(unit4, v34)
					end

					__slotBeginStage4PuddleSprite(unit4, p2, v34)
					require("src.ui.effects").dimensional_duel.beginUnit(unit4)

					v44 = __slotBattleSpriteAirLift(unit4, v34)

					if unit4 and unit4.y and v44 > 0 then
						unit4.y = v43 - v44
					end

					unit5 = false

					if unit4 and unit4.isCrystalGuardWall then
						__slotDrawCrystalGuardWall(unit4, v34, spawnVfxProgress(unit4))

						unit5 = true
					end

					if not unit5 and p4 and p4.units and unit4 and unit4.skin and unit4.anim and p4.units[unit4.skin] then
						unit6 = p4.units[unit4.skin]
						unit7 = unit4.anim.name or "walk"

						if (unit4.dying or unit4._shadowConsumed) and unit7 ~= __slotEnemyRenderDeathAnimName(unit4, unit6) then
							unit7 = v48
						end

						if not unit6.animations[unit7] then
							v48 = unit6.animations.walk and "walk" or "idle"
						end

						unit9 = math.max(1, math.min(unit4.anim.frame or 1, (unit6.animations[v48] or unit6.animations.idle).frames or 1))

						if unit4._batSummonCasting and unit4.skin == "Bat Matron" and unit6.animations.skill and unit6.quads.skill then
							v48 = "skill"
							unit9 = math.max(1, math.min(unit8.frames or 1, math.floor((unit4._batSummonT or 0) / (unit6.animations.skill.speed or 0.08) + 1)))
						end

						if unit4._shadowConsumed then
							unit9 = unit8.frames or 1
						end

						if unit6.quads[v48] and unit6.quads[v48][unit9] then
							v53 = math.max(1, math.floor(v34 / 32 + 0.5))
							v54 = v53
							v55 = v53
							v56 = unit6.frameW * v53
							v58 = (tonumber(unit4._spaceKnightWindupFacing) or tonumber(unit4._twinStarBarrierFacing) or tonumber(unit4._starJudgeScaleFacing) or unit4.facing or -1) < 0 and -1 or 1
							unit12, unit13, v63, v64 = spawnVfxProgress(unit4)
							v59, v60 = __slotApplyEnemyHitShake(unit4, math.floor(unit4.x + 0.5), math.floor(unit4.y + 0.5))

							if (unit4._wastelandBiteWindupT or 0) > 0 and unit7 == "attack2" and unit9 == 1 then
								v59 = v59 + (math.floor(love.timer.getTime() * 42) % 4 == 0 and -2 or v65 % 4 == 2 and 2 or 0)

								if v65 % 6 == 3 then
									v60 = v60 - 1
								elseif v65 % 6 == 0 then
									v60 = v60 + 1
								end
							end

							if unit4._beholderGazePending and unit7 == "attack2" and (unit9 == 3 or unit9 == 4) then
								v59 = v59 + (math.floor(love.timer.getTime() * 24) % 4 == 0 and -1 or v65 % 4 == 2 and 1 or 0)

								if v65 % 8 == 3 then
									v60 = v60 - 1
								end
							end

							if unit4._crystalGuardBarrierState and v65.phase == "hold" and unit7 == "attack2" and unit9 == 4 then
								v67 = math.max(1, math.floor(v53 * 0.65 + 0.5))

								if math.floor(love.timer.getTime() * 12) % 4 == 0 then
									v59 = v59 - v67
								elseif v68 == 2 then
									v59 = v59 + v67
								end
							end

							v68 = unit6.image
							v69 = unit10
							v70 = v54
							v71 = v55
							v72 = unit6.frameW / 2
							v73 = unit6.frameH / 2

							emptyDraw(unit4, v34, unit13, v63, v64, v59, v60)
							__slotDrawCrescentRaiderFlurryBehind(unit4, v59, v60, v34, unit12)

							if unit13 == 1 and v64 and math.max(0, 1 - v63) > 0.001 and getWhiteFlashShader() then
								love.graphics.setShader(v75)
								v75:send("u_intensity", v74)

								if v75:hasUniform("u_time") then
									v75:send("u_time", getShaderTime())
								end

								if v75:hasUniform("u_flickerSpeed") then
									v75:send("u_flickerSpeed", 0)
								end

								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(v68, v69, v59, v60, 0, v70 * v58, v71, v72, v73)
								love.graphics.setShader()
								love.graphics.setColor(1, 1, 1, 1)
							end

							v74 = 1

							if unit4._shadowConsumed then
								v74 = math.max(0, 1 - (unit4._shadowConsumedT or 0) / 0.8)
							end

							if unit4.isHusk then
								v74 = v74 * math.max(0, math.min(0.65, unit4.huskAlpha or 0.65))
							end

							v75 = 1

							if unit4._deceiverDodgeFlash and unit4._deceiverDodgeFlash.t and unit4._deceiverDodgeFlash.dur then
								v75 = 0.22 + 0.78 * math.max(0, math.min(1, (unit4._deceiverDodgeFlash.t or 0) / math.max(0.001, unit4._deceiverDodgeFlash.dur or 0.22)))
							end

							love.graphics.setColor(1, 1, 1, unit12 * v74 * v75)

							v76 = v70 * v58
							v77 = v71

							if unit4.braceSquash and unit4.braceSquash.t and unit4.braceSquash.dur then
								v80 = (unit4.braceSquash.amt or 0.25) * math.sin(math.max(0, math.min(1, (unit4.braceSquash.t or 0) / (unit4.braceSquash.dur or 0.18))) * math.pi)
								v76 = v76 * (1 + v80)
								v77 = v77 * (1 - v80)
							end

							if unit4.curseSquash and unit4.curseSquash.t and unit4.curseSquash.dur then
								v80 = (unit4.curseSquash.amt or 0.16) * math.sin(math.max(0, math.min(1, (unit4.curseSquash.t or 0) / (unit4.curseSquash.dur or 0.22))) * math.pi)
								v76 = v76 * (1 + v80)
								v77 = v77 * (1 - v80 * 0.72)
							end

							if unit4._starJudgeScaleState then
								v59, v60, v76, v77 = require("src.ui.effects").star_judge_scales.casterTransform(unit4, unit6, v59, v60, v76, v77, v72, v73)
							end

							__slotDrawEnemyBehind(p3, unit4, v68, v69, v59, v60, v76, v77, v72, v73, unit12 * v74 * v75)

							if not unit4.isHusk then
								drawCustomImage(ui, unit4, v68, v69, v59, v60, v76, v77, 0, 0.64, p3, v72, v73)
							else
								v79 = math.max(0, math.min(1, unit4.huskAlpha or 1)) * 0.92

								if not getAlphaMaskTintShader() then
									love.graphics.setColor(1, 1, 1, v79)
									love.graphics.draw(v68, v69, v59, v60, 0, v76, v77, v72, v73)
								else
									love.graphics.setShader(unit14)
									unit14:send("u_tint", {
										0.88,
										0.52,
										0.36
									})
									unit14:send("u_alpha", v79)
									love.graphics.setColor(1, 1, 1, 1)
									love.graphics.draw(v68, v69, v59, v60, 0, v76, v77, v72, v73)
									love.graphics.setShader()
								end

								love.graphics.setColor(1, 1, 1, 1)
							end

							__slotDrawCrescentRaiderFlurryAbove(unit4, v59, v60, v34, unit12 * v74 * v75)

							if unit4.huntingCommandFlash and unit4.huntingCommandFlash.t and unit4.huntingCommandFlash.dur and (1 - math.max(0, math.min(1, (unit4.huntingCommandFlash.t or 0) / math.max(0.001, unit4.huntingCommandFlash.dur or 0.36)))) * 0.48 > 0.02 then
								v80, v81 = love.graphics.getBlendMode()

								if getAlphaMaskTintShader() then
									love.graphics.setShader(v82)
									v82:send("u_tint", {
										0.95,
										0.1,
										0.04
									})
									v82:send("u_alpha", v79)
									love.graphics.setBlendMode("alpha")
									love.graphics.draw(v68, v69, v59, v60, 0, v76, v77, v72, v73)
									love.graphics.setShader()
									love.graphics.setBlendMode(v80, v81)
									love.graphics.setColor(1, 1, 1, 1)
								end
							end

							if (unit4._spineCarapaceT or 0) > 0 then
								v79 = 0.16 + (0.5 + 0.5 * math.sin(love.timer.getTime() * 7)) * 0.12
								v80, v81 = love.graphics.getBlendMode()

								if getAlphaMaskTintShader() then
									love.graphics.setShader(v82)
									v82:send("u_tint", {
										0.92,
										0.3,
										0.1
									})
									v82:send("u_alpha", v79)
									love.graphics.setBlendMode("alpha")
									love.graphics.draw(v68, v69, v59, v60, 0, v76, v77, v72, v73)
									love.graphics.setShader()
									love.graphics.setBlendMode(v80, v81)
									love.graphics.setColor(1, 1, 1, 1)
								end
							end

							if unit4.huntingCommandMark and unit4.huntingCommandMark.t and unit4.huntingCommandMark.dur then
								unit14 = math.max(0, math.min(1, (unit4.huntingCommandMark.t or 0) / math.max(0.001, unit4.huntingCommandMark.dur or 0.9)))
								v80 = math.floor((1 + 2.5 * unit14) * math.max(1, math.floor(math.abs(v55) + 0.5)) + 0.5)
								v81 = math.sin(math.min(1, unit14 * 1.6) * math.pi)

								if math.max(0, math.min(1, (1 - math.max(0, (unit14 - 0.18) / 0.82)) * 0.94)) > 0.02 then
									v84 = math.floor(v59 + 0.5)
									v85 = math.floor(v60 - (unit6.frameH or 32) * math.abs(v77) * 0.5 - 1 * v79 - v80 + 0.5)
									v86 = math.max(2 * v79, math.floor((2.6 + v81 * 1.1) * v79 + 0.5))
									v87 = math.max(3 * v79, math.floor((4.4 + v81 * 1.2) * v79 + 0.5))
									v88, v89 = love.graphics.getBlendMode()

									love.graphics.setBlendMode("alpha")
									love.graphics.setColor(0.16, 0.02, 0.015, v82 * 0.42)
									love.graphics.polygon("fill", v84, v85 - v87 - v79, v84 - v86 - v79, v85 - v79, v84 - math.floor(v86 * 0.35), v85 - v79, v84 - math.floor(v86 * 0.35), v85 + v87, v84 + math.floor(v86 * 0.35), v85 + v87, v84 + math.floor(v86 * 0.35), v85 - v79, v84 + v86 + v79, v85 - v79)
									love.graphics.setColor(1, 0.16, 0.06, v82)
									love.graphics.polygon("fill", v84, v85 - v87, v84 - v86, v85, v84 - math.floor(v86 * 0.35), v85, v84 - math.floor(v86 * 0.35), v85 + v87, v84 + math.floor(v86 * 0.35), v85 + v87, v84 + math.floor(v86 * 0.35), v85, v84 + v86, v85)
									love.graphics.setColor(1, 0.58, 0.18, v82 * (0.45 + 0.35 * v81))
									love.graphics.rectangle("fill", v84 - math.floor(0.5 * v79), v85 - math.floor(v87 * 0.15), v79, math.max(v79, math.floor(v87 * 0.75)))
									love.graphics.setBlendMode(v88, v89)
									love.graphics.setColor(1, 1, 1, 1)
								end
							end

							if (unit4.huntingCommandCd or 0) > 0 and unit7 == "attack3" and unit9 >= 7 and unit9 <= 9 and p4 and p4.projectiles and p4.projectiles.PackChiefSkill and p4.projectiles.PackChiefSkill.quads and unit14.quads[unit9 - 6] then
								love.graphics.setColor(1, 1, 1, unit12 * v74 * v75)
								love.graphics.draw(unit14.image, v80, v59, v60, 0, (unit4.facing or 1) < 0 and -math.abs(v54) or math.abs(v54), math.abs(v55), (unit14.frameW or 64) * 0.5, (unit14.frameH or 32) * 0.5)
								love.graphics.setColor(1, 1, 1, 1)
							end

							__slotDrawEnemyOver(unit4, v68, v69, v59, v60, v76, v77, v72, v73)

							if unit4.skin == "Orc Arch Shaman" and (unit4._archRageBlend or 0) > 0.001 and _G.__slotGetOrcArchRagePaletteShader and _G.__slotGetOrcArchRagePaletteShader() then
								love.graphics.setShader(unit14)
								unit14:send("u_blend", math.max(0, math.min(1, unit4._archRageBlend or 0)))
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.draw(v68, v69, v59, v60, 0, v76, v77, v72, v73)
								love.graphics.setShader()
							end

							if ui and ui.tooltip and ui.tooltip.isHighlighted and ui.tooltip.drawOutlineSprite and ui.tooltip:isHighlighted("enemy", unit4) then
								unit14 = v54 * v58
								v79 = v55

								ui.tooltip:drawOutlineSprite(unit6, unit7, unit9, v59 - unit6.frameW * math.abs(unit14) * 0.5, v60 - unit6.frameH * math.abs(v79) * 0.5, math.abs(unit14), math.abs(v79), nil, nil, unit4)
							end

							if unit4.curseAfterimage and unit4.curseAfterimage.t and unit4.curseAfterimage.dur then
								unit14 = math.max(0, math.min(1, (unit4.curseAfterimage.t or 0) / (unit4.curseAfterimage.dur or 0.38)))

								if (1 - unit14) * (1 - unit14) * 0.34 > 0.01 then
									v80, v81 = love.graphics.getBlendMode()

									if getAlphaMaskTintShader() then
										love.graphics.setShader(v82)
										v82:send("u_tint", {
											0.58,
											0.08,
											0.82
										})
										love.graphics.setBlendMode("alpha")
										v82:send("u_alpha", v79)
										love.graphics.draw(v68, v69, v59 - 3, v60 + 1, 0, v76, v77, v72, v73)
										v82:send("u_alpha", v79 * 0.55)
										love.graphics.draw(v68, v69, v59 + 2, v60 - 1, 0, v76, v77, v72, v73)
										love.graphics.setShader()
										love.graphics.setBlendMode(v80, v81)
										love.graphics.setColor(1, 1, 1, 1)
									end
								end
							end

							if unit4.cosmicSovereignAura then
								require("src.ui.effects").boss_sprite_radiance.draw(unit4, v68, v69, v59, v60, v76, v77, v72, v73, unit12 * v74 * v75)
							end

							if not unit4._twinStarBarrierActive and unit4.hitFlash and unit4.hitFlash.t and unit4.hitFlash.dur and (1 - math.max(0, math.min(1, unit4.hitFlash.t / unit4.hitFlash.dur))) * (ui.battle.hitFlashMaxAlpha or 0.6) > 0.001 and getWhiteFlashShader() then
								love.graphics.setShader(v80)
								v80:send("u_intensity", v79)
								love.graphics.draw(v68, v69, v59, v60, 0, v76, v77, v72, v73)
								love.graphics.setShader()
							end

							__slotDrawLizardGuardMudShield(unit4, v68, v69, v59, v60, 0, v76, v77, v72, v73, unit12 * v74 * v75)
							drawCustomSpawnImage(unit4, unit6, unit10, 0, 0, v56, v54 * v58, v55, unit13, v63, v64, v59, v60)
							__slotDrawShieldGnollOrb(unit4, unit6, unit7, unit9, v59, v60, v54 * v58, v55, v66, v67)
							__slotDrawSpaceWizardCastingVfx(unit4, unit6, unit7, unit9, v59, v60, v54 * v58, v55, v66, v67)

							if unit4._starJudgeScaleState then
								require("src.ui.effects").star_judge_scales.drawCaster(unit4, unit6, v48, unit9, v59, v60, v76, v77, v72, v73, unit12 * v74 * v75)
							end

							drawBraceEffect(ui, unit4, unit6, unit7, unit9, v59, v60, v54 * v58, v55, v66, v67)
							drawRelentlessEffect(ui, unit4, unit6, unit7, unit9, v59, v60, v54 * v58, v55, v66, v67)

							unit14 = math.max(1, math.floor(v34 / 32 + 0.5))
							v81 = 5 * unit14
							v82 = 1 * unit14
							v83 = false
							v84, v85, v86, v87 = nil

							if not unit4.preciseMark then
								if p3 and p3.vfx then
									v88 = 0.9

									for v92, v93 in ipairs(p3.vfx) do
										if v93.kind == "precisemark_travel" and v93.target == unit4 and v88 <= math.max(0, math.min(1, (v93.t or 0) / math.max(v93.dur or 0.22, 0.0001))) then
											v84 = math.floor((v93.tx or unit4.x or 0) + 0.5)
											v85 = math.floor((v93.ty or unit4.y or 0) + 0.5)
											v86 = math.max(v82, math.floor((v93.tw or v34) + 0.5))
											v87 = math.max(0, math.min(1, (v94 - v88) / (1 - v88)))
											v83 = true

											break
										end
									end
								end
							else
								v86 = math.floor((unit4.preciseMark.fixedSize or v34) + 0.5)
								v84 = math.floor((unit4.x or 0) + (unit4.preciseMark.offsetX or 0) + 0.5)
								v85 = math.floor((unit4.y or 0) + (unit4.preciseMark.offsetY or 0) + 0.5)
								v87 = 1
								v83 = true
							end

							if v83 and v84 and v85 and v86 then
								v92 = v84 - math.floor(v86 / 2 + 0.5) + v86 - v82
								v93 = v85 - math.floor(v86 / 2 + 0.5) + v86 - v82

								love.graphics.setColor(0.65490196, 0.27843137, 0.24705882, v87 or 1)
								love.graphics.rectangle("fill", v88, v89, v81, v82)
								love.graphics.rectangle("fill", v88, v89, v82, v81)
								love.graphics.rectangle("fill", v88 + v90 - v81, v89, v81, v82)
								love.graphics.rectangle("fill", v92, v89, v82, v81)
								love.graphics.rectangle("fill", v88, v93, v81, v82)
								love.graphics.rectangle("fill", v88, v89 + v91 - v81, v82, v81)
								love.graphics.rectangle("fill", v88 + v90 - v81, v93, v81, v82)
								love.graphics.rectangle("fill", v92, v89 + v91 - v81, v82, v81)
								love.graphics.setColor(1, 1, 1, 1)
							end

							if unit4.curseOfRot and (unit4.curseOfRot.dur or 0) > 0 then
								unit14 = 0.12549019607843137
								v79 = 0.596078431372549
								v80 = 0.18823529411764706
								v81 = love.timer.getTime()
								v82, v83 = love.graphics.getBlendMode()

								if getAlphaMaskTintShader() then
									love.graphics.setShader(v84)
									v84:send("u_tint", {
										unit14,
										v79,
										v80
									})
									v84:send("u_alpha", 0.35)
									love.graphics.setBlendMode("alpha")
									love.graphics.draw(v68, v69, v59, v60, 0, v70 * v58, v71, v72, v73)
									love.graphics.setShader()
								end

								love.graphics.setBlendMode("alpha")

								v86 = v34 * 0.35

								for v90 = 1, 6 do
									v91 = 4 + v90 % 3 * 1.5
									v92 = v90 * math.pi * 2 / v85
									v94 = v86 * (0.9 + math.sin(v81 * 10 + v90 * 2) * 0.2)
									v97 = 3

									love.graphics.setColor(unit14, v79, v80, 0.7 + 0.3 * math.sin(v81 * 15 + v90))
									love.graphics.rectangle("fill", v59 + math.cos(v81 * v91 + v92) * v94 - v97 / 2, v60 + math.sin(v81 * v91 * 0.8 + v92) * v94 * 0.6 - v97 / 2, v97, v97)
								end

								love.graphics.setBlendMode(v82, v83)
								love.graphics.setColor(1, 1, 1, 1)
							end

							unit5 = true
						end
					end

					if not unit5 then
						unit6, unit7, v48, unit8 = spawnVfxProgress(unit4)
						unit9 = math.floor(unit4.x - v34 / 2)
						unit10 = math.floor(unit4.y - v34 / 2)

						emptyDraw(unit4, v34, unit7, v48, unit8)
						love.graphics.setColor(0.9, 0.4, 0.4, unit6)
						love.graphics.rectangle("fill", unit9, unit10, v34, v34)
						love.graphics.setColor(1, 1, 1, 1)
						drawCustomSpawnImage(unit4, nil, nil, unit9, unit10, v34, 1, 1, unit7, v48, unit8)
					end

					require("src.ui.effects").dimensional_duel.endUnit(unit4)
					__slotEndStage4PuddleSprite(unit4)

					if v43 and v44 > 0 then
						unit4.y = v43
					end

					if _G.Render2 and _G.Render2.unitCleanup then
						_G.Render2.unitCleanup(unit4)
					end

					if p3 and p3.vfx and p4 and p4.projectiles and p4.projectiles.DownStrikeGround then
						for unit9, unit10 in ipairs(p3.vfx) do
							if unit10.sprite == "ArcaneCore" and unit10._targets then
								for v55, v56 in ipairs(unit10._targets) do
									if v56 == unit4 and p4.projectiles.ArcaneCore and unit10.mc and unit.quads and unit.quads[unit10.mc.frame or 1] then
										love.graphics.setColor(1, 1, 1, 1)

										v59 = 0

										if unit10.mc.state == "spawn" then
											v59 = math.floor(16 * (1 - math.max(0, math.min(1, (unit10.mc.t or 0) / 0.6))))
										end

										v60 = math.floor(unit10.x + 0.5)
										unit12 = math.floor(unit10.y + v59 + 0.5)

										if unit10.opaqueBottomAnchor and unit.bounds and unit.bounds[unit10.mc.frame or 1] then
											unit12 = math.floor((unit10.y or 0) - ((unit13.y or 0) + (unit13.h or unit.frameH or 32)) * (unit10.scale or 2) + v59 + 0.5)
										end

										unit13 = unit10.scale or 2

										love.graphics.draw(unit.image, v58, v60, unit12, 0, (unit10.flipX == true or (unit10.facing or 1) < 0) and -unit13 or unit13, unit13)
									end
								end
							end

							if unit10.sprite == "DownStrikeGround" and unit10._targets then
								for v55, v56 in ipairs(unit10._targets) do
									if v56 == unit4 then
										if unit6.quads and unit6.quads[unit10.anim and unit10.anim.frame or 1] then
											love.graphics.setColor(1, 1, 1, 1)

											v59 = (unit6.frameH or 32) / 2

											if unit10.opaqueBottomAnchor and unit6.bounds and unit6.bounds[unit] then
												v59 = (v60.y or 0) + (v60.h or unit6.frameH or 32)
											end

											v60 = unit10.scale or 2

											love.graphics.draw(unit6.image, v58, math.floor(unit10.x + 0.5), math.floor(unit10.y + 0.5), 0, (unit10.flipX == true or (unit10.facing or 1) < 0) and -v60 or v60, v60, (unit6.frameW or 32) / 2, v59)
										end

										break
									end
								end
							end

							if unit10.sprite == "EarthCrushProjectile" and unit10._primaryTarget == unit4 and p4.projectiles.EarthCrushProjectile and unit11.quads and unit11.quads[unit10.anim and unit10.anim.frame or 1] then
								love.graphics.setColor(1, 1, 1, 1)

								v55 = unit10.scale or 2

								love.graphics.draw(unit11.image, v54, math.floor(unit10.x + 0.5), math.floor(unit10.y + 0.5), 0, (unit10.flipX == true or (unit10.facing or 1) < 0) and -v55 or v55, v55, (unit11.frameW or 48) / 2, (unit11.frameH or 32) / 2)
							end
						end
					end
				end
			end

			drawVfxLayer(ui, p2, p3, p4, v33, v34, v5)

			if p3._crownOfBlades then
				require("src.ui.effects").crown_of_blades.draw(p3, p3._crownOfBlades.owner, v33, true)
			end

			__slotDrawBossSkillsAbove(p3)
			__slotDrawCrystalGuardShards(p3, v34)

			if _G.Render2 and _G.Render2.drawOverdriveState and ui and p3 and p2 then
				_G.Render2.drawOverdriveState(ui, p3)
			end

			if not v5 and not v6 then
				fn375 = function(unit, p2)
					local v2, v3
					if unit.isUndyingSoul or unit._tunnelHidden or unit._shadowWingHidden then
						return false
					end

					if unit._miracleHidden then
						return false
					end

					v2 = unit.hp or 0

					if (unit.maxhp or unit.hp or 1) <= 0 then
						return false
					end

					if p2 and p3 and p3.mode == "battle" and unit.alwaysShowBarInBattle == true then
						return true
					end

					if unit.dying then
						if unit.damagePopups and #unit.damagePopups > 0 then
							return true
						end

						return false
					end

					if v2 <= v3 * 0.3 then
						return true
					end

					if p2 and ((tonumber(unit._factionShieldHP) or 0) > 0 or unit._holyBarrierShield or require("src.game.combat").sturdy_shield.hasShield(unit) or require("src.game.combat").solitary_oath.hasShield(unit) or require("src.game.combat").broken_shield.hasShield(unit) or require("src.game.unit_abilities").guardian_oath.hasShield(unit)) then
						return true
					end

					if (unit._condemningSealT or 0) > 0 then
						return true
					end

					if p2 and (unit._lizardWarlordSkillBlocked == true or unit._hellWardenBlackoutBlocked == true) then
						return true
					end

					if p2 and unit._succubusCharm then
						return true
					end

					if p2 and unit._starlightTheft then
						return true
					end

					if (unit.hpbarShowT or 0) > 0 then
						return true
					end

					if p2 and ui.tooltip and ui.tooltip.isHighlighted and ui.tooltip:isHighlighted("ally", unit) then
						return true
					end

					return false
				end

				v38 = {}

				v39 = function(unit, p2, p3)
					local v3, v4, v5, v6, v7, v8, v9, v10
					local unit2, v12, v13, v14, v15, v16, v17, v18
					if not unit or not unit.alive and (not unit.dying or not unit.damagePopups or #unit.damagePopups <= 0) then
						return
					end

					if unit._venomMawSwallowed then
						return
					end

					if unit.isUndyingSoul then
						return
					end

					if not fn375(unit, p2) then
						return
					end

					v3 = unit.hp or 0

					if (unit.maxhp or unit.hp or 1) <= 0 then
						return
					end

					v5 = math.max(0, math.min(1, v3 / v4))
					v6 = (unit._condemningSealT or 0) > 0 or v3 <= v4 * 0.3 or (unit.hpbarShowT or 0) > 0 or unit.dying and unit.damagePopups and #unit.damagePopups > 0 or p2 and (tonumber(unit._factionShieldHP) or 0) <= 0 and (unit._holyBarrierShield or require("src.game.combat").sturdy_shield.hasShield(unit) or require("src.game.combat").solitary_oath.hasShield(unit) or require("src.game.combat").broken_shield.hasShield(unit) or require("src.game.unit_abilities").guardian_oath.hasShield(unit)) or p2 and (unit._lizardWarlordSkillBlocked == true or unit._hellWardenBlackoutBlocked == true) or p2 and unit._succubusCharm ~= nil or p2 and unit._starlightTheft ~= nil or p2 and p3 and p3.mode == "battle" and unit.alwaysShowBarInBattle == true
					v7 = v27
					v8 = v28
					v9 = p2 and v33 or v34
					v10 = math.floor(unit.x + 0.5)
					unit2 = nil

					if p2 then
						if p4 and p4.units then
							if unit.sym == "W" then
								if not unit.subclass or not p4.units[unit.subclass] then
									unit2 = miniUnitSprite(p4, "W", unit.rank)
								else
									unit2 = p4.units[unit.subclass]
								end
							elseif unit.sym == "A" then
								if unit.subclassKey and p4.units[unit.subclassKey] then
									unit2 = p4.units[unit.subclassKey]
								elseif unit.subclassName and p4.units[unit.subclassName] then
									unit2 = p4.units[unit.subclassName]
								elseif unit.subclass and p4.units[unit.subclass] then
									unit2 = p4.units[unit.subclass]
								else
									unit2 = miniUnitSprite(p4, "A", unit.rank)
								end
							elseif unit.sym == "S" then
								if unit.subclassKey and p4.units[unit.subclassKey] then
									unit2 = p4.units[unit.subclassKey]
								elseif unit.subclassName and p4.units[unit.subclassName] then
									unit2 = p4.units[unit.subclassName]
								elseif unit.subclass and p4.units[unit.subclass] then
									unit2 = p4.units[unit.subclass]
								else
									unit2 = miniUnitSprite(p4, "S", unit.rank)
								end
							elseif unit.sym == "M" then
								if unit.subclassKey and p4.units[unit.subclassKey] then
									unit2 = p4.units[unit.subclassKey]
								elseif unit.subclassName and p4.units[unit.subclassName] then
									unit2 = p4.units[unit.subclassName]
								elseif unit.subclass and p4.units[unit.subclass] then
									unit2 = p4.units[unit.subclass]
								else
									unit2 = miniUnitSprite(p4, "M", unit.rank)
								end
							elseif unit.sym == "H" then
								if unit.subclassKey and p4.units[unit.subclassKey] then
									unit2 = p4.units[unit.subclassKey]
								elseif unit.subclassName and p4.units[unit.subclassName] then
									unit2 = p4.units[unit.subclassName]
								elseif unit.subclass and p4.units[unit.subclass] then
									unit2 = p4.units[unit.subclass]
								else
									unit2 = miniUnitSprite(p4, "H", unit.rank)
								end
							elseif unit.sym == "D" then
								if unit.subclass and p4.units[unit.subclass] then
									unit2 = p4.units[unit.subclass]
								elseif unit.subclassName and p4.units[unit.subclassName] then
									unit2 = p4.units[unit.subclassName]
								elseif unit.subclassKey and p4.units[unit.subclassKey] then
									unit2 = p4.units[unit.subclassKey]
								else
									unit2 = miniUnitSprite(p4, "D", unit.rank, unit.subclass or unit.subclassName or unit.subclassKey, unit.grade)
								end
							else
								unit2 = miniUnitSprite(p4, unit.sym, unit.rank, unit.subclass or unit.subclassName or unit.subclassKey, unit.grade)
							end
						end
					elseif p4 and p4.units and unit.skin then
						unit2 = p4.units[unit.skin]
					end

					if unit2 and unit2.frameW and unit2.frameH then
						v12, v13 = getUniformSpriteAnchor(v9, unit2)
						v10 = math.floor((unit.x or 0) - unit2.frameW * v12 * 0.5 + (p2 and (unit.subclass == "플레어" or unit.subclassName == "플레어") and -2 or 0) - 0 + unit2.frameW * v12 * 0.5 + 0.5)
					end

					v12 = nil
					v13 = math.floor(unit.y + 0.5) - math.floor(v9 / 2)
					v14 = v9
					v15 = 0

					if unit2 and unit2.frameW and unit2.frameH then
						if not p2 then
							v13 = math.floor(unit.y + 0.5) - (unit2.frameH or 32) * math.max(1, math.floor(v9 / (unit2.frameW > 0 and unit2.frameW or 32) + 0.5)) * 0.5
						else
							v16 = nil

							if require("src.ui.widgets").sprite_anchor.quantized(unit.sym, unit2) then
								v17 = v9 / (unit2.frameW > 0 and unit2.frameW or 32)

								if (not unit2.frameW or unit2.frameW < 48) and (not unit2.frameH or unit2.frameH < 48) then
									v16 = math.max(1, math.floor(v17 + 0.5))
								else
									v16 = math.max(1, math.ceil(v17 - 1e-06))
								end
							elseif unit.sym == "W" or unit.sym == "A" or unit.sym == "S" or unit.sym == "M" or unit.sym == "H" or unit.sym == "D" then
								v16 = getUniformSpriteAnchor(v9, unit2)
							else
								v16 = math.max(1, math.floor(v9 / (unit2.frameW > 0 and unit2.frameW or 32) + 0.5))

								if require("src.ui.widgets").sprite_anchor.isEnemySym(unit.sym) then
									v16 = require("src.ui.widgets").sprite_anchor.enemyScale(v9)
								end
							end

							v13 = unit.y - v9 / 2 + v9 - (unit2.frameH or 32) * math.abs(v16)
						end

						v15 = fn364(unit, unit2, v14)
					end

					if getUnitSubclass(unit, unit2, p4) then
						v17, v18 = getMagnusSpriteOffset(ui, math.abs(getUniformSpriteAnchor(v9, unit2)))
						v13 = v13 + v18 - 6
					end

					if (unit.subclass == "크러셔" or unit.subclassName == "크러셔" or unit.subclass == "젠" or unit.subclassName == "젠") and v15 <= 1 then
						v15 = -2 * v14 / (unit2 and unit2.frameH and unit2.frameH > 0 and unit2.frameH or 32)
					end

					v12 = v13 + v15 - __slotBattleSpriteAirLift(unit, v9)

					if unit.sym == "D" and (unit2.frameW and unit2.frameW >= 40 or unit2.frameH and unit2.frameH >= 40) then
						v12 = v12 - 4
					end

					v16 = tonumber(unit.enlargeScale) or 1

					if _G.Render2 and _G.Render2.getUnitDominionVisualScale then
						v16 = v16 * _G.Render2.getUnitDominionVisualScale(unit, v9)
					end

					if v16 > 1.001 then
						v12 = v13 + v14 - (v14 - v15) * v16
					end

					v13 = v10 - math.floor(v8 / 2)
					v14 = v12 - (v7 + fn347)

					if unit and (unit.subclass == "글룸" or unit.subclassName == "글룸" or unit.subclassKey == "글룸") then
						v14 = v14 - math.floor(4 * v9 / 32 + 0.5)
					end

					if p2 and p3 and p3.mode == "battle" and (unit.hpBarLiftBars or 0) > 0 then
						v14 = v14 - math.floor(v7 * (unit.hpBarLiftBars or 0) + 0.5)
					end

					unit._hpBarY = v14
					unit._hpBarX = v10

					table.insert(v38, {
						x = v13,
						y = v14,
						w = v8,
						h = v7,
						frac = v5,
						isAlly = p2,
						u = unit,
						must = v6,
						hideHpBar = p3 == true,
						depth = math.floor(unit.y + 0.5)
					})
				end

				v40 = ipairs
				unit4 = p3.allies or {}

				for v43, v44 in v40(unit4) do
					v39(v44, true)
				end

				v40 = p3 and p3.wave and (p3.wave.id or 0) % 10 == 0 and p3.mode == "battle"
				v41 = ipairs
				v43 = p3.enemies or {}

				for v44, unit5 in v41(v43) do
					if v40 and unit5.isBoss == true then
						v39(unit5, false, true)
					else
						v39(unit5, false)
					end
				end

				if 10 <= #v38 then
					unit4 = p2.x + math.floor(p2.w / 2)
					v43 = math.floor(p2.w * 0.4)
					v44 = unit4 - v43
					unit5 = unit4 + v43
					unit6 = {}

					for unit9, unit10 in ipairs(v38) do
						if v44 <= unit10.x + math.floor(unit10.w / 2) and unit11 <= unit5 then
							table.insert(unit6, unit10)
						elseif unit10.must then
							table.insert(unit6, unit10)
						end
					end

					v38 = unit6
				end

				for unit6, unit7 in ipairs(v38) do
					unit8 = false
					unit9 = false
					unit10 = 0

					if unit7.isAlly and unit7.u and not unit7.u.dying and ((unit7.u.rank or 1) >= 3 or unit7.u.subclass == "검황" or unit7.u.skill and unit7.u.skill.showBarInBattle == true) and p3 and p3.mode == "battle" then
						if __slotPassiveSkillBar(unit7.u) ~= nil then
							unit9, unit8, unit10 = __slotPassiveSkillBar(unit11)
						elseif unit11 and unit11.skill and (unit11.skill.kind == "ShieldWall" or unit11.skill.kind == "CounterStance") then
							unit10 = (unit11.skill.state == "precast" or unit11.skill.active or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(unit11.skill.cd or 6, 0.0001)))) and 1
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "CleaveBurst" then
							unit10 = math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "DarkHarvest" then
							unit10 = unit11.skill.ready and 1 or math.max(0, math.min(1, (unit11.skill.cdT or 0) / (unit11.skill.cd or 6)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "DarkBullet" then
							unit10 = (unit11.skill.ready or math.max(0, math.min(1, (unit11.skill.cdT or 0) / (unit11.skill.cd or 3)))) and 1
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "CurseOfRot" then
							unit10 = math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(unit11.skill.cd or 4, 0.0001)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "SacredMend" then
							v53 = unit11.skill.interval or 1
							unit10 = math.max(0, math.min(1, (v53 > 0 and (unit11.skill.t or 0) % v53 or 0) / math.max(v53, 0.0001)))
							unit9 = false
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "IronFormation" then
							unit10 = unit11.skill.active and 1 or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 2)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "BlackRain" then
							unit10 = unit11.skill.state == "casting" and 1 or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(unit11.skill.cd or 2, 0.0001)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "PreciseMark" then
							unit10 = math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(unit11.skill.cd or 2, 0.0001)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "AbyssThrust" then
							unit10 = unit11.skill.ready and 1 or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 3)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "DownStrike" then
							unit10 = (unit11.skill.state == "active" or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))) and 1
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "ImpactStrike" then
							unit10 = unit11.skill.state == "active" and 1 or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "BleedingStrike" then
							unit10 = (unit11.skill.state == "active" or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))) and 1
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "SavageSlash" then
							unit10 = unit11.skill.state == "active" and 1 or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))
							unit8 = true
						elseif unit11 and unit11.skill and (unit11.skill.kind == "GroundSlam" or unit11.skill.kind == "CrushingSlam") then
							unit10 = unit11.skill.state == "active" and 1 or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "SanctifiedStrike" then
							unit10 = unit11.skill.ready and 1 or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 3)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "SpiritBlessing" then
							unit10 = (unit11.skill.state == "active" or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 3)))) and 1
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "IroncladBreakthrough" then
							unit10 = unit11.skill.ready and 1 or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "HolyHornBash" then
							unit10 = math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "WindSprint" then
							unit10 = (unit11.skill.active or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))) and 1
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "DarkOrbCrash" then
							unit10 = (unit11.skill.state == "active" or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))) and 1
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "RootStrike" then
							unit10 = math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "BladeWave" then
							unit10 = unit11.skill.state == "active" and 1 or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "PiercingThrust" then
							unit10 = (unit11.skill.state == "active" or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))) and 1
							unit8 = true
						elseif unit11 and unit11.skill and (unit11.skill.kind == "StormBlade" or unit11.skill.kind == "TwinBolt" or unit11.skill.kind == "TripleShot" or unit11.skill.kind == "PrecisionShot") then
							unit10 = unit11.skill.state == "active" and 1 or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))
							unit8 = true
						elseif unit11 and unit11.skill and unit11.skill.kind == "Headshot" then
							unit10 = unit11._headshotReady and 1 or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))
							unit8 = true
						elseif unit11 and unit11.skill then
							unit10 = (unit11.skill.state == "active" or unit11.skill.state == "precast" or unit11.skill.state == "casting" or unit11.skill.ready) and 1 or math.max(0, math.min(1, (unit11.skill.cdT or 0) / math.max(0.001, unit11.skill.cd or 4)))
							unit8 = true
						end
					end

					unit10 = require("src.game.combat").retaliation_sigil.barFill(p3, unit7.u, unit10)
					unit11 = unit7.y

					if not unit7.u.dying and not unit7.hideHpBar then
						if (tonumber(unit7.u._factionShieldMax) or 0) > 0 or unit7.u._holyBarrierShield or require("src.game.combat").sturdy_shield.hasShield(unit7.u) or require("src.game.combat").solitary_oath.hasShield(unit7.u) or require("src.game.combat").broken_shield.hasShield(unit7.u) or require("src.game.unit_abilities").guardian_oath.hasShield(unit7.u) then
							__slotDrawBarWithFactionShield(unit7.x, unit11, unit7.frac, unit7.u)
						else
							v24(unit7.x, unit11, unit7.frac)
						end
					end

					if unit7.u and unit7.u.damagePopups and #unit7.u.damagePopups > 0 then
						v54 = (ui and ui.combatNumberFont or ui and ui.fontInfo and ui.fontInfo.path == require("src.data.font_resolver").resolve("src/data/font/Galmuri9W.fnt") and ui.font or love.graphics.getFont()):getHeight()
						v55 = #unit7.u.damagePopups

						for v59 = #unit7.u.damagePopups, 1, -1 do
							v60 = unit7.u.damagePopups[v59]
							unit12 = math.min(1, v60.t / v60.dur)
							v64 = math.min(1, unit12 / 0.34)
							v65 = 1 - (1 - v64) * (1 - v64) * (1 - v64)
							v66 = 0.48
							v67 = math.max(0, math.min(1, (unit12 - v66) / (1 - v66)))
							v69 = 12 * v65 - 2 * v67 * v67 * (3 - 2 * v67)
							v70 = 5 * (1 - v65)
							v71 = 1
							v73 = 0.38

							if unit12 < 0.12 then
								v74 = unit12 / v72
								v71 = v74 * v74
							elseif v73 < unit12 then
								v74 = (unit12 - v73) / (1 - v73)
								v71 = (1 - v74) * (1 - v74)
							end

							v76 = v60.skillBig == true

							love.graphics.setFont(v53)

							v80 = math.min(1, unit12 / 0.24)
							v82 = 0.36 + 0.64 * v80 * v80 * (3 - 2 * v80)
							v84 = math.floor(unit7.x + unit7.w / 2 - math.floor(v53:getWidth(v76 and tostring(math.abs(v60.amt)) .. "!" or tostring(math.abs(v60.amt))) * v82 / 2 + 0.5) + 0.5)
							v85 = math.floor(unit11 - 4 + v70 - (v55 - v59) * v54 * 0.8 - v69 + v54 * (1 - v82) * 0.5 + 0.5)

							if v76 then
								v84 = v84 + (math.floor((v60.t or 0) * 22) % 6 == 1 and -1 or v86 == 4 and 1 or 0)
							end

							v86 = nil
							v86 = (v60.kind ~= "heal" or {
								0.3,
								1,
								0.48
							}) and (v60.kind ~= "enemySkill" or {
								1,
								0.26,
								0.14
							}) and (not v76 or {
								1,
								0.86,
								0.25
							}) and (unit7.u.side ~= "enemy" or {
								0.86,
								0.86,
								0.86
							}) and {
								1,
								0.6,
								0.2
							}
							v89 = nil

							if math.max(0, math.min(1, (tonumber(v60.t) or 0) / (v76 and 0.19 or 0.15))) >= (v76 and 0.38 or 0.33) then
								v91 = (v88 - v90) / math.max(0.001, 1 - v90)
								v89 = 1 - v91 * v91
							else
								v89 = 1
							end

							v89 = math.max(0, math.min(1, v89))

							_G.__slotDrawPixelTextUnifiedFade(v77, v53, v84, v85, v82, {
								v86[1] + (1 - v86[1]) * v89,
								v86[2] + (1 - v86[2]) * v89,
								v86[3] + (1 - v86[3]) * v89
							}, math.max(v71, v89 * (v76 and 1 or 0.92)), v89, v76, v60)

							if v89 > 0 then
								v95, v96 = love.graphics.getBlendMode()

								love.graphics.setBlendMode("add", "alphamultiply")
								_G.__slotPrintPixelTextTinted(v77, v53, v84, v85, v82, {
									1,
									1,
									1,
									v89 * (v76 and 1 or 0.9)
								})
								love.graphics.setBlendMode(v95, v96)
								love.graphics.setColor(1, 1, 1, 1)
							end
						end

						love.graphics.setColor(1, 1, 1, 1)
					end

					v54 = {}

					if not (unit7.u and unit7.u.skill and unit7.u.skill.kind == "ShieldWall" and (unit7.u.skill.state == "precast" or unit7.u.skill.state == "active")) and unit7.u and (unit7.u.blindT or 0) > 0 then
						table.insert(v54, "blind")
					end

					if not v53 and unit7.u and (unit7.u.blockT or 0) > 0 then
						table.insert(v54, "block")
					end

					if not v53 and unit7.isAlly and unit7.u and (unit7.u.firebreatherBurn and (unit7.u.firebreatherBurn.t or 0) > 0 or unit7.u.doomDragonBurn and (unit7.u.doomDragonBurn.t or 0) > 0 or unit7.u.dragonkinBurn and (unit7.u.dragonkinBurn.t or 0) > 0) then
						table.insert(v54, "burn")
					end

					if not v53 and unit7.u and ((unit7.u._condemningSealT or 0) > 0 or unit7.isAlly and (unit7.u._lizardWarlordSkillBlocked == true or unit7.u._hellWardenBlackoutBlocked == true)) then
						table.insert(v54, (unit7.u._frostSpikeFreezeT or 0) > 0 and "ice" or "noskill")
					end

					if unit7.isAlly and unit7.u and unit7.u._succubusCharm then
						table.insert(v54, "succubus_charm")
					end

					if unit7.isAlly and unit7.u and unit7.u._starlightTheft and (unit7.u._starlightTheft.t or 0) > 0 then
						table.insert(v54, "starlight_theft")
					end

					v55 = p3 and (p3.timeStopT or 0) > 0

					if not v53 and v55 and unit7.u and (unit7.u.hp or 0) - (unit7.u._storedDamage or 0) <= 0 then
						table.insert(v54, "timeless_death")
					end

					__slotDrawBattleHpStatusIcons(v54, p4, unit7.x, unit11, v28)

					if unit8 then
						fn344(unit7.x, unit11 + v27 + 0, unit10, {
							passive = unit9,
							quarters = unit7.u.skill and unit7.u.skill.kind == "VictorySignal"
						})
					end
				end
			end

			drawStoneScene(ui, p2, p3, p4, v33, v5)

			if not v5 and not v6 then
				require("src.ui.effects").item_front.draw(p3)
			end

			if not v5 and not v6 then
				require("src.ui.effects").cosmic_pressure.drawDim(p3, p2)
				require("src.ui.effects").cosmic_pressure.draw(p3)
				require("src.ui.effects").cosmic_sovereign.drawAbove(p3)
			end

			drawWaveStartLabel(ui, p2, p3, v5, v27, v29)
			drawDebugSkillHUD(ui, p2, p3, v5)
		end

		love.graphics.setScissor()

		if not v5 and not v6 then
			_G.__slotDrawStage3ForegroundLayer(p2, p3, p4)
		end

		__slotDrawHellWardenBlackout(p2, p3, v5, v6)
		require("src.ui.effects").wave_banner.drawLate(ui, p2, p3, p4)

		if not v5 and not v6 then
			require("src.ui.effects").overtime.draw(ui, p2, p3)
		end

		if not v5 and not v6 and p4 and p4.ui and p4.ui.firemanBackground then
			love.graphics.setColor(1, 1, 1, 1)

			v33 = 0

			if ui and ui.firemanShake and ui.firemanShake.jx then
				v33 = ui.firemanShake.jx or 0
			end

			v34 = false

			if p3 and ui and ui.maxUnit and (p3.getOwnedUnitCount and p3:getOwnedUnitCount() or 0) > 5 + (upgrade.getMaxUnitBonus and upgrade.getMaxUnitBonus() or 0) then
				v34 = true
			end

			if ui and ui._coreSelect and ui._coreSelect.active then
				v34 = false
			end

			if v34 then
				ui._firemanBounds = ui._firemanBounds or nil
				fn369 = p4 and p4.ui and p4.ui.firemanBackgroundData

				if not ui._firemanBounds then
					fn370, fn375 = nil

					if fn369 then
						v39 = fn369:getHeight()
						v40 = fn369:getWidth()
						v41 = -1
						unit4 = v39
						v43 = -1
						v44 = 0.05

						for v48 = 0, v39 - 1 do
							for unit11 = 0, v38 - 1 do
								v53, v54, v55, v56 = fn369:getPixel(unit11, v48)

								if v44 < v56 then
									if unit11 < v40 then
										v40 = unit11
									end

									if v41 < unit11 then
										v41 = unit11
									end

									if v48 < unit4 then
										unit4 = v48
									end

									if v43 < v48 then
										v43 = v48
									end
								end
							end
						end

						if v40 <= v41 and unit4 <= v43 then
							fn370 = (v40 + v41) / 2
							fn375 = (unit4 + v43) / 2
						end
					end

					if not fn370 then
						v38, v39 = v32:getDimensions()
						fn375 = v39 * 0.5
						fn370 = v38 * 0.5
					end

					ui._firemanBounds = {
						cx = fn370,
						cy = fn375
					}
				end

				v40 = 1 + math.sin(love.timer.getTime() * 10) * 0.06
				v41 = math.floor(ui._firemanBounds.cx)
				unit4 = math.floor(ui._firemanBounds.cy)

				love.graphics.draw(v32, math.floor(v33 + v41), math.floor(unit4), 0, v40, v40, v41, unit4)
			else
				love.graphics.draw(v32, v33, 0)
			end
		end

		drawFireman(ui, p2, p3, v5, v6)

		if _G.__slotDrawBattleFastForwardButton then
			_G.__slotDrawBattleFastForwardButton(p2)
		end

		drawStoneUnit(ui, p2, p3, p4, v5)

		if _G.Render2 and _G.Render2.drawDpsButton and (not p3 or not p3.gameOver and not p3.classSelect) then
			_G.Render2.drawDpsButton(ui, p2, p4, v5, v6, p3)
		end

		if not v6 then
			ui._itemInfoOverlayLate = v9
		end

		if _G.Render2 and _G.Render2.drawRosterSpawnScreenEdgeGlow then
			love.graphics.push("all")
			love.graphics.origin()
			_G.Render2.drawRosterSpawnScreenEdgeGlow(p3, ui)
			love.graphics.pop()
		end

		love.graphics.setScissor()

		if not ui or not ui._classSelectHighResOverlay then
			M.drawClassSelectionModal(ui, p2, p3, p4, p2.x, p2.y, p2.w, p2.h, fn363)
		end

		if v6 then
			M.drawStoneQuestModal(ui, p2, p3, p4, p2.x, p2.y, p2.w, p2.h)
			v9()
		end

		if v7 ~= 0 then
			love.graphics.pop()
		end
	end
M.hitTestReadyIcon = function (ui, p2, ui2, p4, p5, p6)
		local v6, v7, v8, v11, v12, v14, v15, v16
		local v17, v18, v19, v20, v21, v23, v24, v25
		local v26, v27, v28, v30, v32, v33, v44, v45
		local v46, v47, v48, v49, v50, v51, v52, v55
		local v56, v60, v61, v62, v63, v64, v65
		if not ui2 or not p4 then
			return false
		end

		if ui2.awakeningModal and ui2.awakeningModal.doors then
			return false
		end

		if ui and ui._tutorialBlockNonSlot and not ui._tutorialAllowReadyIcon then
			return false
		end

		if ui and (ui._shopMode or ui._stoneMode) then
			return false
		end

		if ui and ui._stoneActivated and ui._stoneActivated.active then
			return false
		end

		if ui and ui.pauseOverlayState and (ui.pauseOverlayState.active or ui.pauseOverlayState.settingsMode) then
			return false
		end

		if ui2 and ui2.classSelect then
			return false
		end

		if ui2 and ui2.gameOver then
			return false
		end

		if ui and ui._coreSelect and ui._coreSelect.active then
			return false
		end

		if ui2.mode == "battle" then
			return false
		end

		if not ui2.waveTimer or not v6.dur or v6.dur <= 0 then
			return false
		end

		if _G.Render2 and _G.Render2.overSideWindow and _G.Render2.overSideWindow(ui, p4, p5, p6) then
			return false
		end

		v7 = 32
		v8 = math.floor(10 * ui.scale)
		v11 = nil
		v12 = p4 and p4.units and (p4.units.MiniSwordMan or p4.units.MiniArcherMan or p4.units.MiniSpearMan)
		v14 = ((not ui.battle or not ui.battle.allySize32 or ui.battle.allySize32 <= 0) and v7 * math.max(1, math.ceil(math.floor(math.min(p2.w - v8 * 2, p2.h - v8 * 2 - math.floor(22 * ui.scale)) * 0.12 * (ui.battle and ui.battle.unitScale or 1)) / v7)) or math.max(v7, math.floor(ui.battle.allySize32 / v7) * v7)) / math.max(1, v12 and v12.frameW or v7)
		v16 = v6.dur or 0
		v16 = nil

		if not (not ((v6.t or 0) >= v16) and v6.state ~= "fading" and p4 and p4.ui and (p4.ui.battleReadyClosed or p4.ui.battleReadyOpen) or p4 and p4.ui and (p4.ui.battleReadyOpen or p4.ui.battleReadyClosed)) then
			return false
		end

		v19 = ui.battle and ui.battle.readyIcon or {}
		v20 = math.floor((v19.padX ~= nil and v19.padX or 8) * ui.scale)
		v21 = math.floor((v19.padY ~= nil and v19.padY or 12) * ui.scale)
		v23 = math.floor(v16:getWidth() * v14 + 0.5)
		v24 = math.floor(v16:getHeight() * v14 + 0.5)
		v25, v26 = nil

		if (v19.anchor or "bottom-right") == "bottom-right" then
			v25 = math.floor(p2.x + p2.w - v23 - v20 + 0.5)
			v26 = math.floor(p2.y + p2.h - v24 - v21 + 0.5)
		else
			v25 = math.floor(p2.x + p2.w - v23 - v20 + 0.5)
			v26 = math.floor(p2.y + math.max(0, math.floor(p2.h * 0.12)) + 0.5)
		end

		if _G.Render2 and _G.Render2.battleReadyShiftX then
			v25 = v25 + _G.Render2.battleReadyShiftX(ui, p4, v25 + v23)
		end

		v28 = v6.state == "fading"
		v32 = (function (p1, p2, p3)
			local v3
			v3 = math.max(0, math.min(1, (p3 - p1) / (p2 - p1)))

			return v3 * v3 * (3 - 2 * v3)
		end)(0.7, 1, math.max(0, math.min(1, (v6.t or 0) / (v6.dur or 1)))) > 0.02 and not v28 and not v6.disabled and not coreSelect.hasPending(ui) and 1 or 0
		v33 = love.timer.getTime()
		v48 = v25 + require("src.ui.effects").core_selection.shakeX(ui, love.timer.getTime()) + math.floor(v23 / 2 + 0.5) + math.floor(v32 * 0.42 * (math.sin(2 * math.pi * (0.9 + 1.1 * v30) * v33) + 0.5 * math.sin(2 * math.pi * (1.2 + 0.8 * v30) * v33)) + 0.5)
		v49 = v26 + math.floor(v24 / 2 + 0.5) + math.floor(v32 * 0.42 * (math.cos(2 * math.pi * (1 + 1 * v30) * v33) + 0.5 * math.sin(2 * math.pi * (1.4 + 0.6 * v30) * v33)) + 0.5)
		v50 = 1

		if v28 then
			v51 = v6.fadeDur or 0.6
			v50 = math.max(0, math.min(1, 1 - math.max(0, math.min(v51, v6.fadeT or 0)) / v51))
		end

		v51 = 1

		if not v28 then
			v52 = v6.appearDur or 0.35
			v51 = math.max(0, math.min(1, math.max(0, math.min(v52, v6.appearT or 0)) / v52))
		end

		if (v28 and v50 or v51) <= 0.05 then
			return false
		end

		v55 = math.floor(math.max(v23, v24) * 0.24 + 1 + 0.5)
		v56 = math.max(2, math.floor(2 * v14 + 0.2))
		v60 = -math.pi / 2 + 2 * math.pi * (v28 and (v6 and v6.manualStart and v27 or 1) or v27)
		v61 = p5 - (v46 - math.floor(2.5 * v14 + 0.5) + v44)
		v62 = p6 - (v47 + v45)
		v65 = v55 + v56 * 0.5

		if math.max(0, v55 - v56 * 0.5) <= math.sqrt(v61 * v61 + v62 * v62) and v63 <= v65 then
			return true
		end

		v61 = nil

		if p4 and p4.ui then
			v61 = (v15 or v6.state == "fading") and (p4.ui.battleReadyOpenData or p4.ui.battleReadyClosedData) or p4.ui.battleReadyClosedData or p4.ui.battleReadyOpenData
		end

		if v61 and ui and ui.tooltip and ui.tooltip.hitTestImageAlpha then
			return ui.tooltip:hitTestImageAlpha(v61, v48, v49, v14, v14, v17 / 2, v18 / 2, p5, p6, 0.05)
		else
			v63 = v49 - math.floor(v24 / 2)
			v64 = v48 - math.floor(v23 / 2) <= p5 and p5 < v62 + v23 and v63 <= p6 and p6 < v63 + v24

			return v64
		end
	end
M.drawStoneQuestModal = function (p1, p2, p3, p4, p5, p6, p7, p8)
		local v8, v9, v10, v11, v12, v13, v14, v15
		local v16, v17, v18, v20, v21, v23, v24, v25
		local v26, v28, v29, v30, v31, item, item2, v34
		local v35, v36, v37, v38, v39, v40, v41, v42
		local v43, v44, v45, v46, v47, v48, v49, v50
		local v51, v52, v53, v54, v55, v56, v57, v58
		local v59, v60, v61, v62, v63, v64, v65, v66
		local v67, v68, v69, v70, v71, v72, v73, v74
		local v75, v76, v77, v78, v79, v80, v81, v82
		local v84, v85, v86, v87, v88, v89, v91, v92
		local v93, v94, v95, v97, v98, v99, v100, v101
		local textFit, v103, v104, v105, v106, v107, v108, v109
		local v110
		p4.ui = p4.ui or {}

		if not p4.ui.stoneQuestGradeIcons then
			p4.ui.stoneQuestGradeIcons = {}

			for v12, v13 in pairs({
				["상"] = "src/sprites/icons/stoneicon/00Agrade.png",
				["중"] = "src/sprites/icons/stoneicon/00Bgrade.png",
				S = "src/sprites/icons/stoneicon/00Sgrade.png",
				["하"] = "src/sprites/icons/stoneicon/00Cgrade.png"
			}) do
				v14, v15 = pcall(love.graphics.newImage, v13)

				if v14 and v15 then
					v15:setFilter("nearest", "nearest")

					p4.ui.stoneQuestGradeIcons[v12] = v15
				else
					p4.ui.stoneQuestGradeIcons[v12] = false
				end
			end
		end

		if p4.ui.stoneQuestInfoIcon == nil then
			p4.ui.stoneQuestInfoIcon = false
		end

		if p4.ui.stoneQuest == nil then
			v9, v10 = pcall(love.graphics.newImage, "src/sprites/background/mainbackground/stonequest.png")

			if v9 and v10 then
				v10:setFilter("nearest", "nearest")

				p4.ui.stoneQuest = v10
			else
				p4.ui.stoneQuest = false
			end
		end

		if p4.ui.stoneQuestLocked == nil then
			v9, v10 = pcall(love.graphics.newImage, "src/sprites/background/mainbackground/stonequestlocked.png")

			if v9 and v10 then
				v10:setFilter("nearest", "nearest")

				p4.ui.stoneQuestLocked = v10
			else
				p4.ui.stoneQuestLocked = false
			end
		end

		if p4.ui.stoneLockIcon == nil then
			v9, v10 = pcall(love.graphics.newImage, "src/sprites/icons/stoneicon/000lock.png")

			if not v9 or not v10 then
				p4.ui.stoneLockIcon = false
			else
				v10:setFilter("nearest", "nearest")

				p4.ui.stoneLockIcon = v10
			end
		end

		if p4.ui.stoneQuestBackground == nil then
			v9, v10 = pcall(love.graphics.newImage, "src/sprites/background/mainbackground/stonequestbackground.png")

			if v9 and v10 then
				v10:setFilter("nearest", "nearest")

				p4.ui.stoneQuestBackground = v10
			else
				p4.ui.stoneQuestBackground = false
			end
		end

		if not p4.ui.stoneQuest then
			return
		end

		v9 = function(p1)
			return math.floor((p1 or 0) + 0.5)
		end

		p1._stoneQuestHoverProgs = p1._stoneQuestHoverProgs or {
			0,
			0,
			0
		}
		v10 = p1 and p1.tooltip and p1.tooltip.mouseX or -999
		v11 = p1 and p1.tooltip and p1.tooltip.mouseY or -999
		v12 = love.timer.getDelta()
		v13 = nil
		p1._ownedStones = p1._ownedStones or {
			0,
			0,
			0
		}
		p1._stoneQuestCardHitAreas = p1._stoneQuestCardHitAreas or {}
		v14 = p7
		v15 = p8
		v16 = p1.imprintPanel and p1.imprintPanel.promotionBar and p1.imprintPanel.promotionBar.stoneQuestCards
		v17 = math.floor(math.min(v16 and v16.cardW or 180, v14 * 0.28))
		v21 = 3
		v23 = p5 + math.floor((v14 - (v17 * v21 + math.floor(v17 * (v16 and v16.gapMul or p1 and p1.classCard and p1.classCard.gapMul or 0.2)) * (v21 - 1))) / 2)
		v24 = p6 + math.floor((v15 - math.floor(math.min(v16 and v16.cardH or 320, v15 * 0.8))) / 2)
		v25 = math.floor(12 * (p1.scale or 1))

		love.graphics.setColor(1, 1, 1, 1)

		for v29 = 1, v21 do
			v30 = v9(v23 + (v29 - 1) * (v17 + v20))
			v31 = v9(v24)
			item = v16 and v16[v29]
			v34 = stone.isBoughtCard(p1, v29)
			v35 = false
			v38 = 1 <= (p1._ownedStones and p1._ownedStones[v29] or 0)

			if stone.cardStone(p1, v29) then
				v35 = (stone.getQuestDef(item2.key, p1._stoneQuests[item2.key]) and v40.current or 0) >= (v40 and v40.target or 1) or v34
			end

			v39 = false

			if v35 and not v38 and v30 <= v10 and v10 < v30 + v17 and v31 <= v11 and v11 < v31 + v18 then
				v39 = true
			end

			p1._stoneQuestCardHitAreas[v29] = {
				x = v30,
				y = v31,
				w = v17,
				h = v18,
				canClaim = v35 and not v38,
				stoneDef = item2
			}
			v40 = stone.canReroll and v30 <= v10 and v10 < v30 + v17 and v31 <= v11 and v11 < v31 + v18 and stone.canReroll(p1, v29) and __slotDrawRichTextWithStatIcons and true or false
			p1._stoneQuestHoverProgs = p1._stoneQuestHoverProgs or {
				0,
				0,
				0
			}
			v41 = p1._stoneQuestHoverProgs[v29] or 0
			p1._stoneQuestHoverProgs[v29] = v41 + ((v39 and 1 or 0) - v41) * math.min(v12 * 12, 1)
			v31 = v31 - math.floor((v16 and v16.hover and v16.hover.liftPx or 6) * v41 + 0.5)

			if v35 and not v38 then
				v46 = getGradeWhitePixel()

				if getRoGlowShader() and v46 then
					v48, v49 = love.graphics.getBlendMode()

					love.graphics.setShader(v45)
					love.graphics.setBlendMode("add", "alphamultiply")

					v50 = item2 and item2.glowColor or {
						0.95,
						0.88,
						0.75
					}

					v45:send("glowColor", {
						v50[1],
						v50[2],
						v50[3],
						0.45 * (0.85 + 0.15 * math.sin(love.timer.getTime() * 3.5)) * (0.6 + 0.4 * v41)
					})
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(v46, v30 + math.floor(v17 * 0.5), v31 + math.floor(v18 * 0.5), 0, v17 * 2.4, v18 * 2, 0.5, 0.5)
					love.graphics.setShader(love.graphics.getShader())
					love.graphics.setBlendMode(v48, v49)
				end
			end

			v45 = v8

			if v38 and p4.ui.stoneQuestLocked then
				v45 = p4.ui.stoneQuestLocked
			end

			v46, v47 = v45:getDimensions()
			v48 = 2
			v51 = v30 + math.floor((v17 - v46 * v48) / 2 + 0.5)
			v52 = v31 + math.floor((v18 - v47 * v48) / 2 + 0.5)

			if v39 and getImageOutlineShader() then
				love.graphics.setShader(v53)
				v53:send("texelStep", {
					1 / (v46 * v48),
					1 / (v47 * v48)
				})
				v53:send("outlineColor", {
					0.93,
					0.9,
					0.95,
					1
				})
				v53:send("threshold", 0.01)
				v53:send("radiusPx", 2)
				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.draw(v45, v51, v52, 0, v48, v48)
				love.graphics.setShader()
			end

			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(v45, v51, v52, 0, v48, v48)

			if item2 and not v38 then
				if p4.ui.stoneQuestGradeIcons and p4.ui.stoneQuestGradeIcons[stone.getQuestDef(item2.key, p1._stoneQuests[item2.key]) and v54.difficulty or item2.questRequirements and item2.questRequirements.difficulty] then
					v57, v58 = v56:getDimensions()
					v59 = v16 and v16.grade or {}
					v60 = item and item.grade or {}
					v61 = v60.scale or v59.scale or 2

					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(v56, v30 + v17 - v57 * v61 + math.floor((v60.x ~= nil and v60.x or v59.x or -10 or 0) * (p1.scale or 1) + 0.5), v31 + math.floor((v60.y ~= nil and v60.y or v59.y or 12 or 0) * (p1.scale or 1) + 0.5), 0, v61, v61)
				end

				v57 = math.max(0, math.min(1, (v54 and v54.current or v34 and 1 or 0) / math.max(1, v54 and v54.target or 1)))
				p4.ui.stoneIcons = p4.ui.stoneIcons or {}

				if p4.ui.stoneIcons[item2.key] == nil then
					v59, v60 = pcall(love.graphics.newImage, item2.icon)

					if v59 and v60 then
						v60:setFilter("nearest", "nearest")

						p4.ui.stoneIcons[item2.key] = v60
						v58 = v60
					else
						p4.ui.stoneIcons[item2.key] = false
					end
				end

				v59 = math.floor(v50 * 0.3)
				v61 = v30 + math.floor((v17 - math.floor(v17 * 0.8)) / 2)
				v62 = p1.classCard and p1.classCard.iconOffsetY or -8
				v63 = (item and item.icon and item.icon.x or 0) * (p1.scale or 1)
				v65 = v52 + 8 + (item and item.icon and item.icon.y or 24) * (p1.scale or 1) - 24 * (p1.scale or 1)

				if v58 then
					v66, v67 = v58:getDimensions()
					v68 = 2
					v69 = v61 + math.floor((v60 - v66 * v68) / 2 + 0.5) + v63
					v70 = v65 + math.floor((v59 - v67 * v68) / 2 + 0.5)

					shadow.draw(v69 + v66 * v68 / 2, v70 + v67 * v68 + 2 * v68, 16, 6, v68, 1, nil, 2)
					require("src.ui.effects").stone_grade.drawStone(item2.grade, v58, v69, v70, v68, love.timer.getTime(), 1, v29)

					v74 = v66 * v68
					v75 = v67 * v68

					if p1._stoneQuestCardHitAreas[v29] then
						p1._stoneQuestCardHitAreas[v29].icon = {
							x = v69,
							y = v70,
							w = v74,
							h = v75
						}
					end

					if v69 <= v10 and v10 < v69 + v74 and v70 <= v11 and v11 < v70 + v75 and (item2 and require("src.game.stone").effectiveProbs(item2.probs) or nil) then
						v78 = _G.currentGameLang or "ko"
						v13 = {
							key = tostring(v29) .. "|" .. item2.key,
							anchorX = v69 + math.floor(v74 * 0.5 + 0.5),
							anchorY = v70 + math.floor(v75 + 4),
							probs = v77,
							prismLocked = v76.isPrismLocked(item2.probs),
							special = item2.special,
							packText = language.getStoneDesc(item2.key, item2.desc, v78),
							stoneName = language.getStoneName(item2.key, item2.name, v78)
						}
					end
				end

				v67 = language.getStoneName(item2.key, item2.name, _G.currentGameLang or "ko")

				if (p1.font or love.graphics.getFont()) and v68.setFilter then
					v68:setFilter("nearest", "nearest")
					love.graphics.setFont(v68)
				end

				v72 = p1.scale or 1
				v72 = v30 + math.floor((v17 - v68:getWidth(v67)) / 2) + (item and item.name and item.name.x or 0) * (p1.scale or 1)
				v73 = math.max(v52 + 76, v65 + v59 + v25 + (p1.classCard and p1.classCard.nameOffsetY or -8) + (item and item.name and item.name.y or 0) * v72)

				if language.getText("stone.short." .. item2.key, v66) == "stone.short." .. item2.key then
					v74 = v67
				end

				v75 = require("src.ui.widgets").text_fit

				if math.max(0, math.min(2, math.ceil((v68:getWidth(v74) - 68) / 4))) > 0 then
					p4.ui.stonePlateQuads = p4.ui.stonePlateQuads or {}

					if not p4.ui.stonePlateQuads[v76] then
						v78, v79 = v8:getDimensions()
						p4.ui.stonePlateQuads[v76] = {
							left = love.graphics.newQuad(11, 36, v76 + 1, 9, v78, v79),
							right = love.graphics.newQuad(50 - v76, 36, v76 + 1, 9, v78, v79)
						}
					end

					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(v8, v77.left, v51 + (11 - v76) * 2, v52 + 72, 0, 2, 2)
					love.graphics.draw(v8, v77.right, v51 + 100, v52 + 72, 0, 2, 2)
				end

				v77 = 68 + v76 * 4

				love.graphics.setColor(0.23, 0.2, 0.16, 1)
				v75.draw(v75.fit(v74, v77, v68, {
					maxH = v68:getHeight()
				}), v51 + 62 - v77 / 2, v73, v77, v68:getHeight(), {
					align = "center",
					key = "stone_name:" .. v74
				})

				v75 = math.floor((v16 and v16.barH or 4) * (p1.scale or 1))
				v78 = p1.scale or 1
				v78 = (item and item.progText and item.progText.x or 0) * (p1.scale or 1)
				v82 = v68:getWidth(string.format("%d/%d", v55, v56))
				v85 = v30 + math.floor((v17 - math.floor((v16 and v16.barW or v17 * 0.55) * (p1.scale or 1))) / 2) + (item and item.bar and item.bar.x or 0) * (p1.scale or 1)
				v86 = v73 + v68:getHeight() + (item and item.progText and item.progText.y or 4) * (p1.scale or 1) + math.floor(v68:getHeight() * (v16 and v16.progTextScale or 1) + 0.5) + 3 + (item and item.bar and item.bar.y or 0) * v78

				if not v35 then
					love.graphics.setColor(v16 and v16.incompleteColor or {
						0.82,
						0.52,
						0.1,
						1
					})
				else
					love.graphics.setColor(v16 and v16.completeColor or {
						0.15,
						0.55,
						0.25,
						1
					})
				end

				love.graphics.print(v80, math.floor(v85 + v78), math.floor(v84), 0, v81, v81)

				if p3 and p3.sandboxMode then
					v87 = math.floor(10 * (p1.scale or 1))
					v88 = math.floor(3 * (p1.scale or 1))
					v91 = math.floor(v85 + v78) + math.floor(v82 * v81 + 0.5) + v88
					v92 = math.floor(v84)
					v93 = v91 + v87 + v88

					love.graphics.setColor(0.2, 0.75, 0.2, 1)
					love.graphics.rectangle("fill", v91, v92, v87, v87)
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.print("+", v91 + math.floor(v87 * 0.25), v92 - 1, 0, v81, v81)
					love.graphics.setColor(0.75, 0.2, 0.2, 1)
					love.graphics.rectangle("fill", v93, v92, v87, v87)
					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.print("-", v93 + math.floor(v87 * 0.3), v92 - 1, 0, v81, v81)

					p1._stoneQuestSandboxBtns = p1._stoneQuestSandboxBtns or {}
					p1._stoneQuestSandboxBtns[v29] = {
						plus = {
							x = v91,
							y = v92,
							w = v87,
							h = v87
						},
						minus = {
							x = v93,
							y = v92,
							w = v87,
							h = v87
						}
					}
				end

				love.graphics.setColor(v16 and v16.barBgColor or {
					0.38,
					0.35,
					0.26,
					0.6
				})
				love.graphics.rectangle("fill", v85, v86, v74, v75)

				if v57 > 0 then
					v89 = nil

					love.graphics.setColor(v57 >= 0.999 and (v16 and v16.completeColor or {
						0.15,
						0.55,
						0.25,
						1
					}) or v16 and v16.incompleteColor or {
						0.62,
						0.58,
						0.44,
						1
					})
					love.graphics.rectangle("fill", v85, v86, math.max(1, math.floor(v74 * v57)), v75)
				end

				if v54 or v34 then
					v88 = _G.currentGameLang or "ko"
					v92 = v86 + v75 + (item and item.desc and item.desc.y or 10) * (p1.scale or 1)
					v93 = v68:getHeight()
					textFit = require("src.ui.widgets").text_fit.fitBlock(v54 and require("src.game.quest").description(v54, v88) or language.getText("stone_bought_card_desc", v88), math.max(16, math.min(math.floor((v16 and v16.descW or 140) * (p1.scale or 1)), v51 + v49 - 16 - math.floor(v85 + (item and item.desc and item.desc.x or 0) * (p1.scale or 1)))), math.max(v93, math.min(math.floor(v92 + v93 + (item and item.status and item.status.y or 40) * (p1.scale or 1)) - 3, v52 + 184) - v92), v68, {
						inkBottomPx = 2,
						allowSmall = false,
						lineH = v93 + math.floor((v16 and v16.lineSpacing or 2) * (p1.scale or 1)),
						lang = v88,
						wrap = __slotWrapRichTextWithStatIcons
					})

					while textFit.scroll and v100 > 2 do
						v101.lineH = v93 + v100 - 1
						textFit = v99.fitBlock(v89, v95, v98, v68, v101)
					end

					if textFit.scroll then
						v101.allowSmall = true
						textFit = v99.fitBlock(v89, v95, v98, v68, v101)
					end

					v103 = v16 and v16.descNumberColor or {
						0.66,
						0.33,
						0.04,
						1
					}
					v104 = v16 and v16.descTermColor or {
						0.58,
						0.18,
						0.14,
						1
					}
					v105 = {}
					v110 = v88

					for v109, v110 in ipairs(require("src.game.quest").highlightTerms(v110)) do
						v105[v110] = v104
					end

					love.graphics.setColor(v16 and v16.descColor or {
						0.325,
						0.275,
						0.216,
						1
					})
					v99.drawBlock(textFit, v94, v92, v95, v98, {
						key = "stone-quest-" .. (v54 and v54.id or "bought") .. "-" .. v88,
						draw = function (p1, p2, p3, p4)
							p4.numberColor = {
								v103[1],
								v103[2],
								v103[3],
								(v103[4] or 1) * (p4.bodyColor and p4.bodyColor[4] or 1)
							}
							p4.termColors = v105

							return __slotDrawRichTextWithStatIcons(p1, p2, p3, p4)
						end
					})

					v106 = _G.currentGameLang or "ko"
					v107, v108 = nil

					if not v54 then
						v108 = "complete"
						v107 = language.getText("quest_status_complete", v106)
					else
						v107, v108 = require("src.game.quest").statusText(v54, v106, p1, p3)
					end

					v109 = v49 - 24
					v110 = v51 + 13

					if v35 then
						love.graphics.setColor(v16 and v16.completeColor or {
							0.15,
							0.55,
							0.25,
							1
						})
					elseif v108 == "failed" then
						love.graphics.setColor(v16 and v16.failedColor or {
							0.55,
							0.22,
							0.18,
							1
						})
					else
						love.graphics.setColor(v16 and v16.incompleteColor or {
							0.62,
							0.58,
							0.44,
							1
						})
					end

					v99.draw(v99.fit(v107, v109, v68, {
						maxH = v68:getHeight(),
						lang = v106
					}), v110, v97, v109, v68:getHeight(), {
						align = "center",
						key = "stone-status-" .. v29
					})
				end
			end

			if item2 then
				if p4.ui._stoneSlotFont == nil then
					v55, v56 = pcall(love.graphics.newFont, require("src.data.font_resolver").resolve("src/data/font/Galmuri9WS.fnt"))

					if v55 and v56 then
						v56:setFilter("nearest", "nearest")
						require("src.data.font_resolver").attachFallbacks(v56, v54)

						if require("src.data.font_resolver").isChinese() and _G.registerChineseShadowFont then
							_G.registerChineseShadowFont(v56)
						end

						if require("src.data.font_resolver").isChinese() and _G.registerChineseLatinFallbackFont and love.filesystem.getInfo(v53) then
							v58, v59 = pcall(love.graphics.newFont, _G.resolveChineseLatinFallbackPath and _G.resolveChineseLatinFallbackPath(v53) or v53)

							if v58 and v59 then
								v59:setFilter("nearest", "nearest")
								_G.registerChineseLatinFallbackFont(v56, v59)
							end
						end

						p4.ui._stoneSlotFont = v56
					else
						p4.ui._stoneSlotFont = false
					end
				end

				if p4.ui._stoneSlotFont then
					v54 = v16 and v16.slotText or {}
					v55 = item and item.slotText or {}
					v56 = v55.scale or v54.scale or 1
					v57 = p1._ownedStones and p1._ownedStones[v29] or 0
					v58 = 1
					v59 = v55.color or v54.color or {
						1,
						1,
						1,
						1
					}
					v60 = (v55.letterSpacing or v54.letterSpacing or 2) * (p1.scale or 1)
					v61 = (v55.x ~= nil and v55.x or v54.x or 0) * (p1.scale or 1)
					v62 = (v55.y ~= nil and v55.y or v54.y or 6) * (p1.scale or 1)
					v64 = love.graphics.getFont()

					love.graphics.setFont(v53)

					v65 = 0

					for v69 = 1, #string.format("%d/%d", v57, v58) do
						v65 = v65 + v53:getWidth(v63:sub(v69, v69)) * v56

						if v69 < #v63 then
							v65 = v65 + v60
						end
					end

					v66 = v30 + math.floor((v17 - v65) / 2 + 0.5) + v61
					v67 = v31 + v44 + v18 + v62

					if not v40 then
						love.graphics.setColor(v59)

						v68 = v66

						for v72 = 1, #v63 do
							v73 = v63:sub(v72, v72)

							love.graphics.print(v73, v68, v67, 0, v56, v56)

							v68 = v68 + v53:getWidth(v73) * v56 + v60
						end
					else
						if not rawget(_G, "Controller") or not v68.isPad or not v68.isPad() or not v68.glyphRowSize then
							v68 = nil
						end

						v69 = require("src.data.language").getText(v68 and "stone_quest_reroll_hint_pad" or "stone_quest_reroll_hint", _G.currentGameLang or "ko")
						v71 = {
							scale = 1,
							font = p1 and p1.font or v53
						}
						v72 = 0
						v73 = 0

						if v68 then
							v72, v73 = v68.glyphRowSize({
								"@inspect"
							})
						end

						v75 = v30 + math.floor((v17 - (__slotRichTextWidthWithStatIcons(v69, v71) + (v68 and v72 + 3 or 0))) / 2 + 0.5)
						v76 = v67 + math.floor((v53:getHeight() * v56 - v70:getHeight()) / 2 + 0.5)

						love.graphics.setFont(v70)

						if v68 then
							v68.drawGlyphRow({
								"@inspect"
							}, v75, v76 + math.floor((v70:getHeight() - v73) / 2 + 0.5))

							v75 = v75 + v72 + 3
						end

						love.graphics.setColor(1, 1, 1, 1)
						__slotDrawRichTextWithStatIcons(v69, v75, v76, v71)
					end

					if v64 then
						love.graphics.setFont(v64)
					end
				end

				if v38 and p4.ui.stoneLockIcon then
					v53 = p4.ui.stoneLockIcon
					v54, v55 = v53:getDimensions()
					v56 = 2

					love.graphics.setColor(1, 1, 1, 1)
					love.graphics.draw(v53, v30 + math.floor((v17 - v54 * v56) / 2 + 0.5), v31 + math.floor((v18 - v55 * v56) / 2 + 0.5), 0, v56, v56)

					if (p1.font or love.graphics.getFont()) and v59.setFilter then
						v59:setFilter("nearest", "nearest")
					end

					love.graphics.setFont(v59)
					love.graphics.setColor(v16 and v16.incompleteColor or {
						0.62,
						0.58,
						0.44,
						1
					})
					love.graphics.print(v77, v30 + math.floor((v17 - v59:getWidth(language.getText("quest_status_locked", _G.currentGameLang or "ko"))) / 2) + (item and item.status and item.status.x or 0) * (p1.scale or 1), v31 + v25 + (p1.classCard and p1.classCard.iconOffsetY or -8) + (item and item.icon and item.icon.y or 24) * (p1.scale or 1) + math.floor(v18 * 0.45) + v25 + (p1.classCard and p1.classCard.nameOffsetY or -8) + (item and item.name and item.name.y or 0) * (p1.scale or 1) + v59:getHeight() + (item and item.progText and item.progText.y or 4) * (p1.scale or 1) + math.floor(v59:getHeight() * (v16 and v16.progTextScale or 1) + 0.5) + 3 + (item and item.bar and item.bar.y or 0) * (p1.scale or 1) + math.floor((v16 and v16.barH or 4) * (p1.scale or 1)) + (item and item.desc and item.desc.y or 10) * (p1.scale or 1) + v59:getHeight() + (item and item.status and item.status.y or 40) * (p1.scale or 1))

					if love.graphics.getFont() then
						love.graphics.setFont(v78)
					end
				end
			end
		end

		if not v13 or not p1 or not p1.tooltip then
			require("src.ui.effects").stone_tooltip.clear(p1)
		else
			v28, v29 = require("src.ui.effects").stone_tooltip.appear(p1, v26.key or v26.probs, love.timer and love.timer.getTime and love.timer.getTime() or os.clock())

			if p1.tooltip and p1.tooltip.font or p1.font then
				love.graphics.setFont(v30)
			end

			v31 = p1.scale or 1
			item = p1 and p1.tooltip and p1.tooltip.padPx or math.floor(6 * v31 + 0.5)
			item2 = p1 and p1.slotBookIcon and p1.slotBookIcon.tooltipRowGapPx or math.floor(4 * v31 + 0.5)
			v34 = v30 and v30:getHeight() or 8
			v35 = constants and constants.unitGrades or {}
			v36 = v35.order or {
				"normal",
				"advanced",
				"rare",
				"legendary",
				"prism"
			}
			v37 = v35.labels or {}
			v38 = v35.colors or {}
			v39 = p1 and p1.slotBookIcon and p1.slotBookIcon.tooltipIconGapPx or math.floor(12 * v31 + 0.5)
			v40 = p4 and p4.ui and p4.ui.slotLock
			v41 = p1 and p1.slotBookIcon and p1.slotBookIcon.tooltipLockScale or 1
			v42 = v40 and math.floor(v40:getWidth() * v41 + 0.5) or math.max(7, math.floor(v34 * 0.8 + 0.5))
			v43 = v40 and math.floor(v40:getHeight() * v41 + 0.5) or math.max(8, math.floor(v34 * 0.9 + 0.5))

			v44 = function(p1)
				local v1, v2, v3
				if type(rawget(_G, "measureChineseMixedTextWidth")) == "function" then
					v2, v3 = pcall(v1, p1, v30)

					if v2 and type(v3) == "number" then
						return v3
					end
				end

				return v30 and v30:getWidth(p1) or 0
			end

			v45 = 0
			v46 = 0
			v47 = {}

			v48 = function(p1)
				local v1
				v1 = p1 * 100

				if math.abs(v1 - math.floor(v1 + 0.5)) < 1e-06 then
					return string.format("%d%%", math.floor(v1 + 0.5))
				end

				return string.format("%.1f%%", v1)
			end

			v49 = math.floor(3 * v31 + 0.5)

			for v53, v54 in ipairs(v36) do
				v55 = tonumber(v26.probs and v26.probs[v54]) or 0
				v61 = v37[v54] or language.getGradeLabel(v54, v54, "en") or v54
				v59 = v54 == "prism" and v26.prismLocked and language.getText("stone_prism_locked_hint", _G.currentGameLang or "ko") or nil
				v61 = v55 <= 0 and v42 + (v59 and v49 + v44(v59) or 0) or v44(v48(v55))

				if v45 < v44(language.getGradeLabel(v54, v61, _G.currentGameLang or "ko")) then
					v45 = v60
				end

				if v46 < v61 then
					v46 = v61
				end

				v47[#v47 + 1] = {
					key = v54,
					label = v58,
					pct = v57,
					locked = v56,
					hint = v59
				}

				if v54 == "advanced" and (tonumber(v26.special) or 0) > 0 then
					v65 = v37.special or "특수"
					v65 = v44(v48(tonumber(v26.special) or 0))

					if v45 < v44(language.getGradeLabel("special", v65, _G.currentGameLang or "ko")) then
						v45 = v64
					end

					if v46 < v65 then
						v46 = v65
					end

					v47[#v47 + 1] = {
						locked = false,
						key = "special",
						label = v62,
						pct = v63
					}
				end
			end

			v50 = {}
			v51 = {
				font = v30,
				assets = p4,
				bodyColor = {
					1,
					0.86,
					0.45,
					v28
				},
				numberColor = {
					0.6,
					1,
					0.6,
					v28
				},
				outlineColor = {
					0.1294117647,
					0.0980392157,
					0.1333333333,
					v28
				}
			}

			if v26.packText and v26.packText ~= "" and v30 then
				v56 = math.max(math.floor(120 * v31 + 0.5), v45 + v39 + v46)
				v57 = v51

				for v56, v57 in ipairs(__slotWrapRichTextWithStatIcons(v26.packText, v56, v57)) do
					if v52 < __slotRichTextWidthWithStatIcons(v57, v51) then
						v52 = v58
					end
				end

				v26._packW = v52
			end

			v57 = item * 2 + (p1 and p1.slotBookIcon and p1.slotBookIcon.tooltipPadLeftPx or math.floor(2 * v31 + 0.5)) + (p1 and p1.slotBookIcon and p1.slotBookIcon.tooltipPadRightPx or math.floor(2 * v31 + 0.5)) + math.max(v45 + v39 + v46, v26._packW or 0)
			v59 = item * 2 + (p1 and p1.slotBookIcon and p1.slotBookIcon.tooltipPadTopPx or math.floor(2 * v31 + 0.5)) + (p1 and p1.slotBookIcon and p1.slotBookIcon.tooltipPadBottomPx or math.floor(3 * v31 + 0.5)) + (#v50 > 0 and #v50 * v34 + (#v50 - 1) * item2 + item2 * 2 or 0) + #v47 * v34 + (#v47 - 1) * item2
			v62 = v26.anchorY + (p1 and p1.slotBookIcon and p1.slotBookIcon.tooltipGapPx or math.floor(6 * v31 + 0.5)) + (p1 and p1.slotBookIcon and p1.slotBookIcon.tooltipOffsetY or 0) + 2

			if v26.anchorX - math.floor(v57 * 0.5 + 0.5) + (p1 and p1.slotBookIcon and p1.slotBookIcon.tooltipOffsetX or 0) + v57 > p1.virtual.W - 2 then
				v61 = p1.virtual.W - 2 - v57
			end

			if v61 < 2 then
				v61 = 2
			end

			if v62 + v59 > p1.virtual.H - 2 then
				v62 = p1.virtual.H - 2 - v59
			end

			if v62 < 2 then
				v62 = 2
			end

			v62 = require("src.ui.effects").stone_tooltip.placeY(v62, v59, p1.virtual.H, v29)

			if not p1.tooltip.drawPixelRoundedRect then
				love.graphics.setColor(0, 0, 0, 0.85)
				love.graphics.rectangle("fill", math.floor(v61 + 0.5), math.floor(v62 + 0.5), v57, v59, 6, 6)
			else
				p1.tooltip:drawPixelRoundedRect(math.floor(v61 + 0.5), math.floor(v62 + 0.5), v57, v59, {
					0,
					0,
					0,
					0.85
				}, nil)
			end

			v65 = math.floor(v61 + item + v53 + 0.5)
			v66 = math.floor(v62 + item + v55 + 0.5)

			v67 = function(p1, p2)
				local v2, v3, v4, v5, v6, v7, v8
				if v40 then
					love.graphics.setColor(1, 1, 1, v28)
					love.graphics.draw(v40, math.floor(p1 + 0.5), math.floor(p2 + 0.5), 0, v41, v41)

					return
				end

				v2 = v42
				v3 = v43
				v4 = math.max(5, math.floor(v2 * 0.86 + 0.5))
				v5 = math.max(4, math.floor(v3 * 0.52 + 0.5))
				v6 = math.floor(p1 + (v2 - v4) * 0.5 + 0.5)
				v7 = math.floor(p2 + v3 - v5 + 0.5)
				v8 = math.max(4, v4 - 2)

				love.graphics.setColor(0.48, 0.48, 0.48, v28)
				love.graphics.rectangle("line", math.floor(p1 + (v2 - v8) * 0.5 + 0.5), math.floor(p2 + 1 + 0.5), v8, math.max(3, math.floor(v3 * 0.45 + 0.5)), 2, 2)
				love.graphics.rectangle("fill", v6, v7, v4, v5)
				love.graphics.setColor(0.28, 0.28, 0.28, v28)
				love.graphics.rectangle("fill", v6 + math.floor(v4 * 0.5), v7 + 2, 1, math.max(1, v5 - 3))
			end

			if #v50 > 0 then
				for v71, v72 in ipairs(v50) do
					__slotDrawRichTextWithStatIcons(v72, v65, v66 - 1, v51)

					v66 = v66 + v34 + item2
				end

				v66 = v66 + item2
			end

			for v71, v72 in ipairs(v47) do
				v73 = v38[v72.key] or {
					1,
					1,
					1,
					1
				}

				if v72.key == "special" then
					v73 = {
						0.9411764705882353,
						0.30980392156862746,
						0.8470588235294118,
						1
					}
				end

				if v72.key == "prism" then
					v75 = (love.timer.getAtTime and love.timer.getAtTime() or love.timer.getTime() or 0) * 0.5 % 1
					v76 = 2 * math.pi

					love.graphics.setColor(0.7 + 0.3 * math.cos(v76 * (v75 + 0)), 0.7 + 0.3 * math.cos(v76 * (v75 + 0.33)), 0.7 + 0.3 * math.cos(v76 * (v75 + 0.66)), v28)
				else
					love.graphics.setColor(v73[1] or 1, v73[2] or 1, v73[3] or 1, v28)
				end

				if not require("src.ui.effects").rarity_text.draw(v72.label, v65, v66 - 1, v72.key, v28) then
					love.graphics.print(v72.label, v65, v74)
				end

				v75 = v65 + v45 + v39

				if v72.locked then
					v67(v75, v74 + math.floor((v34 - v43) * 0.5 + 0.5))

					if v72.hint then
						love.graphics.setColor(0.75, 0.75, 0.75, v28)
						love.graphics.print(v72.hint, v75 + v42 + v49, v74)
					end
				else
					love.graphics.setColor(0.6, 1, 0.6, v28)
					love.graphics.print(v72.pct, v75, v74)
				end

				v66 = v66 + v34 + item2
			end
		end
	end
M.prewarmClassSelectionStaticStep = function (p1)
		local v1, v2, v3, v4, v5, v7, v8, v9
		local v10
		if not p1 then
			return false
		end

		v1 = caches.classSelectionStaticPrewarm

		if not caches.classSelectionStaticPrewarm or v1.assets ~= p1 then
			v2 = {}
			v3 = {}
			v4 = {}
			v5 = pairs
			v7 = skill and skill.definitions or {}

			for v8, v9 in v5(v7) do
				if type(v9 and v9.icon) == "string" and v10 ~= "" and not v4[v10] then
					v4[v10] = true
					v2[#v2 + 1] = v10
				end
			end

			table.sort(v2)

			v4 = {}
			v5 = ipairs
			v7 = randomoption and randomoption.catalog or {}

			for v8, v9 in v5(v7) do
				if type(v9 and v9.icon) == "string" and v10 ~= "" and not v4[v10] then
					v4[v10] = true
					v3[#v3 + 1] = v10
				end
			end

			table.sort(v3)

			v1 = {
				done = false,
				stage = 1,
				index = 1,
				assets = p1,
				baseImages = {
					{
						"classCardLocked",
						"src/sprites/background/button/classcardlocked.png"
					},
					{
						"stoneLockIcon",
						"src/sprites/icons/stoneicon/000lock.png"
					},
					{
						"classCard",
						"src/sprites/background/button/classcard.png"
					}
				},
				skillPaths = v2,
				randomOptionPaths = v3
			}
			caches.classSelectionStaticPrewarm = v1
		end

		if v1.done then
			return true
		end

		while not v1.done do
			if v1.stage == 1 then
				if not v1.baseImages[v1.index] then
					v1.index = 1
					v1.stage = 2
				else
					v1.index = v1.index + 1

					pcall(loadUiImageCached, p1, v2[1], v2[2])

					return false
				end
			elseif v1.stage == 2 then
				v1.stage = 3

				if _G.Render2 and _G.Render2.prepareClassSelectionResources then
					pcall(_G.Render2.prepareClassSelectionResources)
				end

				return false
			elseif v1.stage == 3 then
				v1.stage = 4

				if _G.Render2 and _G.Render2.getPrismFoilShader then
					pcall(_G.Render2.getPrismFoilShader)
				end

				return false
			elseif v1.stage == 4 then
				v1.stage = 5

				if _G.Render2 and _G.Render2.getLegendaryFoilShader then
					pcall(_G.Render2.getLegendaryFoilShader)
				end

				return false
			elseif v1.stage == 5 then
				v1.stage = 6

				if _G.Render2 and _G.Render2.getTintedFoilShader then
					pcall(_G.Render2.getTintedFoilShader)
				end

				return false
			elseif v1.stage == 6 then
				v1.stage = 7

				if _G.Render2 and _G.Render2.getPrismGlowShader then
					pcall(_G.Render2.getPrismGlowShader)
				end

				return false
			elseif v1.stage == 7 then
				v1.stage = 8

				if _G.Render2 and _G.Render2.getGradeGlowShader then
					pcall(_G.Render2.getGradeGlowShader)
				end

				return false
			elseif v1.stage == 8 then
				v1.stage = 9

				pcall(getRoOutlineShader)

				return false
			elseif v1.stage == 9 then
				v1.stage = 10

				pcall(getRoGlowShader)

				return false
			elseif v1.stage == 10 then
				v1.stage = 11

				pcall(getGradeWhitePixel)

				return false
			elseif v1.stage == 11 then
				v1.stage = 12

				pcall(getSharedBeamMesh)

				return false
			elseif v1.stage == 12 then
				v1.stage = 13

				pcall(getAlphaMaskTintShader)

				return false
			elseif v1.stage == 13 then
				v1.stage = 14

				pcall(getWhiteFlashShader)

				return false
			elseif v1.stage == 14 then
				v1.stage = 15

				pcall(getSweepShader)

				return false
			elseif v1.stage == 15 then
				v1.stage = 16

				pcall(getImageOutlineShader)

				return false
			elseif v1.stage == 16 then
				v1.stage = 17
				v1.index = 1

				if _G.Render2 and _G.Render2.prepareWastelandPiperResources then
					pcall(_G.Render2.prepareWastelandPiperResources)
				end

				if _G.Render2 and _G.Render2.prepareSuccubusTemptResources then
					pcall(_G.Render2.prepareSuccubusTemptResources)
				end

				return false
			elseif v1.stage == 17 then
				if not v1.skillPaths[v1.index] then
					v1.index = 1
					v1.stage = 18
				else
					v1.index = v1.index + 1

					pcall(loadUiImageCachedNested, p1, "classCardSkillIcons", v2)

					if v1.index > #v1.skillPaths and #v1.randomOptionPaths == 0 then
						v1.done = true
					end

					return v1.done
				end
			else
				if not v1.randomOptionPaths[v1.index] then
					v1.done = true

					return true
				end

				v1.index = v1.index + 1

				pcall(loadUiImageCachedNested, p1, "randomOptionIcons", v2)

				if v1.index > #v1.randomOptionPaths then
					v1.done = true
				end

				return v1.done
			end
		end

		return true
	end
M.prepareClassSelectionModalAssets = function (p1, p2)
		local v2, v3, v7, v8, v12, v13
		if not p1 or not p2 then
			return false
		end

		v2 = p2.options or p2

		if type(v2) ~= "table" then
			return false
		end

		v3 = function(p1)
			if p1 then
				getRandomOptionIcon(p1, p1)
			end
		end

		for v7, v8 in ipairs(v2) do
			if p2.mode ~= "merc_contract" then
				getClassCardSkillIcon(p1, v8)
			end

			v3(v8 and v8.randomOption)

			if v8 and type(v8.randomOptions) == "table" then
				for v12, v13 in ipairs(v8.randomOptions) do
					v3(v13)
				end
			end
		end

		return true
	end
M.drawClassSelectionModal = function (p1, p2, p3, p4, p5, p6, p7, p8, p9)
		local v9, v10, v11, v12, v13, v14, v15, v16
		local v17, v18, v19, v20, v21, v22, v23, v24
		local v25, v26, v27, v28, fn398, v30, v31, v32
		local v33, v34, v35, v36, v37, v38, v39, v41
		local v42, v43, render2, v45, v46, v47, v48, v49
		local v50, v51, v52, v55, v57, v58, v59, v60
		local v61, v62, v63, v64, classCardExit, v66, v67, v68
		local v69, v70, v71, v72, v73, v74, v75, unit2
		local v77, v78, v79, unit, v81, v82, v83, v84
		local v85, v86, v87, v88, v89, v90, v91, v92
		local v93, v94, item, v96, v97, v98, v99, v100
		local v101, fn405, v103, v104, v105, v106, v107, v108
		local v109, v110, v111, v112, v113, v114, v115, v116
		local v117, v118, v119, v120, v121, v122, v123, v124
		local v125, v126, v129, v130, v131
		if p3 and p3.classSelect then
			v9 = function(p1)
				return math.floor((p1 or 0) + 0.5)
			end

			v10 = function(p1)
				local v1, v2, v3, v4, v5, v6, v7, v8
				local v9, v10, v11
				if not p1 then
					return nil, nil 
				end

				v2 = _G.currentGameLang or "ko"

				if not p3.classSelect._classCardSkillCache or v3.lang ~= v2 then
					v1._classCardSkillCache = {
						lang = v2,
						choices = {}
					}
				end

				if v3.choices[p1] then
					return v4.name, v4.desc, v4.cooldown
				end

				if v1.mode == "merc_contract" then
					v3.choices[p1] = {}

					return nil, nil 
				end

				if skill and skill.getSkillsForUnit and skill.getSkillsForUnit({
					subclass = p1.id,
					subclassKey = p1.asset or p1.id,
					subclassName = p1.name,
					id = p1.id,
					name = p1.name
				}) and v5[1] and v5[1].name and (v5[1].description or v5[1].desc) then
					v6 = {
						name = language.getSkillName(v5[1].id, v5[1].name, v2),
						desc = language.getSkillDesc(v5[1].id, v5[1].description or v5[1].desc, v2),
						cooldown = v5[1].cooldownLabel or v5[1].cooldown
					}
					v3.choices[p1] = v6

					return v6.name, v6.desc, v6.cooldown
				end

				v7 = p1.skillDesc

				if p1.skillName and v6 ~= "" and v6 ~= "전직 특성" and v7 and v7 ~= "" then
					v8 = p1.skillId or p1.skillKey or p1.id
					v10 = language.getSkillDesc(v8, v7, v2)

					if language.getSkillName(v8, v6, v2) and v9 ~= "" and v10 and v10 ~= "" then
						v11 = {
							name = v9,
							desc = v10
						}
						v3.choices[p1] = v11

						return v11.name, v11.desc, nil
					end

					v3.choices[p1] = {}

					return nil, nil, nil 
				end

				v3.choices[p1] = {}

				return nil, nil, nil 
			end

			p4.ui = p4.ui or {}
			v11 = p3.classSelect and p3.classSelect.resolving
			v12 = v11 and v11.t or 0
			v13 = p1 and p1.classCard and p1.classCard.overlayMask or {}
			v16 = v13.padPx or 0
			v17 = math.max(0, math.min(p2.w, math.floor(p2.w * math.max(0, math.min(1, v13.holeFracW or 0.14)) + 0.5) + v16))

			love.graphics.setColor(0, 0, 0, 0.65)

			v19 = p2.x + v17
			v20 = p2.y
			v22 = math.max(0, math.min(p2.h, math.floor(p2.h * math.max(0, math.min(1, v13.holeFracH or 0.18)) + 0.5) + v16))

			if p2.w - v17 > 0 and v22 > 0 then
				love.graphics.rectangle("fill", v19, v20, v21, v22)
			end

			v23 = p2.x
			v24 = p2.y + v18
			v26 = p2.h - v18

			if p2.w > 0 and v26 > 0 then
				love.graphics.rectangle("fill", v23, v24, v25, v26)
			end

			v14 = p1 and p1.classCard and p1.classCard.font or p1 and p1.fontClassCard or p1 and p1.font or love.graphics.getFont()

			v15 = function()
				if v14 then
					love.graphics.setFont(v14)
				end

				return v14
			end

			v18 = math.floor(12 * p1.scale)
			v19 = math.floor(math.min(180, p7 * 0.28))
			v23 = math.max(1, math.min(3, #(p3.classSelect.options or {})))
			v25 = p5 + math.floor((v16 - (v19 * v23 + math.floor(v19 * (p1 and p1.classCard and p1.classCard.gapMul or 0.2)) * math.max(0, v23 - 1))) / 2)
			v26 = p6 + math.floor((v17 - math.floor(math.min(320, p8 * 0.8))) / 2)
			v27 = p1 and p1.classCard and p1.classCard.appear or {
				delay = 0.08,
				offsetPx = 24,
				dur = 0.25
			}
			v28 = p3.classSelect and p3.classSelect.t or 0

			fn398 = function(p1, p2, p3)
				if p1 < p2 then
					return p2
				elseif p3 < p1 then
					return p3
				else
					return p1
				end
			end

			v30 = function(p1)
				p1 = fn398(p1, 0, 1)

				return 1 - (1 - p1) * (1 - p1) * (1 - p1)
			end

			if not (p4 and p4.ui and p4.ui.classTitle) then
				love.graphics.setColor(p1.colors.text)
				love.graphics.setFont(p1.fontTitle)
				love.graphics.print(language.getText(p3.classSelect.titleKey or "class_select_title", _G.currentGameLang or "ko"), math.floor(v25 + 0.5), v26 - math.floor(28 * (p1.fontTitleScale or 1)))
				love.graphics.setFont(p1.font)
			end

			v31 = nil
			v32 = false

			v33 = function(p1, p2)
				local v2, v3, v4, v5, v6, v7, v8, v9
				local v10, v11, v12, v13, v14, v15, v16, v17
				local v18, v19, v20, v21, v22, v23, v24, v25
				local v26, v27, v28, fn400, v31, v32, v33, v34
				local v35, v36, v37, v38, v39, v40, v41, v42
				local v43, v44, v45, v46, v47, v48, v49, v50
				local v51, v52, v53, v54, v55, v56, v57
				if not p2 or not p1 or not p1.stats then
					return nil
				end

				v2 = p3 and p3.classSelect
				v3 = v2 and v2._choiceStatsCache

				if v2 and (not v3 or v3.ru ~= p1) then
					v2._choiceStatsCache = {
						ru = p1,
						choices = {}
					}
				end

				v4 = v3 and v3.choices

				if v4 and v4[p2] then
					return v5
				end

				if v2 and v2.mode == "merc_contract" and p2.mercStats then
					v11 = tonumber(v6.atk) or 0
					v11 = 0.05
					v12 = tonumber(v6.aspd) or 1
					v12 = 0
					v13 = tonumber(v6.distance or v6.dist) or 0
					v11 = math.max(1, tonumber(p2.mercStats.hp) or 1)
					v12 = math.max(0, v11)
					v13 = math.max(v11, v12)
					v14 = math.max(v12, v13)

					if type(p2.randomOptions) ~= "table" or #v15 == 0 then
						v15 = p2.randomOption and {
							p2.randomOption
						} or {}
					end

					if p3.computeRandomOptionAtkMul and p3.computeRandomOptionHpMul and p3.computeRandomOptionAspdMul then
						v11 = math.max(1, math.floor(v7 * math.max(0, tonumber(p3.computeRandomOptionHpMul({
							sym = p2.sym,
							randomOptions = v15
						})) or 1) + 0.5))
						v12 = math.max(0, v8 * math.max(0, tonumber(p3.computeRandomOptionAtkMul(v16, {
							enemyCount = 0,
							isBattleMode = false,
							isBossWave = false,
							isJudgementWave = false,
							deadAllyCount = 0,
							currentHp = v7,
							maxHp = v7
						})) or 1))
						v13 = math.max(0.05, v9 * math.max(0, tonumber(p3.computeRandomOptionAspdMul(v16, p1 and p1.jungsuBalance or 0)) or 1))
					end

					v16 = 1

					if constants2 and constants2.ui and constants2.ui.aspd and tonumber(v17.displayScale) and v17.displayScale > 0 then
						v16 = v17.displayScale
					end

					if type(power2.power and power2.power(v7, v8, v9) or 0) == "table" then
						v18 = v18[1] or 0
					end

					if type(power2.power and power2.power(v11, v12, v13) or 0) == "table" then
						v19 = v19[1] or 0
					end

					v20 = {
						cname = tostring(p2.name or p2.id or ""),
						hp0 = v7,
						atk0 = v8,
						aspd0 = v9,
						dist0 = v10,
						hp = v11,
						atk = v12,
						aspd = v13,
						dist = v14,
						curASPDd = math.floor(v9 * v16 + 0.5),
						nxtASPDd = math.floor(v13 * v16 + 0.5),
						curPWR = v18,
						nxtPWR = v19
					}

					if v4 then
						v4[p2] = v20
					end

					return v20
				end

				v6 = false
				v7 = p3 and p3.classSelect and p3.classSelect.baseStats or p1.classSelectBaseStats or p1.stats
				v8 = v7 and v7.hp or 0
				v9 = v7 and v7.atk or 0
				v10 = math.max(0.05, v7 and v7.aspd or 0)
				v12 = math.max(0, math.floor((tonumber(v7 and (v7.distance or v7.dist) or p1.stats and (p1.stats.distance or p1.stats.dist) or 0) or 0) + 0.5))
				v14 = 1
				v15 = 1
				v16 = 1
				v17 = 1
				v19, v20, v21, v22, v23 = promotionStats.getPromotionMultipliers({
					id = p2.id,
					name = tostring(p2.name or p2.id or ""),
					asset = p2.asset,
					sym = p1.sym,
					rank = p3 and p3.classSelect and p3.classSelect.targetRank or nil,
					choiceIndex = p2.index
				})

				if v19 then
					v14 = v19
				end

				if v20 then
					v15 = v20
				end

				if v21 then
					v16 = v21
				end

				if v22 then
					v17 = v22
				end

				if v23 then
					v6 = v23
				end

				v19 = math.max(1, math.floor(v8 * v14 + 0.5))
				v20 = math.max(0, math.floor(v9 * v15 + 0.5))
				v21 = math.max(0.05, v10 * v16)
				v22 = false

				if promotionStats.getSubclassBaseStats({
					id = p2.id,
					name = v18,
					sym = p1.sym
				}) then
					v25 = constants2 and constants2.evolution or {}
					v26 = v25.getAbsorbLvMultipliers and v25.getAbsorbLvMultipliers(math.max(0, math.floor(tonumber(p1.absorbLV or 1) or 1) - 1), p1.grade) or {
						aspd = 1,
						hp = 1,
						atk = 1
					}
					v19 = math.max(1, math.floor((v23.hp or v19) * (v26.hp or 1) + 0.5))
					v20 = math.max(0, (v23.atk or v20) * (v26.atk or 1))
					v21 = math.max(0.05, (v23.aspd or v21) * (v26.aspd or 1))

					if v23.distance ~= nil then
						v12 = math.max(0, math.floor((tonumber(v23.distance) or v12) + 0.5))
					end

					v22 = true
				end

				if not v6 and v13 and v13 >= 4 and (p2.id == "플레어" or p2.id == "팔라딘" or p2.id == "레버넌트" or p2.id == "드루이드" or p2.id == "엔트" or p2.id == "빅터" or p2.id == "엔트로드" or p2.id == "프랑켄슈타인" or p2.id == "암검사" or p2.id == "마검사" or p2.id == "마그누스" or v18 == "플레어" or v18 == "팔라딘" or v18 == "레버넌트" or v18 == "드루이드" or v18 == "엔트" or v18 == "빅터" or v18 == "엔트로드" or v18 == "프랑켄슈타인" or v18 == "암검사" or v18 == "마검사" or v18 == "마그누스") then
					v23 = constants2 and constants2.evolution or {}
					v25 = v23.rankMultipliers and v23.rankMultipliers[p1.grade or "normal"] or {}
					v27 = tonumber(v25[v13] or 1) or 1

					if (tonumber(v25[p3 and p3.classSelect and p3.classSelect.prevRank or v13 - 1] or 1) or 1) <= 0 then
						v28 = 1
					end

					v31 = v23.getAbsorbLvMultipliers(math.max(0, math.floor(tonumber(p1.absorbLV or 1) or 1) - 1), p1.grade)
					v33 = (function (p1, p2, p3)
						local v3
						v3 = power2 and power2.power and power2.power(p1 or 0, p2 or 0, p3 or 0) or 0

						return type(v3) == "table" and (v3[1] or 0) or v3 or 0
					end)(v8 / v31.hp, v9 / v31.atk, v10 / v31.aspd) / v28 * v27
					v34 = v8
					v35 = v9
					v36 = v10

					if (tonumber((v23.aspdGrowth or {}).internalScale or 1) or 1) <= 0 then
						v38 = 1
					end

					v40, v41, v42 = (function (p1)
						return 0.4, 0.5, 0.1
					end)(v24)

					v43 = function()
						local v1, v4
						if v33 - fn400(v34, v35, v36) <= 0.01 then
							return true
						end

						v34 = math.max(1, math.floor(v34 + math.max(0, math.floor((power2.solveDeltaHP and power2.solveDeltaHP(v34, v35, v36, v1 * (v40 or 0.3333333333333333)) or 0) + 0.5)) + 0.5))

						if v33 - fn400(v34, v35, v36) <= 0.01 then
							return true
						end

						if (v41 or 0.3333333333333333) + (v42 or 0.3333333333333333) <= 1e-09 then
							v4 = 1
						end

						v35 = math.max(0, math.floor(v35 + math.max(0, math.floor((power2.solveDeltaATK and power2.solveDeltaATK(v34, v35, v36, v1 * (v41 or 0.3333333333333333) / v4) or 0) + 0.5)) + 0.5))

						if v33 - fn400(v34, v35, v36) <= 0.01 then
							return true
						end

						v36 = math.max(0.05, v36 + math.max(0, (power2.solveDeltaASPD and power2.solveDeltaASPD(v34, v35, v36, v1) or 0) * v38))

						return v33 <= fn400(v34, v35, v36) + 0.01
					end

					for v47 = 1, 4 do
						if v43() then
							break
						end
					end

					v44 = 0

					while v44 < 40 do
						if v33 <= fn400(v34, v35, v36) + 0.01 then
							break
						end

						v48 = fn400(v34, v35, v36 + 0.01)

						if fn400(v34 + 1, v35, v36) <= fn400(v34, v35 + 1, v36) and v48 <= v47 then
							v35 = v35 + 1
						elseif v48 <= v46 then
							v34 = v34 + 1
						else
							v36 = v36 + 0.01
						end

						v44 = v44 + 1
					end

					v21 = v36
					v20 = v35
					v19 = v34
					v6 = true
				end

				v23 = power2.powerSimple and power2.powerSimple(v8, v9, v10) or 0
				v24 = constants2 and constants2.evolution or {}
				v27 = 0
				v28 = math.floor(v23 * 1.2 + 0.5)
				v32 = 0
				v33 = 0
				v34 = 0

				if math.max(0, math.floor(v23 * (1 + (v24.classBonus and v24.classBonus[p1.sym or "W"] or 0))) + 0 - v23) > 0 and (not v6 or v6 == "rank4_fixed") and not v22 then
					v36 = v31 * (v17 or 1) / 3
					v37 = constants2 and constants2.evolution or {}
					v19 = math.max(1, math.floor(v19 + math.max(0, math.floor((power2.solveDeltaHP and power2.solveDeltaHP(v8, v9, v10, v36) or 0) * (v14 and v14 > 1 and 1 or 0) + 0.5)) + 0.5))
					v20 = math.max(0, math.floor(v20 + math.max(0, math.floor((power2.solveDeltaATK and power2.solveDeltaATK(v8, v9, v10, v36) or 0) * (v15 and v15 > 1 and 1 or 0) + 0.5)) + 0.5))
					v21 = math.max(0.05, v21 + math.max(0, (power2.solveDeltaASPD and power2.solveDeltaASPD(v8, v9, v10, v36) or 0) * ((v37 and v37.aspdGrowth or {}).internalScale or 1) * (v16 and v16 > 1 and 1 or 0)))
				end

				v35, v36, v37 = nil
				v38 = {}

				if p1.randomOptions then
					for v42, v43 in ipairs(p1.randomOptions) do
						table.insert(v38, v43)
					end
				elseif p1.randomOption then
					table.insert(v38, p1.randomOption)
				end

				if p2.randomOption then
					table.insert(v38, p2.randomOption)
				end

				if p3 and p3.computeRandomOptionAtkMul and p3.computeRandomOptionHpMul and p3.computeRandomOptionAspdMul then
					v39 = p1 and p1.jungsuBalance or 0
					v41 = 0

					if p3 and v40.enemies then
						for v45, v46 in ipairs(v40.enemies) do
							if v46.alive and not v46.dying then
								v41 = v41 + 1
							end
						end
					end

					v42 = v40 and v40._allyDeathsWave or 0
					v43 = v40 and v40.isJudgementWave or false
					v44 = v40 and v40.isBossWave or false
					v45 = {
						enemyCount = 0,
						isBattleMode = false,
						isBossWave = false,
						isJudgementWave = false,
						deadAllyCount = 0,
						currentHp = v19,
						maxHp = v19
					}
					v46 = {}

					if p1.randomOptions then
						for v50, v51 in ipairs(p1.randomOptions) do
							table.insert(v46, v51)
						end
					elseif p1.randomOption then
						table.insert(v46, p1.randomOption)
					end

					v52 = tonumber(p3.computeRandomOptionHpMul(v47)) or 1
					v53 = tonumber(p3.computeRandomOptionAspdMul(v47, v39)) or 1

					if (tonumber(p3.computeRandomOptionAtkMul({
						randomOptions = v46,
						sym = p1.sym,
						firstHitUsed = p1.firstHitUsed
					}, v45)) or 1) <= 0 then
						v51 = 1
					end

					if v52 <= 0 then
						v52 = 1
					end

					if v53 <= 0 then
						v53 = 1
					end

					if v22 then
						v50 = 1
						v49 = 1
						v48 = 1
					end

					if v48 <= 0 then
						v48 = 1
					end

					if v49 <= 0 then
						v49 = 1
					end

					if v50 <= 0 then
						v50 = 1
					end

					if p2.randomOption then
						v36 = math.max(0, v20 / v48 * v51)
						v35 = math.max(1, math.floor(v19 / v49 * v52 + 0.5))
						v37 = math.max(0.05, v21 / v50 * v53)
					end

					v56 = tonumber(p3.computeRandomOptionHpMul(v54)) or 1
					v57 = tonumber(p3.computeRandomOptionAspdMul(v54, v39)) or 1

					if (tonumber(p3.computeRandomOptionAtkMul({
						randomOptions = v38,
						sym = p1.sym,
						firstHitUsed = p1.firstHitUsed
					}, v45)) or 1) <= 0 then
						v55 = 1
					end

					if v56 <= 0 then
						v56 = 1
					end

					if v57 <= 0 then
						v57 = 1
					end

					v20 = math.max(0, v20 / v48 * v55)
					v19 = math.max(1, math.floor(v19 / v49 * v56 + 0.5))
					v21 = math.max(0.05, v21 / v50 * v57)
				end

				if type(power2.power and power2.power(v8, v9, v10) or 0) == "table" then
					v38 = v38[1] or 0
				end

				if type(power2.power and power2.power(v19, v20, v21) or 0) == "table" then
					v39 = v39[1] or 0
				end

				v40 = 1
				v41 = constants2 and constants2.ui and constants2.ui.aspd or nil

				if (v41 and v41.displayScale or 1) <= 0 then
					v40 = 1
				end

				v43 = {
					cname = v18,
					hp0 = v8,
					atk0 = v9,
					aspd0 = v10,
					dist0 = v11,
					hp = v19,
					atk = v20,
					aspd = v21,
					dist = v12,
					curASPDd = math.floor(v10 * v40 + 0.5),
					nxtASPDd = math.floor(v21 * v40 + 0.5),
					curPWR = v38,
					nxtPWR = v39,
					hpPlain = v35,
					atkPlain = v36,
					plainASPDd = v37 and math.floor(v37 * v40 + 0.5) or nil
				}

				if v4 then
					v4[p2] = v43
				end

				return v43
			end

			v34 = v11 and v11.chosenIndex or nil
			v35 = v11 and v11.dur or 0.25
			v36 = v11 and v11.outDur or v35
			v37 = v11 and v11.outTotal or v36
			v38 = v11 and v11.moveDur or v35
			v41 = fn398(v12 / math.max(0.001, v36), 0, 1)
			v42 = fn398((v12 - v37) / math.max(0.001, v38), 0, 1)
			v43 = fn398((v12 - (v37 + v38 + (v11 and (v11.impactDur or 0.45) or 0))) / math.max(0.001, v11 and v11.statDur or 1), 0, 1)

			if v11 then
				render2 = require("src.ui.render2")
				v45 = p5 + v16 / 2
				v46 = p6 + v17 / 2

				if fn398((v12 - v37) / math.max(0.001, v38), 0, 1) * (0.65 + 0.35 * v43) > 0.01 then
					render2.drawClassSelectSunlight(v45, v46, 3, v49, v12)
				end
			end

			if p3.classSelect then
				p3.classSelect._hoveredSkill = nil
				p3.classSelect._hoveredFaction = nil
				p3.classSelect._skillHoverProgs = p3.classSelect._skillHoverProgs or {}
				p3.classSelect._skillResolveProgs = p3.classSelect._skillResolveProgs or {}
				p3.classSelect._skillFrameHoveredCardIndex = nil
				p3.classSelect._tutorialCardRects = {}
				p3.classSelect._tutorialSkillRects = {}
				p3.classSelect._prevHoveredRandomOption = p3.classSelect._hoveredRandomOption
				p3.classSelect._hoveredRandomOption = nil
			end

			for v47 = v23, 1, -1 do
				v48 = v25 + (v47 - 1) * (v19 + v22)
				v52 = v49 and v49.locked and not (v13[v47] and v49.empty)
				v57 = v26 + math.floor((v27.offsetPx or 24) * (1 - v30(fn398((v28 - (v47 - 1) * (v27.delay or 0)) / (v27.dur or 0.25), 0, 1))) + 0.5)

				if p3.classSelect and v47 <= 2 then
					p3.classSelect._tutorialCardRects[v47] = {
						x = v48,
						y = v57,
						w = v19,
						h = v20
					}
				end

				v58 = v55
				v59 = 1
				v60 = 0
				v61 = 0
				v62 = 0

				if v11 then
					if v47 ~= v34 then
						v63 = nil
						v58, classCardExit = require("src.ui.effects").class_card_exit.pose(p3.classSelect, v47, v27)
						v57 = v26 + classCardExit
					else
						v64 = v11.impactDur or 0.45
						classCardExit = p1 and p1.classCard and p1.classCard.resolve or {}
						v66 = classCardExit.preScaleAdd or 0.15
						v67 = classCardExit.slamMinScale or 0.8
						v68 = classCardExit.slamMaxScale or 1.15
						v69 = classCardExit.settleScale or 0.95

						if v12 < v37 + v38 then
							v59 = 1 + v12 / v63 * v66
							v71 = 2 * (p1.scale or 1) * v70
							v61 = (love.math.random() * 2 - 1) * v71
							v62 = (love.math.random() * 2 - 1) * v71

							if math.sin(v12 * 50) <= 0.2 then
								v58 = v58 * 0.8
							else
								v60 = 0.4 * v70
							end
						elseif v12 < v63 + v64 then
							v70 = (v12 - v63) / v64
							v60 = math.max(0, 1 - v70 * 4.2)
							v59 = v70 < 0.15 and v68 - v70 / 0.15 * (v68 - v67) or v70 < 0.45 and v67 + (v70 - 0.15) / 0.3 * (v68 - v67) or v70 < 0.75 and v68 - (v70 - 0.45) / 0.3 * (v68 - v69) or v69 + (v70 - 0.75) / 0.25 * (1 - v69)
							v72 = math.max(0, 1 - math.min(1, v70 * 1.5)) * 20 * (p1.scale or 1)
							v61 = (love.math.random() * 2 - 1) * v72
							v62 = (love.math.random() * 2 - 1) * v72
						end

						if v37 <= v12 then
							v70 = v30(v42)
							v48 = math.floor(v48 + (p5 + math.floor((v16 - v19) / 2) + math.floor((classCardExit.targetOffsetX or 0) + 0.5) - v48) * v70 + 0.5)
							v57 = math.floor(v57 + (v26 + math.floor((classCardExit.targetOffsetY or 0) + 0.5) - v57) * v70 + 0.5)
						end

						v58 = 1
					end
				end

				if not v11 and p3.classSelect and p3.classSelect.lockedShake and p3.classSelect.lockedShake.index == v47 then
					v64 = fn398((v63.t or 0) / math.max(0.001, v63.dur or 0.28), 0, 1)
					v48 = v48 + math.floor(math.sin(v64 * math.pi * 2 * (v63.cycles or 3)) * (v63.amp or 8) * (1 - v64) + 0.5)
				end

				v48 = v48 + v61
				v57 = v57 + v62 - math.floor((p1 and p1.classCard and p1.classCard.hover and p1.classCard.hover.liftPx or 6) * (p3.classSelect and p3.classSelect.hoverProg and p3.classSelect.hoverProg[v47] or 0) + 0.5)
				classCardExit = 1
				v66 = 0

				if (p3.classSelect and p3.classSelect.press or nil) and v67.index == v47 then
					v69 = 1

					if (v67.dur or 0.12) > 0 then
						v69 = math.max(0, math.min(1, (v67.t or 0) / v68))
					end

					v70 = v67.scale or p1 and p1.classCard and p1.classCard.press and p1.classCard.press.scale or 0.94
					classCardExit = v70 + (1 - v70) * v69
					v66 = math.floor((v67.offsetYPx or 0) * (1 - v69) + 0.5)
				end

				v48 = v9(v48)
				v57 = v9(v57 + v66)

				love.graphics.push()

				if v59 * classCardExit ~= 1 then
					v68 = v9(v48 + v19 / 2)
					v69 = v9(v57 + v20 / 2)

					love.graphics.translate(v68, v69)
					love.graphics.scale(v67, v67)
					love.graphics.translate(-v68, -v69)
				end

				v68 = p1 and p1.tooltip and p1.tooltip.mouseX or 0
				v69 = p1 and p1.tooltip and p1.tooltip.mouseY or 0
				v70 = not v11 and p3.classSelect and p3.classSelect.hoveredIndex == v47
				v71 = p1 and p1.classCard and p1.classCard.skillFrame or {}
				v72 = p4 and p4.ui and p4.ui.classCardSkillFrame

				if p3 and p3.classSelect and p3.classSelect.ru and (v73.grade == "prism" or v73.jackpot5th == true) and p4 and p4.ui and p4.ui.classCardSkillFramePrism then
					v72 = p4.ui.classCardSkillFramePrism
				elseif v73 and v73.grade == "legendary" and p4 and p4.ui and p4.ui.classCardSkillFrameLegendary then
					v72 = p4.ui.classCardSkillFrameLegendary
				elseif v73 and v73.grade == "rare" and p4 and p4.ui and p4.ui.classCardSkillFrameRare then
					v72 = p4.ui.classCardSkillFrameRare
				elseif v73 and v73.grade == "special" and p4 and p4.ui and p4.ui.classCardSkillFrameSpecial then
					v72 = p4.ui.classCardSkillFrameSpecial
				elseif v73 and v73.grade == "advanced" and p4 and p4.ui and p4.ui.classCardSkillFrameAdvanced then
					v72 = p4.ui.classCardSkillFrameAdvanced
				end

				if v72 and v71.enabled ~= false and p3.classSelect.mode ~= "merc_contract" then
					v74, v75, unit2 = v10(v13[v47])
					v77 = v71.scale or 1
					v78, v79 = v72:getDimensions()
					v81 = v79 * v77
					v82 = v48 + v19 - v78 * v77 - math.floor((v71.rightInsetPx or 18) + 0.5) + math.floor((v71.offsetX or 0) + 0.5)
					v83 = v57 + math.floor((v71.topOffsetPx or 146) + 0.5) + math.floor((v71.offsetY or 0) + 0.5)
					v84 = v13[v47] and v13[v47].skillIcon
					v85 = p4 and p4.ui and p4.ui.classCardSkillIcons
					v86 = v85 and v84 and v85[v84] or nil
					v87 = math.floor((v71.iconInsetPx or 4) + 0.5)
					v88, v89 = nil
					v90 = 1
					v91, v92 = nil
					v93 = v68
					v94 = v69

					if v67 ~= 1 then
						item = v9(v48 + v19 / 2)
						v96 = v9(v57 + v20 / 2)
						v97 = 1 / v67
						v93 = item + (v68 - item) * v97
						v94 = v96 + (v69 - v96) * v97
					end

					item = false

					if v86 then
						v96, v97 = v86:getDimensions()
						v90 = 1
						v92 = v97 * v90
						v88 = v82 + v87 + math.floor((math.max(1, unit - v87 * 2) - v96 * v90) / 2 + 0.5) + math.floor((v71.iconOffsetX or 0) + 0.5)
						v89 = v83 + v87 + math.floor((math.max(1, v81 - v87 * 2) - v92) / 2 + 0.5) + math.floor((v71.iconOffsetY or 0) + 0.5)
						item = v74 and v75 and v88 <= v93 and v93 <= v88 + v91 and v89 <= v94 and v94 <= v89 + v92
					end

					v96 = 0

					if p3.classSelect then
						if p3.classSelect._skillHoverProgs[v47] == nil then
							p3.classSelect._skillHoverProgs[v47] = 0
						end

						if item then
							v97 = 1
						else
							v97 = 0
						end

						v98 = p3.classSelect._skillHoverProgs[v47] or 0
						p3.classSelect._skillHoverProgs[v47] = v98 + (v97 - v98) * math.min(love.timer.getDelta() * (v98 < v97 and (v71.hoverLerpIn or 28) or v71.hoverLerpOut or 20), 1)
						v96 = p3.classSelect._skillHoverProgs[v47] or 0
					end

					v97 = math.floor((v71.hoverShiftLeftPx or 4) * v96 + 0.5)
					v98 = 0

					if p3.classSelect then
						if p3.classSelect._skillResolveProgs[v47] == nil then
							p3.classSelect._skillResolveProgs[v47] = 0
						end

						if not not v11 then
							v100 = 1
						else
							v100 = 0
						end

						fn405 = p3.classSelect._skillResolveProgs[v47]
						p3.classSelect._skillResolveProgs[v47] = fn405 + (v100 - fn405) * math.min(love.timer.getDelta() * (v99 and 5 or 10), 1)
						v98 = math.floor((math.max(0, v82 + unit - (v48 + v19)) + unit * 0.15) * p3.classSelect._skillResolveProgs[v47] + 0.5)
					end

					v100 = v82 - v98

					if v82 - v97 - v98 <= v93 and v93 <= v99 + unit and v83 <= v94 and v94 <= v83 + v81 and p3.classSelect then
						p3.classSelect._skillFrameHoveredCardIndex = v47
					end

					if v86 and v91 and v92 then
						v88 = v99 + v87 + math.floor((math.max(1, unit - v87 * 2) - v91) / 2 + 0.5) + math.floor((v71.iconOffsetX or 0) + 0.5)
						v89 = v83 + v87 + math.floor((math.max(1, v81 - v87 * 2) - v92) / 2 + 0.5) + math.floor((v71.iconOffsetY or 0) + 0.5)

						if p3.classSelect and v47 <= 2 then
							p3.classSelect._tutorialSkillRects[v47] = {
								x = v88,
								y = v89,
								w = v91,
								h = v92
							}
						end
					end

					v101 = v88 or v99
					fn405 = v89 or v83
					v103 = v91 or unit
					v104 = v92 or v81

					if v74 and v75 and v101 <= v93 and v93 <= v101 + v103 and fn405 <= v94 and v94 <= fn405 + v104 and p3.classSelect then
						v105 = v101
						v106 = fn405
						v107 = v103
						v108 = v104

						if v67 ~= 1 then
							v109 = v9(v48 + v19 / 2)
							v110 = v9(v57 + v20 / 2)
							v105 = v109 + (v101 - v109) * v67
							v106 = v110 + (fn405 - v110) * v67
							v107 = v103 * v67
							v108 = v104 * v67
						end

						p3.classSelect._hoveredSkill = {
							skill = {
								name = v74,
								desc = v75,
								cooldown = unit2
							},
							anchor = {
								x = v9(v105),
								y = v9(v106),
								w = v9(v107),
								h = v9(v108)
							},
							cardIndex = v47
						}
					end

					if not v51 then
						if v86 and v88 and v89 then
							love.graphics.setColor(1, 1, 1, v58)
							love.graphics.draw(v86, v88, v89, 0, v90, v90)
						end

						love.graphics.setColor(1, 1, 1, v58)
						love.graphics.draw(v72, v99, v83, 0, v77, v77)

						if p4 and p4.ui and p4.ui.classCardSkillFrameShadow then
							love.graphics.setColor(1, 1, 1, v58)
							love.graphics.draw(v101, v100, v83, 0, v77, v77)
						end
					end

					love.graphics.setColor(1, 1, 1, 1)
				end

				if v52 and p4.ui.classCardLocked or p4 and p4.ui and p4.ui.classCard then
					v74 = 2
					v77 = v48 + math.floor((v19 - v71:getWidth() * v74) / 2 + 0.5)
					v78 = v57 + math.floor((v20 - v71:getHeight() * v74) / 2 + 0.5)

					if v70 and getImageOutlineShader() then
						love.graphics.setShader(v79)

						unit = v74 * (v67 or 1)

						v79:send("texelStep", {
							1 / (v72 * unit),
							1 / (v73 * unit)
						})
						v79:send("outlineColor", {
							0.93,
							0.9,
							0.95,
							v58
						})
						v79:send("threshold", 0.01)
						v79:send("radiusPx", 2)
						love.graphics.setColor(1, 1, 1, v58)
						love.graphics.draw(v71, v77, v78, 0, v74, v74)
						love.graphics.setShader()
					end

					love.graphics.setColor(1, 1, 1, v58)
					love.graphics.draw(v71, v77, v78, 0, v74, v74)

					if v52 and p4.ui.stoneLockIcon then
						v79 = p4.ui.stoneLockIcon
						unit, v81 = v79:getDimensions()
						v82 = 2

						love.graphics.setColor(1, 1, 1, v58)
						love.graphics.draw(v79, v48 + math.floor((v19 - unit * v82) / 2 + 0.5), v57 + math.floor((v20 - v81 * v82) / 2 + 0.5), 0, v82, v82)
					end

					if v60 > 0 then
						love.graphics.setBlendMode("add")
						love.graphics.setColor(1, 1, 1, v60 * v58)
						love.graphics.draw(v71, v77, v78, 0, v74, v74)
						love.graphics.setBlendMode("alpha")
					end

					love.graphics.setColor(1, 1, 1, 1)
				else
					love.graphics.setColor(0.97, 0.97, 0.97, v58)
					love.graphics.rectangle("fill", v48, v57, v19, v20, 10, 10)
					love.graphics.setColor(0.2, 0.2, 0.2, v58)
					love.graphics.setLineWidth(1)
					love.graphics.setLineStyle("rough")
					love.graphics.rectangle("line", v48, v57, v19, v20, 10, 10)

					if v60 > 0 then
						love.graphics.setBlendMode("add")
						love.graphics.setColor(1, 1, 1, v60 * v58)
						love.graphics.rectangle("fill", v48, v57, v19, v20, 10, 10)
						love.graphics.setBlendMode("alpha")
					end

					love.graphics.setColor(1, 1, 1, 1)
				end

				v71 = math.floor(v20 * 0.5)
				v74 = 0
				v73 = v48 + math.floor((v19 - math.floor(v19 * 0.8)) / 2) + math.floor(v47 == 1 and (p1 and p1.classCard and p1.classCard.leftCardNudgeX or 0) or v47 == 2 and (p1 and p1.classCard and p1.classCard.middleCardNudgeX or 0) or p1 and p1.classCard and p1.classCard.rightCardNudgeX or 0)
				v74 = v57 + v18 + math.floor(p1 and p1.classCard and p1.classCard.iconOffsetY or -8)

				if not v51 and not v50 then
					v75 = v13[v47]
					unit2 = nil

					if p3.assets and p3.assets.units and v75 then
						if v75.asset and p3.assets.units[v75.asset] then
							unit2 = p3.assets.units[v75.asset]
						elseif v75.name and p3.assets.units[v75.name] then
							unit2 = p3.assets.units[v75.name]
						elseif v75.id and p3.assets.units[v75.id] then
							unit2 = p3.assets.units[v75.id]
						end
					end

					if unit2 and unit2.image and unit2.quads and unit2.quads.idle then
						v77 = unit2.animations and unit2.animations.idle or {
							speed = 0.15,
							frames = 1
						}
						v79 = v77.speed or 0.15
						unit = love.timer.getTime()
						v81 = 1

						if (v77.frames or 1) and v78 > 1 and v79 and v79 > 0 then
							v81 = 1 + math.floor(unit / v79) % v78
						end

						if unit2.quads.idle[v81] or unit2.quads.idle[1] then
							v83 = unit2.frameW or 32
							v85 = getUnitSubclass(nil, unit2, p4)
							v91 = math.floor(math.min(v72 / (unit2.classCardBodyWidth or (v85 or (cname == "젠" or v75.id == "젠" or v75.asset == "젠") or (cname == "카오스" or v75.id == "카오스" or v75.asset == "카오스")) and 32 or v83), v71 / (unit2.classCardBodyHeight or (unit2.frameH or 32)))) >= 1 and v90 or v89
							v93 = v73 + math.floor((v72 - v83 * v91) / 2 + 0.5)
							v94, item = require("src.ui.widgets").sprite_anchor.classCardY(unit2, v91, v72, v71, v74)

							if v85 then
								v93 = v93 - idleCenterOffsetX(unit2, v91) + getMagnusSpriteOffset(p1, v91)
							elseif v86 or unit2.classCardBodyWidth then
								v93 = v93 - idleCenterOffsetX(unit2, v91)
							end

							v96 = p1 and p1.battle and p1.battle.shadow or {}
							v97 = p3.classSelect and p3.classSelect.ru
							v106, v107, v110 = require("src.ui.widgets").sprite_anchor.classCardShadow(unit2, v75 and v75.sym or v97 and v97.sym, v93, require("src.ui.widgets").sprite_anchor.classCardY(unit2, v91, v72, v71, v74), v91, p1.battle, v85)
							v108, v109 = getUnitShadowSize(unit2, v96)

							shadow.draw(v106, v107, v108, v109, v110, (v96.strength or 0.9) * v58, nil, unit2.shadowPower)

							v96 = p3 and p3.classSelect and p3.classSelect.ru or nil
							v97 = p3 and p3.classSelect and p3.classSelect.stonePick
							v98 = {
								grade = v97 and v75 and v75.grade or v96 and v96.grade or "normal",
								sym = v97 and v75 and v75.sym or v96 and v96.sym or v75 and v75.sym or "W",
								jackpot5th = v97 and v75 and v75.jackpot5th or not v97 and (v96 and v96.jackpot5th or v75 and v75.jackpot5th)
							}

							if _G.Render2 and _G.Render2.drawClassCardUnitEffects then
								_G.Render2.drawClassCardUnitEffects(p1, v98, unit2.image, v82, v93, v94, v91, v91, v58)
							else
								love.graphics.setColor(1, 1, 1, v58)
								love.graphics.draw(unit2.image, v82, v93, v94, 0, v91, v91)
								love.graphics.setColor(1, 1, 1, 1)
							end

							if v60 > 0 then
								love.graphics.setBlendMode("add")
								love.graphics.setColor(1, 1, 1, v60 * v58)
								love.graphics.draw(unit2.image, v82, v93, v94, 0, v91, v91)
								love.graphics.setBlendMode("alpha")
								love.graphics.setColor(1, 1, 1, 1)
							end
						end
					end
				end

				v75 = v74 + v71 + v18 + math.floor(p1 and p1.classCard and p1.classCard.nameOffsetY or -8)

				if not v51 and not v50 then
					if language.translateUnitName(tostring(v13[v47].name or ""), _G.currentGameLang or "ko") == "" then
						v77 = language.getText("class_option_fallback", unit2) .. v47
					end

					love.graphics.setColor(0.231372549, 0.1960784314, 0.1568627451, v58)

					v78 = v15()
					v79 = p4 and p4.ui and p4.ui.classCard
					v86 = 0

					v82.draw(v83, v48 + math.floor(v19 / 2 - (require("src.ui.widgets").text_fit.fit(v77, math.max(16, (v79 and v79:getWidth() or 60) * 2 - 44 - 8), v78, {}).width or 0) / 2) + math.floor(v47 == 1 and (p1 and p1.classCard and p1.classCard.leftCardNudgeX or 0) or v47 == 2 and (p1 and p1.classCard and p1.classCard.middleCardNudgeX or 0) or p1 and p1.classCard and p1.classCard.rightCardNudgeX or 0) + math.floor(v84 / 2) - math.floor(v81 / 2), v75, v81, v78:getHeight(), {
						align = "center",
						key = "class_name:" .. v77
					})

					if v60 > 0 then
						love.graphics.setBlendMode("add")
						love.graphics.setColor(1, 1, 1, v60 * v58)
						v82.draw(v83, v86, v75, v81, v87, {
							align = "center",
							key = "class_name:" .. v77
						})
						love.graphics.setBlendMode("alpha")
					end
				end

				if not v51 and not v50 then
					v77 = nil

					if v13[v47] and unit2.randomOption then
						v77 = {
							unit2.randomOption
						}
					elseif unit2 and type(unit2.randomOptions) == "table" then
						v77 = unit2.randomOptions
					end

					if v77 then
						if p3.classSelect then
							p3.classSelect._roHoverProgs = p3.classSelect._roHoverProgs or {}
							p3.classSelect._roHoverProgs[v47] = p3.classSelect._roHoverProgs[v47] or {}
						end

						if not p1 or not p1.classCard or not p1.classCard.randomOptionIconSizePx then
							v78 = 28
						end

						v79 = math.floor(v78 * (p1 and p1.scale or 1) + 0.5)
						unit = p1 and p1.classCard and p1.classCard.randomOptionIconOffsetX or 0
						v81 = p1 and p1.classCard and p1.classCard.randomOptionIconOffsetY or 0
						v82 = math.floor(2 * (p1 and p1.scale or 1))
						v83 = #v77
						v84 = 5
						v85, v86 = nil

						if not p1 or not p1.tooltip or not p1.tooltip.mouseX or not p1.tooltip.mouseY then
							v85, v86 = love.mouse.getPosition()

							if p1 and p1.scale and p1.scale > 0 then
								v86 = v86 / p1.scale
								v85 = v85 / p1.scale
							end
						else
							v86 = p1.tooltip.mouseY
							v85 = p1.tooltip.mouseX
						end

						v87 = v9(v48 + v19 / 2)
						v88 = v9(v57 + v20 / 2)

						if (v67 or 1) == 0 then
							v89 = 1
						end

						v90 = 1 / v89
						v94 = v83

						for v94 = 1, math.min(v94, v84) do
							v96 = v77[v94] and randomoption and randomoption.getIconPath and randomoption.getIconPath(item) or item and item.icon
							v97 = p4 and p4.ui and p4.ui.randomOptionIcons

							if v97 and v96 and v97[v96] or nil then
								v106 = v79 / randomoption.iconCanvasSize
								v107 = v48 + v19 - v18 + math.floor(unit + 0.5) - (math.min(v83, v84) * v79 + math.max(0, math.min(v83, v84) - 1) * v82) + (v94 - 1) * (v79 + v82) + v79 * 0.5
								v108 = v57 + v18 + math.floor(v81 + 0.5) + v79 * 0.5
								v109 = v98:getWidth() * 0.5
								v110 = v98:getHeight() * 0.5
								v111 = false
								v112 = v85
								v113 = v86

								if v89 ~= 1 then
									v112 = v87 + (v85 - v87) * v90
									v113 = v88 + (v86 - v88) * v90
								end

								v111 = fn405 <= v112 and v112 <= fn405 + v79 and v103 <= v113 and v113 <= v103 + v79
								v114 = 1

								if p3.classSelect then
									p3.classSelect._roHoverProgs[v47][v94] = p3.classSelect._roHoverProgs[v47][v94] or 0
									v118 = p3.classSelect._roHoverProgs[v47][v94]
									p3.classSelect._roHoverProgs[v47][v94] = v118 + (((v111 or p3.classSelect._prevHoveredRandomOption and v115.cardIndex == v47 and v115.index == v94) and 1 or 0) - v118) * math.min(love.timer.getDelta() * 12, 1)
									v114 = 1 + 0.15 * p3.classSelect._roHoverProgs[v47][v94]
								end

								v115 = v106 * v114
								v116 = v107 - v109 * v115
								v117 = v108 - v110 * v115

								if item and item.rarity and (tostring(item.rarity):lower() == "legend" or v118 == "legendary") then
									v120 = getGradeWhitePixel()

									if getRoGlowShader() and v120 then
										v122, v123 = love.graphics.getBlendMode()

										love.graphics.setShader(v119)
										love.graphics.setBlendMode("add", "alphamultiply")

										v124 = {
											0.99,
											0.82,
											0.18
										}

										v119:send("glowColor", {
											v124[1],
											v124[2],
											v124[3],
											0.55 * (v58 or 1)
										})

										v125 = v79 * 2.4 * (v114 or 1)

										love.graphics.draw(v120, v107, v108, 0, v125, v125, 0.5, 0.5)
										love.graphics.setShader(love.graphics.getShader())
										love.graphics.setBlendMode(v122, v123)
									end
								end

								if getRoOutlineShader() then
									v118:send("texelStep", {
										1 / v104,
										1 / v105
									})

									v119 = p1 and p1.imprintPanel and p1.imprintPanel.randomOption
									v120 = v119 and v119.outlineColor or {
										0.55,
										0.48,
										0.43,
										1
									}

									v118:send("outlineColor", {
										v120[1],
										v120[2],
										v120[3],
										(v120[4] or 1) * v58
									})
									v118:send("threshold", 0.05)
									v118:send("radiusPx", 1.15)
									love.graphics.setShader(v118)
									love.graphics.draw(v98, v107, v108, 0, v115, v115, v109, v110)
									love.graphics.setShader()
								end

								love.graphics.setColor(1, 1, 1, v58)
								love.graphics.draw(v98, v107, v108, 0, v115, v115, v109, v110)

								if item and item.rarity then
									if tostring(item.rarity):lower() == "legend" or v119 == "l" then
										v119 = "legendary"
									end

									if v119 == "rare" or v119 == "legendary" or v119 == "advanced" then
										drawLegendarySpriteEffects(p1, item, v98, nil, v107, v108, v115, v115, 0, v109, v110)
									elseif v119 == "prism" and getPrismFoilShader() then
										v121 = p1 and p1.battle and (p1.battle.jackpotFoil or p1.battle.jackpotRainbow) or {}
										v123 = love.graphics.getShader()
										v124, v125 = love.graphics.getBlendMode()

										love.graphics.setShader(v120)

										v126 = (v121.angleDeg or 20) * math.pi / 180
										v129 = v121.cycleSec or 4

										v120:send("u_time", getPhasedSweepTime(love.timer.getTime(), item, v129))
										v120:send("u_alpha", (v121.alpha ~= nil and v121.alpha or 0.32) * v58)
										v120:send("u_dir", {
											math.cos(v126),
											math.sin(v126)
										})
										v120:send("u_cycle", v129)
										v120:send("u_scale", v121.scale or 2.5)

										v130 = v121.grain or {}
										v131 = v121.film or {}

										v120:send("u_grainScale", v130.scale or 3)
										v120:send("u_grainAmp", v130.amp or 0.2)
										v120:send("u_filmFreq", v131.freq or 2)
										v120:send("u_filmAmp", v131.amp or 0.25)
										v120:send("u_specular", v121.specular or 0.35)
										v120:send("u_fresnelPow", v121.fresnelPow or 2.5)
										v120:send("u_colorGain", v121.colorGain or 1)
										v120:send("u_saturation", v121.saturation or 1)
										v120:send("u_mixBP", v121.mixBP or 0.55)
										v120:send("u_frameUV", {
											0,
											0,
											1,
											1
										})
										love.graphics.setColor(1, 1, 1, v58)

										if v125 ~= nil then
											love.graphics.setBlendMode("add", "alphamultiply")
										else
											love.graphics.setBlendMode("add")
										end

										love.graphics.draw(v98, v107, v108, 0, v115, v115, v109, v110)
										love.graphics.setColor(1, 1, 1, 1)
										love.graphics.setShader(v123)

										if v125 == nil then
											love.graphics.setBlendMode(v124)
										else
											love.graphics.setBlendMode(v124, v125)
										end
									end
								end

								love.graphics.setColor(1, 1, 1, 1)

								if v111 and p3.classSelect then
									v119 = fn405
									v120 = v103
									v121 = v79
									v122 = v79

									if v89 ~= 1 then
										v119 = v87 + (fn405 - v87) * v89
										v120 = v88 + (v103 - v88) * v89
										v121 = v79 * v89
										v122 = v79 * v89
									end

									p3.classSelect._hoveredRandomOption = {
										option = item,
										anchor = {
											x = v9(v119),
											y = v9(v120),
											w = v9(v121),
											h = v9(v122)
										},
										index = v94,
										cardIndex = v47,
										sym = p3.classSelect.mode == "merc_contract" and unit2 and unit2.sym or baseRu and baseRu.sym or "W"
									}
								end
							end
						end
					end
				end

				unit2 = math.floor((p1 and p1.classCard and p1.classCard.descSidePadPx or 0) + 0.5)
				v77 = math.floor((p1 and p1.classCard and p1.classCard.descTextOffsetX or 0) + 0.5)

				if not v51 and not v50 and (function (p1)
					local v1, v2
					if p3.classSelect.stonePick and p1 and p1.grade then
						return language.getGradeLabel(p1.grade, p1.grade, _G.currentGameLang or "ko")
					end

					if p3.classSelect.mode == "merc_contract" then
						return "일반형"
					end

					if p1 and p1.classType then
						return p1.classType
					end

					v2 = p1 and p1.name or ""

					if (p1 and p1.id or "") == "MiniSwordMan02" or v2 == "병사" then
						return "균형형"
					elseif v1 == "해적" or v2 == "해적" then
						return "공격형"
					elseif v1 == "MiniSwordMan03" or v2 == "기사" then
						return "방어형"
					elseif v1 == "성기사" or v2 == "성기사" then
						return "방어형"
					elseif v1 == "염투사" or v2 == "염투사" then
						return "공격형"
					elseif v1 == "템플러" or v2 == "템플러" then
						return "철벽형"
					elseif v1 == "엘프기사" or v2 == "엘프기사" then
						return "방어형"
					elseif v1 == "엘프병사" or v2 == "엘프병사" then
						return "균형형"
					elseif v1 == "해골 투사" or v2 == "해골 투사" or v1 == "해골기사" or v2 == "해골기사" then
						return "공격형"
					elseif v1 == "플레어" or v2 == "플레어" then
						return "공격형"
					elseif v1 ~= "RarePaladin" and (v1 == "팔라딘" or v2 == "팔라딘") then
						return "철벽형"
					elseif v1 ~= "SpearRevenant" and v1 ~= "CrownRevenant" and (v1 == "레버넌트" or v2 == "레버넌트") then
						return "균형형"
					elseif v1 == "드루이드" or v2 == "드루이드" then
						return "지원형"
					elseif v1 == "엔트" or v2 == "엔트" or v1 == "엔트로드" or v2 == "엔트로드" then
						return "방어형"
					elseif v1 == "빅터" or v2 == "빅터" or v1 == "프랑켄슈타인" or v2 == "프랑켄슈타인" then
						return "범위형"
					elseif v1 == "바그" or v2 == "바그" then
						return "균형형"
					elseif v1 == "암검사" or v2 == "암검사" then
						return "치명형"
					elseif v1 == "마검사" or v2 == "마검사" then
						return "균형형"
					elseif v1 == "게이즈" or v2 == "게이즈" then
						return "증폭형"
					elseif v1 == "마그누스" or v2 == "마그누스" then
						return "범위형"
					elseif v1 == "크러셔" or v2 == "크러셔" then
						return "방어형"
					elseif v1 == "사수 병사" or v2 == "사수 병사" then
						return "균형형"
					elseif v1 == "MiniArcherMan02" or v2 == "석궁수" then
						return "공격형"
					elseif v1 == "화포수" or v2 == "화포수" then
						return "공격형"
					elseif v1 == "스파르타" or v2 == "스파르타" or v1 == "Spartan" or v2 == "Spartan" then
						return "균형형"
					elseif v1 == "글래디에이터" or v2 == "글래디에이터" or v1 == "Gladiator" or v2 == "Gladiator" then
						return "공격형"
					elseif v1 == "고대 창병" or v2 == "고대 창병" or v1 == "Ancient Spearman" or v2 == "Ancient Spearman" then
						return "균형형"
					elseif v1 == "투기 창병" or v2 == "투기 창병" or v1 == "Arena Spearman" or v2 == "Arena Spearman" then
						return "공격형"
					elseif v1 == "캐노니어" or v2 == "캐노니어" then
						return "공격형"
					elseif v1 == "척탄병" or v2 == "척탄병" then
						return "범위형"
					elseif v1 == "폭파대장" or v2 == "폭파대장" then
						return "범위형"
					elseif v1 == "엘프 궁수" or v2 == "엘프 궁수" or v1 == "엘프궁수" or v2 == "엘프궁수" then
						return "공속형"
					elseif v1 == "하이 엘프" or v2 == "하이 엘프" then
						return "공속형"
					elseif v1 == "데드아이" or v2 == "데드아이" then
						return "치명형"
					elseif v1 == "레인저" or v2 == "레인저" then
						return "치명형"
					elseif v1 == "로빈 후드" or v2 == "로빈 후드" then
						return "공속형"
					elseif v1 == "순찰자" or v2 == "순찰자" then
						return "공속형"
					elseif v1 == "MiniArcherMan03" or v2 == "장궁병" then
						return "공격형"
					elseif v1 == "명사수" or v2 == "명사수" then
						return "치명형"
					elseif v1 == "해골 사수" or v2 == "해골 사수" then
						return "공격형"
					elseif v1 == "엘프 사수" or v2 == "엘프 사수" then
						return "공속형"
					elseif v1 == "그린 섀도우" or v2 == "그린 섀도우" then
						return "균형형"
					elseif v1 == "바이올" or v2 == "바이올" then
						return "파쇄형"
					elseif v1 == "바이올렛 둠" or v2 == "바이올렛 둠" then
						return "공격형"
					elseif v1 == "MiniSpearMan02" or v2 == "창위병" then
						return "방어형"
					elseif v1 == "약탈자" or v2 == "약탈자" then
						return "공격형"
					elseif v1 == "바이킹" or v2 == "바이킹" then
						return "공격형"
					elseif v1 == "바바리안" or v2 == "바바리안" then
						return "공격형"
					elseif v1 == "하이 엘프 보병" or v2 == "하이 엘프 보병" then
						return "방어형"
					elseif v1 == "엘프 보병" or v2 == "엘프 보병" then
						return "방어형"
					elseif v1 == "엘프창병" or v2 == "엘프창병" then
						return "방어형"
					elseif v1 == "MiniSpearMan03" or v2 == "근위병" then
						return "철벽형"
					elseif v1 == "허스칼" or v2 == "허스칼" then
						return "공속형"
					elseif v1 == "무법자" or v2 == "무법자" then
						return "공격형"
					elseif v1 == "엘프 근위병" or v2 == "엘프 근위병" then
						return "균형형"
					elseif v1 == "해골 근위병" or v2 == "해골 근위병" then
						return "파쇄형"
					elseif v1 == "주술사" or v2 == "주술사" then
						return "공격형"
					elseif v1 == "엘프 주술사" or v2 == "엘프 주술사" then
						return "파쇄형"
					elseif v1 == "엘프법사" or v2 == "엘프법사" then
						return "공속형"
					elseif v1 == "야생법사" or v2 == "야생법사" then
						return "소환형"
					elseif v1 == "엘프 현자" or v2 == "엘프 현자" then
						return "공속형"
					elseif v1 == "원시법사" or v2 == "원시법사" then
						return "소환형"
					elseif v1 == "해골 마도사" or v2 == "해골 마도사" then
						return "공격형"
					elseif v1 == "대주술사" or v2 == "대주술사" then
						return "공격형"
					elseif v1 == "치유술사" or v2 == "치유술사" then
						return "회복형"
					elseif v1 == "대사제" or v2 == "대사제" then
						return "회복형"
					elseif v1 == "루나 현자" or v2 == "루나 현자" then
						return "공속형"
					elseif v1 == "안틀러" or v2 == "안틀러" then
						return "공격형"
					elseif v1 == "성황" or v2 == "성황" then
						return "균형형"
					elseif v1 == "데스 나이트" or v2 == "데스 나이트" then
						return "파쇄형"
					elseif v1 == "데스 로드" or v2 == "데스 로드" then
						return "균형형"
					elseif v1 == "검성제" or v2 == "검성제" then
						return "공속형"
					elseif v1 == "검황" or v2 == "검황" then
						return "균형형"
					elseif v1 == "장군" or v2 == "장군" then
						return "방어형"
					elseif v1 == "망령" or v2 == "망령" then
						return "공격형"
					elseif v1 == "돌격병" or v2 == "돌격병" then
						return "균형형"
					elseif v1 == "도끼 기병" or v2 == "도끼 기병" then
						return "공격형"
					elseif v1 == "무법 기병" or v2 == "무법 기병" then
						return "공격형"
					elseif v1 == "엘프 기병" or v2 == "엘프 기병" then
						return "균형형"
					elseif v1 == "하이 엘프 기병" or v2 == "하이 엘프 기병" then
						return "균형형"
					elseif v1 == "야만 기병" or v2 == "야만 기병" then
						return "공격형"
					elseif v1 == "광폭 기병" or v2 == "광폭 기병" then
						return "공격형"
					elseif v1 == "MiniHorseMan03" or v2 == "중기병" then
						return "방어형"
					elseif v1 == "워베어" or v2 == "워베어" then
						return "균형형"
					elseif v1 == "엘프 중기병" or v2 == "엘프 중기병" then
						return "공속형"
					elseif v1 == "해골 중기병" or v2 == "해골 중기병" then
						return "공격형"
					elseif v1 == "황제" or v2 == "황제" then
						return "공격형"
					elseif v1 == "베테랑" or v2 == "베테랑" then
						return "공격형"
					elseif v1 == "해적왕" or v2 == "해적왕" then
						return "공격형"
					elseif v1 == "크러셔" or v2 == "크러셔" then
						return "방어형"
					elseif v1 == "젠" or v2 == "젠" then
						return "방어형"
					elseif v1 == "소울 리퍼" or v2 == "소울 리퍼" then
						return "파쇄형"
					elseif v1 == "나이트메어" or v2 == "나이트메어" then
						return "균형형"
					elseif v1 == "글로리" or v2 == "글로리" then
						return "파쇄형"
					elseif v1 == "루시엘" or v2 == "루시엘" then
						return "균형형"
					elseif v1 == "글룸" or v2 == "글룸" then
						return "방어형"
					elseif v1 == "카오스" or v2 == "카오스" then
						return "철벽형"
					elseif v1 == "우르간" or v2 == "우르간" or v1 == "Urgan" or v2 == "Urgan" then
						return "철벽형"
					elseif v1 == "그리즐" or v2 == "그리즐" then
						return "철벽형"
					elseif v2 == "철벽형" or v2 == "돌격형" or v2 == "기습형" then
						return v2
					end

					return nil
				end)(v13[v47]) or nil then
					v81 = math.floor((p1 and p1.classCard and p1.classCard.titleOffsetY or 0) + 0.5)

					love.graphics.setColor(0.4235294118, 0.2980392157, 0.168627451, v58)

					v87 = require("src.ui.widgets").text_fit.fit(language.translateClassType(v79, _G.currentGameLang or "ko"), math.max(16, v48 + v19 - v18 - 4 - 18 - 4 - (v48 + v18 + unit2 + v77 + math.floor((p1 and p1.classCard and p1.classCard.titleOffsetX or 0) + 0.5))), v15() or love.graphics.getFont(), {})

					if not p3.classSelect.stonePick or not v13[v47] or not v13[v47].grade or v87.scroll or #v87.lines ~= 1 or not require("src.ui.effects").rarity_text.draw(v87.lines[1], v83, v75 + 16 + v81 + (v87.small and 1 or 0), v88, v58, v87.scale or 1, v87.scale or 1, {
						paper = true,
						font = v87.font
					}) then
						v86.draw(v87, v83, v75 + 16 + v81, v85, (v82 or love.graphics.getFont()):getHeight(), {
							key = "class_type:" .. v79
						})
					end

					love.graphics.setColor(1, 1, 1, 1)
				end

				if not v51 and not v50 then
					unit = v13[v47]
					v83 = 18

					if require("src.ui.widgets").faction_badge.drawChoice(unit, p3.classSelect.targetRank or unit.rank or unit.star or (v81.ru and v81.ru.rank or 1) + 1, v48 + v19 - v18 - 4 - v83, v75 + 16 + math.floor((p1.classCard and p1.classCard.titleOffsetY or 0) + 0.5) + (love.graphics.getFont():getHeight() - v83) * 0.5, v83, v58, p1, not v11 and v58 > 0.5 and p1.tooltip and p1.tooltip.mouseX or nil, not v11 and v58 > 0.5 and p1.tooltip and p1.tooltip.mouseY or nil, v67) then
						v81._hoveredFaction = v85
					end
				end

				if not v51 and not v50 then
					v79 = p3.classSelect and p3.classSelect.ru or nil
					v81 = tostring(v13[v47] and (unit.name or unit.id) or "")
					v82 = 0
					v83 = 0
					v84 = 0
					v85 = nil

					if unit and unit.statArrows then
						v82 = unit.statArrows.hp or 0
						v83 = unit.statArrows.atk or 0
						v84 = unit.statArrows.aspd or 0
						v85 = unit.statArrows.distance
					elseif unit and (unit.id == "MiniSwordMan02" or v81 == "병사") then
						v84 = 1
						v83 = 1
						v82 = 2
					elseif unit and (unit.id == "해적" or v81 == "해적") then
						v84 = 2
						v83 = 2
						v82 = 1
					elseif unit and (unit.id == "엘프병사" or v81 == "엘프병사") then
						v84 = 1
						v83 = 2
						v82 = 2
					elseif unit and (unit.id == "사수 병사" or v81 == "사수 병사") then
						v84 = 1
						v83 = 1
						v82 = 2
					elseif unit and v81 == "석궁수" then
						v84 = -2
						v83 = 3
						v82 = 3
					elseif unit and v81 == "엘프궁수" then
						v84 = 2
						v83 = 1
						v82 = 1
					elseif unit and v81 == "로빈 후드" then
						v84 = 3
						v83 = 2
						v82 = 1
					elseif unit and v81 == "그린 섀도우" then
						v84 = 0
						v83 = 4
						v82 = 4
					elseif unit and v81 == "바이올" then
						v84 = -2
						v83 = 5
						v82 = 1
					elseif unit and v81 == "바이올렛 둠" then
						v84 = 0
						v83 = 5
						v82 = 3
					elseif unit and v81 == "장궁병" then
						v84 = 1
						v83 = 2
						v82 = 4
					elseif unit and v81 == "순찰자" then
						v84 = 3
						v83 = 2
						v82 = 2
					elseif unit and v81 == "명사수" then
						v84 = -1
						v83 = 3
						v82 = 3
					elseif unit and v81 == "엘프 사수" then
						v84 = 3
						v83 = 1
						v82 = 1
					elseif unit and v81 == "해골 사수" then
						v84 = -1
						v83 = 3
						v82 = 1
					elseif unit and v81 == "창위병" then
						v84 = 1
						v83 = 1
						v82 = 3
					elseif unit and v81 == "약탈자" then
						v84 = 3
						v83 = 2
						v82 = 2
					elseif unit and v81 == "바이킹" then
						v84 = 0
						v83 = 3
						v82 = 1
						v85 = 0
					elseif unit and v81 == "바바리안" then
						v84 = 0
						v83 = 4
						v82 = 2
						v85 = 0
					elseif unit and v81 == "하이 엘프 보병" then
						v84 = 1
						v83 = 1
						v82 = 4
						v85 = 0
					elseif unit and v81 == "엘프 보병" then
						v84 = 1
						v83 = 1
						v82 = 3
					elseif unit and v81 == "엘프창병" then
						v84 = 0
						v83 = 1
						v82 = 2
					elseif unit and v81 == "근위병" then
						v84 = -1
						v83 = 2
						v82 = 5
					elseif unit and v81 == "무법자" then
						v84 = 0
						v83 = 4
						v82 = 3
					elseif unit and v81 == "허스칼" then
						v84 = 2
						v83 = 1
						v82 = 1
					elseif unit and v81 == "엘프 근위병" then
						v84 = 1
						v83 = 2
						v82 = 2
					elseif unit and v81 == "해골 근위병" then
						v84 = -1
						v83 = 4
						v82 = 1
					elseif unit and v81 == "주술사" then
						v84 = 1
						v83 = 3
						v82 = 2
					elseif unit and v81 == "엘프 주술사" then
						v84 = -1
						v83 = 3
						v82 = -1
					elseif unit and v81 == "엘프법사" then
						v84 = 2
						v83 = 1
						v82 = 1
						v85 = 0
					elseif unit and v81 == "야생법사" then
						v84 = -1
						v83 = 2
						v82 = 2
						v85 = -3
					elseif unit and v81 == "엘프 현자" then
						v84 = 2
						v83 = 1
						v82 = 2
						v85 = 0
					elseif unit and v81 == "원시법사" then
						v84 = -1
						v83 = 3
						v82 = 2
						v85 = 0
					elseif unit and v81 == "해골 마도사" then
						v84 = -1
						v83 = 3
						v82 = 1
					elseif unit and v81 == "대주술사" then
						v84 = 0
						v83 = 4
						v82 = 3
					elseif unit and v81 == "치유술사" then
						v84 = 2
						v83 = 0
						v82 = 2
					elseif unit and v81 == "대사제" then
						v84 = 0
						v83 = 4
						v82 = 3
					elseif unit and v81 == "루나 현자" then
						v84 = 3
						v83 = 2
						v82 = 1
					elseif unit and v81 == "안틀러" then
						v84 = -1
						v83 = 5
						v82 = 3
					elseif unit and v81 == "안틀러" then
						v84 = -1
						v83 = 5
						v82 = 3
					elseif unit and v81 == "황제" then
						v84 = 1
						v83 = 4
						v82 = 2
					elseif unit and v81 == "베테랑" then
						v84 = 0
						v83 = 3
						v82 = 3
					elseif unit and v81 == "해적왕" then
						v84 = 1
						v83 = 4
						v82 = 2
					elseif unit and v81 == "검황" then
						v84 = 2
						v83 = 3
						v82 = 4
					elseif unit and v81 == "장군" then
						v84 = 0
						v83 = 3
						v82 = 5
					elseif unit and v81 == "망령" then
						v84 = 1
						v83 = 3
						v82 = -1
					elseif unit and v81 == "돌격병" then
						v84 = 1
						v83 = 2
						v82 = 2
					elseif unit and v81 == "도끼 기병" then
						v84 = 1
						v83 = 3
						v82 = 1
						v85 = 0
					elseif unit and v81 == "무법 기병" then
						v84 = 0
						v83 = 3
						v82 = 2
						v85 = 0
					elseif unit and v81 == "엘프 기병" then
						v84 = 2
						v83 = 1
						v82 = 2
					elseif unit and v81 == "야만 기병" then
						v84 = 0
						v83 = 3
						v82 = 1
					elseif unit and v81 == "하이 엘프 기병" then
						v84 = 1
						v83 = 1
						v82 = 3
					elseif unit and v81 == "광폭 기병" then
						v84 = 1
						v83 = 3
						v82 = 2
					elseif unit and v81 == "중기병" then
						v84 = -1
						v83 = 1
						v82 = 4
					elseif unit and v81 == "워베어" then
						v84 = -1
						v83 = 2
						v82 = 2
					elseif unit and v81 == "엘프 중기병" then
						v84 = 3
						v83 = 1
						v82 = 1
					elseif unit and v81 == "해골 중기병" then
						v84 = -1
						v83 = 3
						v82 = 1
					elseif unit and v81 == "기사" then
						v84 = -1
						v83 = 2
						v82 = 4
					elseif unit and v81 == "성기사" then
						v84 = 0
						v83 = 1
						v82 = 4
					elseif unit and v81 == "염투사" then
						v84 = 1
						v83 = 3
						v82 = 1
					elseif unit and v81 == "템플러" then
						v84 = -1
						v83 = 2
						v82 = 4
					elseif unit and v81 == "엘프기사" then
						v84 = -1
						v83 = 2
						v82 = 4
					elseif unit and (v81 == "해골 투사" or v81 == "해골기사") then
						v84 = -1
						v83 = 3
						v82 = 1
					elseif unit and v81 == "플레어" then
						v84 = 0
						v83 = 4
						v82 = 2
					elseif unit and unit.id ~= "RarePaladin" and v81 == "팔라딘" then
						v84 = -1
						v83 = 2
						v82 = 5
					elseif unit and unit.id ~= "SpearRevenant" and unit.id ~= "CrownRevenant" and v81 == "레버넌트" then
						v84 = -2
						v83 = 3
						v82 = 4
					elseif unit and (unit.id == "엔트" or v81 == "엔트") then
						v84 = -2
						v83 = 2
						v82 = 3
						v85 = 0
					elseif unit and (unit.id == "빅터" or v81 == "빅터") then
						v84 = -1
						v83 = 1
						v82 = 1
						v85 = 0
					elseif unit and (unit.id == "엔트로드" or v81 == "엔트로드") then
						v84 = 0
						v83 = 2
						v82 = 3
						v85 = 0
					elseif unit and (unit.id == "프랑켄슈타인" or v81 == "프랑켄슈타인") then
						v84 = 0
						v83 = 3
						v82 = 2
						v85 = 0
					elseif unit and (unit.id == "드루이드" or v81 == "드루이드") then
						v84 = 1
						v83 = 1
						v82 = 2
					elseif unit and (unit.id == "바그" or v81 == "바그") then
						v84 = -2
						v83 = 4
						v82 = 3
					elseif unit and v81 == "암검사" then
						v85 = 0
						v84 = -2
						v83 = 5
						v82 = 2
					elseif unit and v81 == "마검사" then
						v85 = 0
						v84 = 1
						v83 = 3
						v82 = 3
					elseif unit and v81 == "게이즈" then
						v85 = 0
						v84 = 1
						v83 = 4
						v82 = 3
					elseif unit and v81 == "마그누스" then
						v85 = 1
						v84 = -4
						v83 = 4
						v82 = 5
					elseif unit and v81 == "카오스" then
						v84 = 0
						v83 = 3
						v82 = 5
					elseif unit and (v81 == "우르간" or v81 == "Urgan") then
						v84 = -1
						v83 = 3
						v82 = 5
					elseif unit and v81 == "크러셔" then
						v84 = -1
						v83 = 2
						v82 = 5
					elseif unit and v81 == "화포수" then
						v85 = 1
						v84 = 0
						v83 = 3
						v82 = 2
					elseif unit and (unit.id == "스파르타" or v81 == "스파르타" or unit.id == "Spartan" or v81 == "Spartan") then
						v85 = 0
						v84 = -3
						v83 = 4
						v82 = 4
					elseif unit and (unit.id == "글래디에이터" or v81 == "글래디에이터" or unit.id == "Gladiator" or v81 == "Gladiator") then
						v85 = 0
						v84 = 1
						v83 = 2
						v82 = 2
					elseif unit and (unit.id == "고대 창병" or v81 == "고대 창병" or unit.id == "Ancient Spearman" or v81 == "Ancient Spearman") then
						v85 = 0
						v84 = 0
						v83 = 2
						v82 = 3
					elseif unit and (unit.id == "투기 창병" or v81 == "투기 창병" or unit.id == "Arena Spearman" or v81 == "Arena Spearman") then
						v85 = 0
						v84 = 1
						v83 = 3
						v82 = 2
					elseif unit and (unit.id == "캐노니어" or v81 == "캐노니어") then
						v85 = 0
						v84 = 0
						v83 = 3
						v82 = 2
					elseif unit and v81 == "척탄병" then
						v85 = -1
						v84 = -4
						v83 = 0
						v82 = 1
					elseif unit and (unit.id == "폭파대장" or v81 == "폭파대장") then
						v85 = 0
						v84 = 1
						v83 = 2
						v82 = 2
					elseif unit and (v81 == "엘프 궁수" or v81 == "엘프궁수") then
						v84 = 3
						v83 = 1
						v82 = 1
					elseif unit and v81 == "하이 엘프" then
						v84 = 2
						v83 = 2
						v82 = 2
					elseif unit and v81 == "데드아이" then
						v84 = 1
						v83 = 4
						v82 = 2
					elseif unit and v81 == "레인저" then
						v84 = -3
						v83 = 3
						v82 = 1
					elseif unit and v81 == "젠" then
						v84 = -1
						v83 = 3
						v82 = 5
					elseif unit and v81 == "소울 리퍼" then
						v84 = -2
						v83 = 5
						v82 = 1
					elseif unit and v81 == "나이트메어" and p3.classSelect and p3.classSelect.ru.sym == "S" then
						v84 = 1
						v83 = 4
						v82 = 4
					elseif unit and v81 == "글로리" then
						v84 = -1
						v83 = 5
						v82 = 1
					elseif unit and v81 == "루시엘" then
						v84 = -1
						v83 = 4
						v82 = 4
					elseif unit and v81 == "글룸" then
						v84 = -1
						v83 = 2
						v82 = 5
					elseif unit and v81 == "성황" then
						v84 = -1
						v83 = 2
						v82 = 2
					elseif unit and v81 == "검성제" then
						v84 = 3
						v83 = 1
						v82 = 1
					elseif unit and v81 == "데스 나이트" then
						v84 = -1
						v83 = 5
						v82 = 1
					elseif unit and v81 == "데스 로드" then
						v84 = -2
						v83 = 5
						v82 = 4
					elseif unit and (v81 == "그리즐" or v81 == "철벽형") then
						v84 = -1
						v83 = 1
						v82 = 5
					elseif unit and v81 == "돌격형" then
						v84 = 1
						v83 = 3
						v82 = 2
					elseif unit and v81 == "기습형" then
						v84 = 2
						v83 = 4
						v82 = 1
					end

					if p3.classSelect.mode == "merc_contract" then
						v85 = nil
						v84 = nil
						v83 = nil
						v82 = nil
					end

					if v33(v79, unit) then
						if v85 == nil then
							v87 = math.floor((v86.dist or 0) + 0.5) - math.floor((v86.dist0 or 0) + 0.5) > 0 and 1 or v88 < 0 and -1 or 0
						end

						v89 = math.floor((p1 and p1.classCard and p1.classCard.statOffsetX or 0) + 0.5)
						v90 = math.floor((p1 and p1.classCard and p1.classCard.statOffsetY or 0) + 0.5)

						if _G.__slotMeasureUiTextHeight(v15() or love.graphics.getFont()) <= 0 then
							v91 = v88:getHeight()
						end

						if (p1 and p1.classCard and p1.classCard.descLineSpacing or 1.25) < 1 then
							v92 = 1
						end

						v93 = math.max(v91, math.floor(v91 * v92 + 0.5))
						v96 = p1 and p1.classCard and p1.classCard.descOffsetY or 0
						v96 = p1 and p1.classCard and p1.classCard.statLabelColor or {
							0.33,
							0.28,
							0.22,
							1
						}
						v98 = p1 and p1.classCard and p1.classCard.statDeltaColor or {
							0.18,
							0.55,
							0.28,
							1
						}
						v99 = p1 and p1.classCard and p1.classCard.statDeltaNegColor or {
							0.56,
							0.23,
							0.23,
							1
						}
						v100 = p1 and p1.classCard and p1.classCard.statDeltaZeroColor or {
							0.45,
							0.45,
							0.45,
							1
						}
						v101 = p1 and p1.classCard and p1.classCard.statAppliedColor or v98

						fn405 = function(p1)
							local v1, v2, v4
							v1 = tostring(math.floor((p1 or 0) + 0.5))
							v2 = nil

							while true do
								v1, v4 = v1:gsub("^(%-?%d+)(%d%d%d)", "%1,%2")

								if v4 == 0 then
									break
								end
							end

							return v1
						end

						v104 = {
							PWR = "pwr",
							DIST = "dist",
							ASPD = "aspd",
							ATK = "atk",
							HP = "hp"
						}

						v105 = function(p1, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11, p12, p13)
							local v13, v14, v15, v16, v17, v18, v20, v21
							local v22, v23, v24, v25, v26, v27, v28, v29
							local v30, v31, v32, v33, v34, v35, v36, v37
							local v41, v42
							v15 = p2 or 0
							v14 = math.floor((p3 or 0) + 0.5)
							v15 = p3.classSelect.mode == "merc_contract"
							v16 = math.floor(v15 + 0.5)

							if p6 then
								v16 = math.floor(v13 + (v14 - v13) * p6 + 0.5)
							end

							v17 = v14 - v13

							if v15 then
								v16 = v14
								p12 = true
								p11 = nil
							end

							v18 = v14 - v16

							if p6 then
								v18 = math.floor((v14 - v13) * (1 - p6) + 0.5)
							end

							if v17 == 0 and p11 ~= nil and (not unit or not unit.keepStatArrows) then
								p11 = 0
							end

							if p11 ~= nil and p11 >= 0 and p13 ~= nil then
								p11 = require("src.game.promotion").traitDropArrows(p2, p3, p13) or p11
							end

							v20 = p1 .. ":"
							v21 = fn405(v16)
							v22 = nil
							v22 = v18 == 0 and " -" or string.format(" (%s%d)", v18 > 0 and "+" or "", v18)
							v23 = nil
							v25 = v104[p1 and string.upper(tostring(p1))]
							v26 = p4 and p4.tooltipStatIconsClassCard

							if not (v25 and v26 and v26[v25] or v25 and p4.tooltipStatIcons and p4.tooltipStatIcons[v25]) then
								love.graphics.setColor(v96[1], v96[2], v96[3], (v96[4] or 1) * v58)
								love.graphics.print(v20, p4, p5)

								v23 = p4 + _G.__slotMeasureUiTextWidth(v88, v20 .. " ")
							else
								v28 = 1

								love.graphics.setColor(1, 1, 1, v58)
								love.graphics.draw(v27, p4, math.floor(p5 + ((type(rawget(_G, "getChineseLatinFallbackFont")) == "function" and _G.getChineseLatinFallbackFont(v88) or v88):getHeight() - v27:getHeight() * v28) * 0.5 + 0.5) + 1, 0, v28, v28)

								v23 = p4 + math.floor(v27:getWidth() * v28 + 4 + 0.5)
							end

							v24 = p7 or v97

							if v15 and v17 ~= 0 then
								v24 = v98
							end

							if p7 == v101 and v17 < 0 then
								v24 = v99
							end

							if v17 == 0 then
								v24 = v97
							end

							love.graphics.setColor(v24[1], v24[2], v24[3], (v24[4] or 1) * v58)
							love.graphics.print(v21, v23, math.floor(p5 + (math.floor(0.8 * (1 - (p10 or 0)) + 0.5) > 0 and love.math.random(-v26, v26) or 0) + 0.5))

							v29 = v23 + _G.__slotMeasureUiTextWidth(v88, v21)
							v30 = p8 == nil and 1 or p8
							v31 = p9 or v98

							if p11 and p11 < 0 then
								v31 = v99
							elseif v17 < 0 then
								v31 = v99
							elseif v17 == 0 and (not unit or not unit.keepStatArrows or not p11 or p11 == 0) then
								v31 = v100
							end

							love.graphics.setColor(v31[1], v31[2], v31[3], (v31[4] or 1) * v58 * v30)

							if p11 and p11 ~= 0 then
								v32 = math.max(1, math.floor(p1.scale or 1))
								v33 = 7 * v32
								v35 = 2 * v32
								v36 = v29 + _G.__slotMeasureUiTextWidth(v88, " ")
								v37 = p5 + math.floor((v91 - 4 * v32) / 2 + 0.5) + v32
								v41 = p11

								for v41 = 1, math.abs(v41) do
									v42 = v36 + (v41 - 1) * (v33 + v35)

									if p11 > 0 then
										love.graphics.rectangle("fill", v42 + 3 * v32, v37, v32, v32)
										love.graphics.rectangle("fill", v42 + 2 * v32, v37 + 1 * v32, 3 * v32, v32)
										love.graphics.rectangle("fill", v42 + 1 * v32, v37 + 2 * v32, 5 * v32, v32)
										love.graphics.rectangle("fill", v42, v37 + 3 * v32, 7 * v32, v32)
									else
										love.graphics.rectangle("fill", v42, v37, 7 * v32, v32)
										love.graphics.rectangle("fill", v42 + 1 * v32, v37 + 1 * v32, 5 * v32, v32)
										love.graphics.rectangle("fill", v42 + 2 * v32, v37 + 2 * v32, 3 * v32, v32)
										love.graphics.rectangle("fill", v42 + 3 * v32, v37 + 3 * v32, v32, v32)
									end
								end

								if v103 and not p12 then
									love.graphics.print(v22, v36 + math.abs(p11) * (v33 + v35), p5)
								end
							elseif p11 == 0 and not p12 then
								v32 = math.max(1, math.floor(p1.scale or 1))
								v37 = v100

								love.graphics.setColor(v37[1], v37[2], v37[3], (v37[4] or 1) * v58 * v30)
								love.graphics.rectangle("fill", v29 + _G.__slotMeasureUiTextWidth(v88, " "), p5 + math.floor((v91 - v32) / 2 + 0.5) + 1, 7 * v32, v34)

								if v103 and not p12 then
									love.graphics.print(v22, v35 + v33 + 2 * v32, p5)
								end
							elseif not p12 then
								love.graphics.print(v22, v29, p5)
							end
						end

						v106 = v48 + v18 + unit2 + v77 + v89
						v107 = v75 + 20 + math.floor(v96 + 0.5) + v90
						v108 = v37 + v38 + v39
						v109 = v11 and v47 == v34 and v108 <= v12 and v43 or nil
						v110 = v11 and v47 == v34 and v11.applied and true or false
						v112 = v110 and 1 - fn398((v11 and v11.readyCloseT or 0) / 1, 0, 1) or 1
						v113 = v110 and v101 or (p1 and p1.classCard and p1.classCard.statValueColor or {
							0.1,
							0.1,
							0.1,
							1
						})
						v114 = v110 and v101 or v98
						v115 = v11 and v47 == v34 and v108 <= v12 and v109

						v116 = function(p1, p2, p3)
							local v3, v5, v6, v7
							if not v115 then
								return 1
							end

							v3 = math.floor((p2 or 0) + 0.5)
							v7 = v11._statPop or {}

							if (v11._statPrev or {})[p1] == math.floor(v3 + (math.floor((p3 or 0) + 0.5) - v3) * v109 + 0.5) then
								v7[p1] = math.min(1, (v7[p1] or 0) + 0.18)
							else
								v7[p1] = 0
								v6[p1] = v5
							end

							v11._statPrev = v6
							v11._statPop = v7

							return v7[p1] or 1
						end

						v105("HP", v86.hp0, v86.hp, v106, v107, v109, v113, v112, v114, v116("hp", v86.hp0, v86.hp), v82, nil, v86.hpPlain)

						v107 = v107 + v93

						v105("ATK", v86.atk0, v86.atk, v106, v107, v109, v113, v112, v114, v116("atk", v86.atk0, v86.atk), v83, nil, v86.atkPlain)

						v107 = v107 + v93

						v105("ASPD", v86.curASPDd, v86.nxtASPDd, v106, v107, v109, v113, v112, v114, v116("aspd", v86.curASPDd, v86.nxtASPDd), v84, nil, v86.plainASPDd)

						v107 = v107 + v93

						v105("DIST", v86.dist0, v86.dist, v106, v107, v109, v113, v112, v114, v116("dist", v86.dist0, v86.dist), v87)

						v107 = v107 + v93

						if p3 and p3.sandboxMode == true then
							v105("PWR", v86.curPWR, v86.nxtPWR, v106, v107, v109, v113, v112, v114, v116("pwr", v86.curPWR, v86.nxtPWR), nil, true)
						end

						love.graphics.setColor(1, 1, 1, 1)
					end
				end

				if v32 and not v51 and not v50 and not v11 and p3.classSelect and p3.classSelect.hoveredIndex == v47 then
					v81 = p3.classSelect.ru

					if v13[v47] and v81 and v81.stats and v33(v81, unit) then
						v83 = v69

						if unit and (unit.name == "안틀러" or unit.id == "안틀러") then
							v83 = v69 - 14
						end

						v84 = {
							{
								label = "HP",
								cur = v82.hp0,
								nxt = v82.hp
							},
							{
								label = "ATK",
								cur = v82.atk0,
								nxt = v82.atk
							},
							{
								label = "ASPD",
								cur = v82.curASPDd,
								nxt = v82.nxtASPDd
							},
							{
								label = "DIST",
								cur = v82.dist0,
								nxt = v82.dist
							}
						}

						if p3 and p3.sandboxMode == true then
							table.insert(v84, {
								label = "PWR",
								cur = v82.curPWR,
								nxt = v82.nxtPWR
							})
						end

						v31 = {
							title = v82.cname,
							iconSym = p3.classSelect.mode == "merc_contract" and unit.sym or v81.sym,
							items = v84,
							anchorX = v68,
							anchorY = v83
						}
					end
				end

				love.graphics.pop()
			end

			if p1 then
				p1.classSelectHoverPreview = v31
			end
		end
	end
M.drawLegendarySpriteEffects = drawLegendarySpriteEffects
M.getImageOutlineShader = getImageOutlineShader
M.getShaderTime = getShaderTime
M.getPhasedSweepTime = getPhasedSweepTime
M.getPrismFoilShader = getPrismFoilShader
M.releaseTransientResources = function ()
		local v3, v4
		if SlotPopupTextAtlas and SlotPopupTextAtlas.release then
			SlotPopupTextAtlas.release()
		end

		if caches.sharedBeamMesh then
			pcall(caches.sharedBeamMesh.release, caches.sharedBeamMesh)
		end

		if caches.sharedHorizontalFadeMesh then
			pcall(caches.sharedHorizontalFadeMesh.release, caches.sharedHorizontalFadeMesh)
		end

		for v3, v4 in pairs(caches.cloudQuads) do
			if v4 then
				pcall(v4.release, v4)
			end
		end

		caches.sharedBeamMesh = nil
		caches.sharedHorizontalFadeMesh = nil

		if caches.gradeWhitePixel then
			pcall(caches.gradeWhitePixel.release, caches.gradeWhitePixel)
		end

		caches.gradeWhitePixel = nil
		caches.roOutlineShader = nil
		caches.roGlowShader = nil
		caches.cloudQuads = setmetatable({}, {
			__mode = "k"
		})
		caches.classSelectionStaticPrewarm = nil
	end

return M
