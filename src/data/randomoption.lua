-- randomoption.lua 还原（由 LuaJIT 字节码反编译 + 对照反汇编手工修正）
-- 原文件: Slotbound-iOS/src/data/randomoption.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 随机词条（特性）数据与抽取逻辑。catalog 是 32 条词条的静态表，
--           rollForSpawn / rollForSpawnExcluding / rollForId 按解锁、职业、来源、
--           稀有度等条件过滤后加权抽取一条词条及其变体；normalizeOption 负责
--           把旧存档里的词条数值修正到当前版本的合法范围。

local M = {
	iconCanvasSize = 18,
	catalog = {
		{
			source = "Spawn",
			rarity = "common",
			effect = "{atk.png} +6~10%",
			id = "01",
			icon = "src/sprites/icons/randomoption/01attackup.png",
			name = "전투 본능",
			variants = {
				{
					value = "+6%",
					chance = 0.4
				},
				{
					value = "+7%",
					chance = 0.25
				},
				{
					value = "+8%",
					chance = 0.18
				},
				{
					value = "+9%",
					chance = 0.12
				},
				{
					value = "+10%",
					chance = 0.05
				}
			}
		},
		{
			source = "Spawn",
			rarity = "common",
			effect = "{hp.png} +8~12%",
			id = "02",
			icon = "src/sprites/icons/randomoption/02hpup.png",
			name = "생존 본능",
			variants = {
				{
					value = "+8%",
					chance = 0.4
				},
				{
					value = "+9%",
					chance = 0.25
				},
				{
					value = "+10%",
					chance = 0.18
				},
				{
					value = "+11%",
					chance = 0.12
				},
				{
					value = "+12%",
					chance = 0.05
				}
			}
		},
		{
			source = "Spawn",
			rarity = "common",
			effect = "{aspd.png} +4~8%",
			id = "03",
			icon = "src/sprites/icons/randomoption/03aspdup.png",
			name = "반사 신경",
			variants = {
				{
					value = "+4%",
					chance = 0.4
				},
				{
					value = "+5%",
					chance = 0.25
				},
				{
					value = "+6%",
					chance = 0.18
				},
				{
					value = "+7%",
					chance = 0.12
				},
				{
					value = "+8%",
					chance = 0.05
				}
			}
		},
		{
			source = "Both",
			rarity = "common",
			effect = "첫 공격 피해 {atk.png} +60~120%",
			id = "04",
			icon = "src/sprites/icons/randomoption/04firsthit.png",
			name = "개시 일격",
			variants = {
				{
					value = "+60%",
					chance = 0.4
				},
				{
					value = "+75%",
					chance = 0.25
				},
				{
					value = "+90%",
					chance = 0.18
				},
				{
					value = "+105%",
					chance = 0.12
				},
				{
					value = "+120%",
					chance = 0.05
				}
			}
		},
		{
			source = "Both",
			rarity = "common",
			effect = "마지막 적 피해 {atk.png} +12~24%",
			id = "05",
			icon = "src/sprites/icons/randomoption/05lasthit.png",
			name = "마무리 일격",
			variants = {
				{
					value = "+12%",
					chance = 0.4
				},
				{
					value = "+15%",
					chance = 0.25
				},
				{
					value = "+18%",
					chance = 0.18
				},
				{
					value = "+21%",
					chance = 0.12
				},
				{
					value = "+24%",
					chance = 0.05
				}
			}
		},
		{
			source = "Both",
			rarity = "rare",
			effect = "적 처치 시 5초간 {aspd.png} +15~35%",
			id = "06",
			icon = "src/sprites/icons/randomoption/06killhaste.png",
			name = "처치 가속",
			variants = {
				{
					value = "+15%",
					chance = 0.4
				},
				{
					value = "+20%",
					chance = 0.25
				},
				{
					value = "+25%",
					chance = 0.18
				},
				{
					value = "+30%",
					chance = 0.12
				},
				{
					value = "+35%",
					chance = 0.05
				}
			}
		},
		{
			source = "Both",
			rarity = "common",
			effect = "사망시 {hp.png} 1로 한번 1초간 생존",
			id = "07",
			icon = "src/sprites/icons/randomoption/07survive.png",
			name = "불굴",
			variants = {
				{
					value = "1회",
					chance = 1
				}
			}
		},
		{
			source = "Both",
			rarity = "rare",
			effect = "{atk.png} +18~32% / 받는 피해 +10~18%",
			id = "08",
			icon = "src/sprites/icons/randomoption/08berserk.png",
			name = "광기",
			variants = {
				{
					chance = 0.4,
					value = "+18%",
					dmgTaken = "+10%"
				},
				{
					chance = 0.25,
					value = "+22%",
					dmgTaken = "+12%"
				},
				{
					chance = 0.18,
					value = "+26%",
					dmgTaken = "+14%"
				},
				{
					chance = 0.12,
					value = "+29%",
					dmgTaken = "+16%"
				},
				{
					chance = 0.05,
					value = "+32%",
					dmgTaken = "+18%"
				}
			}
		},
		{
			source = "Both",
			rarity = "rare",
			effect = "잃은 HP 비례 {atk.png} 최대 +25~45%",
			id = "09",
			icon = "src/sprites/icons/randomoption/09bloodrage.png",
			name = "피의 사투",
			variants = {
				{
					value = "+25%",
					chance = 0.4
				},
				{
					value = "+30%",
					chance = 0.25
				},
				{
					value = "+35%",
					chance = 0.18
				},
				{
					value = "+40%",
					chance = 0.12
				},
				{
					value = "+45%",
					chance = 0.05
				}
			}
		},
		{
			source = "Both",
			rarity = "rare",
			effect = "전투 시작 후 2초마다 {atk.png} +3~7% (최대 5중첩)",
			id = "10",
			icon = "src/sprites/icons/randomoption/10battlefervor.png",
			name = "전투 고조",
			variants = {
				{
					value = "+3%",
					chance = 0.4
				},
				{
					value = "+4%",
					chance = 0.25
				},
				{
					value = "+5%",
					chance = 0.18
				},
				{
					value = "+6%",
					chance = 0.12
				},
				{
					value = "+7%",
					chance = 0.05
				}
			}
		},
		{
			source = "Both",
			initiallyUnlocked = false,
			effect = "쓰러진 아군 1명당 {atk.png} +4~8%",
			id = "11",
			name = "혈전",
			rarity = "rare",
			icon = "src/sprites/icons/randomoption/11allydeath.png",
			variants = {
				{
					value = "+4%",
					chance = 0.4
				},
				{
					value = "+5%",
					chance = 0.25
				},
				{
					value = "+6%",
					chance = 0.18
				},
				{
					value = "+7%",
					chance = 0.12
				},
				{
					value = "+8%",
					chance = 0.05
				}
			}
		},
		{
			source = "Spawn",
			effect = "흡수될 시 흡수 LV +1~5",
			id = "12",
			icon = "src/sprites/icons/randomoption/12concentrate.png",
			name = "도시락",
			rarity = "common",
			permittedGrades = {
				rare = true,
				normal = true,
				advanced = true
			},
			variants = {
				{
					value = "+1",
					chance = 0.4
				},
				{
					value = "+2",
					chance = 0.25
				},
				{
					value = "+3",
					chance = 0.18
				},
				{
					value = "+4",
					chance = 0.12
				},
				{
					value = "+5",
					chance = 0.05
				}
			}
		},
		{
			source = "Spawn",
			effect = "흡수될 시 {essence.png} +1~5",
			id = "13",
			icon = "src/sprites/icons/randomoption/13jungsu.png",
			name = "황금알",
			rarity = "common",
			permittedGrades = {
				rare = true,
				normal = true,
				advanced = true
			},
			variants = {
				{
					value = "+1",
					chance = 0.4
				},
				{
					value = "+2",
					chance = 0.25
				},
				{
					value = "+3",
					chance = 0.18
				},
				{
					value = "+4",
					chance = 0.12
				},
				{
					value = "+5",
					chance = 0.05
				}
			}
		},
		{
			source = "Promotion",
			effect = "최대 유닛수에 해당 유닛 미적용",
			incompatibleWith = "32",
			id = "14",
			icon = "src/sprites/icons/randomoption/14slotsplus.png",
			rarity = "legend",
			initiallyUnlocked = false,
			name = "통솔력",
			variants = {
				{
					value = "적용",
					chance = 1
				}
			}
		},
		{
			source = "Promotion",
			rarity = "legend",
			effect = "HP 50% 초과: {atk.png} +20%, HP 50% 이하: 받는 피해 -20%",
			id = "15",
			icon = "src/sprites/icons/randomoption/15combatshift.png",
			name = "공수 전환",
			variants = {
				{
					damageReduction = "-20%",
					chance = 1,
					value = "+20%"
				}
			}
		},
		{
			source = "Both",
			rarity = "rare",
			effect = "적 처치 시 최대 {hp.png}의 4~8% 회복. 전투당 최대 3회",
			id = "16",
			icon = "src/sprites/icons/randomoption/16victoryfeast.png",
			name = "처치 회복",
			variants = {
				{
					value = "4%",
					chance = 0.4
				},
				{
					value = "5%",
					chance = 0.25
				},
				{
					value = "6%",
					chance = 0.18
				},
				{
					value = "7%",
					chance = 0.12
				},
				{
					value = "8%",
					chance = 0.05
				}
			}
		},
		{
			source = "Promotion",
			rarity = "rare",
			effect = "같은 계열의 다른 아군이 없으면 {atk.png} +8~16%, 받는 피해 -3~7%",
			id = "17",
			icon = "src/sprites/icons/randomoption/17lonewolf.png",
			name = "독보적",
			variants = {
				{
					damageReduction = "-3%",
					chance = 0.4,
					value = "+8%"
				},
				{
					damageReduction = "-4%",
					chance = 0.25,
					value = "+10%"
				},
				{
					damageReduction = "-5%",
					chance = 0.18,
					value = "+12%"
				},
				{
					damageReduction = "-6%",
					chance = 0.12,
					value = "+14%"
				},
				{
					damageReduction = "-7%",
					chance = 0.05,
					value = "+16%"
				}
			}
		},
		{
			source = "Spawn",
			effect = "흡수될 시 {gold.png} +50~250",
			id = "18",
			icon = "src/sprites/icons/randomoption/18gold.png",
			name = "비상금",
			rarity = "common",
			permittedGrades = {
				rare = true,
				normal = true,
				advanced = true
			},
			variants = {
				{
					value = "+50",
					chance = 0.4
				},
				{
					value = "+75",
					chance = 0.25
				},
				{
					value = "+100",
					chance = 0.18
				},
				{
					value = "+150",
					chance = 0.12
				},
				{
					value = "+250",
					chance = 0.05
				}
			}
		},
		{
			source = "Promotion",
			rarity = "rare",
			effect = "기지 근처의 적을 우선 공격하고, 해당 적에게 주는 피해 {atk.png} +15~35%",
			id = "19",
			icon = "src/sprites/icons/randomoption/19baseguardian.png",
			name = "기지 수호자",
			variants = {
				{
					value = "+15%",
					chance = 0.4
				},
				{
					value = "+20%",
					chance = 0.25
				},
				{
					value = "+25%",
					chance = 0.18
				},
				{
					value = "+30%",
					chance = 0.12
				},
				{
					value = "+35%",
					chance = 0.05
				}
			}
		},
		{
			source = "Both",
			rarity = "legend",
			effect = "심판 웨이브 전투시 {atk.png} +30~50%",
			id = "20",
			icon = "src/sprites/icons/randomoption/20judgementprep.png",
			name = "결전의 날",
			variants = {
				{
					value = "+30%",
					chance = 0.4
				},
				{
					value = "+35%",
					chance = 0.25
				},
				{
					value = "+40%",
					chance = 0.18
				},
				{
					value = "+45%",
					chance = 0.12
				},
				{
					value = "+50%",
					chance = 0.05
				}
			}
		},
		{
			source = "Both",
			rarity = "legend",
			effect = "보스 웨이브 전투시 {atk.png} +30~50%",
			id = "21",
			icon = "src/sprites/icons/randomoption/21bossprep.png",
			name = "보스 슬레이어",
			variants = {
				{
					value = "+30%",
					chance = 0.4
				},
				{
					value = "+35%",
					chance = 0.25
				},
				{
					value = "+40%",
					chance = 0.18
				},
				{
					value = "+45%",
					chance = 0.12
				},
				{
					value = "+50%",
					chance = 0.05
				}
			}
		},
		{
			source = "Promotion",
			rarity = "rare",
			effect = "액티브 스킬 쿨타임 -8~16%",
			id = "22",
			icon = "src/sprites/icons/randomoption/22skillmastery.png",
			name = "기술 가속",
			requiresActiveSkill = true,
			variants = {
				{
					value = "-8%",
					chance = 0.4
				},
				{
					value = "-10%",
					chance = 0.25
				},
				{
					value = "-12%",
					chance = 0.18
				},
				{
					value = "-14%",
					chance = 0.12
				},
				{
					value = "-16%",
					chance = 0.05
				}
			}
		},
		{
			source = "Spawn",
			initiallyUnlocked = false,
			effect = "넛지나 폭파로 새 당첨선을 2회 만들 때마다 {atk.png} +1%.",
			id = "23",
			name = "노림수",
			rarity = "rare",
			icon = "src/sprites/icons/randomoption/23calculatedluck.png",
			variants = {
				{
					value = "+1%",
					chance = 1
				}
			}
		},
		{
			source = "Spawn",
			rarity = "common",
			effect = "적을 10명 처치할 때마다 기본 공격 피해 +1%.",
			id = "24",
			icon = "src/sprites/icons/randomoption/24combatexperience.png",
			name = "전투 경험",
			requiresBasicAttack = true,
			variants = {
				{
					chance = 1
				}
			}
		},
		{
			source = "Both",
			effect = "기본 공격 시, 공격 가능한 적 중 현재 {hp.png}이 가장 적은 적을 우선 공격합니다.",
			icon = "src/sprites/icons/randomoption/25predatoryinstinct.png",
			requiresBasicAttack = true,
			id = "25",
			rarity = "rare",
			initiallyUnlocked = false,
			name = "사냥 본능",
			variants = {
				{
					chance = 1
				}
			}
		},
		{
			source = "Promotion",
			initiallyUnlocked = false,
			effect = "자신의 계열과 관계없이 모든 계열의 기본 훈련서 효과를 받습니다.",
			id = "26",
			name = "다재다능",
			rarity = "legend",
			icon = "src/sprites/icons/randomoption/26versatile.png",
			variants = {
				{
					chance = 1
				}
			}
		},
		{
			source = "Both",
			rarity = "common",
			effect = "디버프 상태인 적에게 기본 공격 피해 +15~35%.",
			id = "27",
			icon = "src/sprites/icons/randomoption/27opportunitystrikes.png",
			name = "기회 포착",
			requiresBasicAttack = true,
			variants = {
				{
					value = "+15%",
					chance = 0.4
				},
				{
					value = "+20%",
					chance = 0.25
				},
				{
					value = "+25%",
					chance = 0.18
				},
				{
					value = "+30%",
					chance = 0.12
				},
				{
					value = "+35%",
					chance = 0.05
				}
			}
		},
		{
			source = "Promotion",
			effect = "{aspd.png} +40%. {atk.png} -30%.",
			icon = "src/sprites/icons/randomoption/28rapidstrikes.png",
			requiresBasicAttack = true,
			id = "28",
			rarity = "rare",
			initiallyUnlocked = false,
			name = "속공",
			variants = {
				{
					chance = 1
				}
			}
		},
		{
			source = "Promotion",
			effect = "이동할 수 없는 대신 {dist.png} +40, {atk.png} +15%.",
			icon = "src/sprites/icons/randomoption/29anchoredstance.png",
			id = "29",
			notForHealers = true,
			rarity = "rare",
			initiallyUnlocked = false,
			name = "고정 태세",
			requiresRangedBasicAttack = true,
			variants = {
				{
					chance = 1
				}
			}
		},
		{
			source = "Promotion",
			rarity = "rare",
			effect = "공격 스킬로 적을 처치하면 해당 스킬의 남은 쿨타임 -15~35%. 스킬 1회당 한 번만 발동합니다.",
			id = "30",
			icon = "src/sprites/icons/randomoption/30chaincasting.png",
			name = "연쇄 시전",
			requiresAttackSkill = true,
			variants = {
				{
					value = "-15%",
					chance = 0.4
				},
				{
					value = "-20%",
					chance = 0.25
				},
				{
					value = "-25%",
					chance = 0.18
				},
				{
					value = "-30%",
					chance = 0.12
				},
				{
					value = "-35%",
					chance = 0.05
				}
			}
		},
		{
			source = "Both",
			icon = "src/sprites/icons/randomoption/31bounty.png",
			id = "31",
			effect = "적을 처치할 때마다 {gold.png} +5~9.",
			rarity = "common",
			name = "현상금",
			requiresBountySource = true,
			permittedGrades = {
				rare = true,
				normal = true,
				advanced = true
			},
			variants = {
				{
					value = "+5",
					chance = 0.4
				},
				{
					value = "+6",
					chance = 0.25
				},
				{
					value = "+7",
					chance = 0.18
				},
				{
					value = "+8",
					chance = 0.12
				},
				{
					value = "+9",
					chance = 0.05
				}
			}
		},
		{
			source = "Promotion",
			effect = "유닛 슬롯을 2명분 차지하는 대신 {hp.png} +50%, {atk.png} +35%.",
			incompatibleWith = "14",
			id = "32",
			icon = "src/sprites/icons/randomoption/32heavyweight.png",
			rarity = "rare",
			requiresDeploymentRoom = true,
			initiallyUnlocked = false,
			name = "거물",
			variants = {
				{
					chance = 1
				}
			}
		}
	},
}

