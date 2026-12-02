-- bossSkill.lua 还原（由 LuaJIT 字节码反编译 + 对照反汇编手工修正）
-- 原文件: Slotbound-iOS/src/game/bossSkill.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: Boss 技能注册中心。维护 id -> handler 的注册表并按注册顺序分发
--           update/updateWorld/伤害修正/绘制等回调; 内置 Venom Maw(毒沼巨口)、
--           Cave Basilisk(洞穴石化蜥)、Wasteland Piper(荒原吹笛人) 三个 handler,
--           其余 Boss 技能从 src.game.enemy_skills 转注册。

if jit then
	jit.off(true, true)
end

local M = {}

local power = require("src.game.power")

-- Venom Maw 调参 (与 handler.constants 同源的编译期常量)
local VOMIT_FIRST = 3
local VOMIT_COOLDOWN = 6
local VOMIT_AIM = 0.6
local VOMIT_TARGET_RANGE = 130
local impactDamageRatio = 0.8
local VOMIT_MOUTH_LOCAL_X = 28
local VOMIT_MOUTH_LOCAL_Y = 27
local mouthAnchorOffset = 20
local VOMIT_SPRITE_SCALE = 2
local VOMIT_ARC_HEIGHT = 14
local POOL_DURATION = 4
local POOL_RADIUS = 42
local POOL_Y_SCALE = 0.4
local poisonVisualBase = 1
local poolDamageRatio = 0.2
local POOL_MAX_TARGETS = 3
local poolPolygonSegments = 24
local THROW_FIRST = 7
local THROW_COOLDOWN = 11
local THROW_MAX_USES = 2
local THROW_AIM = 0.6
local CHEW_DURATION = 2
local thrownDamageRatio = 0.8
local splashDamageRatio = 0.5
local THROW_SPLASH_RADIUS = 55
local THROW_SPLASH_MAX_TARGETS = 2
local THROW_STUN_DURATION = 1
local THROW_SPIT_RECOVERY = 0.24
local THROW_CHEW_FRAME_TIME = 0.1
local THROW_SWALLOW_TRANSITION = 0.28
local DEVOUR_DAMAGE_REDUCTION = 0.35
local THROW_FLIGHT_DURATION = 0.55
local THROW_FLIGHT_MAX_DURATION = 0.95
local THROW_FLIGHT_ARC = 34
local THROW_FLIGHT_MAX_ARC = 72
local THROW_FLIGHT_DISTANCE_FOR_MAX = 260
local landingDustAnimSpeed = 0.07
local THROW_NEAR_DISTANCE_TOLERANCE = 10

-- 落地扬尘的像素画调色板 (3 档明暗)
local landingPalette = {
	{
		0.7254901960784313,
		0.7450980392156863,
		0.7686274509803922,
		0.58
	},
	{
		0.8666666666666667,
		0.8784313725490196,
		0.8901960784313725,
		0.76
	},
	{
		0.9725490196078431,
		0.9764705882352941,
		0.9803921568627451,
		0.94
	}
}

-- 落地扬尘的像素帧数据: 6 帧, 每帧若干 {x, y, w, h, 色档} 矩形
local landingFrames = {
	{
		{
			-4,
			-1,
			8,
			1,
			1
		},
		{
			-3,
			-3,
			6,
			2,
			2
		},
		{
			-1,
			-4,
			3,
			2,
			3
		}
	},
	{
		{
			-8,
			-1,
			16,
			1,
			1
		},
		{
			-7,
			-4,
			6,
			3,
			2
		},
		{
			1,
			-5,
			7,
			4,
			2
		},
		{
			-5,
			-6,
			4,
			3,
			3
		},
		{
			3,
			-7,
			4,
			3,
			3
		},
		{
			-1,
			-4,
			4,
			3,
			3
		}
	},
	{
		{
			-12,
			-1,
			9,
			1,
			1
		},
		{
			-1,
			-1,
			4,
			1,
			1
		},
		{
			5,
			-1,
			8,
			1,
			1
		},
		{
			-11,
			-5,
			7,
			4,
			2
		},
		{
			5,
			-6,
			7,
			5,
			2
		},
		{
			-9,
			-8,
			4,
			4,
			3
		},
		{
			8,
			-9,
			4,
			4,
			3
		},
		{
			-5,
			-6,
			5,
			4,
			3
		},
		{
			1,
			-7,
			5,
			5,
			2
		},
		{
			-14,
			-4,
			3,
			2,
			1
		}
	},
	{
		{
			-15,
			-1,
			7,
			1,
			1
		},
		{
			-5,
			-1,
			4,
			1,
			1
		},
		{
			4,
			-1,
			5,
			1,
			1
		},
		{
			12,
			-1,
			4,
			1,
			1
		},
		{
			-15,
			-5,
			7,
			4,
			1
		},
		{
			9,
			-6,
			7,
			5,
			1
		},
		{
			-12,
			-8,
			6,
			5,
			2
		},
		{
			11,
			-10,
			6,
			5,
			2
		},
		{
			-8,
			-10,
			5,
			5,
			3
		},
		{
			5,
			-9,
			6,
			5,
			3
		},
		{
			-17,
			-7,
			3,
			3,
			2
		},
		{
			17,
			-6,
			2,
			2,
			2
		}
	},
	{
		{
			-14,
			-1,
			5,
			1,
			1
		},
		{
			-4,
			-1,
			3,
			1,
			1
		},
		{
			6,
			-1,
			5,
			1,
			1
		},
		{
			-16,
			-5,
			6,
			4,
			1
		},
		{
			10,
			-5,
			6,
			4,
			1
		},
		{
			-12,
			-8,
			5,
			5,
			2
		},
		{
			12,
			-9,
			5,
			5,
			2
		},
		{
			-8,
			-7,
			4,
			4,
			3
		},
		{
			6,
			-8,
			5,
			4,
			3
		},
		{
			-18,
			-4,
			2,
			2,
			2
		}
	},
	{
		{
			-12,
			-1,
			4,
			1,
			1
		},
		{
			-2,
			-1,
			3,
			1,
			1
		},
		{
			8,
			-1,
			4,
			1,
			1
		},
		{
			-14,
			-5,
			5,
			4,
			1
		},
		{
			11,
			-5,
			5,
			4,
			1
		},
		{
			-9,
			-7,
			4,
			4,
			2
		},
		{
			8,
			-8,
			4,
			4,
			2
		},
		{
			-5,
			-5,
			3,
			3,
			2
		}
	}
}

-- 量一个单位素材的实际内容宽度/中心偏移: 优先扫描 imageData 的不透明像素,
-- 其次用 bounds, 最后兜底。返回 contentW, centerOffset, frameW, frameH。
local function measureSprite(asset, unit)
	local frameW = math.max(1, tonumber(asset and asset.frameW or 32) or 32)
	local frameH = math.max(1, tonumber(asset and asset.frameH or 32) or 32)

	if asset and asset.imageData then
		local imageData = asset.imageData
		local imgW = imageData:getWidth()
		local imgH = imageData:getHeight()
		local viewportX = 0
		local viewportY = 0
		local quadList = nil

		if asset.quads then
			if not (asset.quads.idle or asset.quads.std or asset.quads.move) then
				for _, quads in pairs(asset.quads) do
					if type(quads) == "table" and #quads > 0 then
						quadList = quads

						break
					end
				end
			end

			if quadList and quadList[1] then
				viewportX, viewportY = quadList[1]:getViewport()
			end
		end

		if viewportX >= 0 and viewportY >= 0 and imgW >= viewportX + frameW and imgH >= viewportY + frameH then
			local bottomRow = -1

			for row = frameH - 1, 0, -1 do
				for col = 0, frameW - 1 do
					local _, _, _, alpha = imageData:getPixel(viewportX + col, viewportY + row)

					if alpha and alpha > 0.05 then
						bottomRow = row

						break
					end
				end

				if bottomRow >= 0 then
					break
				end
			end

			if bottomRow >= 0 then
				local minCol = frameW
				local maxCol = -1

				for row = bottomRow, math.max(0, bottomRow - math.max(3, math.floor(frameH * 0.25))), -1 do
					for col = 0, frameW - 1 do
						local _, _, _, alpha = imageData:getPixel(viewportX + col, viewportY + row)

						if alpha and alpha > 0.05 then
							if col < minCol then
								minCol = col
							end

							if maxCol < col then
								maxCol = col
							end
						end
					end
				end

				if minCol <= maxCol then
					return maxCol - minCol + 1, (minCol + maxCol) / 2 - frameW / 2, frameW, frameH
				end
			end
		end
	end

	if asset and asset.bounds then
		local entry = asset.bounds.idle and asset.bounds.idle[1]

		if not entry then
			for _, boundList in pairs(asset.bounds) do
				if type(boundList) == "table" and boundList[1] then
					entry = boundList[1]

					break
				end
			end
		end

		if entry then
			local w = math.max(4, entry.w or 16)

			return w, entry.x + w / 2 - frameW / 2, frameW, frameH
		end
	end

	return math.floor(frameW * 0.5), 0, frameW, frameH
end

-- Cave Basilisk 调参
local GAZE_FIRST = 4
local GAZE_COOLDOWN = 8
local GAZE_CAST = 1.08
local GAZE_RECOVERY = 0.14
local GAZE_RANGE = 140
local GAZE_RELEASE_FRAME = 7
local GAZE_PROJECTILE_SPEED = 300
local GAZE_PROJECTILE_THICKNESS = 3.8
local muzzleFrameFallback = 40
local muzzleSpriteScale = 2
local MUZZLE_R = 35
local MUZZLE_G = 33
local MUZZLE_B = 32
local MUZZLE_FALLBACK_X = 32.5
local MUZZLE_FALLBACK_Y = 24
local PROJECTILE_COLOR = {
	0.4627450980392157,
	0.3176470588235294,
	0.5137254901960784,
	1
}
local PROJECTILE_OUTER_COLOR = {
	0.3176470588235294,
	0.20392156862745098,
	0.3568627450980392,
	1
}
local PETRIFY_DURATION = 10
local PETRIFY_HIT_LIMIT = 10
local PETRIFY_IMMUNITY = 3
local PETRIFY_RISE_DURATION = 1
local DAMAGE_TAKEN_MUL = 1.2
local SWEEP_CHANCE = 0.2
local SWEEP_COOLDOWN = 3
local SWEEP_RADIUS = 55
local SWEEP_MAX_EXTRA = 2
local SWEEP_FORCE = 180
local SWEEP_DURATION = 0.3
local PRE_GAZE_ATTACK_DURATION = 0.6
local PRE_GAZE_HIT_FRAME = 5
local PRE_GAZE_FORCE = 280
local PRE_GAZE_KB_DURATION = 0.35

-- Wasteland Piper 调参
local MELODY_FIRST = 5
local MELODY_COOLDOWN = 12
local MELODY_CAST = 1
local CHARM_DURATION = 3
local MELODY_ANIM_EASE = 1.22

-- 单位是否仍是有效目标 (存活、未消亡、未被吞)
local function isAlive(unit)
	return unit and unit.alive and not unit.dying and (unit.hp or 0) > 0 and not unit.isUndyingSoul and not unit._venomMawSwallowed
end

-- 强制切动画并指定帧
local function setAnim(unit, name, frame)
	if not unit or not unit.anim then
		return
	end

	if unit.anim.name ~= name then
		unit.anim.name = name
		unit.anim.t = 0
		unit.anim.frame = 1
	end

	unit.anim.frame = frame or unit.anim.frame or 1
	unit.anim.t = 0
end

-- 仅当动画名不同才切换 (切到第 1 帧)
local function setAnimIfChanged(unit, name)
	if unit and unit.anim and unit.anim.name ~= name then
		unit.anim.name = name
		unit.anim.frame = 1
		unit.anim.t = 0
	end
end

-- 让单位朝向目标 (x 差大于 0.05 才改)
local function faceTowards(unit, target)
	if not unit or not target then
		return
	end

	local dx = (target.x or 0) - (unit.x or 0)

	if math.abs(dx) > 0.05 then
		unit.facing = dx >= 0 and 1 or -1
	end
end

-- 石化类效果接管时清掉单位身上所有待生效的近战/投射命中标记
function M.cancelStoneActions(unit)
	if not unit then
		return
	end

	unit.target = nil
	unit.pendingTarget = nil
	unit.shotPending = false
	unit._casting = false
	unit._meleeLoop = false
	unit._pendingOrcHit = nil
	unit._pendingGoblinHit = nil
	unit._pendingHowlHit = nil
	unit._pendingBerserkHit = nil
	unit._pendingCavalryHit = nil
	unit._pendingDuelistHit = nil
	unit._pendingWarriorHit = nil
	unit._pendingSpearHit = nil
	unit._pendingBoarHit = nil
	unit._pendingPantherHit = nil
	unit._pendingColossusHit = nil
	unit._pendingGuardThrust = nil
	unit._pendingHeavyKick = nil
	unit._pendingBeastKick = nil
	unit._pendingPrecisionShot = nil
	unit._pendingHeadshot = nil
	unit._pendingGaleBow = nil
	unit._pendingBloodSurge = nil
	unit._pendingArcaneCore = nil
	unit._pendingArcaneOrb = nil
	unit._pendingAssaultGuard = nil
	unit._pendingAssaultStrike = nil
	unit._pendingBerserkAxe = nil
	unit._pendingBindingBolt = nil
	unit._pendingBladeWave = nil
	unit._pendingBleedingStrike = nil
	unit._pendingBloodPrice = nil
	unit._pendingCavalryAbyss = nil
	unit._pendingCavalryDH = nil
	unit._pendingCleaveBurst = nil
	unit._pendingCrushingSlam = nil
	unit._pendingDarkOrbCrash = nil
	unit._pendingDeadlyBullet = nil
	unit._pendingDownStrike = nil
	unit._pendingEarthCrush = nil
	unit._pendingEmperorsRoar = nil
	unit._pendingGroundSlam = nil
	unit._pendingGuardblade = nil
	unit._pendingImpactStrike = nil
	unit._pendingPiercingBullet = nil
	unit._pendingPiercingThrust = nil
	unit._pendingSavageSlash = nil
	unit._pendingShackleArrow = nil
	unit._pendingStormBlade = nil
	unit._pendingTripleShot = nil
	unit._pendingTwinBolt = nil
end

