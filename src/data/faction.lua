-- faction.lua (还原)
-- 原文件: Slotbound-iOS/src/data/faction.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 阵营 (羁绊) 数据与查询。定义 10 个阵营的羁绊阈值/数值、每个阵营
--           包含的职业名列表, 并提供解锁判定、按职业/单位/选项查阵营、羁绊
--           档位进度、提示框文本、去重计数等接口。多数查询先过 isEnabled()
--           (升级界面已解锁阵营羁绊时才生效)。

local VALID_FACTIONS = {
	abyss = true,
	tribe = true,
	forest = true,
	outlaw = true,
	empire = true,
	engineer = true,
	holy = true,
	undead = true,
	arcane = true,
	celestial = true
}

local M = {}

local function isEnabled()
	local upgrade = package.loaded["src.ui.upgrade"]

	return type(upgrade) == "table" and type(upgrade.getFactionSynergyUnlocked) == "function" and upgrade.getFactionSynergyUnlocked() == true
end

M.isEnabled = isEnabled

M.ids = {
	"empire",
	"outlaw",
	"forest",
	"tribe",
	"abyss",
	"celestial",
	"arcane",
	"undead",
	"holy",
	"engineer"
}

local SYNERGY_DEFS = {
	empire = {
		effectNameKey = "synergy.empire.effect_name",
		conditionKey = "synergy.empire.condition",
		valueFormatKey = "synergy.empire.value_fmt",
		thresholds = {
			2,
			4,
			6
		},
		values = {
			10,
			20,
			35
		}
	},
	outlaw = {
		effectNameKey = "synergy.outlaw.effect_name",
		conditionKey = "synergy.outlaw.condition",
		valueFormatKey = "synergy.outlaw.value_fmt",
		thresholds = {
			2,
			4,
			6
		},
		values = {
			15,
			35,
			60
		}
	},
	forest = {
		effectNameKey = "synergy.forest.effect_name",
		conditionKey = "synergy.forest.condition",
		footerKey = "synergy.once_per_battle",
		valueFormatKey = "synergy.forest.value_fmt",
		thresholds = {
			2,
			4,
			6
		},
		values = {
			10,
			18,
			30
		}
	},
	tribe = {
		effectNameKey = "synergy.tribe.effect_name",
		conditionKey = "synergy.tribe.condition",
		fallenShare = 0.5,
		valueFormatKey = "synergy.tribe.value_fmt",
		thresholds = {
			2,
			4,
			6
		},
		values = {
			8,
			16,
			30
		}
	},
	abyss = {
		effectNameKey = "synergy.abyss.effect_name",
		conditionKey = "synergy.abyss.condition",
		markDuration = 5,
		valueFormatKey = "synergy.abyss.value_fmt",
		thresholds = {
			2,
			3,
			4
		},
		values = {
			20,
			30,
			40
		}
	},
	celestial = {
		effectNameKey = "synergy.celestial.effect_name",
		conditionKey = "synergy.celestial.condition",
		footerKey = "synergy.once_per_battle",
		valueFormatKey = "synergy.celestial.value_fmt",
		thresholds = {
			2,
			3
		},
		values = {
			20,
			40
		}
	},
	arcane = {
		effectNameKey = "synergy.arcane.effect_name",
		conditionKey = "synergy.arcane.condition",
		valueFormatKey = "synergy.arcane.value_fmt",
		thresholds = {
			2,
			3,
			4
		},
		values = {
			12,
			22,
			40
		}
	},
	undead = {
		effectNameKey = "synergy.undead.effect_name",
		conditionKey = "synergy.undead.condition",
		valueFormatKey = "synergy.undead.value_fmt",
		maxStacks = 10,
		thresholds = {
			2,
			3,
			4
		},
		values = {
			3,
			4,
			5
		}
	},
	holy = {
		effectNameKey = "synergy.holy.effect_name",
		conditionKey = "synergy.holy.condition",
		valueFormatKey = "synergy.holy.value_fmt",
		thresholds = {
			2,
			3
		},
		values = {
			20,
			35
		}
	},
	engineer = {
		effectNameKey = "synergy.engineer.effect_name",
		conditionKey = "synergy.engineer.condition",
		trainingFromTier = 2,
		thresholds = {
			2,
			3
		},
		tierTextKeys = {
			"synergy.engineer.tier1",
			"synergy.engineer.tier2"
		},
		values = {
			1,
			1
		}
	}
}

-- 归一化阵营 id: 转小写后必须是合法阵营, 否则返回 nil
local function normalizeId(id)
	local lowered = type(id) == "string" and id:lower() or nil

	if lowered and VALID_FACTIONS[lowered] then
		return lowered
	end

	return nil