-- 词条是否已解锁：初始解锁、沙盒模式、或升级树里买了 trait 解锁节点
function M.isUnlocked(entry)
	if entry == nil then
		return false
	end

	if entry.initiallyUnlocked ~= false then
		return true
	end

	local battlefield = rawget(_G, "battlefield")

	if battlefield and battlefield.sandboxMode then
		return true
	end

	local upgrade = package.loaded["src.ui.upgrade"]

	return type(upgrade) == "table" and type(upgrade.isUnlockNodeOwned) == "function" and upgrade.isUnlockNodeOwned("trait", entry.id) == true
end

-- 词条在当前上下文（choice/unit、已拥有集合）下是否可用：
-- 未解锁、治疗单位冲突、与已有词条互斥、需要部署空间时逐项检查
function M.isContextEligible(entry, ctx, ownedSet)
	if not M.isUnlocked(entry) then
		return false
	end

	if entry.notForHealers then
		local target = ctx and (ctx.choice or ctx.unit)

		if target and require("src.data.skill").hasHealSkillForUnit(target) then
			return false
		end
	end

	if entry.incompatibleWith then
		if ownedSet and ownedSet[entry.incompatibleWith] and (not ctx or not ctx.unit) then
			return false
		end

		local unit = ctx and ctx.unit
		local ownedOptions = unit and (unit.randomOptions or unit.randomOption and { unit.randomOption }) or {}

		for _, owned in ipairs(ownedOptions) do
			if tostring(owned.id) == entry.incompatibleWith then
				return false
			end
		end
	end

	if entry.requiresDeploymentRoom then
		return ctx ~= nil and require("src.game.combat").heavyweight.canAcquire(ctx.battlefield, ctx.unit)
	end

	return true