-- 经木制瞭望塔的目标列表找最近的敌人 (欧氏距离)
local function nearestWatchtowerTarget(boss, targetList, exclude)
	local best = nil
	local bestD2 = nil
	local duel = require("src.game.unit_abilities").dimensional_duel
	local candidates = require("src.game.combat").wooden_watchtower.targets(boss, targetList) or {}

	for _, candidate in ipairs(candidates) do
		if isAlive(candidate) and candidate ~= exclude and not duel.separated(nil, boss, candidate) then
			local dx = (candidate.x or 0) - (boss.x or 0)
			local dy = (candidate.y or 0) - (boss.y or 0)
			local d2 = dx * dx + dy * dy

			if not bestD2 or d2 < bestD2 then
				bestD2 = d2
				best = candidate
			end
		end
	end

	return best
end

-- 椭圆校正后的距离平方 (y 按战场的 rangeEllipseYScale 压缩)
local function ellipseDist2(boss, target, bf)
	if not boss or not target then
		return math.huge
	end

	local dx = (target.x or 0) - (boss.x or 0)
	local bossY = boss.y or 0
	local targetY = target.y or 0

	if bf and bf.entityGroundPoint then
		local _, bossGroundY = bf:entityGroundPoint(boss)
		local _, targetGroundY = bf:entityGroundPoint(target)

		bossY = bossGroundY or bossY
		targetY = targetGroundY or targetY
	end

	local dy = (targetY - bossY) / math.max(0.1, math.min(1, tonumber(bf and bf.ui and bf.ui.battle and bf.ui.battle.rangeEllipseYScale) or 0.5))

	return dx * dx + dy * dy
end

-- VOMIT_TARGET_RANGE 内最远的有效目标 (呕吐索敌)
local function farthestTargetInRange(boss, targetList, bfCtx)
	local range2 = VOMIT_TARGET_RANGE * VOMIT_TARGET_RANGE
	local best = nil
	local bestD2 = nil
	local duel = require("src.game.unit_abilities").dimensional_duel
	local candidates = require("src.game.combat").wooden_watchtower.targets(boss, targetList) or {}

	for _, candidate in ipairs(candidates) do
		if isAlive(candidate) and not duel.separated(bfCtx, boss, candidate) then
			local d2 = ellipseDist2(boss, candidate, bfCtx)

			if d2 <= range2 and (not bestD2 or bestD2 < d2) then
				bestD2 = d2
				best = candidate
			end
		end
	end

	return best
end

-- 单位的攻击距离 (distance 字段, 默认 55, 至少 1)
local function attackRange(unit)
	return math.max(1, tonumber(unit and unit.distance or 55) or 55)
end

-- 目标是否在单位攻击距离内 (椭圆距离) 且未被次元决斗隔离
local function inAttackRange(boss, target, bf)
	local range = attackRange(boss)

	return isAlive(target) and ellipseDist2(boss, target, bf) <= range * range and not require("src.game.unit_abilities").dimensional_duel.separated(bf, boss, target)
end

-- 单位战力数值 (power / _powerRaw / fixedPower, 至少 0)
local function unitPower(unit)
	return math.max(0, tonumber(unit and (unit.power or unit._powerRaw or unit.fixedPower)) or 0)
end

