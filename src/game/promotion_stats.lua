-- promotion_stats.lua (reconstructed from LuaJIT bytecode, stripped/GC64)
-- Original: Slotbound-iOS/src/game/promotion_stats.lua
-- Module: static promotion/subclass data. subclassStats maps every subclass
-- name (mostly Korean, some English ids) to its base stats
-- { hp, atk, aspd, distance[, speed] }; getSubclassBaseStats(unit) resolves a
-- unit's id/name (with special CrownRevenant / LegendarySpecter cases and a
-- large alias table) to one of those entries; getPromotionMultipliers is a
-- stub that always returns 1, 1, 1, 1, false.

if jit then
	jit.off(true, true)
end

local M = {}

function M.getPromotionMultipliers(unit)
	return 1, 1, 1, 1, false
end

M.subclassStats = {
		["천사"] = {
			distance = 60,
			aspd = 1.3,
			atk = 66,
			hp = 320
		},
		["대천사"] = {
			distance = 60,
			aspd = 1.2,
			atk = 92,
			hp = 460
		},
		["타락천사"] = {
			distance = 60,
			aspd = 1,
			atk = 72,
			hp = 350
		},
		["도미니온"] = {
			distance = 65,
			aspd = 1.2,
			atk = 124,
			hp = 700
		},
		["파멸의 천사"] = {
			distance = 65,
			aspd = 0.9,
			atk = 108,
			hp = 560
		},
		["환수기병"] = {
			distance = 55,
			aspd = 1.3,
			atk = 54,
			hp = 280,
			speed = 70
		},
		["실반"] = {
			distance = 55,
			aspd = 1.2,
			atk = 66,
			hp = 420,
			speed = 65
		},
		["페이즈"] = {
			distance = 55,
			aspd = 1.4,
			atk = 78,
			hp = 320,
			speed = 75
		},
		["숲의 심장"] = {
			distance = 60,
			aspd = 1.2,
			atk = 94,
			hp = 680,
			speed = 65
		},
		["크로노워커"] = {
			distance = 60,
			aspd = 1.4,
			atk = 108,
			hp = 440,
			speed = 75
		},
		["금단술사"] = {
			distance = 140,
			aspd = 1.2,
			atk = 62,
			hp = 160
		},
		["예지술사"] = {
			distance = 150,
			aspd = 1.2,
			atk = 80,
			hp = 220
		},
		["리치"] = {
			distance = 150,
			aspd = 1.1,
			atk = 68,
			hp = 200
		},
		["예언자"] = {
			distance = 150,
			aspd = 1.2,
			atk = 112,
			hp = 320
		},
		["리치로드"] = {
			distance = 150,
			aspd = 1.1,
			atk = 96,
			hp = 280
		},
		["슬레이어"] = {
			distance = 50,
			aspd = 1.6,
			atk = 46,
			hp = 240
		},
		["듀라한"] = {
			distance = 50,
			aspd = 2.2,
			atk = 56,
			hp = 300
		},
		["백기사"] = {
			distance = 50,
			aspd = 1.4,
			atk = 64,
			hp = 430
		},
		["팬텀"] = {
			distance = 50,
			aspd = 2.6,
			atk = 72,
			hp = 520
		},
		["성배기사"] = {
			distance = 50,
			aspd = 1.2,
			atk = 88,
			hp = 780
		},
		["명궁"] = {
			distance = 150,
			aspd = 1.2,
			atk = 46,
			hp = 130
		},
		["큐피드"] = {
			distance = 150,
			aspd = 1.4,
			atk = 58,
			hp = 190
		},
		["은빛사수"] = {
			distance = 200,
			aspd = 0.8,
			atk = 104,
			hp = 160
		},
		["세라프"] = {
			distance = 150,
			aspd = 1.5,
			atk = 84,
			hp = 280
		},
		["이클립스"] = {
			distance = 250,
			aspd = 0.8,
			atk = 130,
			hp = 220
		},
		["랜서"] = {
			distance = 60,
			aspd = 1.4,
			atk = 52,
			hp = 220
		},
		["천공병"] = {
			distance = 65,
			aspd = 1.4,
			atk = 68,
			hp = 320
		},
		["창술사"] = {
			distance = 80,
			aspd = 1.1,
			atk = 68,
			hp = 290
		},
		["발키리"] = {
			distance = 70,
			aspd = 1.5,
			atk = 104,
			hp = 480
		},
		["랜스마스터"] = {
			distance = 90,
			aspd = 1.1,
			atk = 110,
			hp = 380
		},
		["셰이드"] = {
			distance = 60,
			aspd = 1.3,
			atk = 54,
			hp = 250
		},
		LegendarySpecter = {
			distance = 60,
			aspd = 0.9,
			atk = 86,
			hp = 430
		},
		["리퍼"] = {
			distance = 60,
			aspd = 1.1,
			atk = 90,
			hp = 300
		},
		CrownRevenant = {
			distance = 60,
			aspd = 0.8,
			atk = 124,
			hp = 650
		},
		["소울리퍼"] = {
			distance = 60,
			aspd = 1.1,
			atk = 128,
			hp = 430
		},
		["사령기병"] = {
			distance = 55,
			aspd = 1.2,
			atk = 46,
			hp = 220
		},
		["나이트메어"] = {
			distance = 55,
			aspd = 1.1,
			atk = 72,
			hp = 300
		},
		["월광사제"] = {
			distance = 150,
			aspd = 1.2,
			atk = 50,
			hp = 230
		},
		["아포칼립스"] = {
			distance = 55,
			aspd = 1.1,
			atk = 104,
			hp = 430
		},
		["초승달 여왕"] = {
			distance = 160,
			aspd = 1.3,
			atk = 70,
			hp = 320
		},
		["해골술사"] = {
			distance = 140,
			aspd = 1.2,
			atk = 46,
			hp = 125
		},
		["심연술사"] = {
			distance = 140,
			aspd = 0.9,
			atk = 72,
			hp = 150
		},
		["흑마법사"] = {
			distance = 140,
			aspd = 1.2,
			atk = 48,
			hp = 175
		},
		["아크메이지"] = {
			distance = 140,
			aspd = 1,
			atk = 110,
			hp = 220
		},
		["워록"] = {
			distance = 140,
			aspd = 1.2,
			atk = 72,
			hp = 245
		},
		["백골 창병"] = {
			distance = 60,
			aspd = 1.2,
			atk = 42,
			hp = 175
		},
		["흑위병"] = {
			distance = 75,
			aspd = 1.1,
			atk = 56,
			hp = 300
		},
		["망령병"] = {
			distance = 60,
			aspd = 1.4,
			atk = 68,
			hp = 220
		},
		["처형자"] = {
			distance = 80,
			aspd = 1.2,
			atk = 82,
			hp = 460
		},
		SpearRevenant = {
			distance = 65,
			aspd = 1.5,
			atk = 90,
			hp = 300
		},
		["해골궁수"] = {
			distance = 150,
			aspd = 1.1,
			atk = 36,
			hp = 95
		},
		["암흑사수"] = {
			distance = 150,
			aspd = 1.4,
			atk = 44,
			hp = 135
		},
		["환영사수"] = {
			distance = 160,
			aspd = 0.8,
			atk = 72,
			hp = 115
		},
		["레이븐"] = {
			distance = 150,
			aspd = 1.7,
			atk = 60,
			hp = 210
		},
		["미라지"] = {
			distance = 160,
			aspd = 0.8,
			atk = 112,
			hp = 175
		},
		["수호자"] = {
			distance = 60,
			aspd = 1.3,
			atk = 46,
			hp = 220
		},
		RarePaladin = {
			distance = 60,
			aspd = 1.1,
			atk = 60,
			hp = 340
		},
		["서리칼날"] = {
			distance = 60,
			aspd = 1.4,
			atk = 54,
			hp = 260
		},
		["심판관"] = {
			distance = 60,
			aspd = 1.1,
			atk = 84,
			hp = 520
		},
		["빙결여제"] = {
			distance = 60,
			aspd = 1.4,
			atk = 74,
			hp = 360
		},
		["초원 기병"] = {
			distance = 55,
			aspd = 0.7,
			atk = 48,
			hp = 210
		},
		["후사르"] = {
			distance = 55,
			aspd = 1.4,
			atk = 34,
			hp = 260
		},
		["켄타우로스"] = {
			distance = 60,
			aspd = 0.8,
			atk = 68,
			hp = 300
		},
		["윙드 후사르"] = {
			distance = 55,
			aspd = 1.4,
			atk = 44,
			hp = 400
		},
		["경기병"] = {
			distance = 55,
			aspd = 1.2,
			atk = 32,
			hp = 170
		},
		["비술사"] = {
			distance = 140,
			aspd = 1.2,
			atk = 36,
			hp = 105
		},
		["수정술사"] = {
			distance = 140,
			aspd = 1.2,
			atk = 44,
			hp = 140
		},
		["화령술사"] = {
			distance = 140,
			aspd = 1.1,
			atk = 38,
			hp = 125
		},
		["운디네"] = {
			distance = 140,
			aspd = 1.25,
			atk = 58,
			hp = 190
		},
		["샐러맨더"] = {
			distance = 140,
			aspd = 1.1,
			atk = 48,
			hp = 165
		},
		["창투사"] = {
			distance = 60,
			aspd = 1.3,
			atk = 30,
			hp = 130
		},
		["스파르타"] = {
			distance = 60,
			aspd = 0.8,
			atk = 64,
			hp = 380
		},
		["글래디에이터"] = {
			distance = 60,
			aspd = 1.5,
			atk = 58,
			hp = 250
		},
		["고대 창병"] = {
			distance = 60,
			aspd = 1.3,
			atk = 38,
			hp = 210
		},
		["투기 창병"] = {
			distance = 60,
			aspd = 1.4,
			atk = 44,
			hp = 185
		},
		["척탄병"] = {
			distance = 140,
			aspd = 0.4,
			atk = 28,
			hp = 85
		},
		["총포수"] = {
			distance = 145,
			aspd = 0.8,
			atk = 26,
			hp = 70
		},
		["화포수"] = {
			distance = 160,
			aspd = 0.8,
			atk = 38,
			hp = 95
		},
		["캐노니어"] = {
			distance = 160,
			aspd = 0.8,
			atk = 52,
			hp = 125
		},
		["폭파대장"] = {
			distance = 140,
			aspd = 0.45,
			atk = 36,
			hp = 115
		},
		Trickster = {
			distance = 145,
			aspd = 0.95,
			atk = 42,
			hp = 125
		},
		FerretTamer = {
			distance = 140,
			aspd = 1,
			atk = 34,
			hp = 155
		},
		Illusionist = {
			distance = 150,
			aspd = 0.95,
			atk = 66,
			hp = 210
		},
		Ringmaster = {
			distance = 140,
			aspd = 1,
			atk = 50,
			hp = 275
		},
		["투사"] = {
			distance = 50,
			aspd = 1.5,
			atk = 25,
			hp = 140
		},
		["철퇴병"] = {
			distance = 50,
			aspd = 1.4,
			atk = 16,
			hp = 100
		},
		["병사"] = {
			distance = 50,
			aspd = 1.6,
			atk = 15,
			hp = 120
		},
		["엘프병사"] = {
			distance = 50,
			aspd = 1.6,
			atk = 26,
			hp = 160
		},
		["사수 병사"] = {
			distance = 50,
			aspd = 1.8,
			atk = 24,
			hp = 150
		},
		["드루이드"] = {
			distance = 60,
			aspd = 1.3,
			atk = 34,
			hp = 160
		},
		["엔트"] = {
			distance = 60,
			aspd = 1.1,
			atk = 48,
			hp = 300
		},
		["엔트로드"] = {
			distance = 60,
			aspd = 1.1,
			atk = 58,
			hp = 480
		},
		["빅터"] = {
			distance = 60,
			aspd = 1.2,
			atk = 40,
			hp = 180
		},
		["프랑켄슈타인"] = {
			distance = 60,
			aspd = 1.2,
			atk = 65,
			hp = 280
		},
		["엘프기사"] = {
			distance = 50,
			aspd = 1.5,
			atk = 32,
			hp = 320
		},
		["바그"] = {
			distance = 50,
			aspd = 1.5,
			atk = 40,
			hp = 280
		},
		["해적"] = {
			distance = 50,
			aspd = 1.7,
			atk = 22,
			hp = 90
		},
		["정찰병"] = {
			distance = 150,
			aspd = 1.2,
			atk = 14,
			hp = 60
		},
		["보병"] = {
			distance = 55,
			aspd = 1.2,
			atk = 21,
			hp = 90
		},
		["엘프 보병"] = {
			distance = 55,
			aspd = 1.4,
			atk = 24,
			hp = 165
		},
		["바이킹"] = {
			distance = 55,
			aspd = 1.2,
			atk = 36,
			hp = 135
		},
		["하이 엘프 보병"] = {
			distance = 55,
			aspd = 1.6,
			atk = 30,
			hp = 290
		},
		["바바리안"] = {
			distance = 55,
			aspd = 1.2,
			atk = 60,
			hp = 200
		},
		["석궁수"] = {
			distance = 150,
			aspd = 1.1,
			atk = 16,
			hp = 70
		},
		["순찰자"] = {
			distance = 150,
			aspd = 1.6,
			atk = 12,
			hp = 60
		},
		["엘프 궁수"] = {
			distance = 150,
			aspd = 1.7,
			atk = 18,
			hp = 90
		},
		["하이 엘프"] = {
			distance = 150,
			aspd = 1.9,
			atk = 26,
			hp = 170
		},
		["데드아이"] = {
			distance = 110,
			aspd = 0.85,
			atk = 62,
			hp = 150
		},
		["레인저"] = {
			distance = 110,
			aspd = 0.8,
			atk = 32,
			hp = 85
		},
		["장궁병"] = {
			distance = 150,
			aspd = 1.2,
			atk = 26,
			hp = 120
		},
		["명사수"] = {
			distance = 150,
			aspd = 1.5,
			atk = 24,
			hp = 110
		},
		["창위병"] = {
			distance = 55,
			aspd = 1.35,
			atk = 18,
			hp = 120
		},
		["약탈자"] = {
			distance = 55,
			aspd = 1.5,
			atk = 20,
			hp = 95
		},
		["근위병"] = {
			distance = 55,
			aspd = 1.25,
			atk = 26,
			hp = 240
		},
		["무법자"] = {
			distance = 55,
			aspd = 1.5,
			atk = 34,
			hp = 180
		},
		["돌격병"] = {
			distance = 55,
			aspd = 1.2,
			atk = 28,
			hp = 150
		},
		["철기병"] = {
			distance = 55,
			aspd = 1.22,
			atk = 25,
			hp = 125
		},
		["엘프 기병"] = {
			distance = 55,
			aspd = 1.4,
			atk = 30,
			hp = 190
		},
		["야만 기병"] = {
			distance = 55,
			aspd = 1.15,
			atk = 50,
			hp = 150
		},
		["하이 엘프 기병"] = {
			distance = 55,
			aspd = 1.5,
			atk = 38,
			hp = 340
		},
		["광폭 기병"] = {
			distance = 55,
			aspd = 1.2,
			atk = 75,
			hp = 220
		},
		["중기병"] = {
			distance = 55,
			aspd = 1.1,
			atk = 34,
			hp = 320
		},
		["도끼 기병"] = {
			distance = 55,
			aspd = 1.2,
			atk = 38,
			hp = 110
		},
		["무법 기병"] = {
			distance = 55,
			aspd = 1.2,
			atk = 58,
			hp = 180
		},
		["주술사"] = {
			distance = 140,
			aspd = 1.2,
			atk = 25,
			hp = 80
		},
		["마도사"] = {
			distance = 140,
			aspd = 1.2,
			atk = 25,
			hp = 80
		},
		["엘프법사"] = {
			distance = 140,
			aspd = 1.35,
			atk = 30,
			hp = 100
		},
		["야생법사"] = {
			distance = 50,
			aspd = 1,
			atk = 42,
			hp = 130
		},
		["엘프 현자"] = {
			distance = 140,
			aspd = 1.6,
			atk = 40,
			hp = 150
		},
		["원시법사"] = {
			distance = 50,
			aspd = 0.9,
			atk = 75,
			hp = 230
		},
		["치유술사"] = {
			distance = 115,
			aspd = 1.3,
			atk = 18,
			hp = 90
		},
		["대주술사"] = {
			distance = 140,
			aspd = 1.2,
			atk = 36,
			hp = 140
		},
		["대사제"] = {
			distance = 115,
			aspd = 1.3,
			atk = 30,
			hp = 160
		},
		["황제"] = {
			distance = 60,
			aspd = 1.25,
			atk = 34,
			hp = 180
		},
		["베테랑"] = {
			distance = 60,
			aspd = 1.2,
			atk = 30,
			hp = 210
		},
		["검황"] = {
			distance = 60,
			aspd = 1.4,
			atk = 44,
			hp = 260
		},
		["장군"] = {
			distance = 60,
			aspd = 1.2,
			atk = 40,
			hp = 360
		},
		["기사"] = {
			distance = 50,
			aspd = 1.3,
			atk = 25,
			hp = 300
		},
		["성기사"] = {
			distance = 50,
			aspd = 1.5,
			atk = 32,
			hp = 240
		},
		["염투사"] = {
			distance = 50,
			aspd = 1.7,
			atk = 40,
			hp = 190
		},
		["템플러"] = {
			distance = 50,
			aspd = 1.4,
			atk = 44,
			hp = 420
		},
		["플레어"] = {
			distance = 50,
			aspd = 1.7,
			atk = 64,
			hp = 260
		},
		["해골 투사"] = {
			distance = 50,
			aspd = 1.5,
			atk = 38,
			hp = 180
		},
		["암검사"] = {
			distance = 50,
			aspd = 1.2,
			atk = 76,
			hp = 240
		},
		["마검사"] = {
			distance = 50,
			aspd = 1.6,
			atk = 50,
			hp = 280
		},
		["게이즈"] = {
			distance = 50,
			aspd = 1.7,
			atk = 78,
			hp = 340
		},
		["마그누스"] = {
			distance = 55,
			aspd = 0.6,
			atk = 135,
			hp = 500
		},
		["해적왕"] = {
			distance = 50,
			aspd = 1.8,
			atk = 36,
			hp = 160
		}
	}

