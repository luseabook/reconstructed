-- src/game/cores.lua
-- Core relics ("cores") system: the catalogue of 48 core definitions and all
-- of their runtime effects on the slot machine -- offers, symbol-weight
-- biases, spin preparation, win/loss post-processing and per-core handler
-- tables (echo shell, chalice of greed, spore shroom, blast machines, ...).
--
-- Reconstructed from the stripped LuaJIT bytecode of the mobile ports.
-- The original disables JIT compilation for this chunk.

if jit then
	jit.off(true, true)
end

local constants = require("src.data.constants")
local randomoption = require("src.data.randomoption")

local M = {}

local RARITIES = {
	C = { label = "COMMON", color = { 1, 1, 1, 1 } },
	U = { label = "UNCOMMON", color = { 0.55, 0.9, 0.55, 1 } },
	R = { label = "RARE", color = { 0.55, 0.65, 0.95, 1 } },
	L = { label = "LEGEND", color = { 0.95, 0.65, 0.25, 1 } },
}

local RARITY_ORDER = { "C", "U", "R", "L" }

local RARITY_RANK = { C = 1, U = 2, R = 3, L = 4 }

-- Rarity weights per wave index (clamped to the last entry).
local WAVE_RARITY_WEIGHTS = {
	{ C = 80, U = 18, R = 2, L = 0 },
	{ C = 74, U = 21, R = 4.5, L = 0.5 },
	{ C = 68, U = 24, R = 7, L = 1 },
	{ C = 60, U = 28, R = 10, L = 2 },
	{ C = 52, U = 31, R = 14, L = 3 },
	{ C = 44, U = 33, R = 19, L = 4 },
	{ C = 36, U = 34, R = 24, L = 6 },
	{ C = 30, U = 35, R = 28, L = 7 },
}

-- Set of every known core id ("01" .. "48").
local ALL_IDS = {
	["01"] = true, ["02"] = true, ["03"] = true, ["04"] = true,
	["05"] = true, ["06"] = true, ["07"] = true, ["08"] = true,
	["09"] = true, ["10"] = true, ["11"] = true, ["12"] = true,
	["13"] = true, ["14"] = true, ["15"] = true, ["16"] = true,
	["17"] = true, ["18"] = true, ["19"] = true, ["20"] = true,
	["21"] = true, ["22"] = true, ["23"] = true, ["24"] = true,
	["25"] = true, ["26"] = true, ["27"] = true, ["28"] = true,
	["29"] = true, ["30"] = true, ["31"] = true, ["32"] = true,
	["33"] = true, ["34"] = true, ["35"] = true, ["36"] = true,
	["37"] = true, ["38"] = true, ["39"] = true, ["40"] = true,
	["41"] = true, ["42"] = true, ["43"] = true, ["44"] = true,
	["45"] = true, ["46"] = true, ["47"] = true, ["48"] = true,
}

local FREE_HIGHLIGHTS = {
	color = { 0.54117647058823526, 0.23921568627450981, 0.6588235294117647, 1 },
	ko = { "무료" },
	en = { "free" },
	ja = { "無料" },
	zh = { "免费" },
	["zh-Hant"] = { "免費" },
	fr = { "gratuitement", "gratuit" },
	it = { "gratuitamente", "gratuito" },
	de = { "kostenlos" },
	es = { "gratis" },
	ru = { "бесплатно" },
	pl = { "darmo", "darmowy" },
	pt = { "de graça", "gratuito" },
	tr = { "ücretsiz" },
}

local DEFS = {
	{
		id = "01",
		key = "TwistedBell",
		name = "뒤틀린 방울 (Twisted Bell)",
		rarity = "C",
		spawnChance = 0.06,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/01 Twisted Bell.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "매 웨이브 첫 스핀 당첨 실패 시 그 스핀을 무료로 한 번 다시 굴립니다.",
		descHighlights = FREE_HIGHLIGHTS,
	},
	{
		id = "02",
		key = "DoubleLedger",
		name = "이중 장부 (Double Ledger)",
		rarity = "C",
		spawnChance = 0.06,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/02 Double Ledger.png",
		iconW = 32,
		iconH = 32,
		triggerText = "스핀 첫 당첨",
		desc = "매 스핀 첫 당첨 시, 당첨선의 심볼이 사라지고 새 심볼이 위에서 떨어집니다.",
	},
	{
		id = "03",
		key = "TwinCherries",
		name = "쌍둥이 체리 (Twin Cherries)",
		rarity = "U",
		spawnChance = 0.055,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/03 Twin Cherries.png",
		iconW = 32,
		iconH = 32,
		triggerText = "첫 스핀 당첨 실패",
		desc = "매 웨이브 첫 스핀에서 당첨에 실패하면 마지막 릴이 첫 번째 릴의 심볼 배열을 복사합니다.",
	},
	{
		id = "04",
		key = "BanStamp",
		name = "금지 도장 (Ban Stamp)",
		rarity = "C",
		spawnChance = 0.05,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/04 Ban Stamp.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "현재 슬롯의 심볼 하나를 선택하면 다음 스핀에 해당 심볼이 등장하지 않습니다.",
	},
	{
		id = "05",
		key = "CoinSack",
		name = "동전 자루 (Coin Sack)",
		rarity = "C",
		spawnChance = 0.05,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/05 Coin Sack.png",
		iconW = 32,
		iconH = 32,
		triggerText = "남은 스핀",
		desc = "전투 시작 시 남은 스핀마다 {gold.png} 20을 자루에 넣습니다. 지면 이번에 넣은 골드는 사라집니다. {gold.png} 300이 찰 때마다 300을 획득합니다.",
	},
	{
		id = "06",
		key = "LuckyNail",
		name = "행운의 못 (Lucky Nail)",
		rarity = "C",
		spawnChance = 0.05,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/06 Lucky Nail.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "당첨 실패 시, 가로줄에 같은 심볼 2개가 있으면 둘을 고정하고 남은 릴을 직접 멈춥니다.",
	},
	{
		id = "07",
		key = "X2",
		name = "X2 (X2)",
		rarity = "C",
		spawnChance = 0.05,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/07 X2.png",
		iconW = 32,
		iconH = 32,
		triggerText = "수동 활성화",
		desc = "스핀에 {gold.png} 200을 추가로 지불하고 당첨 시 해당 유닛을 2배로 소환합니다.",
	},
	{
		id = "08",
		key = "MultiEchoMirror",
		name = "다중의 거울 (Echo Mirror)",
		rarity = "C",
		spawnChance = 0.05,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/08 Echo Mirror.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "당첨에 실패했지만 같은 심볼이 4개 이상 나오면 {essence.png} +1을 얻습니다.",
	},
	{
		id = "09",
		key = "GreedyTail",
		name = "욕심쟁이 꼬리 (Greedy Tail)",
		rarity = "C",
		spawnChance = 0.05,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/09 Greedy Tail.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브 3번째 스핀",
		desc = "매 웨이브 3번째 스핀 실패 시, {middle.png}을 최대 2회 다시 굴립니다.",
	},
	{
		id = "10",
		key = "MercContract",
		name = "용병 계약서 (Merc Contract)",
		rarity = "C",
		spawnChance = 0.05,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/10 Merc Contract.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "{gold.png} 200 으로 일반 유닛 3명 중 1명을 선택합니다. {uses}회 사용 가능.",
		unlock = "MercContract",
		manualUse = true,
		consumable = true,
	},
	{
		id = "11",
		key = "NutrientLeaf",
		name = "양분의 잎 (Nutrient Leaf)",
		rarity = "C",
		spawnChance = 0.05,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/11 Nutrient Leaf.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "매 웨이브 첫 흡수 후 다음 스핀 비용이 50% 감소합니다.",
	},
	{
		id = "12",
		key = "OldCrown",
		name = "낡은 왕관 (Old Crown)",
		rarity = "C",
		spawnChance = 0.05,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/12 Old Crown.png",
		iconW = 32,
		iconH = 32,
		triggerText = "상시",
		desc = "선택한 심볼의 등장 확률이 5% 증가하며, 언제든 변경할 수 있습니다.",
	},
	{
		id = "33",
		key = "ResonoscopeChain",
		name = "동조의 망원경 (Resonoscope)",
		rarity = "C",
		spawnChance = 0.05,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/33 Resonoscope.png",
		iconW = 32,
		iconH = 32,
		triggerText = "당첨 실패 시",
		desc = "당첨에 실패하면 무작위 릴 1개의 넛지 예정 심볼을 보여줍니다.",
		machine = "nudge",
	},
	{
		id = "34",
		key = "SpareBattery",
		name = "예비 전지 (Spare Battery)",
		rarity = "C",
		spawnChance = 0.05,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/34 Spare Battery.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "넛지로 당첨을 만들지 못하면 다음 스핀 이후 1회 돌려받습니다.",
		machine = "nudge",
	},
	{
		id = "13",
		key = "JokerSeed",
		name = "조커의 씨앗 (Joker Seed)",
		rarity = "U",
		spawnChance = 0.04,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/13 Joker Seed.png",
		iconW = 32,
		iconH = 32,
		triggerText = "상시",
		desc = "슬롯 칸마다 1.5% 확률로 {joker_tooltip.png} 이 등장합니다.",
	},
	{
		id = "14",
		key = "TornNote",
		name = "찢어진 쪽지 (Torn Note)",
		rarity = "U",
		spawnChance = 0.04,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/14 Torn Note.png",
		iconW = 32,
		iconH = 32,
		triggerText = "6번째 스핀마다",
		desc = "스핀 6번째마다 {joker_tooltip.png} 1개가 반드시 등장합니다.",
	},
	{
		id = "15",
		key = "BloodlineSeal",
		name = "혈통의 인장 (Bloodline Seal)",
		rarity = "U",
		spawnChance = 0.04,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/15 Bloodline Seal.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브 첫 흡수",
		desc = "매 웨이브 첫 흡수 후, 다음 스핀에 흡수로 사라진 유닛의 계열 심볼 3개가 등장합니다.",
	},
	{
		id = "16",
		key = "RewindClock",
		name = "되감는 시계 (Rewind Clock)",
		rarity = "U",
		spawnChance = 0.04,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/16 Rewind Clock.png",
		iconW = 32,
		iconH = 32,
		triggerText = "당첨 실패 시",
		desc = "당첨에 실패하면 다음 스핀 비용이 {gold.png} 25 감소합니다.",
	},
	{
		id = "17",
		key = "Copycap",
		name = "복제 버섯 (Copycap)",
		rarity = "U",
		spawnChance = 0.04,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/17 Copycap.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "당첨에 실패했지만 한 릴의 위아래 심볼이 같으면 가운데 심볼도 같은 심볼로 바뀝니다.",
	},
	{
		id = "18",
		key = "EchoLantern",
		name = "메아리 등불 (Echo Lantern)",
		rarity = "U",
		spawnChance = 0.04,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/18 Echo Lantern.png",
		iconW = 32,
		iconH = 32,
		triggerText = "직전 심볼 재당첨",
		desc = "직전 당첨과 같은 심볼로 다시 당첨되면 해당 유닛을 1명 추가로 소환합니다.",
	},
	{
		id = "27",
		key = "WitchTorch",
		name = "마녀의 횃불 (Witch’s Torch)",
		rarity = "U",
		spawnChance = 0.04,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/27 Witch’s Torch.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "매 웨이브 첫 당첨 시, 당첨선에 포함되지 않은 심볼을 한 번 다시 굴립니다. 조커와 황금 심볼은 유지됩니다.",
	},
	{
		id = "28",
		key = "ChaliceGreed",
		name = "탐욕의 성배 (Chalice of Greed)",
		rarity = "U",
		spawnChance = 0.04,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/28 Chalice of Greed.png",
		iconW = 32,
		iconH = 32,
		triggerText = "상시",
		desc = "당첨 시 {gold.png} 100씩, 최대 300을 적립합니다. 전투 시작 시 적립금을 획득하지만, 당첨에 실패하면 적립금을 모두 잃습니다.",
	},
	{
		id = "29",
		key = "JokerGrin",
		name = "조커의 미소 (Joker’s Grin)",
		rarity = "U",
		spawnChance = 0.04,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/29 Joker’s Grin.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1명",
		desc = "{joker_tooltip.png}로 당첨되면 유닛 1명의 희귀도를 2회 추첨하여 더 높은 결과를 적용합니다.",
		unlock = function()
			return M.joker_grin.canOffer()
		end,
	},
	{
		id = "30",
		key = "FourLeafClover",
		name = "네잎클로버 (Four-Leaf Clover)",
		rarity = "R",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/30 Four-Leaf Clover.png",
		iconW = 36,
		iconH = 36,
		triggerText = "웨이브당 1회",
		desc = "매 웨이브 무작위 칸 1개에 클로버가 나타납니다. 클로버가 있는 칸을 포함해 당첨되면 해당 유닛을 2명 추가로 소환합니다.",
		descHighlights = { color = { 0.21176470588235294, 0.49803921568627452, 0.38823529411764707, 1 }, ko = { "클로버" }, en = { "clover" }, ja = { "クローバー" }, zh = { "四叶草" }, ["zh-Hant"] = { "四葉草" }, fr = { "trèfle" }, it = { "quadrifoglio" }, de = { "Kleeblatt" }, es = { "trébol" }, ru = { "клевер" }, pl = { "koniczyna" }, pt = { "trevo" }, tr = { "yonca" } },
	},
	{
		id = "31",
		key = "GoldTooth",
		name = "금니 (Gold Tooth)",
		rarity = "U",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/31 Gold Tooth.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "매 웨이브 첫 당첨 시 다음 스핀이 무료입니다.",
		descHighlights = FREE_HIGHLIGHTS,
	},
	{
		id = "32",
		key = "EchoShell",
		name = "메아리 껍데기 (Echo Shell)",
		rarity = "L",
		spawnChance = 0.005,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/32 Echo Shell.png",
		iconW = 32,
		iconH = 32,
		triggerText = "상시",
		desc = "장착한 코어 1개를 지정합니다. 그 코어를 웨이브당 1회 더 사용할 수 있습니다. 지정은 전투가 끝난 뒤 바꿀 수 있습니다.",
		unlock = function()
			return M.echo_shell.canOffer()
		end,
		targetSelect = true,
	},
	{
		id = "19",
		key = "BlackNote",
		name = "검은 쪽지 (Black Note)",
		rarity = "R",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/19 Black Note.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브 첫 스핀",
		desc = "매 웨이브 첫 스핀에 {joker_tooltip.png} 1개가 반드시 등장합니다.",
	},
	{
		id = "20",
		key = "ResonantAnvil",
		name = "공명의 모루 (Resonant Anvil)",
		rarity = "R",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/20 Resonant Anvil.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "당첨된 심볼이 슬롯에 4개 이상 있으면 해당 유닛을 1명 추가로 소환합니다.",
	},
	{
		id = "21",
		key = "CrookedFang",
		name = "맞물린 송곳니 (Crooked Fang)",
		rarity = "R",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/21 Crooked Fang.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "당첨 실패 후 심볼 하나를 중앙 심볼과 교환할 수 있습니다.",
	},
	{
		id = "24",
		key = "MagicLamp",
		name = "요술 램프 (Magic Lamp)",
		rarity = "R",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/24 Magic Lamp.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "당첨에 실패하면, 한 칸만 움직여도 당첨되는 릴 하나를 자동으로 이동시킵니다.",
	},
	{
		id = "25",
		key = "TricksterCube",
		name = "장난꾸러기 큐브 (Trickster’s Cube)",
		rarity = "R",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/25 Trickster’s Cube.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "슬롯의 2x2 구역 1개를 시계 방향으로 90도 회전시킵니다.",
		manualUse = true,
	},
	{
		id = "26",
		key = "HammerOfFate",
		name = "운명의 망치 (Hammer of Fate)",
		rarity = "R",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/26 Hammer of Fate.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "스핀 시 릴 3개를 각각 직접 멈출 수 있습니다.",
		manualUse = true,
	},
	{
		id = "35",
		key = "ReboundAxis",
		name = "반동축 (Rebound Axis)",
		rarity = "R",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/35 Rebound Axis.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "넛지 후 같은 릴을 추가로 한 번 더 넛지할 수 있습니다.",
		machine = "nudge",
	},
	{
		id = "36",
		key = "ReverseAxis",
		name = "역회전 축 (Reverse Axis)",
		rarity = "U",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/36 Reverse Axis.png",
		iconW = 32,
		iconH = 32,
		triggerText = "넛지 시 방향 선택",
		desc = "넛지할 때 릴을 아래뿐 아니라 위로도 밀 수 있게 됩니다.",
		machine = "nudge",
	},
	{
		id = "37",
		key = "CycleBell",
		name = "순환의 종 (Cycle Bell)",
		rarity = "U",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/37 Cycle Bell.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "넛지 시 밀려나는 심볼이 같은 줄의 반대편으로 이동합니다. 새 심볼은 등장하지 않습니다.",
		machine = "nudge",
		manualUse = true,
	},
	{
		id = "38",
		key = "GreedyPearl",
		name = "탐욕의 진주 (Greedy Pearl)",
		rarity = "C",
		spawnChance = 0.06,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/38 Greedy Pearl.png",
		iconW = 32,
		iconH = 32,
		triggerText = "상시",
		desc = "넛지로 밀어낸 기본 심볼 1개당 {gold.png} 50을 얻습니다. 웨이브당 최대 {gold.png} 100.",
		machine = "nudge",
	},
	{
		id = "39",
		key = "JesterCandle",
		name = "광대의 촛불 (Jester's Candle)",
		rarity = "R",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/39 Jester's Candle.png",
		iconW = 32,
		iconH = 32,
		triggerText = "상시",
		desc = "매 스핀마다 무작위 릴 1개의 넛지 예정 심볼이 {joker_tooltip.png}로 바뀝니다.",
		machine = "nudge",
	},
	{
		id = "40",
		key = "GoldenCrest",
		name = "황금 문장 (Golden Crest)",
		rarity = "L",
		spawnChance = 0.02,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/40 Golden Crest.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "넛지로 새 당첨을 만들면 넛지 횟수가 줄지 않습니다.",
		machine = "nudge",
	},
	{
		id = "41",
		key = "HotChili",
		name = "화끈한 고추 (Hot Chili)",
		rarity = "C",
		spawnChance = 0.06,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/41 Hot Chili.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "폭파할 때 심볼 종류 대신 가로줄 1개를 선택하여 폭파할 수 있습니다.",
		machine = "blast",
		manualUse = true,
	},
	{
		id = "42",
		key = "OracleHandMirror",
		name = "예지의 손거울 (Oracle Hand Mirror)",
		rarity = "C",
		spawnChance = 0.06,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/42 Oracle Hand Mirror.png",
		iconW = 32,
		iconH = 32,
		triggerText = "상시",
		desc = "폭파 준비 시 무작위 릴 2개에 처음 들어올 심볼을 미리 보여줍니다.",
		machine = "blast",
	},
	{
		id = "43",
		key = "BlastCart",
		name = "발파 광차 (Blast Cart)",
		rarity = "U",
		spawnChance = 0.04,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/43 Blast Cart.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "같은 심볼을 한 번에 4개 이상 폭파하면 {gold.png} 150을 얻습니다.",
		machine = "blast",
	},
	{
		id = "44",
		key = "UpdraftFeather",
		name = "상승 깃털 (Updraft Feather)",
		rarity = "U",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/44 Updraft Feather.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "폭파 후 빈칸을 아래에서 채울 수 있습니다. 남은 심볼은 위로 밀려 올라갑니다.",
		machine = "blast",
		manualUse = true,
	},
	{
		id = "45",
		key = "SporeShroom",
		name = "포자 버섯 (Spore Shroom)",
		rarity = "U",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/45 Spore Shroom.png",
		iconW = 32,
		iconH = 32,
		triggerText = "폭파 사용 시",
		desc = "폭파한 종류의 심볼이 이번 웨이브의 다음 스핀에 칸마다 40% 확률로 등장합니다.",
		machine = "blast",
	},
	{
		id = "46",
		key = "ArsonistLighter",
		name = "방화범의 라이터 (Arsonist's Lighter)",
		rarity = "R",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/46 Arsonist's Lighter.png",
		iconW = 32,
		iconH = 32,
		triggerText = "폭파 시 선택",
		desc = "폭파할 때 심볼 1개를 더 골라 함께 터뜨릴 수 있습니다.",
		machine = "blast",
	},
	{
		id = "47",
		key = "PowderKeg",
		name = "화약통 (Powder Keg)",
		rarity = "R",
		spawnChance = 0.03,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/47 Powder Keg.png",
		iconW = 18,
		iconH = 18,
		triggerText = "웨이브당 1회",
		desc = "매 웨이브 무작위 칸 1개에 화약통이 놓입니다. 그 칸의 심볼이 3개 이상이면 폭파 횟수를 쓰지 않고 터뜨릴 수 있습니다.",
		machine = "blast",
		manualUse = true,
	},
	{
		id = "48",
		key = "Burstberry",
		name = "버스트베리 (Burstberry)",
		rarity = "L",
		spawnChance = 0.02,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/48 Burstberry.png",
		iconW = 32,
		iconH = 32,
		triggerText = "웨이브당 1회",
		desc = "판에 같은 심볼이 5개 이상이면, 폭파 횟수를 쓰지 않고 모두 터뜨려 그 유닛 2명을 소환할 수 있습니다.",
		machine = "blast",
		manualUse = true,
	},
	{
		id = "22",
		key = "Wildcard",
		name = "와일드카드 (Wildcard)",
		rarity = "L",
		spawnChance = 0.02,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/22 Wildcard.png",
		iconW = 32,
		iconH = 32,
		triggerText = "조커 당첨",
		desc = "슬롯 칸마다 2% 확률로 {joker_tooltip.png} 가 등장하고, {joker_tooltip.png} 로 당첨되면 당첨된 심볼의 유닛을 1명 추가로 소환합니다.",
	},
	{
		id = "23",
		key = "GoldenLever",
		name = "황금 레버 (Golden Lever)",
		rarity = "L",
		spawnChance = 0.02,
		duration = 0,
		icon = "src/sprites/icons/relics icon/core icons/23 Golden Lever.png",
		iconW = 32,
		iconH = 32,
		triggerText = "5번째 스핀",
		desc = "5번째 스핀마다 황금 스핀이 됩니다. 황금 심볼로 당첨되면 해당 유닛의 희귀도가 한 단계 상승합니다.",
		unlock = function()
			local probabilities = constants and constants.unitGrades and constants.unitGrades.probabilities or {}

			return (tonumber(probabilities.advanced or 0) or 0) > 0 or (tonumber(probabilities.rare or 0) or 0) > 0 or (tonumber(probabilities.legendary or 0) or 0) > 0 or (tonumber(probabilities.prism or 0) or 0) > 0
		end,
	},
}