-- 投掷索敌: 攻击距离内, 先取最近距离, 再在最近距离 + 容差内取战力最高者
local function pickThrowTarget(boss, targetList, bfCtx)
	local range = attackRange(boss)
	local range2 = range * range
	local entries = {}
	local minDistance = nil
	local duel = require("src.game.unit_abilities").dimensional_duel
	local candidates = require("src.game.combat").wooden_watchtower.targets(boss, targetList) or {}

	for _, candidate in ipairs(candidates) do
		if isAlive(candidate) and not duel.separated(bfCtx, boss, candidate) then
			local d2 = ellipseDist2(boss, candidate, bfCtx)

			if d2 <= range2 then
				local entry = {
					unit = candidate,
					distance = math.sqrt(d2),
					power = unitPower(candidate)
				}

				entries[#entries + 1] = entry

				if not minDistance or entry.distance < minDistance then
					minDistance = entry.distance
				end
			end
		end
	end

	if not minDistance then
		return nil
	end

	local limit = minDistance + THROW_NEAR_DISTANCE_TOLERANCE
	local best = nil

	for _, entry in ipairs(entries) do
		if entry.distance <= limit and (not best or best.power < entry.power or entry.power == best.power and entry.distance < best.distance) then
			best = entry
		end
	end

	return best and best.unit or nil
end

-- 投掷落点: 在候选里找邻居最密集处, 返回其邻居质心
local function clusterLandingPoint(boss, victim, candidates)
	local pool = {}
	local duel = require("src.game.unit_abilities").dimensional_duel

	for _, candidate in ipairs(candidates or {}) do
		if isAlive(candidate) and candidate ~= victim and not duel.separated(nil, boss, candidate) then
			pool[#pool + 1] = candidate
		end
	end

	if #pool == 0 then
		return victim._venomMawOriginalX or victim.x or boss.x or 0, victim._venomMawOriginalY or victim.y or boss.y or 0
	end

	local radius2 = THROW_SPLASH_RADIUS * THROW_SPLASH_RADIUS
	local bestUnit = nil
	local bestCount = nil
	local bestD2 = nil

	for _, center in ipairs(pool) do
		local count = 0

		for _, other in ipairs(pool) do
			local dx = (other.x or 0) - (center.x or 0)
			local dy = (other.y or 0) - (center.y or 0)

			if radius2 >= dx * dx + dy * dy then
				count = count + 1
			end
		end

		local dx = (center.x or 0) - (boss.x or 0)
		local dy = (center.y or 0) - (boss.y or 0)
		local d2 = dx * dx + dy * dy

		if not bestUnit or bestCount < count or count == bestCount and d2 < bestD2 then
			bestD2 = d2
			bestCount = count
			bestUnit = center
		end
	end

	local sumX = 0
	local sumY = 0
	local count = 0

	for _, candidate in ipairs(pool) do
		local dx = (candidate.x or 0) - (bestUnit.x or 0)
		local dy = (candidate.y or 0) - (bestUnit.y or 0)

		if radius2 >= dx * dx + dy * dy then
			sumX = sumX + (candidate.x or 0)
			sumY = sumY + (candidate.y or 0)
			count = count + 1
		end
	end

	if count > 0 then
		return sumX / count, sumY / count
	end

	return bestUnit.x or 0, bestUnit.y or 0
end

-- 记录一次毒液冲击特效 (吐息落点/毒池生成)
local function addVenomImpact(bf, kind, x, y, radius)
	bf._venomMawImpacts = bf._venomMawImpacts or {}
	bf._venomMawImpacts[#bf._venomMawImpacts + 1] = {
		t = 0,
		kind = kind,
		x = x,
		y = y,
		radius = radius,
		dur = kind == "spit" and 0.45 or 0.38
	}
end

local function smoothstep(t)
	local clamped = math.max(0, math.min(1, t or 0))

	return clamped * clamped * (3 - 2 * clamped)
end

-- 定点抛物线飞行: 按已飞时间/总时长插值, y 叠加正弦弧高。返回 x, y, 进度。
function M.fixedLandingFlightPosition(startX, startY, endX, endY, elapsed, duration, arcHeight)
	local fromX = tonumber(startX) or 0
	local fromY = tonumber(startY) or 0
	local progress = math.max(0, math.min(1, (tonumber(elapsed) or 0) / math.max(0.01, tonumber(duration) or THROW_FLIGHT_DURATION)))

	return fromX + ((tonumber(endX) or fromX) - fromX) * progress, fromY + ((tonumber(endY) or fromY) - fromY) * progress - math.sin(progress * math.pi) * math.max(0, tonumber(arcHeight) or THROW_FLIGHT_ARC), progress
end

-- 单位正前方 9px、上方 5px 的点 (口部位置)
local function frontPosition(unit)
	return (unit and unit.x or 0) + ((unit and unit.facing or -1) < 0 and -1 or 1) * 9, (unit and unit.y or 0) - 5
end

-- 把被吞单位放出来: 复位位置/状态, 必要时清受击效果
local function releaseSwallowed(boss, victim, clearHitEffects)
	if not victim then
		return
	end

	victim._venomMawSwallowed = nil
	victim._venomMawSwallowedBy = nil
	victim._venomMawTransition = nil
	victim._suppressAttack = nil
	victim.x = victim._venomMawOriginalX or victim.x
	victim.y = victim._venomMawOriginalY or victim.y
	victim._venomMawOriginalX = nil
	victim._venomMawOriginalY = nil

	if victim.anim and victim.alive and not victim.dying then
		victim.anim.name = "idle"
		victim.anim.frame = 1
		victim.anim.t = 0
	end

	if clearHitEffects then
		victim.hitFlash = nil
		victim.hitShake = nil
	end

	if boss then
		boss._venomMawVictim = nil
	end
end

local function matchesVenomMaw(unit)
	if not unit then
		return false
	end

	local kind = tostring(unit.kind or "")

	return kind == "Venom Maw" or kind == "맹독아귀" or kind == "맹독아귀 (Venom Maw)" or tostring(unit.skin or "") == "Venom Maw"
end

local function matchesCaveBasilisk(unit)
	if not unit then
		return false
	end

	local kind = tostring(unit.kind or "")

	return kind == "Cave Basilisk" or kind == "암굴 바실리스크" or kind == "암굴 바실리스크 (Cave Basilisk)" or tostring(unit.skin or "") == "Cave Basilisk"
end

local function matchesWastelandPiper(unit)
	if not unit then
		return false
	end

	local kind = tostring(unit.kind or "")
	local skin = tostring(unit.skin or "")

	return kind == "Wasteland Piper" or kind == "황야의 피리꾼" or kind == "황야의 피리꾼 (Wasteland Piper)" or skin == "Wasteland Piper" or skin == "황야의 피리꾼 (Wasteland Piper)"
end

-- 取单位的石化状态表; 字段被写坏 (非 table) 时顺手清掉
local function getPetrifiedState(unit)
	if not (unit and unit._caveBasiliskPetrified) then
		return nil
	end

	local state = unit._caveBasiliskPetrified

	if type(state) ~= "table" then
		unit._caveBasiliskPetrified = nil
		unit._caveBasiliskPetrifyIdleApplied = nil

		return nil
	end

	return state
end

-- 石化定格: 把当前动画冻结进 state.frozenAnim 并原样回填, 朝向一并冻结
function M.holdStonePose(unit, state)
	if not state or not isAlive(unit) or not unit.anim then
		return false
	end

	if not state.frozenAnim then
		state.frozenAnim = {}

		for key, value in pairs(unit.anim) do
			state.frozenAnim[key] = value
		end

		state.frozenFacing = unit.facing
	end

	for key in pairs(unit.anim) do
		unit.anim[key] = nil
	end

	for key, value in pairs(state.frozenAnim) do
		unit.anim[key] = value
	end

	unit.facing = state.frozenFacing

	return true
end

function M.holdCaveBasiliskPose(unit)
	if unit and unit._oathHelmStone then
		return require("src.game.combat").oath_helm.holdPose(unit)
	end

	return M.holdStonePose(unit, getPetrifiedState(unit))
end

-- 解除石化: 从施法者的目标列表摘除, 恢复动画, 可选给予短暂免疫
function M.releaseCaveBasiliskPetrify(unit, grantImmunity)
	if not unit then
		return false
	end

	local state = getPetrifiedState(unit)

	if not state then
		return false
	end

	unit._caveBasiliskPetrified = nil

	local owner = state.owner

	if owner and owner._caveBasiliskPetrifiedTargets then
		for i = #owner._caveBasiliskPetrifiedTargets, 1, -1 do
			if owner._caveBasiliskPetrifiedTargets[i] == unit then
				table.remove(owner._caveBasiliskPetrifiedTargets, i)
			end
		end

		if #owner._caveBasiliskPetrifiedTargets == 0 then
			owner._caveBasiliskPetrifiedTargets = nil
		end
	end

	unit._caveBasiliskPetrifyIdleApplied = nil

	if state.frozenAnim and isAlive(unit) and unit.anim then
		unit.anim.t = 0
		unit.anim.frame = 1
		unit.anim.name = "idle"
		unit.anim.reverse = nil
		unit.anim._desynced = true
	end

	if not unit._casting and (unit.stunT or 0) <= 0 then
		unit._suppressAttack = nil
	end

	if grantImmunity then
		unit._caveBasiliskPetrifyImmuneT = math.max(unit._caveBasiliskPetrifyImmuneT or 0, PETRIFY_IMMUNITY)
	end

	return true
end

-- 目标能否被石化: 存活、无誓约头盔石化、无现存石化、免疫计时已过、未被隔离
local function canPetrify(target, boss)
	return isAlive(target) and not target._oathHelmStone and not getPetrifiedState(target) and (target._caveBasiliskPetrifyImmuneT or 0) <= 0 and (not boss or not require("src.game.unit_abilities").dimensional_duel.separated(nil, boss, target))
end

-- range 内最近的可石化目标
local function nearestPetrifiableTarget(boss, candidates, range)
	local best = nil
	local bestD2 = nil
	local range2 = math.max(0, tonumber(range) or GAZE_RANGE)^2

	for _, candidate in ipairs(candidates or {}) do
		if canPetrify(candidate, boss) then
			local dx = (candidate.x or 0) - (boss.x or 0)
			local dy = (candidate.y or 0) - (boss.y or 0)
			local d2 = dx * dx + dy * dy

			if range2 >= d2 and (not bestD2 or d2 < bestD2) then
				bestD2 = d2
				best = candidate
			end
		end
	end

	return best
end

-- 对目标施加石化
local function applyPetrify(boss, target)
	if not matchesCaveBasilisk(boss) or not canPetrify(target, boss) then
		return false
	end

	M.cancelStoneActions(target)

	target._caveBasiliskPetrified = {
		t = 0,
		owner = boss,
		duration = PETRIFY_DURATION,
		riseDuration = PETRIFY_RISE_DURATION,
		ownerHitsAtApply = boss._caveBasiliskDamageHits or 0,
		hitLimit = PETRIFY_HIT_LIMIT
	}
	boss._caveBasiliskPetrifiedTargets = boss._caveBasiliskPetrifiedTargets or {}

	require("src.game.combat").spitecap.onDebuff(target, nil, "_caveBasiliskPetrified")

	boss._caveBasiliskPetrifiedTargets[#boss._caveBasiliskPetrifiedTargets + 1] = target
	target._suppressAttack = true

	M.holdCaveBasiliskPose(target)
	require("src.game.combat").piper_mask.guard(target)

	return true
end

-- 凝视激光的口部世界坐标: 在 attack2 第 GAZE_RELEASE_FRAME 帧里找
-- 颜色恰为 (MUZZLE_R, MUZZLE_G, MUZZLE_B) 的像素质心; 找不到用兜底点。
-- 注: 字节码里帧宽/帧高的兜底共用同一个 upvalue (40), 此处照原样。
local function muzzlePosition(unit, bf)
	local frameW = muzzleFrameFallback
	local frameH = muzzleFrameFallback
	local muzzleX = MUZZLE_FALLBACK_X
	local muzzleY = MUZZLE_FALLBACK_Y
	local assets = bf and bf.assets
	local units = assets and assets.units
	local asset = units and (units[unit.skin or ""] or units[unit.kind or ""] or units["Cave Basilisk"])
	local quad = asset and asset.quads and asset.quads.attack2 and asset.quads.attack2[GAZE_RELEASE_FRAME]

	if asset and asset.imageData and quad then
		frameW = asset.frameW or frameW
		frameH = asset.frameH or frameH

		local viewportX, viewportY = quad:getViewport()
		local sumX = 0
		local sumY = 0
		local count = 0

		for row = 0, frameH - 1 do
			for col = 0, frameW - 1 do
				local r, g, b, a = asset.imageData:getPixel(viewportX + col, viewportY + row)

				if a and a > 0.01 and math.floor((r or 0) * 255 + 0.5) == MUZZLE_R and math.floor((g or 0) * 255 + 0.5) == MUZZLE_G and math.floor((b or 0) * 255 + 0.5) == MUZZLE_B then
					sumX = sumX + col
					sumY = sumY + row
					count = count + 1
				end
			end
		end

		if count > 0 then
			muzzleX = sumX / count + 0.5
			muzzleY = sumY / count + 0.5
		end
	end

	if ((unit.facing or -1) < 0 and -1 or 1) < 0 then
		muzzleX = frameW - muzzleX
	end

	local scale = muzzleSpriteScale

	return (unit.x or 0) - frameW * scale * 0.5 + muzzleX * scale, (unit.y or 0) - frameH * scale * 0.5 + muzzleY * scale
end

-- 单位碰撞盒中心 (无碰撞盒时用单位坐标)
local function collisionCenter(unit)
	if unit and unit.colX and unit.colY and unit.colW and unit.colH then
		return unit.colX + unit.colW * 0.5, unit.colY + unit.colH * 0.5
	end

	return unit and unit.x or 0, unit and unit.y or 0
end

-- 发射石化凝视激光 (锚定直线投射物), 并通知 enemy_skills 的 gaze 逻辑
local function spawnPetrifyLaser(boss, target, bf)
	if not boss or not target or not bf then
		return false
	end

	local fromX, fromY = muzzlePosition(boss, bf)
	local toX, toY = collisionCenter(target)
	local dx = toX - fromX
	local dy = toY - fromY
	local dirX = -1
	local dirY = 0
	local dist = math.sqrt(dx * dx + dy * dy)

	if dist > 0.0001 then
		dirY = dy / dist
		dirX = dx / dist
	end

	local rot = nil

	if math.atan2 then
		rot = math.atan2(dirY, dirX)
	elseif dirX == 0 then
		rot = dirY >= 0 and math.pi * 0.5 or -math.pi * 0.5
	else
		rot = math.atan(dirY / dirX)

		if dirX < 0 then
			rot = rot + math.pi
		end
	end

	bf.projectiles = bf.projectiles or {}

	local projectile = {
		minHitTravel = 0,
		side = "enemy",
		caveBasiliskPetrify = true,
		kind = "arrow",
		frame = 1,
		alive = true,
		dmg = 0,
		noObserverSlow = true,
		laserStyle = "beholder",
		anchoredLaser = true,
		renderAboveOwner = true,
		animT = 0,
		asset = "ObserverLaser",
		life = 1.2,
		owner = boss,
		targetOnly = target,
		x = fromX,
		y = fromY,
		startX = fromX,
		startY = fromY,
		vx = dirX * GAZE_PROJECTILE_SPEED,
		vy = dirY * GAZE_PROJECTILE_SPEED,
		dirX = dirX,
		dirY = dirY,
		rot = rot,
		maxTravel = math.max(20, dist + 24),
		scale = muzzleSpriteScale,
		laserThickness = GAZE_PROJECTILE_THICKNESS,
		laserColor = PROJECTILE_COLOR,
		laserOuterColor = PROJECTILE_OUTER_COLOR,
		laserCoreColor = PROJECTILE_COLOR,
		hitTargets = {}
	}

	bf.projectiles[#bf.projectiles + 1] = projectile

	require("src.game.enemy_skills").cave_basilisk.gaze(bf, boss, target, projectile)

	return true
end

-- 是否处于眩晕/恐惧/击飞中 (不含束缚)
local function isStunnedOrFeared(unit)
	return unit and ((unit.stunT or 0) > 0 or (unit.fearT or 0) > 0 or unit._kb ~= nil)
end

-- 中止石化蜥的技能: 清状态, 并让它发出的石化激光失效
local function stopBasiliskSkill(bf, boss)
	if not boss then
		return false
	end

	boss._caveBasiliskState = nil
	boss._bossSkillBusy = nil
	boss._bossSkillManualAnim = nil

	M.cancelStoneActions(boss)

	local projectiles = bf and bf.projectiles or {}

	for _, projectile in ipairs(projectiles) do
		if projectile and projectile.alive ~= false and projectile.owner == boss and projectile.caveBasiliskPetrify then
			projectile.alive = false
		end
	end

	setAnim(boss, "idle", 1)

	return true
end

-- 起手凝视: 目标在近身距离内则先接一记普通攻击 (pre_gaze_attack), 否则直接凝视
local function startBasiliskGaze(boss, bf)
	local target = nearestPetrifiableTarget(boss, bf and bf.allies, GAZE_RANGE)

	if not target then
		return false
	end

	M.cancelStoneActions(boss)

	local dx = (target.x or 0) - (boss.x or 0)
	local dy = (target.y or 0) - (boss.y or 0)
	local nearRange = math.max(0, tonumber(boss.distance) or 60)
	local isNear = dx * dx + dy * dy <= nearRange * nearRange

	boss._caveBasiliskState = {
		hit = false,
		t = 0,
		kind = isNear and "pre_gaze_attack" or "gaze",
		target = target
	}
	boss._bossSkillBusy = true
	boss._bossSkillManualAnim = true

	faceTowards(boss, target)
	setAnim(boss, isNear and "attack" or "attack2", 1)

	return true
end

-- 击退目标 (y 方向打折), 并通知 Render2 播特效
local function applyKnockback(boss, target, force, duration)
	if not isAlive(target) then
		return
	end

	if require("src.game.unit_abilities").dimensional_duel.separated(nil, boss, target) then
		return
	end

	local dx = (target.x or 0) - (boss.x or 0)
	local dy = (target.y or 0) - (boss.y or 0)
	local dirX, dirY = nil

	local dist = math.sqrt(dx * dx + dy * dy)

	if dist <= 0.001 then
		dirY = 0
		dirX = (boss.facing or -1) < 0 and -1 or 1
	else
		dirY = dy / dist
		dirX = dx / dist
	end

	target._kb = target._kb or {}

	local kbForce = math.max(0, tonumber(force) or SWEEP_FORCE)

	target._kb.vx = (target._kb.vx or 0) + dirX * kbForce
	target._kb.vy = (target._kb.vy or 0) + dirY * kbForce * 0.35
	target._kb.t = 0
	target._kb.dur = math.max(0.01, tonumber(duration) or SWEEP_DURATION)

	if _G.Render2 and _G.Render2.addKnockbackEffect then
		_G.Render2.addKnockbackEffect(target.x or 0, target.y or 0)
	end
end

-- 横扫击退: 击退目标本体, 再击退其 SWEEP_RADIUS 内最近的 SWEEP_MAX_EXTRA 个友军
local function sweepKnockback(bf, boss, target, force, duration)
	if not boss or not isAlive(target) then
		return false
	end

	applyKnockback(boss, target, force, duration)

	local entries = {}
	local radius2 = SWEEP_RADIUS * SWEEP_RADIUS
	local duel = require("src.game.unit_abilities").dimensional_duel
	local allies = bf.allies or {}

	for _, ally in ipairs(allies) do
		if ally ~= target and isAlive(ally) and not duel.separated(bf, boss, ally) then
			local dx = (ally.x or 0) - (target.x or 0)
			local dy = (ally.y or 0) - (target.y or 0)
			local d2 = dx * dx + dy * dy

			if radius2 >= d2 then
				entries[#entries + 1] = {
					unit = ally,
					d2 = d2
				}
			end
		end
	end

	table.sort(entries, function (a, b)
		return a.d2 < b.d2
	end)

	local maxExtra = SWEEP_MAX_EXTRA

	for i = 1, math.min(maxExtra, #entries) do
		applyKnockback(boss, entries[i].unit, force, duration)
	end

	return true
end

local function basiliskUpdate(bf, boss, dt, damageFn, fxFn, active)
	if not matchesCaveBasilisk(boss) or not boss.alive or boss.dying then
		return false
	end

	boss._caveBasiliskSweepIcdT = math.max(0, (boss._caveBasiliskSweepIcdT or 0) - math.max(0, tonumber(dt) or 0))
	boss._caveBasiliskClock = boss._caveBasiliskClock or 0
	boss._caveBasiliskNextGaze = boss._caveBasiliskNextGaze or GAZE_FIRST

	local state = boss._caveBasiliskState

	if active then
		boss._caveBasiliskClock = boss._caveBasiliskClock + dt
	end

	if state then
		if isStunnedOrFeared(boss) then
			stopBasiliskSkill(bf, boss)

			return false
		end

		boss._bossSkillBusy = true
		boss._bossSkillManualAnim = true

		M.cancelStoneActions(boss)

		local target = state.target

		if state.kind == "pre_gaze_attack" then
			if not isAlive(target) or require("src.game.unit_abilities").dimensional_duel.separated(bf, boss, target) then
				target = nearestPetrifiableTarget(boss, bf and bf.allies, GAZE_RANGE)
				state.target = target

				if not target then
					boss._caveBasiliskState = nil
					boss._bossSkillBusy = nil
					boss._bossSkillManualAnim = nil

					setAnim(boss, "idle", 1)

					return false
				end

				state.kind = "gaze"
				state.t = 0
				state.fired = false

				faceTowards(boss, target)
				setAnim(boss, "attack2", 1)

				return true
			end

			faceTowards(boss, target)

			if active then
				state.t = state.t + dt

				local frame = math.floor(state.t / PRE_GAZE_ATTACK_DURATION * 6) + 1

				setAnim(boss, "attack", math.min(6, math.max(1, frame)))

				if not state.hit and PRE_GAZE_HIT_FRAME <= frame then
					state.hit = true

					if type(damageFn) == "function" then
						damageFn(target, tonumber(boss.dmg) or 0, boss)
						require("src.game.enemy_skills").cave_basilisk.bite(bf, boss, target)
					end

					if isAlive(target) and sweepKnockback then
						boss._caveBasiliskSweepIcdT = SWEEP_COOLDOWN

						sweepKnockback(bf, boss, target, PRE_GAZE_FORCE, PRE_GAZE_KB_DURATION)
					end
				end
			end

			if PRE_GAZE_ATTACK_DURATION <= state.t then
				local nextTarget = canPetrify(target, boss) and target or nearestPetrifiableTarget(boss, bf and bf.allies, GAZE_RANGE)

				if not nextTarget then
					boss._caveBasiliskState = nil
					boss._bossSkillBusy = nil
					boss._bossSkillManualAnim = nil

					setAnim(boss, "idle", 1)

					return false
				end

				state.kind = "gaze"
				state.t = 0
				state.target = nextTarget
				state.fired = false

				faceTowards(boss, nextTarget)
				setAnim(boss, "attack2", 1)
			end

			return true
		end

		if not state.fired and not canPetrify(target, boss) then
			boss._caveBasiliskState = nil
			boss._bossSkillBusy = nil
			boss._bossSkillManualAnim = nil

			setAnim(boss, "idle", 1)

			return false
		end

		if target then
			faceTowards(boss, target)
		end

		if active then
			state.t = state.t + dt

			local frame = math.floor(state.t / GAZE_CAST * 9) + 1

			setAnim(boss, "attack2", math.min(9, math.max(1, frame)))

			if not state.fired and GAZE_RELEASE_FRAME <= frame then
				state.fired = spawnPetrifyLaser(boss, target, bf)
			end
		end

		if state.fired and state.t >= GAZE_CAST + GAZE_RECOVERY then
			boss._caveBasiliskState = nil
			boss._bossSkillBusy = nil
			boss._bossSkillManualAnim = nil

			setAnim(boss, "idle", 1)
		end

		return true
	end

	boss._bossSkillBusy = nil
	boss._bossSkillManualAnim = nil

	if active and boss._caveBasiliskNextGaze <= boss._caveBasiliskClock and startBasiliskGaze(boss, bf) then
		boss._caveBasiliskNextGaze = boss._caveBasiliskClock + GAZE_COOLDOWN

		return true
	end

	return false
end

local function basiliskUpdateWorld(bf, dt)
	if not bf then
		return
	end

	dt = math.max(0, tonumber(dt) or 0)

	local lists = {
		bf.allies or {},
		bf.enemies or {}
	}

	for _, list in ipairs(lists) do
		for _, unit in ipairs(list) do
			if (unit._caveBasiliskPetrifyImmuneT or 0) > 0 then
				unit._caveBasiliskPetrifyImmuneT = math.max(0, unit._caveBasiliskPetrifyImmuneT - dt)

				if unit._caveBasiliskPetrifyImmuneT <= 0 then
					unit._caveBasiliskPetrifyImmuneT = nil
				end
			end

			local state = getPetrifiedState(unit)

			if state then
				if not isAlive(unit) then
					M.releaseCaveBasiliskPetrify(unit, false)
				else
					state.t = (state.t or 0) + dt
					unit._suppressAttack = true

					local hits = (state.owner and (state.owner._caveBasiliskDamageHits or 0) or 0) - (state.ownerHitsAtApply or 0)

					if (state.duration or PETRIFY_DURATION) <= state.t or (state.hitLimit or PETRIFY_HIT_LIMIT) <= hits then
						M.releaseCaveBasiliskPetrify(unit, true)
					end
				end
			end
		end
	end
end

local function basiliskReleaseOnDeath(boss)
	if not boss then
		return
	end

	local targets = boss._caveBasiliskPetrifiedTargets
	local count = targets and #targets or 0

	for i = count, 1, -1 do
		M.releaseCaveBasiliskPetrify(targets[i], false)
	end

	boss._caveBasiliskState = nil
	boss._bossSkillBusy = nil
	boss._bossSkillManualAnim = nil
end

local function basiliskOnBasicAttackHit(bf, boss, target)
	if not matchesCaveBasilisk(boss) or not bf or not target then
		return false
	end

	require("src.game.enemy_skills").cave_basilisk.bite(bf, boss, target)

	if (boss._caveBasiliskSweepIcdT or 0) > 0 then
		return false
	end

	local rng = (love and love.math and love.math.random) or math.random

	if SWEEP_CHANCE <= rng() then
		return false
	end

	boss._caveBasiliskSweepIcdT = SWEEP_COOLDOWN

	return sweepKnockback(bf, boss, target, SWEEP_FORCE, SWEEP_DURATION)
end

local function basiliskOnProjectileHit(boss, projectile, target)
	if not matchesCaveBasilisk(boss) or not projectile or not projectile.caveBasiliskPetrify then
		return false
	end

	return applyPetrify(boss, target)
end

-- 石化中的友军打其主人 (石化蜥) 时伤害提升
local function basiliskModifyDamageToAlly(unit, attacker, damage)
	local state = getPetrifiedState(unit)

	if state and attacker and attacker == state.owner and matchesCaveBasilisk(attacker) then
		return (tonumber(damage) or 0) * DAMAGE_TAKEN_MUL
	end

	return tonumber(damage) or 0
end

-- 石化蜥每次挨打计数; 某目标累计命中达上限则提前解除其石化
local function basiliskNotifyEnemyDamaged(boss, attacker, damage)
	if not matchesCaveBasilisk(boss) or (tonumber(damage) or 0) <= 0 then
		return false
	end

	boss._caveBasiliskDamageHits = (boss._caveBasiliskDamageHits or 0) + 1

	local targets = boss._caveBasiliskPetrifiedTargets
	local count = targets and #targets or 0

	for i = count, 1, -1 do
		local unit = targets[i]
		local state = getPetrifiedState(unit)
		local hits = state and boss._caveBasiliskDamageHits - (state.ownerHitsAtApply or 0) or 0

		if state and state.owner == boss and (state.hitLimit or PETRIFY_HIT_LIMIT) <= hits then
			M.releaseCaveBasiliskPetrify(unit, true)
		elseif not state or state.owner ~= boss then
			table.remove(targets, i)
		end
	end

	if targets and #targets == 0 then
		boss._caveBasiliskPetrifiedTargets = nil
	end

	return true
end

-- 起手喷吐: 锁定射程内最远的瞭望塔目标进入瞄准
local function startVomit(boss, bf)
	local target = farthestTargetInRange(boss, bf.allies, bf)

	if not target then
		return false
	end

	boss._venomMawState = {
		kind = "vomit_aim",
		t = 0,
		target = target
	}
	boss._venomMawBusy = true
	boss._venomMawManualAnim = true
	boss.shotPending = false
	boss.pendingTarget = nil
	boss._meleeLoop = false

	faceTowards(boss, target)
	setAnim(boss, "attack2", 1)

	return true
end

-- 起手投掷: 选目标; 已在攻击范围内直接瞄准, 否则先走过去
local function startThrow(boss, bf)
	local target = pickThrowTarget(boss, bf.allies, bf) or nearestWatchtowerTarget(boss, bf.allies)

	if not target then
		return false
	end

	local inRange = inAttackRange(boss, target, bf)

	boss._venomMawState = {
		t = 0,
		kind = inRange and "throw_aim" or "throw_approach",
		target = target
	}
	boss._venomMawBusy = true
	boss._venomMawManualAnim = inRange and true or nil
	boss.shotPending = false
	boss.pendingTarget = nil
	boss._meleeLoop = false

	faceTowards(boss, target)

	if inRange then
		setAnim(boss, "attack3", 1)
	elseif boss.anim and boss.anim.name ~= "walk" then
		boss.anim.name = "walk"
		boss.anim.frame = 1
		boss.anim.t = 0
	end

	return true
end

-- 从口部吐出一团酸液 (追加到 bf._venomMawGlobs, 由 updateWorld 推进)
local function spawnGlob(boss, bf, state)
	local target = state.target
	local targetX = (target and target.x) or state.targetX or boss.x or 0
	local targetY = (target and target.y) or state.targetY or boss.y or 0

	if target and bf and bf.entityGroundPoint then
		targetX, targetY = bf:entityGroundPoint(target)
	end

	local mouthX = (boss.x or 0) + ((boss.facing or -1) < 0 and -1 or 1) * (VOMIT_MOUTH_LOCAL_X - mouthAnchorOffset) * VOMIT_SPRITE_SCALE
	local mouthY = (boss.y or 0) + (VOMIT_MOUTH_LOCAL_Y - mouthAnchorOffset) * VOMIT_SPRITE_SCALE
	local dx = targetX - mouthX
	local dy = targetY - mouthY

	bf._venomMawGlobs = bf._venomMawGlobs or {}
	bf._venomMawGlobs[#bf._venomMawGlobs + 1] = {
		t = 0,
		owner = boss,
		target = target,
		startX = mouthX,
		startY = mouthY,
		targetX = targetX,
		targetY = targetY,
		x = mouthX,
		y = mouthY,
		dur = math.max(0.28, math.min(0.68, math.sqrt(dx * dx + dy * dy) / 250)),
		impactDamage = math.max(1, math.floor((boss.dmg or 0) * impactDamageRatio + 0.5)),
		poolDamage = math.max(1, math.floor((boss.dmg or 0) * poolDamageRatio + 0.5))
	}
end

-- 吞下目标: 记录原位, 标记吞噬并启动入口过渡
local function swallowTarget(boss, target)
	if not isAlive(target) then
		return false
	end

	if require("src.game.unit_abilities").dimensional_duel.separated(nil, boss, target) then
		return false
	end

	target._venomMawOriginalX = target.x
	target._venomMawOriginalY = target.y
	target._venomMawSwallowed = true

	require("src.game.combat").spitecap.onDebuff(target, nil, "_venomMawSwallowed")

	target._venomMawSwallowedBy = boss
	target._suppressAttack = true

	M.cancelStoneActions(target)

	target._suppressAttack = true
	target._venomMawTransition = {
		kind = "in",
		t = 0,
		dur = THROW_SWALLOW_TRANSITION,
		fromX = target.x or 0,
		fromY = target.y or 0
	}

	if target.anim then
		target.anim.name = "idle"
		target.anim.frame = 1
		target.anim.t = 0
	end

	boss._venomMawVictim = target

	return true
end

-- 把吞下的目标朝敌群聚类落点吐出去 (state 切到 throwing)
local function throwVictim(boss, bf, state)
	local victim = boss._venomMawVictim

	if not victim then
		return false
	end

	local landingX, landingY = clusterLandingPoint(boss, victim, bf.allies)

	if math.abs(landingX - (boss.x or 0)) > 0.05 then
		boss.facing = landingX - (boss.x or 0) >= 0 and 1 or -1
	end

	local frontX, frontY = frontPosition(boss)

	landingX, landingY = require("src.game.combat").magnet_boots.landing(victim, frontX, frontY, landingX, landingY)

	local dx = landingX - frontX
	local dy = landingY - frontY
	local distance = math.sqrt(dx * dx + dy * dy)
	local ratio = math.max(0, math.min(1, distance / THROW_FLIGHT_DISTANCE_FOR_MAX))
	local flightDuration = THROW_FLIGHT_DURATION + (THROW_FLIGHT_MAX_DURATION - THROW_FLIGHT_DURATION) * ratio

	state.kind = "throwing"
	state.t = 0
	state.nextChewFrameT = nil
	state.victim = victim
	state.startX = frontX
	state.startY = frontY
	state.landingX = landingX
	state.landingY = landingY
	state.flightDuration = flightDuration
	state.flightArc = THROW_FLIGHT_ARC + (THROW_FLIGHT_MAX_ARC - THROW_FLIGHT_ARC) * ratio
	state.flightDistance = distance
	victim.y = frontY
	victim.x = frontX
	victim._venomMawTransition = {
		kind = "out",
		t = 0,
		dur = flightDuration
	}

	setAnim(boss, "attack3", 5)

	return true
end

-- 生成落地扬尘粒子特效 (伪随机数由落点坐标播种, 保证可复现)
local function spawnLandingDustParticles(bf, unit, x, y, facingRef, depthY)
	if not bf or not unit then
		return false
	end

	local groundX = tonumber(x) or tonumber(unit.x) or 0
	local groundY = tonumber(y) or tonumber(unit.y) or 0

	if bf.entityGroundPoint then
		groundX, groundY = bf:entityGroundPoint(unit)
	end

	local asset = nil

	if unit.side == "enemy" and bf.getUnitAssetForEnemy then
		asset = bf:getUnitAssetForEnemy(unit)
	elseif bf.getUnitAssetForAlly then
		asset = bf:getUnitAssetForAlly(unit)
	end

	local sourceFrameH = math.max(1, tonumber(asset and asset.frameH or 32) or 32)
	local size32 = bf.ui and bf.ui.battle and tonumber(unit.side == "enemy" and bf.ui.battle.enemySize32 or bf.ui.battle.allySize32) or nil
	local pixelScale = size32 and size32 > 0 and size32 / math.max(1, tonumber(asset and asset.frameH or 32) or 32) or 2
	local contentW, centerOff = measureSprite(asset, unit)
	local unitWidthWorld = math.max(12, contentW * pixelScale)
	local centerOffWorld = centerOff * pixelScale
	local puffs = {}
	local puffCount = math.max(6, math.min(12, math.floor(contentW / 2.6)))
	local rngState = math.floor(x * 17 + y * 31 + (unit.rosterIndex or 1) * 101) % 100000 / 100000

	local function rand()
		rngState = (rngState * 9301 + 49297) % 233280

		return rngState / 233280
	end

	for i = 1, puffCount do
		local along = ((i - 0.5) / puffCount - 0.5) * contentW * 0.9
		local edge = math.abs(along) / math.max(1, contentW * 0.5)

		puffs[#puffs + 1] = {
			offsetY = 0,
			offsetX = along * pixelScale,
			vx = (along < 0 and -1 or 1) * (15 + (10 + 25 * edge) * rand()) * pixelScale,
			vy = -(6 + 12 * (1 - edge * 0.5) * rand()) * pixelScale,
			baseRadiusSrc = math.max(1.8, 2 + 1.2 * rand()),
			rxFactor = 1.3 + 0.3 * rand(),
			ryFactor = 0.8 + 0.2 * rand(),
			delay = edge * landingDustAnimSpeed + rand() * 0.02,
			lifespan = 0.48 + 0.14 * rand(),
			phase = rand() * 6.28
		}
	end

	bf.vfx = bf.vfx or {}
	bf.vfx[#bf.vfx + 1] = {
		kind = "venom_maw_landing",
		t = 0,
		sortAgainstUnitY = true,
		bossSkillVfx = "venom_maw",
		dur = 0.65,
		x = groundX + centerOffWorld,
		y = groundY,
		depthY = tonumber(depthY) or y,
		pixelScale = pixelScale,
		sourceFrameH = sourceFrameH,
		unitWidthWorld = unitWidthWorld,
		puffs = puffs,
		anim = {
			t = 0,
			frame = 1,
			loop = false,
			speed = landingDustAnimSpeed,
			frames = #landingFrames
		},
		facing = x - (tonumber(facingRef) or x) >= 0 and 1 or -1
	}

	return true
end

function M.spawnLandingDust(bf, unit, facingRef)
	if not bf or not unit then
		return false
	end

	local depthY = tonumber(unit.y) or 0
	local groundX = unit.x or 0
	local groundY = unit.y or 0

	if bf.entityGroundPoint then
		groundX, groundY = bf:entityGroundPoint(unit)
	end

	return spawnLandingDustParticles(bf, unit, groundX, groundY, facingRef, depthY)
end

-- 被吐出的目标落地: 本体伤害+眩晕, 溅射伤害, 扬尘
local function landThrownVictim(boss, bf, state, damageFn, fxFn)
	local victim = state.victim or boss._venomMawVictim

	if not victim then
		return
	end

	local landingX = state.landingX or victim.x or boss.x or 0
	local landingY = state.landingY or victim.y or boss.y or 0
	local splashEntries = {}
	local duel = require("src.game.unit_abilities").dimensional_duel
	local allies = bf.allies or {}

	for _, ally in ipairs(allies) do
		if isAlive(ally) and ally ~= victim and not duel.separated(bf, boss, ally) then
			local dx = (ally.x or 0) - landingX
			local dy = (ally.y or 0) - landingY
			local d2 = dx * dx + dy * dy

			if d2 <= THROW_SPLASH_RADIUS * THROW_SPLASH_RADIUS then
				splashEntries[#splashEntries + 1] = {
					unit = ally,
					d2 = d2
				}
			end
		end
	end

	table.sort(splashEntries, function (a, b)
		return a.d2 < b.d2
	end)

	releaseSwallowed(boss, victim, false)

	victim.y = landingY
	victim.x = landingX

	if isAlive(victim) then
		damageFn(victim, math.max(1, math.floor((boss.dmg or 0) * thrownDamageRatio + 0.5)), boss, {
			skillBig = true
		})

		if isAlive(victim) then
			victim.stunT = math.max(victim.stunT or 0, require("src.game.awakening").statusDuration(bf, victim, "stun", THROW_STUN_DURATION, boss))

			require("src.game.combat").spitecap.onDebuff(victim, nil, "stunT")
		end
	end

	local splashDamage = math.max(1, math.floor((boss.dmg or 0) * splashDamageRatio + 0.5))
	local maxSplash = THROW_SPLASH_MAX_TARGETS

	for i = 1, math.min(maxSplash, #splashEntries) do
		if isAlive(splashEntries[i].unit) then
			damageFn(splashEntries[i].unit, splashDamage, boss, {
				skillBig = true,
				area_damage = true
			})
		end
	end

	spawnLandingDustParticles(bf, victim, landingX, landingY, state.startX)

	boss._venomMawLastThrown = victim
end

-- 点 (dx, dy) 是否落在椭圆 (rx, ry) 内 (含小尺寸菱形退化与边界排除)
local function ellipseContains(dx, dy, rx, ry)
	local ax = math.abs(dx)
	local ay = math.abs(dy)

	if rx <= 1 and ry <= 1 then
		return ax + ay <= 1
	end

	local nx = dx / math.max(1, rx)
	local ny = dy / math.max(1, ry)

	if nx * nx + ny * ny > 1.05 then
		return false
	end

	if ax == rx and ay == ry then
		return false
	end

	return true
end

-- 酸液池椭圆范围内的目标 (按归一化距离排序)
local function ellipseTargets(pool, bf)
	local entries = {}
	local radiusX = POOL_RADIUS
	local radiusY = radiusX * (pool.yScale or POOL_Y_SCALE)
	local duel = require("src.game.unit_abilities").dimensional_duel
	local allies = bf and bf.allies or {}

	for _, ally in ipairs(allies) do
		if isAlive(ally) and (not pool.owner or not duel.separated(bf, pool.owner, ally)) then
			local gx = ally.x or 0
			local gy = ally.y or 0

			if bf.entityGroundPoint then
				gx, gy = bf:entityGroundPoint(ally)
			end

			local nx = (gx - (pool.x or 0)) / math.max(0.001, radiusX)
			local ny = (gy - (pool.y or 0)) / math.max(0.001, radiusY)
			local d2 = nx * nx + ny * ny

			if d2 <= 1 then
				entries[#entries + 1] = {
					unit = ally,
					d2 = d2
				}
			end
		end
	end

	table.sort(entries, function (a, b)
		return a.d2 < b.d2
	end)

	return entries
end

local function venomUpdate(bf, boss, dt, damageFn, fxFn, active)
	if not matchesVenomMaw(boss) or not boss.alive or boss.dying then
		return false
	end

	dt = math.max(0, tonumber(dt) or 0)

	local state = boss._venomMawState

	boss._venomMawClock = boss._venomMawClock or 0

	if active or (state and state.kind == "chewing") then
		boss._venomMawClock = boss._venomMawClock + dt
	end

	boss._venomMawNextVomit = boss._venomMawNextVomit or VOMIT_FIRST
	boss._venomMawNextThrow = boss._venomMawNextThrow or THROW_FIRST
	boss._venomMawThrowUses = boss._venomMawThrowUses or 0

	if state then
		boss._venomMawBusy = true
		boss._venomMawManualAnim = true
		boss._meleeLoop = false
		boss.shotPending = false
		boss.pendingTarget = nil

		if state.kind == "throw_approach" then
			local target = pickThrowTarget(boss, bf.allies, bf) or state.target

			if not isAlive(target) or require("src.game.unit_abilities").dimensional_duel.separated(bf, boss, target) then
				target = nearestWatchtowerTarget(boss, bf.allies)
			end

			state.target = target

			if not target then
				boss._venomMawState = nil
				boss._venomMawBusy = nil
				boss._venomMawManualAnim = nil

				setAnim(boss, "idle", 1)

				return true
			end

			faceTowards(boss, target)

			if inAttackRange(boss, target, bf) then
				state.kind = "throw_aim"
				state.t = 0
				boss._venomMawManualAnim = true

				setAnim(boss, "attack3", 1)

				return true
			end

			boss._venomMawManualAnim = nil

			if active then
				local dx = (target.x or 0) - (boss.x or 0)
				local dy = (target.y or 0) - (boss.y or 0)
				local dist = math.sqrt(dx * dx + dy * dy)

				if dist > 0.001 then
					local speed = math.max(0, tonumber(boss.speed or 18) or 18)

					if rawget(_G, "__slotStage4MarshMoveSpeed") then
						speed = __slotStage4MarshMoveSpeed(boss, speed)
					end

					local step = math.min(dist, speed * require("src.game.combat").slow_effects.movementMultiplier(boss) * math.min(dt, 0.016666666666666666))

					boss.x = (boss.x or 0) + dx / dist * step
					boss.y = (boss.y or 0) + dy / dist * step
				end

				if boss.anim and boss.anim.name ~= "walk" then
					boss.anim.name = "walk"
					boss.anim.frame = 1
					boss.anim.t = 0
				end
			end

			return true
		end

		if state.kind == "vomit_aim" then
			if active then
				state.t = state.t + dt
			end

			faceTowards(boss, state.target)

			if not active then
				boss._venomMawManualAnim = nil
			else
				setAnim(boss, "attack2", math.min(4, math.floor(state.t / VOMIT_AIM * 4) + 1))
			end

			if VOMIT_AIM <= state.t then
				spawnGlob(boss, bf, state)

				boss._venomMawState = nil
				boss._venomMawBusy = nil
				boss._venomMawManualAnim = nil

				setAnim(boss, "idle", 1)
			end

			return true
		end

		if state.kind == "throw_aim" then
			if not isAlive(state.target) or require("src.game.unit_abilities").dimensional_duel.separated(bf, boss, state.target) then
				state.target = pickThrowTarget(boss, bf.allies, bf) or nearestWatchtowerTarget(boss, bf.allies)
			end

			if not state.target then
				boss._venomMawState = nil
				boss._venomMawBusy = nil
				boss._venomMawManualAnim = nil

				setAnim(boss, "idle", 1)

				return true
			end

			if not inAttackRange(boss, state.target, bf) then
				state.kind = "throw_approach"
				state.t = 0
				boss._venomMawManualAnim = nil

				if boss.anim then
					boss.anim.name = "walk"
					boss.anim.frame = 1
					boss.anim.t = 0
				end

				return true
			end

			if active then
				state.t = state.t + dt
			end

			faceTowards(boss, state.target)

			if not active then
				boss._venomMawManualAnim = nil
			else
				setAnim(boss, "attack3", math.min(4, math.floor(state.t / THROW_AIM * 4) + 1))
			end

			if THROW_AIM <= state.t then
				if require("src.game.combat").wooden_watchtower.specialTarget(state.target, "devour") then
					boss._venomMawThrowUses = boss._venomMawThrowUses + 1
					boss._venomMawNextThrow = boss._venomMawNextThrow + THROW_COOLDOWN
					boss._venomMawManualAnim = nil
					boss._venomMawBusy = nil
					boss._venomMawState = nil

					setAnim(boss, "idle", 1)
				elseif swallowTarget(boss, state.target) then
					boss._venomMawThrowUses = boss._venomMawThrowUses + 1
					boss._venomMawNextThrow = boss._venomMawNextThrow + THROW_COOLDOWN
					state.kind = "swallowing"
					state.t = 0

					setAnim(boss, "attack3", 4)
				else
					boss._venomMawState = nil
					boss._venomMawBusy = nil
					boss._venomMawManualAnim = nil

					setAnim(boss, "idle", 1)
				end
			end

			return true
		end

		if state.kind == "swallowing" then
			local victim = boss._venomMawVictim

			if not boss._venomMawVictim or not victim._venomMawSwallowed then
				boss._venomMawState = nil
				boss._venomMawBusy = nil
				boss._venomMawManualAnim = nil

				setAnim(boss, "idle", 1)

				return true
			end

			state.t = state.t + dt

			local transition = victim._venomMawTransition
			local ratio = math.min(1, state.t / math.max(0.001, (transition and transition.dur) or THROW_SWALLOW_TRANSITION))
			local eased = smoothstep(ratio)
			local frontX, frontY = frontPosition(boss)
			local fromX = transition and transition.fromX or victim.x or frontX
			local fromY = transition and transition.fromY or victim.y or frontY

			victim.x = fromX + (frontX - fromX) * eased
			victim.y = fromY + (frontY - fromY) * eased - math.sin(ratio * math.pi) * 7

			if transition then
				transition.t = state.t
			end

			setAnim(boss, "attack3", 4)

			if ratio >= 1 then
				victim.y = frontY
				victim.x = frontX
				victim._venomMawTransition = nil
				state.kind = "chewing"
				state.t = 0
				state.chewFrame = 4
				state.nextChewFrameT = THROW_CHEW_FRAME_TIME
			end

			return true
		end

		if state.kind == "chewing" then
			local victim = boss._venomMawVictim

			if not boss._venomMawVictim or not victim._venomMawSwallowed then
				boss._venomMawState = nil
				boss._venomMawBusy = nil
				boss._venomMawManualAnim = nil

				setAnim(boss, "idle", 1)

				return true
			end

			local newT = state.t + dt
			local thrown = false
			local steps = 0

			if (state.nextChewFrameT or THROW_CHEW_FRAME_TIME) <= newT + 1e-07 then
				while (state.nextChewFrameT or THROW_CHEW_FRAME_TIME) <= newT + 1e-07 and steps < 32 do
					steps = steps + 1

					local frameT = state.nextChewFrameT or THROW_CHEW_FRAME_TIME

					state.chewFrame = (state.chewFrame or 4) % 5 + 1
					state.nextChewFrameT = frameT + THROW_CHEW_FRAME_TIME

					if CHEW_DURATION <= frameT and state.chewFrame == 5 then
						thrown = throwVictim(boss, bf, state)

						break
					end
				end
			end

			if not thrown and steps >= 32 and (state.nextChewFrameT or THROW_CHEW_FRAME_TIME) <= newT then
				state.t = CHEW_DURATION
				state.chewFrame = 4
				state.nextChewFrameT = CHEW_DURATION + THROW_CHEW_FRAME_TIME
			end

			if not thrown then
				state.t = math.max(state.t or 0, newT)

				if active then
					setAnim(boss, "attack3", state.chewFrame or 4)
				else
					boss._venomMawManualAnim = nil
				end
			end

			return true
		end

		if state.kind == "throwing" then
			local victim = state.victim or boss._venomMawVictim

			if (not state.victim and not boss._venomMawVictim) or not victim._venomMawSwallowed then
				boss._venomMawState = nil
				boss._venomMawBusy = nil
				boss._venomMawManualAnim = nil

				setAnim(boss, "idle", 1)

				return true
			end

			state.t = state.t + dt

			local progress = nil

			victim.x, victim.y, progress = M.fixedLandingFlightPosition(state.startX or victim.x or 0, state.startY or victim.y or 0, state.landingX or victim.x or 0, state.landingY or victim.y or 0, state.t, math.max(0.01, tonumber(state.flightDuration) or THROW_FLIGHT_DURATION), math.max(0, tonumber(state.flightArc) or THROW_FLIGHT_ARC))

			if victim._venomMawTransition then
				victim._venomMawTransition.t = state.t
			end

			if state.t < THROW_SPIT_RECOVERY then
				setAnim(boss, "attack3", 5)
			else
				setAnim(boss, "idle", 1)
			end

			if progress >= 1 then
				landThrownVictim(boss, bf, state, damageFn, fxFn)

				boss._venomMawState = nil
				boss._venomMawBusy = nil
				boss._venomMawManualAnim = nil

				setAnim(boss, "idle", 1)
			end

			return true
		end
	end

	if not active then
		boss._venomMawBusy = nil
		boss._venomMawManualAnim = nil

		return false
	end

	if boss._venomMawThrowUses < THROW_MAX_USES and boss._venomMawNextThrow <= boss._venomMawClock and startThrow(boss, bf) then
		return true
	end

	if boss._venomMawNextVomit <= boss._venomMawClock and startVomit(boss, bf) then
		boss._venomMawNextVomit = boss._venomMawNextVomit + VOMIT_COOLDOWN

		return true
	end

	return false
end

local function venomUpdateWorld(bf, dt, damageFn, fxFn)
	if not bf then
		return
	end

	dt = math.max(0, tonumber(dt) or 0)

	local allies = bf.allies or {}

	for _, ally in ipairs(allies) do
		if (ally._poisonVisualT or 0) > 0 then
			ally._poisonVisualT = math.max(0, ally._poisonVisualT - dt)
		end
	end

	for _, ally in ipairs(allies) do
		if ally._venomMawSwallowed and (not ally._venomMawSwallowedBy or not ally._venomMawSwallowedBy.alive or ally._venomMawSwallowedBy.dying) then
			releaseSwallowed(ally._venomMawSwallowedBy, ally, true)
		end
	end

	local globs = bf._venomMawGlobs or {}

	for i = #globs, 1, -1 do
		local glob = globs[i]

		glob.t = (glob.t or 0) + dt

		local progress = math.min(1, glob.t / math.max(0.001, glob.dur or 0.4))

		glob.x = glob.startX + (glob.targetX - glob.startX) * progress
		glob.y = glob.startY + (glob.targetY - glob.startY) * progress

		if progress >= 1 then
			local duel = require("src.game.unit_abilities").dimensional_duel

			if isAlive(glob.target) and (not glob.owner or not duel.separated(bf, glob.owner, glob.target)) then
				damageFn(glob.target, glob.impactDamage or 1, glob.owner, {
					skillBig = true
				})

				if isAlive(glob.target) then
					glob.target._poisonVisualT = math.max(glob.target._poisonVisualT or 0, poisonVisualBase + 0.1)
				end
			end

			bf._venomMawPools = bf._venomMawPools or {}
			bf._venomMawPools[#bf._venomMawPools + 1] = {
				age = 0,
				tickT = 0,
				justCreated = true,
				due = 0,
				x = glob.targetX,
				y = glob.targetY,
				owner = glob.owner,
				damage = glob.poolDamage or 1,
				yScale = POOL_Y_SCALE
			}

			addVenomImpact(bf, "pool", glob.targetX, glob.targetY, POOL_RADIUS)
			table.remove(globs, i)
		end
	end

	local pools = bf._venomMawPools or {}
	local maxDue = 0

	for _, pool in ipairs(pools) do
		local step = dt

		if pool.justCreated then
			pool.justCreated = nil
			step = 0
		end

		pool.age = (pool.age or 0) + step
		pool.tickT = (pool.tickT or 0) + step
		pool.due = math.floor(pool.tickT / poisonVisualBase)

		if pool.due > 0 then
			pool.tickT = pool.tickT - pool.due * poisonVisualBase

			if maxDue < pool.due then
				maxDue = pool.due
			end
		end
	end

	local tickCap = 8

	for tick = 1, math.min(maxDue, tickCap) do
		local damaged = {}

		for _, pool in ipairs(pools) do
			if tick <= (pool.due or 0) and (pool.age or 0) <= POOL_DURATION + dt then
				local hitCount = 0

				for _, entry in ipairs(ellipseTargets(pool, bf)) do
					if not damaged[entry.unit] then
						damaged[entry.unit] = true
						hitCount = hitCount + 1

						damageFn(entry.unit, pool.damage or 1, pool.owner, {
							poison = true,
							dot = true
						})

						if isAlive(entry.unit) then
							entry.unit._poisonVisualT = math.max(entry.unit._poisonVisualT or 0, poisonVisualBase + 0.1)
							entry.unit.poisonHitFlash = {
								t = 0,
								dur = 0.32
							}

							if _G.Render2 and _G.Render2.addPoisonTickEffect then
								local effectX = entry.unit.x
								local effectY = entry.unit.y

								if fxFn then
									effectX, effectY = fxFn(entry.unit)
								end

								_G.Render2.addPoisonTickEffect(effectX, effectY)
							end
						end

						if POOL_MAX_TARGETS <= hitCount then
							break
						end
					end
				end
			end
		end
	end

	for i = #pools, 1, -1 do
		pools[i].due = 0

		if POOL_DURATION <= (pools[i].age or 0) then
			table.remove(pools, i)
		end
	end

	local impacts = bf._venomMawImpacts or {}

	for i = #impacts, 1, -1 do
		local impact = impacts[i]

		impact.t = (impact.t or 0) + dt

		if impact.t >= (impact.dur or 0.4) then
			table.remove(impacts, i)
		end
	end
end

local function venomReleaseOnDeath(boss)
	if not boss then
		return
	end

	if boss._venomMawVictim then
		releaseSwallowed(boss, boss._venomMawVictim, true)
	end

	boss._venomMawState = nil
	boss._venomMawBusy = nil
	boss._venomMawManualAnim = nil
end

-- 吞噬/咀嚼期间本体减伤
local function venomModifyDamageToEnemy(unit, damage)
	local amount = math.max(0, tonumber(damage) or 0)

	if not unit or not unit.alive or unit.dying then
		return amount
	end

	local state = unit._venomMawState
	local victim = unit._venomMawVictim

	if state and (state.kind == "swallowing" or state.kind == "chewing") and victim and victim._venomMawSwallowedBy == unit then
		return amount * (1 - DEVOUR_DAMAGE_REDUCTION)
	end

	return amount
end

local function venomIsDepthVfx(vfx)
	return vfx and vfx.kind == "venom_maw_landing"
end

-- 落地扬尘的逐像素深度绘制: 把每团尘按椭圆逐行扫描成纯色矩形条
local function venomDrawDepthVfx(vfx, scaleArg)
	if not love or not love.graphics or not venomIsDepthVfx(vfx) then
		return false
	end

	local scaleRatio = (tonumber(scaleArg) and tonumber(scaleArg) > 0) and tonumber(scaleArg) / math.max(1, tonumber(vfx.sourceFrameH or 32) or 32) or math.max(0.5, tonumber(vfx.pixelScale or 2) or 2)
	local cell = math.max(1, math.floor(scaleRatio * 0.5 + 0.5))
	local originX = math.floor((vfx.x or 0) + 0.5)
	local originY = math.floor((vfx.y or 0) + 0.5)
	local t = tonumber(vfx.t or 0) or 0
	local puffs = vfx.puffs
	local prevBlend, prevBlendAlpha = love.graphics.getBlendMode()
	local prevR, prevG, prevB, prevA = love.graphics.getColor()

	love.graphics.setBlendMode("alpha")

	local dustColor = {
		0.92,
		0.89,
		0.83
	}

	if type(vfx.puffs) == "table" and #puffs > 0 then
		local cells = {}
		local minRow = 1000000
		local maxRow = -1000000

		for _, puff in ipairs(puffs) do
			local age = t - (puff.delay or 0)

			if age > 0 and age < (puff.lifespan or 0.55) then
				local progress = age / puff.lifespan
				local alpha = math.sin(progress * math.pi)^1.3 * 0.82
				local shrink = 1 - 0.42 * progress
				local phase = puff.phase or 0
				local vy = puff.vy or 0
				local cx = math.floor((originX + (puff.offsetX or 0) + (puff.vx or 0) * age * shrink + math.sin(age * 14 + phase) * 0.8 * cell) / cell + 0.5)
				local cy = math.floor((originY + (puff.offsetY or 0) + vy * age * shrink + math.cos(age * 11 + phase) * 0.6 * cell) / cell + 0.5)
				local radiusBase = (puff.baseRadiusSrc or 3) * scaleRatio / cell * (progress < 0.25 and (progress / 0.25)^0.65 or math.max(0.08, (1 - (progress - 0.25) / 0.75)^0.8))
				local rx = math.max(1, math.floor(radiusBase * (puff.rxFactor or 1.3) * (1 + math.sin(age * 9 + phase) * 0.12) + 0.5))
				local ry = math.max(1, math.floor(radiusBase * (puff.ryFactor or 0.8) * (1 + math.cos(age * 8 + phase) * 0.1) + 0.5))
				local top = cy - ry
				local bottom = cy + ry

				if top < minRow then
					minRow = top
				end

				if maxRow < bottom then
					maxRow = bottom
				end

				cells[#cells + 1] = {
					cx = cx,
					cy = cy,
					rx = rx,
					ry = ry,
					alpha = alpha
				}
			end
		end

		if #cells > 0 and minRow <= maxRow then
			for row = minRow, maxRow do
				local rowAlphas = {}
				local rowMin = 1000000
				local rowMax = -1000000

				for _, entry in ipairs(cells) do
					if math.abs(row - entry.cy) <= entry.ry then
						local entryRx = entry.rx
						local entryRy = entry.ry
						local rowDy = row - entry.cy

						for dx = -entryRx, entryRx do
							if ellipseContains(dx, rowDy, entryRx, entryRy) then
								local colX = entry.cx + dx

								if rowMin > colX then
									rowMin = colX
								end

								if rowMax < colX then
									rowMax = colX
								end

								if (rowAlphas[colX] or 0) < entry.alpha then
									rowAlphas[colX] = entry.alpha
								end
							end
						end
					end
				end

				if rowMin <= rowMax then
					local runStart = nil
					local runAlpha = 0

					for col = rowMin, rowMax + 1 do
						if rowAlphas[col] then
							local alphaQ = math.floor(rowAlphas[col] * 20 + 0.5) / 20

							if not runStart then
								runStart = col
								runAlpha = alphaQ
							elseif math.abs(alphaQ - runAlpha) > 0.06 then
								love.graphics.setColor(dustColor[1], dustColor[2], dustColor[3], runAlpha)
								love.graphics.rectangle("fill", runStart * cell, row * cell, (col - runStart) * cell, cell)

								runStart = col
								runAlpha = alphaQ
							end
						elseif runStart then
							love.graphics.setColor(dustColor[1], dustColor[2], dustColor[3], runAlpha)
							love.graphics.rectangle("fill", runStart * cell, row * cell, (col - runStart) * cell, cell)

							runStart = nil
						end
					end
				end
			end
		end
	else
		local frameRects = landingFrames[math.max(1, math.min(#landingFrames, math.floor(tonumber(vfx.anim and vfx.anim.frame or 1) or 1)))]
		local facingSign = (vfx.facing or 1) < 0 and -1 or 1

		for _, rect in ipairs(frameRects) do
			local color = landingPalette[rect[5]] or landingPalette[2]
			local rectX = rect[1]

			if facingSign < 0 then
				rectX = -rectX - rect[3]
			end

			love.graphics.setColor(color)

			local drawX = originX + math.floor(rectX * scaleRatio + 0.5)
			local drawY = originY + math.floor(rect[2] * scaleRatio + 0.5)

			love.graphics.rectangle("fill", drawX, drawY, math.max(1, originX + math.floor((rectX + rect[3]) * scaleRatio + 0.5) - drawX), math.max(1, originY + math.floor((rect[2] + rect[4]) * scaleRatio + 0.5) - drawY))
		end
	end

	love.graphics.setColor(prevR, prevG, prevB, prevA)
	love.graphics.setBlendMode(prevBlend, prevBlendAlpha)

	return true
end

-- 地面层绘制: 酸液池 (多边形+高光) 与池生成冲击波纹
local function venomDrawBehind(bf)
	if not love or not love.graphics or not bf then
		return
	end

	local pools = bf._venomMawPools or {}
	local impacts = bf._venomMawImpacts or {}
	local prevBlend, prevBlendAlpha = love.graphics.getBlendMode()

	love.graphics.setBlendMode("alpha")

	for _, pool in ipairs(pools) do
		local age = pool.age or 0
		local alpha = math.min(math.min(1, age / 0.18), math.min(1, math.max(0, POOL_DURATION - age) / 0.45))
		local wobble = 0.99 + math.sin(age * 3.2) * 0.01
		local radiusW = POOL_RADIUS * wobble
		local radiusH = POOL_RADIUS * (pool.yScale or POOL_Y_SCALE) * wobble
		local centerX = math.floor((pool.x or 0) + 0.5)
		local centerY = math.floor((pool.y or 0) + 0.5)
		local phase = (math.floor(pool.x or 0) + math.floor(pool.y or 0)) % 11 * 0.07
		local points = {}

		for i = 1, poolPolygonSegments do
			local ang = (i - 1) / poolPolygonSegments * math.pi * 2
			local wob = 1.07 + math.sin(ang * 3 + phase) * 0.035 + math.sin(ang * 7 - phase * 1.7) * 0.025

			points[#points + 1] = centerX + math.cos(ang) * radiusW * wob
			points[#points + 1] = centerY + math.sin(ang) * radiusH * wob
		end

		love.graphics.setColor(0.5254901960784314, 0.796078431372549, 0.27058823529411763, alpha)
		love.graphics.polygon("fill", unpack(points))
		love.graphics.setColor(0.3215686274509804, 0.5098039215686274, 0.24705882352941178, 0.72 * alpha)
		love.graphics.ellipse("fill", centerX - radiusW * 0.17, centerY + radiusH * 0.2, radiusW * 0.3, radiusH * 0.17)
		love.graphics.setColor(0.7098039215686275, 0.9294117647058824, 0.47058823529411764, 0.86 * alpha)
		love.graphics.ellipse("fill", centerX - radiusW * 0.2, centerY - radiusH * 0.25, radiusW * 0.16, radiusH * 0.075)
		love.graphics.ellipse("fill", centerX + radiusW * 0.13, centerY - radiusH * 0.13, radiusW * 0.075, radiusH * 0.055)

		local highlightG = 0.9294117647058824

		love.graphics.setColor(0.7098039215686275, highlightG, 0.47058823529411764, 0.9 * alpha)

		for j = 1, 3 do
			local sparkAng = age * (0.38 + j * 0.05) + j * 1.91 + phase
			local sparkSize = j == 2 and 3 or 2

			love.graphics.rectangle("fill", math.floor(centerX + math.cos(sparkAng) * radiusW * (0.2 + j * 0.13)), math.floor(centerY + math.sin(sparkAng) * radiusH * 0.58), sparkSize, sparkSize)
		end
	end

	for _, impact in ipairs(impacts) do
		if impact.kind == "pool" then
			local progress = math.min(1, (impact.t or 0) / math.max(0.001, impact.dur or 0.38))
			local radius = (impact.radius or POOL_RADIUS) * (0.25 + progress * 0.75)

			love.graphics.setColor(0.5254901960784314, 0.796078431372549, 0.27058823529411763, (1 - progress) * 0.72)

			for k = 1, 8 do
				local ang = k * math.pi * 0.25
				local dist = radius * (0.28 + k % 3 * 0.08)
				local size = k % 2 == 0 and 3 or 2

				love.graphics.rectangle("fill", math.floor((impact.x or 0) + math.cos(ang) * dist), math.floor((impact.y or 0) + math.sin(ang) * dist * POOL_Y_SCALE), size, size)
			end
		end
	end

	love.graphics.setBlendMode(prevBlend, prevBlendAlpha)
	love.graphics.setColor(1, 1, 1, 1)
end

-- 上层绘制: 飞行中的酸液团 (带拖尾)
local function venomDrawAbove(bf)
	if not love or not love.graphics or not bf then
		return
	end

	local prevBlend, prevBlendAlpha = love.graphics.getBlendMode()

	love.graphics.setBlendMode("alpha")

	local globs = bf._venomMawGlobs or {}

	for _, glob in ipairs(globs) do
		local progress = math.min(1, (glob.t or 0) / math.max(0.001, glob.dur or 0.4))

		local function globPosition(p)
			local clamped = math.max(0, math.min(1, p))

			return math.floor((glob.startX or 0) + ((glob.targetX or 0) - (glob.startX or 0)) * clamped + 0.5), math.floor((glob.startY or 0) + ((glob.targetY or 0) - (glob.startY or 0)) * clamped - math.sin(clamped * math.pi) * VOMIT_ARC_HEIGHT + 0.5)
		end

		for k = 3, 1, -1 do
			if progress - k * 0.035 >= 0 then
				local trailX, trailY = globPosition(progress - k * 0.035)
				local size = 2 + 3 - k

				love.graphics.setColor(0.5254901960784314, 0.796078431372549, 0.27058823529411763, 0.2 + (3 - k) * 0.16)
				love.graphics.rectangle("fill", trailX - math.floor(size / 2), trailY - math.floor(size / 2), size, size)
			end
		end

		local headX, headY = globPosition(progress)

		love.graphics.setColor(0.5254901960784314, 0.796078431372549, 0.27058823529411763, 1)
		love.graphics.rectangle("fill", headX - 4, headY - 3, 9, 7)
		love.graphics.rectangle("fill", headX - 2, headY - 4, 5, 9)
		love.graphics.setColor(0.73, 0.94, 0.42, 0.92)
		love.graphics.rectangle("fill", headX - 2, headY - 3, 3, 3)
	end

	love.graphics.setBlendMode(prevBlend, prevBlendAlpha)
	love.graphics.setColor(1, 1, 1, 1)
end

-- 单位战力: 优先取显式 power 字段, 否则走 power.combatPower
local function combatPowerOf(unit)
	if not unit then
		return 0
	end

	local explicit = tonumber(unit.power or unit._powerRaw or unit.fixedPower)

	if explicit and explicit > 0 then
		return explicit
	end

	return math.max(0, tonumber(power and power.combatPower and power.combatPower(unit)) or 0)
end

-- 魅惑目标: 未被魅惑/石化且战力最高者 (同战力取最近)
local function pickCharmTarget(piper, candidates)
	local best, bestPower, bestD2 = nil, nil, nil
	local duel = require("src.game.unit_abilities").dimensional_duel

	for _, candidate in ipairs(candidates or {}) do
		if isAlive(candidate) and not candidate._wastelandPiperCharm and not candidate._caveBasiliskPetrified and not duel.separated(nil, piper, candidate) then
			local candidatePower = combatPowerOf(candidate)
			local dx = (candidate.x or 0) - (piper.x or 0)
			local dy = (candidate.y or 0) - (piper.y or 0)
			local d2 = dx * dx + dy * dy

			if not best or bestPower < candidatePower or (candidatePower == bestPower and d2 < bestD2) then
				bestD2 = d2
				bestPower = candidatePower
				best = candidate
			end
		end
	end

	return best
end

local function hasCharmableTarget(candidates)
	for _, candidate in ipairs(candidates or {}) do
		if isAlive(candidate) and not candidate._wastelandPiperCharm and not candidate._caveBasiliskPetrified then
			return true
		end
	end

	return false
end

-- 时停中 (持有 timeless 印记者除外)
local function isTimeStopped(unit, bf)
	if not unit or (unit.timeStopT or 0) <= 0 then
		return false
	end

	local imprints = bf and bf.imprints or {}

	for _, imprint in pairs(imprints) do
		if imprint and imprint.id == "timeless" then
			return false
		end
	end

	return true
end

-- attack 动画帧数 (查不到资源时兜底 4)
local function attackFrameCount(bf, unit)
	local assets = bf and bf.assets
	local units = assets and assets.units
	local asset = units and (units[unit.skin or ""] or units[unit.kind or ""] or units[unit.sym or ""])
	local quads = asset and asset.quads and asset.quads.attack

	return math.max(1, tonumber(quads and #quads) or 4)
end

-- 解除魅惑: 清状态并让目标重新索敌
function M.releaseWastelandPiperCharm(unit)
	if not unit then
		return false
	end

	if not unit._wastelandPiperCharm then
		return false
	end

	local owner = unit._wastelandPiperCharm.owner

	unit._wastelandPiperCharm = nil
	unit._wastelandPiperCharmAttack = nil
	unit.target = nil
	unit.pendingTarget = nil
	unit.shotPending = false
	unit._meleeLoop = false
	unit._casting = false
	unit._forceRetarget = true

	if not unit._caveBasiliskPetrified and not unit._marshDriveAir then
		unit._suppressAttack = nil
	end

	if owner and owner._wastelandPiperCharmedTarget == unit then
		owner._wastelandPiperCharmedTarget = nil
	end

	if unit.alive and not unit.dying then
		setAnim(unit, "idle", 1)
	end

	return true
end

-- 对目标施加魅惑
local function applyCharm(piper, target)
	if not isAlive(piper) or not isAlive(target) then
		return false
	end

	if require("src.game.unit_abilities").dimensional_duel.separated(nil, piper, target) then
		return false
	end

	if piper._wastelandPiperCharmedTarget then
		M.releaseWastelandPiperCharm(piper._wastelandPiperCharmedTarget)
	end

	M.cancelStoneActions(target)

	target._wastelandPiperCharm = {
		t = 0,
		cooldown = 0,
		owner = piper,
		duration = math.max(0.1, tonumber(piper.piperCharmDur) or CHARM_DURATION)
	}
	target._suppressAttack = true
	piper._wastelandPiperCharmedTarget = target

	require("src.game.combat").spitecap.onDebuff(target, nil, "_wastelandPiperCharm")

	setAnim(target, "idle", 1)
	require("src.game.combat").piper_mask.guard(target)

	return true
end

-- 起手吹奏: 有可魅惑目标才进入 melody 状态
local function startMelody(piper, bf)
	if not hasCharmableTarget(bf and bf.allies) then
		return false
	end

	M.cancelStoneActions(piper)

	piper._wastelandPiperState = {
		kind = "melody",
		t = 0
	}
	piper._bossSkillBusy = true
	piper._bossSkillManualAnim = true

	setAnim(piper, "attack2", 1)

	return true
end

-- 是否被硬控 (眩晕/恐惧/束缚/击飞)
local function isCrowdControlled(unit)
	return unit and ((unit.stunT or 0) > 0 or (unit.fearT or 0) > 0 or (unit.bindingT or 0) > 0 or unit._kb ~= nil)
end

local function piperUpdate(bf, boss, dt, damageFn, fxFn, active)
	if not matchesWastelandPiper(boss) or not boss.alive or boss.dying then
		return false
	end

	dt = math.max(0, tonumber(dt) or 0)
	boss._wastelandPiperClock = boss._wastelandPiperClock or 0
	boss._wastelandPiperNextMelody = boss._wastelandPiperNextMelody or math.max(0.1, tonumber(boss.piperMelodyFirstDelay) or MELODY_FIRST)

	local state = boss._wastelandPiperState

	if active then
		boss._wastelandPiperClock = boss._wastelandPiperClock + dt
	end

	if boss._wastelandPiperRecovery then
		boss._wastelandPiperRecovery = nil
		boss._bossSkillBusy = nil
		boss._bossSkillManualAnim = nil

		return false
	end

	if state then
		boss._bossSkillBusy = true
		boss._bossSkillManualAnim = true

		M.cancelStoneActions(boss)

		if isCrowdControlled(boss) then
			boss._wastelandPiperState = nil
			boss._bossSkillBusy = nil
			boss._bossSkillManualAnim = nil

			setAnim(boss, "idle", 1)

			return false
		end

		if not hasCharmableTarget(bf and bf.allies) then
			boss._wastelandPiperState = nil
			boss._bossSkillBusy = nil
			boss._bossSkillManualAnim = nil

			setAnim(boss, "idle", 1)

			return false
		end

		if active then
			state.t = (state.t or 0) + dt

			local castDur = math.max(0.1, tonumber(boss.piperMelodyCastDur) or MELODY_CAST)

			setAnim(boss, "attack2", math.min(6, math.max(1, math.floor(math.pow(math.max(0, math.min(1, state.t / castDur)), MELODY_ANIM_EASE) * 6) + 1)))

			if castDur <= state.t then
				local charmTarget = pickCharmTarget(boss, bf and bf.allies)

				if charmTarget then
					applyCharm(boss, charmTarget)
				end

				boss._wastelandPiperState = nil
				boss._wastelandPiperRecovery = true
				boss._bossSkillBusy = true
				boss._bossSkillManualAnim = nil

				setAnim(boss, "idle", 1)
			end
		end

		return true
	end

	boss._bossSkillBusy = nil
	boss._bossSkillManualAnim = nil

	if active and boss._wastelandPiperNextMelody <= boss._wastelandPiperClock and startMelody(boss, bf) then
		boss._wastelandPiperNextMelody = boss._wastelandPiperClock + math.max(0.1, tonumber(boss.piperMelodyCd) or MELODY_COOLDOWN)

		return true
	end

	return false
end

-- 最近的敌方目标 (椭圆距离), 返回目标与距离
local function nearestEnemyTarget(unit, candidates, bfCtx)
	local best, bestD2 = nil, nil
	local duel = require("src.game.unit_abilities").dimensional_duel

	for _, candidate in ipairs(candidates or {}) do
		if candidate ~= unit and isAlive(candidate) and not duel.separated(bfCtx, unit, candidate) then
			local d2 = ellipseDist2(unit, candidate, bfCtx)

			if not bestD2 or d2 < bestD2 then
				bestD2 = d2
				best = candidate
			end
		end
	end

	return best, bestD2 and math.sqrt(bestD2) or math.huge
end

-- 推进所有魅惑单位: 让其攻击自己的友军
local function piperUpdateWorld(bf, dt, damageFn)
	if not bf then
		return
	end

	dt = math.max(0, tonumber(dt) or 0)

	local allies = bf.allies or {}

	for _, unit in ipairs(allies) do
		if unit._wastelandPiperCharm then
			local charm = unit._wastelandPiperCharm
			local owner = charm.owner

			if not isAlive(unit) or not matchesWastelandPiper(owner) or not owner.alive or owner.dying or unit._venomMawSwallowed then
				M.releaseWastelandPiperCharm(unit)
			elseif not isTimeStopped(unit, bf) then
				charm.t = (charm.t or 0) + dt
				unit._suppressAttack = true

				if (charm.duration or CHARM_DURATION) > charm.t then
					charm.cooldown = math.max(0, (charm.cooldown or 0) - dt)

					local attack = charm.attack

					if attack and (not isAlive(attack.target) or require("src.game.unit_abilities").dimensional_duel.separated(bf, unit, attack.target)) then
						charm.attack = nil
						attack = nil

						setAnimIfChanged(unit, "idle", 1)
					end

					if not attack then
						local target, dist = nearestEnemyTarget(unit, bf.allies, bf)

						if not target then
							setAnim(unit, "idle")
						else
							faceTowards(unit, target)

							local reach = math.max(1, tonumber(unit.distance) or 50)

							if dist <= reach and charm.cooldown <= 0 then
								local period = tonumber(unit.atkPeriod)

								if not period or period <= 0 then
									period = math.max(1, tonumber(unit.atkTicks) or 60) / 60
								end

								charm.cooldown = math.max(0.1, period)
								charm.attack = {
									hit = false,
									t = 0,
									target = target,
									duration = math.max(0.24, math.min(0.45, period * 0.6)),
									frameCount = attackFrameCount(bf, unit)
								}

								setAnimIfChanged(unit, "attack", 1)
							elseif reach < dist then
								local dx = (target.x or 0) - (unit.x or 0)
								local dy = (target.y or 0) - (unit.y or 0)
								local distLen = math.sqrt(dx * dx + dy * dy)

								if distLen > 0.001 then
									local step = math.min(distLen, math.max(0, tonumber(unit.speed) or 30) * math.min(dt, 0.03333333333333333))

									unit.x = (unit.x or 0) + dx / distLen * step
									unit.y = (unit.y or 0) + dy / distLen * step
								end

								setAnim(unit, "walk")
							else
								setAnim(unit, "idle")
							end
						end
					else
						attack.t = (attack.t or 0) + dt

						faceTowards(unit, attack.target)

						local frames = attack.frameCount or 4
						local attackDur = attack.duration or 0.45

						setAnimIfChanged(unit, "attack", math.min(frames, math.max(1, math.floor(attack.t / (attack.duration or 0.45) * frames) + 1)))

						if not attack.hit and attack.t >= attackDur * 0.55 then
							attack.hit = true

							if isAlive(attack.target) and type(damageFn) == "function" then
								damageFn(attack.target, math.max(0, math.floor((tonumber(unit.dmg) or 0) + 0.5)), unit, {
									basicAttack = true,
									wastelandPiperCharm = true
								})
							end
						end

						if attackDur <= attack.t then
							charm.attack = nil

							setAnimIfChanged(unit, "idle", 1)
						end
					end
				else
					M.releaseWastelandPiperCharm(unit)
				end
			end
		end
	end
end

local function piperReleaseOnDeath(boss)
	if not boss then
		return
	end

	if boss._wastelandPiperCharmedTarget then
		M.releaseWastelandPiperCharm(boss._wastelandPiperCharmedTarget)
	end

	boss._wastelandPiperState = nil
	boss._wastelandPiperRecovery = nil
	boss._bossSkillBusy = nil
	boss._bossSkillManualAnim = nil
end

-- 用矩形拼出的音符图形
local function drawMusicNote(x, y, r, g, b, a, fade)
	love.graphics.setColor(r, g, b, a * fade)
	love.graphics.rectangle("fill", math.floor(x), math.floor(y), 3, 3)
	love.graphics.rectangle("fill", math.floor(x + 2), math.floor(y - 7), 2, 9)
	love.graphics.rectangle("fill", math.floor(x + 4), math.floor(y - 7), 4, 2)
end

-- 吹奏者头顶与被魅惑者头顶的音符
local function piperDrawAbove(bf)
	if not love or not love.graphics or not bf then
		return
	end

	local prevR, prevG, prevB, prevA = love.graphics.getColor()
	local pulse = 0.65 + 0.35 * math.sin((love.timer and love.timer.getTime and love.timer.getTime() or 0) * 8)
	local enemies = bf.enemies or {}

	for _, enemy in ipairs(enemies) do
		if enemy.alive and not enemy.dying and enemy._wastelandPiperState then
			drawMusicNote((enemy.x or 0) - 10, (enemy.y or 0) - 40, 0.93, 0.76, 0.32, 0.95, pulse)
			drawMusicNote((enemy.x or 0) + 7, (enemy.y or 0) - 48, 1, 0.88, 0.45, 0.82, pulse)
		end
	end

	local allies = bf.allies or {}

	for _, ally in ipairs(allies) do
		if ally.alive and not ally.dying and ally._wastelandPiperCharm then
			drawMusicNote((ally.x or 0) - 2, (ally.y or 0) - 30, 0.78, 0.42, 0.93, 0.92, pulse)
		end
	end

	love.graphics.setColor(prevR, prevG, prevB, prevA)
end

local handlers = {}
local handlerOrder = {}

function M.register(id, handler)
	assert(type(id) == "string" and id ~= "", "boss skill id is required")
	assert(type(handler) == "table" and type(handler.matches) == "function", "boss skill handler requires a matches function")

	if not handlers[id] then
		handlerOrder[#handlerOrder + 1] = id
	end

	handlers[id] = handler
end

function M.getHandler(unit, id)
	if id then
		local handler = handlers[id]

		if handler and handler.matches(unit) then
			return handler, id
		end

		return nil
	end

	for _, handlerId in ipairs(handlerOrder) do
		local handler = handlers[handlerId]

		if handler and handler.matches(unit) then
			return handler, handlerId
		end
	end

	return nil
end

function M.matches(unit, id)
	return M.getHandler(unit, id) ~= nil
end

local castingFields = {
	"_casting",
	"_bossSkillBusy",
	"_venomMawBusy",
	"_venomMawState",
	"_caveBasiliskState",
	"_wastelandPiperState",
	"_cosmicPressureState",
	"_starJudgeScaleState",
	"_twinStarBarrierPosing",
	"_demonLordDominionAnimating",
	"_bloodMoonSlashCasting",
	"_bloodtailStingCasting",
	"_dragonkinBoilingCasting",
	"_spineCarapaceCasting",
	"_razorscaleRainCasting",
	"_razorscaleRainActive",
	"_archRageCasting",
	"_beholderGazePending",
	"_summonPending",
	"_howlPending"
}

function M.isCasting(unit)
	if not unit then
		return false
	end

	for _, field in ipairs(castingFields) do
		if unit[field] then
			return true
		end
	end

	local skill = unit.skill

	return unit.skill ~= nil and (skill.state == "casting" or skill.state == "precast" or skill.state == "active" or skill.active == true)
end

function M.getConstants(id)
	local handler = handlers[id]

	return handler and handler.constants or nil
end

M.register("venom_maw", {
	matches = matchesVenomMaw,
	update = venomUpdate,
	updateWorld = venomUpdateWorld,
	releaseOnDeath = venomReleaseOnDeath,
	isDepthVfx = venomIsDepthVfx,
	drawDepthVfx = venomDrawDepthVfx,
	drawBehind = venomDrawBehind,
	drawAbove = venomDrawAbove,
	modifyDamageToEnemy = venomModifyDamageToEnemy,
	constants = {
		VOMIT_FIRST = 3,
		VOMIT_COOLDOWN = 6,
		VOMIT_AIM = 0.6,
		VOMIT_TARGET_RANGE = 130,
		VOMIT_MOUTH_LOCAL_X = 28,
		VOMIT_MOUTH_LOCAL_Y = 27,
		VOMIT_SPRITE_SCALE = 2,
		VOMIT_ARC_HEIGHT = 14,
		POOL_DURATION = 4,
		POOL_RADIUS = 42,
		POOL_Y_SCALE = 0.4,
		POOL_MAX_TARGETS = 3,
		THROW_FIRST = 7,
		THROW_COOLDOWN = 11,
		THROW_MAX_USES = 2,
		THROW_AIM = 0.6,
		CHEW_DURATION = 2,
		THROW_SPLASH_RADIUS = 55,
		THROW_SPLASH_MAX_TARGETS = 2,
		THROW_STUN_DURATION = 1,
		THROW_SPIT_RECOVERY = 0.24,
		THROW_CHEW_FRAME_TIME = 0.1,
		THROW_SWALLOW_TRANSITION = 0.28,
		DEVOUR_DAMAGE_REDUCTION = 0.35,
		THROW_FLIGHT_DURATION = 0.55,
		THROW_FLIGHT_MAX_DURATION = 0.95,
		THROW_FLIGHT_ARC = 34,
		THROW_FLIGHT_MAX_ARC = 72,
		THROW_FLIGHT_DISTANCE_FOR_MAX = 260,
		THROW_NEAR_DISTANCE_TOLERANCE = 10
	}
})

M.register("cave_basilisk", {
	matches = matchesCaveBasilisk,
	update = basiliskUpdate,
	updateWorld = basiliskUpdateWorld,
	releaseOnDeath = basiliskReleaseOnDeath,
	onBasicAttackHit = basiliskOnBasicAttackHit,
	onProjectileHit = basiliskOnProjectileHit,
	modifyDamageToAlly = basiliskModifyDamageToAlly,
	notifyEnemyDamaged = basiliskNotifyEnemyDamaged,
	constants = {
		GAZE_FIRST = 4,
		GAZE_COOLDOWN = 8,
		GAZE_CAST = 1.08,
		GAZE_RECOVERY = 0.14,
		GAZE_RANGE = 140,
		GAZE_RELEASE_FRAME = 7,
		GAZE_PROJECTILE_SPEED = 300,
		GAZE_PROJECTILE_THICKNESS = 3.8,
		MUZZLE_R = 35,
		MUZZLE_G = 33,
		MUZZLE_B = 32,
		MUZZLE_FALLBACK_X = 32.5,
		MUZZLE_FALLBACK_Y = 24,
		PROJECTILE_COLOR = {
			0.4627450980392157,
			0.3176470588235294,
			0.5137254901960784,
			1
		},
		PROJECTILE_OUTER_COLOR = {
			0.3176470588235294,
			0.20392156862745098,
			0.3568627450980392,
			1
		},
		PETRIFY_DURATION = 10,
		PETRIFY_HIT_LIMIT = 10,
		PETRIFY_IMMUNITY = 3,
		PETRIFY_RISE_DURATION = 1,
		DAMAGE_TAKEN_MUL = 1.2,
		SWEEP_CHANCE = 0.2,
		SWEEP_COOLDOWN = 3,
		SWEEP_RADIUS = 55,
		SWEEP_MAX_EXTRA = 2,
		SWEEP_FORCE = 180,
		SWEEP_DURATION = 0.3,
		PRE_GAZE_ATTACK_DURATION = 0.6,
		PRE_GAZE_HIT_FRAME = 5,
		PRE_GAZE_FORCE = 280,
		PRE_GAZE_KB_DURATION = 0.35
	}
})

M.register("wasteland_piper", {
	matches = matchesWastelandPiper,
	update = piperUpdate,
	updateWorld = piperUpdateWorld,
	releaseOnDeath = piperReleaseOnDeath,
	drawAbove = piperDrawAbove,
	constants = {
		MELODY_FIRST = 5,
		MELODY_COOLDOWN = 12,
		MELODY_CAST = 1,
		CHARM_DURATION = 3,
		MELODY_ANIM_EASE = 1.22
	}
})

M.register("succubus", require("src.game.enemy_skills").succubus)
M.register("clawed_demon", require("src.game.enemy_skills").clawed_demon)
M.register("high_demon", require("src.game.enemy_skills").high_demon)
M.register("hell_warden", require("src.game.enemy_skills").hell_warden)
M.register("demon_lord", require("src.game.enemy_skills").demon_lord)
M.register("skeleton_dragon", require("src.game.enemy_skills").skeleton_dragon)
M.register("doom_dragon", require("src.game.enemy_skills").doom_dragon)
M.register("dark_lord", require("src.game.enemy_skills").dark_lord)
M.register("space_assassin", require("src.game.enemy_skills").space_assassin)
M.register("space_guardian", require("src.game.enemy_skills").space_guardian)
M.register("space_hunter", require("src.game.enemy_skills").space_hunter)
M.register("space_knight", require("src.game.enemy_skills").space_knight)
M.register("space_cavalry", require("src.game.enemy_skills").space_cavalry)
M.register("space_wizard", require("src.game.enemy_skills").space_wizard)
M.register("crescent_raider", require("src.game.enemy_skills").crescent_raider)
M.register("crystal_guard", require("src.game.enemy_skills").crystal_guard)
M.register("starlight_paladin", require("src.game.enemy_skills").starlight_paladin)
M.register("star_priestess", require("src.game.enemy_skills").star_priestess)
M.register("twin_star_barrier", require("src.game.enemy_skills").twin_star_lords)
M.register("star_judge", require("src.game.enemy_skills").star_judge)
M.register("cosmic_sovereign", require("src.game.enemy_skills").cosmic_sovereign)

-- 推进单个 boss 的技能状态机 (dt 夹紧到 [0, 0.2], 石化中直接跳过)
function M.updateBoss(bf, boss, dt, damageFn, fxFn, active)
	if getPetrifiedState(boss) then
		return false
	end

	dt = tonumber(dt) or 0

	if dt ~= dt or dt == math.huge or dt == -math.huge then
		dt = 0
	end

	dt = math.max(0, math.min(0.2, dt))

	local handler = M.getHandler(boss)

	if not handler or not handler.update then
		return false
	end

	local result = handler.update(bf, boss, dt, damageFn, fxFn, active and not boss._condemningSealT)

	require("src.game.combat").retaliation_sigil.observeEnemy(bf, boss)

	return result
end

-- 按注册顺序推进所有 handler 的世界逻辑
function M.updateWorld(bf, dt, damageFn, fxFn, extra)
	dt = tonumber(dt) or 0

	if dt ~= dt or dt == math.huge or dt == -math.huge then
		dt = 0
	end

	dt = math.max(0, math.min(0.2, dt))

	for _, handlerId in ipairs(handlerOrder) do
		local handler = handlers[handlerId]

		if handler.updateWorld then
			handler.updateWorld(bf, dt, damageFn, fxFn, extra)
		end
	end
end

function M.releaseOnDeath(unit)
	local handler = M.getHandler(unit)

	if handler and handler.releaseOnDeath then
		handler.releaseOnDeath(unit)
	end
end

function M.notifyEnemyDeath(bf, unit)
	local any = false

	for _, handlerId in ipairs(handlerOrder) do
		local handler = handlers[handlerId]

		if handler.onEnemyDeath and handler.onEnemyDeath(bf, unit) then
			any = true
		end
	end

	return any
end

function M.onBasicAttackHit(bf, boss, target)
	local handler = M.getHandler(boss)

	if not handler or not handler.onBasicAttackHit then
		return false
	end

	return handler.onBasicAttackHit(bf, boss, target)
end

function M.afterBasicAttackHit(bf, boss, target, extra)
	local handler = M.getHandler(boss)

	if not handler or not handler.afterBasicAttackHit then
		return false
	end

	return handler.afterBasicAttackHit(bf, boss, target, extra)
end

function M.onProjectileHit(owner, projectile, target)
	local handler = M.getHandler(owner)

	if not handler or not handler.onProjectileHit then
		return false
	end

	return handler.onProjectileHit(owner, projectile, target)
end

-- 对石化友军的伤害修正 (按其石化状态的主人分发)
function M.modifyDamageToAlly(unit, attacker, damage)
	local state = getPetrifiedState(unit)
	local owner = state and state.owner

	if owner then
		local handler = M.getHandler(owner)

		if handler and handler.modifyDamageToAlly then
			return handler.modifyDamageToAlly(unit, attacker, damage)
		end
	end

	return tonumber(damage) or 0
end

-- 对敌伤害修正: 先过本体 handler, 再过所有全局修正
function M.modifyDamageToEnemy(unit, attacker, damage, opts)
	unit = unit and (unit._soulBody or unit)

	if unit then
		local handler = M.getHandler(unit)

		if handler and handler.modifyDamageToEnemy then
			damage = handler.modifyDamageToEnemy(unit, damage, attacker, opts)
		end
	end

	damage = tonumber(damage) or 0

	for _, handlerId in ipairs(handlerOrder) do
		local handler = handlers[handlerId]

		if handler.modifyDamageToEnemyGlobal then
			damage = handler.modifyDamageToEnemyGlobal(unit, damage, attacker)
		end
	end

	return tonumber(damage) or 0
end

function M.consumeAllyBasicAttack(ally, arg)
	local soul = ally and ally._skeletonDragonSoulBackflow
	local owner = soul and soul.owner

	if not owner then
		return false
	end

	local handler = M.getHandler(owner)

	if not handler or not handler.consumeAllyBasicAttack then
		return false
	end

	return handler.consumeAllyBasicAttack(ally, arg) == true
end

function M.consumeVfxDamage(bf, vfx, amount)
	local owner = vfx and vfx.owner

	if not owner then
		return false
	end

	local handler = M.getHandler(owner)

	if not handler or not handler.consumeEffectDamage then
		return false
	end

	return handler.consumeEffectDamage(bf, vfx, amount) == true
end

function M.blocksDamageToEnemy(bf, unit, attacker, damage)
	unit = unit and (unit._soulBody or unit)

	if unit then
		local handler = M.getHandler(unit)

		if handler and handler.blocksDamageToEnemy and handler.blocksDamageToEnemy(bf, unit, attacker, damage) == true then
			return true
		end
	end

	for _, handlerId in ipairs(handlerOrder) do
		local handler = handlers[handlerId]

		if handler.blocksDamageToEnemyGlobal and handler.blocksDamageToEnemyGlobal(bf, unit, attacker, damage) == true then
			return true
		end
	end

	return false
end

function M.retainsAllyTarget(bf, ally, boss)
	if not boss then
		return false
	end

	local handler = M.getHandler(boss)

	if not handler or not handler.retainsAllyTarget then
		return false
	end

	return handler.retainsAllyTarget(bf, boss, ally) == true
end

function M.notifyEnemyDamaged(unit, attacker, damage)
	unit = unit and (unit._soulBody or unit)

	if not unit then
		return false
	end

	local handler = M.getHandler(unit)

	if not handler or not handler.notifyEnemyDamaged then
		return false
	end

	return handler.notifyEnemyDamaged(unit, attacker, damage)
end

function M.notifyAllyDamaged(unit, attacker, damage)
	local state = getPetrifiedState(unit)
	local owner = state and state.owner

	if not owner then
		return false
	end

	local handler = M.getHandler(owner)

	if not handler or not handler.notifyAllyDamaged then
		return false
	end

	return handler.notifyAllyDamaged(unit, attacker, damage)
end

function M.drawBehind(bf)
	for _, handlerId in ipairs(handlerOrder) do
		local handler = handlers[handlerId]

		if handler.drawBehind then
			handler.drawBehind(bf)
		end
	end
end

function M.drawAbove(bf)
	for _, handlerId in ipairs(handlerOrder) do
		local handler = handlers[handlerId]

		if handler.drawAbove then
			handler.drawAbove(bf)
		end
	end
end

function M.isDepthVfx(vfx)
	if not vfx then
		return false
	end

	if vfx.bossSkillVfx then
		local handler = handlers[vfx.bossSkillVfx]

		return handler and handler.isDepthVfx and handler.isDepthVfx(vfx) or false
	end

	for _, handlerId in ipairs(handlerOrder) do
		local handler = handlers[handlerId]

		if handler.isDepthVfx and handler.isDepthVfx(vfx) then
			return true
		end
	end

	return false
end

function M.drawDepthVfx(vfx, scale)
	if not vfx then
		return false
	end

	if vfx.bossSkillVfx then
		local handler = handlers[vfx.bossSkillVfx]

		if handler and handler.isDepthVfx and handler.isDepthVfx(vfx) and handler.drawDepthVfx then
			return handler.drawDepthVfx(vfx, scale)
		end

		return false
	end

	for _, handlerId in ipairs(handlerOrder) do
		local handler = handlers[handlerId]

		if handler.isDepthVfx and handler.isDepthVfx(vfx) and handler.drawDepthVfx then
			return handler.drawDepthVfx(vfx, scale)
		end
	end

	return false
end

return M