function M.getSubclassBaseStats(unit)
	local id = unit and unit.id or ""
	local name = unit and unit.name or ""

	if id == "CrownRevenant" or name == "CrownRevenant"
		or id == "타이탄" or id == "Titan" or id == "타이탄 (Titan)"
		or name == "타이탄" or name == "Titan" or name == "타이탄 (Titan)"
		or (unit and unit.sym == "D" and (id == "레버넌트" or id == "Revenant" or id == "레버넌트 (Revenant)" or name == "레버넌트" or name == "Revenant" or name == "레버넌트 (Revenant)")) then
		return M.subclassStats.CrownRevenant
	end

	if id == "LegendarySpecter" or name == "LegendarySpecter"
		or id == "Specter" or id == "스펙터 (Specter)"
		or name == "LegendarySpecter" or name == "Specter" or name == "스펙터 (Specter)"
		or (unit and unit.sym == "D" and (id == "스펙터" or name == "스펙터")) then
		return M.subclassStats.LegendarySpecter
	end

	local alias = {
			Phase = "페이즈",
			["실반 (Sylvan)"] = "실반",
			Sylvan = "실반",
			["환수기병 (Beast Cavalry)"] = "환수기병",
			["Beast Cavalry"] = "환수기병",
			["파멸의 천사 (Angel of Ruin)"] = "파멸의 천사",
			["Angel of Ruin"] = "파멸의 천사",
			["Crescent Queen"] = "초승달 여왕",
			["아포칼립스 (Apocalypse)"] = "아포칼립스",
			Apocalypse = "아포칼립스",
			["초승달 여왕 (Crescent Queen)"] = "초승달 여왕",
			["Bone Mage"] = "해골술사",
			["해골술사 (Bone Mage)"] = "해골술사",
			["Abyss Mage"] = "심연술사",
			["심연술사 (Abyss Mage)"] = "심연술사",
			Revenant = "SpearRevenant",
			["레버넌트 (Revenant)"] = "SpearRevenant",
			["엘프 궁수"] = "엘프 궁수",
			["엘프궁수"] = "엘프 궁수",
			MiniHorseMan03 = "중기병",
			MiniSpearMan03 = "근위병",
			MiniSpearMan02 = "창위병",
			MiniArcherMan03 = "장궁병",
			MiniArcherMan02 = "석궁수",
			MiniSwordMan03 = "기사",
			MiniSwordMan02 = "병사",
			["투기 창병 (Arena Spearman)"] = "투기 창병",
			["고대 창병 (Ancient Spearman)"] = "고대 창병",
			["Arena Spearman"] = "투기 창병",
			["Ancient Spearman"] = "고대 창병",
			["글래디에이터 (Gladiator)"] = "글래디에이터",
			["스파르타 (Spartan)"] = "스파르타",
			Gladiator = "글래디에이터",
			Spartan = "스파르타",
			["샐러맨더 (Salamander)"] = "샐러맨더",
			Salamander = "샐러맨더",
			["운디네 (Undine)"] = "운디네",
			Undine = "운디네",
			["화령술사 (Flamecaller)"] = "화령술사",
			Flamecaller = "화령술사",
			["수정술사 (Crystal Mage)"] = "수정술사",
			["Crystal Mage"] = "수정술사",
			["비술사 (Arcanist)"] = "비술사",
			Arcanist = "비술사",
			["경기병 (Light Cavalry)"] = "경기병",
			["Light Cavalry"] = "경기병",
			["켄타로우스 (Centaur)"] = "켄타우로스",
			["켄타로우스"] = "켄타우로스",
			["윙드 후사르 (Winged Hussar)"] = "윙드 후사르",
			["Winged Hussar"] = "윙드 후사르",
			["켄타우로스 (Centaur)"] = "켄타우로스",
			Centaur = "켄타우로스",
			["후사르 (Hussar)"] = "후사르",
			Hussar = "후사르",
			["초원 기병 (Steppe Cavalry)"] = "초원 기병",
			["Steppe Cavalry"] = "초원 기병",
			["빙결여제 (Frost Empress)"] = "빙결여제",
			["Frost Empress"] = "빙결여제",
			["심판관 (Arbiter)"] = "심판관",
			Arbiter = "심판관",
			["서리칼날 (Frostblade)"] = "서리칼날",
			Frostblade = "서리칼날",
			["팔라딘 (Paladin)"] = "RarePaladin",
			Paladin = "RarePaladin",
			["수호자 (Guardian)"] = "수호자",
			Guardian = "수호자",
			["미라지 (Mirage)"] = "미라지",
			Mirage = "미라지",
			["레이븐 (Raven)"] = "레이븐",
			Raven = "레이븐",
			["환영사수 (Illusion Archer)"] = "환영사수",
			["Illusion Archer"] = "환영사수",
			["암흑사수 (Dark Archer)"] = "암흑사수",
			["Dark Archer"] = "암흑사수",
			["해골궁수 (Skeleton Archer)"] = "해골궁수",
			["Skeleton Archer"] = "해골궁수",
			["처형자 (Executioner)"] = "처형자",
			Executioner = "처형자",
			["망령병 (Wraith Spearman)"] = "망령병",
			["Wraith Spearman"] = "망령병",
			["흑위병 (Black Guard)"] = "흑위병",
			["Black Guard"] = "흑위병",
			["백골 창병 (Bone Spearman)"] = "백골 창병",
			["Bone Spearman"] = "백골 창병",
			["워록 (Warlock)"] = "워록",
			Warlock = "워록",
			["아크메이지 (Archmage)"] = "아크메이지",
			Archmage = "아크메이지",
			["흑마법사 (Dark Mage)"] = "흑마법사",
			["Dark Mage"] = "흑마법사",
			["도미니온 (Dominion)"] = "도미니온",
			Dominion = "도미니온",
			["타락천사 (Fallen Angel)"] = "타락천사",
			["Fallen Angel"] = "타락천사",
			["대천사 (Archangel)"] = "대천사",
			Archangel = "대천사",
			["천사 (Angel)"] = "천사",
			Angel = "천사",
			["월광사제 (Moon Priestess)"] = "월광사제",
			["Moon Priestess"] = "월광사제",
			["나이트메어 (Nightmare)"] = "나이트메어",
			Nightmare = "나이트메어",
			["사령기병 (Dread Cavalry)"] = "사령기병",
			["Dread Cavalry"] = "사령기병",
			["소울리퍼 (Soul Reaper)"] = "소울리퍼",
			["Soul Reaper"] = "소울리퍼",
			["리퍼 (Reaper)"] = "리퍼",
			Reaper = "리퍼",
			["셰이드 (Shade)"] = "셰이드",
			Shade = "셰이드",
			["랜스마스터 (Lance Master)"] = "랜스마스터",
			["Lance Master"] = "랜스마스터",
			["발키리 (Valkyrie)"] = "발키리",
			Valkyrie = "발키리",
			["창술사 (Spear Adept)"] = "창술사",
			["Spear Adept"] = "창술사",
			["천공병 (Sky Spearman)"] = "천공병",
			["Sky Spearman"] = "천공병",
			["랜서 (Lancer)"] = "랜서",
			Lancer = "랜서",
			["이클립스 (Eclipse)"] = "이클립스",
			Eclipse = "이클립스",
			["세라프 (Seraph)"] = "세라프",
			Seraph = "세라프",
			["은빛사수 (Silver Sniper)"] = "은빛사수",
			["Silver Sniper"] = "은빛사수",
			["큐피드 (Cupid)"] = "큐피드",
			Cupid = "큐피드",
			["명궁 (Sharpshooter)"] = "명궁",
			Sharpshooter = "명궁",
			["성배기사 (Grail Knight)"] = "성배기사",
			["Grail Knight"] = "성배기사",
			["팬텀 (Phantom)"] = "팬텀",
			Phantom = "팬텀",
			["백기사 (White Knight)"] = "백기사",
			["White Knight"] = "백기사",
			["듀라한 (Dullahan)"] = "듀라한",
			Dullahan = "듀라한",
			["슬레이어 (Slayer)"] = "슬레이어",
			Slayer = "슬레이어",
			["리치로드 (Lich Lord)"] = "리치로드",
			["Lich Lord"] = "리치로드",
			["예언자 (Oracle)"] = "예언자",
			Oracle = "예언자",
			["리치 (Lich)"] = "리치",
			Lich = "리치",
			["예지술사 (Diviner)"] = "예지술사",
			Diviner = "예지술사",
			["금단술사 (Forbidden Mage)"] = "금단술사",
			["Forbidden Mage"] = "금단술사",
			["크로노워커 (Chrono Walker)"] = "크로노워커",
			["Chrono Walker"] = "크로노워커",
			["숲의 심장 (Wildheart)"] = "숲의 심장",
			Wildheart = "숲의 심장",
			["페이즈 (Phase)"] = "페이즈"
		}

	local canonicalId = alias[id] or id
	local canonicalName = alias[name] or name

	for key, stats in pairs(M.subclassStats) do
		if canonicalId == key or canonicalName == key then
			return stats
		end
	end

	return nil
end

return M
