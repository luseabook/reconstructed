-- skill.lua 还原（由 LuaJIT 字节码反编译 + 对照反汇编手工修正）
-- 原文件: Slotbound-iOS/src/data/skill.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 技能静态数据与单位技能查询。definitions 是全部技能定义
--           （含 effects/runtime），byOwner 按单位身份键（子类/名字/符号等）
--           索引其可拥有的技能 id；其余函数按单位查技能、判断攻击/治疗/
--           主动技能，并把主技能的展示信息写入单位（applyToUnit）。

local M = {}

local language = require("src.data.language")

M.definitions = {
		guard_stance = {
			name = "방어 태세",
			description = "방패를 들어 1초 동안 모든 피해를 막습니다.",
			ownerKey = "MiniSwordMan02",
			id = "guard_stance",
			owner = "병사",
			duration = 1,
			cooldown = 4,
			icon = "src/sprites/icons/skills/01GuardStance.png",
			category = "defense",
			activationType = "active",
			target = "self",
			nameEn = "Guard Stance",
			effects = {
				invulnerable = true
			},
			runtime = {
				hpBarLiftBars = 1,
				alwaysShowBarInBattle = true,
				showBarInBattle = true,
				suppressAttackWhileActive = true,
				activeAnim = "shield",
				duration = 1,
				cooldown = 4,
				invulnerableWhilePrecast = false,
				triggerRangePadding = 6,
				requireNearbyEnemy = true,
				preDuration = 0,
				minRank = 2,
				invulnerableWhileActive = true,
				kind = "ShieldWall"
			}
		},
		counter_stance = {
			name = "반격 태세",
			description = "방패를 들어 1.5초 동안 모든 피해를 막고, 공격한 적에게 피해를 반사합니다.",
			ownerKey = "MiniSwordMan03",
			id = "counter_stance",
			owner = "기사",
			duration = 1.5,
			cooldown = 4,
			icon = "src/sprites/icons/skills/02CounterStance.png",
			category = "defense_counter",
			activationType = "active",
			target = "self",
			nameEn = "Counter Stance",
			effects = {
				reflect = true,
				invulnerable = true
			},
			runtime = {
				hpBarLiftBars = 1,
				alwaysShowBarInBattle = true,
				showBarInBattle = true,
				suppressAttackWhileActive = true,
				activeAnim = "shield",
				duration = 1.5,
				cooldown = 4,
				invulnerableWhilePrecast = false,
				triggerRangePadding = 6,
				requireNearbyEnemy = true,
				preDuration = 0,
				minRank = 3,
				invulnerableWhileActive = true,
				kind = "CounterStance",
				reflectFrac = 1
			}
		}
	}
