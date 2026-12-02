-- src/game/item.lua
-- Item (relic) definitions and shop/offer logic for Slotbound: the full
-- item catalogue with per-level effect descriptions, rarity weights per
-- wave band, gear-level bonuses, edition/stage availability checks and
-- the basic-training bonus aggregation.
-- Reconstructed from stripped LuaJIT 2.1 bytecode; the disassembly listing
-- was treated as ground truth over the automatic decompiler draft.

if jit then
	jit.off(true, true)
end

local assets = require("src.data.assets")

local M = {}

local RARITIES = {
	C = { label = "COMMON", color = { 1, 1, 1, 1 } },
	U = { label = "UNCOMMON", color = { 0.55, 0.9, 0.55, 1 } },
	R = { label = "RARE", color = { 0.55, 0.65, 0.95, 1 } },
	L = { label = "LEGEND", color = { 0.95, 0.65, 0.25, 1 } },
}

local TYPE_LABELS = {
	BATTLE = { en = "BATTLE", ko = "전투" },
	TRAINING = { en = "TRAINING", ko = "훈련" },
}

-- Loaded-icon caches, keyed by icon path; false marks a known miss.
local iconCache = {}
local iconDataCache = {}

local items = {
	{
		price = 2,
		rarity = "C",
		iconH = 32,
		name = "굳센 주먹 (Sturdy Fist)",
		key = "SturdyFist",
		iconW = 32,
		id = "01",
		icon = "src/sprites/icons/relics icon/item icons/01 Sturdy Fist.png",
		type = "BATTLE",
		maxLevel = 3,
		effect = "모든 아군의 기본 공격 피해가 6% 증가합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"기본 공격",
			"범용 보강"
		},
		basicAttackDamageBonus = {
			0.06,
			0.09,
			0.12
		},
		gearLevel = {
			basicAttackDamageBonus = 0.15
		},
		getEffectDescription = function (self, level)
			level = level or 1
			vals = self.basicAttackDamageBonus or {
				0.06,
				0.09,
				0.12
			}

			return string.format("모든 아군의 기본 공격 피해가 %d%% 증가합니다. (Lv.%d)", math.floor((vals[math.max(1, math.min(level, #vals))] or vals[#vals] or 0) * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 2,
		rarity = "C",
		name = "튼튼한 방패 (Sturdy Shield)",
		iconH = 32,
		key = "SturdyShield",
		iconW = 32,
		id = "02",
		icon = "src/sprites/icons/relics icon/item icons/02 Sturdy Shield.png",
		type = "BATTLE",
		maxLevel = 3,
		effect = "전투 시작 시 모든 아군이 최대 {hp.png}의 8% 보호막을 얻습니다. 보호막은 처음 피해를 받은 뒤 5초간 유지됩니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		shieldDuration = 5,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"보호막",
			"첫 교전",
			"생존"
		},
		shieldMaxHpRatio = {
			0.08,
			0.12,
			0.16
		},
		gearLevel = {
			shieldMaxHpRatio = 0.2
		},
		getEffectDescription = function (self, level)
			level = level or 1
			vals = self.shieldMaxHpRatio or {
				0.08,
				0.12,
				0.16
			}

			return string.format("전투 시작 시 모든 아군이 최대 {hp.png}의 %d%% 보호막을 얻습니다. 보호막은 처음 피해를 받은 뒤 5초간 유지됩니다. (Lv.%d)", math.floor((vals[math.max(1, math.min(level, #vals))] or vals[#vals] or 0) * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 2,
		rarity = "C",
		iconH = 32,
		name = "응급 처치 (First Aid)",
		key = "FirstAid",
		iconW = 32,
		id = "03",
		icon = "src/sprites/icons/relics icon/item icons/03 First Aid.png",
		type = "BATTLE",
		maxLevel = 3,
		effect = "전투당 1회, 처음 {hp.png} 30% 이하가 된 아군을 최대 {hp.png}의 20%만큼 즉시 회복시킵니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"긴급 회복",
			"핵심 유닛 보호"
		},
		healPct = {
			0.2,
			0.28,
			0.36
		},
		gearLevel = {
			healPct = 0.44
		},
		getEffectDescription = function (self, level)
			level = level or 1
			vals = self.healPct or {
				0.2,
				0.28,
				0.36
			}

			return string.format("전투당 1회, 처음 {hp.png} 30%% 이하가 된 아군을 최대 {hp.png}의 %d%%만큼 즉시 회복시킵니다. (Lv.%d)", math.floor((vals[math.max(1, math.min(level, #vals))] or vals[#vals] or 0) * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 2,
		rarity = "C",
		name = "부서진 방패 (Broken Shield)",
		icon = "src/sprites/icons/relics icon/item icons/04 Broken Shield.png",
		key = "BrokenShield",
		iconW = 32,
		id = "04",
		triggerCooldown = 3,
		iconH = 32,
		type = "BATTLE",
		maxLevel = 3,
		effect = "아군의 보호막이 깨지면, {hp.png} 비율이 가장 낮은 다른 아군 1명이 최대 {hp.png}의 6% 보호막을 얻습니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		shieldDuration = 4,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"보호막 전달",
			"전열·후열 연계"
		},
		shieldMaxHpRatio = {
			0.06,
			0.09,
			0.12
		},
		gearLevel = {
			shieldMaxHpRatio = 0.15
		},
		getEffectDescription = function (self, level)
			level = level or 1
			vals = self.shieldMaxHpRatio or {
				0.06,
				0.09,
				0.12
			}

			return string.format("아군의 보호막이 깨지면, {hp.png} 비율이 가장 낮은 다른 아군 1명이 최대 {hp.png}의 %d%% 보호막을 얻습니다. (Lv.%d)", math.floor((vals[math.max(1, math.min(level, #vals))] or vals[#vals] or 0) * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 2,
		rarity = "C",
		panelActivationFeedback = false,
		name = "사냥꾼의 렌즈 (Hunter’s Lens)",
		retargetRadius = 90,
		key = "HuntersLens",
		iconW = 32,
		id = "05",
		icon = "src/sprites/icons/relics icon/item icons/05 Hunter’s Lens.png",
		iconH = 32,
		type = "BATTLE",
		maxLevel = 3,
		effect = "날아가는 원거리 기본 공격의 대상이 먼저 죽으면, 다른 적을 추적해 20% 추가 피해를 줍니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"원거리",
			"헛공격 방지",
			"처치 연계"
		},
		retargetDamageBonus = {
			0.2,
			0.35,
			0.5
		},
		gearLevel = {
			retargetDamageBonus = 0.65
		},
		getEffectDescription = function (self, level)
			level = level or 1
			vals = self.retargetDamageBonus or {
				0.2,
				0.35,
				0.5
			}

			return string.format("날아가는 원거리 기본 공격의 대상이 먼저 죽으면, 다른 적을 추적해 %d%% 추가 피해를 줍니다. (Lv.%d)", math.floor((vals[math.max(1, math.min(level, #vals))] or vals[#vals] or 0) * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 2,
		rarity = "C",
		maxLevel = 3,
		name = "전열 갑옷 (Frontline Armor)",
		iconH = 32,
		key = "FrontlineArmor",
		iconW = 32,
		id = "06",
		icon = "src/sprites/icons/relics icon/item icons/06 Frontline Armor.png",
		type = "BATTLE",
		effect = "가장 앞에 배치한 아군 1명이 받는 피해 -10%. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"전열",
			"큰 피해 방어"
		},
		damageReduction = {
			0.1,
			0.15,
			0.2
		},
		gearLevel = {
			damageReduction = 0.25
		},
		getEffectDescription = function (self, level)
			level = level or 1
			vals = self.damageReduction or {
				0.1,
				0.15,
				0.2
			}

			return string.format("가장 앞에 배치한 아군 1명이 받는 피해 -%d%%. (Lv.%d)", math.floor((vals[math.max(1, math.min(level, #vals))] or vals[#vals] or 0) * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 2,
		rarity = "C",
		name = "먼지 망토 (Dust Cloak)",
		iconH = 32,
		key = "DustCloak",
		iconW = 32,
		id = "07",
		icon = "src/sprites/icons/relics icon/item icons/07 Dust Cloak.png",
		rangeThreshold = 100,
		type = "BATTLE",
		maxLevel = 3,
		effect = "원거리 아군은 전투마다 적의 원거리 기본 공격을 처음 1회 완전히 막습니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = false,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		blocks = {
			1,
			2,
			3
		},
		gearLevel = {
			blocks = 4
		},
		getEffectDescription = function (self, level)
			level = level or 1
			vals = self.blocks or {
				1,
				2,
				3
			}
			vals2 = vals[math.max(1, math.min(level, #vals))] or vals[#vals] or 1

			if level > #vals and self.gearLevel and self.gearLevel.blocks then
				vals2 = self.gearLevel.blocks
			end

			return string.format("원거리 아군은 전투마다 적의 원거리 기본 공격을 처음 %d회 완전히 막습니다. (Lv.%d)", vals2, level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 2,
		rarity = "C",
		name = "저주버섯 (Cursed Mushroom)",
		transferRadius = 70,
		key = "CursedMushroom",
		iconW = 32,
		id = "08",
		icon = "src/sprites/icons/relics icon/item icons/08 Cursed Mushroom.png",
		iconH = 32,
		type = "BATTLE",
		maxLevel = 3,
		effect = "독, 출혈, 화상에 걸린 적이 죽으면 남은 지속 피해의 60%가 가까운 다른 적 1명에게 옮겨갑니다.",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = false,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"지속 피해",
			"확산",
			"물량 처리"
		},
		transferRatio = {
			0.6,
			0.8,
			1
		},
		gearLevel = {
			transferRatio = 1.2
		},
		effectTermColors = {
			ko = {
				["독"] = {
					0.42,
					0.88,
					0.43
				},
				["출혈"] = {
					1,
					0.38,
					0.38
				},
				["화상"] = {
					1,
					0.62,
					0.24
				}
			},
			en = {
				poison = {
					0.42,
					0.88,
					0.43
				},
				bleed = {
					1,
					0.38,
					0.38
				},
				burn = {
					1,
					0.62,
					0.24
				}
			},
			ja = {
				["毒"] = {
					0.42,
					0.88,
					0.43
				},
				["出血"] = {
					1,
					0.38,
					0.38
				},
				["炎上"] = {
					1,
					0.62,
					0.24
				}
			},
			zh = {
				["中毒"] = {
					0.42,
					0.88,
					0.43
				},
				["流血"] = {
					1,
					0.38,
					0.38
				},
				["灼烧"] = {
					1,
					0.62,
					0.24
				}
			},
			["zh-Hant"] = {
				["中毒"] = {
					0.42,
					0.88,
					0.43
				},
				["流血"] = {
					1,
					0.38,
					0.38
				},
				["灼燒"] = {
					1,
					0.62,
					0.24
				}
			}
		},
		getEffectDescription = function (self, level)
			return string.format("독, 출혈, 화상에 걸린 적이 죽으면 남은 지속 피해의 %d%%가 가까운 다른 적 1명에게 옮겨갑니다.", math.floor((self.transferRatio or {
				0.6,
				0.8,
				1
			})[math.max(1, math.min(3, math.floor(tonumber(level) or 1)))] * 100 + 0.5))
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 2,
		rarity = "C",
		buffDuration = 5,
		name = "진격의 북 (Vanguard Drum)",
		iconW = 32,
		key = "VanguardDrum",
		id = "09",
		icon = "src/sprites/icons/relics icon/item icons/09 Vanguard Drum.png",
		iconH = 32,
		type = "BATTLE",
		maxLevel = 3,
		effect = "첫 적을 처치하면 북이 울립니다. 모든 아군의 다음 기본 공격 피해가 25% 증가합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"첫 처치",
			"부대 공격 신호"
		},
		basicAttackBonus = {
			0.25,
			0.4,
			0.55
		},
		gearLevel = {
			basicAttackBonus = 0.7
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(3, math.floor(tonumber(level) or 1)))

			return string.format("첫 적을 처치하면 북이 울립니다. 모든 아군의 다음 기본 공격 피해가 %d%% 증가합니다. (Lv.%d)", math.floor((self.basicAttackBonus or {
				0.25,
				0.4,
				0.55
			})[level] * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 2,
		rarity = "C",
		initiallyUnlocked = true,
		name = "발목 덫 (Ankle Trap)",
		iconH = 32,
		key = "AnkleTrap",
		iconW = 32,
		id = "10",
		icon = "src/sprites/icons/relics icon/item icons/10 Ankle Trap.png",
		type = "BATTLE",
		maxLevel = 3,
		effect = "이동 중인 적을 처음 기본 공격하면 0.8초간 속박합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"돌파 차단",
			"원거리",
			"속박"
		},
		bindDuration = {
			0.8,
			1.2,
			1.6
		},
		gearLevel = {
			bindDuration = 2
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(math.floor(tonumber(level) or 1), 3))

			return string.format("이동 중인 적을 처음 기본 공격하면 %.1f초간 속박합니다. (Lv.%d)", (self.bindDuration or {
				0.8,
				1.2,
				1.6
			})[level], level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		maxLevel = 2,
		name = "치유의 샘 (Healing Spring)",
		iconH = 32,
		key = "HealingSpring",
		iconW = 32,
		id = "11",
		icon = "src/sprites/icons/relics icon/item icons/11 Healing Spring.png",
		type = "BATTLE",
		effect = "아군 진영에 샘이 하나 솟습니다. 샘 안에 선 아군은 매초 최대 {hp.png}의 1.5%를 회복합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = false,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"회복 지대",
			"배치",
			"가마솥·성배 연계"
		},
		healPerSecond = {
			0.015,
			0.025
		},
		gearLevel = {
			healPerSecond = 0.035
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))
			vals = self.healPerSecond or {
				0.015,
				0.025
			}
			vals2 = vals[math.min(level, #vals)]

			if level > #vals and self.gearLevel and self.gearLevel.healPerSecond then
				vals2 = self.gearLevel.healPerSecond
			end

			return string.format("아군 진영에 샘이 하나 솟습니다. 샘 안에 선 아군은 매초 최대 {hp.png}의 %.1f%%를 회복합니다. (Lv.%d)", vals2 * 100, level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		initiallyUnlocked = true,
		name = "방범 그물 (Gate Net)",
		triggerCooldown = 6,
		key = "GateNet",
		iconW = 32,
		id = "12",
		maxActivations = 2,
		bossBindDuration = 1,
		icon = "src/sprites/icons/relics icon/item icons/12 Gate Net.png",
		triggerDistanceFraction = 0.15,
		type = "BATTLE",
		iconH = 32,
		maxLevel = 2,
		effect = "기지에 가까워진 적 2명을 2초 동안 붙잡습니다. 전투당 두 번 발동합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		bindDuration = 2,
		stage = 2,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"기지 방어",
			"돌파 차단"
		},
		bindTargets = {
			2,
			3
		},
		gearLevel = {
			bindTargets = 4
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(2, math.floor(tonumber(level) or 1)))

			return string.format("기지에 가까워진 적 %d명을 2초 동안 붙잡습니다. 전투당 두 번 발동합니다. (Lv.%d)", self.bindTargets[level], level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		name = "맹세의 투구 (Oath Helm)",
		iconH = 32,
		key = "OathHelm",
		iconW = 32,
		id = "14",
		icon = "src/sprites/icons/relics icon/item icons/14 Oath Helm.png",
		type = "BATTLE",
		maxLevel = 2,
		effect = "처음 쓰러지는 아군은 1.5초간 석상이 되어 살아남고, 이후 최대 {hp.png}의 15%를 회복합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"치명 피해 방어",
			"회복 연계"
		},
		survivalDuration = {
			1.5,
			2
		},
		healPct = {
			0.15,
			0.22
		},
		gearLevel = {
			healPct = 0.29,
			survivalDuration = 2.5
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(math.floor(tonumber(level) or 1), 2))

			return string.format("처음 쓰러지는 아군은 %g초간 석상이 되어 살아남고, 이후 최대 {hp.png}의 %d%%를 회복합니다. (Lv.%d)", (self.survivalDuration or {
				1.5,
				2
			})[level], math.floor((self.healPct or {
				0.15,
				0.22
			})[level] * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		panelActivationFeedback = false,
		name = "분산 조준경 (Scatter Scope)",
		cooldownSec = 0,
		key = "ScatterScope",
		iconW = 32,
		id = "15",
		icon = "src/sprites/icons/relics icon/item icons/15 Scatter Scope.png",
		iconH = 32,
		type = "BATTLE",
		maxLevel = 2,
		effect = "원거리 아군이 적을 번갈아 공격합니다. 대상을 바꾼 기본 공격의 피해가 15% 증가합니다. (Lv.1)",
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"상태 이상 확산",
			"원거리 분산 공격"
		},
		damageBonus = {
			0.15,
			0.25
		},
		gearLevel = {
			damageBonus = 0.35
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(2, math.floor(tonumber(level) or 1)))

			return string.format("원거리 아군이 적을 번갈아 공격합니다. 대상을 바꾼 기본 공격의 피해가 %d%% 증가합니다. (Lv.%d)", math.floor((self.damageBonus or {
				0.15,
				0.25
			})[level] * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		name = "고독한 맹세 (Solitary Oath)",
		iconH = 32,
		key = "SolitaryOath",
		iconW = 32,
		id = "16",
		icon = "src/sprites/icons/relics icon/item icons/16 Solitary Oath.png",
		type = "BATTLE",
		maxLevel = 2,
		effect = "아군을 3명 이하로 출전시키면, 각 아군은 최대 {hp.png}의 20% 보호막을 얻습니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"소수 정예",
			"전투 지속력"
		},
		shieldMaxHpRatio = {
			0.2,
			0.3
		},
		gearLevel = {
			shieldMaxHpRatio = 0.4
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(2, math.floor(tonumber(level) or 1)))

			return string.format("아군을 3명 이하로 출전시키면, 각 아군은 최대 {hp.png}의 %d%% 보호막을 얻습니다. (Lv.%d)", math.floor((self.shieldMaxHpRatio or {
				0.2,
				0.3
			})[level] * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		name = "도탄석 (Ricochet Stone)",
		key = "RicochetStone",
		iconW = 32,
		id = "17",
		icon = "src/sprites/icons/relics icon/item icons/17 Ricochet Stone.png",
		iconH = 32,
		type = "BATTLE",
		maxLevel = 2,
		effect = "적을 처치하면 초과 피해의 50%만큼 피해를 주는 도탄석이 다른 적 1명에게 날아갑니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = false,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"강한 한 방",
			"초과 피해",
			"처치 연결"
		},
		overkillRatio = {
			0.5,
			0.8
		},
		atkCap = {
			1.2,
			2
		},
		gearLevel = {
			overkillRatio = 1
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))
			vals = self.overkillRatio or {
				0.5,
				0.8
			}
			vals2 = vals[math.min(level, #vals)]

			if level > #vals and self.gearLevel and self.gearLevel.overkillRatio then
				vals2 = self.gearLevel.overkillRatio
			end

			return string.format("적을 처치하면 초과 피해의 %d%%만큼 피해를 주는 도탄석이 다른 적 1명에게 날아갑니다. (Lv.%d)", math.floor(vals2 * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		attackIntervalMul = 1.3333333333333333,
		name = "긴장한 활시위 (Tense String)",
		iconH = 32,
		key = "TenseString",
		iconW = 32,
		id = "18",
		icon = "src/sprites/icons/relics icon/item icons/18 Tense String.png",
		type = "BATTLE",
		maxLevel = 2,
		effect = "원거리 아군의 기본 공격 피해가 45% 증가하지만, {aspd.png} -25%. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		projectileVisualScale = 1.15,
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"원거리",
			"안정적인 화력"
		},
		basicAttackDamageBonus = {
			0.45,
			0.65
		},
		gearLevel = {
			basicAttackDamageBonus = 0.85
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(2, math.floor(tonumber(level) or 1)))

			return string.format("원거리 아군의 기본 공격 피해가 %d%% 증가하지만, {aspd.png} -25%%. (Lv.%d)", math.floor((self.basicAttackDamageBonus or {
				0.45,
				0.65
			})[level] * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		name = "지휘 깃발 (Command Banner)",
		iconH = 32,
		key = "CommandBanner",
		iconW = 32,
		id = "20",
		icon = "src/sprites/icons/relics icon/item icons/20 Command Banner.png",
		type = "BATTLE",
		maxLevel = 2,
		effect = "6초마다 모든 아군이 가장 앞에 있는 적을 2초간 집중 공격합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"집중 공격",
			"처치 연계",
			"단일 화력"
		},
		focusDuration = {
			2,
			3
		},
		gearLevel = {
			focusDuration = 4
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(2, math.floor(tonumber(level) or 1)))

			return string.format("6초마다 모든 아군이 가장 앞에 있는 적을 %d초간 집중 공격합니다. (Lv.%d)", (self.focusDuration or {
				2,
				3
			})[level], level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 7,
		rarity = "R",
		id = "23",
		name = "넘치는 성배 (Overflowing Chalice)",
		iconH = 32,
		key = "OverflowingChalice",
		iconW = 32,
		overflowRatio = 0.75,
		icon = "src/sprites/icons/relics icon/item icons/23 Overflowing Chalice.png",
		type = "BATTLE",
		maxLevel = 1,
		effect = "아군의 넘친 회복량 75%가 보호막으로 남습니다. 5초 동안 유지되며 최대 {hp.png}의 15%까지 쌓이고, 피해를 받은 뒤 2초 동안은 쌓이지 않습니다.",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = false,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			7
		},
		buildTypes = {
			"초과 회복",
			"보호막",
			"치유의 샘 연계"
		},
		gearLevel = {
			overflowRatio = 1
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))

			return string.format("아군의 넘친 회복량 %d%%가 보호막으로 남습니다. 5초 동안 유지되며 최대 {hp.png}의 15%%까지 쌓이고, 피해를 받은 뒤 2초 동안은 쌓이지 않습니다.%s", math.floor((level > 1 and self.gearLevel and self.gearLevel.overflowRatio or self.overflowRatio or 0.75) * 100 + 0.5), level > 1 and string.format(" (Lv.%d)", level) or "")
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		atkRatio = 0.8,
		price = 7,
		rarity = "R",
		name = "수호 토템 (Guardian Totem)",
		iconH = 32,
		key = "GuardianTotem",
		iconW = 32,
		id = "24",
		icon = "src/sprites/icons/relics icon/item icons/24 Guardian Totem.png",
		type = "BATTLE",
		maxLevel = 1,
		effect = "기지 앞에 수호 토템이 설치됩니다. 토템 선에 닿은 적은 2초마다 아군 최고 {atk.png}의 80% 피해를 받습니다.",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = false,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			7
		},
		buildTypes = {
			"기지 방어",
			"돌파 저지"
		},
		gearLevel = {
			atkRatio = 1.2
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))

			return string.format("기지 앞에 수호 토템이 설치됩니다. 토템 선에 닿은 적은 2초마다 아군 최고 {atk.png}의 %d%% 피해를 받습니다.%s", math.floor((level > 1 and self.gearLevel and self.gearLevel.atkRatio or self.atkRatio or 0.8) * 100 + 0.5), level > 1 and string.format(" (Lv.%d)", level) or "")
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 7,
		rarity = "R",
		cooldownSec = 0,
		name = "땅굴 (Tunnel)",
		iconH = 32,
		key = "Tunnel",
		iconW = 32,
		id = "27",
		icon = "src/sprites/icons/relics icon/item icons/27 Tunnel.png",
		type = "BATTLE",
		maxLevel = 1,
		effect = "가장 뒤에 배치한 근접 아군이 전투 시작 때 땅속으로 들어가, 2초 뒤 가장 뒤에 있는 적의 등 뒤에서 튀어나옵니다. 튀어나온 뒤 첫 공격은 피해 +80%.",
		strikeBonus = 0.8,
		currency = "정수",
		initiallyUnlocked = false,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			7
		},
		buildTypes = {
			"배치",
			"적 후열 기습",
			"근접"
		},
		gearLevel = {
			strikeBonus = 1.2
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))

			return string.format("가장 뒤에 배치한 근접 아군이 전투 시작 때 땅속으로 들어가, 2초 뒤 가장 뒤에 있는 적의 등 뒤에서 튀어나옵니다. 튀어나온 뒤 첫 공격은 피해 +%d%%.%s", math.floor((level > 1 and self.gearLevel and self.gearLevel.strikeBonus or self.strikeBonus or 0.8) * 100 + 0.5), level > 1 and string.format(" (Lv.%d)", level) or "")
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 7,
		rarity = "R",
		iconH = 32,
		name = "사신의 모래시계 (Reaper’s Hourglass)",
		key = "ReapersHourglass",
		iconW = 32,
		id = "28",
		icon = "src/sprites/icons/relics icon/item icons/28 Reaper’s Hourglass.png",
		refundRatio = 0.3,
		type = "BATTLE",
		maxLevel = 1,
		effect = "스킬로 적을 처치하면 그 스킬 대기시간의 30%를 돌려받습니다. 유닛마다 8초에 한 번 발동합니다.",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = false,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			7
		},
		buildTypes = {
			"스킬 처치",
			"연속 시전"
		},
		gearLevel = {
			refundRatio = 0.45
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))

			return string.format("스킬로 적을 처치하면 그 스킬 대기시간의 %d%%를 돌려받습니다. 유닛마다 8초에 한 번 발동합니다.%s", math.floor((level > 1 and self.gearLevel and self.gearLevel.refundRatio or self.refundRatio or 0.3) * 100 + 0.5), level > 1 and string.format(" (Lv.%d)", level) or "")
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 7,
		rarity = "R",
		bladeDamage = 0.3,
		name = "호위검 (Guardian Blades)",
		iconH = 32,
		key = "CrownOfBlades",
		iconW = 32,
		id = "25",
		icon = "src/sprites/icons/relics icon/item icons/25 Guardian Blades.png",
		type = "BATTLE",
		maxLevel = 1,
		effect = "LV이 가장 높은 아군 뒤에 수호검 2개가 떠다니며 적을 베어냅니다.",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			7
		},
		buildTypes = {
			"흡수 집중",
			"주력 보호",
			"근접 화력"
		},
		gearLevel = {
			bladeDamage = 0.45
		},
		getEffectDescription = function (self)
			return "LV이 가장 높은 아군 뒤에 수호검 2개가 떠다니며 적을 베어냅니다."
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription()
		end
	},
	{
		price = 7,
		rarity = "R",
		iconH = 32,
		name = "목제 사격탑 (Wooden Watchtower)",
		key = "WoodenWatchtower",
		iconW = 32,
		id = "29",
		icon = "src/sprites/icons/relics icon/item icons/29 Wooden Watchtower.png",
		type = "BATTLE",
		maxLevel = 1,
		effect = "원거리 아군 1명을 사격탑에 배치합니다. {dist.png} +100, 타워는 마지막 공격 대상이 됩니다.",
		cooldownSec = 0,
		currency = "골드",
		rangeBonus = 100,
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			7
		},
		buildTypes = {
			"원거리 보호",
			"탑승",
			"배치"
		},
		gearLevel = {
			rangeBonus = 150
		},
		getEffectDescription = function (self)
			return "원거리 아군 1명을 사격탑에 배치합니다. {dist.png} +100, 타워는 마지막 공격 대상이 됩니다."
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription()
		end
	},
	{
		price = 4,
		rarity = "U",
		name = "마법진 (Magic Circle)",
		iconH = 32,
		key = "MagicCircle",
		iconW = 32,
		id = "40",
		icon = "src/sprites/icons/relics icon/item icons/40 Magic Circle.png",
		type = "BATTLE",
		damageTakenBonus = 0.1,
		maxLevel = 2,
		effect = "아군 진영에 마법진이 하나 그려집니다. 마법진 위에 선 마법사는 스킬 대기시간 -20%, 받는 피해 +10%. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = false,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"마법사",
			"배치",
			"스킬 회전"
		},
		cooldownCut = {
			0.2,
			0.3
		},
		gearLevel = {
			cooldownCut = 0.4
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))
			vals = self.cooldownCut or {
				0.2,
				0.3
			}
			vals2 = vals[math.min(level, #vals)]

			if level > #vals and self.gearLevel and self.gearLevel.cooldownCut then
				vals2 = self.gearLevel.cooldownCut
			end

			return string.format("아군 진영에 마법진이 하나 그려집니다. 마법진 위에 선 마법사는 스킬 대기시간 -%d%%, 받는 피해 +10%%. (Lv.%d)", math.floor(vals2 * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 10,
		rarity = "L",
		basicAttackBonus = 0.5,
		name = "불타는 심장 (Burning Heart)",
		iconW = 32,
		key = "BurningHeart",
		maxHpRatio = 0.8,
		id = "48",
		icon = "src/sprites/icons/relics icon/item icons/48 Burning Heart.png",
		iconH = 32,
		type = "BATTLE",
		maxLevel = 1,
		effect = "아군의 기본 공격 피해가 50% 증가하지만, 최대 {hp.png} -20%.",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = false,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			10
		},
		buildTypes = {
			"기본 공격 집중",
			"위험 보상"
		},
		gearLevel = {
			basicAttackBonus = 0.6
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))

			return string.format("아군의 기본 공격 피해가 %d%% 증가하지만, 최대 {hp.png} -20%%.%s", math.floor((level > 1 and self.gearLevel and self.gearLevel.basicAttackBonus or self.basicAttackBonus or 0.5) * 100 + 0.5), level > 1 and string.format(" (Lv.%d)", level) or "")
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 10,
		rarity = "L",
		iconH = 32,
		name = "행상의 보따리 (Peddler’s Pack)",
		key = "PeddlersPack",
		iconW = 32,
		id = "45",
		icon = "src/sprites/icons/relics icon/item icons/45 Peddler’s Pack.png",
		type = "BATTLE",
		maxLevel = 1,
		effect = "전투가 시작될 때마다 보따리에서 가지고 있지 않은 아이템 2개를 무작위로 꺼냅니다. 꺼낸 아이템은 그 전투 동안만 Lv.1로 작동합니다.",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = false,
		drawCount = 2,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			10
		},
		buildTypes = {
			"매 전투 변화",
			"아이템 실험",
			"빈칸 보완"
		},
		gearLevel = {
			drawCount = 3
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))

			return string.format("전투가 시작될 때마다 보따리에서 가지고 있지 않은 아이템 %d개를 무작위로 꺼냅니다. 꺼낸 아이템은 그 전투 동안만 Lv.1로 작동합니다.%s", level > 1 and self.gearLevel and self.gearLevel.drawCount or self.drawCount or 2, level > 1 and string.format(" (Lv.%d)", level) or "")
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 10,
		rarity = "L",
		maxLevel = 1,
		name = "결속의 목걸이 (Necklace of Unity)",
		iconH = 32,
		key = "NecklaceOfUnity",
		iconW = 32,
		id = "44",
		icon = "src/sprites/icons/relics icon/item icons/44 Necklace of Unity.png",
		type = "BATTLE",
		damagePerType = 0.08,
		effect = "같은 적을 공격하는 계열이 다양할수록 해당 적이 받는 피해가 증가합니다. 2종 8% / 3종 16% / 4종 이상 24%.",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			10
		},
		buildTypes = {
			"혼합 계열",
			"집중 공격",
			"계열 조합"
		},
		gearLevel = {
			damagePerType = 0.12
		},
		getEffectDescription = function (self)
			return "같은 적을 공격하는 계열이 다양할수록 해당 적이 받는 피해가 증가합니다. 2종 8% / 3종 16% / 4종 이상 24%."
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription()
		end
	},
	{
		price = 2,
		rarity = "C",
		name = "낙석 (Rockfall)",
		icon = "src/sprites/icons/relics icon/item icons/49 Rockfall.png",
		key = "Rockfall",
		iconW = 32,
		id = "49",
		minimumEnemyCount = 4,
		spawnDelaySec = 2,
		iconH = 32,
		type = "BATTLE",
		maxLevel = 3,
		effect = "적이 4명 이상이면 가장 뒤의 적 1명이 2초 늦게 등장합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 1,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"물량 분산",
			"단일 화력",
			"전열 안정"
		},
		delayedEnemyCount = {
			1,
			2,
			3
		},
		gearLevel = {
			delayedEnemyCount = 4
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(3, math.floor(tonumber(level) or 1)))

			return string.format("적이 4명 이상이면 가장 뒤의 적 %d명이 2초 늦게 등장합니다. (Lv.%d)", level, level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		hpThreshold = 0.3,
		rarity = "C",
		price = 2,
		name = "도피 망토 (Escape Cloak)",
		key = "EscapeCloak",
		iconW = 32,
		id = "50",
		icon = "src/sprites/icons/relics icon/item icons/50 Escape Cloak.png",
		retreatDuration = 0.66,
		retreatDistance = 45,
		iconH = 32,
		type = "BATTLE",
		maxLevel = 3,
		effect = "아군이 처음 {hp.png} 30% 이하가 되면 뒤로 물러나며 최대 {hp.png}의 8% 보호막을 얻습니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 1,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"위기 탈출",
			"배치 변화",
			"보호막"
		},
		shieldMaxHpRatio = {
			0.08,
			0.12,
			0.16
		},
		gearLevel = {
			shieldMaxHpRatio = 0.2
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(3, math.floor(tonumber(level) or 1)))

			return string.format("아군이 처음 {hp.png} 30%% 이하가 되면 뒤로 물러나며 최대 {hp.png}의 %d%% 보호막을 얻습니다. (Lv.%d)", math.floor(self.shieldMaxHpRatio[level] * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		iconH = 32,
		name = "미끼 인형 (Decoy Dummy)",
		key = "DecoyDummy",
		iconW = 32,
		id = "51",
		icon = "src/sprites/icons/relics icon/item icons/51 Decoy Dummy.png",
		type = "BATTLE",
		maxLevel = 2,
		effect = "전투 시작 시 전열에 미끼 인형을 세웁니다. 적들은 인형을 우선 공격하며, 인형이 한 번이라도 맞으면 모든 아군이 적을 감지합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 1,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"적 유인",
			"후열 보호",
			"광역 공격"
		},
		hpRatio = {
			0.35,
			0.5
		},
		gearLevel = {
			hpRatio = 0.65
		},
		getEffectDescription = function (self, level)
			return string.format("전투 시작 시 전열에 미끼 인형을 세웁니다. 적들은 인형을 우선 공격하며, 인형이 한 번이라도 맞으면 모든 아군이 적을 감지합니다. (Lv.%d)", math.max(1, math.min(2, math.floor(tonumber(level) or 1))))
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		panelActivationFeedback = false,
		name = "갈래꽃 (Branching Bloom)",
		iconH = 32,
		key = "BranchingBloom",
		iconW = 32,
		id = "52",
		icon = "src/sprites/icons/relics icon/item icons/52 Branching Bloom.png",
		type = "BATTLE",
		maxLevel = 2,
		effect = "2명 이상을 공격하는 아군 스킬이 적 1명을 추가로 공격합니다. 추가 대상에게는 50% 피해를 줍니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 1,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"광역 스킬",
			"물량 처리",
			"스킬 조합"
		},
		extraTargetDamageRatio = {
			0.5,
			0.8
		},
		gearLevel = {
			extraTargetDamageRatio = 1
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(2, math.floor(tonumber(level) or 1)))

			return string.format("2명 이상을 공격하는 아군 스킬이 적 1명을 추가로 공격합니다. 추가 대상에게는 %d%% 피해를 줍니다. (Lv.%d)", math.floor(self.extraTargetDamageRatio[level] * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 7,
		rarity = "R",
		panelActivationFeedback = false,
		name = "사냥 가면 (Hunting Mask)",
		cooldownSec = 0,
		key = "HuntingMask",
		iconW = 32,
		id = "53",
		icon = "src/sprites/icons/relics icon/item icons/53 Hunting Mask.png",
		iconH = 32,
		type = "BATTLE",
		maxLevel = 1,
		effect = "{atk.png}이 가장 높은 아군은 최대 {hp.png}이 가장 높은 적을 우선 공격하며, 그 적에게 주는 피해가 25% 증가합니다. (Lv.1)",
		damageBonus = 0.25,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 1,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			7
		},
		buildTypes = {
			"단일 주력",
			"강적 사냥",
			"보스"
		},
		gearLevel = {
			damageBonus = 0.4
		},
		getEffectDescription = function (self)
			return self.effect
		end
	},
	{
		price = 10,
		rarity = "L",
		iconH = 32,
		name = "수호 골렘 (Guardian Golem)",
		key = "GuardianGolem",
		iconW = 32,
		id = "54",
		icon = "src/sprites/icons/relics icon/item icons/54 Guardian Golem.png",
		type = "BATTLE",
		maxLevel = 1,
		effect = "돌 골렘 1마리가 전장에 추가됩니다. 아군이 회복받으면 회복량의 30%만큼 골렘도 회복합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		healShare = 0.3,
		initiallyUnlocked = true,
		stage = 1,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			10
		},
		buildTypes = {
			"추가 전열",
			"회복",
			"소환"
		},
		gearLevel = {
			healShare = 0.5
		},
		getEffectDescription = function (self)
			return self.effect
		end
	},
	{
		price = 2,
		rarity = "C",
		iconH = 32,
		name = "추격의 쐐기 (Pursuit Wedge)",
		key = "PursuitWedge",
		iconW = 32,
		id = "55",
		icon = "src/sprites/icons/relics icon/item icons/55 Pursuit Wedge.png",
		type = "BATTLE",
		maxLevel = 3,
		effect = "아군을 무시하고 기지로 향하는 적을 공격할 때 {aspd.png}가 15% 증가합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 2,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"기지 방어",
			"빠른 적 대응",
			"원거리"
		},
		attackSpeedBonus = {
			0.15,
			0.25,
			0.35
		},
		gearLevel = {
			attackSpeedBonus = 0.45
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(3, math.floor(tonumber(level) or 1)))

			return string.format("아군을 무시하고 기지로 향하는 적을 공격할 때 {aspd.png}가 %d%% 증가합니다. (Lv.%d)", math.floor(self.attackSpeedBonus[level] * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 2,
		rarity = "C",
		panelActivationFeedback = false,
		name = "심술버섯 (Spitecap)",
		icon = "src/sprites/icons/relics icon/item icons/56 Spitecap.png",
		key = "Spitecap",
		id = "56",
		triggerCooldown = 4,
		iconW = 32,
		iconH = 32,
		type = "BATTLE",
		maxLevel = 3,
		effect = "아군이 디버프 효과를 받으면 다음 기본 공격 피해가 20% 증가합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 2,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"약화 대응",
			"기본 공격",
			"반격"
		},
		basicAttackBonus = {
			0.2,
			0.3,
			0.4
		},
		gearLevel = {
			basicAttackBonus = 0.5
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(3, math.floor(tonumber(level) or 1)))

			return string.format("아군이 디버프 효과를 받으면 다음 기본 공격 피해가 %d%% 증가합니다. (Lv.%d)", math.floor(self.basicAttackBonus[level] * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		name = "협공 신호탄 (Crossfire Flare)",
		iconH = 32,
		key = "CrossfireFlare",
		iconW = 32,
		id = "57",
		icon = "src/sprites/icons/relics icon/item icons/57 Crossfire Flare.png",
		type = "BATTLE",
		maxLevel = 2,
		effect = "근접 아군이 적을 처치하면 {atk.png}이 가장 높은 원거리 아군이 즉시 공격합니다(원거리 처치 시에는 반대). 4초에 한 번 발동합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"근접·원거리 혼합",
			"처치 연계",
			"협공"
		},
		triggerInterval = {
			4,
			3
		},
		gearLevel = {
			triggerInterval = 2
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(3, math.floor(tonumber(level) or 1)))

			return string.format("근접 아군이 적을 처치하면 {atk.png}이 가장 높은 원거리 아군이 즉시 공격합니다(원거리 처치 시에는 반대). %d초에 한 번 발동합니다. (Lv.%d)", ({
				4,
				3,
				2
			})[level], level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		panelActivationFeedback = false,
		name = "혼란의 눈동자 (Eye of Confusion)",
		currency = "정수",
		key = "EyeOfConfusion",
		iconW = 32,
		id = "58",
		icon = "src/sprites/icons/relics icon/item icons/58 Eye of Confusion.png",
		iconH = 32,
		type = "BATTLE",
		maxLevel = 2,
		effect = "적의 원거리 기본 공격 경로에 다른 적이 있으면, 그 적에게도 {atk.png}의 15% 피해를 줍니다. (Lv.1)",
		cooldownSec = 0,
		initiallyUnlocked = true,
		stage = 2,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"적 사격 역이용",
			"물량 대응"
		},
		damageRatio = {
			0.15,
			0.25
		},
		gearLevel = {
			damageRatio = 0.35
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(2, math.floor(tonumber(level) or 1)))

			return string.format("적의 원거리 기본 공격 경로에 다른 적이 있으면, 그 적에게도 {atk.png}의 %d%% 피해를 줍니다. (Lv.%d)", math.floor(self.damageRatio[level] * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 7,
		rarity = "R",
		panelActivationFeedback = false,
		name = "해독 열매 (Antidote Fruit)",
		icon = "src/sprites/icons/relics icon/item icons/59 Antidote Fruit.png",
		key = "AntidoteFruit",
		iconW = 32,
		id = "59",
		triggerCooldown = 8,
		iconH = 32,
		type = "BATTLE",
		maxLevel = 1,
		effect = "아군이 독이나 능력치 감소 효과를 받으면 즉시 제거합니다. 아군마다 8초에 한 번 발동합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 2,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			7
		},
		buildTypes = {
			"약화 대응",
			"후열 보호",
			"생존"
		},
		gearLevel = {
			triggerCooldown = 5
		},
		getEffectDescription = function (self)
			return self.effect
		end
	},
	{
		price = 10,
		rarity = "L",
		icon = "src/sprites/icons/relics icon/item icons/60 Retaliation Sigil.png",
		name = "응전의 인장 (Retaliation Sigil)",
		iconH = 32,
		key = "RetaliationSigil",
		iconW = 32,
		id = "60",
		triggerCooldown = 8,
		type = "BATTLE",
		maxLevel = 1,
		effect = "적이 스킬을 사용하면 {atk.png}이 가장 높은 아군 1명이 즉시 스킬을 사용합니다. 8초에 한 번 발동합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 2,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			10
		},
		buildTypes = {
			"스킬",
			"주력 육성",
			"적 특수기 대응"
		},
		gearLevel = {
			triggerCooldown = 5
		},
		getEffectDescription = function (self)
			return self.effect
		end
	},
	{
		price = 2,
		rarity = "C",
		name = "녹슨 칼날 (Rusty Blade)",
		panelActivationFeedback = false,
		key = "RustyBlade",
		iconW = 32,
		id = "61",
		icon = "src/sprites/icons/relics icon/item icons/61 Rusty Blade.png",
		iconH = 32,
		type = "BATTLE",
		maxLevel = 3,
		effect = "근접 아군이 적을 처음 벨 때 상처가 갈라집니다. 그 적은 3초 동안 매초 {atk.png}의 20% 출혈 피해를 받습니다. 적마다 한 번만 걸립니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 3,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"근접",
			"첫 교전",
			"물량 정리"
		},
		bleedRatio = {
			0.2,
			0.3,
			0.4
		},
		gearLevel = {
			bleedRatio = 0.5
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))
			vals = self.bleedRatio or {
				0.2,
				0.3,
				0.4
			}
			vals2 = vals[math.min(level, #vals)]

			if level > #vals and self.gearLevel and self.gearLevel.bleedRatio then
				vals2 = self.gearLevel.bleedRatio
			end

			return string.format("근접 아군이 적을 처음 벨 때 상처가 갈라집니다. 그 적은 3초 동안 매초 {atk.png}의 %d%% 출혈 피해를 받습니다. 적마다 한 번만 걸립니다. (Lv.%d)", math.floor(vals2 * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		panelActivationFeedback = false,
		name = "가시 버클러 (Spiked Buckler)",
		key = "SpikedBuckler",
		id = "64",
		icon = "src/sprites/icons/relics icon/item icons/64 Spiked Buckler.png",
		iconW = 32,
		iconH = 32,
		type = "BATTLE",
		maxLevel = 2,
		effect = "근접 아군의 기본 공격 피해가 8% 증가하고, 맞은 적이 받는 회복을 3초 동안 30% 줄입니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 3,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"근접",
			"적 회복 차단"
		},
		basicAttackBonus = {
			0.08,
			0.12
		},
		healCut = {
			0.3,
			0.5
		},
		gearLevel = {
			basicAttackBonus = 0.16,
			healCut = 0.7
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))
			vals = self.basicAttackBonus or {
				0.08,
				0.12
			}
			vals2 = self.healCut or {
				0.3,
				0.5
			}
			v1 = vals[math.min(level, #vals)]
			v2 = vals2[math.min(level, #vals2)]

			if level > #vals and self.gearLevel then
				v2 = self.gearLevel.healCut or v2
				v1 = self.gearLevel.basicAttackBonus or v1
			end

			return string.format("근접 아군의 기본 공격 피해가 %d%% 증가하고, 맞은 적이 받는 회복을 3초 동안 %d%% 줄입니다. (Lv.%d)", math.floor(v1 * 100 + 0.5), math.floor(v2 * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 7,
		rarity = "R",
		iconH = 32,
		name = "깨진 피리 가면 (Broken Piper Mask)",
		key = "BrokenPiperMask",
		iconW = 32,
		id = "65",
		icon = "src/sprites/icons/relics icon/item icons/65 Broken Piper Mask.png",
		type = "BATTLE",
		maxLevel = 1,
		effect = "{atk.png}이 가장 높은 아군 1명의 최대 {hp.png}이 20% 증가합니다. 그 아군의 첫 현혹·공포·석화는 가면이 깨지며 해제됩니다.",
		cooldownSec = 0,
		maxHpBonus = 0.2,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 3,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			7
		},
		buildTypes = {
			"주력 보호",
			"행동 방해 대응"
		},
		gearLevel = {
			maxHpBonus = 0.3
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))

			return string.format("{atk.png}이 가장 높은 아군 1명의 최대 {hp.png}이 %d%% 증가합니다. 그 아군의 첫 현혹·공포·석화는 가면이 깨지며 해제됩니다.%s", math.floor((level > 1 and self.gearLevel and self.gearLevel.maxHpBonus or self.maxHpBonus or 0.2) * 100 + 0.5), level > 1 and string.format(" (Lv.%d)", level) or "")
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 10,
		rarity = "L",
		panelActivationFeedback = false,
		name = "황야의 낙타 (Wasteland Camel)",
		type = "BATTLE",
		key = "WastelandCamel",
		iconW = 32,
		id = "66",
		icon = "src/sprites/icons/relics icon/item icons/66 Wasteland Camel.png",
		iconH = 32,
		camelHpRatio = 1,
		atkBonus = 0.25,
		speedBonus = 0.6,
		maxLevel = 1,
		effect = "전장에 낙타가 나타납니다. 낙타에 태운 아군은 {spd.png} +60%, {atk.png} +25%. 낙타가 먼저 피해를 받고, 쓰러지면 내려서 싸웁니다.",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 3,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			10
		},
		buildTypes = {
			"전열",
			"돌진",
			"탑승"
		},
		gearLevel = {
			atkBonus = 0.35
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))

			return string.format("전장에 낙타가 나타납니다. 낙타에 태운 아군은 {spd.png} +%d%%, {atk.png} +%d%%. 낙타가 먼저 피해를 받고, 쓰러지면 내려서 싸웁니다.%s", math.floor((self.speedBonus or 0.6) * 100 + 0.5), math.floor(((level > (self.maxLevel or 1) and self.gearLevel or {}).atkBonus or self.atkBonus or 0.25) * 100 + 0.5), level > (self.maxLevel or 1) and string.format(" (Lv.%d)", level) or "")
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 2,
		rarity = "C",
		name = "굳히는 가루 (Hardening Powder)",
		iconH = 32,
		key = "HardeningPowder",
		iconW = 32,
		id = "67",
		icon = "src/sprites/icons/relics icon/item icons/67 Hardening Powder.png",
		type = "BATTLE",
		maxLevel = 3,
		effect = "아군이 밟은 늪은 4초 동안 굳어 {spd.png}·{aspd.png} 감소가 사라집니다. 늪마다 전투당 한 번. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 4,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"늪 대응",
			"원거리 사격 유지"
		},
		hardenDuration = {
			4,
			6,
			8
		},
		gearLevel = {
			hardenDuration = 10
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))
			vals = self.hardenDuration or {
				4,
				6,
				8
			}
			vals2 = vals[math.min(level, #vals)]

			if level > #vals and self.gearLevel and self.gearLevel.hardenDuration then
				vals2 = self.gearLevel.hardenDuration
			end

			return string.format("아군이 밟은 늪은 %d초 동안 굳어 {spd.png}·{aspd.png} 감소가 사라집니다. 늪마다 전투당 한 번. (Lv.%d)", vals2, level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 2,
		rarity = "C",
		currency = "정수",
		name = "진흙 갑옷 (Mud Armor)",
		iconH = 32,
		key = "MudArmor",
		iconW = 32,
		id = "68",
		icon = "src/sprites/icons/relics icon/item icons/68 Mud Armor.png",
		type = "BATTLE",
		maxLevel = 3,
		effect = "늪 안에 선 아군은 받는 피해가 15% 줄어듭니다. (Lv.1)",
		cooldownSec = 0,
		initiallyUnlocked = true,
		stage = 4,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"늪 활용",
			"탱커 배치"
		},
		marshDamageReduction = {
			0.15,
			0.2,
			0.25
		},
		gearLevel = {
			marshDamageReduction = 0.3
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))
			vals = self.marshDamageReduction or {
				0.15,
				0.2,
				0.25
			}
			vals2 = vals[math.min(level, #vals)]

			if level > #vals and self.gearLevel and self.gearLevel.marshDamageReduction then
				vals2 = self.gearLevel.marshDamageReduction
			end

			return string.format("늪 안에 선 아군은 받는 피해가 %d%% 줄어듭니다. (Lv.%d)", math.floor(vals2 * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		panelActivationFeedback = false,
		name = "고대 부메랑 (Ancient Boomerang)",
		every = 5,
		iconW = 32,
		id = "70",
		icon = "src/sprites/icons/relics icon/item icons/70 Ancient Boomerang.png",
		key = "AncientBoomerang",
		iconH = 32,
		type = "BATTLE",
		maxLevel = 2,
		effect = "원거리 아군의 기본 공격 5번째마다 부메랑이 날아가, 대상까지 가는 길과 돌아오는 길의 모든 적에게 {atk.png}의 50% 피해를 줍니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 4,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"원거리",
			"일직선",
			"물량 정리"
		},
		atkRatio = {
			0.5,
			0.8
		},
		gearLevel = {
			atkRatio = 1.1
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))
			vals = self.atkRatio or {
				0.5,
				0.8
			}
			vals2 = vals[math.min(level, #vals)]

			if level > #vals and self.gearLevel and self.gearLevel.atkRatio then
				vals2 = self.gearLevel.atkRatio
			end

			return string.format("원거리 아군의 기본 공격 5번째마다 부메랑이 날아가, 대상까지 가는 길과 돌아오는 길의 모든 적에게 {atk.png}의 %d%% 피해를 줍니다. (Lv.%d)", math.floor(vals2 * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 10,
		rarity = "L",
		holdCount = 2,
		name = "익사자의 홀 (Drowned Scepter)",
		squadCooldown = 8,
		key = "DrownedScepter",
		iconW = 32,
		id = "72",
		icon = "src/sprites/icons/relics icon/item icons/72 Drowned Scepter.png",
		iconH = 32,
		type = "BATTLE",
		maxLevel = 1,
		effect = "늪 안에 선 아군이 스킬을 쓰면, 같은 늪 안의 적 2명이 진흙에 발이 빠져 1초 동안 멈춥니다. 부대 전체 8초에 한 번. 보스는 빠지지 않습니다.",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		holdDuration = 1,
		stage = 4,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			10
		},
		buildTypes = {
			"늪 전투",
			"스킬",
			"진흙 갑옷·굳히는 가루와 세트"
		},
		gearLevel = {
			holdDuration = 1.5
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))

			local dur = tonumber(self.holdDuration) or 1

			if level > (self.maxLevel or 1) and self.gearLevel and self.gearLevel.holdDuration then
				dur = self.gearLevel.holdDuration
			end

			local text = string.format("늪 안에 선 아군이 스킬을 쓰면, 같은 늪 안의 적 2명이 진흙에 발이 빠져 %s초 동안 멈춥니다. 부대 전체 8초에 한 번. 보스는 빠지지 않습니다.", dur == math.floor(dur) and string.format("%d", dur) or string.format("%.1f", dur))

			if level > (self.maxLevel or 1) then
				text = text .. string.format(" (Lv.%d)", level)
			end

			return text
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		rarity = "U",
		panelActivationFeedback = false,
		name = "유황 바람 (Brimstone Gust)",
		price = 4,
		key = "BrimstoneGust",
		iconW = 32,
		id = "75",
		icon = "src/sprites/icons/relics icon/item icons/75 Brimstone Gust.png",
		iconH = 32,
		pushDistance = 40,
		type = "BATTLE",
		maxLevel = 2,
		effect = "적이 처음 {hp.png} 30% 이하가 되면 유황 바람에 뒤로 40 밀려납니다. 보스는 밀리지 않습니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 5,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"자폭 대응",
			"적 위치 조작"
		},
		hpThreshold = {
			0.3,
			0.4
		},
		gearLevel = {
			hpThreshold = 0.5
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))
			vals = self.hpThreshold or {
				0.3,
				0.4
			}
			vals2 = vals[math.min(level, #vals)]

			if level > #vals and self.gearLevel and self.gearLevel.hpThreshold then
				vals2 = self.gearLevel.hpThreshold
			end

			return string.format("적이 처음 {hp.png} %d%% 이하가 되면 유황 바람에 뒤로 %d 밀려납니다. 보스는 밀리지 않습니다. (Lv.%d)", math.floor(vals2 * 100 + 0.5), self.pushDistance or 40, level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		iconH = 32,
		name = "악마의 서약 (Demon Pact)",
		key = "DemonPact",
		iconW = 32,
		id = "76",
		icon = "src/sprites/icons/relics icon/item icons/76 Demon Pact.png",
		type = "BATTLE",
		maxLevel = 2,
		effect = "액티브 스킬이 있는 아군 중 {atk.png}이 높은 2명의 첫 스킬이 처음부터 준비됩니다. 대신 처음 사용할 때 각자 현재 {hp.png}의 15%를 바칩니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 5,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"선스킬",
			"저체력",
			"위험 보상"
		},
		hpCost = {
			0.15,
			0.1
		},
		gearLevel = {
			hpCost = 0.05
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))
			vals = self.hpCost or {
				0.15,
				0.1
			}
			vals2 = vals[math.min(level, #vals)]

			if level > #vals and self.gearLevel and self.gearLevel.hpCost then
				vals2 = self.gearLevel.hpCost
			end

			return string.format("액티브 스킬이 있는 아군 중 {atk.png}이 높은 2명의 첫 스킬이 처음부터 준비됩니다. 대신 처음 사용할 때 각자 현재 {hp.png}의 %d%%를 바칩니다. (Lv.%d)", math.floor(vals2 * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 10,
		rarity = "L",
		name = "방폭 방패 (Blast Shield)",
		iconH = 32,
		key = "BlastShield",
		iconW = 32,
		id = "78",
		icon = "src/sprites/icons/relics icon/item icons/78 Blast Shield.png",
		type = "BATTLE",
		maxLevel = 1,
		effect = "적의 자폭이 아군에게 주는 피해는 25% 감소하고, 다른 적에게 주는 피해는 25% 증가합니다.",
		cooldownSec = 0,
		currency = "정수",
		enemyBonus = 0.25,
		allyCut = 0.25,
		initiallyUnlocked = true,
		stage = 5,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			10
		},
		buildTypes = {
			"적 자폭 역이용",
			"밀집 견제"
		},
		gearLevel = {
			allyCut = 0.35,
			enemyBonus = 0.35
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))
			vals = level > (self.maxLevel or 1) and self.gearLevel or {}

			return string.format("적의 자폭이 아군에게 주는 피해는 %d%% 감소하고, 다른 적에게 주는 피해는 %d%% 증가합니다.%s", math.floor((vals.allyCut or self.allyCut or 0.25) * 100 + 0.5), math.floor((vals.enemyBonus or self.enemyBonus or 0.25) * 100 + 0.5), level > (self.maxLevel or 1) and string.format(" (Lv.%d)", level) or "")
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 2,
		rarity = "C",
		name = "자석 장화 (Magnet Boots)",
		iconH = 32,
		key = "MagnetBoots",
		iconW = 32,
		id = "79",
		icon = "src/sprites/icons/relics icon/item icons/79 Magnet Boots.png",
		type = "BATTLE",
		maxLevel = 3,
		effect = "아군이 적에게 밀려나거나 던져지는 거리가 40% 줄어듭니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 6,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			2,
			3,
			4
		},
		buildTypes = {
			"강제 이동 대응",
			"재교전"
		},
		knockbackReduction = {
			0.4,
			0.6,
			0.8
		},
		gearLevel = {
			knockbackReduction = 0.9
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))
			vals = self.knockbackReduction or {
				0.4,
				0.6,
				0.8
			}
			vals2 = vals[math.min(level, #vals)]

			if level > #vals and self.gearLevel and self.gearLevel.knockbackReduction then
				vals2 = self.gearLevel.knockbackReduction
			end

			return string.format("아군이 적에게 밀려나거나 던져지는 거리가 %d%% 줄어듭니다. (Lv.%d)", math.floor(vals2 * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		panelActivationFeedback = false,
		name = "질풍검 (Gale Sword)",
		key = "GaleSword",
		iconW = 32,
		id = "82",
		icon = "src/sprites/icons/relics icon/item icons/82 Gale Sword.png",
		iconH = 32,
		type = "BATTLE",
		maxLevel = 2,
		effect = "근접 아군은 가까이 때릴 적이 없으면, 4초마다 멀리 있는 적에게 {atk.png} 90%의 공간 참격을 날립니다. 반대 레인도 공격할 수 있습니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 6,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"근접",
			"빈 레인 지원",
			"사거리 보완"
		},
		atkRatio = {
			0.9,
			1.4
		},
		gearLevel = {
			atkRatio = 1.9
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))
			vals = self.atkRatio or {
				0.9,
				1.4
			}
			vals2 = vals[math.min(level, #vals)]

			if level > #vals and self.gearLevel and self.gearLevel.atkRatio then
				vals2 = self.gearLevel.atkRatio
			end

			return string.format("근접 아군은 가까이 때릴 적이 없으면, 4초마다 멀리 있는 적에게 {atk.png} %d%%의 공간 참격을 날립니다. 반대 레인도 공격할 수 있습니다. (Lv.%d)", math.floor(vals2 * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		crossCount = 2,
		rarity = "R",
		price = 7,
		name = "어두운 두건 (Dark Hood)",
		iconH = 32,
		key = "ShadowWing",
		iconW = 32,
		id = "83",
		icon = "src/sprites/icons/relics icon/item icons/83 Dark Hood.png",
		type = "BATTLE",
		maxLevel = 1,
		effect = "한쪽 레인에 적이 없어지면, 그곳의 근접 아군 최대 2명이 1초 뒤 반대 레인으로 건너갑니다. 전투당 한 번 작동합니다.",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = 6,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			7
		},
		buildTypes = {
			"한쪽 승리 후 지원",
			"두 레인 운영"
		},
		gearLevel = {
			crossCount = 3
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))

			local count = self.crossCount or 2

			if level > (self.maxLevel or 1) and self.gearLevel and self.gearLevel.crossCount then
				count = self.gearLevel.crossCount
			end

			local text = string.format("한쪽 레인에 적이 없어지면, 그곳의 근접 아군 최대 %d명이 1초 뒤 반대 레인으로 건너갑니다. 전투당 한 번 작동합니다.", count)

			if level > (self.maxLevel or 1) then
				text = text .. string.format(" (Lv.%d)", level)
			end

			return text
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 10,
		rarity = "L",
		panelActivationFeedback = false,
		name = "균열의 별 (Rift Star)",
		key = "RiftStar",
		iconW = 32,
		id = "84",
		icon = "src/sprites/icons/relics icon/item icons/84 Rift Star.png",
		iconH = 32,
		type = "BATTLE",
		maxLevel = 1,
		effect = "반대 레인에서 날아오는 적 공격이 아군에게 주는 피해는 25% 감소하고, 아군이 반대 레인의 적에게 주는 피해는 25% 증가합니다.",
		cooldownSec = 0,
		currency = "정수",
		enemyBonus = 0.25,
		allyCut = 0.25,
		initiallyUnlocked = true,
		stage = 6,
		typeKo = TYPE_LABELS.BATTLE.ko,
		prices = {
			10
		},
		buildTypes = {
			"레인 교차",
			"원거리",
			"중앙 발판·질풍검 연계"
		},
		gearLevel = {
			allyCut = 0.35,
			enemyBonus = 0.35
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.floor(tonumber(level) or 1))
			vals = level > (self.maxLevel or 1) and self.gearLevel or {}

			return string.format("반대 레인에서 날아오는 적 공격이 아군에게 주는 피해는 %d%% 감소하고, 아군이 반대 레인의 적에게 주는 피해는 %d%% 증가합니다.%s", math.floor((vals.allyCut or self.allyCut or 0.25) * 100 + 0.5), math.floor((vals.enemyBonus or self.enemyBonus or 0.25) * 100 + 0.5), level > (self.maxLevel or 1) and string.format(" (Lv.%d)", level) or "")
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 3,
		rarity = "C",
		iconH = 32,
		name = "전사 훈련서 (Warrior Manual)",
		key = "WarriorTraining",
		iconW = 32,
		id = "31",
		icon = "src/sprites/icons/relics icon/item icons/31 Warrior Manual.png",
		type = "TRAINING",
		maxLevel = 3,
		effect = "전사 계열의 {hp.png} +6%. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.TRAINING.ko,
		prices = {
			3,
			4,
			5
		},
		buildTypes = {
			"전사",
			"체력",
			"전열"
		},
		maxHpBonus = {
			0.06,
			0.12,
			0.18
		},
		gearLevel = {
			maxHpBonus = 0.24
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(tonumber(level or 1) or 1, 3))

			return string.format("전사 계열의 {hp.png} +%d%%. (Lv.%d)", math.floor((self.maxHpBonus[level] or 0) * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 3,
		rarity = "C",
		iconW = 32,
		name = "궁수 훈련서 (Archer Manual)",
		iconH = 32,
		key = "ArcherTraining",
		id = "32",
		icon = "src/sprites/icons/relics icon/item icons/32 Archer Manual.png",
		type = "TRAINING",
		maxLevel = 3,
		effect = "궁수 계열의 {aspd.png} +5%. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.TRAINING.ko,
		prices = {
			3,
			4,
			5
		},
		buildTypes = {
			"궁수",
			"공격속도",
			"기본 공격"
		},
		aspdBonus = {
			0.05,
			0.1,
			0.15
		},
		gearLevel = {
			aspdBonus = 0.2
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(tonumber(level or 1) or 1, 3))

			return string.format("궁수 계열의 {aspd.png} +%d%%. (Lv.%d)", math.floor((self.aspdBonus[level] or 0) * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 3,
		rarity = "C",
		iconH = 32,
		name = "창병 훈련서 (Spearman Manual)",
		key = "SpearmanTraining",
		iconW = 32,
		id = "33",
		icon = "src/sprites/icons/relics icon/item icons/33 Spearman Manual.png",
		type = "TRAINING",
		maxLevel = 3,
		effect = "창병 계열의 {atk.png} +6%. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.TRAINING.ko,
		prices = {
			3,
			4,
			5
		},
		buildTypes = {
			"창병",
			"공격력",
			"화력"
		},
		atkBonus = {
			0.06,
			0.12,
			0.18
		},
		gearLevel = {
			atkBonus = 0.24
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(tonumber(level or 1) or 1, 3))

			return string.format("창병 계열의 {atk.png} +%d%%. (Lv.%d)", math.floor((self.atkBonus[level] or 0) * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 3,
		rarity = "C",
		iconW = 32,
		name = "마법사 훈련서 (Mage Manual)",
		iconH = 32,
		key = "MageTraining",
		id = "34",
		icon = "src/sprites/icons/relics icon/item icons/34 Mage Manual.png",
		type = "TRAINING",
		maxLevel = 3,
		effect = "마법사 계열의 {atk.png} +5%, {aspd.png} +4%. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.TRAINING.ko,
		prices = {
			3,
			4,
			5
		},
		buildTypes = {
			"마법사",
			"공격력",
			"공격속도"
		},
		atkBonus = {
			0.05,
			0.1,
			0.15
		},
		aspdBonus = {
			0.04,
			0.08,
			0.12
		},
		gearLevel = {
			aspdBonus = 0.16,
			atkBonus = 0.2
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(tonumber(level or 1) or 1, 3))

			return string.format("마법사 계열의 {atk.png} +%d%%, {aspd.png} +%d%%. (Lv.%d)", math.floor((self.atkBonus[level] or 0) * 100 + 0.5), math.floor((self.aspdBonus[level] or 0) * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 3,
		rarity = "C",
		iconH = 32,
		name = "기병 훈련서 (Cavalry Manual)",
		key = "CavalryTraining",
		iconW = 32,
		id = "35",
		icon = "src/sprites/icons/relics icon/item icons/35 Cavalry Manual.png",
		type = "TRAINING",
		maxLevel = 3,
		effect = "기병 계열의 {hp.png}와 {atk.png} +4%. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.TRAINING.ko,
		prices = {
			3,
			4,
			5
		},
		buildTypes = {
			"기병",
			"체력",
			"공격력"
		},
		maxHpBonus = {
			0.04,
			0.08,
			0.12
		},
		atkBonus = {
			0.04,
			0.08,
			0.12
		},
		gearLevel = {
			maxHpBonus = 0.16,
			atkBonus = 0.16
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(tonumber(level or 1) or 1, 3))

			return string.format("기병 계열의 {hp.png}와 {atk.png} +%d%%. (Lv.%d)", math.floor((self.atkBonus[level] or 0) * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 3,
		rarity = "C",
		iconH = 32,
		name = "결투사 훈련서 (Duelist Manual)",
		key = "DuelistTraining",
		iconW = 32,
		id = "36",
		icon = "src/sprites/icons/relics icon/item icons/36 Duelist Manual.png",
		type = "TRAINING",
		maxLevel = 3,
		effect = "결투사 계열의 {atk.png} +6%. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.TRAINING.ko,
		prices = {
			3,
			4,
			5
		},
		buildTypes = {
			"결투사",
			"공격력",
			"단일 화력"
		},
		atkBonus = {
			0.06,
			0.12,
			0.18
		},
		gearLevel = {
			atkBonus = 0.24
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(tonumber(level or 1) or 1, 3))

			return string.format("결투사 계열의 {atk.png} +%d%%. (Lv.%d)", math.floor((self.atkBonus[level] or 0) * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		engagementDuration = 6,
		name = "방패술 교본 (Shield Manual)",
		maxLevel = 2,
		key = "ShieldManual",
		iconW = 32,
		id = "37",
		icon = "src/sprites/icons/relics icon/item icons/37 Shield Manual.png",
		iconH = 32,
		type = "TRAINING",
		effect = "전사 계열이 첫 교전 후 6초 동안 받는 피해가 10% 감소합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		initiallyUnlocked = false,
		typeKo = TYPE_LABELS.TRAINING.ko,
		prices = {
			4,
			6
		},
		damageReduction = {
			0.1,
			0.18
		},
		gearLevel = {
			damageReduction = 0.26
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(tonumber(level or 1) or 1, 2))

			return string.format("전사 계열이 첫 교전 후 6초 동안 받는 피해가 %d%% 감소합니다. (Lv.%d)", math.floor((self.damageReduction[level] or 0) * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	},
	{
		price = 4,
		rarity = "U",
		reloadDuration = 2,
		name = "속사 교본 (Rapid Fire Manual)",
		iconH = 32,
		key = "RapidFireManual",
		iconW = 32,
		id = "38",
		icon = "src/sprites/icons/relics icon/item icons/38 Rapid Fire Manual.png",
		type = "TRAINING",
		maxLevel = 2,
		effect = "궁수 계열은 3초 동안 {aspd.png} +90%, 이후 2초간 재장전합니다. (Lv.1)",
		cooldownSec = 0,
		currency = "정수",
		burstDuration = 3,
		initiallyUnlocked = true,
		stage = "all",
		typeKo = TYPE_LABELS.TRAINING.ko,
		prices = {
			4,
			6
		},
		buildTypes = {
			"짧은 집중 사격",
			"전열이 버티는 재장전",
			"공격 횟수형 각인"
		},
		attackSpeedBonus = {
			0.9,
			1.2
		},
		gearLevel = {
			attackSpeedBonus = 1.5
		},
		getEffectDescription = function (self, level)
			level = math.max(1, math.min(tonumber(level or 1) or 1, 2))

			return string.format("궁수 계열은 3초 동안 {aspd.png} +%d%%, 이후 2초간 재장전합니다. (Lv.%d)", math.floor(self.attackSpeedBonus[level] * 100 + 0.5), level)
		end,
		updateEffectString = function (self)
			self.effect = self:getEffectDescription(self.level)
		end
	}
}
local WEIGHTS = {
	{
		max = 4,
		min = 1,
		w = {
			U = 15,
			C = 85,
			L = 0,
			R = 0
		}
	},
	{
		max = 10,
		min = 5,
		w = {
			U = 25,
			C = 70,
			L = 0,
			R = 5
		}
	},
	{
		max = 14,
		min = 11,
		w = {
			U = 30,
			C = 62,
			L = 0,
			R = 8
		}
	},
	{
		max = 20,
		min = 15,
		w = {
			U = 36,
			C = 52,
			L = 1,
			R = 11
		}
	},
	{
		min = 21,
		max = math.huge,
		w = {
			U = 40,
			C = 45,
			L = 2,
			R = 13
		}
	}
}

-- Two item references are the same item when their ids match (as strings,
-- or numerically when both parse) or their keys match as strings.
local function sameItem(a, b)
	if not a or not b then
		return false
	end
	if a.id ~= nil and b.id ~= nil then
		if tostring(a.id) == tostring(b.id) then
			return true
		end
		local na, nb = tonumber(a.id), tonumber(b.id)
		if na and nb and na == nb then
			return true
		end
	end
	return a.key ~= nil and b.key ~= nil and tostring(a.key) == tostring(b.key)
end

-- Extra levels granted by equipped gear, per item type.
local gearState = { BATTLE = 0, TRAINING = 0 }

-- Lazily built lookup of catalogue items by id and by key.
local indexByIdOrKey = nil

local function resolveItem(item)
	if not indexByIdOrKey then
		indexByIdOrKey = {}
		for _, it in ipairs(items) do
			indexByIdOrKey[it.key] = it
			indexByIdOrKey[it.id] = it
		end
	end
	return indexByIdOrKey[item.id] or indexByIdOrKey[item.key] or item
end

local function maxLevelOf(item, other)
	return math.max(1, math.floor(tonumber(other.maxLevel or item.maxLevel) or 1))
end

function M.weightsForWave(wave)
	wave = tonumber(wave or 1) or 1
	for _, band in ipairs(WEIGHTS) do
		if band.min <= wave and wave <= band.max then
			return band.w
		end
	end
	return WEIGHTS[#WEIGHTS].w
end

function M.owns(list, item)
	for _, owned in ipairs(type(list) == "table" and list or {}) do
		if sameItem(owned, item) then
			return true
		end
	end
	return false
end

function M.setGearBonus(battle, training)
	gearState.BATTLE = math.max(0, math.floor(tonumber(battle) or 0))
	gearState.TRAINING = math.max(0, math.floor(tonumber(training) or 0))
end

-- Runs fn with a temporary gear bonus, restoring the previous one after.
function M.withGearBonus(battle, training, fn, ...)
	local savedBattle, savedTraining = gearState.BATTLE, gearState.TRAINING
	M.setGearBonus(battle, training)
	local ok, result = pcall(fn, ...)
	gearState.TRAINING = savedTraining
	gearState.BATTLE = savedBattle
	if not ok then
		error(result, 0)
	end
	return result
end

function M.gearBonusOf(item)
	if type(item) ~= "table" or item._peddler then
		return 0
	end
	local resolved = resolveItem(item)
	local bonus = gearState[resolved.type or item.type] or 0
	if bonus <= 0 then
		return 0
	end
	local base = math.max(1, math.floor(tonumber(item.level) or 1))
	return math.max(0, math.min(maxLevelOf(item, resolved) + (resolved.gearLevel and 1 or 0), base + bonus) - base)
end

function M.levelOf(item)
	return math.max(1, math.floor(tonumber(item and item.level) or 1)) + M.gearBonusOf(item)
end

-- Effective value of a per-level stat: once the gear bonus pushes the
-- level past the item's max level, the gearLevel override wins.
function M.levelValue(item, field, values)
	if type(item) == "table" then
		local resolved = resolveItem(item)
		local level = M.levelOf(item)
		if maxLevelOf(item, resolved) < level and resolved.gearLevel and resolved.gearLevel[field] ~= nil then
			return resolved.gearLevel[field]
		end
		if type(values) == "table" then
			return values[math.max(1, math.min(#values, level))] or values[#values]
		end
	end
	if type(values) == "table" then
		return values[1]
	end
	return values
end

function M.isMaxed(itemOrId, ownedList)
	if not ownedList then
		return false
	end
	local item = type(itemOrId) == "table" and itemOrId or M.getById(itemOrId)
	if not item then
		return false
	end
	local maxLvl = math.max(1, math.floor(tonumber(item.maxLevel) or 1))
	for _, owned in ipairs(ownedList) do
		if sameItem(owned, item) then
			return maxLvl <= math.max(1, math.floor(tonumber(owned.level) or 1))
		end
	end
	return false
end

function M.isAvailableInEdition(item)
	if not item then
		return false
	end
	return item.key ~= "NecklaceOfUnity" or not _G.isDemoMode or not _G.isDemoMode()
end

function M.isMetaUnlocked(item)
	if not item then
		return false
	end
	if item.initiallyUnlocked ~= false then
		return true
	end
	local bf = rawget(_G, "battlefield")
	if bf and bf.sandboxMode then
		return true
	end
	local upgrade = package.loaded["src.ui.upgrade"]
	return type(upgrade) == "table"
		and type(upgrade.isUnlockNodeOwned) == "function"
		and upgrade.isUnlockNodeOwned("item", item.id) == true
end

function M.isAvailableForStage(item, stage)
	if not M.isAvailableInEdition(item) or not M.isMetaUnlocked(item) then
		return false
	end
	local st = item.stage
	if st == nil or st == "all" or st == "모두" then
		return true
	end
	return tonumber(st) ~= nil and tonumber(st) == (tonumber(stage) or 1)
end

-- Builds a shop offer of `count` items for `wave`: rarity is rolled from
-- the wave band's weights, duplicates and maxed/unavailable items are
-- filtered out, and a fixed item (by id) can be pinned to slot 1.
function M.offer(count, wave, ownedList, fixedId, stage, forceAll)
	count = math.max(1, math.floor(tonumber(count or 3) or 3))
	local weights = M.weightsForWave(wave)
	local fixed = M.getById(fixedId)
	local fixedPos = fixed and 1 or nil
	local function rollRarity()
		local total = weights.C + weights.U + weights.R + weights.L
		if total <= 0 then
			return "C"
		end
		local remaining = love.math.random() * total
		local function take(key)
			if remaining < weights[key] then
				return true
			end
			remaining = remaining - weights[key]
			return false
		end
		if take("C") then
			return "C"
		end
		if take("U") then
			return "U"
		end
		if take("R") then
			return "R"
		end
		return "L"
	end
	if fixed and (not M.isAvailableInEdition(fixed) or M.isMaxed(fixed, ownedList)
		or (forceAll ~= true and not M.isAvailableForStage(fixed, stage))) then
		fixed, fixedPos = nil, nil
	end
	local result, used = {}, {}
	if fixed then
		used[fixed.id] = true
	end
	for pos = 1, count do
		if not fixed or pos ~= fixedPos then
			local pools = { C = {}, U = {}, R = {}, L = {} }
			for _, it in ipairs(items) do
				if not used[it.id] and not M.isMaxed(it, ownedList) and M.isAvailableForStage(it, stage)
					and pools[it.rarity] then
					table.insert(pools[it.rarity], it)
				end
			end
			local pool = pools[rollRarity()]
			if not pool or #pool == 0 then
				for _, r in ipairs({ "C", "U", "R", "L" }) do
					if #pools[r] > 0 then
						pool = pools[r]
						break
					end
				end
			end
			if pool and #pool > 0 then
				local picked = pool[love.math.random(1, #pool)]
				result[pos] = picked
				used[picked.id] = true
			end
		else
			result[pos] = fixed
		end
	end
	return result
end

function M.getAll()
	return items
end

function M.getById(idOrKey)
	if not idOrKey then
		return nil
	end
	for _, it in ipairs(items) do
		if it.id == idOrKey or it.key == idOrKey then
			return it
		end
	end
	return nil
end

function M.getIcon(item)
	if not item or not item.icon then
		return nil
	end
	if item.proceduralIcon == "crown_of_blades" and not love.filesystem.getInfo(item.icon) then
		return require("src.ui.effects").crown_of_blades.getIcon()
	end
	local cached = iconCache[item.icon]
	if cached ~= nil then
		return cached or nil
	end
	if not love.filesystem.getInfo(item.icon) then
		iconCache[item.icon] = false
		return nil
	end
	local ok, img = pcall(love.graphics.newImage, item.icon)
	if not ok or not img then
		iconCache[item.icon] = false
		return nil
	end
	img:setFilter("nearest", "nearest")
	iconCache[item.icon] = img
	return img
end

function M.getIconData(item)
	if not item or not item.icon then
		return nil
	end
	if item.proceduralIcon == "crown_of_blades" and not love.filesystem.getInfo(item.icon) then
		local _, data = require("src.ui.effects").crown_of_blades.getIcon()
		return data
	end
	local cached = iconDataCache[item.icon]
	if cached ~= nil then
		return cached or nil
	end
	if not love.filesystem.getInfo(item.icon) then
		iconDataCache[item.icon] = false
		return nil
	end
	local ok, data = pcall(love.image.newImageData, item.icon)
	if not ok or not data then
		iconDataCache[item.icon] = false
		return nil
	end
	iconDataCache[item.icon] = data
	return data
end

function M.getRarity(item)
	local r = item and item.rarity and RARITIES[item.rarity]
	if r then
		return r.label, r.color
	end
	return item and item.rarity or "", { 1, 1, 1, 1 }
end

function M.getType(item)
	if not item then
		return TYPE_LABELS.BATTLE.ko, TYPE_LABELS.BATTLE.en
	end
	local t = TYPE_LABELS[item.type or "BATTLE"] or TYPE_LABELS.BATTLE
	return t.ko, t.en
end

function M.activate(item, a, b)
	if not item or type(item.apply) ~= "function" then
		return
	end
	return item:apply(a, b)
end

-- Aggregates the basic-training items (ids 31-36, one per unit symbol)
-- owned in `ownedList` into hp/atk/aspd bonuses for `unit`. A unit with
-- random option 26 counts as every symbol.
function M.getBasicTrainingBonuses(unit, ownedList)
	local out = {}
	if not unit or type(ownedList) ~= "table" then
		return out
	end
	local has26 = false
	if not (unit.isSummon or unit.isClone or unit.isShadowMinion or unit.isUndyingSoul or unit.isFireSpirit
		or unit.isFlameSpirit or unit.isTower or unit.isDecoyDummy or unit.isGuardianGolem or unit.isHusk) then
		local opts = unit.randomOptions or (unit.randomOption and { unit.randomOption }) or {}
		for _, o in ipairs(opts) do
			if tostring(o.id) == "26" then
				has26 = true
				break
			end
		end
	end
	for i, sym in ipairs({ "W", "A", "S", "M", "H", "D" }) do
		if has26 or unit.sym == sym then
			local item = M.getById(tostring(30 + i))
			for _, owned in ipairs(ownedList) do
				if sameItem(owned, item) then
					out[#out + 1] = {
						hp = item.maxHpBonus and M.levelValue(owned, "maxHpBonus", item.maxHpBonus) or 0,
						atk = item.atkBonus and M.levelValue(owned, "atkBonus", item.atkBonus) or 0,
						aspd = item.aspdBonus and M.levelValue(owned, "aspdBonus", item.aspdBonus) or 0,
					}
					break
				end
			end
		end
	end
	return out
end

return M
