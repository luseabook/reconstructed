-- stone.lua 还原（由 LuaJIT 字节码反编译 + 对照反汇编手工修正）
-- 原文件: Slotbound-iOS/src/game/stone.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 命运石系统。管理石头定义/图鉴索引、卡牌任务分配（assignCards 的
--           约束搜索）、石摊买卖与结转、棱镜开放时的概率修正，以及石头
--           转盘的单位生成（rollUnit/rollLine）、选人包与激活流程。

if jit then
	jit.off(true, true)
end

local M = {
	CARD_GRADES = {
		"C",
		"B",
		"A"
	},
	GRADE_ORDER = {
		"normal",
		"advanced",
		"rare",
		"legendary",
		"prism"
	}
}

-- 按卡牌等级汇总任务编号（供每个石头 def 的 questRequirements 使用）
local questReqByGrade = {}

for _, grade in ipairs({
	"C",
	"B",
	"A",
	"S"
}) do
	local questNumbers = {}

	for _, questDef in ipairs(require("src.game.quest").definitions) do
		if questDef.grade == grade then
			questNumbers[#questNumbers + 1] = questDef.number
		end
	end

	questReqByGrade[grade] = {
		difficulty = ({
			C = "하",
			B = "중",
			A = "상",
			S = "S"
		})[grade],
		questNumbers = questNumbers
	}
end

local ICON_DIR = "src/sprites/icons/stoneicon/"

local function makeProbs(normal, advanced, rare, legendary, prism)
	return {
		normal = normal,
		advanced = advanced,
		rare = rare,
		legendary = legendary,
		prism = prism
	}
end

M.defs = {
	{
		name = "근원 스톤",
		grade = "C",
		id = "01",
		desc = "",
		key = "OriginStone",
		icon = ICON_DIR .. "01Origin Stone.png",
		glowColor = {
			0.35,
			0.75,
			1,
			1
		},
		probs = makeProbs(0.55, 0.33, 0.11, 0.008, 0.002)
	},
	{
		unlock = "stonebreeze",
		name = "미풍 스톤",
		id = "02",
		desc = "",
		grade = "C",
		key = "BreezeStone",
		icon = ICON_DIR .. "02Breeze Stone.png",
		glowColor = {
			0.55,
			0.9,
			0.85,
			1
		},
		probs = makeProbs(0.7, 0.1, 0.18, 0.017, 0.003)
	},
	{
		unlock = "stonetwin",
		name = "쌍둥이 스톤",
		id = "03",
		desc = "유닛 2명 소환",
		lines = 2,
		grade = "C",
		key = "TwinStone",
		icon = ICON_DIR .. "03Twin Stone.png",
		glowColor = {
			0.85,
			0.7,
			0.95,
			1
		},
		probs = makeProbs(0.7, 0.24, 0.055, 0.004, 0.001)
	},
	{
		unlock = "stoneomen",
		name = "점괘 스톤",
		pick = 3,
		id = "04",
		desc = "후보 3명 중 1명 선택",
		grade = "C",
		key = "OmenStone",
		icon = ICON_DIR .. "04Omen Stone.png",
		glowColor = {
			0.45,
			0.65,
			1,
			1
		},
		probs = makeProbs(0.55, 0.33, 0.11, 0.008, 0.002)
	},
	{
		name = "마일 스톤",
		grade = "B",
		id = "08",
		desc = "",
		key = "MileStone",
		icon = ICON_DIR .. "08Milestone.png",
		glowColor = {
			0.8,
			0.8,
			0.8,
			1
		},
		probs = makeProbs(0, 0.78, 0.19, 0.025, 0.005)
	},
	{
		unlock = "stonerift",
		name = "균열 스톤",
		id = "09",
		desc = "",
		grade = "B",
		key = "RiftStone",
		icon = ICON_DIR .. "09Rift Stone.png",
		glowColor = {
			0.75,
			0.4,
			1,
			1
		},
		probs = makeProbs(0.9, 0, 0, 0.09, 0.01)
	},
	{
		unlock = "stonespecial",
		name = "특수 스톤",
		id = "10",
		desc = "",
		special = 0.15,
		grade = "B",
		key = "SpecialStone",
		icon = ICON_DIR .. "10Special Stone.png",
		glowColor = {
			0.94,
			0.31,
			0.85,
			1
		},
		probs = makeProbs(0.35, 0.3, 0.17, 0.025, 0.005)
	},
	{
		unlock = "stonemastery",
		name = "숙련 스톤",
		id = "11",
		desc = "{pwr.png}2 유닛 1명 소환\n클래스 2종 중 선택",
		grade = "B",
		key = "MasteryStone",
		rankTarget = 2,
		icon = ICON_DIR .. "11Mastery Stone.png",
		glowColor = {
			1,
			0.7,
			0.4,
			1
		},
		probs = makeProbs(0.6, 0.3, 0.09, 0.008, 0.002)
	},
	{
		name = "축복 스톤",
		grade = "A",
		id = "14",
		desc = "",
		key = "BlessingStone",
		icon = ICON_DIR .. "14Blessing Stone.png",
		glowColor = {
			1,
			0.84,
			0,
			1
		},
		probs = makeProbs(0, 0.65, 0.28, 0.06, 0.01)
	},
	{
		unlock = "stonegambit",
		name = "승부 스톤",
		id = "15",
		desc = "",
		grade = "A",
		key = "GambitStone",
		icon = ICON_DIR .. "15Gambit Stone.png",
		glowColor = {
			1,
			0.35,
			0.3,
			1
		},
		probs = makeProbs(0, 0.85, 0, 0.135, 0.015)
	},
	{
		unlock = "stoneconstellation",
		name = "별무리 스톤",
		id = "16",
		desc = "유닛 3명 소환",
		lines = 3,
		grade = "A",
		key = "ConstellationStone",
		icon = ICON_DIR .. "16Constellation Stone.png",
		glowColor = {
			1,
			0.9,
			0.45,
			1
		},
		probs = makeProbs(0.4, 0.42, 0.15, 0.026, 0.004)
	},
	{
		unlock = "stonesanctum",
		name = "성역 스톤",
		id = "17",
		desc = "",
		grade = "A",
		key = "SanctumStone",
		icon = ICON_DIR .. "17Sanctum Stone.png",
		glowColor = {
			0.85,
			0.92,
			1,
			1
		},
		probs = makeProbs(0, 0, 0.97, 0.027, 0.003)
	},
	{
		infiniteOnly = true,
		name = "정점 스톤",
		id = "20",
		desc = "",
		grade = "S",
		key = "ZenithStone",
		icon = ICON_DIR .. "20Zenith Stone.png",
		glowColor = {
			1,
			1,
			1,
			1
		},
		probs = makeProbs(0, 0.2, 0.6, 0.17, 0.03)
	},
	{
		needsPrism = true,
		name = "일식 스톤",
		id = "21",
		desc = "",
		infiniteOnly = true,
		grade = "S",
		key = "EclipseStone",
		icon = ICON_DIR .. "21Eclipse Stone.png",
		glowColor = {
			1,
			0.6,
			0.2,
			1
		},
		probs = makeProbs(0, 0.5, 0.45, 0, 0.05)
	},
	{
		name = "은하 스톤",
		infiniteOnly = true,
		id = "22",
		desc = "{pwr.png}3 유닛 1명 소환\n클래스 2종 중 선택",
		grade = "S",
		key = "GalaxyStone",
		rankTarget = 3,
		icon = ICON_DIR .. "22Galaxy Stone.png",
		glowColor = {
			0.7,
			0.5,
			1,
			1
		},
		probs = makeProbs(0, 0.6, 0.36, 0.035, 0.005)
	}
}

-- 按 key 与 id 双向索引所有 def，并补上任务需求与生成效果
local index = {}

for _, def in ipairs(M.defs) do
	def.questRequirements = questReqByGrade[def.grade]
	def.effect = {
		type = "unit_spawn_probability",
		probabilities = def.probs
	}
	index[def.key] = def
	index[def.id] = def
end

local function getUpgradeModule()
	if package.loaded["src.ui.upgrade"] then
		return package.loaded["src.ui.upgrade"]
	end

	local ok, mod = pcall(require, "src.ui.upgrade")

	return ok and mod or nil
end

local function isSandboxMode()
	local bf = rawget(_G, "battlefield")

	return bf and bf.sandboxMode == true
end

-- 结算石摊购买（或结转的免费石头），返回买到的卡牌序号
local function buyFromStand(game)
	local purchase = M._purchase
	M._purchase = nil

	local upgrade = getUpgradeModule()
	local carried = nil

	if not purchase then
		local carriedKeys = M.carriedStones()

		if carriedKeys[1] then
			carried = carriedKeys
			purchase = {
				price = 0,
				key = carried[1]
			}
		end
	end

	local def = purchase and M.get(purchase.key)

	if not def or rawget(_G, "GameEditionMode") == "demo" then
		return nil
	end

	local cardIndex = nil

	for i, grade in ipairs(M.CARD_GRADES) do
		if grade == def.grade then
			cardIndex = i
		end
	end

	if not cardIndex then
		return nil
	end

	local price = tonumber(purchase.price) or 0
	local mainmenu = package.loaded["src.ui.mainmenu"]

	if price > 0 and (type(mainmenu) ~= "table" or not mainmenu.spendOriginite or not mainmenu.spendOriginite(price)) then
		return nil
	end

	game._boughtStone = {
		key = def.key,
		index = cardIndex
	}

	if carried then
		table.remove(carried, 1)

		if upgrade and upgrade.setStandCarry then
			upgrade.setStandCarry(carried)
		end
	elseif upgrade and upgrade.setStandSold then
		upgrade.setStandSold(true)
	end

	return cardIndex
end

local function copyTable(source)
	local out = {}

	for key, value in pairs(source or {}) do
		out[key] = value
	end

	return out
end

local BASE_SYMBOLS = {
	"W",
	"A",
	"S",
	"M",
	"H",
	"D"
}

-- 按 constants 里的符号权重抽一个基础符号（排除 exclude 中的）
local function pickBaseSymbol(rngFn, exclude)
	local constants = require("src.data.constants")
	local weights = constants.slot and constants.slot.symbolWeights or {}
	local total = 0

	for _, sym in ipairs(BASE_SYMBOLS) do
		if not exclude[sym] then
			total = total + math.max(0, tonumber(weights[sym] or 0) or 0)
		end
	end

	local roll = rngFn() * total
	local lastSym = nil

	for _, sym in ipairs(BASE_SYMBOLS) do
		if not exclude[sym] then
			lastSym = sym
			roll = roll - math.max(0, tonumber(weights[sym] or 0) or 0)

			if roll < 0 then
				return sym
			end
		end
	end

	return lastSym
end

-- 打开石头选人界面（佣兵契约选择框的复用），成功返回 true
local function openStonePick(candidates)
	local bf = rawget(_G, "battlefield")

	if not bf or not bf.openMercContractSelection or bf.classSelect then
		return false
	end

	local waveId = bf.wave and tonumber(bf.wave.id) or 0
	local opened = bf:openMercContractSelection(candidates, waveId, function (candidate)
		if not candidate or not bf.spawn then
			return false
		end

		local grade = M.lockedGrade(candidate.grade)

		if not pcall(function ()
			bf:spawn(candidate.sym, 1, {
				needsClassSelect = false,
				rankOverride = 1,
				grade = grade,
				gradeChance = candidate.gradeChance,
				randomOptions = candidate.randomOptions,
				specialJackpot5th = grade == "prism" or nil
			})
		end) then
			return false
		end

		if type(rawget(_G, "playButtonClickSound")) == "function" then
			playButtonClickSound()
		end

		return true
	end, {
		titleKey = "stone.name.OmenStone",
		stonePick = true
	})

	if opened then
		local render = package.loaded["src.ui.render"]
		local assets = rawget(_G, "loadedAssets")

		if render and render.prepareClassSelectionModalAssets and bf.classSelect then
			bf.classSelect._assetsPrepared = render.prepareClassSelectionModalAssets(assets, bf.classSelect) == true
		end
	end

	return opened
end

function M.isSpin(result)
	return type(result) == "table" and (result.isStoneSpin == true or result.stonePack ~= nil) or false
end

function M.isActive(ui)
	ui = ui or rawget(_G, "ui")

	return ui and ui._stoneActivated and ui._stoneActivated.active == true or false
end

function M.blocksAssists(game, ui)
	if M.isActive(ui or (game and game.ui)) then
		return true
	end

	if not game then
		return false
	end

	return game.stoneSpinOnce == true or game.stonePackOnce ~= nil or game.stoneWinLinesOnce ~= nil or M.isSpin(game.result)
end

function M.suppressesCores()
	if M.isActive() or M._pendingPick then
		return true
	end

	local slotMod = rawget(_G, "slot")
	local result = slotMod and slotMod.result

	if M.isSpin(result) and ((slotMod.spin and slotMod.spin.active) or (result.winSeq and result.winSeq.active)) then
		return true
	end

	local bf = rawget(_G, "battlefield")

	return bf and bf.classSelect and bf.classSelect.stonePick == true or false
end

function M.locksCores(game, ui, wave)
	ui = ui or (game and game.ui) or rawget(_G, "ui")

	if M.isActive(ui) or M.suppressesCores() then
		return true
	end

	if not game then
		return false
	end

	if game.stoneSpinOnce == true or game.stonePackOnce ~= nil or game.stoneWinLinesOnce ~= nil then
		return true
	end

	if not M.isSpin(game.result) then
		return false
	end

	return wave == nil or game.stoneSpinWave == nil or game.stoneSpinWave == wave
end

M.CORES_BESIDE_STONE = {
	EchoShell = true,
	HammerOfFate = true,
	X2 = true,
	OldCrown = true,
	BanStamp = true,
	MercContract = true
}

function M.locksBesideCores(game, ui)
	ui = ui or (game and game.ui) or rawget(_G, "ui")

	if M.isActive(ui) or M.suppressesCores() then
		return true
	end

	return game ~= nil and (game.stoneSpinOnce == true or game.stonePackOnce ~= nil or game.stoneWinLinesOnce ~= nil)
end

function M.locksCore(coreKey, game, ui, wave)
	if M.CORES_BESIDE_STONE[coreKey] then
		return M.locksBesideCores(game, ui)
	end

	return M.locksCores(game, ui, wave)
end

function M.finishSpin(game, result)
	if not M.isSpin(result) then
		return false
	end

	local activated = game and game._stoneActivated

	if activated and activated.active then
		activated.t = 0
		activated.phase = "fadeout"
	end

	return true
end

function M.getAll()
	return M.defs
end

function M.get(keyOrId)
	return index[keyOrId]
end

function M.gradeOfCard(cardIndex)
	return M.CARD_GRADES[cardIndex]
end

function M.isSystemUnlocked(game)
	if (game and game.sandboxMode == true) or (not game and isSandboxMode()) then
		return true
	end

	if rawget(_G, "GameEditionMode") == "demo" then
		return false
	end

	local upgrade = getUpgradeModule()

	return upgrade and upgrade.isOwned and upgrade.isOwned("fatestone") or false
end

function M.isPrismOpen()
	if isSandboxMode() then
		return true
	end

	local upgrade = getUpgradeModule()

	if type(upgrade) ~= "table" then
		return false
	end

	if type(upgrade.isPrismOpen) == "function" then
		return upgrade.isPrismOpen() == true
	end

	return type(upgrade.isOwned) == "function" and upgrade.isOwned("slotprism") == true
end

function M.lockedGrade(grade)
	if grade == "prism" and not M.isPrismOpen() then
		return "legendary"
	end

	return grade
end

-- 棱镜未开放时把 prism 概率并入 legendary
function M.effectiveProbs(probs)
	if type(probs) ~= "table" or (tonumber(probs.prism) or 0) <= 0 or M.isPrismOpen() then
		return probs
	end

	local copy = {}

	for key, value in pairs(probs) do
		copy[key] = value
	end

	copy.legendary = (tonumber(copy.legendary) or 0) + (tonumber(copy.prism) or 0)
	copy.prism = 0

	return copy
end

function M.isPrismLocked(probs)
	return type(probs) == "table" and (tonumber(probs.prism) or 0) > 0 and not M.isPrismOpen()
end

function M.isUnlocked(def)
	if not def then
		return false
	end

	if def.needsPrism and not M.isPrismOpen() then
		return false
	end

	if not def.unlock or isSandboxMode() then
		return true
	end

	local upgrade = getUpgradeModule()

	return upgrade and upgrade.isOwned and upgrade.isOwned(def.unlock) or false
end

function M.cardGradeOf(def)
	if not def then
		return nil
	end

	return def.grade == "S" and "A" or def.grade
end

function M.poolForGrade(grade)
	local pool = {}

	for _, def in ipairs(M.defs) do
		if def.grade == grade and (grade == "S" or not def.infiniteOnly) and M.isUnlocked(def) then
			pool[#pool + 1] = def
		end
	end

	return pool
end

function M.pickForGrade(grade, rng)
	local pool = M.poolForGrade(grade)

	if #pool == 0 then
		return nil
	end

	return pool[(rng or love.math.random)(#pool)]
end

-- 某张卡当前对应的石头：已买断的优先，其次是任务分配到的
function M.cardStone(game, cardIndex)
	local targetGrade = M.CARD_GRADES[cardIndex]

	if not game or not targetGrade then
		return nil
	end

	if M.isBoughtCard(game, cardIndex) then
		return M.get(game._boughtStone.key)
	end

	for questKey in pairs(game._stoneQuests or {}) do
		local def = M.get(questKey)

		if def and M.cardGradeOf(def) == targetGrade then
			return def
		end
	end

	return nil
end

function M.readyCount(game)
	if not game or not game._stoneQuests then
		return 0
	end

	local quest = require("src.game.quest")
	local count = 0

	for i = 1, #M.CARD_GRADES do
		if M.isBoughtCard(game, i) then
			count = count + 1
		else
			local def = M.cardStone(game, i)
			local inst = def and quest.get(game._stoneQuests[def.key])

			if inst and inst.completed and not inst.failed and ((game._ownedStones or {})[i] or 0) < 1 then
				count = count + 1
			end
		end
	end

	return count
end

function M.getQuestDef(keyOrDef, questNumber)
	local def = M.get(keyOrDef)
	local questDef = require("src.game.quest").get(questNumber)

	if not def or not questDef then
		return nil
	end

	if questDef.grade and questDef.grade ~= def.grade then
		return nil
	end

	return questDef
end

function M.getRandomQuestNumber(keyOrDef, game)
	local def = M.get(keyOrDef)

	if not def then
		return nil
	end

	local quest = require("src.game.quest")
	local ctx = quest.context(game and game.ui, game and game.battlefield, game)
	local candidates = {}

	for _, number in ipairs(def.questRequirements.questNumbers) do
		local questDef = quest.get(number)

		if questDef:isAvailable(ctx) and (not ctx.ui or not ctx.ui._stoneQuestSeen or not ctx.ui._stoneQuestSeen[number]) then
			candidates[#candidates + 1] = number
		end
	end

	if #candidates > 0 then
		return candidates[love.math.random(#candidates)]
	end

	return nil
end

M.STAND_PRICES = {
	C = 20,
	B = 40,
	A = 75
}

M.STAND_PRICE_TABLES = {
	easy = {
		C = 10,
		B = 20,
		A = 40
	},
	normal = M.STAND_PRICES,
	hard = {
		C = 40,
		B = 80,
		A = 150
	},
	endless = {
		C = 60,
		B = 120,
		A = 225
	}
}

function M.isBoughtCard(game, cardIndex)
	local bought = game and game._boughtStone

	return type(bought) == "table" and bought.index == cardIndex and M.get(bought.key) ~= nil
end

function M.sellsOnStand(def)
	return def ~= nil and math.floor(tonumber(def.lines) or 1) <= 1 and not def.pick and not def.rankTarget and (tonumber(def.special) or 0) <= 0
end

-- 生成石摊报价：按种子确定性随机，每张卡的等级池内各抽一个可售石头
function M.standOffer(count, seed)
	count = math.max(0, math.floor(tonumber(count) or 0))

	local rng = love.math.newRandomGenerator(7919 + math.floor(tonumber(seed) or 0) % 100000 * 104729)
	local offers = {}
	local used = {}

	local function pickOne(pool)
		local filtered = {}

		for _, def in ipairs(pool) do
			if not used[def.key] and M.sellsOnStand(def) then
				filtered[#filtered + 1] = def
			end
		end

		if #filtered == 0 then
			return false
		end

		local picked = filtered[rng:random(#filtered)]
		used[picked.key] = true

		return picked
	end

	for i = 1, count do
		if i > #M.CARD_GRADES then
			local pool = {}

			for _, grade in ipairs(M.CARD_GRADES) do
				for _, def in ipairs(M.poolForGrade(grade)) do
					pool[#pool + 1] = def
				end
			end

			offers[i] = pickOne(pool)
		else
			offers[i] = pickOne(M.poolForGrade(M.CARD_GRADES[i]))
		end
	end

	return offers
end

function M.standPriceTable(wave, endless)
	if endless then
		return M.STAND_PRICE_TABLES.endless
	end

	local waveNumber = math.floor(tonumber(wave) or 2)

	if waveNumber <= 1 then
		return M.STAND_PRICE_TABLES.easy
	end

	if waveNumber >= 3 then
		return M.STAND_PRICE_TABLES.hard
	end

	return M.STAND_PRICES
end

function M.standPrice(def, wave, endless)
	return def and (M.standPriceTable(wave, endless)[def.grade] or 0) or 0
end

function M.setPurchase(keyOrDef, wave, endless)
	local def = keyOrDef and M.get(keyOrDef)
	M._purchase = def and {
		key = def.key,
		price = M.standPrice(def, wave, endless)
	} or nil
end

function M.purchase()
	return M._purchase
end

function M.carriedStones()
	local upgrade = getUpgradeModule()
	local carry = (upgrade and upgrade.getStandCarry and upgrade.getStandCarry()) or {}
	local out = {}

	for _, key in ipairs(carry) do
		if M.get(key) then
			out[#out + 1] = key
		end
	end

	return out
end

function M.standState()
	local carried = M.carriedStones()

	if carried[1] then
		return "carry", M.get(carried[1])
	end

	local upgrade = getUpgradeModule()

	if upgrade and upgrade.isStandSold and upgrade.isStandSold() then
		return "sold"
	end

	return "open"
end

function M.restockStand()
	local upgrade = getUpgradeModule()

	if not upgrade or not upgrade.bumpStandRoll then
		return false
	end

	upgrade.bumpStandRoll()

	if upgrade.setStandSold then
		upgrade.setStandSold(false)
	end

	return true
end

function M.restockAfterRun(game)
	if type(game) ~= "table" or not game.gameOver or game._standRestocked then
		return false
	end

	game._standRestocked = true

	if game.sandboxMode then
		return false
	end

	return M.restockStand()
end

function M.carryKey(key)
	local upgrade = getUpgradeModule()

	if not key or not M.get(key) or not upgrade or not upgrade.setStandCarry then
		return false
	end

	local carried = M.carriedStones()
	carried[#carried + 1] = key
	upgrade.setStandCarry(carried)

	return true
end

function M.carryUnused(game)
	local bought = game and game._boughtStone
	local def = type(bought) == "table" and M.get(bought.key)

	if not def then
		return false
	end

	game._boughtStone = nil

	return M.carryKey(def.key)
end

function M.carryFromSnapshot(snapshot)
	local inventory = type(snapshot) == "table" and type(snapshot.state) == "table" and snapshot.state.inventory
	local offerState = type(inventory) == "table" and inventory.stoneOfferState
	local bought = type(offerState) == "table" and offerState.bought
	local def = type(bought) == "table" and M.get(bought.key)

	if not def then
		return false
	end

	offerState.bought = nil

	return M.carryKey(def.key)
end

-- 给每张卡分配石头任务：在兼容性/受限数量约束下用回溯搜索找最优分配，
-- 同等最优时用 rng 做蓄水池式随机抽签
function M.assignCards(game, bf, cardIndices, opts, rng)
	local quest = require("src.game.quest")
	local ctx = quest.context(game, bf, opts)
	rng = rng or love.math.random

	game._stoneQuests = game._stoneQuests or {}
	game._ownedStones = game._ownedStones or {
		0,
		0,
		0
	}
	game._stoneQuestSeen = game._stoneQuestSeen or {}

	local keepGrades = {}

	for _, cardIndex in ipairs(cardIndices) do
		keepGrades[M.CARD_GRADES[cardIndex]] = true
	end

	local preAssigned = {}

	for questKey, questId in pairs(game._stoneQuests) do
		local def = M.get(questKey)
		local inst = quest.get(questId)

		if def and inst and not keepGrades[M.cardGradeOf(def)] then
			preAssigned[#preAssigned + 1] = inst
		end
	end

	local candidatesByIndex = {}
	local endlessActive = require("src.game.endless").isActive(bf)
	local gradeForIndex = {}

	local function buildCandidates(cardIndex)
		candidatesByIndex[cardIndex] = {}

		for _, number in ipairs(questReqByGrade[M.CARD_GRADES[cardIndex]].questNumbers) do
			local questDef = quest.get(number)

			if not game._stoneQuestSeen[number] and questDef:isAvailable(ctx) then
				local list = candidatesByIndex[cardIndex]
				list[#list + 1] = questDef
			end
		end
	end

	local function resetSeen(cardIndex)
		for _, number in ipairs(questReqByGrade[M.CARD_GRADES[cardIndex]].questNumbers) do
			game._stoneQuestSeen[number] = nil
		end

		buildCandidates(cardIndex)
	end

	for _, cardIndex in ipairs(cardIndices) do
		local grade = M.CARD_GRADES[cardIndex]

		if endlessActive and grade == "A" and #M.poolForGrade("S") > 0 and rng(2) == 1 then
			grade = "S"
		end

		gradeForIndex[cardIndex] = grade
		candidatesByIndex[cardIndex] = {}

		if #M.poolForGrade(grade) > 0 then
			buildCandidates(cardIndex)

			if #candidatesByIndex[cardIndex] == 0 and endlessActive then
				resetSeen(cardIndex)
			end
		end
	end

	local bestAssignment = nil
	local bestCount = -1
	local bestRestricted = math.huge
	local tieCount = 0
	local chosen = {}

	local function search(pos, count, restricted)
		if pos > #cardIndices then
			restricted = math.max(0, restricted - 1)

			if bestCount < count or (count == bestCount and restricted < bestRestricted) then
				bestCount = count
				bestRestricted = restricted
				tieCount = 0
				bestAssignment = nil
			end

			if count == bestCount and restricted == bestRestricted then
				tieCount = tieCount + 1

				if rng(tieCount) == 1 then
					local copy = {}

					for key, value in pairs(chosen) do
						copy[key] = value
					end

					bestAssignment = copy
				end
			end

			return
		end

		for _, questDef in ipairs(candidatesByIndex[cardIndices[pos]]) do
			local newRestricted = restricted + (quest.restricted(questDef) and 1 or 0)
			local ok = newRestricted <= 2

			for _, other in ipairs(preAssigned) do
				if not quest.compatible(questDef, other) then
					ok = false
				end
			end

			for _, other in pairs(chosen) do
				if not quest.compatible(questDef, other) then
					ok = false
				end
			end

			if ok then
				chosen[cardIndices[pos]] = questDef
				search(pos + 1, count + 1, newRestricted)
				chosen[cardIndices[pos]] = nil
			end
		end

		search(pos + 1, count, restricted)
	end

	local preRestricted = 0

	for _, questDef in ipairs(preAssigned) do
		if quest.restricted(questDef) then
			preRestricted = preRestricted + 1
		end
	end

	search(1, 0, preRestricted)

	if endlessActive and bestCount < #cardIndices then
		local anyReset = false

		for _, cardIndex in ipairs(cardIndices) do
			if #M.poolForGrade(gradeForIndex[cardIndex]) > 0 then
				resetSeen(cardIndex)
				anyReset = true
			end
		end

		if anyReset then
			bestAssignment = nil
			bestCount = -1
			bestRestricted = math.huge
			tieCount = 0
			search(1, 0, preRestricted)
		end
	end

	if endlessActive and bestCount < #cardIndices then
		local anyDemoted = false

		for _, cardIndex in ipairs(cardIndices) do
			if (not bestAssignment or not bestAssignment[cardIndex]) and gradeForIndex[cardIndex] == "S" and #M.poolForGrade("A") > 0 then
				gradeForIndex[cardIndex] = "A"
				buildCandidates(cardIndex)

				if #candidatesByIndex[cardIndex] == 0 then
					resetSeen(cardIndex)
				end

				anyDemoted = true
			end
		end

		if anyDemoted then
			bestAssignment = nil
			bestCount = -1
			bestRestricted = math.huge
			tieCount = 0
			search(1, 0, preRestricted)
		end
	end

	local assigned = 0

	for _, cardIndex in ipairs(cardIndices) do
		local questDef = bestAssignment and bestAssignment[cardIndex]

		if not questDef then
			game._ownedStones[cardIndex] = 1
		else
			local stoneDef = M.pickForGrade(gradeForIndex[cardIndex] or M.CARD_GRADES[cardIndex], rng)

			for questKey in pairs(game._stoneQuests) do
				local otherDef = M.get(questKey)

				if otherDef and M.cardGradeOf(otherDef) == M.cardGradeOf(stoneDef) then
					game._stoneQuests[questKey] = nil
				end
			end

			game._stoneQuests[stoneDef.key] = questDef.id
			game._ownedStones[cardIndex] = 0
			game._stoneQuestSeen[questDef.id] = true
			quest.assign(questDef, ctx)
			assigned = assigned + 1
		end
	end

	quest.bind(game, bf)

	return assigned
end

function M.initializeRun(game, bf, opts)
	if not game or not bf then
		return 0
	end

	require("src.game.quest").bind(game, bf)

	if game._stoneInitialized then
		return 0
	end

	game._stoneInitialized = true
	opts = opts or {}
	opts.initial = true

	local indices = {
		1,
		2,
		3
	}
	local boughtIndex = buyFromStand(game)

	if boughtIndex then
		table.remove(indices, boughtIndex)
	end

	require("src.game.cores").takePickups(game)

	return M.assignCards(game, bf, indices, opts)
end

function M.restoreRun(game, bf, saved)
	local quest = require("src.game.quest")

	game._stoneInitialized = true
	game._stoneQuestSeen = saved and saved.seen or {}
	game._stoneReopenWave = saved and saved.reopenWave
	game._stoneRerollUsed = saved and saved.rerollUsed == true or nil
	game._boughtStone = saved and type(saved.bought) == "table" and {
		key = saved.bought.key,
		index = saved.bought.index
	} or nil

	local pickups = {}

	for _, pickup in ipairs(saved and type(saved.pickups) == "table" and saved.pickups or {}) do
		if type(pickup) == "string" then
			pickups[#pickups + 1] = pickup
		end
	end

	game._pickupCores = pickups[1] and pickups or nil
	game._stoneActivated = nil
	M._pendingPick = nil

	if saved and type(saved.pick) == "table" and #saved.pick > 0 then
		local pick = {}

		for _, entry in ipairs(saved.pick) do
			if type(entry) == "table" and entry.sym then
				pick[#pick + 1] = entry
			end
		end

		if #pick > 0 then
			M._pendingPick = pick
		end
	end

	local armedDef = saved and type(saved.armed) == "table" and M.get(saved.armed.key)

	if armedDef then
		game._stoneActivated = {
			active = true,
			t = 0,
			fadeInDur = 0.5,
			fadeOutDur = 0.4,
			phase = "fadein",
			stoneKey = armedDef.key,
			probs = M.effectiveProbs(armedDef.probs),
			pack = M.makePack(armedDef.key),
			cardIndex = tonumber(saved.armed.index)
		}
	end

	if game._boughtStone and not M.isBoughtCard(game, game._boughtStone.index) then
		game._boughtStone = nil
	end

	local slotMod = rawget(_G, "slot")

	if saved and type(saved.board) == "table" and slotMod and type(slotMod.result) == "table" then
		slotMod.result.isStoneSpin = true
		slotMod.stoneSpinWave = tonumber(saved.board.wave)
	end

	quest.bind(game, bf)

	local missing = {}

	for i = 1, 3 do
		local stoneDef = M.cardStone(game, i)

		if M.isBoughtCard(game, i) then
			-- 已买断的卡不需要恢复任务
		elseif stoneDef then
			local questId = game._stoneQuests[stoneDef.key]
			game._stoneQuestSeen[questId] = true

			local inst = quest.get(questId)

			if inst and inst.grade and not inst.assignedWave then
				local ctx = quest.context(game, bf)
				local savedCurrent = inst.current
				local savedCompleted = inst.completed
				quest.assign(inst, ctx)
				inst.current = savedCurrent
				inst.completed = savedCompleted
			end
		elseif not saved and (game._ownedStones[i] or 0) < 1 then
			missing[#missing + 1] = i
		end
	end

	if #missing > 0 then
		M.assignCards(game, bf, missing, {
			initial = false
		})
	end
end

function M.exportRun(game)
	local bought = game and game._boughtStone
	local activated = game and game._stoneActivated
	local armed = activated and activated.active and (activated.phase == "fadein" or activated.phase == "active") and activated.stoneKey and {
		key = activated.stoneKey,
		index = activated.cardIndex
	} or nil
	local pick = M._pendingPick
	local bf = rawget(_G, "battlefield")
	local classSelect = bf and bf.classSelect

	if not M._pendingPick and classSelect and classSelect.stonePick and type(classSelect.options) == "table" then
		pick = {}

		for i, option in ipairs(classSelect.options) do
			pick[i] = option.mercCandidate
		end
	end

	if type(pick) ~= "table" or #pick == 0 then
		pick = nil
	end

	local slotMod = rawget(_G, "slot")
	local board = slotMod and M.isSpin(slotMod.result) and {
		wave = tonumber(slotMod.stoneSpinWave)
	} or nil

	return {
		version = 2,
		seen = game and game._stoneQuestSeen or {},
		reopenWave = game and game._stoneReopenWave,
		rerollUsed = game and game._stoneRerollUsed == true or nil,
		bought = type(bought) == "table" and {
			key = bought.key,
			index = bought.index
		} or nil,
		armed = armed,
		pick = pick,
		board = board,
		pickups = game and type(game._pickupCores) == "table" and game._pickupCores[1] and {
			unpack(game._pickupCores)
		} or nil
	}
end

function M.canReroll(game, cardIndex)
	local upgrade = package.loaded["src.ui.upgrade"]

	if type(upgrade) ~= "table" or not upgrade.getQuestRerollEnabled or not upgrade.getQuestRerollEnabled() then
		return false
	end

	if not game or game._stoneRerollUsed or M.isBoughtCard(game, cardIndex) then
		return false
	end

	local hit = game._stoneQuestCardHitAreas and game._stoneQuestCardHitAreas[cardIndex]

	if not hit or not hit.stoneDef or hit.canClaim then
		return false
	end

	if ((game._ownedStones or {})[cardIndex] or 0) >= 1 then
		return false
	end

	local questDef = M.getQuestDef(hit.stoneDef.key, game._stoneQuests and game._stoneQuests[hit.stoneDef.key])

	return questDef ~= nil and not questDef.completed and not questDef.failed
end

function M.rerollAt(game, bf, x, y)
	if not game or not game._stoneMode or not game._stoneQuestCardHitAreas then
		return false
	end

	for cardIndex, area in pairs(game._stoneQuestCardHitAreas) do
		if area.x <= x and x < area.x + area.w and area.y <= y and y < area.y + area.h then
			if not M.canReroll(game, cardIndex) then
				return false
			end

			local savedQuests = {}

			for key, value in pairs(game._stoneQuests or {}) do
				savedQuests[key] = value
			end

			local savedOwned = {}

			for key, value in pairs(game._ownedStones or {}) do
				savedOwned[key] = value
			end

			if M.assignCards(game, bf, {
				cardIndex
			}, {
				initial = false
			}) > 0 then
				game._stoneRerollUsed = true

				return true
			end

			game._ownedStones = savedOwned
			game._stoneQuests = savedQuests
			require("src.game.quest").bind(game, bf)

			return false
		end
	end

	return false
end

function M.reopenAfterBoss(game, bf, result, opts)
	if not game or not result or not result.victory then
		return 0
	end

	local waveId = tonumber(result.waveId) or 0
	local quest = require("src.game.quest")
	local ctx = quest.context(game, bf, opts)

	if waveId <= 0 or waveId % 10 ~= 0 or ctx.finalWave <= waveId or game._stoneReopenWave == waveId then
		return 0
	end

	game._stoneReopenWave = waveId
	game._stoneRerollUsed = nil

	local targets = {}

	for i = 1, 3 do
		local stoneDef = M.cardStone(game, i)
		local questDef = stoneDef and M.getQuestDef(stoneDef.key, game._stoneQuests[stoneDef.key])

		if ((game._ownedStones or {})[i] or 0) >= 1 or (questDef and questDef.failed) then
			targets[#targets + 1] = i
		end
	end

	if #targets == 0 then
		return 0
	end

	ctx.wave = waveId + 1
	ctx.initial = false

	return M.assignCards(game, bf, targets, ctx)
end

function M.applySpawnEffect(keyOrDef, fallback)
	local def = M.get(keyOrDef)

	return def and M.effectiveProbs(def.probs) or fallback
end

local VISUAL_KEYS = {
	MasteryStone = true,
	ZenithStone = true,
	BreezeStone = true,
	ConstellationStone = true,
	EclipseStone = true,
	GalaxyStone = true,
	OmenStone = true,
	GambitStone = true,
	SpecialStone = true,
	TwinStone = true,
	SanctumStone = true,
	RiftStone = true
}

function M.visualKey(keyOrDef)
	local def = M.get(keyOrDef)

	if def and VISUAL_KEYS[def.key] then
		return def.key
	end

	local grade = def and def.grade

	if grade == "B" then
		return "MileStone"
	end

	if grade == "A" or grade == "S" then
		return "BlessingStone"
	end

	return "OriginStone"
end

M.LOOP_SOUNDS = {
	GalaxyStone = "src/audio/slotmachine/stoneloop_galaxy.wav",
	MasteryStone = "src/audio/slotmachine/stoneloop_mastery.wav",
	BreezeStone = "src/audio/slotmachine/stoneloop_breeze.wav",
	EclipseStone = "src/audio/slotmachine/stoneloop_eclipse.wav",
	TwinStone = "src/audio/slotmachine/stoneloop_twin.wav",
	ZenithStone = "src/audio/slotmachine/stoneloop_zenith.wav",
	OmenStone = "src/audio/slotmachine/stoneloop_omen.wav",
	GambitStone = "src/audio/slotmachine/stoneloop_gambit.wav",
	SpecialStone = "src/audio/slotmachine/stoneloop_special.wav",
	BlessingStone = "src/audio/slotmachine/stoneloop_blessing.wav",
	SanctumStone = "src/audio/slotmachine/stoneloop_sanctum.wav",
	RiftStone = "src/audio/slotmachine/stoneloop_rift.wav"
}

function M.loopSoundKey(key)
	return key and M.LOOP_SOUNDS[key] and "stoneLoop_" .. key or nil
end

function M.makePack(keyOrDef)
	local def = M.get(keyOrDef)

	if not def then
		return nil
	end

	return {
		key = def.key,
		probs = M.effectiveProbs(def.probs),
		special = def.special,
		lines = def.lines,
		pick = def.pick,
		rankTarget = def.rankTarget
	}
end

function M.getBookOdds(activated, probsIn, orderIn)
	if not activated or not activated.active or not activated.probs then
		return probsIn, orderIn
	end

	local probs = {}

	for key, value in pairs(activated.probs) do
		probs[key] = value
	end

	local order = {}
	local pack = activated.pack or M.makePack(activated.stoneKey)
	probs.special = tonumber(pack and pack.special) or 0

	for _, name in ipairs(orderIn) do
		if name ~= "special" then
			order[#order + 1] = name

			if name == "advanced" and probs.special > 0 then
				order[#order + 1] = "special"
			end
		end
	end

	return probs, order
end

M.SPECIAL_SYMBOLS = {
	"Joker"
}

-- 按包内概率抽一个单位等级，返回等级与该等级的实际概率
function M.rollUnit(pack, rng)
	rng = rng or love.math.random

	local probs = pack and pack.probs or {}
	local special = math.max(0, tonumber(pack and pack.special or 0) or 0)
	local total = special

	for _, grade in ipairs(M.GRADE_ORDER) do
		total = total + math.max(0, tonumber(probs[grade] or 0) or 0)
	end

	if total <= 0 then
		return "normal", 1
	end

	local roll = rng() * total

	if special > 0 then
		if roll < special then
			return "special", special / total
		end

		roll = roll - special
	end

	local cumulative = 0
	local lastGrade = "normal"

	for _, grade in ipairs(M.GRADE_ORDER) do
		local weight = math.max(0, tonumber(probs[grade] or 0) or 0)

		if weight > 0 then
			cumulative = cumulative + weight
			lastGrade = grade

			if roll < cumulative then
				return grade, weight / total
			end
		end
	end

	return lastGrade, math.max(0, tonumber(probs[lastGrade] or 0) or 0) / total
end

function M.rollLine(pack, sym, rng)
	rng = rng or love.math.random

	local grade, gradeChance = M.rollUnit(pack, rng)
	local outSym = sym

	if grade == "special" then
		outSym = M.SPECIAL_SYMBOLS[rng(#M.SPECIAL_SYMBOLS)]
	end

	return {
		sym = outSym,
		grade = grade,
		gradeChance = gradeChance
	}
end

M.SPIN_TIMING = {
	hardStop = true,
	settleTime = 0.11,
	accelTime = 0.06,
	vmax = 30,
	winHold = 0,
	stopSfxVolumeMul = 1.25,
	stopSfxPitch = 1.2,
	impactAmp = 0.34,
	impactDur = 0.24,
	stopTimes = {
		1.5,
		1.75,
		2
	},
	onImpact = function (lineIndex, isThird)
		if isThird == nil then
			isThird = lineIndex == 3
		end

		local fx = rawget(_G, "triggerLineHitFX")

		if type(fx) == "function" then
			fx(3, {
				squash = {
					durMul = 0.55,
					ampMul = isThird and 1.15 or 0.8
				},
				jitter = {
					durMul = 0.5,
					freqMul = 1.3,
					axis = "y",
					ampMul = isThird and 1.4 or 1
				},
				screenShake = {
					durMul = 0.5,
					freqMul = 1.2,
					axis = "y",
					ampMul = isThird and 0.9 or 0.6
				}
			})
		end

		local ui = rawget(_G, "ui")

		if ui and ui.pauseOverlayState and ui.pauseOverlayState.active then
			return
		end

		local assets = rawget(_G, "loadedAssets")
		local stamp = assets and assets.audio and assets.audio.stamp

		if stamp and stamp.clone then
			local ok, source = pcall(stamp.clone, stamp)

			if ok and source then
				source:setVolume((ui and ui.menuSettings and tonumber(ui.menuSettings.sfxVolume) or 1) * (isThird and 0.5 or 0.38))
				source:setPitch(isThird and 1.05 or 1.15)
				source:play()
			end
		end
	end
}

function M.armSpin(game, activated, wave)
	if not game or not activated then
		return
	end

	activated.pack = activated.pack or M.makePack(activated.stoneKey)
	game.stoneSpinOnce = true
	game.stoneSpinWave = wave
	game._coreSpinMods = {}

	if game.ui and game.ui.slot then
		game.ui.slot.banStampSymbol = nil
	end

	game.sandboxNextJokerWin = nil
	game.sandboxNextWinLines = nil

	local pack = activated.pack

	if not pack then
		game.forceWinOnce = true

		return
	end

	game.stonePackOnce = pack
	game.stoneWinLinesOnce = pack.pick and 1 or math.max(1, math.floor(tonumber(pack.lines or 1) or 1))
	game.stoneSpinTimingOnce = M.SPIN_TIMING
	game.forceWinOnce = true
end

-- 为 pick 型石头生成候选单位（首个候选可指定符号）
function M.rollPickCandidates(pack, firstSym, rng)
	rng = rng or love.math.random

	local randomoption = require("src.data.randomoption")
	local usedSyms = {}
	local usedOptionIds = {}
	local candidates = {}
	local count = math.max(1, math.min(3, math.floor(tonumber(pack and pack.pick or 3) or 3)))

	for i = 1, count do
		local sym

		if i == 1 and firstSym and firstSym ~= "Joker" and firstSym ~= "J" then
			sym = firstSym
		else
			sym = pickBaseSymbol(rng, usedSyms)
		end

		usedSyms[sym] = true

		local grade, gradeChance = M.rollUnit({
			probs = pack.probs
		}, rng)
		grade = M.lockedGrade(grade)

		local opt = randomoption.rollForSpawnExcluding(usedOptionIds, nil, grade, nil, false, true)

		if opt and opt.id then
			usedOptionIds[tostring(opt.id)] = true
		end

		candidates[i] = {
			rank = 1,
			sym = sym,
			grade = grade,
			gradeChance = gradeChance,
			randomOption = opt,
			randomOptions = opt and {
				opt
			} or nil
		}
	end

	return candidates
end

function M.spawnPackLine(game, sym, count, opts, spawnFn, lineIndex)
	local pack = game and game.stonePack

	if not pack or type(spawnFn) ~= "function" then
		return false
	end

	count = math.max(0, math.floor(tonumber(count or 0) or 0))

	if count <= 0 then
		return true
	end

	if pack.pick then
		if game._stonePickOpened then
			return true
		end

		game._stonePickOpened = true

		local candidates = M.rollPickCandidates(pack, sym)

		if not openStonePick(candidates) then
			M._pendingPick = candidates
		end

		return true
	end

	for i = 1, count do
		local existing = i == 1 and game.stoneUnitsByLine and game.stoneUnitsByLine[lineIndex]
		local grade, gradeChance

		if existing then
			grade = existing.grade
			gradeChance = existing.gradeChance
		else
			grade, gradeChance = M.rollUnit(pack)
		end

		local locked = M.lockedGrade(grade)
		local spawnOpts = copyTable(opts)
		spawnOpts.specialJackpot5th = nil

		if locked ~= "special" then
			spawnOpts.grade = locked
			spawnOpts.gradeChance = gradeChance

			if locked == "prism" then
				spawnOpts.specialJackpot5th = true
			end

			if pack.rankTarget and pack.rankTarget > 1 then
				spawnOpts.stoneRankTarget = pack.rankTarget
			end

			local spawnSym = sym

			for _, specialSym in ipairs(M.SPECIAL_SYMBOLS) do
				if spawnSym == specialSym then
					spawnSym = pickBaseSymbol(love.math.random, {})

					break
				end
			end

			spawnFn(spawnSym, 1, spawnOpts)
		else
			local symArg

			if existing and existing.sym then
				symArg = existing.sym
			else
				symArg = M.SPECIAL_SYMBOLS[love.math.random(#M.SPECIAL_SYMBOLS)]
			end

			spawnFn(symArg, 1, spawnOpts)
		end
	end

	return true
end

function M.update()
	if M._pendingPick and openStonePick(M._pendingPick) then
		M._pendingPick = nil
	end
end

function M.clearPending()
	M._pendingPick = nil
end

function M.canActivate(ui, bf, slotMod)
	if not ui or not slotMod or not bf then
		return false
	end

	if bf.mode == "battle" or bf.gameOver or bf.classSelect or bf.awakeningModal or (bf.imprintModal and bf.imprintModal.active) or bf._awakeningPicker then
		return false
	end

	if (ui.pauseOverlayState and ui.pauseOverlayState.active) or (ui._coreSelect and ui._coreSelect.active) or M._pendingPick then
		return false
	end

	local intro = rawget(_G, "scrollIntroAnim")

	if intro and intro.countdownModalPending then
		return false
	end

	if ui._stoneActivated and ui._stoneActivated.active then
		return false
	end

	if slotMod.spin and slotMod.spin.active then
		return false
	end

	if (ui._preSpinSeq and ui._preSpinSeq.active) or (slotMod.isNudging and slotMod:isNudging()) or slotMod._witchTorchPending or slotMod._copycapPending or slotMod._cellIconMorph or slotMod._doubleLedgerCascadePending or (slotMod._doubleLedgerCascade and slotMod._doubleLedgerCascade.active) or (slotMod._luckyNail and slotMod._luckyNail.active) then
		return false
	end

	if slotMod.result and slotMod.result.winSeq and slotMod.result.winSeq.active then
		return false
	end

	return true
end

function M.activate(ui, bf, slotMod, def, cardIndex)
	if not def or not M.canActivate(ui, bf, slotMod) then
		return false
	end

	ui._stoneMode = false
	ui._shopMode = false
	ui._stoneActivated = {
		active = true,
		t = 0,
		fadeInDur = 0.5,
		fadeOutDur = 0.4,
		phase = "fadein",
		stoneKey = def.key,
		probs = M.effectiveProbs(def.probs),
		pack = M.makePack(def.key),
		cardIndex = cardIndex
	}

	require("src.game.run_report").note("stone", def.key)
	require("src.game.achievements").onStone()
	require("src.ui.effects").stone_slot_aura.clearCapacityJitter(rawget(_G, "slotBgJitter"))

	_G.freeSpinCredits = math.max(0, tonumber(rawget(_G, "freeSpinCredits") or 0) or 0) + 1

	if type(rawget(_G, "playStoneSlotModSound")) == "function" then
		playStoneSlotModSound()
	end

	return true
end

function M.useCard(cardIndex, def)
	local ui = rawget(_G, "ui")
	local bf = rawget(_G, "battlefield")
	local slotMod = rawget(_G, "slot")

	if not M.canActivate(ui, bf, slotMod) or not def then
		return false
	end

	ui._ownedStones = ui._ownedStones or {
		0,
		0,
		0
	}

	if (ui._ownedStones[cardIndex] or 0) >= 1 then
		return false
	end

	if M.isBoughtCard(ui, cardIndex) then
		if def.key ~= ui._boughtStone.key or not M.activate(ui, bf, slotMod, def, cardIndex) then
			return false
		end

		ui._boughtStone = nil
		M.assignCards(ui, bf, {
			cardIndex
		}, {
			initial = false
		})

		return true
	end

	local questDef = M.getQuestDef(def.key, ui._stoneQuests and ui._stoneQuests[def.key])

	if not questDef or not questDef.completed then
		return false
	end

	if not M.activate(ui, bf, slotMod, def, cardIndex) then
		return false
	end

	ui._ownedStones[cardIndex] = 1

	if questDef.completedWave and questDef.completedWave == ui._stoneReopenWave then
		M.assignCards(ui, bf, {
			cardIndex
		}, {
			initial = false
		})
	end

	return true
end

function M.activateSandbox(keyOrDef, ui, bf, slotMod)
	if not bf or bf.sandboxMode ~= true then
		return false
	end

	return M.activate(ui, bf, slotMod, M.get(keyOrDef))
end

return M