M.definitions.holy_barrier = {
	name = "신성 보호막",
	maxTargets = 1,
	ownerKey = "성기사",
	id = "holy_barrier",
	owner = "성기사",
	duration = 1,
	cooldown = 5,
	description = "방패를 들어 1초 동안 모든 피해를 막고, 막은 피해만큼 {hp.png}이 가장 낮은 아군 1명에게 3초간 보호막을 부여합니다.",
	category = "defense_support",
	icon = "src/sprites/icons/skills/52HolyBarrier.png",
	activationType = "active",
	target = "self_ally",
	nameEn = "Holy Barrier",
	effects = {
		shieldDamageRatio = 1,
		shieldDuration = 3,
		shieldMaxHpRatio = 0.4,
		invulnerable = true
	},
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		suppressAttackWhileActive = true,
		activeAnim = "shield",
		duration = 1,
		cooldown = 5,
		invulnerableWhilePrecast = false,
		triggerRangePadding = 6,
		requireNearbyEnemy = true,
		preDuration = 0,
		minRank = 2,
		invulnerableWhileActive = true,
		kind = "ShieldWall",
		maxTargets = 1
	}
}
M.definitions.flame_eruption = {
	name = "화염 분출",
	maxTargets = 3,
	ownerKey = "염투사",
	id = "flame_eruption",
	owner = "염투사",
	duration = 3,
	cooldown = 5,
	description = "검을 땅에 꽂아 불길을 솟구치게 해 최대 3명에게 각각 {atk.png} 110% 피해를 입히고 {fire.png}을 부여합니다.",
	category = "aoe_dot",
	icon = "src/sprites/icons/skills/53FlameEruption.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Flame Eruption",
	effects = {
		burnDuration = 3,
		burnTickMul = 0.15
	},
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1.1,
		activeAnim = "attack2",
		cooldown = 5,
		minRank = 2,
		radius = 110,
		kind = "FlameEruption",
		maxTargets = 3
	}
}
M.definitions.guardian_oath = {
	name = "수호의 맹세",
	maxTargets = 3,
	ownerKey = "템플러",
	id = "guardian_oath",
	owner = "템플러",
	duration = 3,
	cooldown = 6,
	description = "포효해 자신과 {hp.png}이 가장 낮은 아군 2명이 3초 동안 템플러 최대 {hp.png}의 40% 보호막을 공유합니다.",
	category = "defense_support",
	icon = "src/sprites/icons/skills/54GuardianOath.png",
	activationType = "active",
	target = "self_ally",
	nameEn = "Guardian Oath",
	effects = {
		shieldMaxHpRatio = 0.4,
		shieldDuration = 3
	},
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.18,
		activeAnim = "attack2",
		duration = 3,
		cooldown = 6,
		minRank = 3,
		kind = "GuardianOath",
		maxTargets = 3
	}
}
M.definitions.combustion_blast = {
	name = "연소 폭발",
	maxTargets = 3,
	ownerKey = "플레어",
	id = "combustion_blast",
	owner = "플레어",
	duration = 3,
	cooldown = 6,
	description = "불꽃을 발사해 최대 3명에게 각각 {atk.png} 100% 피해와 {fire.png}을 부여합니다. 이미 {fire.png}상태인 적은 {fire.png}이 폭발해 {atk.png} 80% 추가 피해를 받습니다.",
	category = "aoe_dot",
	icon = "src/sprites/icons/skills/55CombustionBlast.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Combustion Blast",
	effects = {
		burnDuration = 3,
		explosionMul = 0.8,
		burnTickMul = 0.15
	},
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1,
		activeAnim = "attack3",
		cooldown = 6,
		range = 135,
		minRank = 3,
		radius = 65,
		kind = "CombustionBlast",
		maxTargets = 3
	}
}
M.definitions.condemning_strike = {
	name = "단죄의 일격",
	maxTargets = 1,
	ownerKey = "RarePaladin",
	id = "condemning_strike",
	owner = "팔라딘",
	duration = 2,
	cooldown = 6,
	description = "빛나는 망치로 적을 내려쳐 {atk.png} 180% 피해를 입히고, 2초 동안 스킬 사용을 막습니다.",
	category = "attack_disrupt",
	icon = "src/sprites/icons/skills/72CondemningStrike.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Condemning Strike",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.14,
		activeAnim = "attack3",
		duration = 2,
		cooldown = 6,
		suppressAttackWhileActive = true,
		releaseFrame = 5,
		dmgMul = 1.8,
		range = 40,
		minRank = 2,
		kind = "CondemningStrike",
		maxTargets = 1,
		bossDuration = 1
	}
}
M.definitions.judgments_radiance = {
	name = "심판의 광휘",
	maxTargets = 2,
	ownerKey = "심판관",
	id = "judgments_radiance",
	owner = "심판관",
	duration = 3,
	cooldown = 7,
	description = "망치를 들어 빛을 터뜨려 주변 최대 2명에게 각각 {atk.png} 180% 피해를 입히고, 3초 동안 스킬 사용을 막습니다.",
	category = "attack_disrupt",
	icon = "src/sprites/icons/skills/74JudgmentsRadiance.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Judgment’s Radiance",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.14,
		activeAnim = "attack3",
		duration = 3,
		cooldown = 7,
		suppressAttackWhileActive = true,
		releaseFrame = 5,
		dmgMul = 1.8,
		range = 40,
		minRank = 3,
		kind = "JudgmentsRadiance",
		maxTargets = 2,
		bossDuration = 1.5
	}
}
M.definitions.frost_spike = {
	name = "서리 쐐기",
	maxTargets = 2,
	ownerKey = "서리칼날",
	id = "frost_spike",
	owner = "서리칼날",
	duration = 1,
	cooldown = 6,
	description = "얼음 가시를 솟구쳐 전방 최대 2명에게 각각 {atk.png} 110% 피해를 입히고, 1초간 얼립니다.",
	category = "attack_freeze",
	icon = "src/sprites/icons/skills/73FrostSpike.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Frost Spike",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.18,
		activeAnim = "attack3",
		duration = 1,
		cooldown = 6,
		suppressAttackWhileActive = true,
		releaseFrame = 4,
		kind = "FrostSpike",
		range = 130,
		minRank = 2,
		dmgMul = 1.1,
		maxTargets = 2
	}
}
M.definitions.glacial_shatter = {
	name = "빙하 파쇄",
	maxTargets = 3,
	ownerKey = "빙결여제",
	id = "glacial_shatter",
	owner = "빙결여제",
	duration = 1.5,
	cooldown = 7,
	description = "얼음 덩어리로 전방 최대 3명에게 각각 {atk.png} 80% 피해를 입히고 1.5초간 얼립니다. 덩어리가 깨지면 각각 {atk.png} 70% 추가 피해를 입힙니다.",
	category = "attack_freeze",
	icon = "src/sprites/icons/skills/75GlacialShatter.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Glacial Shatter",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.18,
		activeAnim = "attack2",
		duration = 1.5,
		cooldown = 7,
		suppressAttackWhileActive = true,
		releaseFrame = 4,
		kind = "GlacialShatter",
		range = 130,
		minRank = 3,
		dmgMul = 0.8,
		maxTargets = 3
	}
}
M.definitions.spellblade_vortex = {
	name = "마검 소용돌이",
	maxTargets = 2,
	ownerKey = "마검사",
	id = "spellblade_vortex",
	owner = "마검사",
	duration = 0.8,
	cooldown = 6,
	description = "가장 먼 적에게 마검을 던집니다.\n마검이 회전하며 대상과 그 대상에게 가장 가까운 적 1명에게 피해를 입히고, 그 적을 대상 쪽으로 끌어당깁니다.",
	category = "attack_disrupt",
	icon = "src/sprites/icons/skills/76SpellbladeVortex.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Spellblade Vortex",
	runtime = {
		splashDmgMul = 0.8,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.1,
		activeAnim = "attack2",
		duration = 0.8,
		cooldown = 6,
		suppressAttackWhileActive = true,
		releaseFrame = 3,
		dmgMul = 1.4,
		hpBarLiftBars = 1,
		minRank = 2,
		kind = "SpellbladeVortex",
		maxTargets = 2,
		pullDistance = 50
	}
}
M.definitions.arcane_collapse = {
	name = "마력 붕괴",
	maxTargets = 3,
	ownerKey = "게이즈",
	id = "arcane_collapse",
	owner = "게이즈",
	duration = 1,
	cooldown = 7,
	description = "가장 먼 적에게 초록 구체를 던집니다. 구체가 주변 적 최대 2명을 끌어당긴 뒤 폭발해 각각 {atk.png} 90% 피해를 입힙니다.",
	category = "aoe_disrupt_amplify",
	icon = "src/sprites/icons/skills/77ArcaneCollapse.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Arcane Collapse",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.1,
		activeAnim = "attack3",
		duration = 1,
		cooldown = 7,
		suppressAttackWhileActive = true,
		releaseFrame = 5,
		dmgMul = 0.9,
		minRank = 3,
		radius = 90,
		kind = "ArcaneCollapse",
		maxTargets = 3,
		pullDistance = 50
	}
}
M.definitions.shadow_harvest = {
	name = "그림자 수확",
	description = "적을 처치하면 그림자를 흡수해\n2초 동안 자신의 최대 {hp.png} 15% 만큼 보호막을 얻습니다.",
	ownerKey = "암검사",
	id = "shadow_harvest",
	owner = "암검사",
	duration = 2,
	cooldown = 0,
	icon = "src/sprites/icons/skills/78ShadowHarvest.png",
	category = "lethal_survival",
	cooldownLabel = "passive",
	activationType = "passive",
	target = "self",
	nameEn = "Shadow Harvest",
	effects = {
		shieldMaxHpRatio = 0.15
	},
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		minRank = 2,
		duration = 2,
		kind = "ShadowHarvest",
		cooldown = 0,
		internalCooldown = 3
	}
}
M.definitions.ruin_tremor = {
	name = "파멸의 진동",
	maxTargets = 3,
	ownerKey = "마그누스",
	id = "ruin_tremor",
	owner = "마그누스",
	duration = 3,
	cooldown = 5,
	description = "적을 처치하면 발을 굴러 주변 최대 3명에게\n각각 {atk.png} 70% 피해를 입히고 3초간 보호막을 얻습니다.",
	category = "aoe_survival",
	icon = "src/sprites/icons/skills/79RuinTremor.png",
	activationType = "passive",
	target = "self_enemy",
	nameEn = "Ruin Tremor",
	effects = {
		shieldMaxHpRatio = 0.15
	},
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.18,
		activeAnim = "attack3",
		duration = 3,
		cooldown = 5,
		suppressAttackWhileActive = true,
		releaseFrame = 3,
		dmgMul = 0.7,
		minRank = 3,
		radius = 64,
		kind = "RuinTremor",
		maxTargets = 3
	}
}
M.definitions.arrow_rain = {
	name = "화살비",
	maxTargets = 3,
	ownerKey = "암흑사수",
	id = "arrow_rain",
	owner = "암흑사수",
	duration = 0,
	cooldown = 7,
	maxArrows = 3,
	category = "attack_disrupt",
	durationText = "낙하 종료까지",
	activationType = "active",
	description = "화살비를 차례로 떨어뜨려 적을 뒤로 밀어내고,\n한 발마다 {atk.png} 70% 피해를 입힙니다.",
	target = "enemy",
	icon = "src/sprites/icons/skills/80ArrowRain.png",
	nameEn = "Arrow Rain",
	runtime = {
		hpBarLiftBars = 1,
		arrows = 3,
		showBarInBattle = true,
		animationSpeed = 0.09,
		activeAnim = "attack3",
		suppressAttackWhileActive = true,
		cooldown = 7,
		maxTargets = 3,
		alwaysShowBarInBattle = true,
		dmgMul = 0.7,
		minRank = 2,
		kind = "ArrowRain",
		releaseFrame = 12
	}
}
M.definitions.twilight_barrage = {
	name = "황혼 폭우",
	maxTargets = 4,
	ownerKey = "레이븐",
	id = "twilight_barrage",
	owner = "레이븐",
	duration = 0,
	cooldown = 8,
	maxArrows = 5,
	category = "attack_disrupt",
	durationText = "낙하 종료까지",
	activationType = "active",
	description = "화살 폭우를 쏟아내 적들을 밀어내고,\n한 발마다 {atk.png} 60% 피해를 입힙니다.",
	target = "enemy",
	icon = "src/sprites/icons/skills/81TwilightBarrage.png",
	nameEn = "Twilight Barrage",
	runtime = {
		cooldown = 8,
		arrows = 5,
		animationSpeed = 0.09,
		fall = 0.55,
		height = 135,
		style = "twilight",
		gap = 0.16,
		dmgMul = 0.6,
		releaseFrame = 12,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack3",
		suppressAttackWhileActive = true,
		minRank = 3,
		kind = "ArrowRain",
		maxTargets = 4
	}
}
M.definitions.hollow_arrow = {
	maxProjectiles = 2,
	maxTargets = 1,
	ownerKey = "환영사수",
	id = "hollow_arrow",
	owner = "환영사수",
	duration = 0,
	cooldown = 7,
	name = "허상 화살",
	category = "attack_defense",
	durationText = "화살 소멸까지",
	activationType = "active",
	description = "{atk.png} 170% 피해를 주는 큰 환영 화살을 쏩니다.\n날아가며 적의 기본 공격 투사체를 최대 2개 삼켜 더 강해집니다.",
	target = "enemy_projectile",
	icon = "src/sprites/icons/skills/82HollowArrow.png",
	nameEn = "Hollow Arrow",
	runtime = {
		maxProjectiles = 2,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.09,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		cooldown = 7,
		releaseFrame = 8,
		kind = "HollowArrow",
		hpBarLiftBars = 1,
		swallowDmgMul = 0.3,
		minRank = 2,
		dmgMul = 1.7,
		maxTargets = 1
	}
}
M.definitions.devouring_arrow = {
	maxProjectiles = 3,
	maxTargets = 1,
	ownerKey = "미라지",
	id = "devouring_arrow",
	owner = "미라지",
	duration = 0,
	cooldown = 8,
	name = "탐식의 화살",
	category = "attack_defense",
	durationText = "화살 소멸까지",
	activationType = "active",
	description = "{atk.png} 240% 피해를 주는 거대한 환영 화살을 쏩니다.\n날아가며 적의 기본 공격 투사체를 최대 3개 삼켜 더 강해집니다.",
	target = "enemy_projectile",
	icon = "src/sprites/icons/skills/83DevouringArrow.png",
	nameEn = "Devouring Arrow",
	runtime = {
		maxProjectiles = 3,
		sizeStep = 1,
		animationSpeed = 0.09,
		cooldown = 8,
		sheet = "src/sprites/units/ArcherMan/04Legend/03LegendArcherMan_02_01Skill.png",
		style = "devouring",
		dmgMul = 2.4,
		releaseFrame = 8,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		swallowDmgMul = 0.3,
		minRank = 3,
		kind = "HollowArrow",
		maxTargets = 1
	}
}
M.definitions.chain_spear = {
	name = "철쇄 투창",
	maxTargets = 1,
	ownerKey = "흑위병",
	id = "chain_spear",
	owner = "흑위병",
	duration = 0,
	cooldown = 7,
	durationText = "끌어오기 종료까지",
	category = "attack_disrupt",
	description = "가장 먼 적에게 사슬창을 던져\n{atk.png} 150% 피해를 입히고 자신의 앞으로 끌어옵니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/84ChainSpear.png",
	target = "enemy",
	nameEn = "Chain Spear",
	runtime = {
		pullTo = 55,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.1,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		cooldown = 7,
		releaseFrame = 3,
		dmgMul = 1.5,
		hpBarLiftBars = 1,
		range = 180,
		minRank = 2,
		kind = "ChainSpear",
		maxTargets = 1
	}
}
M.definitions.execution_chain = {
	name = "처형 사슬",
	maxTargets = 1,
	ownerKey = "처형자",
	id = "execution_chain",
	owner = "처형자",
	duration = 3,
	cooldown = 7,
	description = "가장 먼 적에게 사슬창을 던져\n{atk.png} 180% 피해를 입히고 자신의 앞으로 끌어옵니다.\n맞은 적은 3초 동안 출혈합니다.",
	category = "attack_disrupt",
	icon = "src/sprites/icons/skills/85ExecutionChain.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Execution Chain",
	runtime = {
		bleedDmgMulPerTick = 0.1,
		hpBarLiftBars = 1,
		animationSpeed = 0.1,
		cooldown = 7,
		bleedDur = 3,
		bleedTickInterval = 0.5,
		style = "execution",
		dmgMul = 1.8,
		releaseFrame = 4,
		pullTo = 55,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		range = 180,
		minRank = 3,
		kind = "ChainSpear",
		maxTargets = 1,
		marker = {
			72,
			72,
			107
		},
		spear = {
			cut = 23,
			row = 16.5,
			chainX = 2.5,
			tip = 31,
			sheet = "src/sprites/units/SpearMan/04Legend/03LegendSpearMan_01_01Projectile.png"
		}
	}
}
M.definitions.spectral_rush = {
	name = "혼령 돌파",
	maxTargets = 3,
	ownerKey = "망령병",
	id = "spectral_rush",
	owner = "망령병",
	duration = 0,
	cooldown = 7,
	durationText = "망령 귀환까지",
	category = "attack_pierce",
	description = "몸에서 망령이 빠져나와 적들을 관통하며\n최대 3명에게 각각 {atk.png} 130% 피해를 입힌 뒤 돌아옵니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/86SpectralRush.png",
	target = "enemy",
	nameEn = "Spectral Rush",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.1,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		cooldown = 7,
		maxTargets = 3,
		dmgMul = 1.3,
		range = 150,
		minRank = 2,
		kind = "SpectralRush",
		releaseFrame = 4
	}
}
M.definitions.spectral_return = {
	name = "망령 회귀",
	maxTargets = 4,
	ownerKey = "SpearRevenant",
	id = "spectral_return",
	owner = "레버넌트",
	duration = 0,
	cooldown = 8,
	durationText = "망령 귀환까지",
	category = "attack_pierce",
	description = "망령이 몸에서 빠져나와 적 최대 4명을 관통해\n각각 {atk.png} 100% 피해를 입히고,\n돌아오며 다시 각각 {atk.png} 80% 피해를 입힙니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/87SpectralReturn.png",
	target = "enemy",
	nameEn = "Spectral Return",
	runtime = {
		returnDmgMul = 0.8,
		animationSpeed = 0.1,
		cooldown = 8,
		sheet = "src/sprites/units/SpearMan/04Legend/03LegendSpearMan_02_01Skill.png",
		style = "revenant",
		anchorY = 23.5,
		anchorX = 18.5,
		dmgMul = 1,
		releaseFrame = 4,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		range = 150,
		minRank = 3,
		kind = "SpectralRush",
		maxTargets = 4,
		streaks = {
			x = 1,
			spear = 19,
			rows = {
				13,
				19,
				17
			}
		}
	}
}
M.definitions.abyssal_ray = {
	name = "심연 광선",
	maxTargets = 1,
	ownerKey = "심연술사",
	id = "abyssal_ray",
	owner = "심연술사",
	duration = 3,
	cooldown = 6,
	durationText = "광선 3초",
	category = "attack_channel",
	description = "점점 강해지는 광선을 3초간 쏘아 총 {atk.png} 480% 피해를 입힙니다.\n대상이 쓰러지면 남은 광선을 다른 적에게 돌립니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/88AbyssalRay.png",
	target = "enemy",
	nameEn = "Abyssal Ray",
	runtime = {
		cooldown = 6,
		windup = 0.4,
		minRank = 2,
		animationSpeed = 0.08,
		releaseFrame = 4,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		swayPeriod = 0.25,
		interval = 0.5,
		beam = 3,
		kind = "AbyssalRay",
		maxTargets = 1,
		steps = {
			0.4,
			0.4,
			0.8,
			0.8,
			1.2,
			1.2
		},
		marker = {
			214,
			182,
			241
		},
		sway = {
			0.35,
			0.6
		}
	}
}
M.definitions.arcane_unleashing = {
	name = "마력 해방",
	maxTargets = 3,
	ownerKey = "아크메이지",
	id = "arcane_unleashing",
	owner = "아크메이지",
	duration = 3,
	cooldown = 6,
	durationText = "광선 3초",
	category = "attack_channel",
	description = "점점 강해지는 세 갈래 광선으로 3초간 총 {atk.png} 660% 피해를 나눠 줍니다.\n적이 적으면 여러 광선을 한 적에게 집중합니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/89ArcaneUnleashing.png",
	target = "enemy",
	nameEn = "Arcane Unleashing",
	runtime = {
		cooldown = 6,
		windup = 0.4,
		minRank = 3,
		animationSpeed = 0.08,
		alwaysShowBarInBattle = true,
		style = "arcane",
		releaseFrame = 4,
		hpBarLiftBars = 1,
		beams = 3,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		swayPeriod = 0.25,
		interval = 0.5,
		beam = 3,
		kind = "AbyssalRay",
		maxTargets = 3,
		steps = {
			0.2,
			0.2,
			0.35,
			0.35,
			0.55,
			0.55
		},
		marker = {
			247,
			247,
			247
		},
		sway = {
			0.35,
			0.6
		}
	}
}
M.definitions.life_siphon = {
	name = "생명 착취",
	maxTargets = 1,
	ownerKey = "흑마법사",
	id = "life_siphon",
	owner = "흑마법사",
	duration = 10,
	cooldown = 6,
	durationText = "구슬 최대 10초",
	category = "attack_heal_support",
	description = "해골탄을 쏘아 {atk.png} 160% 피해를 주고,\n빼앗은 체력의 절반을 구슬에 담습니다.\n구슬은 체력이 70% 이하인 아군을 회복시킵니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/90LifeSiphon.png",
	target = "enemy_ally",
	nameEn = "Life Siphon",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		releaseFrame = 5,
		activeAnim = "attack",
		suppressAttackWhileActive = true,
		cooldown = 6,
		maxOrbs = 1,
		orbLife = 10,
		healBelow = 0.7,
		drainRatio = 0.5,
		minRank = 2,
		kind = "LifeSiphon",
		maxTargets = 1,
		dmgMul = 1.6,
		marker = {
			70,
			204,
			94
		}
	}
}
M.definitions.soul_feast = {
	name = "영혼 연회",
	maxTargets = 2,
	ownerKey = "워록",
	id = "soul_feast",
	owner = "워록",
	duration = 10,
	cooldown = 7,
	durationText = "구슬 최대 10초",
	category = "attack_heal_support",
	description = "해골탄을 쏘아 적 최대 2명에게 각각 {atk.png} 180% 피해를 주고,\n빼앗은 체력의 절반을 구슬에 담습니다.\n구슬은 체력이 70% 이하인 아군을 회복시킵니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/90SoulFeast.png",
	target = "enemy_ally",
	nameEn = "Soul Feast",
	runtime = {
		anchorX = 9.5,
		dmgMul = 1.8,
		sink = 6,
		style = "feast",
		cooldown = 7,
		sheet = "src/sprites/units/Mage/04Legend/03LegendMage_02_01Skill.png",
		range = 200,
		bend = 0.7,
		overshoot = 8,
		anchorY = 8,
		pixelHit = true,
		gone = 2,
		frames = 4,
		releaseFrame = 5,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack",
		suppressAttackWhileActive = true,
		maxOrbs = 2,
		orbLife = 10,
		healBelow = 0.7,
		drainRatio = 0.5,
		minRank = 3,
		kind = "LifeSiphon",
		maxTargets = 2,
		marker = {
			139,
			171,
			195
		},
		hovers = {
			{
				y = -28,
				x = -18
			},
			{
				y = -44,
				x = 8
			}
		}
	}
}
M.definitions.nightmare_flurry = {
	name = "악몽 연격",
	maxTargets = 1,
	ownerKey = "나이트메어",
	id = "nightmare_flurry",
	owner = "나이트메어",
	duration = 0,
	cooldown = 0,
	description = "기본 공격 시 20% 확률로 마력 찌르기를 3회 연속 발동해,\n총 {atk.png} 200% 피해를 입힙니다.",
	category = "attack_combo",
	cooldownLabel = "passive",
	activationType = "passive",
	icon = "src/sprites/icons/skills/91NightmareFlurry.png",
	target = "enemy",
	nameEn = "Nightmare Flurry",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		suppressAttackWhileActive = true,
		activeAnim = "attack3",
		internalCooldown = 2,
		cooldown = 0,
		chance = 0.2,
		minRank = 2,
		kind = "NightmareFlurry",
		steps = {
			0.4,
			0.4,
			1.2
		},
		tip = {
			y = 19.5,
			x = 30.5
		},
		charge = {
			y = 20.5,
			x = 21.5
		}
	}
}
M.definitions.shrink_ray = {
	name = "축소 광선",
	maxTargets = 1,
	ownerKey = "LegendarySpecter",
	id = "shrink_ray",
	owner = "LegendarySpecter",
	duration = 3,
	cooldown = 7,
	description = "축소 광선을 발사해\n{atk.png} 140% 피해를 입힙니다.\n맞은 적은 3초간 작아져 주는 직접 피해가 30% 감소합니다.",
	category = "attack_debuff",
	icon = "src/sprites/icons/skills/95ShrinkRay.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Shrink Ray",
	runtime = {
		cut = 0.3,
		cooldown = 7,
		showBarInBattle = true,
		animationSpeed = 0.08,
		alwaysShowBarInBattle = true,
		duration = 3,
		hpBarLiftBars = 1,
		dmgMul = 1.4,
		releaseFrame = 7,
		bossScale = 0.9,
		scale = 0.75,
		bossCut = 0.1,
		castOnCooldown = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		range = 150,
		minRank = 2,
		kind = "ShrinkRay",
		marker = {
			235,
			209,
			10
		}
	}
}
M.definitions.titans_gaze = {
	name = "거인의 마안",
	maxTargets = 2,
	ownerKey = "CrownRevenant",
	id = "titans_gaze",
	owner = "CrownRevenant",
	duration = 3,
	cooldown = 7,
	description = "축소 광선을 발사해\n전방 최대 2명에게 각각 {atk.png} 140% 피해를 입힙니다.\n맞은 적들은 3초간 작아져 주는 직접 피해가 35% 감소합니다.",
	category = "attack_debuff",
	icon = "src/sprites/icons/skills/96Titan’sGaze.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Titan's Gaze",
	runtime = {
		cut = 0.35,
		cooldown = 7,
		showBarInBattle = true,
		animationSpeed = 0.08,
		alwaysShowBarInBattle = true,
		duration = 3,
		hpBarLiftBars = 1,
		style = "titan",
		dmgMul = 1.4,
		releaseFrame = 7,
		bossScale = 0.9,
		scale = 0.75,
		bossCut = 0.1,
		castOnCooldown = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		range = 190,
		minRank = 3,
		kind = "ShrinkRay",
		maxTargets = 2,
		marker = {
			218,
			141,
			39
		}
	}
}
M.definitions.guardian_swordfall = {
	name = "수호검 강림",
	maxTargets = 2,
	ownerKey = "백기사",
	id = "guardian_swordfall",
	owner = "백기사",
	duration = 5,
	cooldown = 7,
	description = [[
아군 최대 2명 앞에 빛의 검을 떨어뜨려 주변 적에게
{atk.png} 60% 피해를 줍니다.
각 검은 해당 아군이 받는 직접 공격 1회를 막고 깨지며
주변 적에게 {atk.png} 40% 피해를 줍니다.]],
	category = "defense_support_aoe",
	icon = "src/sprites/icons/skills/100GuardianSwordfall.png",
	activationType = "active",
	target = "ally_enemy",
	nameEn = "Guardian Swordfall",
	runtime = {
		threat = 90,
		maxTargets = 2,
		animationSpeed = 0.08,
		duration = 5,
		cooldown = 7,
		sheet = "src/sprites/units/SwordMan/05Prism/02PrismSwordMan_02Skill.png",
		style = "prism",
		dmgMul = 0.6,
		releaseFrame = 6,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		minRank = 2,
		kind = "GuardianSwordfall",
		breakDmgMul = 0.4,
		maxHits = 2
	}
}
M.definitions.grail_swordfall = {
	name = "성배검 강림",
	maxTargets = 3,
	ownerKey = "성배기사",
	id = "grail_swordfall",
	owner = "성배기사",
	duration = 6,
	cooldown = 8,
	description = [[
아군 최대 3명 앞에 거대한 빛의 검을 떨어뜨려 주변 적에게
{atk.png} 70% 피해를 줍니다.
각 검은 해당 아군이 받는 직접 공격 1회를 막고 깨지며
주변 적에게 {atk.png} 50% 피해를 줍니다.]],
	category = "defense_support_aoe",
	icon = "src/sprites/icons/skills/101GrailSwordfall.png",
	activationType = "active",
	target = "ally_enemy",
	nameEn = "Grail Swordfall",
	runtime = {
		stagger = 0.18,
		threat = 90,
		maxTargets = 3,
		animationSpeed = 0.08,
		duration = 6,
		cooldown = 8,
		sheet = "src/sprites/units/SwordMan/05Prism/03PrismSwordMan_02_01Skill.png",
		style = "grail_meteor",
		dmgMul = 0.7,
		releaseFrame = 6,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		minRank = 3,
		kind = "GuardianSwordfall",
		breakDmgMul = 0.5,
		maxHits = 2
	}
}
M.definitions.salvation_arrow = {
	name = "구원의 화살",
	maxTargets = 1,
	ownerKey = "큐피드",
	id = "salvation_arrow",
	owner = "큐피드",
	duration = 0,
	cooldown = 0,
	description = "처음 쓰러진 아군 1명을 최대 {hp.png}의 40%로 부활시킵니다.",
	category = "support_revive",
	icon = "src/sprites/icons/skills/102CelestialRescue.png",
	activationType = "passive",
	target = "dead_ally",
	nameEn = "Salvation Arrow",
	runtime = {
		bodySheet = "src/sprites/units/ArcherMan/05Prism/02PrismArcherMan_01.png",
		arrowX = 14,
		arrowY = 0,
		animationSpeed = 0.08,
		activeAnim = "attack2",
		duration = 0,
		cooldown = 0,
		sheet = "src/sprites/units/ArcherMan/05Prism/02PrismArcherMan_01Skill.png",
		hpFrac = 0.4,
		style = "heaven",
		suppressAttackWhileActive = true,
		minRank = 2,
		kind = "SalvationArrow",
		releaseFrame = 8
	}
}
M.definitions.celestial_return = {
	name = "천상의 귀환",
	maxTargets = 1,
	ownerKey = "세라프",
	id = "celestial_return",
	owner = "세라프",
	duration = 0,
	cooldown = 0,
	description = "처음 쓰러진 아군 1명을 최대 {hp.png}의 60%로 부활시키고,\n그 아군의 스킬을 즉시 사용 가능한 상태로 만듭니다.",
	category = "support_revive",
	icon = "src/sprites/icons/skills/103CelestialRescue.png",
	activationType = "passive",
	target = "dead_ally",
	nameEn = "Celestial Return",
	runtime = {
		animationSpeed = 0.11,
		refreshSkill = true,
		arrowY = 1,
		arrowX = 18.5,
		bodySheet = "src/sprites/units/ArcherMan/05Prism/03PrismArcherMan_01_01.png",
		duration = 0,
		cooldown = 0,
		sheet = "src/sprites/units/ArcherMan/05Prism/03PrismArcherMan_01_01Skill.png",
		hpFrac = 0.6,
		style = "seraph_gate",
		skyMargin = 40,
		suppressAttackWhileActive = true,
		releaseFrame = 8,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack2",
		fade = 0.4,
		stand = 0.25,
		minRank = 3,
		kind = "SalvationArrow",
		arrowQuad = {
			16,
			1,
			5,
			11
		}
	}
}
M.definitions.chain_snipe = {
	name = "연쇄 저격",
	maxTargets = 2,
	ownerKey = "은빛사수",
	id = "chain_snipe",
	owner = "은빛사수",
	duration = 0,
	cooldown = 7,
	durationText = "연속 사격 종료까지",
	category = "attack_finisher",
	description = "{hp.png} 가장 낮은 적을 저격해 {atk.png} 240% 피해를 줍니다.\n처치하면 다른 적을 한 번 더 저격합니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/104ChainSnipe.png",
	target = "enemy",
	nameEn = "Chain Snipe",
	runtime = {
		sheet = "src/sprites/units/ArcherMan/05Prism/02PrismArcherMan_02Skill.png",
		animationSpeed = 0.08,
		shotSound = "silverSnipeShot",
		cooldown = 7,
		chargeSound = "silverSnipeCharge",
		style = "rail_flash",
		chainDmgMul = 1.6,
		dmgMul = 2.4,
		releaseFrame = 5,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		minRank = 2,
		kind = "ChainSnipe",
		maxTargets = 2
	}
}
M.definitions.eclipse_snipe = {
	name = "일식 저격",
	maxTargets = 3,
	ownerKey = "이클립스",
	id = "eclipse_snipe",
	owner = "이클립스",
	duration = 0,
	cooldown = 8,
	durationText = "연속 사격 종료까지",
	category = "attack_finisher",
	description = "{hp.png} 가장 낮은 적을 저격해 {atk.png} 300% 피해를 줍니다.\n처치할 때마다 다음 적을 저격하며, 최대 3명까지 공격합니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/105EclipseSnipe.png",
	target = "enemy",
	nameEn = "Eclipse Snipe",
	runtime = {
		kind = "ChainSnipe",
		sheet = "src/sprites/units/ArcherMan/05Prism/03PrismArcherMan_02_01Skill.png",
		animationSpeed = 0.08,
		shotSound = "eclipseSnipeShot",
		cooldown = 8,
		chargeSound = "eclipseSnipeCharge",
		style = "eclipse_flare",
		dmgMul = 3,
		releaseFrame = 5,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		minRank = 3,
		maxTargets = 3,
		shotMuls = {
			3,
			1.5,
			1
		}
	}
}
M.definitions.rift_arsenal = {
	name = "균열 무기고",
	maxTargets = 3,
	ownerKey = "천공병",
	id = "rift_arsenal",
	owner = "천공병",
	duration = 4,
	cooldown = 7,
	description = "균열에서 창을 꺼내서 발사해 {atk.png} 180% 피해를 줍니다.\n4초간 다른 아군이 액티브 스킬을 쓰면 추가 창을 최대 2개 발사합니다.",
	category = "attack_combo",
	icon = "src/sprites/icons/skills/106RiftArsenal.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Rift Arsenal",
	runtime = {
		releaseFrame = 6,
		alwaysShowBarInBattle = true,
		hpBarLiftBars = 1,
		animationSpeed = 0.08,
		duration = 4,
		cooldown = 7,
		sheet = "src/sprites/units/SpearMan/05Prism/02PrismSpearMan_01Skill.png",
		style = "golden_heaven",
		dmgMul = 1.8,
		riftSheet = "src/sprites/units/SpearMan/05Prism/02PrismSpearMan_01Skill2.png",
		maxExtra = 2,
		extraDmgMul = 1,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		range = 170,
		minRank = 2,
		kind = "RiftArsenal"
	}
}
M.definitions.celestial_arsenal = {
	name = "천공 무기고",
	maxTargets = 4,
	ownerKey = "발키리",
	id = "celestial_arsenal",
	owner = "발키리",
	duration = 5,
	cooldown = 8,
	description = "균열에서 창을 꺼내서 발사해 {atk.png} 200% 피해를 줍니다.\n5초간 다른 아군이 액티브 스킬을 쓰면 추가 창을 최대 3개 발사합니다.",
	category = "attack_combo",
	icon = "src/sprites/icons/skills/107CelestialArsenal.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Celestial Arsenal",
	runtime = {
		releaseFrame = 6,
		alwaysShowBarInBattle = true,
		impactTime = 0.9,
		animationSpeed = 0.08,
		hpBarLiftBars = 1,
		duration = 5,
		cooldown = 8,
		sheet = "src/sprites/units/SpearMan/05Prism/03PrismSpearMan_01_01Skill.png",
		style = "valhalla_gate",
		dmgMul = 2,
		riftSheet = "src/sprites/units/SpearMan/05Prism/03PrismSpearMan_01_01Skill2.png",
		maxExtra = 3,
		extraDmgMul = 1,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		range = 180,
		minRank = 3,
		kind = "RiftArsenal"
	}
}
M.definitions.lance_extension = {
	name = "장창 전개",
	maxTargets = 2,
	ownerKey = "창술사",
	id = "lance_extension",
	owner = "창술사",
	duration = 3,
	cooldown = 7,
	description = "3초간 창이 길어져 기본 공격으로 전방 최대 2명을 꿰뚫습니다.\n주 대상에게 {atk.png} 130%, 뒤의 적에게 60% 피해를 줍니다.",
	category = "enhance_pierce",
	icon = "src/sprites/icons/skills/108LanceExtension.png",
	activationType = "active",
	target = "self_enemy",
	nameEn = "Lance Extension",
	runtime = {
		paletteCore = "FFF6B1",
		cooldown = 7,
		activeAnim = "attack2",
		animationSpeed = 0.06,
		duration = 3,
		hitFrame = 4,
		swingAnim = "attack3",
		showBarInBattle = true,
		style = "crimson_edge",
		dmgMul = 1.3,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		riseFrom = 5,
		joinX = 30,
		skillSheet = "src/sprites/units/SpearMan/05Prism/02PrismSpearMan_02Skill.png",
		riseSheet = "src/sprites/units/SpearMan/05Prism/02PrismSpearMan_02Rise.png",
		pierceDmgMul = 0.6,
		range = 130,
		minRank = 2,
		kind = "LanceExtension",
		maxTargets = 2,
		swingSkill = {
			1,
			2,
			3,
			4,
			4,
			5,
			5
		},
		palette = {
			"AB3F2F",
			"F5E462",
			"AB3F2F",
			"6B181A"
		}
	}
}
M.definitions.peerless_spear = {
	name = "무쌍 창술",
	maxTargets = 3,
	ownerKey = "랜스마스터",
	id = "peerless_spear",
	owner = "랜스마스터",
	duration = 4,
	cooldown = 8,
	description = "4초간 창이 길어져 기본 공격으로 전방 최대 3명을 꿰뚫습니다.\n주 대상에게 {atk.png} 130%, 뒤의 적들에게 각각 60% 피해를 줍니다.",
	category = "enhance_pierce",
	icon = "src/sprites/icons/skills/109PeerlessSpear.png",
	activationType = "active",
	target = "self_enemy",
	nameEn = "Peerless Spear",
	runtime = {
		paletteCore = "FFFFFF",
		riseFrom = 7,
		animationSpeed = 0.06,
		duration = 4,
		cooldown = 8,
		joinX = 62,
		activeAnim = "attack2",
		style = "peerless_radiance",
		swingAnim = "attack3",
		hitFrame = 4,
		showBarInBattle = true,
		dmgMul = 1.3,
		paletteAccent = "B5D6DE",
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		handX = 40,
		alignSeam = true,
		joinW = 64,
		skillSheet = "src/sprites/units/SpearMan/05Prism/03PrismSpearMan_02_01Skill.png",
		riseSheet = "src/sprites/units/SpearMan/05Prism/03PrismSpearMan_02_01Rise.png",
		pierceDmgMul = 0.6,
		range = 160,
		minRank = 3,
		kind = "LanceExtension",
		maxTargets = 3,
		chargeAt = {
			28,
			24
		},
		swingSkill = {
			1,
			2,
			3,
			4,
			4,
			5,
			5
		},
		palette = {
			"F5E462",
			"AB3F2F",
			"BF9F3B",
			"6B181A"
		}
	}
}
M.definitions.flash_slash = {
	name = "섬광 참격",
	maxTargets = 1,
	ownerKey = "듀라한",
	id = "flash_slash",
	owner = "듀라한",
	duration = 0,
	cooldown = 0,
	description = "기본 공격 7회마다 가장 먼 적에게 순간이동해\n{atk.png} 150% 피해를 입히고 돌아옵니다.",
	category = "attack_assault",
	cooldownLabel = "passive",
	activationType = "passive",
	icon = "src/sprites/icons/skills/98FlashSlash.png",
	target = "enemy",
	nameEn = "Flash Slash",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		teleportAnim = "attack3",
		sameLane = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		cooldown = 0,
		animationSpeed = 0.08,
		showBarInBattle = true,
		dmgMul = 1.5,
		charges = 7,
		minRank = 2,
		kind = "FlashSlash",
		releaseFrame = 6
	}
}
M.definitions.flash_barrage = {
	name = "섬광 난무",
	maxTargets = 3,
	ownerKey = "팬텀",
	id = "flash_barrage",
	owner = "팬텀",
	duration = 0,
	cooldown = 0,
	description = "기본 공격 7회마다 적들 사이를 순간이동하며\n서로 다른 적 최대 3명을 차례로 베고 돌아옵니다.",
	category = "attack_assault_aoe",
	cooldownLabel = "passive",
	activationType = "passive",
	icon = "src/sprites/icons/skills/99FlashBarrage.png",
	target = "enemy",
	nameEn = "Flash Barrage",
	runtime = {
		sameLane = true,
		extraDmgMul = 1.5,
		teleportAnim = "attack3",
		animationSpeed = 0.03,
		charges = 7,
		cooldown = 0,
		style = "grand_gate",
		dmgMul = 3,
		releaseFrame = 6,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		minRank = 3,
		kind = "FlashSlash",
		maxTargets = 3
	}
}
M.definitions.reapers_dance = {
	name = "사신의 원무",
	maxTargets = 3,
	ownerKey = "리퍼",
	id = "reapers_dance",
	owner = "리퍼",
	duration = 0,
	cooldown = 7,
	description = "쌍낫을 펼쳐 자신을 중심으로 사방을 베고,\n주변 적 최대 3명에게 각각 {atk.png} 160% 피해를 입힙니다.",
	category = "aoe_attack",
	icon = "src/sprites/icons/skills/97Reaper’sDance.png",
	activationType = "active",
	target = "nearby_enemy",
	nameEn = "Reaper's Dance",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.08,
		activeAnim = "attack3",
		suppressAttackWhileActive = true,
		cooldown = 7,
		maxTargets = 3,
		dmgMul = 1.6,
		minRank = 2,
		radius = 70,
		kind = "ReapersDance",
		releaseFrame = 7
	}
}
M.definitions.soul_severance = {
	name = "영혼 절단",
	maxTargets = 4,
	ownerKey = "소울리퍼",
	id = "soul_severance",
	owner = "소울리퍼",
	duration = 0,
	cooldown = 8,
	description = "쌍낫의 힘을 사방으로 터뜨려,\n주변 적 최대 4명에게 각각 {atk.png} 180% 피해를 입힙니다.",
	category = "aoe_attack",
	icon = "src/sprites/icons/skills/97SoulSeverance.png",
	activationType = "active",
	target = "nearby_enemy",
	nameEn = "Soul Severance",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.08,
		activeAnim = "attack3",
		suppressAttackWhileActive = true,
		cooldown = 8,
		linger = 1.2,
		maxTargets = 4,
		style = "soul_tempest",
		dmgMul = 1.8,
		minRank = 3,
		radius = 80,
		kind = "ReapersDance",
		releaseFrame = 7
	}
}
M.definitions.cataclysm_flurry = {
	name = "재앙 연격",
	maxTargets = 1,
	ownerKey = "아포칼립스",
	id = "cataclysm_flurry",
	owner = "아포칼립스",
	duration = 0,
	cooldown = 0,
	description = "기본 공격 시 20% 확률로 마력 찌르기를 5회 연속 발동해,\n총 {atk.png} 280% 피해를 입힙니다.",
	category = "attack_combo",
	cooldownLabel = "passive",
	activationType = "passive",
	icon = "src/sprites/icons/skills/92CataclysmFlurry.png",
	target = "enemy",
	nameEn = "Cataclysm Flurry",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		jabs = 5,
		showBarInBattle = true,
		activeAnim = "attack2",
		internalCooldown = 2,
		cooldown = 0,
		suppressAttackWhileActive = true,
		chance = 0.2,
		style = "cataclysm",
		minRank = 3,
		kind = "NightmareFlurry",
		steps = {
			0.4,
			0.4,
			0.4,
			0.4,
			1.2
		},
		tip = {
			y = 18.5,
			x = 31.5
		},
		charge = {
			y = 18.5,
			x = 22.5
		}
	}
}
M.definitions.crescent_requital = {
	name = "초승의 환원",
	maxTargets = 3,
	ownerKey = "초승달 여왕",
	id = "crescent_requital",
	owner = "초승달 여왕",
	duration = 5,
	cooldown = 9,
	description = "5초 동안 아군이 받은 직접 피해의 35%를 달빛이 기억합니다.\n종료 시 기억한 피해만큼 아군 최대 3명을 회복하고,\n그 절반만큼 체력이 가장 높은 적에게 피해를 줍니다.",
	category = "support_heal_attack",
	icon = "src/sprites/icons/skills/94CrescentRequital.png",
	activationType = "active",
	target = "ally_enemy",
	nameEn = "Crescent Requital",
	runtime = {
		strikeRange = 260,
		suppressAttackWhileActive = true,
		animationSpeed = 0.1,
		alwaysShowBarInBattle = true,
		duration = 5,
		cooldown = 9,
		style = "queen",
		releaseFrame = 4,
		hpBarLiftBars = 1,
		hover = 34,
		showBarInBattle = true,
		strikeDelay = 0.75,
		activeAnim = "attack2",
		strikeRatio = 0.5,
		split = true,
		capMul = 4,
		ratio = 0.35,
		minRank = 3,
		kind = "MoonlitMemory",
		maxTargets = 3,
		marker = {
			247,
			247,
			247
		}
	}
}
M.definitions.moonlit_memory = {
	name = "달빛 기억",
	maxTargets = 2,
	ownerKey = "월광사제",
	id = "moonlit_memory",
	owner = "월광사제",
	duration = 4,
	cooldown = 8,
	description = "4초 동안 아군이 받은 직접 피해의 30%를 달빛이 기억합니다.\n효과가 끝나면 기억한 피해만큼\n체력이 낮은 아군 최대 2명을 회복합니다.",
	category = "support_heal",
	icon = "src/sprites/icons/skills/93MoonlitMemory.png",
	activationType = "active",
	target = "ally",
	nameEn = "Moonlit Memory",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.1,
		activeAnim = "attack3",
		duration = 4,
		cooldown = 8,
		capMul = 3,
		atkCap = 150,
		suppressAttackWhileActive = true,
		minRank = 2,
		releaseFrame = 4,
		kind = "MoonlitMemory",
		maxTargets = 2,
		ratio = 0.3,
		marker = {
			247,
			247,
			247
		}
	}
}
M.definitions.spell_echo = {
	name = "주문 복제",
	maxTargets = 1,
	ownerKey = "예지술사",
	id = "spell_echo",
	owner = "예지술사",
	duration = 5,
	cooldown = 8,
	description = "아군 1명의 다음 스킬을 복제해,\n기존 원본 스킬의 절반의 효과를 냅니다.",
	category = "support",
	icon = "src/sprites/icons/skills/110SpellEcho.png",
	activationType = "active",
	target = "ally",
	nameEn = "Spell Echo",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.075,
		activeAnim = "attack2",
		duration = 5,
		cooldown = 8,
		suppressAttackWhileActive = true,
		ratio = 0.5,
		style = "seer_orb",
		releaseFrame = 5,
		minRank = 2,
		kind = "SpellEcho",
		maxTargets = 1,
		firstReady = 2
	}
}
M.definitions.prophetic_mirror = {
	name = "예언의 거울",
	maxTargets = 2,
	ownerKey = "예언자",
	id = "prophetic_mirror",
	owner = "예언자",
	duration = 6,
	cooldown = 9,
	description = "아군 최대 2명의 다음 공격 주문을 각각 한 번 더 펼칩니다.\n복제 주문은 자신의 공격력을 기준으로 80% 위력을 냅니다.",
	category = "support",
	icon = "src/sprites/icons/skills/111PropheticMirror.png",
	activationType = "active",
	target = "ally",
	nameEn = "Prophetic Mirror",
	runtime = {
		activeAnim = "attack2",
		showBarInBattle = true,
		animationSpeed = 0.075,
		duration = 6,
		cooldown = 9,
		style = "oracle_orb",
		releaseFrame = 7,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		flyTime = 0.42,
		orbY = 18,
		suppressAttackWhileActive = true,
		attackOnly = true,
		ownAtk = true,
		ratio = 0.8,
		minRank = 3,
		kind = "SpellEcho",
		maxTargets = 2,
		firstReady = 2,
		core = {
			8625880,
			15451135,
			16360140,
			13086966
		}
	}
}
M.definitions.suppressive_round = {
	name = "제압탄",
	maxTargets = 1,
	ownerKey = "화포수",
	id = "suppressive_round",
	owner = "화포수",
	duration = 3,
	cooldown = 5,
	description = "사거리가 가장 긴 적을 사격해 {atk.png} 150% 피해를 입히고, {dist.png} -35%를 부여합니다.",
	category = "attack_debuff",
	icon = "src/sprites/icons/skills/56SuppressiveRound.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Suppressive Round",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1.5,
		activeAnim = "attack",
		duration = 3,
		cooldown = 5,
		minRank = 2,
		kind = "SuppressiveRound",
		maxTargets = 1
	}
}
M.definitions.shatter_cannon = {
	name = "파쇄 포격",
	maxTargets = 1,
	ownerKey = "캐노니어",
	id = "shatter_cannon",
	owner = "캐노니어",
	duration = 4,
	cooldown = 6,
	description = "{dist.png}가 가장 긴 적에게 강력한 포탄을 발사해 {atk.png} 200% 피해를 입히고, 4초 동안 {dist.png}를 60으로 감소시킵니다.",
	category = "attack_debuff",
	icon = "src/sprites/icons/skills/58ShatterCannon.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Shatter Cannon",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 2,
		activeAnim = "attack2",
		duration = 4,
		cooldown = 6,
		maxTargets = 1,
		minRank = 3,
		kind = "ShatterCannon",
		releaseFrame = 4
	}
}
M.definitions.flame_descent = {
	owner = "샐러맨더",
	icon = "src/sprites/icons/skills/67FlameDescent.png",
	description = "화염 정령 1마리를 소환합니다. 이미 있으면 정령과 함께 거대한 화염구를 발사해 최대 3명에게 각각 {atk.png} 110% 피해를 입힙니다.",
	duration = 0,
	cooldown = 8,
	category = "summon_attack",
	activationType = "active",
	target = "summon_enemy",
	nameEn = "Flame Descent",
	name = "화령 강림",
	ownerKey = "샐러맨더",
	id = "flame_descent",
	maxSummons = 1,
	durationText = "소환수 사망까지",
	maxTargets = 3,
	effects = {
		burnDuration = 3,
		burnTickMul = 0.3,
		burnImmune = true,
		summonSpeed = 55,
		summonDistance = 55,
		summonASPD = 16,
		summonAtk = 18,
		summonHp = 170
	},
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.16,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		cooldown = 8,
		releaseFrame = 3,
		dmgMul = 1.1,
		minRank = 3,
		kind = "FlameDescent",
		maxTargets = 3
	}
}
M.definitions.call_of_the_dead = {
	name = "망자의 부름",
	owner = "리치",
	ownerKey = "리치",
	id = "call_of_the_dead",
	maxSummons = 3,
	duration = 0,
	cooldown = 8,
	maxTargets = 3,
	category = "summon",
	durationText = "소환수 사망까지",
	activationType = "active",
	description = "언데드 3마리를 소환합니다.\n재사용 시 쓰러진 소환수를 최대 2마리 보충합니다.",
	target = "summon",
	icon = "src/sprites/icons/skills/112CalloftheDead.png",
	nameEn = "Call of the Dead",
	runtime = {
		summons = 3,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.12,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		cooldown = 8,
		hpBarLiftBars = 1,
		style = "soul_aura",
		minRank = 2,
		kind = "CallOfTheDead",
		releaseFrame = 5,
		refill = 2
	}
}
M.definitions.legion_of_the_dead = {
	name = "망자의 군단",
	owner = "리치로드",
	ownerKey = "리치로드",
	id = "legion_of_the_dead",
	maxSummons = 3,
	duration = 0,
	cooldown = 8,
	maxTargets = 3,
	category = "summon",
	durationText = "소환수 사망까지",
	activationType = "active",
	description = "언데드 3마리를 소환합니다.\n재사용 시 쓰러진 소환수를 최대 2마리 보충합니다.",
	target = "summon",
	icon = "src/sprites/icons/skills/113LegionOfTheDead.png",
	nameEn = "Legion of the Dead",
	runtime = {
		summons = 3,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.06153846153846154,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		cooldown = 8,
		hpBarLiftBars = 1,
		roster = "lich_lord",
		style = "legion_aura",
		minRank = 3,
		kind = "CallOfTheDead",
		releaseFrame = 6,
		refill = 2
	}
}
M.definitions.bramble_prison = {
	name = "가시 감옥",
	maxTargets = 1,
	ownerKey = "실반",
	id = "bramble_prison",
	owner = "실반",
	duration = 3,
	cooldown = 7,
	durationText = "감옥 최대 3초",
	category = "defense_disrupt_attack",
	description = "적에게 {atk.png} 120% 피해를 주고 나무 감옥에 가둡니다.\n갇힌 적은 공격으로 감옥부터 부숩니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/114BramblePrison.png",
	target = "enemy",
	nameEn = "Bramble Prison",
	runtime = {
		animationSpeed = 0.09,
		duration = 3,
		cooldown = 7,
		style = "antler_cage",
		immune = 4,
		cageHp = 0.15,
		dmgMul = 1.2,
		releaseFrame = 5,
		bossDuration = 1,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		range = 70,
		minRank = 2,
		kind = "BramblePrison"
	}
}
M.definitions.elderwood_prison = {
	name = "고대림의 감옥",
	maxTargets = 2,
	ownerKey = "숲의 심장",
	id = "elderwood_prison",
	owner = "숲의 심장",
	duration = 3.5,
	cooldown = 8,
	durationText = "감옥 최대 3.5초",
	category = "defense_disrupt_attack",
	description = "적 최대 2명에게 각각 {atk.png} 140% 피해를 주고 나무 감옥에 가둡니다.\n갇힌 적들은 공격으로 각자의 감옥부터 부숩니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/115ElderwoodPrison.png",
	target = "enemy",
	nameEn = "Elderwood Prison",
	runtime = {
		stomp = "wave",
		animationSpeed = 0.09,
		duration = 3.5,
		cooldown = 8,
		style = "elder_antler",
		immune = 4,
		cageHp = 0.15,
		dmgMul = 1.4,
		releaseFrame = 5,
		bossDuration = 1.5,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		range = 100,
		minRank = 3,
		kind = "BramblePrison",
		maxTargets = 2,
		frameSpeeds = {
			0.08,
			0.08,
			0.12,
			0.15,
			0.11,
			0.09,
			0.09
		}
	}
}
M.definitions.dimensional_duel = {
	name = "차원 결투",
	maxTargets = 1,
	ownerKey = "페이즈",
	id = "dimensional_duel",
	owner = "페이즈",
	duration = 2.5,
	cooldown = 8,
	durationText = "결투 2.5초",
	category = "attack_isolate_buff",
	description = "적을 베어 {atk.png} 200% 피해를 주고, 시간 틈에서 2.5초간 단둘이 싸웁니다.\n그동안 자신의 {aspd.png}가 50% 증가합니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/116DimensionalDuel.png",
	target = "enemy_self",
	nameEn = "Dimensional Duel",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.08,
		activeAnim = "attack2",
		duration = 2.5,
		cooldown = 8,
		suppressAttackWhileActive = true,
		dmgMul = 2,
		style = "prism_fault",
		range = 70,
		minRank = 2,
		aspdBonus = 0.5,
		kind = "DimensionalDuel",
		releaseFrame = 6
	}
}
M.definitions.temporal_assault = {
	name = "시간 협공",
	maxTargets = 1,
	ownerKey = "크로노워커",
	id = "temporal_assault",
	owner = "크로노워커",
	duration = 3,
	cooldown = 9,
	activationType = "active",
	category = "attack_isolate_support",
	durationText = "협공 3초",
	maxAllies = 1,
	description = "적을 베어 {atk.png} 240% 피해를 주고, 아군 1명과 시간 틈에서 3초간 협공합니다.\n그동안 자신의 {aspd.png}가 50% 증가합니다.",
	target = "enemy_self_ally",
	icon = "src/sprites/icons/skills/117TemporalAssault.png",
	nameEn = "Temporal Assault",
	runtime = {
		slashLife = 0.75,
		allyRange = 90,
		aspdBonus = 0.5,
		animationSpeed = 0.08,
		duration = 3,
		cooldown = 9,
		style = "golden_dial",
		dmgMul = 2.4,
		releaseFrame = 6,
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		range = 70,
		minRank = 3,
		charge = true,
		kind = "DimensionalDuel"
	}
}
M.definitions.heavens_judgment = {
	name = "천벌",
	maxTargets = 1,
	ownerKey = "대천사",
	id = "heavens_judgment",
	owner = "대천사",
	duration = 0,
	cooldown = 8,
	durationText = "없음",
	category = "attack_focus",
	description = "빛으로 적을 심판해 {atk.png} 400% 피해를 줍니다.\n같은 적을 연속으로 심판하면 피해가 550%, 이후 700%로 증가합니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/118HeavensJudgment.png",
	target = "enemy",
	nameEn = "Heaven's Judgment",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.13,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		cooldown = 8,
		style = "holy_descent",
		range = 150,
		minRank = 2,
		kind = "HeavensJudgment",
		releaseFrame = 6,
		dmgMul = {
			4,
			5.5,
			7
		}
	}
}
M.definitions.absolute_judgment = {
	name = "절대 심판",
	maxTargets = 1,
	ownerKey = "도미니온",
	id = "absolute_judgment",
	owner = "도미니온",
	duration = 0,
	cooldown = 9,
	durationText = "없음",
	category = "attack_focus",
	description = "빛으로 적을 심판해 {atk.png} 450% 피해를 줍니다.\n같은 적을 연속으로 심판하면 피해가 650%, 이후 850%로 증가합니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/119AbsoluteJudgment.png",
	target = "enemy",
	nameEn = "Absolute Judgment",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.115,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		cooldown = 9,
		style = "absolute_descent",
		range = 160,
		minRank = 3,
		kind = "HeavensJudgment",
		releaseFrame = 6,
		dmgMul = {
			4.5,
			6.5,
			8.5
		}
	}
}
M.definitions.rupturing_descent = {
	name = "파열 강하",
	maxTargets = 3,
	ownerKey = "타락천사",
	id = "rupturing_descent",
	owner = "타락천사",
	duration = 0,
	cooldown = 8,
	durationText = "없음",
	category = "attack_aoe_echo",
	description = "내려찍어 적 최대 3명에게 각각 {atk.png} 180% 피해를 줍니다.\n맞은 적마다 충격파가 터져, 함께 맞은 주변 적에게 {atk.png} 60% 피해를 줍니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/120RupturingDescent.png",
	target = "enemy",
	nameEn = "Rupturing Descent",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		style = "shadow_wings",
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		cooldown = 8,
		dmgMul = 1.8,
		echoMax = 2,
		echoMul = 0.6,
		range = 110,
		minRank = 2,
		kind = "RupturingDescent",
		maxTargets = 3
	}
}
M.definitions.doom_resonance = {
	name = "종말의 공명",
	maxTargets = 4,
	ownerKey = "파멸의 천사",
	id = "doom_resonance",
	owner = "파멸의 천사",
	duration = 0,
	cooldown = 9,
	durationText = "없음",
	category = "attack_aoe_echo",
	description = "내려찍어 적 최대 4명에게 각각 {atk.png} 200% 피해를 줍니다.\n맞은 적마다 충격파가 터져, 함께 맞은 주변 적에게 {atk.png} 60% 피해를 줍니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/121DoomResonance.png",
	target = "enemy",
	nameEn = "Doom Resonance",
	runtime = {
		hpBarLiftBars = 1,
		cooldown = 9,
		height = 64,
		style = "doom_wings",
		dmgMul = 2,
		echoReach = 33,
		reach = 34,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		echoMax = 3,
		echoMul = 0.6,
		range = 120,
		minRank = 3,
		kind = "RupturingDescent",
		maxTargets = 4,
		swordCell = {
			24,
			33
		}
	}
}
M.definitions.flame_call = {
	owner = "화령술사",
	icon = "src/sprites/icons/skills/65FlameCall.png",
	description = "불 정령 1마리를 소환합니다. 이미 있으면 정령이 불꽃을 터뜨려 주변 최대 2명에게 각각 {atk.png} 70% 피해를 입힙니다.",
	duration = 0,
	cooldown = 8,
	category = "summon_attack",
	activationType = "active",
	target = "summon_enemy",
	nameEn = "Flame Call",
	name = "화령 소환",
	ownerKey = "화령술사",
	id = "flame_call",
	maxSummons = 1,
	durationText = "소환수 사망까지",
	maxTargets = 2,
	effects = {
		burnDuration = 3,
		burnTickMul = 0.3,
		burnImmune = true,
		summonSpeed = 60,
		summonDistance = 50,
		summonASPD = 14,
		summonAtk = 12,
		summonHp = 100
	},
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.16,
		activeAnim = "attack2",
		burstRange = 50,
		cooldown = 8,
		suppressAttackWhileActive = true,
		releaseFrame = 3,
		dmgMul = 0.7,
		minRank = 2,
		kind = "FlameCall",
		maxTargets = 2
	}
}
M.definitions.victory_signal = {
	name = "승전 신호",
	maxTargets = "all",
	ownerKey = "후사르",
	id = "victory_signal",
	owner = "후사르",
	duration = 4,
	cooldown = 0,
	description = "적 처치 1회 또는 보스에게 기본 공격 6회 적중마다 깃발을 1칸 채웁니다. 4칸 완충 시 모든 아군에게 4초간 {aspd.png} +15% 효과를 부여합니다.",
	category = "support_buff",
	icon = "src/sprites/icons/skills/69VictorySignal.png",
	activationType = "passive",
	target = "all_allies",
	nameEn = "Victory Signal",
	effects = {
		aspdBonus = 0.15,
		bossBasicHitsPerCharge = 6,
		chargeRequired = 4
	},
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		duration = 4,
		aspdBonus = 0.15,
		suppressAttackWhileActive = true,
		cooldown = 0,
		activeAnim = "skill",
		minRank = 2,
		kind = "VictorySignal"
	}
}
M.definitions.wings_of_victory = {
	name = "승리의 날개",
	maxTargets = "all",
	ownerKey = "윙드 후사르",
	id = "wings_of_victory",
	owner = "윙드 후사르",
	duration = 4,
	cooldown = 0,
	description = "적 처치 1회 또는 보스에게 기본 공격 6회 적중마다 날개를 1칸 채웁니다. 4칸 완충 시 모든 아군에게 4초간 {aspd.png} +25%, {spd.png} +30% 효과를 부여합니다.",
	category = "support_buff",
	icon = "src/sprites/icons/skills/71WingsOfVictory.png",
	activationType = "passive",
	target = "all_allies",
	nameEn = "Wings of Victory",
	effects = {
		aspdBonus = 0.25,
		moveBonus = 0.3,
		bossBasicHitsPerCharge = 6,
		chargeRequired = 4
	},
	runtime = {
		hpBarLiftBars = 1,
		moveBonus = 0.3,
		showBarInBattle = true,
		duration = 4,
		aspdBonus = 0.25,
		suppressAttackWhileActive = true,
		cooldown = 0,
		alwaysShowBarInBattle = true,
		activeAnim = "skill",
		minRank = 3,
		kind = "VictorySignal"
	}
}
M.definitions.call_of_the_plains = {
	name = "초원의 부름",
	maxTargets = 3,
	ownerKey = "초원 기병",
	id = "call_of_the_plains",
	owner = "초원 기병",
	duration = 0,
	cooldown = 7,
	durationText = "야생마 통과까지",
	category = "attack_aoe_disrupt",
	description = "야생마 2마리가 전장을 가로질러 경로의 적 최대 3명에게 각각 {atk.png} 120% 피해를 입히고 밀어냅니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/68CallOfThePlains.png",
	target = "enemy",
	nameEn = "Call of the Plains",
	effects = {
		horseCount = 2,
		bossKnockbackImmune = true,
		oncePerTarget = true,
		knockbackDistance = 24
	},
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.24,
		activeAnim = "skill",
		suppressAttackWhileActive = true,
		cooldown = 7,
		dmgMul = 1.2,
		maxTargets = 3,
		minRank = 2,
		kind = "CallOfThePlains",
		releaseFrame = 2
	}
}
M.definitions.wild_stampede = {
	name = "야생마 쇄도",
	maxTargets = 4,
	ownerKey = "켄타우로스",
	id = "wild_stampede",
	owner = "켄타우로스",
	duration = 0,
	cooldown = 8,
	durationText = "야생마 통과까지",
	category = "attack_aoe_disrupt",
	description = "야생마 4마리가 전장을 질주하며 적 최대 4명에게 각각 {atk.png} 160% 피해를 입히고 밀어냅니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/70WildStampede.png",
	target = "enemy",
	nameEn = "Wild Stampede",
	effects = {
		horseCount = 4,
		bossKnockbackImmune = true,
		knockbackOncePerTarget = true,
		oncePerTarget = true,
		knockbackDistance = 24
	},
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.24,
		activeAnim = "skill",
		suppressAttackWhileActive = true,
		cooldown = 8,
		releaseFrame = 2,
		horseCount = 4,
		dmgMul = 1.6,
		kind = "CallOfThePlains",
		minRank = 3,
		knockbackOncePerTarget = true,
		maxTargets = 4
	}
}
M.definitions.triple_tide = {
	name = "삼중 해일",
	maxTargets = 3,
	ownerKey = "운디네",
	id = "triple_tide",
	owner = "운디네",
	activationType = "active",
	cooldown = 7,
	description = "파도를 일으켜 최대 3명에게 각각 {atk.png} 110% 피해를 입히고 밀어냅니다. 파도가 지나간 아군 최대 2명의 {hp.png}를 6% 회복하고 디버프를 제거합니다.",
	category = "attack_disrupt_heal_support",
	icon = "src/sprites/icons/skills/66TripleTide.png",
	maxAllies = 2,
	target = "enemy_ally",
	nameEn = "Triple Tide",
	effects = {
		bossKnockbackImmune = true,
		excludeIncapacitation = true,
		cleanseCount = 1,
		healFracOfMaxHp = 0.06,
		knockbackDistance = 24
	},
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1.1,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		cooldown = 7,
		maxTargets = 3,
		maxAllies = 2,
		minRank = 3,
		kind = "TripleTide",
		releaseFrame = 9
	}
}
M.definitions.cleansing_wave = {
	name = "정화의 파도",
	maxTargets = 2,
	ownerKey = "수정술사",
	id = "cleansing_wave",
	owner = "수정술사",
	activationType = "active",
	cooldown = 6,
	description = "파도를 일으켜 최대 2명에게 각각 {atk.png} 110% 피해를 입히고 밀어냅니다. 파도가 지나간 아군 1명의 디버프를 제거합니다.",
	category = "attack_disrupt_support",
	icon = "src/sprites/icons/skills/64CleansingWave.png",
	maxAllies = 1,
	target = "enemy_ally",
	nameEn = "Cleansing Wave",
	effects = {
		cleanseCount = 1,
		bossKnockbackImmune = true,
		excludeIncapacitation = true,
		knockbackDistance = 24
	},
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1.1,
		activeAnim = "attack3",
		suppressAttackWhileActive = true,
		cooldown = 6,
		maxTargets = 2,
		minRank = 2,
		kind = "CleansingWave",
		releaseFrame = 9
	}
}
M.definitions.spear_cyclone = {
	maxProjectiles = 2,
	maxTargets = 3,
	ownerKey = "글래디에이터",
	id = "spear_cyclone",
	owner = "글래디에이터",
	duration = 1,
	cooldown = 6,
	name = "투창 선풍",
	category = "attack_defense",
	description = "창을 빠르게 회전시켜 주변 최대 3명에게 {atk.png} 25% 피해를 5회 입히고, 기본 공격 투사체를 최대 2개 쳐냅니다.",
	activationType = "active",
	icon = "src/sprites/icons/skills/63SpearCyclone.png",
	target = "nearby_enemy_projectile",
	nameEn = "Spear Cyclone",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		suppressAttackWhileActive = true,
		activeAnim = "attack2",
		duration = 1,
		cooldown = 6,
		invulnerableWhilePrecast = false,
		dmgMul = 0.25,
		range = 40,
		minRank = 3,
		kind = "SpearCyclone",
		maxTargets = 3
	}
}
M.definitions.crushing_counter = {
	name = "파쇄 반격",
	maxTargets = 2,
	ownerKey = "스파르타",
	id = "crushing_counter",
	owner = "스파르타",
	duration = "shield_animation",
	cooldown = 6,
	description = "방패로 기본 공격 1회를 막고, 창을 내려쳐 전방에 충격파를 일으킵니다. 최대 2명에게 각각 {atk.png} 150% 피해를 입힙니다.",
	category = "defense_attack",
	icon = "src/sprites/icons/skills/62CrushingCounter.png",
	activationType = "active",
	target = "self_enemy",
	nameEn = "Crushing Counter",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1.5,
		activeAnim = "attack2",
		suppressAttackWhileActive = true,
		cooldown = 6,
		invulnerableWhilePrecast = false,
		maxTargets = 2,
		minRank = 3,
		kind = "CrushingCounter",
		releaseFrame = 6
	}
}
M.definitions.collision_drive = {
	name = "충돌 돌진",
	maxTargets = 2,
	ownerKey = "투기 창병",
	id = "collision_drive",
	owner = "투기 창병",
	duration = 0.5,
	cooldown = 5,
	description = "창으로 적을 밀어붙여 {atk.png} 130% 피해를 입힙니다. 다른 적과 충돌하면 두 적에게 각각 {atk.png} 60% 추가 피해를 입히고 0.5초간 기절시킵니다.",
	category = "attack_disrupt",
	icon = "src/sprites/icons/skills/61CollisionDrive.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Collision Drive",
	runtime = {
		hpBarLiftBars = 1,
		stunDur = 0.5,
		showBarInBattle = true,
		releaseFrame = 4,
		activeAnim = "attack2",
		duration = 0.5,
		cooldown = 5,
		alwaysShowBarInBattle = true,
		dmgMul = 1.3,
		range = 35,
		minRank = 2,
		kind = "CollisionDrive",
		maxTargets = 2
	}
}
M.definitions.burst_thrust = {
	name = "파열 찌르기",
	maxTargets = 2,
	ownerKey = "고대 창병",
	id = "burst_thrust",
	owner = "고대 창병",
	duration = 0.5,
	cooldown = 5,
	description = "창끝에서 충격파를 터뜨려 전방 최대 2명에게 각각 {atk.png} 120% 피해를 입히고, 0.5초간 공중으로 띄웁니다.",
	category = "attack_disrupt",
	icon = "src/sprites/icons/skills/60BurstThrust.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Burst Thrust",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1.2,
		activeAnim = "attack2",
		duration = 0.5,
		cooldown = 5,
		maxTargets = 2,
		minRank = 2,
		kind = "BurstThrust",
		releaseFrame = 4
	}
}
M.definitions.concussion_bomb = {
	name = "충격 폭탄",
	maxTargets = 3,
	ownerKey = "폭파대장",
	id = "concussion_bomb",
	owner = "폭파대장",
	description = "대형 폭탄을 발사해 최대 3명에게 각각 {atk.png} 140% 피해를 입힙니다. 디버프 상태인 적은 0.5초간 기절합니다.",
	cooldown = 7,
	icon = "src/sprites/icons/skills/59ConcussionBomb.png",
	category = "attack_disrupt",
	activationType = "active",
	target = "enemy",
	nameEn = "Concussion Bomb",
	runtime = {
		hpBarLiftBars = 1,
		stunDur = 0.5,
		showBarInBattle = true,
		dmgMul = 1.4,
		activeAnim = "attack2",
		alwaysShowBarInBattle = true,
		cooldown = 7,
		maxTargets = 3,
		minRank = 3,
		kind = "ConcussionBomb",
		releaseFrame = 4
	}
}
M.definitions.timed_keg = {
	name = "시한 폭약통",
	maxTargets = 3,
	ownerKey = "척탄병",
	id = "timed_keg",
	owner = "척탄병",
	duration = 1.5,
	cooldown = 6,
	description = "체력이 가장 높은 적에게 폭약통을 던집니다. 1.5초 후 폭발해 대상과 주변 최대 2명에게 각각 {atk.png} 110% 피해를 입히고 넉백시킵니다.",
	category = "aoe_disrupt",
	icon = "src/sprites/icons/skills/57TimedKeg.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Timed Keg",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1.1,
		activeAnim = "attack2",
		duration = 1.5,
		cooldown = 6,
		minRank = 2,
		kind = "TimedKeg",
		maxTargets = 3
	}
}
M.definitions.blade_wave = {
	name = "칼날 파동",
	description = "전방으로 {atk.png} 100%의 칼날 파동을 날려 적에게 피해를 입힙니다.",
	ownerKey = "해적",
	id = "blade_wave",
	owner = "해적",
	icon = "src/sprites/icons/skills/03BladeWave.png",
	cooldown = 4,
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Blade Wave",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		minRank = 2,
		maxTargets = 2,
		kind = "BladeWave",
		cooldown = 4,
		dmgMul = 1
	}
}
M.definitions.storm_blade = {
	name = "폭풍의 칼날",
	description = "전방으로 {atk.png} 130%의 폭풍의 칼날을 날려 적에게 피해를 입힙니다.",
	ownerKey = "해적왕",
	id = "storm_blade",
	owner = "해적왕",
	icon = "src/sprites/icons/skills/04StormBlade.png",
	cooldown = 4,
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Storm Blade",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		minRank = 3,
		maxTargets = 3,
		kind = "StormBlade",
		cooldown = 4,
		dmgMul = 1.3
	}
}
M.definitions.twin_bolt = {
	name = "멀티샷",
	description = "2개의 화살을 발사해 최대 2명의 적에게 각각 {atk.png} 80% 피해를 입힙니다.",
	ownerKey = "MiniArcherMan02",
	id = "twin_bolt",
	owner = "석궁수",
	icon = "src/sprites/icons/skills/05Multishot.png",
	cooldown = 4,
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Multishot",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		minRank = 2,
		maxTargets = 2,
		kind = "TwinBolt",
		cooldown = 4,
		dmgMul = 0.8
	}
}
M.definitions.triple_shot = {
	name = "트리플샷",
	description = "3개의 화살을 발사해 최대 3명의 적에게 각각 {atk.png} 100% 피해를 입힙니다.",
	ownerKey = "MiniArcherMan03",
	id = "triple_shot",
	owner = "장궁병",
	icon = "src/sprites/icons/skills/06TripleShot.png",
	cooldown = 4,
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "TripleShot",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		minRank = 3,
		maxTargets = 3,
		kind = "TripleShot",
		cooldown = 4,
		dmgMul = 1
	}
}
M.definitions.shackle_arrow = {
	name = "족쇄 화살",
	description = "화살을 발사해 {atk.png} 120% 피해를 입히고, 대상에게 {spd.png} -35%를 부여합니다.",
	ownerKey = "엘프 궁수",
	id = "shackle_arrow",
	owner = "엘프 궁수",
	duration = 3,
	cooldown = 4,
	icon = "src/sprites/icons/skills/27ShackleArrow.png",
	category = "attack_disrupt",
	activationType = "active",
	target = "enemy",
	nameEn = "Shackle Arrow",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1.2,
		cooldown = 4,
		duration = 3,
		moveSlowFrac = 0.35,
		minRank = 2,
		kind = "ShackleArrow",
		maxTargets = 1
	}
}
M.definitions.piercing_bullet = {
	name = "관통탄",
	description = "관통탄을 발사해 최대 2명에게 각각 {atk.png} 120% 피해를 입힙니다.",
	ownerKey = "레인저",
	id = "piercing_bullet",
	owner = "레인저",
	icon = "src/sprites/icons/skills/28PiercingBullet.png",
	cooldown = 4,
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Piercing Bullet",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		minRank = 2,
		maxTargets = 2,
		kind = "PiercingBullet",
		cooldown = 4,
		dmgMul = 1.2
	}
}
M.definitions.gale_bow = {
	name = "질풍궁",
	description = "빠르게 화살 3발을 쏘아 발마다 {atk.png} 85% 피해를 입히고, 맞은 적에게 {spd.png} -25%를 부여합니다.",
	ownerKey = "하이 엘프",
	id = "gale_bow",
	owner = "하이 엘프",
	duration = 2,
	cooldown = 4,
	icon = "src/sprites/icons/skills/29GaleBow.png",
	category = "attack_disrupt",
	activationType = "active",
	target = "enemy",
	nameEn = "Gale Bow",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 0.85,
		cooldown = 4,
		duration = 2,
		moveSlowFrac = 0.25,
		minRank = 3,
		kind = "GaleBow",
		maxTargets = 3
	}
}
M.definitions.deadly_bullet = {
	name = "치명탄",
	description = "가장 체력이 높은 적을 조준해 {atk.png} 200% 피해를 입히고, 대상에게 받는 피해 +15%를 부여합니다.",
	ownerKey = "데드아이",
	id = "deadly_bullet",
	owner = "데드아이",
	duration = 3,
	cooldown = 5,
	icon = "src/sprites/icons/skills/30DeadlyBullet.png",
	category = "attack_debuff",
	activationType = "active",
	target = "enemy",
	nameEn = "Deadly Bullet",
	runtime = {
		damageTakenFrac = 0.15,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 2,
		hpBarLiftBars = 1,
		duration = 3,
		cooldown = 5,
		minRank = 3,
		kind = "DeadlyBullet",
		maxTargets = 1
	}
}
M.definitions.precision_shot = {
	name = "정밀 사격",
	description = "적의 약점을 노려 {atk.png} 180% 피해를 입힙니다.",
	ownerKey = "순찰자",
	id = "precision_shot",
	owner = "순찰자",
	icon = "src/sprites/icons/skills/07PrecisionShot.png",
	cooldown = 4,
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Precision Shot",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		minRank = 2,
		maxTargets = 1,
		kind = "PrecisionShot",
		cooldown = 4,
		dmgMul = 1.8
	}
}
M.definitions.down_strike = {
	name = "내려치기",
	description = "적을 강하게 내려쳐 {atk.png} 140% 피해를 입힙니다.",
	ownerKey = "MiniSpearMan02",
	id = "down_strike",
	owner = "창위병",
	icon = "src/sprites/icons/skills/09DownStrike.png",
	cooldown = 4,
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Down Strike",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		minRank = 2,
		maxTargets = 1,
		kind = "DownStrike",
		cooldown = 4,
		dmgMul = 1.4
	}
}
M.definitions.bleeding_strike = {
	name = "출혈 베기",
	description = "적을 베어 3초 동안 출혈을 일으켜 매초 {atk.png} 20% 피해를 입힙니다.",
	ownerKey = "약탈자",
	id = "bleeding_strike",
	owner = "약탈자",
	duration = 3,
	cooldown = 4,
	icon = "src/sprites/icons/skills/11BleedingStrike.png",
	category = "attack_dot",
	activationType = "active",
	target = "enemy",
	nameEn = "Bleeding Strike",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		bleedDur = 3,
		cooldown = 4,
		hitDmgMul = 0.5,
		bleedTickInterval = 0.5,
		bleedDmgMulPerTick = 0.1,
		minRank = 2,
		kind = "BleedingStrike",
		maxTargets = 1
	}
}
M.definitions.blood_price = {
	name = "피의 대가",
	description = "체력을 10% 소모하여 최대 2명의 적에게 {atk.png} 200% 피해를 입힙니다.",
	ownerKey = "도끼 기병",
	id = "blood_price",
	owner = "도끼 기병",
	icon = "src/sprites/icons/skills/13BloodPrice.png",
	cooldown = 4,
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Blood Price",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 2,
		cooldown = 4,
		minRank = 2,
		kind = "BloodPrice",
		maxTargets = 2,
		hpCostFrac = 0.1
	}
}
M.definitions.blood_rampage = {
	name = "피의 폭주",
	description = "체력을 15% 소모하여 전방의 최대 3명의 적에게 각각 {atk.png} 220% 피해를 입힙니다.",
	ownerKey = "무법 기병",
	id = "blood_rampage",
	owner = "무법 기병",
	icon = "src/sprites/icons/skills/15BloodRampage.png",
	cooldown = 4,
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Blood Rampage",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 2.2,
		cooldown = 4,
		minRank = 2,
		kind = "BloodPrice",
		maxTargets = 3,
		hpCostFrac = 0.15
	}
}
M.definitions.impact_strike = {
	name = "충격 타격",
	description = "적을 강하게 내려쳐 {atk.png} 170% 피해를 입히고, 대상에게 넉백을 가합니다.",
	ownerKey = "MiniSpearMan03",
	id = "impact_strike",
	owner = "근위병",
	icon = "src/sprites/icons/skills/10ImpactStrike.png",
	cooldown = 4,
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Impact Strike",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		minRank = 3,
		maxTargets = 1,
		kind = "ImpactStrike",
		cooldown = 4,
		dmgMul = 1.7
	}
}
M.definitions.savage_slash = {
	name = "잔혹 베기",
	description = "적을 베어 {atk.png} 130% 피해를 입히고, 더 강한 출혈을 일으켜 매초 {atk.png} 30% 피해를 입힙니다. 이미 출혈 상태인 적에게는 {atk.png} 170% 피해를 입힙니다.",
	ownerKey = "무법자",
	id = "savage_slash",
	owner = "무법자",
	duration = 3,
	cooldown = 4,
	icon = "src/sprites/icons/skills/12SavageSlash.png",
	category = "attack_dot",
	activationType = "active",
	target = "enemy",
	nameEn = "Savage Slash",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		hitDmgMulBleeding = 1.7,
		bleedDur = 3,
		cooldown = 4,
		hitDmgMul = 1.3,
		bleedTickInterval = 0.5,
		bleedDmgMulPerTick = 0.15,
		minRank = 3,
		kind = "SavageSlash",
		maxTargets = 1
	}
}
M.definitions.ground_slam = {
	name = "지면 강타",
	description = "지면을 강타해 전방에 충격파를 날려, 최대 2명의 적에게 각각 {atk.png} 60% 피해를 2회 입힙니다.",
	ownerKey = "돌격병",
	id = "ground_slam",
	owner = "돌격병",
	duration = 0,
	cooldown = 4,
	icon = "src/sprites/icons/skills/13GroundSlam.png",
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Ground Slam",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		minRank = 2,
		maxTargets = 2,
		kind = "GroundSlam",
		cooldown = 4,
		dmgMul = 0.6
	}
}
M.definitions.crushing_slam = {
	name = "강습 강타",
	description = "지면을 강타해 전방에 충격파를 날려, 최대 2명의 적에게 각각 {atk.png} 70% 피해를 2회 입히고, 충격파에 맞은 적은 0.5초간 기절합니다.",
	ownerKey = "중기병",
	id = "crushing_slam",
	owner = "중기병",
	duration = 0,
	cooldown = 4,
	icon = "src/sprites/icons/skills/14CrushingSlam.png",
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Crushing Slam",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 0.7,
		stunDur = 0.5,
		cooldown = 4,
		minRank = 2,
		kind = "CrushingSlam",
		maxTargets = 2
	}
}
M.definitions.headshot = {
	name = "헤드샷",
	description = "적의 약점을 조준해 {atk.png} 200% 피해를 입히고, {hp.png} 50% 이하인 적에게 추가 피해를 입힙니다.",
	ownerKey = "명사수",
	id = "headshot",
	owner = "명사수",
	icon = "src/sprites/icons/skills/08Headshot.png",
	cooldown = 4,
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Headshot",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 2,
		bonusDmgMul = 0.5,
		cooldown = 4,
		minRank = 2,
		kind = "Headshot",
		maxTargets = 1
	}
}
M.definitions.arcane_orb = {
	name = "마력 구체",
	description = "마력 구체를 발사하여 주변 적들에게 {atk.png} 110% 광역 피해를 입힙니다.",
	ownerKey = "주술사",
	id = "arcane_orb",
	owner = "주술사",
	duration = 0,
	cooldown = 4,
	icon = "src/sprites/icons/skills/15ArcaneOrb.png",
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Arcane Orb",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		minRank = 2,
		maxTargets = 3,
		kind = "ArcaneOrb",
		cooldown = 4,
		dmgMul = 1.1
	}
}
M.definitions.binding_bolt = {
	name = "구속 마탄",
	description = "마탄을 발사해 {atk.png} 125% 피해를 입히고, 1초 동안 구속 시킵니다.",
	ownerKey = "엘프법사",
	id = "binding_bolt",
	owner = "엘프 법사",
	duration = 1,
	cooldown = 4,
	icon = "src/sprites/icons/skills/39BindingBolt.png",
	category = "attack_bind",
	activationType = "active",
	target = "enemy",
	nameEn = "Binding Bolt",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1.25,
		bindDur = 1,
		duration = 1,
		cooldown = 4,
		minRank = 2,
		kind = "BindingBolt",
		maxTargets = 1
	}
}
M.definitions.savage_tusk = {
	name = "거친 엄니",
	description = "멧돼지 1마리를 부릅니다. 멧돼지는 죽기 전까지 함께 싸우며, 이미 멧돼지가 있으면 체력을 회복시킵니다.",
	ownerKey = "야생법사",
	id = "savage_tusk",
	owner = "야생 법사",
	duration = 0,
	cooldown = 8,
	icon = "src/sprites/icons/skills/40SavageTusk.png",
	category = "summon",
	activationType = "active",
	target = "summon",
	nameEn = "Savage Tusk",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		summonFrame = 8,
		healAmount = 35,
		healFrac = 1,
		cooldown = 8,
		summonHpFrac = 0.75,
		duration = 1.05,
		summonSkin = "Boar",
		activeAnim = "attack",
		minRank = 2,
		summonSym = "멧돼지 (Boar.png)",
		kind = "SavageTusk",
		summonAtkFrac = 0.8
	}
}
M.definitions.mountain_roar = {
	name = "산짐승의 포효",
	description = "곰 1마리를 부릅니다. 곰은 등장 시 주변 적의 공격을 끌어당기며, 이미 곰이 있으면 체력을 회복시킵니다.",
	ownerKey = "원시법사",
	id = "mountain_roar",
	owner = "원시 법사",
	duration = 0,
	cooldown = 10,
	icon = "src/sprites/icons/skills/42MountainRoar.png",
	category = "summon_disrupt",
	activationType = "active",
	target = "summon",
	nameEn = "Mountain Roar",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		summonFrame = 8,
		healAmount = 50,
		duration = 1.05,
		cooldown = 10,
		summonHpFrac = 1.1,
		activeAnim = "attack",
		summonSkin = "Bear",
		tauntRadius = 150,
		minRank = 3,
		summonSym = "곰 (Bear)",
		kind = "MountainRoar",
		summonAtkFrac = 0.9
	}
}
M.definitions.binding_circle = {
	name = "구속 결계",
	description = "결계를 펼쳐 최대 3명에게 각각 {atk.png} 90% 피해를 입히고, 1초 동안 구속 시킵니다.",
	ownerKey = "엘프 현자",
	id = "binding_circle",
	owner = "엘프 현자",
	duration = 1.2,
	cooldown = 5,
	icon = "src/sprites/icons/skills/41BindingCircle.png",
	category = "attack_bind",
	activationType = "active",
	target = "enemy",
	nameEn = "Binding Circle",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 0.9,
		bindDur = 1,
		duration = 1.2,
		cooldown = 5,
		minRank = 3,
		kind = "BindingCircle",
		maxTargets = 3
	}
}
M.definitions.arcane_core = {
	name = "마력핵",
	description = "2초 동안 주변 적에게 지속적으로 {atk.png} 40% 피해를 입히는 마력핵을 생성합니다.",
	icon = "src/sprites/icons/skills/16ArcaneCore.png",
	id = "arcane_core",
	owner = "대주술사",
	duration = 2,
	cooldown = 4,
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Arcane Core",
	effects = {},
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		kind = "ArcaneCore",
		duration = 2,
		cooldown = 4,
		minRank = 2,
		dmgMul = 0.4,
		maxTargets = 3
	}
}
M.definitions.healing_sanctuary = {
	name = "치유 성역",
	description = "치유 성역을 생성해, 3초 동안 범위 내 {hp.png} 가장 낮은 아군 3명의 {hp.png} 7%씩 회복시킵니다.",
	ownerKey = "대사제",
	id = "healing_sanctuary",
	owner = "대사제",
	duration = 3,
	cooldown = 4,
	icon = "src/sprites/icons/skills/18HealingSanctuary.png",
	category = "heal",
	activationType = "active",
	target = "ally",
	nameEn = "Healing Sanctuary",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		duration = 3,
		minRank = 2,
		healFrac = 0.07,
		cooldown = 4,
		range = 120,
		interval = 0.5,
		kind = "HealingSanctuary",
		maxTargets = 3
	}
}
M.definitions.battle_cry = {
	name = "전투 함성",
	description = "함성을 질러 3초 동안 자신의 {atk.png} +20%를 얻고, 주변 적 최대 3명에게 {atk.png} -15%를 부여합니다.",
	ownerKey = "바이킹",
	id = "battle_cry",
	owner = "바이킹",
	duration = 3,
	cooldown = 5,
	icon = "src/sprites/icons/skills/32BattleCry.png",
	category = "buff_debuff",
	activationType = "active",
	target = "self_nearby_enemy",
	nameEn = "Battle Cry",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		atkDebuffFrac = 0.15,
		activeAnim = "attack3",
		duration = 3,
		cooldown = 5,
		atkBuffFrac = 0.2,
		range = 140,
		minRank = 2,
		kind = "BattleCry",
		maxTargets = 3
	}
}
M.definitions.berserk_axe = {
	name = "광전 도끼",
	description = "도끼를 던져 {atk.png} 160% 피해를 입히고, 3초 동안 자신의 {atk.png} +25%를 얻습니다.",
	ownerKey = "바바리안",
	id = "berserk_axe",
	owner = "바바리안",
	duration = 3,
	cooldown = 5,
	icon = "src/sprites/icons/skills/34BerserkAxe.png",
	category = "attack_buff",
	activationType = "active",
	target = "enemy",
	nameEn = "Berserk Axe",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1.6,
		activeAnim = "attack2",
		duration = 3,
		cooldown = 5,
		atkBuffFrac = 0.25,
		range = 180,
		minRank = 3,
		kind = "BerserkAxe",
		maxTargets = 1
	}
}
M.definitions.blood_surge = {
	name = "혈기 충전",
	description = "와인을 마셔 혈기를 끌어올린 뒤, 2초 동안 가장 가까운 적을 집중 공격하며 {atk.png} 80% 피해를 3회 빠르게 입힙니다.",
	ownerKey = "황제",
	id = "blood_surge",
	owner = "황제",
	duration = 2,
	cooldown = 4,
	icon = "src/sprites/icons/skills/19BloodSurge.png",
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Blood Surge",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		range = 35,
		preAnim = "drink",
		hitInterval = 0.42,
		cooldown = 4,
		activeAnim = "attack",
		duration = 2,
		requireNearbyEnemy = true,
		preDuration = 0.6,
		minRank = 2,
		dmgMul = 0.8,
		kind = "BloodSurge",
		maxTargets = 1,
		hitCount = 3
	}
}
M.definitions.emperors_roar = {
	name = "패왕의 포효",
	description = "포효하며 힘을 끌어올린 뒤, 적에게 {atk.png} 300% 피해를 입힙니다.",
	ownerKey = "검황",
	id = "emperors_roar",
	owner = "검황",
	icon = "src/sprites/icons/skills/20EmperorsRoar.png",
	cooldown = 5,
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Emperor's Roar",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		activeAnim = "attack",
		preAnim = "attack2",
		dmgMul = 3,
		cooldown = 5,
		preDuration = 1.2,
		requireNearbyEnemy = true,
		range = 35,
		minRank = 3,
		kind = "EmperorsRoar",
		maxTargets = 1
	}
}
M.definitions.piercing_thrust = {
	name = "관통 찌르기",
	description = "전방을 찔러 최대 2명의 적에게 {atk.png} 120% 관통 피해를 입힙니다.",
	ownerKey = "베테랑",
	id = "piercing_thrust",
	owner = "베테랑",
	icon = "src/sprites/icons/skills/21PiercingThrust.png",
	cooldown = 4,
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Piercing Thrust",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		minRank = 2,
		maxTargets = 2,
		kind = "PiercingThrust",
		cooldown = 4,
		dmgMul = 1.2
	}
}
M.definitions.earth_crush = {
	name = "대지 격파",
	description = "지면을 강타해 최대 2명의 적에게 각각 {atk.png} 160% 피해를 입힙니다.",
	ownerKey = "장군",
	id = "earth_crush",
	owner = "장군",
	duration = 0,
	cooldown = 4,
	icon = "src/sprites/icons/skills/22EarthCrush.png",
	category = "attack",
	activationType = "active",
	target = "enemy",
	nameEn = "Earth Crush",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		minRank = 2,
		maxTargets = 2,
		kind = "EarthCrush",
		cooldown = 4,
		dmgMul = 1.6
	}
}
M.definitions.guard_thrust = {
	name = "견제 찌르기",
	description = "적을 찔러 {atk.png} 120% 피해를 입히고, 대상에게 {aspd.png} -15%를 부여합니다.",
	ownerKey = "엘프병사",
	id = "guard_thrust",
	owner = "엘프병사",
	duration = 2,
	cooldown = 4,
	icon = "src/sprites/icons/skills/23GuardThrust.png",
	category = "attack_debuff",
	activationType = "active",
	target = "enemy",
	nameEn = "Guard Thrust",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1.2,
		cooldown = 4,
		duration = 2,
		aspdSlowFrac = 0.15,
		minRank = 2,
		kind = "GuardThrust",
		maxTargets = 1
	}
}
M.definitions.heavy_kick = {
	name = "묵직한 발차기",
	description = "적을 걷어차 {atk.png} 100% 피해를 입히고, 대상에게 {spd.png} -30%를 부여합니다.",
	ownerKey = "사수 병사",
	id = "heavy_kick",
	owner = "사수 병사",
	duration = 4,
	cooldown = 4,
	icon = "src/sprites/icons/skills/24HeavyKick.png",
	category = "attack_disrupt",
	activationType = "active",
	target = "enemy",
	nameEn = "Heavy Kick",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1,
		cooldown = 4,
		duration = 4,
		moveSlowFrac = 0.3,
		minRank = 2,
		kind = "HeavyKick",
		maxTargets = 1
	}
}
M.definitions.beast_kick = {
	name = "야수 발차기",
	description = "적 2명을 걷어차 각각 {atk.png} 110% 피해를 입히고, 상대에게 {spd.png} -40%를 부여합니다.",
	ownerKey = "바그",
	id = "beast_kick",
	owner = "바그",
	duration = 3,
	cooldown = 4,
	icon = "src/sprites/icons/skills/26BeastKick.png",
	category = "attack_disrupt",
	activationType = "active",
	target = "enemy",
	nameEn = "Beast Kick",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1.1,
		cooldown = 4,
		duration = 3,
		moveSlowFrac = 0.4,
		minRank = 3,
		kind = "BeastKick",
		maxTargets = 2
	}
}
M.definitions.guardblade = {
	name = "수호검",
	description = "마법검으로 최대 2명에게 {atk.png} 100% 피해를 입히고, 2초 동안 받는 피해 -20%.",
	ownerKey = "엘프기사",
	id = "guardblade",
	owner = "엘프기사",
	duration = 2,
	cooldown = 4,
	icon = "src/sprites/icons/skills/25Guardblade.png",
	category = "attack_defense",
	activationType = "active",
	target = "enemy",
	nameEn = "Guardblade",
	runtime = {
		hpBarLiftBars = 1,
		damageReduction = 0.2,
		showBarInBattle = true,
		alwaysShowBarInBattle = true,
		kind = "Guardblade",
		duration = 2,
		cooldown = 4,
		minRank = 3,
		dmgMul = 1,
		maxTargets = 2
	}
}
M.definitions.assault_guard = {
	name = "강습 방어",
	description = "적을 공격해 {atk.png} 130% 피해를 입히고, 2초 동안 받는 피해 -20%.",
	ownerKey = "엘프 기병",
	id = "assault_guard",
	owner = "엘프 기병",
	duration = 2,
	cooldown = 4,
	icon = "src/sprites/icons/skills/35AssaultGuard.png",
	category = "attack_defense",
	activationType = "active",
	target = "enemy",
	nameEn = "Assault Guard",
	runtime = {
		hpBarLiftBars = 1,
		damageReduction = 0.2,
		showBarInBattle = true,
		alwaysShowBarInBattle = true,
		kind = "AssaultGuard",
		duration = 2,
		cooldown = 4,
		minRank = 2,
		dmgMul = 1.3,
		maxTargets = 1
	}
}
M.definitions.assault_barrier = {
	name = "강습 방벽",
	description = "날개짓으로 최대 2명에게 각각 {atk.png} 100% 피해를 입히고, 자신과 체력이 가장 낮은 주변 아군 1명이 받는 피해 -20%.",
	ownerKey = "하이 엘프 기병",
	id = "assault_barrier",
	owner = "하이 엘프 기병",
	duration = 2.5,
	cooldown = 5,
	icon = "src/sprites/icons/skills/37AssaultBarrier.png",
	category = "attack_defense",
	activationType = "active",
	target = "enemy_ally_self",
	nameEn = "Assault Barrier",
	runtime = {
		hpBarLiftBars = 1,
		damageReduction = 0.2,
		showBarInBattle = true,
		allyRange = 120,
		activeAnim = "fly",
		duration = 2.5,
		cooldown = 5,
		alwaysShowBarInBattle = true,
		kind = "AssaultBarrier",
		range = 160,
		minRank = 2,
		dmgMul = 1,
		maxTargets = 2
	}
}
M.definitions.life_sap = {
	name = "생명의 수액",
	description = "적을 후려쳐 {atk.png} 115% 피해를 입히고, 자신의 최대 체력 8%를 회복합니다.",
	ownerKey = "엔트",
	id = "life_sap",
	owner = "엔트",
	duration = 0,
	cooldown = 5,
	icon = "src/sprites/icons/skills/43LifeSap.png",
	category = "attack_heal",
	activationType = "active",
	target = "enemy_self",
	nameEn = "Life Sap",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		duration = 0.5,
		dmgMul = 1.15,
		healFracOfMaxHp = 0.08,
		cooldown = 5,
		minRank = 2,
		kind = "LifeSap",
		maxTargets = 1
	}
}
M.definitions.root_drain = {
	name = "뿌리 흡수",
	description = "뿌리로 주변 최대 3명에게 각각 {atk.png} 80% 피해를 입히고, 피해를 입힌 적 1명당 자신의 최대 체력 4%를 회복합니다.",
	ownerKey = "엔트로드",
	id = "root_drain",
	owner = "엔트로드",
	duration = 0,
	cooldown = 5,
	icon = "src/sprites/icons/skills/45RootDrain.png",
	category = "attack_heal",
	activationType = "active",
	target = "nearby_enemy_self",
	nameEn = "Root Drain",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		duration = 0.64,
		activeAnim = "attack2",
		healFracOfMaxHp = 0.04,
		cooldown = 5,
		dmgMul = 0.8,
		minRank = 3,
		radius = 110,
		kind = "RootDrain",
		maxTargets = 3
	}
}
M.definitions.volt_saw = {
	name = "전류 톱날",
	description = "전류가 흐르는 톱으로 적을 베어 {atk.png} 150% 피해를 입히고, 주변 최대 2명에게 각각 {atk.png} 80% 피해를 입힙니다.",
	ownerKey = "빅터",
	id = "volt_saw",
	owner = "빅터",
	duration = 0,
	cooldown = 4,
	icon = "src/sprites/icons/skills/44VoltSaw.png",
	category = "attack_aoe",
	activationType = "active",
	target = "enemy",
	nameEn = "Volt Saw",
	runtime = {
		splashDmgMul = 0.8,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 1.5,
		hpBarLiftBars = 1,
		duration = 0.4,
		cooldown = 4,
		minRank = 2,
		kind = "VoltSaw",
		maxTargets = 3
	}
}
M.definitions.overload_discharge = {
	name = "폭주 방전",
	description = "전류를 폭주시켜 최대 4명에게 각각 {atk.png} 90% 피해를 입힙니다. 이 피해로 적을 처치하면 가까운 적 최대 2명에게 각각 {atk.png} 45% 피해가 전이됩니다.",
	ownerKey = "프랑켄슈타인",
	id = "overload_discharge",
	owner = "프랑켄슈타인",
	duration = 0,
	cooldown = 5,
	icon = "src/sprites/icons/skills/46OverloadDischarge.png",
	category = "attack_chain",
	activationType = "active",
	target = "enemy",
	nameEn = "Overload Discharge",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		dmgMul = 0.9,
		duration = 0.4,
		cooldown = 5,
		transferTargets = 2,
		transferDmgMul = 0.45,
		minRank = 3,
		kind = "OverloadDischarge",
		maxTargets = 4
	}
}
M.definitions.assault_strike = {
	name = "강습 타격",
	description = "적을 강하게 공격해 {atk.png} 160% 피해를 입히고, 짧게 기절시킵니다.",
	ownerKey = "야만 기병",
	id = "assault_strike",
	owner = "야만 기병",
	duration = 0.5,
	cooldown = 4,
	icon = "src/sprites/icons/skills/36AssaultStrike.png",
	category = "attack_disrupt",
	activationType = "active",
	target = "enemy",
	nameEn = "Assault Strike",
	runtime = {
		hpBarLiftBars = 1,
		stunDur = 0.5,
		showBarInBattle = true,
		alwaysShowBarInBattle = true,
		kind = "AssaultStrike",
		duration = 0.5,
		cooldown = 4,
		minRank = 2,
		dmgMul = 1.6,
		maxTargets = 1
	}
}
M.definitions.frenzied_assault = {
	name = "광폭 강습",
	description = "적을 강하게 공격해 {atk.png} 180% 피해를 입히고, 짧게 기절시킨 뒤 2초 동안 자신의 {aspd.png} +20%를 얻습니다.",
	ownerKey = "광폭 기병",
	id = "frenzied_assault",
	owner = "광폭 기병",
	duration = 2,
	cooldown = 5,
	icon = "src/sprites/icons/skills/38FrenziedAssault.png",
	category = "attack_disrupt_buff",
	activationType = "active",
	target = "enemy",
	nameEn = "Frenzied Assault",
	runtime = {
		hpBarLiftBars = 1,
		stunDur = 0.5,
		showBarInBattle = true,
		alwaysShowBarInBattle = true,
		aspdBonus = 0.2,
		duration = 2,
		cooldown = 5,
		dmgMul = 1.8,
		minRank = 3,
		kind = "FrenziedAssault",
		maxTargets = 1
	}
}
M.definitions.healing_field = {
	name = "치유의 장",
	description = "치유의 장을 생성해, 3초 동안 범위 내 {hp.png} 가장 낮은 아군 2명의 {hp.png} 5%씩 회복시킵니다.",
	ownerKey = "치유술사",
	id = "healing_field",
	owner = "치유술사",
	duration = 3,
	cooldown = 4,
	icon = "src/sprites/icons/skills/17HealingField.png",
	category = "heal",
	activationType = "active",
	target = "ally",
	nameEn = "Healing Field",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		duration = 3,
		minRank = 2,
		healFrac = 0.05,
		cooldown = 4,
		range = 120,
		interval = 0.5,
		kind = "HealingField",
		maxTargets = 2
	}
}
M.definitions.guardian_challenge = {
	name = "수호 도발",
	description = "3초간 주변 최대 3명이 자신을 공격하게 하고, 받는 피해 -30%.",
	ownerKey = "엘프 보병",
	id = "guardian_challenge",
	owner = "엘프 보병",
	duration = 3,
	cooldown = 5,
	icon = "src/sprites/icons/skills/31GuardianChallenge.png",
	category = "taunt_defense",
	activationType = "active",
	target = "nearby_enemy_self",
	nameEn = "Guardian Challenge",
	runtime = {
		hpBarLiftBars = 1,
		damageReduction = 0.3,
		showBarInBattle = true,
		alwaysShowBarInBattle = true,
		duration = 3,
		cooldown = 5,
		range = 140,
		minRank = 2,
		kind = "GuardianChallenge",
		maxTargets = 3
	}
}
M.definitions.ironwall_challenge = {
	name = "철벽 도발",
	description = "3초간 주변 최대 4명이 자신을 공격하게 하고, 방패를 들어 1.5초 동안 모든 피해를 막습니다.",
	ownerKey = "하이 엘프 보병",
	id = "ironwall_challenge",
	owner = "하이 엘프 보병",
	duration = 3,
	cooldown = 5,
	icon = "src/sprites/icons/skills/33IronwallChallenge.png",
	category = "defense_taunt",
	activationType = "active",
	target = "self_nearby_enemy",
	nameEn = "Ironwall Challenge",
	runtime = {
		hpBarLiftBars = 1,
		blockDuration = 1.5,
		showBarInBattle = true,
		alwaysShowBarInBattle = true,
		activeAnim = "shield",
		duration = 3,
		cooldown = 5,
		range = 160,
		minRank = 3,
		kind = "IronwallChallenge",
		maxTargets = 4
	}
}
M.definitions.two_faced_card = {
	name = "양면 카드",
	maxTargets = 1,
	ownerKey = "Jester",
	id = "two_faced_card",
	owner = "광대",
	duration = 0,
	cooldown = 6,
	description = "무작위 카드를 사용합니다. [장난] 적의 다음 기본 공격을 다른 적에게. [응원] 아군 1명 즉시 기본 공격.",
	category = "trick_disrupt_support",
	icon = "src/sprites/icons/skills/47TwoFacedCard.png",
	activationType = "active",
	target = "enemy_ally",
	nameEn = "Two Faced Card",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.12,
		activeAnim = "attack2",
		maxTargets = 1,
		cooldown = 6,
		minRank = 1,
		kind = "TwoFacedCard",
		releaseFrame = 3
	}
}
M.definitions.charm = {
	name = "현혹",
	maxTargets = 1,
	ownerKey = "Trickster",
	id = "charm",
	owner = "트릭스터",
	duration = 3,
	cooldown = 7,
	description = "보스를 제외한 가장 가까운 적 1명을 3초간 아군으로 만듭니다.",
	category = "disrupt_trick",
	icon = "src/sprites/icons/skills/48Charm.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Charm",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.1,
		activeAnim = "attack2",
		duration = 3,
		cooldown = 7,
		maxTargets = 1,
		minRank = 2,
		kind = "Charm",
		releaseFrame = 3
	}
}
M.definitions.mass_charm = {
	name = "집단 현혹",
	maxTargets = 2,
	ownerKey = "Illusionist",
	id = "mass_charm",
	owner = "환술사",
	duration = 3,
	cooldown = 10,
	description = "보스를 제외한 가장 가까운 적 최대 2명을 3초간 아군으로 만듭니다.",
	category = "disrupt_trick",
	icon = "src/sprites/icons/skills/50MassCharm.png",
	activationType = "active",
	target = "enemy",
	nameEn = "Mass Charm",
	runtime = {
		hpBarLiftBars = 1,
		alwaysShowBarInBattle = true,
		showBarInBattle = true,
		animationSpeed = 0.1,
		activeAnim = "attack2",
		duration = 3,
		cooldown = 10,
		maxTargets = 2,
		minRank = 3,
		kind = "MassCharm",
		releaseFrame = 6
	}
}
M.definitions.ferret_courier = {
	name = "페럿 배달부",
	maxTargets = 1,
	ownerKey = "FerretTamer",
	id = "ferret_courier",
	owner = "페럿 조련사",
	duration = 0,
	cooldown = 7,
	description = "페럿이 아군 1명에게 카드를 배달해 남은 스킬 쿨타임을 2초 줄입니다.",
	category = "support",
	icon = "src/sprites/icons/skills/49FerretCourier.png",
	activationType = "active",
	target = "ally",
	nameEn = "Ferret Courier",
	runtime = {
		hpBarLiftBars = 1,
		ringmasterEmergenceFrame = 7,
		ringmasterAnimationSpeed = 0.16,
		animationSpeed = 0.12,
		activeAnim = "attack2",
		duration = 0,
		cooldown = 7,
		releaseFrame = 3,
		showBarInBattle = true,
		alwaysShowBarInBattle = true,
		cooldownReduction = 2,
		minRank = 2,
		kind = "FerretCourier",
		maxTargets = 1
	}
}
M.definitions.ferret_express = {
	name = "페럿 특급배달",
	maxTargets = 2,
	ownerKey = "Ringmaster",
	id = "ferret_express",
	owner = "서커스 단장",
	duration = 0,
	cooldown = 8,
	description = "페럿이 아군 최대 2명에게 카드를 배달해 남은 스킬 쿨타임을 2초 줄입니다.",
	category = "support",
	icon = "src/sprites/icons/skills/51FerretExpress.png",
	activationType = "active",
	target = "ally",
	nameEn = "Ferret Express",
	runtime = {
		hpBarLiftBars = 1,
		ringmasterEmergenceFrame = 7,
		ringmasterAnimationSpeed = 0.16,
		animationSpeed = 0.12,
		activeAnim = "attack2",
		duration = 0,
		cooldown = 8,
		releaseFrame = 3,
		showBarInBattle = true,
		alwaysShowBarInBattle = true,
		cooldownReduction = 2,
		minRank = 3,
		kind = "FerretCourier",
		maxTargets = 2
	}
}
M.byOwner = {
	["샐러맨더"] = {
		"flame_descent"
	},
	Salamander = {
		"flame_descent"
	},
	["샐러맨더 (Salamander)"] = {
		"flame_descent"
	},
	["화령술사"] = {
		"flame_call"
	},
	Flamecaller = {
		"flame_call"
	},
	["화령술사 (Flamecaller)"] = {
		"flame_call"
	},
	["운디네"] = {
		"triple_tide"
	},
	Undine = {
		"triple_tide"
	},
	["운디네 (Undine)"] = {
		"triple_tide"
	},
	["초원 기병"] = {
		"call_of_the_plains"
	},
	["후사르"] = {
		"victory_signal"
	},
	Hussar = {
		"victory_signal"
	},
	["후사르 (Hussar)"] = {
		"victory_signal"
	},
	["윙드 후사르"] = {
		"wings_of_victory"
	},
	["Winged Hussar"] = {
		"wings_of_victory"
	},
	["윙드 후사르 (Winged Hussar)"] = {
		"wings_of_victory"
	},
	["Steppe Cavalry"] = {
		"call_of_the_plains"
	},
	["초원 기병 (Steppe Cavalry)"] = {
		"call_of_the_plains"
	},
	["켄타우로스"] = {
		"wild_stampede"
	},
	Centaur = {
		"wild_stampede"
	},
	["켄타우로스 (Centaur)"] = {
		"wild_stampede"
	},
	["켄타로우스"] = {
		"wild_stampede"
	},
	["켄타로우스 (Centaur)"] = {
		"wild_stampede"
	},
	["수정술사"] = {
		"cleansing_wave"
	},
	["Crystal Mage"] = {
		"cleansing_wave"
	},
	["수정술사 (Crystal Mage)"] = {
		"cleansing_wave"
	},
	Joker = {
		"two_faced_card"
	},
	J = {
		"two_faced_card"
	},
	Jester = {
		"two_faced_card"
	},
	["광대"] = {
		"two_faced_card"
	},
	Trickster = {
		"charm"
	},
	["트릭스터"] = {
		"charm"
	},
	["트릭스터 (Trickster)"] = {
		"charm"
	},
	Illusionist = {
		"mass_charm"
	},
	["환술사"] = {
		"mass_charm"
	},
	["환술사 (Illusionist)"] = {
		"mass_charm"
	},
	FerretTamer = {
		"ferret_courier"
	},
	["Ferret Tamer"] = {
		"ferret_courier"
	},
	["페럿 조련사"] = {
		"ferret_courier"
	},
	["페럿 조련사 (Ferret Tamer)"] = {
		"ferret_courier"
	},
	Ringmaster = {
		"ferret_express"
	},
	["서커스 단장"] = {
		"ferret_express"
	},
	["서커스 단장 (Ringmaster)"] = {
		"ferret_express"
	},
	["병사"] = {
		"guard_stance"
	},
	MiniSwordMan02 = {
		"guard_stance"
	},
	["기사"] = {
		"counter_stance"
	},
	MiniSwordMan03 = {
		"counter_stance"
	},
	["해적"] = {
		"blade_wave"
	},
	["해적왕"] = {
		"storm_blade"
	},
	["석궁수"] = {
		"twin_bolt"
	},
	MiniArcherMan02 = {
		"twin_bolt"
	},
	["장궁병"] = {
		"triple_shot"
	},
	MiniArcherMan03 = {
		"triple_shot"
	},
	["엘프궁수"] = {
		"shackle_arrow"
	},
	["엘프 궁수"] = {
		"shackle_arrow"
	},
	["레인저"] = {
		"piercing_bullet"
	},
	["하이 엘프"] = {
		"gale_bow"
	},
	["데드아이"] = {
		"deadly_bullet"
	},
	["순찰자"] = {
		"precision_shot"
	},
	["명사수"] = {
		"headshot"
	},
	["창위병"] = {
		"down_strike"
	},
	MiniSpearMan02 = {
		"down_strike"
	},
	["약탈자"] = {
		"bleeding_strike"
	},
	["도끼 기병"] = {
		"blood_price"
	},
	["무법 기병"] = {
		"blood_rampage"
	},
	["무법자"] = {
		"savage_slash"
	},
	["엔트"] = {
		"life_sap"
	},
	["엔트로드"] = {
		"root_drain"
	},
	["돌격병"] = {
		"ground_slam"
	},
	["중기병"] = {
		"crushing_slam"
	},
	["주술사"] = {
		"arcane_orb"
	},
	["야생법사"] = {
		"savage_tusk"
	},
	["야생 법사"] = {
		"savage_tusk"
	},
	["원시법사"] = {
		"mountain_roar"
	},
	["원시 법사"] = {
		"mountain_roar"
	},
	["대주술사"] = {
		"arcane_core"
	},
	["치유술사"] = {
		"healing_field"
	},
	["대사제"] = {
		"healing_sanctuary"
	},
	["바이킹"] = {
		"battle_cry"
	},
	["바바리안"] = {
		"berserk_axe"
	},
	["근위병"] = {
		"impact_strike"
	},
	MiniSpearMan03 = {
		"impact_strike"
	},
	["황제"] = {
		"blood_surge"
	},
	["빅터"] = {
		"volt_saw"
	},
	["프랑켄슈타인"] = {
		"overload_discharge"
	},
	["검황"] = {
		"emperors_roar"
	},
	["베테랑"] = {
		"piercing_thrust"
	},
	["장군"] = {
		"earth_crush"
	},
	["엘프병사"] = {
		"guard_thrust"
	},
	["사수 병사"] = {
		"heavy_kick"
	},
	["성기사"] = {
		"holy_barrier"
	},
	["템플러"] = {
		"guardian_oath"
	},
	["염투사"] = {
		"flame_eruption"
	},
	["플레어"] = {
		"combustion_blast"
	},
	["화포수"] = {
		"suppressive_round"
	},
	["캐노니어"] = {
		"shatter_cannon"
	},
	["척탄병"] = {
		"timed_keg"
	},
	["폭파대장"] = {
		"concussion_bomb"
	},
	["고대 창병"] = {
		"burst_thrust"
	},
	["투기 창병"] = {
		"collision_drive"
	},
	["글래디에이터"] = {
		"spear_cyclone"
	},
	Gladiator = {
		"spear_cyclone"
	},
	["글래디에이터 (Gladiator)"] = {
		"spear_cyclone"
	},
	["스파르타"] = {
		"crushing_counter"
	},
	Spartan = {
		"crushing_counter"
	},
	["스파르타 (Spartan)"] = {
		"crushing_counter"
	},
	["바그"] = {
		"beast_kick"
	},
	["엘프기사"] = {
		"guardblade"
	},
	["엘프법사"] = {
		"binding_bolt"
	},
	["엘프 법사"] = {
		"binding_bolt"
	},
	["엘프 현자"] = {
		"binding_circle"
	},
	["엘프 기병"] = {
		"assault_guard"
	},
	["엘프기병"] = {
		"assault_guard"
	},
	["야만 기병"] = {
		"assault_strike"
	},
	["광폭 기병"] = {
		"frenzied_assault"
	},
	["엘프 보병"] = {
		"guardian_challenge"
	},
	["하이 엘프 보병"] = {
		"ironwall_challenge"
	},
	["심판관"] = {
		"judgments_radiance"
	},
	Arbiter = {
		"judgments_radiance"
	},
	["심판관 (Arbiter)"] = {
		"judgments_radiance"
	},
	["빙결여제"] = {
		"glacial_shatter"
	},
	["Frost Empress"] = {
		"glacial_shatter"
	},
	["빙결여제 (Frost Empress)"] = {
		"glacial_shatter"
	},
	["암검사"] = {
		"shadow_harvest"
	},
	["Dark Swordsman"] = {
		"shadow_harvest"
	},
	["암검사 (Dark Swordsman)"] = {
		"shadow_harvest"
	},
	["마그누스"] = {
		"ruin_tremor"
	},
	Magnus = {
		"ruin_tremor"
	},
	["마그누스 (Magnus)"] = {
		"ruin_tremor"
	},
	["암흑사수"] = {
		"arrow_rain"
	},
	["Dark Archer"] = {
		"arrow_rain"
	},
	["암흑사수 (Dark Archer)"] = {
		"arrow_rain"
	},
	["레이븐"] = {
		"twilight_barrage"
	},
	Raven = {
		"twilight_barrage"
	},
	["레이븐 (Raven)"] = {
		"twilight_barrage"
	},
	["환영사수"] = {
		"hollow_arrow"
	},
	["Illusion Archer"] = {
		"hollow_arrow"
	},
	["환영사수 (Illusion Archer)"] = {
		"hollow_arrow"
	},
	["미라지"] = {
		"devouring_arrow"
	},
	Mirage = {
		"devouring_arrow"
	},
	["미라지 (Mirage)"] = {
		"devouring_arrow"
	},
	["흑위병"] = {
		"chain_spear"
	},
	["Black Guard"] = {
		"chain_spear"
	},
	["흑위병 (Black Guard)"] = {
		"chain_spear"
	},
	["처형자"] = {
		"execution_chain"
	},
	Executioner = {
		"execution_chain"
	},
	["처형자 (Executioner)"] = {
		"execution_chain"
	},
	["망령병"] = {
		"spectral_rush"
	},
	["Wraith Spearman"] = {
		"spectral_rush"
	},
	["망령병 (Wraith Spearman)"] = {
		"spectral_rush"
	},
	SpearRevenant = {
		"spectral_return"
	},
	["심연술사"] = {
		"abyssal_ray"
	},
	["Abyss Mage"] = {
		"abyssal_ray"
	},
	["심연술사 (Abyss Mage)"] = {
		"abyssal_ray"
	},
	["아크메이지"] = {
		"arcane_unleashing"
	},
	Archmage = {
		"arcane_unleashing"
	},
	["아크메이지 (Archmage)"] = {
		"arcane_unleashing"
	},
	["흑마법사"] = {
		"life_siphon"
	},
	["Dark Mage"] = {
		"life_siphon"
	},
	["흑마법사 (Dark Mage)"] = {
		"life_siphon"
	},
	["워록"] = {
		"soul_feast"
	},
	Warlock = {
		"soul_feast"
	},
	["워록 (Warlock)"] = {
		"soul_feast"
	},
	["나이트메어"] = {
		"nightmare_flurry"
	},
	Nightmare = {
		"nightmare_flurry"
	},
	["나이트메어 (Nightmare)"] = {
		"nightmare_flurry"
	},
	["아포칼립스"] = {
		"cataclysm_flurry"
	},
	LegendarySpecter = {
		"shrink_ray"
	},
	Specter = {
		"shrink_ray"
	},
	["스펙터 (Specter)"] = {
		"shrink_ray"
	},
	CrownRevenant = {
		"titans_gaze"
	},
	["타이탄"] = {
		"titans_gaze"
	},
	Titan = {
		"titans_gaze"
	},
	["타이탄 (Titan)"] = {
		"titans_gaze"
	},
	["팬텀"] = {
		"flash_barrage"
	},
	Phantom = {
		"flash_barrage"
	},
	["팬텀 (Phantom)"] = {
		"flash_barrage"
	},
	["성배기사"] = {
		"grail_swordfall"
	},
	["Grail Knight"] = {
		"grail_swordfall"
	},
	["성배기사 (Grail Knight)"] = {
		"grail_swordfall"
	},
	["큐피드"] = {
		"salvation_arrow"
	},
	Cupid = {
		"salvation_arrow"
	},
	["큐피드 (Cupid)"] = {
		"salvation_arrow"
	},
	["세라프"] = {
		"celestial_return"
	},
	Seraph = {
		"celestial_return"
	},
	["세라프 (Seraph)"] = {
		"celestial_return"
	},
	["은빛사수"] = {
		"chain_snipe"
	},
	["Silver Sniper"] = {
		"chain_snipe"
	},
	["은빛사수 (Silver Sniper)"] = {
		"chain_snipe"
	},
	["이클립스"] = {
		"eclipse_snipe"
	},
	Eclipse = {
		"eclipse_snipe"
	},
	["이클립스 (Eclipse)"] = {
		"eclipse_snipe"
	},
	["예지술사"] = {
		"spell_echo"
	},
	Diviner = {
		"spell_echo"
	},
	["예지술사 (Diviner)"] = {
		"spell_echo"
	},
	["예언자"] = {
		"prophetic_mirror"
	},
	Oracle = {
		"prophetic_mirror"
	},
	["예언자 (Oracle)"] = {
		"prophetic_mirror"
	},
	["리치"] = {
		"call_of_the_dead"
	},
	Lich = {
		"call_of_the_dead"
	},
	["리치 (Lich)"] = {
		"call_of_the_dead"
	},
	["리치로드"] = {
		"legion_of_the_dead"
	},
	["Lich Lord"] = {
		"legion_of_the_dead"
	},
	["리치로드 (Lich Lord)"] = {
		"legion_of_the_dead"
	},
	["실반"] = {
		"bramble_prison"
	},
	Sylvan = {
		"bramble_prison"
	},
	["실반 (Sylvan)"] = {
		"bramble_prison"
	},
	["숲의 심장"] = {
		"elderwood_prison"
	},
	Wildheart = {
		"elderwood_prison"
	},
	["숲의 심장 (Wildheart)"] = {
		"elderwood_prison"
	},
	["페이즈"] = {
		"dimensional_duel"
	},
	Phase = {
		"dimensional_duel"
	},
	["페이즈 (Phase)"] = {
		"dimensional_duel"
	},
	["대천사"] = {
		"heavens_judgment"
	},
	Archangel = {
		"heavens_judgment"
	},
	["대천사 (Archangel)"] = {
		"heavens_judgment"
	},
	["도미니온"] = {
		"absolute_judgment"
	},
	Dominion = {
		"absolute_judgment"
	},
	["도미니온 (Dominion)"] = {
		"absolute_judgment"
	},
	["타락천사"] = {
		"rupturing_descent"
	},
	["Fallen Angel"] = {
		"rupturing_descent"
	},
	["타락천사 (Fallen Angel)"] = {
		"rupturing_descent"
	},
	["파멸의 천사"] = {
		"doom_resonance"
	},
	["Angel of Ruin"] = {
		"doom_resonance"
	},
	["파멸의 천사 (Angel of Ruin)"] = {
		"doom_resonance"
	},
	["크로노워커"] = {
		"temporal_assault"
	},
	["Chrono Walker"] = {
		"temporal_assault"
	},
	["크로노워커 (Chrono Walker)"] = {
		"temporal_assault"
	},
	["천공병"] = {
		"rift_arsenal"
	},
	["Sky Spearman"] = {
		"rift_arsenal"
	},
	["천공병 (Sky Spearman)"] = {
		"rift_arsenal"
	},
	["발키리"] = {
		"celestial_arsenal"
	},
	Valkyrie = {
		"celestial_arsenal"
	},
	["발키리 (Valkyrie)"] = {
		"celestial_arsenal"
	},
	["창술사"] = {
		"lance_extension"
	},
	["Spear Adept"] = {
		"lance_extension"
	},
	["창술사 (Spear Adept)"] = {
		"lance_extension"
	},
	["랜스마스터"] = {
		"peerless_spear"
	},
	["Lance Master"] = {
		"peerless_spear"
	},
	["랜스마스터 (Lance Master)"] = {
		"peerless_spear"
	},
	["백기사"] = {
		"guardian_swordfall"
	},
	["White Knight"] = {
		"guardian_swordfall"
	},
	["백기사 (White Knight)"] = {
		"guardian_swordfall"
	},
	["듀라한"] = {
		"flash_slash"
	},
	Dullahan = {
		"flash_slash"
	},
	["듀라한 (Dullahan)"] = {
		"flash_slash"
	},
	["리퍼"] = {
		"reapers_dance"
	},
	Reaper = {
		"reapers_dance"
	},
	["리퍼 (Reaper)"] = {
		"reapers_dance"
	},
	["소울리퍼"] = {
		"soul_severance"
	},
	["Soul Reaper"] = {
		"soul_severance"
	},
	["소울리퍼 (Soul Reaper)"] = {
		"soul_severance"
	},
	Apocalypse = {
		"cataclysm_flurry"
	},
	["아포칼립스 (Apocalypse)"] = {
		"cataclysm_flurry"
	},
	["월광사제"] = {
		"moonlit_memory"
	},
	["Moon Priestess"] = {
		"moonlit_memory"
	},
	["월광사제 (Moon Priestess)"] = {
		"moonlit_memory"
	},
	["초승달 여왕"] = {
		"crescent_requital"
	},
	["Crescent Queen"] = {
		"crescent_requital"
	},
	["초승달 여왕 (Crescent Queen)"] = {
		"crescent_requital"
	},
	["게이즈"] = {
		"arcane_collapse"
	},
	Gaze = {
		"arcane_collapse"
	},
	["게이즈 (Gaze)"] = {
		"arcane_collapse"
	},
	["마검사"] = {
		"spellblade_vortex"
	},
	["Magic Swordsman"] = {
		"spellblade_vortex"
	},
	["마검사 (Magic Swordsman)"] = {
		"spellblade_vortex"
	},
	["서리칼날"] = {
		"frost_spike"
	},
	Frostblade = {
		"frost_spike"
	},
	["서리칼날 (Frostblade)"] = {
		"frost_spike"
	},
	RarePaladin = {
		"condemning_strike"
	},
	Paladin = {
		"condemning_strike"
	},
	["팔라딘 (Paladin)"] = {
		"condemning_strike"
	},
	["하이 엘프 기병"] = {
		"assault_barrier"
	}
}