local STATE = {
	_weightsApplied = false,
	active = {},
	iconCache = {},
	iconDataCache = {},
}

-- True while core effects are suppressed (stone mode or an active tutorial).
local function effectsSuppressed()
	if require("src.game.stone").suppressesCores() then
		return true
	end

	local tutorial = rawget(_G, "Tutorial")

	if not tutorial then
		return false
	end

	if tutorial.isRunning and tutorial.isRunning() then
		return true
	end

	if tutorial.isActive and tutorial.isActive() then
		return true
	end

	return tutorial.isPending and tutorial.isPending() or false
end

-- Iterator factory: yields active instances whose startWave is not after
-- `wave`. Yields nothing at all while effects are suppressed.
local function activeIter(wave)
	local index = 0
	local limit = tonumber(wave or 0) or 0

	return function()
		if effectsSuppressed() then
			return nil
		end

		while index < #STATE.active do
			index = index + 1

			local inst = STATE.active[index]
			local startWave = tonumber(inst and inst.startWave)

			if inst and (not startWave or startWave <= limit) then
				return inst
			end
		end

		return nil
	end
end

-- In-place Fisher-Yates shuffle; returns the table.
local function shuffleInPlace(t)
	for i = #t, 2, -1 do
		local j = love.math.random(1, i)
		t[i], t[j] = t[j], t[i]
	end

	return t
end

-- Drops instances that expired before `wave` and clears per-wave flags of
-- GreedyTail / NutrientLeaf instances from other waves.
local function pruneExpiredForWave(wave)
	if not wave or wave <= 0 then
		return
	end

	local kept = {}

	for _, inst in ipairs(STATE.active) do
		if not inst.expiryWave or wave <= inst.expiryWave then
			if inst.key == "GreedyTail" then
				if inst._greedyTailUsedWave ~= wave then
					inst._greedyTailUsedWave = nil
				end
			elseif inst.key == "NutrientLeaf" and inst._nutrientWaveId ~= wave then
				inst._nutrientWaveId = nil
				inst._nutrientDiscountPending = nil
			end

			table.insert(kept, inst)
		end
	end

	STATE.active = kept
end

-- Deep-copies a value into plain serializable data: functions/userdata and
-- non-finite numbers are dropped, "def" keys and "_ui*" keys are skipped,
-- cycles and nesting deeper than 16 yield nil.
local function copySerializable(value, seen, depth)
	local valueType = type(value)

	if valueType == "nil" or valueType == "boolean" or valueType == "string" then
		return value
	end

	if valueType == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			return nil
		end

		return value
	end

	if valueType ~= "table" or depth > 16 or seen[value] then
		return nil
	end

	seen[value] = true

	local out = {}

	for k, v in pairs(value) do
		if (type(k) == "string" or type(k) == "number") and k ~= "def" and (type(k) ~= "string" or not k:match("^_ui")) then
			local copied = copySerializable(v, seen, depth + 1)

			if copied ~= nil then
				out[k] = copied
			end
		end
	end

	seen[value] = nil

	return out
end

local function shallowCopy(t)
	if not t then
		return nil
	end

	local out = {}

	for k, v in pairs(t) do
		out[k] = v
	end

	return out
end

-- Returns a renormalized copy of `weights` with `sym`'s share raised by
-- `amount` (a share delta); the other symbols are scaled down proportionally.
local function biasWeights(weights, sym, amount)
	if not weights or not sym or not amount or amount <= 0 then
		return weights
	end

	local total = 0

	for _, w in pairs(weights) do
		total = total + (tonumber(w or 0) or 0)
	end

	if total <= 1e-09 then
		return weights
	end

	local normalized = {}

	for k, w in pairs(weights) do
		normalized[k] = (tonumber(w or 0) or 0) / total
	end

	local current = normalized[sym] or 0
	local raised = math.max(0, math.min(1, current + amount))
	local denom = 1 - current

	if denom <= 1e-09 then
		denom = 1
	end

	local scale = (1 - raised) / denom
	local out = {}

	for k, w in pairs(normalized) do
		if k ~= sym then
			out[k] = w * scale
		else
			out[k] = raised
		end
	end

	return out
end

local BASE_SYMBOLS = { S = true, A = true, W = true, H = true, D = true, M = true }

-- Returns a copy of `weights` with `sym` removed (set to 0) and the rest
-- rescaled to the original total.
local function removeSymbolFromWeights(weights, sym)
	if not weights or not BASE_SYMBOLS[sym] then
		return weights
	end

	local total = 0
	local restTotal = 0

	for k, w in pairs(weights) do
		local value = math.max(0, tonumber(w or 0) or 0)
		total = total + value

		if k ~= sym then
			restTotal = restTotal + value
		end
	end

	if total <= 1e-09 or restTotal <= 1e-09 then
		return weights
	end

	local scale = total / restTotal
	local out = {}

	for k, w in pairs(weights) do
		if k == sym then
			out[k] = 0
		else
			out[k] = math.max(0, tonumber(w or 0) or 0) * scale
		end
	end

	return out
end

local MERC_CONTRACT_COST = 200
local X2_BASE_COST = 200

-- Whether a core definition can currently be offered: known id, not locked,
-- sandbox/content unlocks respected, machine fit, and its unlock condition.
local function isCoreAvailable(def, unlocks, ignoreMachineFits)
	if not def then
		return false
	end

	if ALL_IDS[def.id and tostring(def.id) or nil] ~= true then
		return false
	end

	if def.locked == true or def.unlocked == false then
		return false
	end

	local upgrade = package.loaded["src.ui.upgrade"]
	local battlefield = rawget(_G, "battlefield")
	local key = def.key or def.id

	if (not battlefield or not battlefield.sandboxMode) and type(upgrade) == "table" and type(upgrade.isContentUnlocked) == "function" and not upgrade.isContentUnlocked("core", key) then
		return false
	end

	if not ignoreMachineFits and not require("src.game.machines").coreFits(def) then
		return false
	end

	if type(def.unlock) == "function" then
		local ok, result = pcall(def.unlock)

		return ok and result == true
	end

	if type(def.unlock) == "string" then
		return unlocks and unlocks[def.unlock] == true or constants.unlocks and constants.unlocks[def.unlock] == true
	end

	return true
end

local function markOwned(set, inst)
	if not set or not inst then
		return
	end

	local def = inst.def or inst
	local key = inst.key or def.key
	local id = inst.id or def.id

	if key then
		set[key] = true
	end

	if id then
		set[id] = true
	end
end