end

-- 判断单位身份时依次查看的字段（子类键/名、资产、id 等）
local IDENTITY_FIELDS = {
	"subclass",
	"subclassName",
	"subclassKey",
	"id",
	"name",
	"asset"
}

-- 单位能否进行普通攻击：召唤物/克隆等不行，狂暴獠牙/山岳咆哮技能与
-- 野生法师/原始法师也不行
function M.canBasicAttack(unit)
	if not unit or unit.isSummon or unit.isShadowMinion or unit.isUndyingSoul or unit.isFireSpirit or unit.isTower or unit.isDecoyDummy or unit.isClone then
		return false
	end

	if unit.skill and (unit.skill.kind == "SavageTusk" or unit.skill.kind == "MountainRoar") then
		return false
	end

	for _, field in ipairs(IDENTITY_FIELDS) do
		local identity = unit[field]

		if identity == "야생법사" or identity == "원시법사" or identity == "Wild Mage" or identity == "Primal Mage" then
			return false
		end
	end

	return true
end

-- 单位击杀能否产生赏金来源：物品效果/守卫魔像/建筑/召唤物不行；
-- 能普攻、或带狂暴獠牙/山岳咆哮、或是野生/原始法师则可以
function M.canEarnBounty(unit)
	if not unit or unit.isItemEffect or unit.isGuardianGolem or unit.isStructure or unit.isSummon or unit.isShadowMinion or unit.isUndyingSoul or unit.isFireSpirit or unit.isTower or unit.isDecoyDummy or unit.isClone then
		return false
	end

	if M.canBasicAttack(unit) then
		return true
	end

	if unit.skill and (unit.skill.kind == "SavageTusk" or unit.skill.kind == "MountainRoar") then
		return true
	end

	for _, field in ipairs(IDENTITY_FIELDS) do
		local identity = unit[field]

		if identity == "야생법사" or identity == "원시법사" or identity == "Wild Mage" or identity == "Primal Mage" then
			return true
		end
	end

	return false