-- 单位身份字段的查看顺序（与 randomoption 的同名表不同：这里没有 asset，有 sym）
local IDENTITY_FIELDS = {
	"subclass",
	"subclassKey",
	"subclassName",
	"name",
	"id",
	"sym"
}

-- 收集单位可拥有的技能 id：依次用各身份字段查 byOwner，
-- 过滤掉已收集的、以及 runtime.minRank 高于单位 rank 的技能
local function getSkillIdsForUnit(unit)
	local result = {}
	local seen = {}
	local rank = unit and tonumber(unit.rank)
	local identityValues = {}

	for _, field in ipairs(IDENTITY_FIELDS) do
		local value = unit and unit[field]

		if value then
			table.insert(identityValues, value)
		end
	end

	for _, key in ipairs(identityValues) do
		local skillIds = key and M.byOwner[key]

		if skillIds then
			for _, skillId in ipairs(skillIds) do
				local def = M.definitions[skillId]
				local minRank = def and def.runtime and tonumber(def.runtime.minRank)

				if def and not seen[skillId] and (not rank or not minRank or minRank <= rank) then
					seen[skillId] = true

					table.insert(result, skillId)
				end
			end
		end
	end

	return result
end

-- 按 id 取技能定义
function M.get(id)
	return M.definitions[id]