end

M.normalizeId = normalizeId

local function getSynergyDef(id)
	local nid = M.normalizeId(id)

	return nid and SYNERGY_DEFS[nid] or nil
end

M.getSynergyDef = getSynergyDef

local function getThresholds(id)
	local def = M.getSynergyDef(id)

	return def and def.thresholds or nil
end

M.getThresholds = getThresholds

local function getMaxThreshold(id)
	local thresholds = M.getThresholds(id)

	return thresholds and thresholds[#thresholds] or 0
end

M.getMaxThreshold = getMaxThreshold

local function getNextThreshold(id, count)
	local thresholds = M.getThresholds(id)

	if not thresholds then
		return nil
	end

	local n = math.max(0, math.floor(tonumber(count) or 0))

	for _, threshold in ipairs(thresholds) do
		if n < threshold then
			return threshold
		end
	end

	return thresholds[#thresholds]
end

M.getNextThreshold = getNextThreshold

-- 返回 (总进度 0..1, 已达成档位, 总档位)
local function getTierProgress(id, count)
	local thresholds = M.getThresholds(id)

	if not thresholds or #thresholds == 0 then
		return 0, 0, 1
	end

	local n = math.max(0, math.floor(tonumber(count) or 0))
	local total = #thresholds
	local tier = 0
	local prev = 0

	for i, threshold in ipairs(thresholds) do
		if threshold <= n then
			prev = threshold
			tier = i
		else
			return (tier + math.max(0, math.min(1, (n - prev) / math.max(1, threshold - prev)))) / total, tier, total
		end
	end

	return 1, total, total
end

M.getTierProgress = getTierProgress

local function getSynergyTooltip(id, lang)
	if not M.isEnabled() then
		return nil
	end

	local nid = M.normalizeId(id)
	local def = nid and SYNERGY_DEFS[nid] or nil

	if not def then
		return nil
	end

	local language = require("src.data.language")
	local lang = lang or _G.currentGameLang or "ko"
	local formatText = def.valueFormatKey and language.getText(def.valueFormatKey, lang)
	local tiers = {}

	for i, required in ipairs(def.thresholds) do
		local valueText = nil

		if not def.tierTextKeys then
			local ok, formatted = pcall(string.format, formatText, def.values[i])

			if ok then
				valueText = formatted
			else
				valueText = tostring(def.values[i])
			end
		else
			valueText = language.getText(def.tierTextKeys[i], lang)
		end

		tiers[i] = {
			required = required,
			value = valueText
		}
	end

	return {
		effectName = language.getText(def.effectNameKey, lang),
		condition = language.getText(def.conditionKey, lang),
		footer = def.footerKey and language.getText(def.footerKey, lang) or nil,
		tiers = tiers
	}
end

M.getSynergyTooltip = getSynergyTooltip

local FACTION_CLASSES = {
	empire = {
		"MiniSwordMan02",
		"병사",
		"MiniSwordMan03",
		"기사",
		"MiniArcherMan02",
		"석궁수",
		"MiniArcherMan03",
		"장궁병",
		"MiniSpearMan02",
		"창위병",
		"MiniSpearMan03",
		"근위병",
		"돌격병",
		"MiniHorseMan03",
		"중기병",
		"황제",
		"검황",
		"고대 창병",
		"스파르타",
		"후사르",
		"윙드 후사르",
		"창술사",
		"랜스마스터"
	},
	outlaw = {
		"해적",
		"해적대장",
		"해적왕",
		"약탈자",
		"무법자",
		"도끼 기병",
		"무법 기병",
		"베테랑",
		"장군",
		"레인저",
		"데드아이",
		"화포수",
		"캐노니어",
		"투기 창병",
		"글래디에이터"
	},
	forest = {
		"엘프병사",
		"엘프 병사",
		"엘프기사",
		"엘프 기사",
		"엘프궁수",
		"엘프 궁수",
		"하이 엘프",
		"엘프 보병",
		"하이 엘프 보병",
		"엘프법사",
		"엘프 법사",
		"엘프 현자",
		"엘프 기병",
		"하이 엘프 기병",
		"엔트",
		"엔트로드",
		"수정술사",
		"운디네",
		"실반",
		"숲의 심장"
	},
	tribe = {
		"순찰자",
		"명사수",
		"주술사",
		"대주술사",
		"사수 병사",
		"바그",
		"바이킹",
		"바바리안",
		"야생법사",
		"원시법사",
		"야만 기병",
		"광폭 기병",
		"초원 기병",
		"켄타로우스",
		"켄타우로스"
	},
	abyss = {
		"마검사",
		"게이즈",
		"암검사",
		"마그누스",
		"암흑사수",
		"레이븐",
		"흑위병",
		"처형자",
		"심연술사",
		"아크메이지",
		"리퍼",
		"소울리퍼",
		"타락천사",
		"파멸의 천사"
	},
	celestial = {
		"월광사제",
		"초승달 여왕",
		"큐피드",
		"세라프",
		"천공병",
		"발키리",
		"대천사",
		"도미니온"
	},
	arcane = {
		"염투사",
		"플레어",
		"화령술사",
		"샐러맨더",
		"서리칼날",
		"빙결여제",
		"예지술사",
		"예언자",
		"페이즈",
		"크로노워커"
	},
	undead = {
		"환영사수",
		"미라지",
		"망령병",
		"SpearRevenant",
		"흑마법사",
		"워록",
		"나이트메어",
		"아포칼립스",
		"LegendarySpecter",
		"스펙터",
		"CrownRevenant",
		"타이탄",
		"레버넌트",
		"듀라한",
		"팬텀",
		"리치",
		"리치로드"
	},
	holy = {
		"치유술사",
		"대사제",
		"성기사",
		"템플러",
		"RarePaladin",
		"팔라딘",
		"심판관",
		"백기사",
		"성배기사"
	},
	engineer = {
		"빅터",
		"프랑켄슈타인",
		"척탄병",
		"폭파대장",
		"은빛사수",
		"이클립스"
	}
}

-- 职业名 -> 阵营 id (同名职业不允许跨阵营, 重复即 assert)
local byClass = {}

for _, id in ipairs(M.ids) do
	for _, className in ipairs(FACTION_CLASSES[id]) do
		assert(byClass[className] == nil, "class listed in two factions: " .. className)

		byClass[className] = id
	end
end

-- 补充: asset2 的精灵图 names 里出现过的别名, 也归到其已知职业所属的阵营
local assetOk, asset2 = pcall(require, "src.data.asset2")
local spriteList = assetOk and type(asset2) == "table" and asset2.unitSprites or {}

for _, sprite in ipairs(spriteList) do
	local faction = nil

	for _, name in ipairs(sprite.names or {}) do
		faction = faction or byClass[name]
	end

	if faction then
		for _, name in ipairs(sprite.names) do
			if byClass[name] == nil then
				byClass[name] = faction
			end
		end
	end
end

M.byClass = byClass

-- 返回当前件数命中的羁绊数值: (数值, 阈值, 档位), 未命中返回三个 nil
local function getSynergyValue(id, count)
	if not M.isEnabled() then
		return nil, nil, nil
	end

	local def = M.getSynergyDef(id)

	if not def then
		return nil, nil, nil
	end

	local n = math.max(0, math.floor(tonumber(count) or 0))
	local tier = nil

	for i, threshold in ipairs(def.thresholds) do
		if threshold <= n then
			tier = i
		else
			break
		end
	end

	if not tier then
		return nil, nil, nil
	end

	return def.values[tier], def.thresholds[tier], tier
end

M.getSynergyValue = getSynergyValue

-- 这些阵营不走内容解锁, 恒为已解锁
local ALWAYS_UNLOCKED = {
	holy = true,
	tribe = true,
	forest = true,
	outlaw = true,
	empire = true,
	engineer = true
}

local function isFactionUnlocked(id)
	local nid = M.normalizeId(id)

	if not nid then
		return false
	end

	if ALWAYS_UNLOCKED[nid] then
		return true
	end

	local battlefield = rawget(_G, "battlefield")

	if battlefield and battlefield.sandboxMode then
		return true
	end

	local upgrade = package.loaded["src.ui.upgrade"]

	if type(upgrade) ~= "table" or type(upgrade.isContentUnlocked) ~= "function" then
		return true
	end

	return upgrade.isContentUnlocked("faction", nid) == true
end

M.isFactionUnlocked = isFactionUnlocked

-- 已解锁才返回归一化 id, 否则 nil
local function getUnlockedId(id)
	local nid = M.normalizeId(id)

	if nid and M.isFactionUnlocked(nid) then
		return nid
	end

	return nil
end

local function getForClass(className)
	if not M.isEnabled() then
		return nil
	end

	if type(className) ~= "string" or className == "" then
		return nil
	end

	return getUnlockedId(byClass[className])
end

M.getForClass = getForClass

local function getForChoice(choice, rank)
	if not M.isEnabled() then
		return nil
	end

	local rankValue = math.floor(tonumber(rank or (choice and (choice.rank or choice.star))) or 0)

	if rankValue ~= 2 and rankValue ~= 3 then
		return nil
	end

	if type(choice) ~= "table" then
		return nil
	end

	return M.getForClass(choice.id) or M.getForClass(choice.name) or M.getForClass(choice.asset) or getUnlockedId(choice.faction)
end

M.getForChoice = getForChoice

local function getForUnit(unit)
	if not M.isEnabled() then
		return nil
	end

	if type(unit) ~= "table" then
		return nil
	end

	local rankValue = math.floor(tonumber(unit.rank or unit.star or unit.rankOverride) or 1)

	if rankValue ~= 2 and rankValue ~= 3 then
		return nil
	end

	return M.getForClass(unit.subclass) or M.getForClass(unit.subclassName) or M.getForClass(unit.subclassKey) or M.getForClass(unit.id) or M.getForClass(unit.name) or getUnlockedId(unit.faction)
end

M.getForUnit = getForUnit

-- 未解锁才返回归一化 id (即"被锁住的阵营"), 否则 nil
local function getLockedId(id)
	local nid = M.normalizeId(id)

	if nid and not M.isFactionUnlocked(nid) then
		return nid
	end

	return nil
end

-- 返回参数中第一个在 byClass 里有记录的职业名所属阵营
local function firstFactionByClass(...)
	for i = 1, select("#", ...) do
		local name = select(i, ...)

		if type(name) == "string" and name ~= "" and byClass[name] then
			return byClass[name]
		end
	end

	return nil
end

local function getLockedForUnit(unit)
	if not M.isEnabled() or type(unit) ~= "table" then
		return nil
	end

	local rankValue = math.floor(tonumber(unit.rank or unit.star or unit.rankOverride) or 1)

	if rankValue ~= 2 and rankValue ~= 3 then
		return nil
	end

	return getLockedId(firstFactionByClass(unit.subclass, unit.subclassName, unit.subclassKey, unit.id, unit.name) or unit.faction)
end

M.getLockedForUnit = getLockedForUnit

local function getLockedForChoice(choice, rank)
	if not M.isEnabled() or type(choice) ~= "table" then
		return nil
	end

	local rankValue = math.floor(tonumber(rank or choice.rank or choice.star) or 0)

	if rankValue ~= 2 and rankValue ~= 3 then
		return nil
	end

	return getLockedId(firstFactionByClass(choice.id, choice.name, choice.asset) or choice.faction)
end

M.getLockedForChoice = getLockedForChoice

local UNIT_TYPE_FIELDS = {
	"subclassKey",
	"subclass",
	"subclassName",
	"classKey",
	"id",
	"name"
}

local function getUnitTypeKey(unit)
	if type(unit) ~= "table" then
		return nil
	end

	for _, field in ipairs(UNIT_TYPE_FIELDS) do
		local value = unit[field]

		if type(value) == "string" and value ~= "" then
			return value
		end
	end

	return nil
end

M.getUnitTypeKey = getUnitTypeKey

-- 统计每个阵营下去重后的单位类型数量
local function countUniqueTypes(units)
	local counts = {}
	local seen = {}

	for _, id in ipairs(M.ids) do
		counts[id] = 0
		seen[id] = {}
	end

	if not M.isEnabled() then
		return counts
	end

	for _, unit in ipairs(units or {}) do
		local faction = M.getForUnit(unit)
		local key = M.getUnitTypeKey(unit)

		if faction and key and counts[faction] ~= nil and not seen[faction][key] then
			seen[faction][key] = true
			counts[faction] = counts[faction] + 1
		end
	end

	return counts
end

M.countUniqueTypes = countUniqueTypes

local function apply(unit)
	if type(unit) ~= "table" then
		return nil
	end

	if not M.isEnabled() then
		unit.faction = nil

		return nil
	end

	unit.faction = M.getForUnit(unit)

	return unit.faction
end

M.apply = apply

local function getName(id, lang)
	if not M.isEnabled() then
		return nil
	end

	local nid = M.normalizeId(id)

	if not nid then
		return nil
	end

	return require("src.data.language").getText("faction." .. nid, lang or _G.currentGameLang or "ko")
end

M.getName = getName

local function getIconPath(id)
	if not M.isEnabled() then
		return nil
	end

	local nid = M.normalizeId(id)

	if not nid then
		return nil
	end

	return "src/sprites/icons/sloticons/" .. nid .. ".png"
end

M.getIconPath = getIconPath

return M