end

-- 远程普攻的判定距离阈值（子类基础射程 >= 此值算远程）
M.RANGED_BASIC_RANGE = 100

-- 单位能否进行远程普通攻击：先看 role（本体/stats/base），
-- 再查子类基础属性的 distance，最后看符号 A/M/Joker/J
function M.canRangedBasicAttack(unit, fallbackSym)
	if not M.canBasicAttack(unit) then
		return false
	end

	local role = unit.role or unit.stats and unit.stats.role or unit.base and unit.base.role

	if role then
		return role == "archer" or role == "mage" or role == "ranged"
	end

	local baseStats = require("src.game.promotion_stats").getSubclassBaseStats({
		id = unit.subclassKey or unit.subclass or unit.asset or unit.id,
		name = unit.subclassName or unit.name
	})

	if baseStats and baseStats.distance then
		return M.RANGED_BASIC_RANGE <= baseStats.distance
	end

	local sym = unit.sym or fallbackSym

	return sym == "A" or sym == "M" or sym == "Joker" or sym == "J"
end

-- 本局是否启用了微调（nudge）：读升级模块的开关，任何异常都按未启用处理
function M.isNudgeEnabledForRun()
	local ok, upgrade = pcall(require, "src.ui.upgrade")

	if not ok or not upgrade or not upgrade.getNudgeEnabled then
		return false
	end

	local callOk, enabled = pcall(upgrade.getNudgeEnabled)

	return callOk and enabled == true