end

-- 单位拥有的全部技能定义（按 byOwner 顺序）
function M.getSkillsForUnit(unit)
	local result = {}

	for _, skillId in ipairs(getSkillIdsForUnit(unit)) do
		table.insert(result, M.definitions[skillId])
	end

	return result
end

-- 是否“计时攻击技能”：主动、有 runtime、冷却 > 0，
-- 且 category 含 attack 或以 aoe_ 开头
function M.isTimedAttackSkill(def)
	local runtime = def and def.runtime
	local category = def and def.category or ""

	return def and def.activationType == "active" and runtime ~= nil and (tonumber(runtime.cooldown or def.cooldown) or 0) > 0 and (category:find("attack", 1, true) ~= nil or category:sub(1, 4) == "aoe_")
end

-- 单位是否拥有计时攻击技能
function M.hasAttackSkillForUnit(unit)
	for _, def in ipairs(M.getSkillsForUnit(unit)) do
		if M.isTimedAttackSkill(def) then
			return true
		end
	end

	return false
end

-- 单位是否拥有治疗技能（category == "heal"）；
-- 只有 asset、没有子类键的单位先把 asset 换成 subclassKey 再查
function M.hasHealSkillForUnit(unit)
	if type(unit) ~= "table" then
		return false
	end

	local probe = unit

	if unit.asset and not unit.subclass and not unit.subclassKey then
		probe = {
			id = unit.id,
			name = unit.name,
			subclassKey = unit.asset
		}
	end

	for _, def in ipairs(M.getSkillsForUnit(probe)) do
		if def and def.category == "heal" then
			return true
		end
	end

	return false