local function rarityWeightsForWave(wave)
	return WAVE_RARITY_WEIGHTS[math.min(math.max(1, math.floor(tonumber(wave or 1) or 1)), #WAVE_RARITY_WEIGHTS)]
end

local function rollRarity(wave)
	local weights = rarityWeightsForWave(wave)
	local total = 0

	for _, rarity in ipairs(RARITY_ORDER) do
		total = total + math.max(0, tonumber(weights[rarity] or 0) or 0)
	end

	if total <= 0 then
		return "C"
	end

	local roll = love.math.random() * total

	for _, rarity in ipairs(RARITY_ORDER) do
		local w = math.max(0, tonumber(weights[rarity] or 0) or 0)

		if roll < w then
			return rarity
		end

		roll = roll - w
	end

	return "C"
end

local function collectCandidates(rarity, ownedSet, excludedSet, noLegendary, unlocks)
	local candidates = {}

	for _, def in ipairs(DEFS) do
		local key = def.key or def.id
		local id = def.id
		local owned = key and ownedSet[key] or id and ownedSet[id]
		local excluded = key and excludedSet[key] or id and excludedSet[id]
		local rarityOk = def.rarity ~= "L" or not noLegendary

		if (def.rarity or "C") == rarity and rarityOk and key and not owned and not excluded and isCoreAvailable(def, unlocks) then
			table.insert(candidates, def)
		end
	end

	if #candidates > 1 then
		shuffleInPlace(candidates)
	end

	return candidates
end

local function pickFromCandidates(candidates)
	if not candidates[2] then
		return candidates[1]
	end

	local favorites = M.favoriteSet()
	local favoriteCandidates = {}

	for _, def in ipairs(candidates) do
		if favorites[def.key] then
			favoriteCandidates[#favoriteCandidates + 1] = def
		end
	end

	if favoriteCandidates[1] then
		local roll = love.math.random()

		for _, def in ipairs(favoriteCandidates) do
			if roll < M.FAVORITE_SHARE then
				return def
			end

			roll = roll - M.FAVORITE_SHARE
		end
	end

	return candidates[math.min(#candidates, math.floor(love.math.random() * #candidates) + 1)]
end

-- Offers a core of `rarity`, falling back to lower rarities, then to any.
local function offerFromRarity(rarity, ownedSet, excludedSet, noLegendary, unlocks)
	local rank = RARITY_RANK[rarity] or 1

	for r = rank, 1, -1 do
		local candidates = collectCandidates(RARITY_ORDER[r], ownedSet, excludedSet, noLegendary, unlocks)

		if candidates[1] then
			return pickFromCandidates(candidates)
		end
	end

	for r = 1, #RARITY_ORDER do
		local candidates = collectCandidates(RARITY_ORDER[r], ownedSet, excludedSet, noLegendary, unlocks)

		if candidates[1] then
			return pickFromCandidates(candidates)
		end
	end

	return nil
end

local function rollUpgradedRarity(wave)
	local weights = rarityWeightsForWave(wave)
	local total = 0

	for i = 2, #RARITY_ORDER do
		total = total + math.max(0, tonumber(weights[RARITY_ORDER[i]] or 0) or 0)
	end

	if total <= 0 then
		return "U"
	end

	local roll = love.math.random() * total

	for i = 2, #RARITY_ORDER do
		local w = math.max(0, tonumber(weights[RARITY_ORDER[i]] or 0) or 0)

		if roll < w then
			return RARITY_ORDER[i]
		end

		roll = roll - w
	end

	return "U"
end

-- Like offerFromRarity, but only rarities above Common are considered.
local function offerUpgraded(wave, ownedSet, excludedSet, noLegendary, unlocks)
	local startRank = math.max(2, RARITY_RANK[rollUpgradedRarity(wave)] or 2)

	for r = startRank, 2, -1 do
		local candidates = collectCandidates(RARITY_ORDER[r], ownedSet, excludedSet, noLegendary, unlocks)

		if candidates[1] then
			return pickFromCandidates(candidates)
		end
	end

	for r = 2, #RARITY_ORDER do
		local candidates = collectCandidates(RARITY_ORDER[r], ownedSet, excludedSet, noLegendary, unlocks)

		if candidates[1] then
			return pickFromCandidates(candidates)
		end
	end

	return nil
end

local function pulseInstance(inst)
	if not inst then
		return
	end

	inst._uiPulseT0 = love.timer and love.timer.getTime and love.timer.getTime() or 0
	inst._uiPulseDur = 0.6
end

local SYMBOL_LIST = { "W", "A", "S", "M", "H", "D" }
local SYMBOL_SET = { S = true, A = true, W = true, H = true, D = true, M = true }

-- Draws a random fraction in [0, 1): from the given function when one is
-- provided, else from love.math.random / math.random.
local function rng01(rngFn)
	if type(rngFn) == "function" then
		return math.max(0, math.min(0.999999999, tonumber(rngFn()) or 0))
	end

	if love and love.math and love.math.random then
		return love.math.random()
	end

	return math.random()
end

-- Weighted pick of a merc-contract symbol, skipping `excluded` symbols.
local function pickMercSymbol(rngFn, excluded)
	local weights = M.MERC_CONTRACT_SYMBOL_WEIGHTS
	local total = 0

	for _, sym in ipairs(SYMBOL_LIST) do
		if not excluded or not excluded[sym] then
			total = total + math.max(0, tonumber(weights[sym] or 0) or 0)
		end
	end

	if total <= 0 then
		for _, sym in ipairs(SYMBOL_LIST) do
			if not excluded or not excluded[sym] then
				return sym
			end
		end

		return nil
	end

	local roll = rng01(rngFn) * total
	local fallback = nil

	for _, sym in ipairs(SYMBOL_LIST) do
		if not excluded or not excluded[sym] then
			fallback = sym
			roll = roll - math.max(0, tonumber(weights[sym] or 0) or 0)

			if roll < 0 then
				return sym
			end
		end
	end

	return fallback
end

-- Locates the pending merc contract for `wave`; when `symbol` is given it
-- must be among the contract's candidates.
local function findMercContract(wave, instance, symbol)
	local waveNum = tonumber(wave or 0) or 0
	local state = M.getMercContractState(waveNum)
	local inst = state and state.instance
	local pending = inst and inst._mercContractPending

	if not state or not state.available or not pending or pending.waveId ~= waveNum then
		return nil
	end

	if instance and inst ~= instance then
		return nil
	end

	if symbol then
		local found = false

		for _, candidate in ipairs(pending.candidates or {}) do
			if candidate == symbol then
				found = true

				break
			end
		end

		if not found then
			return nil
		end
	end

	return state, inst, pending, waveNum
end

local function coinSackSavedAmount(inst)
	if not inst or inst.key ~= "CoinSack" then
		return 0
	end

	return math.max(0, math.floor(math.max(0, tonumber(inst._coinSackBanked or 0) or 0) + math.max(0, tonumber(inst._coinSackPending or 0) or 0) + 0.5))
end

local function setCoinSackAmountFx(inst, fromAmount, toAmount, kind)
	if not inst then
		return
	end

	inst._coinSackAmountFx = {
		dur = 0.62,
		startT = love.timer and love.timer.getTime and love.timer.getTime() or 0,
		from = math.max(0, math.floor(tonumber(fromAmount or 0) or 0)),
		to = math.max(0, math.floor(tonumber(toAmount or 0) or 0)),
		kind = kind or "save",
	}
end

-- Persistent spin-probability boost granted by cores. In the shipped
-- bytecode the per-core accumulation is absent -- the loop only reads each
-- active core's key -- so this always returns 0 (the 0.8 cap is kept).
local function coreSpinBoost(wave)
	pruneExpiredForWave(wave)

	local total = 0

	for inst in activeIter(wave) do
		local _key = inst.key
	end

	if total > 0.8 then
		total = 0.8
	end

	return total
end

local function clearSpinUiFlags()
	for _, inst in ipairs(STATE.active) do
		inst._uiActiveThisSpin = nil
		inst._uiSustainSpin = nil
	end
end

-- Returns `count` distinct random cells of the 3x3 grid.
local function randomGridCells(count)
	local cells = {}

	for row = 1, 3 do
		for col = 1, 3 do
			table.insert(cells, { row = row, col = col })
		end
	end

	shuffleInPlace(cells)

	local out = {}
	local take = math.max(0, math.min(#cells, math.floor(tonumber(count or 0) or 0)))

	for i = 1, take do
		out[i] = cells[i]
	end

	return out
end

-- Normalizes two cell lists (joker cells and forced-symbol cells): fixes
-- out-of-range or duplicate coordinates by moving the entry to a free cell.
local function normalizeForceCells(jokerCells, forceCells)
	local allCells = randomGridCells(9)
	local used = {}

	local function cellRowCol(cell)
		local col = math.floor(tonumber(cell and cell.col or 0) or 0)
		local row = math.floor(tonumber(cell and cell.row or 0) or 0)

		if row < 1 or row > 3 or col < 1 or col > 3 then
			return nil
		end

		return row, col
	end

	local function place(cell)
		local row, col = cellRowCol(cell)
		local key = row and (tostring(row) .. ":" .. tostring(col)) or nil

		if key and not used[key] then
			used[key] = true
			cell.col = col
			cell.row = row

			return true
		end

		for _, freeCell in ipairs(allCells) do
			local freeKey = tostring(freeCell.row) .. ":" .. tostring(freeCell.col)

			if not used[freeKey] then
				used[freeKey] = true
				cell.col = freeCell.col
				cell.row = freeCell.row

				return true
			end
		end

		return false
	end

	local jokerOut = {}

	for _, cell in ipairs(jokerCells or {}) do
		if place(cell) then
			table.insert(jokerOut, cell)
		end
	end

	local forceOut = {}

	for _, cell in ipairs(forceCells or {}) do
		if cell and cell.symbol and place(cell) then
			table.insert(forceOut, cell)
		end
	end

	return jokerOut, forceOut
end

-- The 8 paylines as {row, col} cell triples.
local LINES = {
	{ { 1, 1 }, { 1, 2 }, { 1, 3 } },
	{ { 2, 1 }, { 2, 2 }, { 2, 3 } },
	{ { 3, 1 }, { 3, 2 }, { 3, 3 } },
	{ { 1, 1 }, { 2, 2 }, { 3, 3 } },
	{ { 1, 3 }, { 2, 2 }, { 3, 1 } },
	{ { 1, 1 }, { 2, 1 }, { 3, 1 } },
	{ { 1, 2 }, { 2, 2 }, { 3, 2 } },
	{ { 1, 3 }, { 2, 3 }, { 3, 3 } },
}

-- The symbol a 3-cell line makes: nil when any cell is empty or a Blank or
-- the non-joker symbols disagree; "Joker" for three jokers.
local function lineSymbol(a, b, c)
	if not a or not b or not c then
		return nil
	end

	if a == "Blank" or b == "Blank" or c == "Blank" then
		return nil
	end

	local symbol = nil
	local jokers = 0

	for _, sym in ipairs({ a, b, c }) do
		if sym == "Joker" or sym == "J" then
			jokers = jokers + 1
		elseif not symbol then
			symbol = sym
		elseif sym ~= symbol then
			return nil
		end
	end

	if jokers == 3 then
		return "Joker"
	end

	return symbol
end

-- Symbols of the winning lines that contain a joker.
local function jokerLineSymbols(result, grid)
	if not result or not result.winningLines or type(result.winningLines) ~= "table" or not grid then
		return {}
	end

	local out = {}

	for _, lineId in ipairs(result.winningLines) do
		local line = LINES[lineId]

		if line then
			local cells = {
				grid[line[1][1]] and grid[line[1][1]][line[1][2]],
				grid[line[2][1]] and grid[line[2][1]][line[2][2]],
				grid[line[3][1]] and grid[line[3][1]][line[3][2]],
			}
			local hasJoker = false

			for _, sym in ipairs(cells) do
				if sym == "Joker" or sym == "J" then
					hasJoker = true

					break
				end
			end

			local symbol = result.symbolsByLine and result.symbolsByLine[lineId] or lineSymbol(cells[1], cells[2], cells[3])

			if hasJoker and symbol then
				table.insert(out, symbol)
			end
		end
	end

	return out
end

-- Picks the symbol an incoming reel cell shows: a joker with probability
-- `jokerChance` (capped at 5%), else weighted by the slot symbol weights.
local function pickIncomingSymbol(jokerChance)
	if math.max(0, math.min(0.05, tonumber(jokerChance or 0) or 0)) > 0 and love.math.random() < jokerChance then
		return "Joker"
	end

	local weights = constants and constants.slot and constants.slot.symbolWeights or {}
	local list = { "W", "A", "S", "M", "H", "D" }
	local total = 0

	for _, sym in ipairs(list) do
		total = total + math.max(0, tonumber(weights[sym] or 0) or 0)
	end

	if total <= 0 then
		return list[love.math.random(1, #list)]
	end

	local roll = love.math.random() * total

	for _, sym in ipairs(list) do
		local w = math.max(0, tonumber(weights[sym] or 0) or 0)

		if roll < w then
			return sym
		end

		roll = roll - w
	end

	return list[#list]
end

-- Builds a reel plan for one column: 3 freshly picked final symbols.
local function makeReelRoll(grid, col, jokerChance)
	local symbols = {}

	for i = 1, 3 do
		symbols[i] = pickIncomingSymbol(jokerChance)
	end

	return {
		col = col,
		targetFinalSymbols = symbols,
	}
end

-- Applies a spin context's forced cells (specific symbols and jokers) to
-- the given reel plans.
local function applyForceCells(reels, ctx)
	if type(reels) ~= "table" then
		return
	end

	local byCol = {}

	for _, reel in ipairs(reels) do
		if reel and reel.col then
			byCol[reel.col] = reel
		end
	end

	local function setCell(row, col, symbol)
		local rowNum = math.floor(tonumber(row or 0) or 0)
		local reel = byCol[math.floor(tonumber(col or 0) or 0)]

		if symbol and rowNum >= 1 and rowNum <= 3 and reel and reel.targetFinalSymbols then
			reel.targetFinalSymbols[rowNum] = symbol
		end
	end

	for _, cell in ipairs(type(ctx and ctx.forceCells) == "table" and ctx.forceCells or {}) do
		setCell(cell and cell.row, cell and cell.col, cell and cell.symbol)
	end

	if type(ctx and ctx.forceJokerCells) == "table" and #ctx.forceJokerCells > 0 then
		for _, cell in ipairs(ctx.forceJokerCells) do
			setCell(cell and cell.row, cell and cell.col, "Joker")
		end
	elseif ctx and ctx.forceJokerCell then
		setCell(ctx.forceJokerCell.row, ctx.forceJokerCell.col, "Joker")
	end
end

-- Evaluates a 3x3 grid: returns the winning line ids, the first winning
-- symbol, and a map of line id -> symbol.
local function evaluateGrid(grid)
	local winningLines = {}
	local firstSymbol = nil
	local symbolsByLine = {}

	if not grid then
		return winningLines, firstSymbol, symbolsByLine
	end

	for lineId, line in ipairs(LINES) do
		local symbol = lineSymbol(grid[line[1][1]] and grid[line[1][1]][line[1][2]], grid[line[2][1]] and grid[line[2][1]][line[2][2]], grid[line[3][1]] and grid[line[3][1]][line[3][2]])

		if symbol then
			table.insert(winningLines, lineId)
			symbolsByLine[lineId] = symbol
			firstSymbol = firstSymbol or symbol
		end
	end

	return winningLines, firstSymbol, symbolsByLine
end

local function copyGrid(grid)
	local out = {}

	for row = 1, 3 do
		out[row] = {}

		for col = 1, 3 do
			out[row][col] = grid and grid[row] and grid[row][col] or nil
		end
	end

	return out
end

local function clearUiFlags(inst)
	inst._uiTrigger = nil
	inst._uiActiveThisSpin = nil
	inst._uiSustainSpin = nil
	inst._uiPulseT0 = nil
	inst._uiPulseDur = nil
end

-- Greedy Tail: re-rolls the middle column (up to 8 attempts to change it)
-- and keeps the better of the original and the re-rolled grid.
local function greedyTailRespin(inst, result, ctx, phase)
	local firstLines, firstSymbol = evaluateGrid(ctx.grid)
	local plan = nil

	for _ = 1, 8 do
		local jokerChance = ctx.jokerChance

		plan = makeReelRoll(ctx.grid, 2, jokerChance)

		applyForceCells({ plan }, ctx)

		local matches = true

		for row = 1, 3 do
			if plan.targetFinalSymbols[row] ~= (ctx.grid[row] and ctx.grid[row][2]) then
				matches = false

				break
			end
		end

		if not matches then
			break
		end
	end

	local newGrid = copyGrid(ctx.grid)

	for row = 1, 3 do
		newGrid[row][2] = plan.targetFinalSymbols[row]
	end

	local secondLines, secondSymbol = evaluateGrid(newGrid)
	local choseSecond = #secondLines >= #firstLines
	local finalGrid = choseSecond and newGrid or ctx.grid
	local finalLines = choseSecond and secondLines or firstLines
	local finalSymbol = choseSecond and secondSymbol or firstSymbol
	local middleSymbols = {}

	for row = 1, 3 do
		middleSymbols[row] = finalGrid[row] and finalGrid[row][2] or nil
	end

	if ctx.deferAnimation == true then
		return {
			key = inst.key,
			inst = inst,
			reels = {
				{
					col = 2,
					targetFinalSymbols = middleSymbols,
				},
			},
			respinPhase = phase,
			firstLineCount = #firstLines,
			secondLineCount = #secondLines,
			choseSecond = choseSecond,
			skipCoreAnimation = phase >= 2,
			allowPostEvaluateChain = phase >= 2,
		}
	end

	if choseSecond then
		for row = 1, 3 do
			ctx.grid[row][2] = middleSymbols[row]
		end
	end

	result.checked = true
	result.won = #finalLines > 0
	result.winningLines = finalLines
	result.symbol = finalSymbol
	result.newWinningLines = nil
	result.visibleWinningLines = nil
	result.highlightActive = false
	result.ht = 0
	result.fxStarted = false
	result._greedyTailApplied = true
	result._greedyTailRespinPhase = phase
	result._greedyTailFirstLineCount = #firstLines
	result._greedyTailSecondLineCount = #secondLines
	result._greedyTailChoseSecond = choseSecond

	return true
end

local function gridSignature(grid)
	local parts = {}

	for row = 1, 3 do
		for col = 1, 3 do
			parts[#parts + 1] = tostring(grid and grid[row] and grid[row][col] or "")
		end
	end

	return table.concat(parts, "|")
end

-- All cells except the center, as {row, col} tables (empty when the grid
-- has no center cell).
local function nonCenterCells(grid)
	if not grid or not grid[2] or not grid[2][2] then
		return {}
	end

	local out = {}

	for row = 1, 3 do
		for col = 1, 3 do
			if (row ~= 2 or col ~= 2) and grid[row] and grid[row][col] then
				out[#out + 1] = {
					row = row,
					col = col,
				}
			end
		end
	end

	return out
end

-- Crooked Fang: remembers the board so a later spin can swap a cell, unless
-- the result was a jackpot or the fang was already used this wave.
local function storeCrookedFangPending(inst, wave, spinKey, grid, result)
	if not inst or inst.key ~= "CrookedFang" then
		return false
	end

	if require("src.game.slot").isJackpotResult(result or {
		checked = true,
	}, nil, grid) then
		inst._crookedFangPending = nil

		return false
	end

	if not M.echo_shell.available(inst, wave, "_crookedFangUsedWave") then
		inst._crookedFangPending = nil

		return false
	end

	local candidates = nonCenterCells(grid)

	if #candidates ~= 8 then
		inst._crookedFangPending = nil

		return false
	end

	inst._crookedFangPending = {
		waveId = wave,
		spinKey = spinKey,
		signature = gridSignature(grid),
		candidates = candidates,
	}

	return true
end

local function isOrdinarySymbol(sym)
	return sym and sym ~= "Blank" and sym ~= "Joker" and sym ~= "J"
end

local function isCopyableSymbol(sym)
	return isOrdinarySymbol(sym)
end

-- Copycap: finds columns whose top and bottom cells match but whose middle
-- cell differs; the middle cell can be replaced by the matching symbol.
local function findCopycapPlan(grid)
	if not grid then
		return nil
	end

	local plans = {}

	for col = 1, 3 do
		local top = grid[1] and grid[1][col]
		local middle = grid[2] and grid[2][col]
		local bottom = grid[3] and grid[3][col]

		if isCopyableSymbol(top) and top == bottom and middle ~= top then
			table.insert(plans, {
				row = 2,
				col = col,
				newSymbol = top,
			})
		end
	end

	if #plans <= 0 then
		return nil
	end

	return plans[love.math.random(1, #plans)]
end

-- Queues extra unit spawns on a spin result (resolved by the caller).
local function queueExtraSpawn(result, sym, noAbsorbEssence, sourceKey, count, extra)
	if not result or not sym then
		return false
	end

	result._coreExtraSpawns = result._coreExtraSpawns or {}

	local entry = {
		consumed = false,
		sym = sym,
		count = math.max(1, math.floor(tonumber(count) or 1)),
		noAbsorbEssence = noAbsorbEssence == true,
		sourceKey = sourceKey,
	}

	for k, v in pairs(extra or {}) do
		entry[k] = v
	end

	table.insert(result._coreExtraSpawns, entry)

	if result._coreExtraSpawnPending ~= true then
		result._coreExtraSpawnPending = true
		result._coreExtraSpawnConsumed = false
		result._coreExtraSpawnSym = sym
		result._coreExtraSpawnNoAbsorbEssence = noAbsorbEssence == true
	end

	return true
end

-- Golden Lever: records the winning line that contains the golden cell so
-- the summoned unit can be upgraded.
local function noteGoldenLeverWin(result, ctx, wave)
	local eligible = require("src.game.slot").isGoldenLeverCellEligible(ctx and ctx.grid, ctx and ctx.goldenCell)

	if (ctx and ctx.isNudgeWin == true) or not eligible then
		result._goldenLeverUpgradeLineId = nil
		result._goldenLeverUpgradeLines = nil
		result._goldenLeverUpgradePaid = nil
		result._goldenLeverUpgradeFallback = nil
		result._goldenLeverCell = nil
		result._goldenLeverMaxGrade = nil
		result._goldenLeverUpgradeConsumed = nil
	end

	if not eligible then
		return false
	end

	for inst in activeIter(wave) do
		if inst.key == "GoldenLever" then
			local firstLine = nil
			local lineSet = nil

			for _, lineId in ipairs(result.winningLines or {}) do
				if M.goldenLeverLineContainsCell(lineId, ctx.goldenCell) then
					firstLine = firstLine or lineId
					lineSet = lineSet or {}
					lineSet[lineId] = true
				end
			end

			if firstLine then
				result._goldenLeverUpgradeLineId = firstLine

				if result._goldenLeverUpgradeConsumed ~= true then
					result._goldenLeverUpgradeLines = lineSet
				end

				result._goldenLeverCell = {
					row = tonumber(ctx.goldenCell.row),
					col = tonumber(ctx.goldenCell.col),
				}
				result._goldenLeverMaxGrade = ctx.goldenMaxGrade or "prism"
				inst._uiTrigger = true
			end

			return result._goldenLeverUpgradeLineId ~= nil
		end
	end

	return false
end

local ROW_LINES = {
	{ { 1, 1 }, { 1, 2 }, { 1, 3 } },
	{ { 2, 1 }, { 2, 2 }, { 2, 3 } },
	{ { 3, 1 }, { 3, 2 }, { 3, 3 } },
}

-- True when some ordinary symbol appears at least `minCount` times on the
-- grid.
local function gridHasSymbolCountAtLeast(grid, minCount)
	if not grid then
		return false
	end

	local need = math.max(1, math.floor(tonumber(minCount or 1) or 1))
	local counts = {}

	for row = 1, 3 do
		for col = 1, 3 do
			local sym = grid[row] and grid[row][col]

			if isOrdinarySymbol(sym) then
				local n = (counts[sym] or 0) + 1

				if need <= n then
					return true
				end

				counts[sym] = n
			end
		end
	end

	return false
end

local function countSymbolInGrid(grid, sym)
	if not grid or not isOrdinarySymbol(sym) then
		return 0
	end

	local count = 0

	for row = 1, 3 do
		for col = 1, 3 do
			if grid[row] and grid[row][col] == sym then
				count = count + 1
			end
		end
	end

	return count
end

-- Finds a symbol tied to the win (the result symbol or a winning line's
-- symbol) that appears at least `minCount` times on the grid.
local function findWinSymbolWithCount(result, grid, minCount)
	if not grid then
		return nil
	end

	local need = math.max(1, math.floor(tonumber(minCount or 1) or 1))
	local candidates = {}
	local seen = {}

	local function addCandidate(sym)
		if isOrdinarySymbol(sym) and not seen[sym] then
			seen[sym] = true
			table.insert(candidates, sym)
		end
	end

	addCandidate(result and result.symbol)

	if result and result.winningLines and type(result.winningLines) == "table" then
		for _, lineId in ipairs(result.winningLines) do
			local line = LINES[lineId]

			if line then
				addCandidate(lineSymbol(grid[line[1][1]] and grid[line[1][1]][line[1][2]], grid[line[2][1]] and grid[line[2][1]][line[2][2]], grid[line[3][1]] and grid[line[3][1]][line[3][2]]))
			end
		end
	end

	for _, sym in ipairs(candidates) do
		if need <= countSymbolInGrid(grid, sym) then
			return sym
		end
	end

	return nil
end

local function countWinningLines(result)
	if not result or not result.winningLines or type(result.winningLines) ~= "table" then
		return 0
	end

	local count = 0

	for _ in ipairs(result.winningLines) do
		count = count + 1
	end

	return count
end

-- Multi-Echo Mirror: a checked win that produced no slot lines but shows
-- 4+ of one symbol grants essence (once per wave).
local function applyMultiEchoMirror(inst, result, ctx, wave, acc)
	if not inst or inst.key ~= "MultiEchoMirror" then
		return acc
	end

	-- The mirror pays out on a spin that did NOT win: no winning lines,
	-- but at least 4 copies of one ordinary symbol on the grid.
	if result and result.checked and result.won == true then
		return acc
	end

	if countWinningLines(result) ~= 0 then
		return acc
	end

	if not gridHasSymbolCountAtLeast(ctx and ctx.grid, 4) then
		return acc
	end

	if not M.echo_shell.available(inst, wave, "_multiEchoUsedWave") then
		return acc
	end

	M.echo_shell.record(inst, wave, "_multiEchoUsedWave")

	inst._uiTrigger = true
	acc = acc or {}
	acc.essence = math.max(tonumber(acc.essence or 0) or 0, 1)

	return acc
end

-- Double Ledger: marks a win for a cascading re-drop, once per spin key.
local function applyDoubleLedger(inst, wave, acc, spinKey, result)
	if not inst then
		return acc
	end

	local key = (spinKey ~= nil and tostring(spinKey) or "wave:" .. tostring(wave))

	if inst._doubleLedgerLastSpinKey == key then
		return acc
	end

	local lineIds = {}
	local seen = {}

	for _, lineId in ipairs(result and result.winningLines or {}) do
		local id = math.floor(tonumber(lineId or 0) or 0)

		if id >= 1 and id <= 8 and not seen[id] then
			seen[id] = true
			table.insert(lineIds, id)
		end
	end

	if #lineIds == 0 then
		return acc
	end

	inst._doubleLedgerLastSpinKey = key
	inst._uiTrigger = true
	inst._uiActiveThisSpin = true
	inst._uiSustainSpin = true
	acc = acc or {}
	acc.doubleLedgerCascade = {
		lineId = lineIds[1],
		lineIds = lineIds,
		spinKey = spinKey,
	}

	return acc
end

local ALL_SYMBOLS_SET = { S = true, A = true, W = true, J = true, Joker = true, H = true, D = true, M = true }


----------------------------------------------------------------------
-- Module API
----------------------------------------------------------------------

function M.areEffectsSuppressed()
	return effectsSuppressed()
end

function M.getIcon(def)
	if not def or not def.icon then
		return nil
	end

	local cached = STATE.iconCache[def.icon]

	if cached ~= nil then
		return cached or nil
	end

	if not love.filesystem.getInfo(def.icon) then
		STATE.iconCache[def.icon] = false

		return nil
	end

	local ok, image = pcall(love.graphics.newImage, def.icon)

	if not ok or not image then
		STATE.iconCache[def.icon] = false

		return nil
	end

	image:setFilter("nearest", "nearest")
	STATE.iconCache[def.icon] = image

	return image
end

function M.getIconData(def)
	if not def or not def.icon then
		return nil
	end

	local cached = STATE.iconDataCache[def.icon]

	if cached ~= nil then
		return cached or nil
	end

	if not love.filesystem.getInfo(def.icon) then
		STATE.iconDataCache[def.icon] = false

		return nil
	end

	local ok, data = pcall(love.image.newImageData, def.icon)

	if not ok or not data then
		STATE.iconDataCache[def.icon] = false

		return nil
	end

	STATE.iconDataCache[def.icon] = data

	return data
end

M.OUTLINE_PAD = 4

function M.getOutlineIcon(def)
	if not def or not def.icon then
		return nil
	end

	STATE.outlineIconCache = STATE.outlineIconCache or {}

	local cached = STATE.outlineIconCache[def.icon]

	if cached ~= nil then
		return cached or nil, M.OUTLINE_PAD
	end

	local data = M.getIconData(def)
	local ok, image = pcall(function()
		local pad = M.OUTLINE_PAD
		local width = data:getWidth()
		local height = data:getHeight()
		local out = love.image.newImageData(width + 2 * pad, height + 2 * pad)

		out:paste(data, pad, pad, 0, 0, width, height)

		local img = love.graphics.newImage(out)

		img:setFilter("nearest", "nearest")

		return img
	end)

	STATE.outlineIconCache[def.icon] = M.getIconData(def) and ok and image or false

	if not data or not ok or not image then
		return nil
	end

	return image, M.OUTLINE_PAD
end

function M.getRarity(def)
	if def and def.rarity and RARITIES[def.rarity] then
		local rarity = RARITIES[def.rarity]

		return rarity.label, rarity.color
	end

	return def and (def.rarity or ""), { 1, 1, 1, 1 }
end

function M.getActive()
	local out = {}

	for i, inst in ipairs(STATE.active) do
		out[i] = inst
	end

	return out
end

function M.exportState()
	local out = {}

	for i, inst in ipairs(STATE.active) do
		local entry = copySerializable(inst, {}, 0) or {}

		if inst.key == "X2" then
			entry._x2Armed = nil
			entry._x2BetPaid = nil
			entry._x2ManualActivation = nil
		end

		if inst.key == "HammerOfFate" then
			entry._hammerFateArmedWave = nil
		end

		if inst.key == "CycleBell" then
			entry._cycleBellArmedWave = nil
		end

		if inst.key == "HotChili" then
			entry._hotChiliArmedWave = nil
		end

		if inst.key == "UpdraftFeather" then
			entry._updraftArmedWave = nil
		end

		entry.id = inst.def and inst.def.id or entry.id
		entry.key = inst.key or inst.def and inst.def.key or entry.key
		out[i] = entry
	end

	return out
end

function M.importState(data)
	M.reset()

	if type(data) ~= "table" then
		return false
	end

	for _, entry in ipairs(data) do
		local def = type(entry) == "table" and M.getById(entry.key or entry.id) or nil

		if def then
			local inst = copySerializable(entry, {}, 0) or {}

			inst.id = nil
			inst.def = def
			inst.key = def.key or def.id
			inst.stacks = math.max(0, math.floor(tonumber(inst.stacks or 0) or 0))
			inst.maxStacks = math.max(1, math.floor(tonumber(inst.maxStacks or 3) or 3))
			inst.startWave = math.max(1, math.floor(tonumber(inst.startWave or 1) or 1))

			if inst.expiryWave == nil then
				inst.expiryWave = math.huge
			end

			if inst.key == "X2" then
				inst._x2Armed = nil
				inst._x2BetPaid = nil
				inst._x2ManualActivation = nil
			end

			if inst.key == "HammerOfFate" then
				inst._hammerFateArmedWave = nil
			end

			if inst.key == "CycleBell" then
				inst._cycleBellArmedWave = nil
			end

			if inst.key == "HotChili" then
				inst._hotChiliArmedWave = nil
			end

			if inst.key == "UpdraftFeather" then
				inst._updraftArmedWave = nil
			end

			table.insert(STATE.active, inst)
		end
	end

	return true
end

-- The highest unit grade that can still appear with the given probabilities
-- (defaults to the global constants).
function M.getGoldenLeverMaxGrade(probabilities)
	local grades = constants and constants.unitGrades or nil
	local probs = probabilities or grades and grades.probabilities or {}
	local order = (grades and grades.order or { "normal", "advanced", "rare", "legendary", "prism" })
	local maxGrade = order[1] or "normal"

	for _, grade in ipairs(order) do
		if (tonumber(probs[grade] or 0) or 0) > 0 then
			maxGrade = grade
		end
	end

	return maxGrade
end

function M.upgradeGoldenLeverGrade(grade, capGrade, steps)
	local grades = constants and constants.unitGrades or nil
	local order = grades and grades.order or { "normal", "advanced", "rare", "legendary", "prism" }
	local gradeIndex = 1
	local capIndex = 1

	for i, g in ipairs(order) do
		if g == grade then
			gradeIndex = i
		end

		if g == capGrade then
			capIndex = i
		end
	end

	if capIndex <= gradeIndex then
		return order[gradeIndex] or grade or "normal"
	end

	return order[math.min(capIndex, gradeIndex + math.max(0, math.floor(tonumber(steps or 1) or 1)))] or grade or "normal"
end

function M.getRuntimeActive(wave)
	local out = {}

	for inst in activeIter(tonumber(wave or 0) or 0) do
		out[#out + 1] = inst
	end

	return out
end

function M.baseSymbolWeights()
	return STATE._weightsApplied and STATE._baseSymbolWeights or constants and constants.slot and constants.slot.symbolWeights or {}
end

-- Projects the effective symbol weights for a wave after Mirage Goblet,
-- Old Crown, Spore Shroom and Ban Stamp adjustments. Returns the projected
-- weights, the unmodified base copy, and the set of changed symbols.
function M.getProjectedSymbolWeights(wave, _reserved)
	local waveNum = tonumber(wave or 0) or 0

	pruneExpiredForWave(waveNum)

	local base = STATE._weightsApplied and STATE._baseSymbolWeights or constants and constants.slot and constants.slot.symbolWeights or {}
	local baseCopy = shallowCopy(base)
	local weights = shallowCopy(baseCopy)
	local changed = {}

	local function applyBias(sym, amount)
		local before = weights and weights[sym]
		local biased = biasWeights(weights, sym, amount)

		if biased then
			weights = shallowCopy(biased)

			if sym then
				changed[sym] = true
			end
		end

		return before ~= (weights and weights[sym])
	end

	for inst in activeIter(waveNum) do
		if inst.key == "MirageGoblet" and (inst._mirageSpins or 0) > 0 and inst._mirageTargetSym then
			applyBias(inst._mirageTargetSym, 0.05)
		end
	end

	for inst in activeIter(waveNum) do
		if inst.key == "OldCrown" and inst._oldCrownTargetSym then
			applyBias(inst._oldCrownTargetSym, 0.05)
		end
	end

	for inst in activeIter(waveNum) do
		if inst.key == "SporeShroom" then
			local sym = M.spore_shroom.kind(inst, waveNum)

			if sym then
				weights = M.spore_shroom.bias(weights, baseCopy, sym, M.getJokerChance(waveNum))
				changed[sym] = true
			end
		end
	end

	for inst in activeIter(waveNum) do
		if inst.key == "BanStamp" and inst._banStampPendingWave == waveNum and inst._banStampPendingSym then
			weights = shallowCopy(removeSymbolFromWeights(weights, inst._banStampPendingSym))
			changed[inst._banStampPendingSym] = true
		end
	end

	return weights, baseCopy, changed
end

function M.getJokerChance(wave)
	pruneExpiredForWave(tonumber(wave or 0) or 0)

	local waveNum = tonumber(wave or 0) or 0
	local chance = 0

	for inst in activeIter(waveNum) do
		if inst.key == "JokerSeed" then
			chance = chance + 0.015
		elseif inst.key == "Wildcard" then
			chance = chance + 0.02
		end
	end

	return math.max(0, math.min(0.05, chance))
end

function M.getX2State(wave)
	pruneExpiredForWave(tonumber(wave or 0) or 0)

	local waveNum = tonumber(wave or 0) or 0

	for inst in activeIter(waveNum) do
		if inst.key == "X2" then
			return {
				available = true,
				armed = inst._x2Armed == true,
				betPaid = inst._x2BetPaid == true,
				extraCost = X2_BASE_COST,
				instance = inst,
			}
		end
	end

	return {
		available = false,
		betPaid = false,
		armed = false,
		extraCost = X2_BASE_COST,
	}
end

function M.setX2Armed(armed, ctx)
	local state = M.getX2State(ctx and ctx.waveId)
	local inst = state and state.instance

	if not inst then
		return false
	end

	inst._x2Armed = armed == true or nil
	inst._x2ManualActivation = armed == true or nil
	inst._x2BetPaid = nil
	inst._uiTrigger = true
	inst._uiPulseT0 = love.timer.getTime()

	return true
end

function M.getX2ExtraCost(wave)
	local state = M.getX2State(wave)
	local inst = state and state.instance

	return state.available and state.armed and inst and inst._x2ManualActivation == true and X2_BASE_COST or 0
end

function M.markX2BetPaid(wave, amount)
	local state = M.getX2State(wave)
	local inst = state and state.instance

	if not state or not state.instance or not state.armed or inst._x2ManualActivation ~= true or tonumber(amount or 0) ~= X2_BASE_COST then
		return false
	end

	inst._x2BetPaid = true

	return true
end

function M.getSpinPriceDiscount(wave, ctx)
	pruneExpiredForWave(tonumber(wave or 0) or 0)

	local waveNum = tonumber(wave or 0) or 0
	local discount = 0

	for inst in activeIter(waveNum) do
		if inst.key == "NutrientLeaf" and (inst._nutrientDiscountPending or 0) > 0 then
			discount = math.max(discount, tonumber(inst._nutrientDiscountPending or 0) or 0)
		end
	end

	return discount
end

function M.getSpinPriceFlatReduction(wave, ctx)
	pruneExpiredForWave(tonumber(wave or 0) or 0)

	local reduction = 0
	local waveNum = tonumber(wave or 0) or 0

	for inst in activeIter(waveNum) do
		if inst.key == "RewindClock" then
			if (inst._rewindCostReductionPending or 0) > 0 then
				reduction = math.max(reduction, tonumber(inst._rewindCostReductionPending or 0) or 0)
			end

			if ctx and ctx.pendingPaidFailure == true then
				reduction = math.max(reduction, 25)
			end
		end
	end

	return reduction
end

M.FAVORITE_SHARE = 0.3

function M.setPickups(pickups)
	M._nextPickups = pickups or {}
end

function M.takePickups(ctx)
	if not ctx then
		return
	end

	local pickups = M._nextPickups

	M._nextPickups = nil

	if not pickups or rawget(_G, "GameEditionMode") == "demo" then
		ctx._pickupCores = nil

		return
	end

	ctx._pickupCores = pickups
end

function M.endPickups(ctx)
	if ctx then
		ctx._pickupCores = nil
	end
end

function M.isPickup(key)
	local ui = rawget(_G, "ui")
	local pickups = ui and ui._pickupCores or {}

	for _, pickupKey in ipairs(pickups) do
		if pickupKey == key then
			return true
		end
	end

	return false
end

function M.favoriteSet()
	local set = {}

	if rawget(_G, "GameEditionMode") == "demo" then
		return set
	end

	local ui = rawget(_G, "ui")
	local pickups = ui and ui._pickupCores or {}

	for _, key in ipairs(pickups) do
		set[key] = true
	end

	return set
end

-- Cores that can be offered as player favorites: available, not the merc
-- contract, and already discovered (when the discovery module is present).
function M.favoriteCandidates()
	local out = {}
	local ok, discovery = pcall(require, "src.game.discovery")

	local function isSeen(def)
		return not ok or not discovery or not discovery.seen or discovery.seen("cores", def.key) or discovery.seen("cores", def.id)
	end

	for _, def in ipairs(DEFS) do
		if def.key and def.unlock ~= "MercContract" and isCoreAvailable(def, nil, true) and isSeen(def) then
			out[#out + 1] = def
		end
	end

	local rank = { R = 3, C = 1, U = 2, L = 4 }

	table.sort(out, function(a, b)
		local rankA = rank[a.rarity or "C"] or 1
		local rankB = rank[b.rarity or "C"] or 1

		if rankA ~= rankB then
			return rankA < rankB
		end

		return (tonumber(a.id) or 0) < (tonumber(b.id) or 0)
	end)

	return out
end

-- Offers up to `count` new cores for a wave. The first pick of an early
-- wave may be an upgraded (above-Common) offer.
function M.offer(count, wave, upgraded, unlocks)
	count = math.max(1, math.floor(tonumber(count or 3) or 3))
	wave = math.max(1, math.floor(tonumber(wave or 1) or 1))

	local owned = {}

	for _, inst in ipairs(STATE.active) do
		markOwned(owned, inst)
	end

	local out = {}
	local excluded = {}
	local gotLegendary = false

	for i = 1, count do
		local candidate = (wave <= (upgraded == true and 1 or math.max(0, math.floor(tonumber(upgraded) or 0))) and i == 1 and offerUpgraded(wave, owned, excluded, gotLegendary, unlocks)) or offerFromRarity(rollRarity(wave), owned, excluded, gotLegendary, unlocks)

		if not candidate then
			break
		end

		out[i] = candidate

		markOwned(excluded, candidate)

		if candidate.rarity == "L" then
			gotLegendary = true
		end
	end

	return out
end

function M.isOwned(def)
	if not def then
		return false
	end

	local key = def.key or def.id
	local id = def.id

	for _, inst in ipairs(STATE.active) do
		local set = {}

		markOwned(set, inst)

		if (key and set[key]) or (id and set[id]) then
			return true
		end
	end

	return false
end

function M.anyOwned(defs)
	if type(defs) ~= "table" then
		return false
	end

	for i = 1, 3 do
		if defs[i] and M.isOwned(defs[i]) then
			return true
		end
	end

	return false
end

-- Adds a core instance for `def`, starting at `wave`.
function M.select(def, wave)
	if not def then
		return
	end

	local startWave = tonumber(wave or 0) or 0
	local duration = tonumber(def.duration or 0) or 0
	local inst = {
		maxStacks = 3,
		stacks = 0,
		def = def,
		key = def.key or def.id,
		startWave = startWave,
		expiryWave = duration > 0 and startWave + duration - 1 or math.huge,
	}

	table.insert(STATE.active, inst)
	require("src.game.run_report").note("core", inst.key)

	local _, color = M.getRarity(def)

	inst._uiSpawnVFX = {
		startT = love.timer and love.timer.getTime and love.timer.getTime() or 0,
		dur = (function()
			local okConfig, config = pcall(require, "src.ui.config")

			if okConfig and config and config._active then
				-- Nothing
			end

			local okUi, ui = pcall(function()
				return _G.ui
			end)

			if okUi and ui and ui.coreEquipped and ui.coreEquipped.fx and ui.coreEquipped.fx.spawn then
				local spawn = ui.coreEquipped.fx.spawn
				local dur = spawn.dur or { 0.6, 0.5, 0.4 }
				local mul = spawn.mul or 1

				return {
					(dur[1] or 0.6) * mul,
					(dur[2] or 0.5) * mul,
					(dur[3] or 0.4) * mul,
				}
			end

			return { 0.6, 0.5, 0.4 }
		end)(),
		tint = {
			color and color[1] or 1,
			color and color[2] or 1,
			color and color[3] or 1,
		},
	}
end

M.MERC_CONTRACT_COST = MERC_CONTRACT_COST
M.MERC_CONTRACT_MAX_USES = 2

function M.mercContractMaxUses()
	local upgrade = package.loaded["src.ui.upgrade"]

	return M.MERC_CONTRACT_MAX_USES + math.max(0, math.floor((type(upgrade) == "table" and type(upgrade.getMercContractExtraUses) == "function" and tonumber(upgrade.getMercContractExtraUses()) or 0)))
end

function M.descValues(key)
	if key == "MercContract" then
		for _, inst in ipairs(STATE.active) do
			if inst.key == "MercContract" then
				return {
					uses = M.getMercContractRemainingUses(inst),
				}
			end
		end

		return {
			uses = M.mercContractMaxUses(),
		}
	end

	return nil
end

M.MERC_CONTRACT_SYMBOL_WEIGHTS = {
	S = 0.21,
	A = 0.21,
	W = 0.21,
	H = 0.16,
	D = 0.05,
	M = 0.16,
}

function M.mercContractEchoOpen(inst, wave)
	if not inst or inst._mercEchoHired then
		return false
	end

	if wave ~= nil then
		local state = M.echo_shell.getState(wave)

		return state ~= nil and state.target == inst
	end

	return M.echo_shell.targetKey() == "MercContract"
end

-- Removes merc contracts that are used up, not pending and not echo-hired.
function M.mercContractRelease()
	for i = #STATE.active, 1, -1 do
		local inst = STATE.active[i]

		if inst and inst.key == "MercContract" and not inst._mercContractPending and M.mercContractMaxUses() <= math.floor(tonumber(inst._mercContractUses or 0) or 0) and not M.mercContractEchoOpen(inst) then
			table.remove(STATE.active, i)
		end
	end
end

function M.getMercContractRemainingUses(inst)
	if not inst or inst.key ~= "MercContract" then
		return nil
	end

	return math.max(0, M.mercContractMaxUses() - math.max(0, math.floor(tonumber(inst._mercContractUses or 0) or 0))) + (M.mercContractEchoOpen(inst) and 1 or 0)
end

-- Small counter shown on the core icon (spins left, uses left, ...).
function M.getIconCounter(inst, wave)
	if not inst then
		return nil
	end

	if inst.key == "MercContract" then
		local remaining = M.getMercContractRemainingUses(inst)

		return remaining > 0 and remaining or nil
	end

	local count, total = nil, nil

	if inst.key == "TornNote" then
		count = inst._tornNoteSpinCount
		total = 6
	elseif inst.key == "GoldenLever" then
		count = inst._goldenLeverSpinCount
		total = 5
	elseif inst.key == "OracleSigil" then
		count = inst._oracleCount
		total = 6
	elseif inst.key == "GreedyTail" then
		local remaining = 3 - math.max(0, math.floor(tonumber(wave) or 0))

		return remaining > 0 and remaining or nil
	elseif inst.key == "ReverseShell" then
		if inst._forceNextWinOnce then
			return 0
		end

		count = inst._rsFails
		total = 3
	elseif inst.key == "Prosperfang" then
		if (inst._prosperNextMul or 1) > 1 then
			return 0
		end

		count = inst._pfWins
		total = 3
	else
		return nil
	end

	return total - math.max(0, math.floor(tonumber(count) or 0)) % total
end

function M.rollMercContractCandidates(rngFn)
	local symbols = { pickMercSymbol(rngFn), pickMercSymbol(rngFn) }
	local excluded = {}

	if symbols[1] and symbols[1] == symbols[2] then
		excluded[symbols[1]] = true
	end

	symbols[3] = pickMercSymbol(rngFn, excluded)

	local candidates = {}
	local usedIds = {}

	for i = 1, 3 do
		local sym = symbols[i]

		if not SYMBOL_SET[sym] then
			return nil
		end

		local option = randomoption.rollForSpawnExcluding(usedIds, rngFn, "normal", nil, false, true)

		if not option or not option.id then
			return nil
		end

		usedIds[tostring(option.id)] = true
		candidates[i] = {
			grade = "normal",
			rank = 1,
			sym = sym,
			randomOption = option,
			randomOptions = { option },
		}
	end

	return candidates
end

function M.getMercContractState(wave)
	pruneExpiredForWave(tonumber(wave or 0) or 0)

	local waveNum = tonumber(wave or 0) or 0

	for inst in activeIter(waveNum) do
		if inst.key == "MercContract" then
			local uses = math.max(0, math.floor(tonumber(inst._mercContractUses or 0) or 0))
			local usedThisWave = (inst._mercContractUsedWave or -1) == waveNum
			local ordinary = not usedThisWave and uses < M.mercContractMaxUses()
			local echo = M.mercContractEchoOpen(inst, waveNum)
			local pending = inst._mercContractPending

			if pending and pending.waveId ~= waveNum then
				inst._mercContractPending = nil
				pending = nil
			end

			return {
				active = true,
				available = ordinary or echo,
				ordinary = ordinary,
				echo = echo,
				used = usedThisWave,
				uses = uses,
				remainingUses = M.getMercContractRemainingUses(inst),
				cost = M.MERC_CONTRACT_COST,
				candidates = pending and pending.candidates or nil,
				instance = inst,
			}
		end
	end

	return nil
end

function M.beginMercContract(wave, rngFn)
	local waveNum = tonumber(wave or 0) or 0
	local state = M.getMercContractState(waveNum)

	if not state or not state.available or not state.instance then
		return nil, false
	end

	local pending = state.instance._mercContractPending

	if pending and pending.waveId == waveNum and pending.candidates then
		return pending.candidates, false
	end

	local candidates = M.rollMercContractCandidates(rngFn)

	if not candidates then
		return nil, false
	end

	state.instance._mercContractPending = {
		waveId = waveNum,
		candidates = candidates,
	}

	return candidates, true
end

function M.canCompleteMercContract(wave, instance, symbol)
	return findMercContract(wave, instance, symbol) ~= nil
end

function M.completeMercContract(wave, instance, symbol)
	local state, inst, pending, waveNum = findMercContract(wave, instance, symbol)

	if not state then
		return false
	end

	if state.ordinary then
		inst._mercContractUses = math.max(0, math.floor(tonumber(inst._mercContractUses or 0) or 0)) + 1
		inst._mercContractUsedWave = waveNum
	else
		inst._mercEchoHired = true
	end

	inst._mercContractPending = nil

	pulseInstance(inst)

	if inst._mercContractUses < M.mercContractMaxUses() or M.mercContractEchoOpen(inst, waveNum) then
		return true
	end

	for i = #STATE.active, 1, -1 do
		if STATE.active[i] == inst then
			table.remove(STATE.active, i)

			return true
		end
	end

	return false
end

function M.getBanStampState(wave)
	pruneExpiredForWave(tonumber(wave or 0) or 0)

	local waveNum = tonumber(wave or 0) or 0

	for inst in activeIter(waveNum) do
		if inst.key == "BanStamp" then
			return {
				active = true,
				available = M.echo_shell.available(inst, waveNum, "_banStampUsedWave", true),
				pendingSymbol = inst._banStampPendingWave == waveNum and inst._banStampPendingSym or nil,
				used = not M.echo_shell.available(inst, waveNum, "_banStampUsedWave", true),
				instance = inst,
			}
		end
	end

	return nil
end

function M.selectBanStampSymbol(sym, ctx)
	if not SYMBOL_SET[sym] then
		return false
	end

	pruneExpiredForWave(tonumber(ctx and ctx.waveId or 0) or 0)

	local waveNum = tonumber(ctx and ctx.waveId or 0) or 0

	if ctx and ctx.grid then
		local grid = ctx.grid
		local found = false

		for row = 1, 3 do
			for col = 1, 3 do
				if grid[row] and grid[row][col] == sym then
					found = true

					break
				end
			end

			if found then
				break
			end
		end

		if not found then
			return false
		end
	end

	for inst in activeIter(waveNum) do
		if inst.key == "BanStamp" and M.echo_shell.available(inst, waveNum, "_banStampUsedWave", true) then
			M.echo_shell.record(inst, waveNum, "_banStampUsedWave", true)

			inst._banStampPendingWave = waveNum
			inst._banStampPendingSym = sym
			inst._banStampSelectedT = love.timer and love.timer.getTime and love.timer.getTime() or 0
			inst._uiTrigger = true

			pulseInstance(inst)

			return true
		end
	end

	return false
end

function M.getOldCrownState(wave)
	pruneExpiredForWave(tonumber(wave or 0) or 0)

	local waveNum = tonumber(wave or 0) or 0

	for inst in activeIter(waveNum) do
		if inst.key == "OldCrown" then
			return {
				available = true,
				active = true,
				selectedSymbol = inst._oldCrownTargetSym,
				instance = inst,
			}
		end
	end

	return nil
end

function M.selectOldCrownSymbol(sym, ctx)
	if not SYMBOL_SET[sym] then
		return false
	end

	pruneExpiredForWave(tonumber(ctx and ctx.waveId or 0) or 0)

	local waveNum = tonumber(ctx and ctx.waveId or 0) or 0

	if ctx and ctx.grid then
		local grid = ctx.grid
		local found = false

		for row = 1, 3 do
			for col = 1, 3 do
				if grid[row] and grid[row][col] == sym then
					found = true

					break
				end
			end

			if found then
				break
			end
		end

		if not found then
			return false
		end
	end

	for inst in activeIter(waveNum) do
		if inst.key == "OldCrown" then
			inst._oldCrownTargetSym = sym
			inst._oldCrownSelectedT = love.timer and love.timer.getTime and love.timer.getTime() or 0
			inst._uiTrigger = true

			pulseInstance(inst)

			return true
		end
	end

	return false
end

function M.getCoinSackSavedAmount(inst)
	return coinSackSavedAmount(inst)
end


function M.onBattleStart(ctx)
	pruneExpiredForWave(tonumber(ctx and ctx.waveId or 0) or 0)

	local waveNum = tonumber(ctx and ctx.waveId or 0) or 0
	local remainingSpins = math.max(0, math.floor(tonumber(ctx and ctx.remainingBaseSpins or 0) or 0))
	local result = nil

	for inst in activeIter(waveNum) do
		if inst.key == "CoinSack" then
			if inst._coinSackPendingWave ~= waveNum then
				local savedBefore = coinSackSavedAmount(inst)

				inst._coinSackPendingWave = waveNum
				inst._coinSackPending = remainingSpins * 20

				if inst._coinSackPending > 0 then
					pulseInstance(inst)
					setCoinSackAmountFx(inst, savedBefore, coinSackSavedAmount(inst), "save")
				end
			end

			result = {
				pending = math.max(0, tonumber(inst._coinSackPending or 0) or 0),
				banked = math.max(0, tonumber(inst._coinSackBanked or 0) or 0),
			}
		end
	end

	M.echo_shell.battleStart(waveNum)
	M.cycle_bell.clearArmed(waveNum)
	M.hot_chili.clearArmed(waveNum)
	M.updraft_feather.clearArmed(waveNum)
	M.jester_candle.closeWave(waveNum)
	M.oracle_hand_mirror.closeWave(waveNum)
	M.blast_cart.closeWave(waveNum)
	M.burstberry.closeWave(waveNum)
	M.gold_tooth.closeWave(waveNum)

	local cashOut = M.chalice_greed.cashOut(waveNum)

	if cashOut > 0 then
		result = result or {}
		result.gold = (tonumber(result.gold) or 0) + cashOut
	end

	return result
end

function M.onBattleEnd(ctx)
	local waveNum = tonumber(ctx and ctx.waveId or 0) or 0

	M.echo_shell.battleEnd(waveNum)
	M.four_leaf_clover.closeWave(waveNum)
	M.jester_candle.closeWave(waveNum)
	M.oracle_hand_mirror.closeWave(waveNum)
	M.blast_cart.closeWave(waveNum)
	M.burstberry.closeWave(waveNum)
	M.gold_tooth.closeWave(waveNum)

	pruneExpiredForWave(waveNum)

	local victory = ctx and ctx.victory == true
	local result = nil

	for inst in activeIter(waveNum) do
		if inst.key == "CoinSack" and inst._coinSackPendingWave == waveNum then
			local pending = math.max(0, tonumber(inst._coinSackPending or 0) or 0)
			local banked = math.max(0, tonumber(inst._coinSackBanked or 0) or 0)
			local savedBefore = coinSackSavedAmount(inst)
			local payout = 0

			if victory then
				local total = banked + pending

				payout = math.floor(total / 300) * 300
				banked = total - payout
				inst._coinSackBanked = banked

				if pending > 0 then
					pulseInstance(inst)
				end
			end

			inst._coinSackPending = nil
			inst._coinSackPendingWave = nil

			if pending > 0 then
				setCoinSackAmountFx(inst, savedBefore, coinSackSavedAmount(inst), victory and (payout > 0 and "payout" or "confirm") or "cancel")
			end

			result = {
				gold = payout,
				confirmed = victory and pending or 0,
				cancelled = victory and 0 or pending,
				banked = banked,
			}
		end
	end

	return result
end

-- Prepares a spin: applies all "at spin start" core effects and returns
-- the spin modifiers table consumed by the slot machine.
function M.prepareSpin(ctx)
	if ctx and ctx.isStoneSpin or require("src.game.stone").suppressesCores() then
		return {}
	end

	pruneExpiredForWave(ctx and tonumber(ctx.waveId or 0) or 0)

	local waveNum = ctx and tonumber(ctx.waveId or 0) or 0
	local baseForceProb = constants and constants.slot and constants.slot.forceWinProb or 0

	if STATE._baseForceProb == nil then
		STATE._baseForceProb = baseForceProb
	end

	for _, inst in ipairs(STATE.active) do
		inst._uiActiveThisSpin = nil
		inst._uiTrigger = nil
		inst._uiSustainSpin = nil
	end

	for inst in activeIter(waveNum) do
		if inst.key == "EntropySpoon" and inst._entropySustainNext then
			inst._uiActiveThisSpin = true
			inst._uiSustainSpin = true
			inst._entropySustainNext = nil
		end
	end

	for inst in activeIter(waveNum) do
		if inst.key == "CrookedFang" then
			inst._crookedFangPending = nil
		end
	end

	local jokerChance = 0
	local jokerCells = {}
	local forceCells = nil
	local goldenCell = nil
	local goldenMaxGrade = M.getGoldenLeverMaxGrade(ctx and ctx.unitGradeProbabilities)

	for inst in activeIter(waveNum) do
		if inst.key == "JokerSeed" then
			jokerChance = jokerChance + 0.015
			inst._uiActiveThisSpin = true
			inst._uiSustainSpin = true
		elseif inst.key == "Wildcard" then
			jokerChance = jokerChance + 0.02
			inst._uiActiveThisSpin = true
			inst._uiSustainSpin = true
		elseif inst.key == "TornNote" then
			inst._tornNoteSpinCount = (tonumber(inst._tornNoteSpinCount or 0) or 0) + 1

			if inst._tornNoteSpinCount % 6 == 0 then
				table.insert(jokerCells, {
					row = love.math.random(1, 3),
					col = love.math.random(1, 3),
				})

				inst._uiActiveThisSpin = true
				inst._uiSustainSpin = true
				inst._uiTrigger = true
			end
		elseif inst.key == "BlackNote" then
			if ctx and ctx.isFirstSpin == true and (inst._blackNoteUsedWave or -1) ~= waveNum then
				inst._blackNoteUsedWave = waveNum

				table.insert(jokerCells, {
					row = love.math.random(1, 3),
					col = love.math.random(1, 3),
				})

				inst._uiActiveThisSpin = true
				inst._uiSustainSpin = true
				inst._uiTrigger = true
			end
		elseif inst.key == "BloodlineSeal" then
			local pendingSym = inst._bloodlinePendingSym

			if pendingSym and inst._bloodlineUsedWave ~= waveNum then
				inst._bloodlinePendingSym = nil
				pendingSym = nil
			end

			if pendingSym then
				forceCells = forceCells or {}

				for _, cell in ipairs(randomGridCells(3)) do
					table.insert(forceCells, {
						row = cell.row,
						col = cell.col,
						symbol = pendingSym,
					})
				end

				inst._bloodlinePendingSym = nil
				inst._uiActiveThisSpin = true
				inst._uiSustainSpin = true
				inst._uiTrigger = true
			end
		elseif inst.key == "GoldenLever" then
			inst._goldenLeverSpinCount = (tonumber(inst._goldenLeverSpinCount or 0) or 0) + 1

			if inst._goldenLeverSpinCount % 5 == 0 then
				goldenCell = {
					revealed = false,
					row = love.math.random(1, 3),
					col = love.math.random(1, 3),
				}
				inst._uiActiveThisSpin = true
				inst._uiSustainSpin = true
			end
		end
	end

	local normalizedJokerCells
	normalizedJokerCells, forceCells = normalizeForceCells(jokerCells, forceCells)

	local firstJokerCell = normalizedJokerCells[1]

	jokerChance = math.max(0, math.min(0.05, jokerChance))

	local boost = coreSpinBoost(waveNum)

	for inst in activeIter(waveNum) do
		if inst.key == "PurusaVerdict" and (inst._purusaUsedWave or -1) ~= waveNum then
			inst._nextWinBoost = math.max(inst._nextWinBoost or 0, 0.15)
			inst._purusaUsedWave = waveNum
			inst._purusaArmJackpot = true
		end
	end

	local boostOneShot = 0

	for inst in activeIter(waveNum) do
		if inst._nextWinBoost and inst._nextWinBoost > 0 then
			inst._uiActiveThisSpin = true
			inst._uiSustainSpin = true
			inst._uiTrigger = true
			boostOneShot = boostOneShot + inst._nextWinBoost
			inst._nextWinBoost = nil
		end
	end

	constants.slot.forceWinProb = math.max(0, math.min(1, baseForceProb + boost + boostOneShot))
	STATE._appliedThisSpin = true

	local forceWinProb = constants.slot.forceWinProb
	local forceExactWinningLines = nil

	for inst in activeIter(waveNum) do
		if inst.key == "Resonoscope" and inst._resonoJackpotNext then
			inst._uiActiveThisSpin = true
			inst._uiSustainSpin = true
			inst._resonoJackpotNext = nil

			if love.math.random() < 0.03 then
				forceExactWinningLines = 5
				inst._uiTrigger = true
			end
		end
	end

	for inst in activeIter(waveNum) do
		if inst.key == "PurusaVerdict" and inst._purusaArmJackpot then
			inst._uiActiveThisSpin = true
			inst._uiSustainSpin = true

			if love.math.random() < 0.004 then
				forceExactWinningLines = 5
				inst._uiTrigger = true
			end

			inst._purusaArmJackpot = nil
		end
	end

	for inst in activeIter(waveNum) do
		if inst.key == "OracleSigil" then
			inst._oracleCount = math.max(0, inst._oracleCount or 0) + 1

			if inst._oracleCount % 6 == 0 then
				inst._uiActiveThisSpin = true
				inst._uiSustainSpin = true

				if love.math.random() < 0.01 then
					forceExactWinningLines = 5
					inst._uiTrigger = true
				end

				inst._oracleCount = 0
			end
		end
	end

	local forceWinOnce = false

	for inst in activeIter(waveNum) do
		if inst.key == "ReverseShell" and inst._forceNextWinOnce then
			inst._uiActiveThisSpin = true
			inst._uiSustainSpin = true
			inst._uiTrigger = true
			forceWinOnce = true
			inst._forceNextWinOnce = nil
		end
	end

	for inst in activeIter(waveNum) do
		if inst.key == "MirageGoblet" and (inst._mirageSpins or 0) > 0 and inst._mirageTargetSym then
			if not STATE._baseSymbolWeights then
				STATE._baseSymbolWeights = shallowCopy(constants.slot.symbolWeights)
			end

			local biased = biasWeights(STATE._baseSymbolWeights, inst._mirageTargetSym, 0.05)

			if biased then
				constants.slot.symbolWeights = shallowCopy(biased)
				STATE._weightsApplied = true
				inst._uiActiveThisSpin = true
				inst._uiSustainSpin = true
				inst._mirageSpins = math.max(0, (inst._mirageSpins or 0) - 1)
			end
		end
	end

	for inst in activeIter(waveNum) do
		if inst.key == "OldCrown" and inst._oldCrownTargetSym then
			if not STATE._baseSymbolWeights then
				STATE._baseSymbolWeights = shallowCopy(constants.slot.symbolWeights)
			end

			local biased = biasWeights(constants.slot.symbolWeights, inst._oldCrownTargetSym, 0.05)

			if biased then
				constants.slot.symbolWeights = shallowCopy(biased)
				STATE._weightsApplied = true
				inst._uiActiveThisSpin = true
				inst._uiSustainSpin = true
			end
		end
	end

	local sporeSymbol = nil

	for inst in activeIter(waveNum) do
		if inst.key == "SporeShroom" and inst._sporePendingSym then
			local sym = M.spore_shroom.kind(inst, waveNum)

			inst._sporePendingWave = nil
			inst._sporePendingSym = nil

			if sym then
				if not STATE._baseSymbolWeights then
					STATE._baseSymbolWeights = shallowCopy(constants.slot.symbolWeights)
				end

				sporeSymbol = sym
				constants.slot.symbolWeights = M.spore_shroom.bias(constants.slot.symbolWeights, STATE._baseSymbolWeights, sporeSymbol, jokerChance)
				STATE._weightsApplied = true
				inst._uiTrigger = true
				inst._uiSustainSpin = true
				inst._uiActiveThisSpin = true
			end
		end
	end

	local bannedSymbol = nil

	for inst in activeIter(waveNum) do
		if inst.key == "BanStamp" and inst._banStampPendingWave == waveNum and inst._banStampPendingSym then
			if not STATE._baseSymbolWeights then
				STATE._baseSymbolWeights = shallowCopy(constants.slot.symbolWeights)
			end

			bannedSymbol = inst._banStampPendingSym
			constants.slot.symbolWeights = shallowCopy(removeSymbolFromWeights(constants.slot.symbolWeights, bannedSymbol))
			STATE._weightsApplied = true
			inst._banStampPendingWave = nil
			inst._banStampPendingSym = nil
			inst._uiActiveThisSpin = true
			inst._uiSustainSpin = true
			inst._uiTrigger = true
		end
	end

	local costStepReduction = 0
	local priceDiscount = 0

	for inst in activeIter(waveNum) do
		if ctx and ctx.isPaidSpin == true and inst.key == "NutrientLeaf" and (inst._nutrientDiscountPending or 0) > 0 then
			priceDiscount = math.max(priceDiscount, tonumber(inst._nutrientDiscountPending or 0) or 0)
			inst._uiActiveThisSpin = true
			inst._uiSustainSpin = true
			inst._uiTrigger = true
			inst._nutrientDiscountPending = nil
		elseif ctx and ctx.isPaidSpin == true and inst.key == "RewindClock" and (inst._rewindCostReductionPending or 0) > 0 then
			inst._uiActiveThisSpin = true
			inst._uiSustainSpin = true
			inst._uiTrigger = true
			inst._rewindCostReductionPending = nil
		end
	end

	local rewardMul = 1

	for inst in activeIter(waveNum) do
		if inst.key == "X2" and inst._x2Armed == true and inst._x2ManualActivation == true and inst._x2BetPaid == true then
			rewardMul = math.max(rewardMul, 2)
			inst._x2Armed = nil
			inst._x2ManualActivation = nil
			inst._x2BetPaid = nil
			inst._uiActiveThisSpin = true
			inst._uiSustainSpin = true
			inst._uiTrigger = true
		end
	end

	local allyStatMul = 1

	for inst in activeIter(waveNum) do
		if inst.key == "Prosperfang" and inst._prosperNextMul and inst._prosperNextMul > 1 then
			allyStatMul = math.max(allyStatMul, inst._prosperNextMul or 1)
			inst._prosperNextMul = nil
			inst._uiActiveThisSpin = true
			inst._uiSustainSpin = true
		end
	end

	return {
		oracleHandMirror = M.oracle_hand_mirror.getState(waveNum) and {
			waveId = waveNum,
			isStoneSpin = ctx and ctx.isStoneSpin == true,
		} or nil,
		jesterCandle = M.jester_candle.getState(waveNum) and {
			waveId = waveNum,
			isStoneSpin = ctx and ctx.isStoneSpin == true,
		} or nil,
		echoShell = M.echo_shell.getState(waveNum) and {
			waveId = waveNum,
			repeatSpin = ctx and ctx.isAutomaticCoreRepeat == true,
			isStoneSpin = ctx and ctx.isStoneSpin == true,
		} or nil,
		goldTooth = M.gold_tooth.getState(waveNum) and {
			waveId = waveNum,
			repeatSpin = ctx and ctx.isAutomaticCoreRepeat == true,
			isStoneSpin = ctx and ctx.isStoneSpin == true,
		} or nil,
		chaliceGreed = M.chalice_greed.getState(waveNum) and {
			waveId = waveNum,
			repeatSpin = ctx and ctx.isAutomaticCoreRepeat == true,
		} or nil,
		hammerFate = M.hammer_fate.isArmed(waveNum),
		hammerFateWaveId = waveNum,
		forceWinProb = forceWinProb,
		boost = boost,
		boostOneShot = boostOneShot,
		rewardMul = rewardMul,
		forceExactWinningLines = forceExactWinningLines,
		allyStatMul = allyStatMul,
		forceWinOnce = forceWinOnce,
		prismConvertChance = 0,
		lockedReels = nil,
		costStepReduction = costStepReduction,
		priceDiscount = priceDiscount,
		jokerChance = jokerChance,
		forceJokerCell = firstJokerCell,
		forceJokerCells = jokerCells,
		forceCells = forceCells,
		sporeSymbol = sporeSymbol,
		bannedSymbol = bannedSymbol,
		goldenCell = goldenCell,
		goldenMaxGrade = goldenMaxGrade,
	}
end

function M.isGreedyTailPending(ctx)
	if math.floor(tonumber(ctx and ctx.spinIndexInWave or 0) or 0) ~= 3 then
		return false
	end

	pruneExpiredForWave(tonumber(ctx and ctx.waveId or 0) or 0)

	local waveNum = tonumber(ctx and ctx.waveId or 0) or 0

	for inst in activeIter(waveNum) do
		if inst.key == "GreedyTail" and (inst._greedyTailUsedWave or -1) ~= waveNum then
			return true
		end
	end

	return false
end

function M.prepareGreedyTailOutcome(result, ctx)
	if ctx and ctx.isStoneSpin or require("src.game.stone").isSpin(result) or require("src.game.stone").suppressesCores() then
		return nil
	end

	if not result or not result.checked or not ctx or not ctx.grid then
		return false
	end

	if result.won == true then
		return false
	end

	if not M.isGreedyTailPending(ctx) then
		return false
	end

	local waveNum = tonumber(ctx.waveId or 0) or 0

	for inst in activeIter(waveNum) do
		if inst.key == "GreedyTail" and (inst._greedyTailUsedWave or -1) ~= waveNum then
			inst._greedyTailUsedWave = waveNum

			clearUiFlags(inst)

			return greedyTailRespin(inst, result, ctx, 1)
		end
	end

	return false
end

function M.prepareGreedyTailRetry(result, ctx, spinIndex)
	if ctx and ctx.isStoneSpin or require("src.game.stone").isSpin(result) or require("src.game.stone").suppressesCores() then
		return nil
	end

	if tonumber(spinIndex or 0) ~= 1 then
		return false
	end

	if not result or not result.checked or result.won == true or not ctx or not ctx.grid then
		return false
	end

	pruneExpiredForWave(tonumber(ctx.waveId or 0) or 0)

	local waveNum = tonumber(ctx.waveId or 0) or 0

	for inst in activeIter(waveNum) do
		if inst.key == "GreedyTail" and inst._greedyTailUsedWave == waveNum then
			return greedyTailRespin(inst, result, ctx, 2)
		end
	end

	return false
end

function M.getCrookedFangState(wave)
	pruneExpiredForWave(tonumber(wave or 0) or 0)

	local waveNum = tonumber(wave or 0) or 0

	for inst in activeIter(waveNum) do
		if inst.key == "CrookedFang" then
			local pending = inst._crookedFangPending

			if pending and pending.waveId == waveNum then
				return {
					available = true,
					active = true,
					candidates = pending.candidates,
					spinKey = pending.spinKey,
					instance = inst,
				}
			end

			return {
				available = false,
				active = true,
				used = not M.echo_shell.available(inst, waveNum, "_crookedFangUsedWave"),
				instance = inst,
			}
		end
	end

	return nil
end

function M.refreshCrookedFangPending(result, ctx)
	if not result or not result.checked or result.won == true then
		return false
	end

	pruneExpiredForWave(tonumber(ctx and ctx.waveId or 0) or 0)

	local waveNum = tonumber(ctx and ctx.waveId or 0) or 0
	local refreshed = false

	for inst in activeIter(waveNum) do
		if inst.key == "CrookedFang" then
			refreshed = storeCrookedFangPending(inst, waveNum, ctx and ctx.spinKey or nil, ctx and ctx.grid, result) or refreshed
		end
	end

	return refreshed
end

function M.followCrookedFangBoard(result, ctx)
	pruneExpiredForWave(tonumber(ctx and ctx.waveId or 0) or 0)

	local waveNum = tonumber(ctx and ctx.waveId or 0) or 0
	local found = false

	for inst in activeIter(waveNum) do
		local pending = inst.key == "CrookedFang" and inst._crookedFangPending or nil

		if pending and pending.waveId == waveNum then
			found = true
		end
	end

	if not found then
		return false
	end

	if result and result.won then
		M.cancelCrookedFangPending(waveNum)

		return false
	end

	return M.refreshCrookedFangPending(result, ctx)
end

function M.beginCrookedFangSwap(row, col, ctx)
	local colNum = math.floor(tonumber(col or 0) or 0)

	if math.floor(tonumber(row or 0) or 0) < 1 or row > 3 or colNum < 1 or colNum > 3 or row == 2 and colNum == 2 then
		return nil
	end

	pruneExpiredForWave(tonumber(ctx and ctx.waveId or 0) or 0)

	local waveNum = tonumber(ctx and ctx.waveId or 0) or 0
	local grid = ctx and ctx.grid

	if require("src.game.slot").isJackpotResult(ctx and ctx.result or {
		checked = true,
	}, nil, grid) then
		M.cancelCrookedFangPending(waveNum)

		return nil
	end

	for inst in activeIter(waveNum) do
		local pending = inst.key == "CrookedFang" and inst._crookedFangPending or nil

		if pending and pending.waveId == waveNum and M.echo_shell.available(inst, waveNum, "_crookedFangUsedWave") and gridSignature(grid) == pending.signature then
			local target = nil

			for _, candidate in ipairs(pending.candidates or {}) do
				if candidate.row == row and candidate.col == colNum then
					target = candidate

					break
				end
			end

			if target then
				M.echo_shell.record(inst, waveNum, "_crookedFangUsedWave")

				inst._crookedFangPending = nil
				inst._uiTrigger = true

				pulseInstance(inst)

				return {
					key = inst.key,
					inst = inst,
					waveId = waveNum,
					spinKey = pending.spinKey,
					row = row,
					col = colNum,
					centerSymbol = grid[2][2],
					targetSymbol = grid[row][colNum],
					signature = pending.signature,
				}
			end
		end
	end

	return nil
end

function M.completeCrookedFangSwap(plan, result, grid)
	if not plan or plan.key ~= "CrookedFang" or not grid or not grid[2] then
		return nil
	end

	if gridSignature(grid) ~= plan.signature then
		return nil
	end

	if require("src.game.slot").isJackpotResult(result or {
		checked = true,
	}, nil, grid) then
		return nil
	end

	local _, _, symbolsByLineBefore = evaluateGrid(grid)
	local row = plan.row
	local col = plan.col

	grid[row][col], grid[2][2] = grid[2][2], grid[row][col]

	local allLines, _, symbolsByLine = evaluateGrid(grid)
	local newLines = {}

	for _, lineId in ipairs(allLines) do
		if symbolsByLineBefore[lineId] ~= symbolsByLine[lineId] then
			newLines[#newLines + 1] = lineId
		end
	end

	local won = #newLines > 0
	local symbol = newLines[1] and symbolsByLine[newLines[1]] or nil

	result = result or {}
	result.checked = true
	result.won = won
	result.winningLines = newLines
	result.newWinningLines = newLines
	result.allWinningLinesAfterNudge = nil
	result.symbol = symbol
	result.symbolsByLine = symbolsByLine
	result._jackpot = require("src.game.slot").isJackpotResult(result, allLines, grid)
	result.awarded = false
	result.fxStarted = false
	result.highlightActive = false
	result.ht = 0
	result.winSeq = nil
	result.visibleWinningLines = nil
	result._crookedFangApplied = true

	return {
		key = plan.key,
		inst = plan.inst,
		result = result,
		won = won,
		allWinningLines = allLines,
		newWinningLines = newLines,
		symbol = symbol,
	}
end

function M.cancelCrookedFangPending(wave, spinKey)
	pruneExpiredForWave(tonumber(wave or 0) or 0)

	local waveNum = tonumber(wave or 0) or 0

	for inst in activeIter(waveNum) do
		local pending = inst.key == "CrookedFang" and inst._crookedFangPending or nil

		if pending and pending.waveId == waveNum and (not spinKey or pending.spinKey == spinKey) then
			inst._crookedFangPending = nil

			return true
		end
	end

	return false
end

function M.isCopycapPlanValid(plan, grid)
	if type(plan) ~= "table" or plan.key ~= "Copycap" or type(grid) ~= "table" then
		return false
	end

	local col = tonumber(plan.col or 0) or 0
	local row = math.floor(tonumber(plan.row or 0) or 0)
	local newSymbol = plan.newSymbol

	if math.floor(col) < 1 or col > 3 or row ~= 2 or not isCopyableSymbol(newSymbol) then
		return false
	end

	return (grid[1] and grid[1][col]) == newSymbol and (grid[3] and grid[3][col]) == newSymbol and (grid[2] and grid[2][col]) ~= newSymbol
end

function M.refreshCopycapPlan(plan, grid, wave)
	if M.isCopycapPlanValid(plan, grid) then
		return plan
	end

	local waveNum = tonumber(wave or 0) or 0
	local inst = type(plan) == "table" and plan.inst or nil

	if inst and inst.key == "Copycap" and inst._copycapUsedWave == waveNum then
		M.echo_shell.refund(inst, waveNum, "_copycapUsedWave")
	end

	local found = findCopycapPlan(grid)

	if not inst or not found then
		return nil
	end

	M.echo_shell.record(inst, waveNum, "_copycapUsedWave")

	return {
		key = "Copycap",
		inst = inst,
		col = found.col,
		row = found.row,
		newSymbol = found.newSymbol,
	}
end

function M.cancelCopycapPlan(plan, wave)
	local waveNum = tonumber(wave or 0) or 0
	local inst = type(plan) == "table" and plan.inst or nil

	if inst and inst.key == "Copycap" and inst._copycapUsedWave == waveNum then
		M.echo_shell.refund(inst, waveNum, "_copycapUsedWave")
	end
end

function M.goldenLeverLineContainsCell(lineId, cell)
	if type(cell) ~= "table" then
		return false
	end

	local row = tonumber(cell.row)
	local col = tonumber(cell.col)

	if not row or not col then
		return false
	end

	local line = LINES[tonumber(lineId)] or {}

	for _, cellPos in ipairs(line) do
		if cellPos[1] == row and cellPos[2] == col then
			return true
		end
	end

	return false
end

function M.goldenLeverClaim(result, lineId, ctx)
	if not result or lineId == nil then
		return nil
	end

	local paid = result._goldenLeverUpgradePaid

	if paid and paid[lineId] then
		return nil
	end

	local slot = require("src.game.slot")
	local mods = ctx and ctx._coreSpinMods

	if ((result._goldenLeverUpgradeLineId == nil and result._goldenLeverUpgradeConsumed ~= true) or result._goldenLeverUpgradeFallback == true) and slot.isGoldenLeverCellEligible(ctx and ctx.grid, mods and mods.goldenCell) and M.goldenLeverLineContainsCell(lineId, mods and mods.goldenCell) then
		result._goldenLeverUpgradeFallback = true
		result._goldenLeverUpgradeLineId = result._goldenLeverUpgradeLineId or lineId
		result._goldenLeverUpgradeLines = result._goldenLeverUpgradeLines or {}
		result._goldenLeverUpgradeLines[lineId] = true
		result._goldenLeverCell = {
			row = tonumber(mods.goldenCell.row),
			col = tonumber(mods.goldenCell.col),
		}
		result._goldenLeverMaxGrade = mods and mods.goldenMaxGrade or "prism"
	end

	local lines = result._goldenLeverUpgradeLines
	local claimable

	if not lines then
		claimable = result._goldenLeverUpgradeLineId == lineId and result._goldenLeverUpgradeConsumed ~= true
	else
		claimable = lines[lineId] == true
	end

	if not claimable then
		return nil
	end

	if not slot.isGoldenLeverCellEligible(ctx and ctx.grid, result._goldenLeverCell) then
		return nil
	end

	result._goldenLeverUpgradeConsumed = true
	paid = paid or {}
	paid[lineId] = true
	result._goldenLeverUpgradePaid = paid

	return result._goldenLeverMaxGrade or mods and mods.goldenMaxGrade or "prism"
end


function M.applyWinPostEvaluate(result, ctx)
	if ctx and ctx.isStoneSpin or require("src.game.stone").isSpin(result) or require("src.game.stone").suppressesCores() then
		return false
	end

	if not result or result.won ~= true or not ctx or not ctx.grid then
		return false
	end

	pruneExpiredForWave(tonumber(ctx.waveId or 0) or 0)

	local waveNum = tonumber(ctx.waveId or 0) or 0

	M.four_leaf_clover.applyWin(result, ctx)

	local noteResult = noteGoldenLeverWin(result, ctx, waveNum)

	if result._coreWinPostEvaluateApplied == true then
		return noteResult
	end

	result._coreWinPostEvaluateApplied = true

	for inst in activeIter(waveNum) do
		if inst.key == "GoldenLever" then
			-- Nothing: handled by noteGoldenLeverWin above.
		elseif inst.key == "EchoLantern" then
			local sym = result.symbol

			if sym then
				if inst._echoLanternLastWinSym == sym then
					queueExtraSpawn(result, sym, false, inst.key)

					inst._uiTrigger = true
				end

				inst._echoLanternLastWinSym = sym
			end
		elseif inst.key == "ResonantAnvil" and M.echo_shell.available(inst, waveNum, "_resonantAnvilUsedWave") then
			local sym = findWinSymbolWithCount(result, ctx.grid, 4)

			if sym then
				queueExtraSpawn(result, sym, true, inst.key)
				M.echo_shell.record(inst, waveNum, "_resonantAnvilUsedWave")

				inst._uiTrigger = true
			end
		elseif inst.key == "Wildcard" then
			local symbols = jokerLineSymbols(result, ctx.grid)

			for _, sym in ipairs(symbols) do
				queueExtraSpawn(result, sym, true, inst.key)
			end

			if #symbols > 0 then
				inst._uiTrigger = true
			end
		end
	end

	return false
end

-- Finds rows where exactly two cells share a symbol: a Lucky Nail can
-- reroll the third cell of such a row.
function M.getLuckyNailCandidates(grid)
	local candidates = {}

	if type(grid) ~= "table" then
		return candidates
	end

	for lineId, line in ipairs(ROW_LINES) do
		local cellsBySymbol = {}

		for _, cellPos in ipairs(line) do
			local row, col = cellPos[1], cellPos[2]
			local sym = grid[row] and grid[row][col] or nil

			if sym and sym ~= "Blank" and sym ~= "Joker" and sym ~= "J" then
				cellsBySymbol[sym] = cellsBySymbol[sym] or {}

				table.insert(cellsBySymbol[sym], {
					row = row,
					col = col,
				})
			end
		end

		for sym, cells in pairs(cellsBySymbol) do
			if #cells == 2 then
				local lockedCols = {
					[cells[1].col] = true,
					[cells[2].col] = true,
				}
				local rerollCell = nil

				for _, cellPos in ipairs(line) do
					if not lockedCols[cellPos[2]] then
						rerollCell = {
							row = cellPos[1],
							col = cellPos[2],
						}

						break
					end
				end

				if rerollCell then
					table.insert(candidates, {
						lineId = lineId,
						symbol = sym,
						cells = line,
						lockedCells = cells,
						rerollCell = rerollCell,
						rerollCol = rerollCell.col,
					})
				end
			end
		end
	end

	table.sort(candidates, function(a, b)
		return (a.lineId or 0) < (b.lineId or 0)
	end)

	return candidates
end

function M.applyPostEvaluate(result, ctx)
	if ctx and ctx.isStoneSpin or require("src.game.stone").isSpin(result) or require("src.game.stone").suppressesCores() then
		return false
	end

	if not result or not result.checked then
		return false
	end

	if not ctx or not ctx.grid then
		return false
	end

	pruneExpiredForWave(tonumber(ctx.waveId or 0) or 0)

	local waveNum = tonumber(ctx.waveId or 0) or 0
	local tailOutcome = M.prepareGreedyTailOutcome(result, ctx)

	if tailOutcome then
		return tailOutcome
	end

	if result.won == true then
		return M.applyWinPostEvaluate(result, ctx)
	end

	for inst in activeIter(waveNum) do
		local isFirstSpin = ctx.isFirstSpin == true or ctx.isFirstSpin == nil and ctx.isFirstPaidSpin == true

		if inst.key == "TwistedBell" and isFirstSpin and (inst._twistedBellUsedWave or -1) ~= waveNum then
			inst._twistedBellUsedWave = waveNum

			clearUiFlags(inst)

			local reels = {
				makeReelRoll(ctx.grid, 1, ctx.jokerChance),
				makeReelRoll(ctx.grid, 2, ctx.jokerChance),
				makeReelRoll(ctx.grid, 3, ctx.jokerChance),
			}

			applyForceCells(reels, ctx)

			if ctx.deferAnimation == true then
				return {
					allowPostEvaluateChain = true,
					key = inst.key,
					inst = inst,
					reels = reels,
				}
			end

			for _, reel in ipairs(reels) do
				local col = reel.col

				for row = 1, 3 do
					ctx.grid[row] = ctx.grid[row] or {}
					ctx.grid[row][col] = reel.targetFinalSymbols[row]
				end
			end

			local lines
			lines, result.symbol = evaluateGrid(ctx.grid)
			result.checked = true
			result.won = #lines > 0
			result.winningLines = lines
			result.newWinningLines = nil
			result.visibleWinningLines = nil
			result.highlightActive = false
			result.ht = 0
			result.fxStarted = false
			result._twistedBellRerolled = true

			return true
		end
	end

	for inst in activeIter(waveNum) do
		if inst.key == "LuckyNail" and ctx.isPlayerSpin ~= false and M.echo_shell.available(inst, waveNum, "_luckyNailUsedWave") then
			local candidates = M.getLuckyNailCandidates(ctx.grid)

			if #candidates > 0 then
				M.echo_shell.record(inst, waveNum, "_luckyNailUsedWave")

				inst._uiTrigger = true

				return {
					key = inst.key,
					inst = inst,
					candidates = candidates,
				}
			end
		end
	end

	for inst in activeIter(waveNum) do
		if inst.key == "Copycap" and M.echo_shell.available(inst, waveNum, "_copycapUsedWave") then
			local plan = findCopycapPlan(ctx.grid)

			if plan then
				M.echo_shell.record(inst, waveNum, "_copycapUsedWave")

				if ctx.deferAnimation == true then
					return {
						key = inst.key,
						inst = inst,
						col = plan.col,
						row = plan.row,
						newSymbol = plan.newSymbol,
					}
				end

				ctx.grid[plan.row] = ctx.grid[plan.row] or {}
				ctx.grid[plan.row][plan.col] = plan.newSymbol

				local lines
				lines, result.symbol = evaluateGrid(ctx.grid)
				result.checked = true
				result.won = #lines > 0
				result.winningLines = lines
				result.newWinningLines = nil
				result.visibleWinningLines = nil
				result.highlightActive = false
				result.ht = 0
				result.fxStarted = false
				result._copycapApplied = true
				inst._uiTrigger = true

				return true
			end
		end
	end

	for inst in activeIter(waveNum) do
		local isFirstSpin = ctx.isFirstSpin == true or ctx.isFirstSpin == nil and ctx.isFirstPaidSpin == true

		if inst.key == "TwinCherries" and isFirstSpin and (inst._twinCherriesUsedWave or -1) ~= waveNum then
			inst._twinCherriesUsedWave = waveNum

			clearUiFlags(inst)

			local firstColumn = {}

			for row = 1, 3 do
				firstColumn[row] = ctx.grid[row] and ctx.grid[row][1] or nil
			end

			if ctx.deferAnimation == true then
				return {
					newWinsOnly = true,
					key = inst.key,
					inst = inst,
					reels = {
						{
							col = 3,
							targetFinalSymbols = firstColumn,
						},
					},
				}
			end

			for row = 1, 3 do
				ctx.grid[row] = ctx.grid[row] or {}
				ctx.grid[row][3] = firstColumn[row]
			end

			local lines
			lines, result.symbol = evaluateGrid(ctx.grid)
			result.checked = true
			result.won = #lines > 0
			result.winningLines = lines
			result.newWinningLines = lines
			result.visibleWinningLines = nil
			result.highlightActive = false
			result.ht = 0
			result.fxStarted = false
			result._twinCherriesApplied = true

			return true
		end
	end

	for inst in activeIter(waveNum) do
		if inst.key == "MagicLamp" and M.echo_shell.available(inst, waveNum, "_magicLampUsedWave") then
			local found = M.magic_lamp.find(ctx.grid, ctx.goldenCell)

			if found then
				M.echo_shell.record(inst, waveNum, "_magicLampUsedWave")

				found.waveId = waveNum
				found.inst = inst
				found.key = inst.key

				return found
			end
		end
	end

	return false
end

function M.prepareFinalOutcome(result, ctx)
	if ctx and ctx.isStoneSpin or require("src.game.stone").isSpin(result) or require("src.game.stone").suppressesCores() then
		return false
	end

	if not result or not result.checked or result.won == true then
		return false
	end

	if result._coreFinalOutcomePrepared then
		return result._coreAutoReroll == true
	end

	result._coreFinalOutcomePrepared = true

	pruneExpiredForWave(tonumber(ctx and ctx.waveId or 0) or 0)

	local waveNum = tonumber(ctx and ctx.waveId or 0) or 0

	for inst in activeIter(waveNum) do
		if inst.key == "EntropySpoon" and love.math.random() < 0.1 then
			result._coreAutoReroll = true
			inst._uiTrigger = true
			inst._entropySustainNext = true

			return true
		end
	end

	return false
end

function M.onNudgeComplete(result, ctx)
	if ctx and ctx.isStoneSpin or require("src.game.stone").isSpin(result) or require("src.game.stone").suppressesCores() then
		return nil
	end

	pruneExpiredForWave(tonumber(ctx and ctx.waveId or 0) or 0)

	local waveNum = tonumber(ctx and ctx.waveId or 0) or 0
	local won = result and result.won == true
	local goldGain = M.greedy_pearl.apply(ctx and ctx.nudgeEvent, ctx)
	local acc = goldGain > 0 and {
		goldGain = goldGain,
	} or nil

	if M.golden_crest.apply(ctx and ctx.nudgeEvent, ctx) then
		acc = acc or {}
		acc.preserveNudge = true
	end

	local isReboundFollowup = ctx and ctx.isReboundAxisFollowup
	local nudgeCol = math.floor(tonumber(ctx and ctx.nudgeCol or 0) or 0)

	if nudgeCol >= 1 and nudgeCol <= 3 then
		for inst in activeIter(waveNum) do
			if inst.key == "ReboundAxis" and (not isReboundFollowup or M.echo_shell.isTarget(inst, waveNum)) and M.echo_shell.available(inst, waveNum, "_reboundAxisUsedWave") then
				M.echo_shell.record(inst, waveNum, "_reboundAxisUsedWave")

				inst._uiTrigger = true
				inst._uiActiveThisSpin = true
				inst._uiSustainSpin = true

				acc = acc or {}
				acc.reboundNudgeCol = nudgeCol

				break
			end
		end
	end

	if won then
		local spinWaveNum = tonumber(ctx and (ctx.spinWaveId or ctx.waveId) or 0) or 0
		local spinKey = ctx and ctx.spinKey or nil

		for inst in activeIter(waveNum) do
			if inst.key == "DoubleLedger" then
				acc = applyDoubleLedger(inst, spinWaveNum, acc, spinKey, result)
			end
		end

		return acc
	end

	for inst in activeIter(waveNum) do
		if inst.key == "SpareBattery" and M.echo_shell.available(inst, waveNum, "_spareBatteryUsedWave") then
			M.echo_shell.record(inst, waveNum, "_spareBatteryUsedWave")

			inst._uiTrigger = true
			inst._uiActiveThisSpin = true
			inst._uiSustainSpin = true

			acc = acc or {}
			acc.key = acc.key or inst.key
			acc.inst = acc.inst or inst
			acc.refundNudge = true

			break
		end
	end

	return acc
end

function M.onAbsorb(ctx)
	local info = ctx and ctx.info or nil

	pruneExpiredForWave(tonumber(ctx and ctx.waveId or 0) or 0)

	local waveNum = tonumber(ctx and ctx.waveId or 0) or 0

	for inst in activeIter(waveNum) do
		if inst.key == "NutrientLeaf" and (inst._nutrientWaveId or -1) ~= waveNum then
			inst._nutrientWaveId = waveNum
			inst._nutrientDiscountPending = math.max(tonumber(inst._nutrientDiscountPending or 0) or 0, 0.5)
			inst._uiTrigger = true
		elseif inst.key == "BloodlineSeal" and (inst._bloodlineUsedWave or -1) ~= waveNum then
			local victimSym = info and info.victim and info.victim.sym

			if victimSym and victimSym ~= "Blank" and victimSym ~= "Joker" and victimSym ~= "J" then
				inst._bloodlineUsedWave = waveNum
				inst._bloodlinePendingSym = victimSym
				inst._uiTrigger = true
			end
		end
	end
end

function M.onVisibleSpinLoss(result, ctx)
	if ctx and ctx.isStoneSpin or require("src.game.stone").isSpin(result) or require("src.game.stone").suppressesCores() then
		return nil
	end

	if not result or not result.checked or result.won == true then
		return nil
	end

	pruneExpiredForWave(tonumber(ctx and ctx.waveId or 0) or 0)

	local waveNum = tonumber(ctx and ctx.waveId or 0) or 0
	local acc = nil

	for inst in activeIter(waveNum) do
		acc = applyMultiEchoMirror(inst, result, ctx, waveNum, acc)

		if inst.key == "ResonoscopeChain" then
			local lineCount = 0

			for _ in ipairs(type(result.winningLines) == "table" and result.winningLines or {}) do
				lineCount = lineCount + 1
			end

			if lineCount == 0 then
				local spinKey = ctx and ctx.spinKey or nil
				local preview = inst._resonoscopeNudgePreview

				if not spinKey or not preview or preview.spinKey ~= spinKey then
					local col = love.math.random(1, 3)

					preview = {
						col = col,
						symbol = M.jester_candle.incoming(col, waveNum) or pickIncomingSymbol(0),
						spinKey = spinKey,
					}
					inst._resonoscopeNudgePreview = preview
					inst._uiTrigger = true
				end

				acc = acc or {}
				acc.nudgePreview = {
					col = preview.col,
					symbol = M.jester_candle.incoming(preview.col, waveNum) or preview.symbol,
				}
			end
		end

		if inst.key == "CrookedFang" then
			storeCrookedFangPending(inst, waveNum, ctx and ctx.spinKey or nil, ctx and ctx.grid, result)
		end
	end

	return acc
end

-- Restores the spin probability / symbol weights that prepareSpin
-- temporarily modified.
function M.finishSpinModifiers()
	if STATE._appliedThisSpin then
		constants.slot.forceWinProb = STATE._baseForceProb ~= nil and STATE._baseForceProb or constants and constants.slot and constants.slot.forceWinProb or 0
		STATE._appliedThisSpin = nil
	end

	if STATE._weightsApplied and STATE._baseSymbolWeights then
		constants.slot.symbolWeights = STATE._baseSymbolWeights
		STATE._weightsApplied = false
	end

	return true
end

function M.onSpinResult(result, ctx)
	if ctx and ctx.isStoneSpin or require("src.game.stone").isSpin(result) or require("src.game.stone").suppressesCores() then
		return nil
	end

	M.finishSpinModifiers()
	pruneExpiredForWave(ctx and tonumber(ctx.waveId or 0) or 0)

	local waveNum = ctx and tonumber(ctx.waveId or 0) or 0
	local won = result and result.checked and result.won == true
	local acc = nil

	for inst in activeIter(waveNum) do
		if inst.key == "Firstflag" then
			local checkWave = ctx and tonumber(ctx.waveId or 0) or 0

			if won then
				-- Nothing: the flag only reacts to losses.
			elseif (inst._firstFailWaveUsed or -1) ~= checkWave then
				inst._nextWinBoost = math.max(inst._nextWinBoost or 0, 0.25)
				inst._firstFailWaveUsed = checkWave
			end
		elseif inst.key == "Rushtrail" then
			if not won then
				inst._rushWins = 0
			else
				inst._rushWins = (inst._rushWins or 0) + 1
				inst._nextWinBoost = math.max(inst._nextWinBoost or 0, 0.06 * math.min(inst._rushWins or 0, 5))
			end
		elseif inst.key == "MultiEchoMirror" then
			acc = applyMultiEchoMirror(inst, result, ctx, waveNum, acc)
		elseif inst.key == "DoubleLedger" then
			if won then
				acc = applyDoubleLedger(inst, waveNum, acc, ctx and ctx.spinKey, result)
			end
		elseif inst.key == "RewindClock" then
			if not won then
				inst._rewindCostReductionPending = 25
			end
		elseif inst.key == "MirageGoblet" then
			local allLinesWin = false

			if result and result.winningLines and type(result.winningLines) == "table" then
				local lineSet = {}

				for _, lineId in ipairs(result.winningLines) do
					lineSet[lineId] = true
				end

				allLinesWin = lineSet[1] and lineSet[2] and lineSet[3] and lineSet[4] and lineSet[5]
			end

			if allLinesWin then
				local sym = result and result.symbol

				if not sym and ctx and ctx.grid and result and result.winningLines and result.winningLines[1] and LINES[result.winningLines[1]] then
					local line = LINES[result.winningLines[1]]

					sym = lineSymbol(ctx.grid[line[1][1]][line[1][2]], ctx.grid[line[2][1]][line[2][2]], ctx.grid[line[3][1]][line[3][2]]) or sym
				end

				if sym then
					inst._mirageTargetSym = sym
					inst._mirageSpins = 3
				end
			end
		elseif inst.key == "Resonoscope" then
			if result and result.winningLines and type(result.winningLines) == "table" and ctx and ctx.grid and (inst._resonoUsedWave or -1) ~= (ctx and tonumber(ctx.waveId or 0) or 0) then
				local counts = {}

				for _, lineId in ipairs(result.winningLines) do
					local line = LINES[lineId]

					if line then
						local sym = lineSymbol(ctx.grid[line[1][1]][line[1][2]], ctx.grid[line[2][1]][line[2][2]], ctx.grid[line[3][1]][line[3][2]])

						if sym then
							counts[sym] = (counts[sym] or 0) + 1
						end
					end
				end

				local anyTriple = false

				for _, count in pairs(counts) do
					if count >= 3 then
						anyTriple = true

						break
					end
				end

				if anyTriple then
					inst._resonoJackpotNext = true
					inst._resonoUsedWave = ctx and tonumber(ctx.waveId or 0) or 0
				end
			end
		elseif inst.key == "Prosperfang" then
			if won then
				inst._pfWins = (inst._pfWins or 0) + 1

				if inst._pfWins >= 3 then
					inst._prosperNextMul = math.max(inst._prosperNextMul or 0, 1.1)
					inst._pfWins = 0
				end
			else
				inst._pfWins = 0
			end
		elseif inst.key == "ReverseShell" then
			if won then
				inst._rsFails = 0
			else
				inst._rsFails = (inst._rsFails or 0) + 1

				if inst._rsFails >= 3 then
					inst._forceNextWinOnce = true
					inst._rsFails = 0
				end
			end
		elseif inst.key == "EntropySpoon" and not won and not result._coreFinalOutcomePrepared and love.math.random() < 0.1 then
			result._coreAutoReroll = true
			inst._uiTrigger = true
			inst._entropySustainNext = true
		end
	end

	clearSpinUiFlags()

	return acc
end

function M.remove(idOrInstance)
	local target = idOrInstance

	if type(idOrInstance) == "table" then
		target = idOrInstance.key or idOrInstance.id
	end

	if type(target) ~= "string" then
		return false
	end

	local paddedTarget = tonumber(target) and string.format("%02d", tonumber(target)) or target

	for i = #STATE.active, 1, -1 do
		local inst = STATE.active[i]
		local instKey = inst and (inst.key or inst.def and (inst.def.key or inst.def.id))
		local defId = inst and inst.def and inst.def.id

		if instKey == target or defId == target or defId == paddedTarget then
			if inst.key == "OldCrown" and STATE._weightsApplied then
				M.finishSpinModifiers()
			end

			inst._oldCrownTargetSym = nil

			M.echo_shell.targetRemoved(inst.key)
			table.remove(STATE.active, i)

			if inst.key == "EchoShell" then
				M.mercContractRelease()
			end

			return true
		end
	end

	return false
end

function M.getIds()
	local ids = {}

	for i, def in ipairs(DEFS) do
		ids[i] = def.id or def.key
	end

	table.sort(ids, function(a, b)
		local aNum, bNum = tonumber(a), tonumber(b)

		if aNum and bNum then
			return aNum < bNum
		end

		return tostring(a) < tostring(b)
	end)

	return ids
end

function M.getById(id)
	if not id then
		return nil
	end

	local key = id

	if tonumber(tostring(id)) then
		key = string.format("%02d", tonumber(key))
	end

	for _, def in ipairs(DEFS) do
		if def.id == key or def.key == key then
			return def
		end
	end

	return nil
end

function M.reset()
	M.finishSpinModifiers()

	STATE.active = {}
	STATE._baseForceProb = nil
	STATE._baseSymbolWeights = nil
	STATE._weightsApplied = false
end


M.magic_lamp = {
	TIMING = {
		anticRows = 0.05,
		antic = 0.1,
		lead = 0.78,
		knockAmp = 0.18,
		knockDur = 0.24,
		slide = 0.1,
	},

	-- Searches for a column slide (up/down) that guarantees at least one
	-- winning line not touching the landing cell. Returns the best plan.
	find = function(grid, goldenCell)
		for row = 1, 3 do
			for col = 1, 3 do
				if not ALL_SYMBOLS_SET[grid and grid[row] and grid[row][col]] then
					return nil
				end
			end
		end

		if #evaluateGrid(grid) > 0 then
			return nil
		end

		local best = nil

		for col = 1, 3 do
			for _, direction in ipairs({ 1, -1 }) do
				local fromRow = direction == 1 and 3 or 1
				local toRow = direction == 1 and 1 or 3
				local isGoldenCell = goldenCell and tonumber(goldenCell.col) == col and tonumber(goldenCell.row) == fromRow

				if grid[fromRow][col] ~= "Joker" and grid[toRow][col] ~= "J" and not isGoldenCell then
					local shifted = copyGrid(grid)

					shifted[toRow][col] = "Blank"

					for row = 1, 3 do
						if row + direction >= 1 and row + direction <= 3 then
							shifted[row + direction][col] = grid[row][col]
						end
					end

					local guaranteedLines = {}

					for _, lineId in ipairs(evaluateGrid(shifted)) do
						local touchesLanding = false

						for _, cellPos in ipairs(LINES[lineId]) do
							if cellPos[1] == toRow and cellPos[2] == col then
								touchesLanding = true

								break
							end
						end

						if not touchesLanding then
							guaranteedLines[#guaranteedLines + 1] = lineId
						end
					end

					if #guaranteedLines > 0 and (not best or best.guaranteedCount < #guaranteedLines) then
						best = {
							col = col,
							direction = direction,
							guaranteedLines = guaranteedLines,
							guaranteedCount = #guaranteedLines,
							sourceGrid = copyGrid(grid),
						}
					end
				end
			end
		end

		return best
	end,

	cancel = function(plan)
		if plan and plan.inst then
			require("src.game.cores").echo_shell.refund(plan.inst, plan.waveId, "_magicLampUsedWave")
		end
	end,
}

M.trickster_cube = {
	getState = function(wave)
		pruneExpiredForWave(tonumber(wave or 0) or 0)

		local waveNum = tonumber(wave or 0) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "TricksterCube" then
				return {
					available = require("src.game.cores").echo_shell.available(inst, waveNum, "_tricksterCubeUsedWave"),
					instance = inst,
				}
			end
		end
	end,

	-- The four 2x2 quadrant regions of a board rectangle.
	regions = function(rect)
		local regions = {}

		if not rect then
			return regions
		end

		for row = 1, 2 do
			for col = 1, 2 do
				regions[#regions + 1] = {
					row = row,
					col = col,
					x = rect.x + (col - 1) * rect.w / 2,
					y = rect.y + (row - 1) * rect.h / 2,
					w = rect.w / 2,
					h = rect.h / 2,
				}
			end
		end

		return regions
	end,

	pick = function(rect, x, y)
		for _, region in ipairs(M.trickster_cube.regions(rect)) do
			if x and y and region.x <= x and x < region.x + region.w and region.y <= y and y < region.y + region.h then
				return region
			end
		end
	end,

	-- Plans a 90-degree rotation of the 2x2 block whose top-left corner
	-- is (row, col): returns the final grid and each cell's source.
	plan = function(grid, row, col)
		col = tonumber(col)

		if not tonumber(row) or not col or row ~= math.floor(row) or col ~= math.floor(col) or row < 1 or row > 2 or col < 1 or col > 2 then
			return nil
		end

		local finalGrid = {}
		local sources = {}

		for r = 1, 3 do
			if type(grid and grid[r]) ~= "table" then
				return nil
			end

			sources[r] = {}
			finalGrid[r] = {}

			for c = 1, 3 do
				if not grid[r][c] then
					return nil
				end

				sources[r][c] = { r, c }
				finalGrid[r][c] = grid[r][c]
			end
		end

		for dr = 0, 1 do
			for dc = 0, 1 do
				local targetRow = row + dc
				local targetCol = col + 1 - dr

				sources[targetRow][targetCol] = { row + dr, col + dc }
				finalGrid[targetRow][targetCol] = grid[row + dr][col + dc]
			end
		end

		return {
			row = row,
			col = col,
			finalGrid = finalGrid,
			sources = sources,
		}
	end,

	winRewards = function(result, ctx)
		if not result or not result.won then
			return nil
		end

		local waveNum = tonumber(ctx and ctx.waveId or 0) or 0
		local acc = nil

		for inst in activeIter(waveNum) do
			if inst.key == "DoubleLedger" then
				acc = applyDoubleLedger(inst, waveNum, acc, ctx and ctx.spinKey, result)
			end
		end

		return acc
	end,

	use = function(board, row, col, wave)
		local state = M.trickster_cube.getState(wave)

		if not state or not state.available or not board or not board.canRotateTricksterCube or not board:canRotateTricksterCube() then
			return nil
		end

		local plan = M.trickster_cube.plan(board.grid, row, col)

		if not plan then
			return nil
		end

		require("src.game.cores").echo_shell.record(state.instance, tonumber(wave or 0) or 0, "_tricksterCubeUsedWave")

		if not board:rotateTricksterCube(row, col) then
			require("src.game.cores").echo_shell.refund(state.instance, tonumber(wave or 0) or 0, "_tricksterCubeUsedWave")

			return nil
		end

		state.instance._uiTrigger = true

		pulseInstance(state.instance)

		return plan
	end,
}

M.four_leaf_clover = {
	getState = function(wave)
		pruneExpiredForWave(tonumber(wave or 0) or 0)

		local waveNum = tonumber(wave or 0) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "FourLeafClover" then
				if inst._cloverWave ~= waveNum then
					local previousIndex = tonumber(inst._cloverIndex)
					local candidates = {}

					for i = 1, 9 do
						if i ~= previousIndex then
							candidates[#candidates + 1] = i
						end
					end

					inst._cloverIndex = candidates[love.math.random(#candidates)]
					inst._cloverClosedWave = nil
					inst._cloverUsedWave = nil
					inst._cloverWave = waveNum
				end

				local index = math.max(1, math.min(9, math.floor(tonumber(inst._cloverIndex) or 1)))
				local available = require("src.game.cores").echo_shell.available(inst, waveNum, "_cloverUsedWave") and inst._cloverClosedWave ~= waveNum

				return {
					instance = inst,
					available = available,
					cell = available and {
						row = math.floor((index - 1) / 3) + 1,
						col = (index - 1) % 3 + 1,
					} or nil,
				}
			end
		end
	end,

	getCell = function(wave)
		local state = M.four_leaf_clover.getState(wave)

		return state and state.cell or nil
	end,

	closeWave = function(wave)
		local state = M.four_leaf_clover.getState(wave)

		if state then
			state.instance._cloverClosedWave = tonumber(wave or 0) or 0
		end
	end,

	applyWin = function(result, ctx)
		if not result or not result.won or not ctx or not ctx.grid then
			return false
		end

		local waveNum = tonumber(ctx.waveId or 0) or 0
		local state = M.four_leaf_clover.getState(waveNum)

		if not state or not state.available then
			return false
		end

		for _, rawLineId in ipairs(result.newWinningLines or result.winningLines or {}) do
			local lineId = tonumber(rawLineId)
			local line = LINES[lineId]

			if line and state.cell and M.four_leaf_clover.containsCell(line, state.cell) then
				local sym = result.symbolsByLine and result.symbolsByLine[lineId]

				if not sym then
					local a, b, c = unpack(line)

					sym = lineSymbol(ctx.grid[a[1]][a[2]], ctx.grid[b[1]][b[2]], ctx.grid[c[1]][c[2]])
				end

				if sym then
					queueExtraSpawn(result, sym, false, "FourLeafClover", 2, {
						ordinaryGradeRoll = true,
						expandedReward = true,
						lineId = lineId,
					})

					result._cloverCell = {
						row = state.cell.row,
						col = state.cell.col,
					}

					require("src.game.cores").echo_shell.record(state.instance, waveNum, "_cloverUsedWave")

					state.instance._uiActiveThisSpin = true
					state.instance._uiTrigger = true

					pulseInstance(state.instance)

					return true
				end
			end
		end

		return false
	end,

	containsCell = function(line, cell)
		for _, cellPos in ipairs(line) do
			if cellPos[1] == cell.row and cellPos[2] == cell.col then
				return true
			end
		end

		return false
	end,
}

M.reverse_axis = {
	isEquipped = function(wave)
		pruneExpiredForWave(tonumber(wave or 0) or 0)

		local waveNum = tonumber(wave or 0) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "ReverseAxis" then
				return true, inst
			end
		end

		return false, nil
	end,

	noteUse = function(wave)
		local equipped, inst = M.reverse_axis.isEquipped(wave)

		if not equipped then
			return false
		end

		inst._uiActiveThisSpin = true
		inst._uiTrigger = true

		pulseInstance(inst)

		return true
	end,
}

M.joker_grin = {
	canOffer = function()
		local grades = constants.unitGrades or {}

		for _, grade in ipairs(grades.order or {}) do
			if grade ~= "normal" and (tonumber((grades.probabilities or {})[grade]) or 0) > 0 then
				return true
			end
		end

		return false
	end,

	-- Returns the (grade, value) pair whose grade ranks later in the
	-- unit-grade order.
	chooseGrade = function(gradeA, valueA, gradeB, valueB)
		local indexA = 1
		local indexB = 1

		for i, grade in ipairs(constants.unitGrades.order or {}) do
			if grade == gradeA then
				indexA = i
			end

			if grade == gradeB then
				indexB = i
			end
		end

		if indexA < indexB then
			return gradeB, valueB
		end

		return gradeA, valueA
	end,

	claim = function(result, lineId, symbol, grid, wave, opts)
		if not result or not result.won or result.stonePack or not grid or not SYMBOL_SET[symbol] or opts and opts.grade then
			return false
		end

		local foundLineId = nil

		for _, rawLineId in ipairs(result.newWinningLines or result.winningLines or {}) do
			local line = LINES[tonumber(rawLineId)] or {}
			local hasJoker = false
			local hasOrdinary = false

			for _, cellPos in ipairs(line) do
				local sym = grid[cellPos[1]] and grid[cellPos[1]][cellPos[2]]

				hasJoker = hasJoker or sym == "Joker" or sym == "J"
				hasOrdinary = hasOrdinary or SYMBOL_SET[sym] == true
			end

			if hasJoker and hasOrdinary then
				foundLineId = tonumber(rawLineId)

				break
			end
		end

		if not foundLineId or foundLineId ~= tonumber(lineId) then
			return false
		end

		pruneExpiredForWave(tonumber(wave or 0) or 0)

		local waveNum = tonumber(wave or 0) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "JokerGrin" then
				if not require("src.game.cores").echo_shell.available(inst, waveNum, "_jokerGrinUsedWave") then
					return false
				end

				require("src.game.cores").echo_shell.record(inst, waveNum, "_jokerGrinUsedWave")

				inst._uiActiveThisSpin = true
				inst._uiTrigger = true

				pulseInstance(inst)

				return true
			end
		end

		return false
	end,

	getInstance = function(wave)
		local waveNum = tonumber(wave or 0) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "JokerGrin" then
				return inst
			end
		end

		return nil
	end,
}

M.gold_tooth = {
	getState = function(wave)
		pruneExpiredForWave(tonumber(wave or 0) or 0)

		local waveNum = tonumber(wave or 0) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "GoldTooth" then
				if inst._goldToothWave ~= waveNum then
					inst._goldToothClosedWave = nil
					inst._goldToothUsedWave = nil
					inst._goldToothWave = waveNum
					inst._goldToothSpin = nil
					inst._goldToothPendingWave = nil
				end

				return {
					instance = inst,
					spin = inst._goldToothSpin,
					pending = inst._goldToothPendingWave == waveNum and inst._goldToothClosedWave ~= waveNum,
				}
			end
		end
	end,

	beginSpin = function(ctx)
		local waveNum = tonumber(ctx and ctx.waveId or 0) or 0
		local state = M.gold_tooth.getState(waveNum)

		if not state or ctx and ctx.isStoneSpin or state.instance._goldToothClosedWave == waveNum then
			return nil
		end

		if ctx and ctx.repeatSpin and state.spin then
			return state.spin.key
		end

		local inst = state.instance

		inst._goldToothSerial = (tonumber(inst._goldToothSerial) or 0) + 1

		local spinKey = tostring(waveNum) .. ":" .. tostring(inst._goldToothSerial)

		inst._goldToothSpin = {
			won = false,
			key = spinKey,
		}

		return spinKey
	end,

	noteWin = function(result, wave, spinKey, amount)
		if not result or not result.checked or not result.won or result.stonePack or #(result.newWinningLines or result.winningLines or {}) <= 0 then
			return false
		end

		local state = M.gold_tooth.getState(wave)

		if not state or not state.spin or state.spin.won or spinKey and spinKey ~= state.spin.key then
			return false
		end

		local waveNum = tonumber(wave or 0) or 0
		local inst = state.instance

		if inst._goldToothClosedWave == waveNum or inst._goldToothUsedWave == waveNum then
			return false
		end

		inst._goldToothUsedWave = waveNum
		state.spin.won = true

		if (tonumber(amount) or 0) > 0 then
			inst._goldToothPendingWave = waveNum
			inst._uiActiveThisSpin = true
			inst._uiTrigger = true

			pulseInstance(inst)
		end

		return true
	end,

	hasPending = function(wave, amount)
		local state = M.gold_tooth.getState(wave)

		if state and amount ~= nil and (tonumber(amount) or 0) <= 0 then
			state.instance._goldToothPendingWave = nil

			return false
		end

		return state and state.pending or false
	end,

	consume = function(wave, amount)
		if not M.gold_tooth.hasPending(wave, amount) then
			return false
		end

		local state = M.gold_tooth.getState(wave)

		state.instance._goldToothPendingWave = nil

		pulseInstance(state.instance)

		return true
	end,

	closeWave = function(wave)
		local state = M.gold_tooth.getState(wave)

		if state then
			state.instance._goldToothSpin = nil
			state.instance._goldToothPendingWave = nil
			state.instance._goldToothClosedWave = tonumber(wave or 0) or 0
		end
	end,
}

M.chalice_greed = {
	getState = function(wave)
		pruneExpiredForWave(tonumber(wave or 0) or 0)

		local waveNum = tonumber(wave or 0) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "ChaliceGreed" then
				if inst._chaliceGreedWave ~= waveNum then
					inst._chaliceGreedBank = 0
					inst._chaliceGreedWave = waveNum
					inst._chaliceGreedCashedWave = nil
					inst._chaliceGreedSpin = nil
					inst._uiChaliceAmountFx = nil
				end

				inst._chaliceGreedBank = math.max(0, math.min(300, math.floor(tonumber(inst._chaliceGreedBank) or 0)))

				local spin = inst._chaliceGreedSpin

				return {
					instance = inst,
					amount = spin and spin.checked and not spin.won and 0 or inst._chaliceGreedBank,
					spin = spin,
					cashedOut = inst._chaliceGreedCashedWave == waveNum,
				}
			end
		end
	end,

	animateAmount = function(inst, fromAmount, toAmount, kind)
		if fromAmount == toAmount then
			return
		end

		inst._uiChaliceAmountFx = require("src.ui.effects").savings_amount.begin(fromAmount, toAmount, love.timer.getTime(), kind, inst._uiChaliceAmountFx)
	end,

	getSavedAmount = function(inst, wave)
		local state = M.chalice_greed.getState(wave)

		return state and state.instance == inst and state.amount or 0
	end,

	finishSpin = function(wave)
		local state = M.chalice_greed.getState(wave)

		if not state then
			return false
		end

		if state.spin and not state.spin.won then
			state.instance._chaliceGreedBank = 0
		end

		state.instance._chaliceGreedSpin = nil

		return true
	end,

	beginSpin = function(ctx)
		local waveNum = tonumber(ctx and ctx.waveId or 0) or 0
		local state = M.chalice_greed.getState(waveNum)

		if not state or state.cashedOut then
			return nil
		end

		if ctx and ctx.repeatSpin and state.spin then
			return state.spin.key
		end

		M.chalice_greed.finishSpin(waveNum)

		local inst = state.instance

		inst._chaliceGreedSerial = (tonumber(inst._chaliceGreedSerial) or 0) + 1

		local spinKey = tostring(waveNum) .. ":" .. tostring(inst._chaliceGreedSerial)

		inst._chaliceGreedSpin = {
			checked = false,
			won = false,
			key = spinKey,
		}

		return spinKey
	end,

	noteWin = function(result, wave, spinKey)
		if not result or not result.checked or not result.won or #(result.newWinningLines or result.winningLines or {}) <= 0 then
			return false
		end

		local state = M.chalice_greed.getState(wave)

		if not state or state.cashedOut or not state.spin or state.spin.won or spinKey and spinKey ~= state.spin.key then
			return false
		end

		state.spin.won = true
		state.spin.checked = true
		state.instance._chaliceGreedBank = math.min(300, state.instance._chaliceGreedBank + 100)

		M.chalice_greed.animateAmount(state.instance, state.amount, state.instance._chaliceGreedBank, "save")

		state.instance._uiActiveThisSpin = true
		state.instance._uiTrigger = true

		return true
	end,

	noteOutcome = function(result, wave, spinKey)
		if not result or not result.checked then
			return false
		end

		if result.won and #(result.newWinningLines or result.winningLines or {}) > 0 then
			return M.chalice_greed.noteWin(result, wave, spinKey)
		end

		local state = M.chalice_greed.getState(wave)

		if not state or state.cashedOut or not state.spin or spinKey and spinKey ~= state.spin.key then
			return false
		end

		state.spin.checked = true

		M.chalice_greed.animateAmount(state.instance, state.amount, M.chalice_greed.getState(wave).amount, "cancel")

		return true
	end,

	cashOut = function(wave)
		local state = M.chalice_greed.getState(wave)

		if not state or state.cashedOut then
			return 0
		end

		M.chalice_greed.finishSpin(wave)

		local inst = state.instance
		local amount = inst._chaliceGreedBank

		inst._chaliceGreedCashedWave = tonumber(wave or 0) or 0
		inst._chaliceGreedBank = 0

		M.chalice_greed.animateAmount(inst, state.amount, 0, "payout")

		return amount
	end,
}

M.witch_torch = {
	getState = function(wave)
		pruneExpiredForWave(tonumber(wave or 0) or 0)

		local waveNum = tonumber(wave or 0) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "WitchTorch" then
				return {
					instance = inst,
					available = (inst._witchTorchUsedWave or -1) ~= waveNum,
				}
			end
		end
	end,

	queue = function(board, cell, wave)
		local state = M.witch_torch.getState(wave)

		if not state or not state.available or not board or not board.queueWitchTorchReroll or not board:queueWitchTorchReroll(cell, wave) then
			return false
		end

		state.instance._witchTorchUsedWave = tonumber(wave or 0) or 0
		state.instance._uiTrigger = true
		state.instance._uiActiveThisSpin = true
		state.instance._uiSustainSpin = true

		return true
	end,

	pulse = function(wave)
		local state = M.witch_torch.getState(wave)

		if state then
			pulseInstance(state.instance)
		end
	end,
}

M.hammer_fate = {
	REEL = {
		accelTime = 0.12,
		vmax = 8,
		stopSfxVolumeMul = 1.25,
		stopSfxPitch = 1.2,
		impactAmp = 0.34,
		impactDur = 0.24,
		settleTime = 0.11,
	},

	onReelImpact = function(a, b)
		local timing = require("src.game.stone").SPIN_TIMING

		if timing and timing.onImpact then
			timing.onImpact(a, b)
		end
	end,

	getState = function(wave)
		pruneExpiredForWave(tonumber(wave or 0) or 0)

		local waveNum = tonumber(wave or 0) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "HammerOfFate" then
				if inst._hammerFateArmedWave ~= waveNum then
					inst._hammerFateArmedWave = nil
				end

				return {
					instance = inst,
					available = require("src.game.cores").echo_shell.available(inst, waveNum, "_hammerFateUsedWave", true),
					armed = inst._hammerFateArmedWave == waveNum,
				}
			end
		end
	end,

	isArmed = function(wave)
		local state = M.hammer_fate.getState(wave)

		return state and state.available and state.armed or false
	end,

	setArmed = function(armed, wave)
		local state = M.hammer_fate.getState(wave)

		if not state or not state.available then
			return false
		end

		state.instance._hammerFateArmedWave = armed and (tonumber(wave or 0) or 0) or nil

		pulseInstance(state.instance)

		return true
	end,

	consume = function(wave)
		local state = M.hammer_fate.getState(wave)

		if not state or not state.available or not state.armed then
			return false
		end

		if not require("src.game.cores").echo_shell.available(state.instance, tonumber(wave or 0) or 0, "_hammerFateUsedWave") then
			return false
		end

		require("src.game.cores").echo_shell.record(state.instance, tonumber(wave or 0) or 0, "_hammerFateUsedWave")

		state.instance._hammerFateArmedWave = nil
		state.instance._uiTrigger = true
		state.instance._uiActiveThisSpin = true

		return true
	end,
}


-- Echo Shell lets one common/uncommon/rare core per wave be reused:
-- usage of the shell's current target is tracked per wave through the
-- target's own "used wave" field (see FIELDS).
M.echo_shell = {
	FIELDS = {
		MultiEchoMirror = "_multiEchoUsedWave",
		CrookedFang = "_crookedFangUsedWave",
		FourLeafClover = "_cloverUsedWave",
		BanStamp = "_banStampUsedWave",
		SpareBattery = "_spareBatteryUsedWave",
		HammerOfFate = "_hammerFateUsedWave",
		ReboundAxis = "_reboundAxisUsedWave",
		ResonantAnvil = "_resonantAnvilUsedWave",
		CycleBell = "_cycleBellUsedWave",
		TricksterCube = "_tricksterCubeUsedWave",
		LuckyNail = "_luckyNailUsedWave",
		Copycap = "_copycapUsedWave",
		JokerGrin = "_jokerGrinUsedWave",
		MagicLamp = "_magicLampUsedWave",
		MercContract = "_mercContractUsedWave",
	},

	isEligible = function(instOrDef)
		local def = instOrDef and (instOrDef.def or instOrDef)

		return def and M.echo_shell.FIELDS[def.key] ~= nil and (def.rarity == "C" or def.rarity == "U" or def.rarity == "R") and require("src.game.machines").coreFits(def) or false
	end,

	targets = function(wave)
		local out = {}

		for _, inst in ipairs(M.getActive()) do
			if M.echo_shell.isEligible(inst) and (wave == nil or not inst.startWave or inst.startWave <= wave) then
				out[#out + 1] = inst
			end
		end

		return out
	end,

	canOffer = function()
		return #M.echo_shell.targets() > 0
	end,

	getState = function(wave)
		pruneExpiredForWave(tonumber(wave) or 0)

		local waveNum = tonumber(wave) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "EchoShell" then
				if inst._echoWave ~= waveNum then
					inst._echoRoot = 0
					inst._echoWave = waveNum
					inst._echoAssistRoot = nil
					inst._echoStone = nil
					inst._echoEndedWave = nil
					inst._echoBattleWave = nil
				end

				local target = nil

				for _, candidate in ipairs(M.echo_shell.targets(waveNum)) do
					if candidate.key == inst._echoTarget then
						target = candidate

						break
					end
				end

				if not target then
					inst._echoTarget = nil
				end

				return {
					instance = inst,
					target = target,
					targetKey = target and target.key,
					canChange = inst._echoRoot == 0 and inst._echoBattleWave ~= waveNum or inst._echoEndedWave == waveNum,
					root = inst._echoRoot,
				}
			end
		end
	end,

	selectTarget = function(targetKey, wave, opts)
		local state = M.echo_shell.getState(wave)

		if not state or not state.canChange or opts and (opts.blocked or (tonumber(opts.waveSpins) or 0) > 0) then
			return false
		end

		for _, candidate in ipairs(M.echo_shell.targets(tonumber(wave) or 0)) do
			if candidate.key == targetKey then
				state.instance._echoTarget = targetKey

				M.mercContractRelease()

				return true
			end
		end

		return false
	end,

	-- Uses of the target within the wave, derived from its used-wave
	-- field; capped at 2.
	usage = function(inst, wave, field)
		if inst._echoUsesWave ~= wave then
			inst._echoUsesWave = wave
			inst._echoUses = inst[field] == wave and 1 or 0
			inst._echoUseRoot = nil
		end

		return math.max(0, math.min(2, tonumber(inst._echoUses) or 0))
	end,

	SAME_BOARD = {
		CycleBell = true,
		ReboundAxis = true,
	},

	isTarget = function(inst, wave)
		local state = M.echo_shell.getState(tonumber(wave) or 0)

		return state and inst ~= nil and state.target == inst or false
	end,

	available = function(inst, wave, field, extra)
		local waveNum = tonumber(wave) or 0
		local state = M.echo_shell.getState(waveNum)

		if not state or state.target ~= inst then
			return inst[field] ~= waveNum
		end

		local uses = M.echo_shell.usage(inst, waveNum, field)

		return uses < 2 and (uses == 0 or (extra or not state.instance._echoStone) and (M.echo_shell.SAME_BOARD[inst.key] == true or inst._echoUseRoot ~= math.max(1, state.root + (extra and 1 or 0))))
	end,

	record = function(inst, wave, field, extra)
		local waveNum = tonumber(wave) or 0
		local state = M.echo_shell.getState(waveNum)

		if state and state.target == inst then
			local uses = M.echo_shell.usage(inst, waveNum, field)

			inst._echoReceipt = {
				field = field,
				wave = waveNum,
				used = uses,
				root = inst._echoUseRoot,
				previous = inst[field],
			}
			inst._echoUseRoot = math.max(1, state.root + (extra and 1 or 0))
			inst._echoUses = uses + 1

			if inst.key == "LuckyNail" or inst.key == "CrookedFang" then
				state.instance._echoAssistRoot = inst._echoUseRoot
			end
		end

		inst[field] = waveNum
	end,

	refund = function(inst, wave, field)
		if not inst or inst[field] ~= wave then
			return
		end

		local receipt = inst._echoReceipt

		if receipt and receipt.wave == wave and receipt.field == field then
			inst[field] = receipt.previous
			inst._echoUseRoot = receipt.root
			inst._echoUses = receipt.used
			inst._echoReceipt = nil
		else
			inst[field] = nil
		end
	end,

	beginSpin = function(ctx)
		local waveNum = tonumber(ctx and ctx.waveId) or 0
		local state = M.echo_shell.getState(waveNum)

		if not state then
			return
		end

		local shellInst = state.instance

		shellInst._echoStone = ctx and ctx.isStoneSpin == true

		if shellInst._echoStone or ctx and ctx.repeatSpin then
			return
		end

		shellInst._echoRoot = shellInst._echoRoot + 1
		shellInst._echoEndedWave = nil

		local target = state.target

		if target and target.key == "FourLeafClover" and target._cloverUsedWave == waveNum and M.echo_shell.available(target, waveNum, "_cloverUsedWave") and target._cloverClosedWave ~= waveNum and target._echoCloverBloomWave ~= waveNum then
			local candidates = {}

			for i = 1, 9 do
				if i ~= target._cloverIndex then
					candidates[#candidates + 1] = i
				end
			end

			target._cloverIndex = candidates[love.math.random(#candidates)]
			target._echoCloverBloomWave = waveNum
		end
	end,

	assistLocked = function(wave)
		local state = M.echo_shell.getState(wave)

		return state and state.instance._echoAssistRoot == math.max(1, state.root) or false
	end,

	targetKey = function()
		for _, inst in ipairs(M.getActive()) do
			if inst.key == "EchoShell" then
				for _, candidate in ipairs(M.echo_shell.targets()) do
					if candidate.key == inst._echoTarget then
						return candidate.key
					end
				end

				return nil
			end
		end

		return nil
	end,

	counter = function(inst, wave)
		local waveNum = tonumber(wave) or 0
		local state = M.echo_shell.getState(waveNum)

		if not state or state.target ~= inst then
			return nil
		end

		if inst.key == "MercContract" then
			local mercState = M.getMercContractState(waveNum)

			if not mercState or mercState.instance ~= inst or not mercState.echo then
				return nil
			end

			return tostring(mercState.ordinary and 2 or 1) .. "/2"
		end

		return tostring(2 - M.echo_shell.usage(inst, waveNum, M.echo_shell.FIELDS[inst.key])) .. "/2"
	end,

	battleStart = function(wave)
		local state = M.echo_shell.getState(wave)

		if state then
			state.instance._echoBattleWave = tonumber(wave) or 0
		end
	end,

	battleEnd = function(wave)
		local state = M.echo_shell.getState(wave)

		if state then
			state.instance._echoEndedWave = tonumber(wave) or 0
		end
	end,

	targetRemoved = function(key)
		for _, inst in ipairs(M.getActive()) do
			if inst.key == "EchoShell" and inst._echoTarget == key then
				inst._echoTarget = nil
			end
		end
	end,
}

M.cycle_bell = {
	getState = function(wave)
		if require("src.game.machines").assist() ~= "nudge" then
			return nil
		end

		pruneExpiredForWave(tonumber(wave) or 0)

		local waveNum = tonumber(wave) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "CycleBell" then
				if inst._cycleBellArmedWave ~= waveNum then
					inst._cycleBellArmedWave = nil
				end

				return {
					instance = inst,
					available = M.echo_shell.available(inst, waveNum, "_cycleBellUsedWave"),
					armed = inst._cycleBellArmedWave == waveNum,
				}
			end
		end
	end,

	isArmed = function(wave)
		local state = M.cycle_bell.getState(wave)

		return state and state.available and state.armed or false
	end,

	setArmed = function(armed, wave)
		local state = M.cycle_bell.getState(wave)

		if not state or not state.available then
			return false
		end

		state.instance._cycleBellArmedWave = armed and (tonumber(wave) or 0) or nil

		return true
	end,

	consume = function(wave)
		local state = M.cycle_bell.getState(wave)

		if not state or not state.available or not state.armed then
			return false
		end

		M.echo_shell.record(state.instance, tonumber(wave) or 0, "_cycleBellUsedWave")

		state.instance._cycleBellArmedWave = nil
		state.instance._uiActiveThisSpin = true
		state.instance._uiTrigger = true

		pulseInstance(state.instance)

		return true
	end,

	clearArmed = function(wave)
		local state = M.cycle_bell.getState(wave)

		if state then
			state.instance._cycleBellArmedWave = nil
		end
	end,
}

M.greedy_pearl = {
	getState = function(wave)
		if require("src.game.machines").assist() ~= "nudge" then
			return nil
		end

		pruneExpiredForWave(tonumber(wave) or 0)

		local waveNum = tonumber(wave) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "GreedyPearl" then
				if inst._pearlWave ~= waveNum then
					inst._pearlSeen = {}
					inst._pearlGold = 0
					inst._pearlWave = waveNum
				end

				return {
					instance = inst,
					gold = math.max(0, math.min(100, tonumber(inst._pearlGold) or 0)),
				}
			end
		end
	end,

	-- Converts each newly seen outgoing nudge token into gold (up to
	-- 50 per token, 100 total per wave).
	apply = function(event, ctx)
		if type(event) ~= "table" or event.kind ~= "nudge" or event.cycle or event.cyclic then
			return 0
		end

		local waveNum = tonumber(ctx and ctx.waveId) or 0

		if event.waveId ~= nil and tonumber(event.waveId) ~= waveNum then
			return 0
		end

		local state = M.greedy_pearl.getState(waveNum)

		if not state then
			return 0
		end

		local spinKey = event.spinKey or ctx and ctx.spinKey

		if not spinKey then
			return 0
		end

		local inst = state.instance

		inst._pearlSeen = inst._pearlSeen or {}

		local gained = 0

		for _, token in ipairs(event.outgoingTokens or {}) do
			if type(token) == "table" and token.id ~= nil and SYMBOL_SET[token.symbol] then
				local seenKey = tostring(spinKey) .. ":" .. tostring(token.id)

				if not inst._pearlSeen[seenKey] then
					inst._pearlSeen[seenKey] = true
					gained = gained + math.min(50, math.max(0, 100 - state.gold - gained))
				end
			end
		end

		if gained > 0 then
			inst._pearlGold = state.gold + gained
			inst._uiActiveThisSpin = true
			inst._uiTrigger = true

			pulseInstance(inst)
		end

		return gained
	end,
}

M.jester_candle = {
	getState = function(wave)
		if require("src.game.machines").assist() ~= "nudge" then
			return nil
		end

		pruneExpiredForWave(tonumber(wave) or 0)

		local waveNum = tonumber(wave) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "JesterCandle" then
				if inst._candleWave ~= waveNum then
					inst._candleCol = nil
					inst._candleSpin = 0
					inst._candleWave = waveNum
					inst._candleStone = nil
					inst._candleClosedWave = nil
					inst._candleUsedSpin = nil
				end

				local spin = math.max(0, math.floor(tonumber(inst._candleSpin) or 0))

				return {
					instance = inst,
					col = inst._candleCol,
					spin = spin,
					available = spin > 0 and inst._candleCol ~= nil and inst._candleUsedSpin ~= spin and inst._candleClosedWave ~= waveNum and not inst._candleStone,
				}
			end
		end
	end,

	beginSpin = function(ctx)
		local waveNum = tonumber(ctx and ctx.waveId or 0) or 0
		local state = M.jester_candle.getState(waveNum)

		if not state or state.instance._candleClosedWave == waveNum then
			return nil
		end

		local inst = state.instance

		inst._candleStone = ctx and ctx.isStoneSpin == true or nil

		if inst._candleStone then
			return nil
		end

		inst._candleCol = love.math.random(1, 3)
		inst._candleSpin = state.spin + 1
		inst._candleUsedWave = nil
		inst._candleUsedSpin = nil

		return inst._candleCol
	end,

	-- The candle turns the incoming symbol of its column into a Joker.
	incoming = function(col, wave, event)
		if event and (event.direction == -1 or event.cycle or event.axis == "horizontal" or event.axis == "row") then
			return nil
		end

		if not tonumber(col) or col < 1 or col > 3 then
			return nil
		end

		local state = M.jester_candle.getState(wave)

		if state and state.available and col == state.col then
			return "Joker"
		end
	end,

	consume = function(event, wave)
		if not event or event.direction == -1 or event.cycle or event.axis == "horizontal" then
			return false
		end

		local state = M.jester_candle.getState(wave)

		if not state or not state.available or not event.newSymbolsByCol or event.newSymbolsByCol[state.col] ~= "Joker" then
			return false
		end

		state.instance._candleUsedSpin = state.spin

		for inst in activeIter(tonumber(wave) or 0) do
			local preview = inst._resonoscopeNudgePreview

			if inst.key == "ResonoscopeChain" and preview and preview.col == state.col and preview.symbol == "Joker" then
				inst._resonoscopeNudgePreview = nil
			end
		end

		state.instance._uiActiveThisSpin = true
		state.instance._uiTrigger = true

		pulseInstance(state.instance)

		return true
	end,

	closeWave = function(wave)
		local state = M.jester_candle.getState(wave)

		if state then
			state.instance._candleClosedWave = tonumber(wave) or 0
		end
	end,
}

M.golden_crest = {
	apply = function(event, ctx)
		if type(event) ~= "table" or event.kind ~= "nudge" or event.resolved ~= true or event.spentNudge ~= true or event.isReboundAxisFollowup or #(event.freshWinningLines or {}) <= 0 then
			return false
		end

		local waveNum = tonumber(ctx and ctx.waveId) or 0

		if event.waveId == nil or tonumber(event.waveId) ~= waveNum then
			return false
		end

		if require("src.game.machines").assist() ~= "nudge" then
			return false
		end

		pruneExpiredForWave(waveNum)

		for inst in activeIter(waveNum) do
			if inst.key == "GoldenCrest" and inst._goldenCrestUsedWave ~= waveNum then
				inst._goldenCrestUsedWave = waveNum
				inst._uiActiveThisSpin = true
				inst._uiTrigger = true

				pulseInstance(inst)

				return true
			end
		end

		return false
	end,
}

M.oracle_hand_mirror = {
	getState = function(wave)
		if require("src.game.machines").assist() ~= "blast" then
			return nil
		end

		pruneExpiredForWave(tonumber(wave) or 0)

		local waveNum = tonumber(wave) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "OracleHandMirror" then
				if inst._oracleWave ~= waveNum then
					inst._oracleFirst = nil
					inst._oracleSpin = 0
					inst._oracleWave = waveNum
					inst._oracleStone = nil
					inst._oracleClosedWave = nil
					inst._oracleUsedSpin = nil
				end

				local spin = math.max(0, math.floor(tonumber(inst._oracleSpin) or 0))

				return {
					instance = inst,
					spin = spin,
					available = spin > 0 and inst._oracleUsedSpin ~= spin and inst._oracleClosedWave ~= waveNum and not inst._oracleStone,
				}
			end
		end
	end,

	beginSpin = function(ctx)
		local state = M.oracle_hand_mirror.getState(ctx and ctx.waveId)

		if not state or state.instance._oracleClosedWave == (tonumber(ctx and ctx.waveId) or 0) then
			return
		end

		local inst = state.instance

		inst._oracleUsedSpin = nil
		inst._oracleHidden = nil
		inst._oracleFirst = nil
		inst._oracleSpin = state.spin + 1
		inst._oracleStone = ctx and ctx.isStoneSpin == true or nil
	end,

	-- Reveals the first incoming symbol of two columns; the third
	-- column (randomly chosen) stays hidden.
	prepare = function(wave, incomingFn)
		local state = M.oracle_hand_mirror.getState(wave)

		if not state or not state.available then
			return nil
		end

		local inst = state.instance

		if not inst._oracleFirst then
			if type(incomingFn) ~= "function" then
				return nil
			end

			local hidden = love.math.random(1, 3)
			local first = {}

			for col = 1, 3 do
				if col ~= hidden then
					first[col] = incomingFn(col)
				end
			end

			inst._oracleHidden = hidden
			inst._oracleFirst = first
		end

		local first = inst._oracleFirst

		return {
			waveId = tonumber(wave) or 0,
			spin = state.spin,
			firstIncomingByCol = {
				first[1],
				first[2],
				first[3],
			},
		}
	end,

	consume = function(wave)
		local state = M.oracle_hand_mirror.getState(wave)

		if state and state.available then
			state.instance._oracleHidden = nil
			state.instance._oracleFirst = nil
			state.instance._oracleUsedSpin = state.spin
		end
	end,

	closeWave = function(wave)
		local state = M.oracle_hand_mirror.getState(wave)

		if state then
			state.instance._oracleHidden = nil
			state.instance._oracleFirst = nil
			state.instance._oracleClosedWave = tonumber(wave) or 0
		end
	end,
}

M.hot_chili = {
	getState = function(wave)
		if require("src.game.machines").assist() ~= "blast" then
			return nil
		end

		pruneExpiredForWave(tonumber(wave) or 0)

		local waveNum = tonumber(wave) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "HotChili" then
				if inst._hotChiliArmedWave ~= waveNum then
					inst._hotChiliArmedWave = nil
				end

				return {
					instance = inst,
					available = inst._hotChiliUsedWave ~= waveNum,
					armed = inst._hotChiliArmedWave == waveNum,
				}
			end
		end
	end,

	isArmed = function(wave)
		local state = M.hot_chili.getState(wave)

		return state and state.available and state.armed or false
	end,

	setArmed = function(armed, wave)
		local state = M.hot_chili.getState(wave)

		if not state or not state.available then
			return false
		end

		state.instance._hotChiliArmedWave = armed and (tonumber(wave) or 0) or nil

		return true
	end,

	consume = function(wave)
		local state = M.hot_chili.getState(wave)

		if not state or not state.available or not state.armed then
			return false
		end

		state.instance._hotChiliArmedWave = nil
		state.instance._hotChiliUsedWave = tonumber(wave) or 0
		state.instance._uiActiveThisSpin = true
		state.instance._uiTrigger = true

		pulseInstance(state.instance)

		return true
	end,

	clearArmed = function(wave)
		local state = M.hot_chili.getState(wave)

		if state then
			state.instance._hotChiliArmedWave = nil
		end
	end,
}

M.arsonist_lighter = {
	isEquipped = function(wave)
		if require("src.game.machines").assist() ~= "blast" then
			return false, nil
		end

		pruneExpiredForWave(tonumber(wave) or 0)

		local waveNum = tonumber(wave) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "ArsonistLighter" then
				return true, inst
			end
		end

		return false, nil
	end,

	noteUse = function(wave, flag)
		local equipped, inst = M.arsonist_lighter.isEquipped(wave)

		if not equipped then
			return false
		end

		if flag then
			inst._uiActiveThisSpin = true
			inst._uiTrigger = true
		end

		pulseInstance(inst)

		return true
	end,
}


M.updraft_feather = {
	getState = function(wave)
		if require("src.game.machines").assist() ~= "blast" then
			return nil
		end

		pruneExpiredForWave(tonumber(wave) or 0)

		local waveNum = tonumber(wave) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "UpdraftFeather" then
				if inst._updraftArmedWave ~= waveNum then
					inst._updraftArmedWave = nil
				end

				return {
					instance = inst,
					available = inst._updraftUsedWave ~= waveNum,
					armed = inst._updraftArmedWave == waveNum,
				}
			end
		end
	end,

	isArmed = function(wave)
		local state = M.updraft_feather.getState(wave)

		return state and state.available and state.armed or false
	end,

	setArmed = function(armed, wave)
		local state = M.updraft_feather.getState(wave)

		if not state or not state.available then
			return false
		end

		state.instance._updraftArmedWave = armed and (tonumber(wave) or 0) or nil

		return true
	end,

	consume = function(wave)
		local state = M.updraft_feather.getState(wave)

		if not state or not state.available or not state.armed then
			return false
		end

		state.instance._updraftArmedWave = nil
		state.instance._updraftUsedWave = tonumber(wave) or 0
		state.instance._uiActiveThisSpin = true
		state.instance._uiTrigger = true

		pulseInstance(state.instance)

		return true
	end,

	clearArmed = function(wave)
		local state = M.updraft_feather.getState(wave)

		if state then
			state.instance._updraftArmedWave = nil
		end
	end,
}

M.spore_shroom = {
	SHARE = 0.4,

	-- Raises the symbol's share of the weights towards SHARE (plus
	-- whatever share it gained over the base weights), accounting for
	-- the joker chance.
	bias = function(weights, baseWeights, sym, jokerChance)
		if not weights or not sym then
			return weights
		end

		local function shareOf(w)
			local total = 0

			for _, value in pairs(w) do
				total = total + math.max(0, tonumber(value) or 0)
			end

			return total > 1e-09 and math.max(0, tonumber(w[sym]) or 0) / total or 0
		end

		local currentShare = shareOf(weights)
		local targetShare = math.min(1, M.spore_shroom.SHARE / (1 - math.max(0, math.min(0.05, tonumber(jokerChance) or 0))) + math.max(0, currentShare - shareOf(baseWeights or weights)))

		if targetShare <= currentShare then
			return weights
		end

		return shallowCopy(biasWeights(weights, sym, targetShare - currentShare))
	end,

	noteBlast = function(wave, sym)
		if require("src.game.machines").assist() ~= "blast" then
			return false
		end

		if not require("src.game.machines").BLAST_SYMBOLS[sym] then
			return false
		end

		pruneExpiredForWave(tonumber(wave) or 0)

		local waveNum = tonumber(wave) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "SporeShroom" then
				inst._sporePendingWave = waveNum
				inst._sporePendingSym = sym

				pulseInstance(inst)

				return true
			end
		end

		return false
	end,

	kind = function(inst, wave)
		if inst and inst._sporePendingSym and inst._sporePendingWave == wave then
			return inst._sporePendingSym
		end

		return nil
	end,

	pending = function(wave)
		local waveNum = tonumber(wave) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "SporeShroom" then
				return M.spore_shroom.kind(inst, waveNum)
			end
		end

		return nil
	end,
}

M.powder_keg = {
	getState = function(wave)
		if require("src.game.machines").assist() ~= "blast" then
			return nil
		end

		pruneExpiredForWave(tonumber(wave) or 0)

		local waveNum = tonumber(wave) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "PowderKeg" then
				if inst._kegWave ~= waveNum then
					local previousIndex = tonumber(inst._kegIndex)
					local candidates = {}

					for i = 1, 9 do
						if i ~= previousIndex then
							candidates[#candidates + 1] = i
						end
					end

					inst._kegWave = waveNum
					inst._kegIndex = candidates[love.math.random(#candidates)]
				end

				local index = math.max(1, math.min(9, math.floor(tonumber(inst._kegIndex) or 1)))

				return {
					instance = inst,
					available = inst._kegUsedWave ~= waveNum,
					cell = {
						row = math.floor((index - 1) / 3) + 1,
						col = (index - 1) % 3 + 1,
					},
				}
			end
		end
	end,

	target = function(grid, wave)
		local state = M.powder_keg.getState(wave)

		if not state or not state.available or not grid then
			return nil
		end

		local sym = grid[state.cell.row] and grid[state.cell.row][state.cell.col]

		if not require("src.game.machines").blastable(grid, sym, {
			keg = true,
		}) then
			return nil
		end

		return sym, state.cell
	end,

	consume = function(wave)
		local state = M.powder_keg.getState(wave)

		if not state or not state.available then
			return false
		end

		state.instance._kegUsedWave = tonumber(wave) or 0
		state.instance._uiActiveThisSpin = true
		state.instance._uiTrigger = true

		pulseInstance(state.instance)

		return true
	end,
}

M.blast_cart = {
	getState = function(wave)
		if require("src.game.machines").assist() ~= "blast" then
			return nil
		end

		pruneExpiredForWave(tonumber(wave) or 0)

		local waveNum = tonumber(wave) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "BlastCart" then
				return {
					instance = inst,
					available = inst._blastCartUsedWave ~= waveNum and inst._blastCartClosedWave ~= waveNum,
				}
			end
		end
	end,

	-- Pays 150 when a blast consumed at least 4 cells of one symbol.
	apply = function(result, ctx)
		local waveNum = tonumber(ctx and ctx.waveId) or 0

		if not result or result.kind ~= "blast" or result.resolved ~= true or tonumber(result.waveId) ~= waveNum or result.greatExplosion or result.isGreatExplosion then
			return 0
		end

		if not require("src.game.machines").BLAST_SYMBOLS[result.selectedSymbol] then
			return 0
		end

		local count = 0

		for key in pairs(result.primaryTargetCells or {}) do
			local rowPart, colPart = key:match("^(%d+):(%d+)$")
			local row = tonumber(rowPart)
			local col = tonumber(colPart)

			if row and col and result.targetCells and result.targetCells[key] and result.oldGrid and result.oldGrid[row] and result.oldGrid[row][col] == result.selectedSymbol then
				count = count + 1
			end
		end

		if count < 4 then
			return 0
		end

		local state = M.blast_cart.getState(waveNum)

		if not state or not state.available then
			return 0
		end

		state.instance._blastCartUsedWave = waveNum
		state.instance._uiActiveThisSpin = true
		state.instance._uiTrigger = true

		pulseInstance(state.instance)

		return 150
	end,

	closeWave = function(wave)
		local state = M.blast_cart.getState(wave)

		if state then
			state.instance._blastCartClosedWave = tonumber(wave) or 0
		end
	end,
}

M.burstberry = {
	getState = function(wave)
		if require("src.game.machines").assist() ~= "blast" then
			return nil
		end

		pruneExpiredForWave(tonumber(wave) or 0)

		local waveNum = tonumber(wave) or 0

		for inst in activeIter(waveNum) do
			if inst.key == "Burstberry" then
				return {
					instance = inst,
					available = inst._burstberryUsedWave ~= waveNum and inst._burstberryClosedWave ~= waveNum,
				}
			end
		end
	end,

	candidates = function(grid)
		return require("src.game.machines").blastableSymbols(grid, {
			burstberry = true,
		})
	end,

	canUse = function(grid, cell, wave)
		local state = M.burstberry.getState(wave)

		return state and state.available and require("src.game.machines").blastable(grid, cell, {
			burstberry = true,
		}) or false
	end,

	consume = function(wave)
		local state = M.burstberry.getState(wave)

		if not state or not state.available then
			return false
		end

		state.instance._burstberryUsedWave = tonumber(wave) or 0
		state.instance._uiActiveThisSpin = true
		state.instance._uiTrigger = true

		pulseInstance(state.instance)

		return true
	end,

	closeWave = function(wave)
		local state = M.burstberry.getState(wave)

		if state then
			state.instance._burstberryClosedWave = tonumber(wave) or 0
		end
	end,
}

return M