end

-- 已计算的幸运层数（calculatedLuckStacks）：非法数值（NaN/正无穷）按 0 处理
function M.getCalculatedLuckStacks(unit)
	local stacks = tonumber(unit and unit.calculatedLuckStacks) or 0

	if stacks ~= stacks or stacks == math.huge then
		return 0
	end

	return math.max(0, math.floor(stacks))
end

-- 幸运进度：每 2 层算 1 级，返回 (等级, 余数)
function M.getCalculatedLuckProgress(unit)
	local stacks = M.getCalculatedLuckStacks(unit)

	return math.floor(stacks / 2), stacks % 2
end

-- 战斗经验进度：每 10 次击杀算 1 级，返回 (等级, 余数, 总击杀)
function M.getCombatExperienceProgress(unit)
	local kills = tonumber(unit and unit.combatExperienceKills) or 0

	if kills ~= kills or kills == math.huge or kills == -math.huge then
		kills = 0
	end

	kills = math.max(0, math.floor(kills))

	return math.floor(kills / 10), kills % 10, kills
end

-- 解析随机函数：优先用传入的 rng，其次 love.math.random，最后 math.random
local function resolveRng(rng)
	if rng then
		return rng
	end

	if love and love.math and love.math.random then
		return love.math.random
	end

	return math.random