end

-- 是否存在 runtime.kind 等于给定 kind 的计时攻击技能
function M.isAttackSkillKind(kind)
	for _, def in pairs(M.definitions) do
		if def.runtime and def.runtime.kind == kind and M.isTimedAttackSkill(def) then
			return true
		end
	end

	return false
end

-- 单位是否拥有可用的主动技能：主动、有 runtime、冷却 > 0
-- （冷却优先取 runtime.cooldown，其次定义本体的 cooldown）
function M.hasActiveSkillForUnit(unit)
	for _, def in ipairs(M.getSkillsForUnit(unit)) do
		local runtime = def and def.runtime
		local cooldown = tonumber(runtime and runtime.cooldown or def and def.cooldown or 0) or 0

		if def and def.activationType == "active" and runtime and cooldown > 0 then
			return true
		end
	end

	return false
end

-- 把单位的主技能信息写回单位：技能列表、主技能、本地化名称/描述、图标、
-- 血条显示相关标记；没有技能时清空这些字段并返回 nil
function M.applyToUnit(unit)
	if not unit then
		return nil
	end

	local skills = M.getSkillsForUnit(unit)

	if #skills == 0 then
		unit.skillDefs = nil
		unit.primarySkillDef = nil
		unit.skillName = nil
		unit.skillDesc = nil
		unit.skillIcon = nil
		unit.showSkillBarInBattle = nil
		unit.alwaysShowBarInBattle = nil
		unit.hpBarLiftBars = nil

		return nil
	end

	unit.skillDefs = skills
	unit.primarySkillDef = skills[1]

	local lang = _G.currentGameLang or "ko"

	unit.skillName = language.getSkillName(skills[1].id, skills[1].name, lang)
	unit.skillDesc = language.getSkillDesc(skills[1].id, skills[1].description, lang)
	unit.skillIcon = skills[1].icon
	unit.showSkillBarInBattle = skills[1].runtime and skills[1].runtime.showBarInBattle == true or nil
	unit.alwaysShowBarInBattle = skills[1].runtime and skills[1].runtime.alwaysShowBarInBattle == true or nil
	unit.hpBarLiftBars = skills[1].runtime and skills[1].runtime.hpBarLiftBars or nil

	return skills
end

return M