end

-- 按 chance（或 weight）加权抽一项；权重全无效时返回第一项
local function pickWeighted(list, rng)
	if not list or #list == 0 then
		return nil
	end

	local total = 0

	for _, entry in ipairs(list) do
		local w = tonumber(entry.chance or entry.weight) or 1

		if w > 0 then
			total = total + w
		end
	end

	if total <= 0 then
		return list[1]
	end

	local roll = resolveRng(rng)() * total

	for _, entry in ipairs(list) do
		local w = tonumber(entry.chance or entry.weight) or 1

		if w > 0 then
			roll = roll - w

			if roll <= 0 then
				return entry
			end
		end
	end

	return list[1]
end

-- 先按稀有度权重（随 grade 变化）选稀有度，再在该组内等概率抽一条；
-- 没有任何可用稀有度权重时在全表等概率抽
local function pickByRarity(list, rng, grade)
	if not list or #list == 0 then
		return nil
	end

	local rarityWeights = {
		common = 70,
		rare = 25,
		legend = 5
	}

	if grade == 2 then
		rarityWeights = {
			common = 60,
			rare = 38,
			legend = 2
		}
	elseif grade == 3 then
		rarityWeights = {
			common = 40,
			rare = 50,
			legend = 10
		}
	elseif grade == 4 then
		rarityWeights = {
			common = 20,
			rare = 60,
			legend = 20
		}
	elseif grade == 5 then
		rarityWeights = {
			common = 10,
			rare = 60,
			legend = 30
		}
	end

	local groups = {}
	local available = {}
	local totalWeight = 0

	for _, entry in ipairs(list) do
		local rarityName = (entry.rarity or "common"):lower()

		if not groups[rarityName] then
			groups[rarityName] = {}
		end

		table.insert(groups[rarityName], entry)
	end

	for rarityName, group in pairs(groups) do
		if #group > 0 and rarityWeights[rarityName] then
			table.insert(available, rarityName)

			totalWeight = totalWeight + rarityWeights[rarityName]
		end
	end

	if totalWeight <= 0 then
		return list[math.floor(resolveRng(rng)() * #list) + 1]
	end

	local roll = resolveRng(rng)() * totalWeight
	local chosen = available[1]

	for _, rarityName in ipairs(available) do
		if roll > rarityWeights[rarityName] then
			roll = roll - rarityWeights[rarityName]
		else
			chosen = rarityName

			break
		end
	end

	local group = groups[chosen]

	return group[math.floor(resolveRng(rng)() * #group) + 1]
end

-- 生成（Spawn/Promotion）时抽一条词条：
-- rng 可省略（也可把 grade 作为第一参传入）；promotion 为是否晋升来源；
-- hasActiveSkill/hasBasicAttack/hasAttackSkill/hasRangedBasicAttack 为单位能力标记；
-- bountySource 为 true 时直接满足赏金需求，nil 时回退看 hasBasicAttack；
-- ctx 透传给 isContextEligible。第一轮无人可选时放宽 grade 限制再抽一轮。
function M.rollForSpawn(rng, grade, promotion, hasActiveSkill, hasBasicAttack, hasAttackSkill, hasRangedBasicAttack, bountySource, ctx)
	if type(rng) == "string" and grade == nil then
		grade = rng
		rng = nil
	end

	local tutorial = rawget(_G, "Tutorial")
	local tutorialRunning = tutorial and tutorial.isRunning and tutorial.isRunning() == true
	local nudgeEnabled = M.isNudgeEnabledForRun()
	local candidates = {}

	for _, entry in ipairs(M.catalog) do
		local tutorialOk = true

		if tutorialRunning then
			tutorialOk = tostring(entry.id) ~= "12" and tostring(entry.id) ~= "13"
		end

		local gradeOk = not entry.permittedGrades or grade and entry.permittedGrades[grade]
		local requirementsOk = (not entry.requiresActiveSkill or hasActiveSkill == true) and (not entry.requiresAttackSkill or hasAttackSkill == true) and (not entry.requiresRangedBasicAttack or hasRangedBasicAttack == true) and (not entry.requiresBountySource or bountySource == true or bountySource == nil and hasBasicAttack == true)
		local sourceOk = true

		if promotion then
			sourceOk = entry.source == "Promotion" or entry.source == "Both"
		else
			sourceOk = entry.source ~= "Promotion"
		end

		if tutorialOk and gradeOk and sourceOk and requirementsOk and M.isContextEligible(entry, ctx) and (not entry.requiresNudge or nudgeEnabled) and (not entry.requiresBasicAttack or hasBasicAttack == true) then
			table.insert(candidates, entry)
		end
	end

	if #candidates == 0 then
		for _, entry in ipairs(M.catalog) do
			local requirementsOk = (not entry.requiresActiveSkill or hasActiveSkill == true) and (not entry.requiresAttackSkill or hasAttackSkill == true) and (not entry.requiresRangedBasicAttack or hasRangedBasicAttack == true) and (not entry.requiresBountySource or bountySource == true or bountySource == nil and hasBasicAttack == true)
			local sourceOk = true

			if promotion then
				sourceOk = entry.source == "Promotion" or entry.source == "Both"
			else
				sourceOk = entry.source ~= "Promotion"
			end

			if requirementsOk and sourceOk and M.isContextEligible(entry, ctx) and (not entry.requiresNudge or nudgeEnabled) and (not entry.requiresBasicAttack or hasBasicAttack == true) and (not tutorialRunning or tostring(entry.id) ~= "12" and tostring(entry.id) ~= "13") then
				table.insert(candidates, entry)
			end
		end
	end

	local chosen = pickByRarity(candidates, rng, promotion)

	if not chosen then
		return nil
	end

	local variant = pickWeighted(chosen.variants, rng)

	if not variant then
		return nil
	end

	local result = {
		id = chosen.id,
		name = chosen.name,
		rarity = chosen.rarity,
		effect = chosen.effect,
		source = chosen.source,
		icon = chosen.icon,
		variant = {}
	}

	for key, value in pairs(variant) do
		if key ~= "chance" and key ~= "weight" then
			result.variant[key] = value
		end
	end

	return result
end

-- 按 id 直接抽一条词条（仍需已解锁），变体同样按权重抽
function M.rollForId(id, rng)
	local entry = nil

	for _, catalogEntry in ipairs(M.catalog) do
		if catalogEntry.id == id then
			entry = catalogEntry

			break
		end
	end

	if not M.isUnlocked(entry) then
		return nil
	end

	local variant = pickWeighted(entry.variants, rng)

	if not variant then
		return nil
	end

	local result = {
		id = entry.id,
		name = entry.name,
		rarity = entry.rarity,
		effect = entry.effect,
		source = entry.source,
		icon = entry.icon,
		variant = {}
	}

	for key, value in pairs(variant) do
		if key ~= "chance" and key ~= "weight" then
			result.variant[key] = value
		end
	end

	return result
end

-- 把排除列表转成集合：数组形式取元素值，字典形式取键，统一 tostring
local function toSet(input)
	if type(input) ~= "table" then
		return {}
	end

	local result = {}

	if #input <= 0 then
		for key, value in pairs(input) do
			if value then
				result[tostring(key)] = true
			end
		end
	else
		for _, value in ipairs(input) do
			if value ~= nil then
				result[tostring(value)] = true
			end
		end
	end

	return result
end

-- 与 rollForSpawn 相同，但排除 excluded 里的词条 id（教程运行时额外排除 12/13）；
-- 排除集同时作为 ownedSet 传给 isContextEligible 做互斥判断
function M.rollForSpawnExcluding(excluded, rng, grade, promotion, hasActiveSkill, hasBasicAttack, hasAttackSkill, hasRangedBasicAttack, bountySource, ctx)
	if type(rng) == "string" and grade == nil then
		grade = rng
		rng = nil
	end

	local excludedSet = toSet(excluded)
	local nudgeEnabled = M.isNudgeEnabledForRun()
	local tutorial = rawget(_G, "Tutorial")
	local tutorialRunning = tutorial and tutorial.isRunning and tutorial.isRunning() == true

	if tutorialRunning then
		excludedSet["12"] = true
		excludedSet["13"] = true
	end

	local candidates = {}

	for _, entry in ipairs(M.catalog or {}) do
		local notExcluded = entry and entry.id and not excludedSet[tostring(entry.id)]
		local gradeOk = not entry.permittedGrades or grade and entry.permittedGrades[grade]
		local requirementsOk = (not entry.requiresActiveSkill or hasActiveSkill == true) and (not entry.requiresAttackSkill or hasAttackSkill == true) and (not entry.requiresRangedBasicAttack or hasRangedBasicAttack == true) and (not entry.requiresBountySource or bountySource == true or bountySource == nil and hasBasicAttack == true)
		local sourceOk = true

		if promotion then
			sourceOk = entry.source == "Promotion" or entry.source == "Both"
		else
			sourceOk = entry.source ~= "Promotion"
		end

		if notExcluded and gradeOk and sourceOk and requirementsOk and M.isContextEligible(entry, ctx, excludedSet) and (not entry.requiresNudge or nudgeEnabled) and (not entry.requiresBasicAttack or hasBasicAttack == true) then
			table.insert(candidates, entry)
		end
	end

	if #candidates == 0 and #M.catalog > 0 then
		for _, entry in ipairs(M.catalog) do
			local notExcluded = entry and entry.id and not excludedSet[tostring(entry.id)]
			local requirementsOk = (not entry.requiresActiveSkill or hasActiveSkill == true) and (not entry.requiresAttackSkill or hasAttackSkill == true) and (not entry.requiresRangedBasicAttack or hasRangedBasicAttack == true) and (not entry.requiresBountySource or bountySource == true or bountySource == nil and hasBasicAttack == true)
			local sourceOk = true

			if promotion then
				sourceOk = entry.source == "Promotion" or entry.source == "Both"
			else
				sourceOk = entry.source ~= "Promotion"
			end

			if notExcluded and sourceOk and requirementsOk and M.isContextEligible(entry, ctx, excludedSet) and (not entry.requiresNudge or nudgeEnabled) and (not entry.requiresBasicAttack or hasBasicAttack == true) then
				table.insert(candidates, entry)
			end
		end
	end

	local chosen = pickByRarity(candidates, rng, promotion)

	if not chosen then
		return nil
	end

	local variant = pickWeighted(chosen.variants, rng)

	if not variant then
		return nil
	end

	local result = {
		id = chosen.id,
		name = chosen.name,
		rarity = chosen.rarity,
		effect = chosen.effect,
		source = chosen.source,
		icon = chosen.icon,
		variant = {}
	}

	for key, value in pairs(variant) do
		if key ~= "chance" and key ~= "weight" then
			result.variant[key] = value
		end
	end

	return result
end

-- 连续抽 count 条（0~5 条），每条都按单位的普攻/赏金能力重新判定
function M.rollList(count, rng, grade, unit)
	local n = math.max(0, math.min(5, math.floor(tonumber(count) or 0)))
	local list = {}

	for i = 1, n do
		list[i] = M.rollForSpawn(rng, grade, nil, nil, M.canBasicAttack(unit), nil, nil, M.canEarnBounty(unit))
	end

	return list
end

-- 规范化一条已抽到的词条（多为旧存档数据）：先用 catalog 刷新展示字段，
-- 再按 id 把特定词条的变体数值钳回当前版本的合法集合
function M.normalizeOption(option)
	if not option then
		return option
	end

	local id = tostring(option.id or "")

	if id ~= "10" and id ~= "15" and id ~= "16" and id ~= "17" and id ~= "19" and id ~= "22" then
		return option
	end

	local entry = nil

	for _, catalogEntry in ipairs(M.catalog or {}) do
		if tostring(catalogEntry.id or "") == id then
			entry = catalogEntry

			break
		end
	end

	if entry then
		option.name = entry.name
		option.rarity = entry.rarity
		option.effect = entry.effect
		option.source = entry.source
		option.icon = entry.icon
	end

	if id == "10" then
		if option.variant and option.variant.value then
			local value = tonumber(tostring(option.variant.value):match("[-+]?%d+%.?%d*"))

			if value and value >= 0.4 and value <= 0.8 then
				option.variant.value = ("+%d%%"):format(3 + math.max(0, math.min(4, math.floor((value - 0.4) * 10 + 0.5))))
			end
		end
	elseif id == "15" then
		option.variant = option.variant or {}
		option.variant.value = "+20%"
		option.variant.damageReduction = "-20%"
	elseif id == "16" then
		option.variant = option.variant or {}

		if not tonumber(tostring(option.variant.value or ""):match("%d+%.?%d*")) then
			option.variant.value = "4%"
		end
	elseif id == "17" then
		option.variant = option.variant or {}

		local value = tonumber(tostring(option.variant.value or ""):match("[-+]?%d+%.?%d*"))
		-- 攻击数值 -> 对应减伤数值（数值不在表内时回退到 8 / "+8%"）
		local damageReductionByValue = {
			[8] = "-3%",
			[10] = "-4%",
			[12] = "-5%",
			[14] = "-6%",
			[16] = "-7%"
		}

		if not damageReductionByValue[value] then
			value = 8
			option.variant.value = "+8%"
		end

		option.variant.damageReduction = damageReductionByValue[value]
	elseif id == "19" then
		option.variant = option.variant or {}

		local value = tonumber(tostring(option.variant.value or ""):match("[-+]?%d+%.?%d*"))
		local validValues = {
			[15] = true,
			[20] = true,
			[25] = true,
			[30] = true,
			[35] = true
		}

		if not validValues[value] then
			option.variant.value = "+15%"
		end
	elseif id == "22" then
		option.variant = option.variant or {}

		local value = math.abs(tonumber(tostring(option.variant.value or ""):match("[-+]?%d+%.?%d*")) or 0)
		local validValues = {
			[8] = true,
			[10] = true,
			[12] = true,
			[14] = true,
			[16] = true
		}

		if not validValues[value] then
			value = 8
		end

		option.variant.value = ("-%d%%"):format(value)
	end

	return option
end

-- 取词条图标路径（先做一次规范化）
function M.getIconPath(option)
	option = M.normalizeOption(option)

	return option and option.icon or nil
end

return M
