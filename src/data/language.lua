-- src/data/language.lua 还原（由 LuaJIT 字节码反编译 + 对照反汇编手工修正）
-- 原文件: Slotbound-iOS/src/data/language.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 游戏多语言文本库。内置韩/英两套完整文本表与各种名字映射表,
--           启动时尝试读取 src/language/*.json 覆盖其它语言;
--           对外提供按 key/语言取文本、单位/敌人/技能/道具/核心等名字的
--           带回退链的查询函数, 以及复数类别、随机词条文本拼接等工具。

local M = {}

-- 把 \uXXXX 里的十六进制码点编码成 UTF-8 字符串 (供 JSON 转义还原用)
local function utf8Encode(hex)
	local code = tonumber(hex, 16)

	if not code then
		return ""
	end

	if code < 128 then
		return string.char(code)
	elseif code < 2048 then
		return string.char(192 + math.floor(code / 64), 128 + code % 64)
	elseif code < 65536 then
		return string.char(224 + math.floor(code / 4096), 128 + math.floor(code / 64) % 64, 128 + code % 64)
	end

	return ""
end

-- 还原 JSON 字符串里的反斜杠转义 (解析器先原样保留转义, 最后统一在这里处理)
local function unescapeJsonString(s)
	return (s or ""):gsub("\\([\"\\/bfnrt])", {
		n = "\n",
		f = "\f",
		["/"] = "/",
		["\\"] = "\\",
		b = "\b",
		["\""] = "\"",
		r = "\r",
		t = "\t"
	}):gsub("\\u(%x%x%x%x)", utf8Encode)
end

-- 极简 JSON 解析: 只支持 {"key":"value", ...} 这种一层字符串字典,
-- 正是 src/language/*.json 语言文件的格式。解析失败返回 nil。
local function parseJsonObject(text)
	if type(text) ~= "string" then
		return nil
	end

	text = text:gsub("^﻿", "")

	local result = {}
	local pos = 1
	local len = #text

	local function skipWhitespace()
		while pos <= len and text:sub(pos, pos):match("%s") do
			pos = pos + 1
		end
	end

	local function parseString()
		if text:sub(pos, pos) ~= "\"" then
			return nil
		end

		pos = pos + 1

		local parts = {}

		while pos <= len do
			local ch = text:sub(pos, pos)

			if ch == "\"" then
				pos = pos + 1

				return unescapeJsonString(table.concat(parts))
			end

			if ch ~= "\\" then
				parts[#parts + 1] = ch
				pos = pos + 1
			elseif text:sub(pos + 1, pos + 1) == "u" then
				parts[#parts + 1] = text:sub(pos, pos + 5)
				pos = pos + 6
			else
				parts[#parts + 1] = text:sub(pos, pos + 1)
				pos = pos + 2
			end
		end

		return nil
	end

	skipWhitespace()

	if text:sub(pos, pos) ~= "{" then
		return nil
	end

	pos = pos + 1

	while pos <= len do
		skipWhitespace()

		if text:sub(pos, pos) == "}" then
			return result
		end

		local key = parseString()

		if not key then
			return nil
		end

		skipWhitespace()

		if text:sub(pos, pos) ~= ":" then
			return nil
		end

		pos = pos + 1

		skipWhitespace()

		local value = parseString()

		if value == nil then
			return nil
		end

		result[key] = value

		skipWhitespace()

		if text:sub(pos, pos) == "," then
			pos = pos + 1
		elseif text:sub(pos, pos) == "}" then
			return result
		else
			return nil
		end
	end

	return nil
end

-- 读一个语言 JSON 文件并解析: 优先 love.filesystem, 退回标准 io
local function loadJsonFile(path)
	local contents = nil

	if love and love.filesystem and love.filesystem.read then
		local ok, data = pcall(love.filesystem.read, path)

		if ok then
			contents = data
		end
	end

	if not contents then
		local file = io.open(path, "rb")

		if file then
			contents = file:read("*all")

			file:close()
		end
	end

	return parseJsonObject(contents)
end

-- 启动时调用一次: 某个语言的 JSON 文件存在且能解析时, 整表替换内置表
-- (ko/en 有内置表, 其余语言只有 JSON 存在时才会出现)
local function loadLocaleOverrides()
	local ko = loadJsonFile("src/language/korean.json")
	local en = loadJsonFile("src/language/english.json")
	local ja = loadJsonFile("src/language/japanese.json")
	local zh = loadJsonFile("src/language/chinese.json")
	local zhHant = loadJsonFile("src/language/chinese_traditional.json")
	local fr = loadJsonFile("src/language/french.json")
	local it = loadJsonFile("src/language/italian.json")
	local de = loadJsonFile("src/language/german.json")
	local es = loadJsonFile("src/language/spanish.json")
	local ru = loadJsonFile("src/language/russian.json")
	local pl = loadJsonFile("src/language/polish.json")
	local pt = loadJsonFile("src/language/portuguese_brazil.json")
	local tr = loadJsonFile("src/language/turkish.json")

	if ko then
		M.ko = ko
	end

	if en then
		M.en = en
	end

	if ja then
		M.ja = ja
	end

	if zh then
		M.zh = zh
	end

	if zhHant then
		M["zh-Hant"] = zhHant
	end

	if fr then
		M.fr = fr
	end

	if it then
		M.it = it
	end

	if de then
		M.de = de
	end

	if es then
		M.es = es
	end

	if ru then
		M.ru = ru
	end

	if pl then
		M.pl = pl
	end

	if pt then
		M.pt = pt
	end

	if tr then
		M.tr = tr
	end
end

-- 前向声明: lookup 要用它, 但它在原文件里排在 lookup 之后定义
local containsHangul

-- 核心文本查询: 当前语言表 -> (其它语言时) 英文表 -> fallback。
-- ko/en 的回退规则略有不同 (见函数体, 与字节码逐条对应)。
local function lookup(key, lang, fallback)
	lang = lang or "ko"

	if key and M[lang] and M[lang][key] then
		return M[lang][key]
	end

	if lang ~= "ko" and lang ~= "en" then
		if key and M.en and M.en[key] then
			return M.en[key]
		end

		if fallback ~= nil and not containsHangul(fallback) then
			return fallback
		end

		return key or fallback
	end

	if lang == "en" then
		return fallback
	end

	if key and M.ko and M.ko[key] then
		return M.ko[key]
	end

	return fallback
end

-- 字符串里是否含谚文字节 (UTF-8 三字节, 首字节 0xEA-0xED 且后两字节为续字节)
containsHangul = function(s)
	if type(s) ~= "string" then
		return false
	end

	for i = 1, math.max(0, #s - 2) do
		local b1, b2, b3 = s:byte(i, i + 2)

		if b1 and b2 and b3 and b1 >= 234 and b1 <= 237 and b2 >= 128 and b2 <= 191 and b3 >= 128 and b3 <= 191 then
			return true
		end
	end

	return false
end

-- 取字符串末尾 "(...)" 括号里的名字 (如 "고블린 (Goblin)" -> "Goblin"):
-- 括号内容必须含英文字母, 且去掉 ".png" 后缀与空白后非空, 否则返回 nil
local function trailingParenName(s)
	if type(s) ~= "string" then
		return nil
	end

	local inner = s:match("%(([^()]*)%)%s*$")

	if not inner or not inner:match("[A-Za-z]") then
		return nil
	end

	local cleaned = inner:gsub("%.png$", ""):gsub("^%s+", ""):gsub("%s+$", "")

	if cleaned == "" then
		return nil
	end

	return cleaned
end

-- 返回 a、b 中第一个不含谚文的 (都含谚文或为 nil 时返回 nil)
local function firstNonHangul(a, b)
	if a ~= nil and not containsHangul(a) then
		return a
	end

	if b ~= nil and not containsHangul(b) then
		return b
	end

	return nil
end

M.ko = {
	upgrade_slotadvanced_stat = "고급 0% -> 5%",
	duration_waves_fmt = "지속: %d 웨이브",
	upgrade_slotadvanced_desc = "고급 유닛이 등장하기 시작합니다.",
	duration_permanent = "지속: 영구",
	upgrade_slotadvanced_name = "고급 잠금해제",
	wave_power_gap_label = "전력차",
	upgrade_slotodds_stat = "잠금 -> 해방",
	wave_countdown_left = " 남음",
	upgrade_slotodds_desc = "업그레이드의 봉인이 풀립니다.",
	wave_countdown_until = " 까지 ",
	upgrade_slotodds_name = "개방의 문장",
	wave_banner_boss = "보스 웨이브",
	upgrade_startgold2_stat = "시작 {gold.png} 500 -> 550",
	upgrade_startgold2_desc = "{gold.png} 50 을 추가로 시작합니다.",
	upgrade_iteminventory2_stat = "아이템 슬롯 7 -> 8",
	upgrade_startgold2_name = "보급 창고",
	upgrade_itemresearch_name = "전문 아이템 연구 I",
	upgrade_comebackgold_stat = "패배 후 {gold.png} 0 -> 100",
	upgrade_itemresearch_desc = "관통 교본과 비전 훈련이 상점에 등장할 수 있습니다.",
	upgrade_comebackgold_desc = "전투 패배 후 런이 계속되면 {gold.png} 100 을 얻습니다.",
	upgrade_itemresearch_stat = "전문 아이템 2종 추가",
	upgrade_comebackgold_name = "재도전 보급",
	upgrade_maxunit_name = "지휘 한도 I",
	upgrade_gateheal_stat = "목숨 회복",
	upgrade_maxunit_desc = "최대 배치 유닛 수가 1 증가합니다.",
	upgrade_gateheal_desc = "심판/보스 웨이브 클리어 시 목숨을 1 회복합니다.",
	upgrade_maxed = "최대",
	upgrade_gateheal_name = "관문 회복",
	upgrade_action_upgrade = "업그레이드",
	upgrade_comebackspin_stat = "첫 스핀 당첨 보장",
	class_select_title = "클래스 선택",
	upgrade_comebackspin_desc = "목숨 감소 후 다음 첫 스핀 당첨 보장. 런당 1회.",
	class_option_fallback = "옵션 ",
	upgrade_comebackspin_name = "반격의 레버",
	imprint_gained_label = "획득 각인",
	upgrade_unlock_trait_desc = "유닛 특성으로 이 특성이 나올 수 있습니다.",
	imprint_absorb_cancel = "흡수 취소",
	upgrade_unlock_trait_label = "특성 해금",
	imprint_convert_prefix = "흡수 LV로 전환 +",
	upgrade_unlock_item_desc = "상점에 이 아이템이 나올 수 있습니다.",
	upgrade_action_back = "뒤로가기",
	upgrade_unlock_core_desc = "코어 선택에 이 코어가 나올 수 있습니다.",
	upgrade_action_zoom = "확대 / 축소",
	upgrade_unlock_item_label = "아이템 해금",
	upgrade_action_select_move = "선택 / 이동",
	upgrade_unlock_label = "코어 해금",
	imprint_mode_replace = "교체",
	upgrade_startingmerccontract_desc = "런 시작 시 출정 코어 \"용병 계약서\"를 가지고 시작합니다.",
	imprint_mode_keep = "유지",
	upgrade_startingmerccontract_name = "출정 보급",
	imprint_absorb_stat_fmt = "공격력 +%.1f%%  공격속도 +%.1f%%  체력 +%.1f%%",
	upgrade_startgold_stat = "시작 {gold.png} 450 -> 500",
	upgrade_shoppin_stat = "상품 고정",
	upgrade_startgold_desc = "{gold.png} 50 을 추가로 시작합니다.",
	upgrade_shoppin_desc = "상점 아이템 1개를 다음 갱신 후에도 유지할 수 있습니다. 런당 1회.",
	upgrade_startgold_name = "초기 보급",
	upgrade_shoppin_name = "상품 고정",
	upgrade_noviceshield_stat = "첫 목숨 감소 0회 -> 1회",
	imprint_empty_slot = "빈 슬롯",
	upgrade_noviceshield_desc = "1~4 웨이브에서 첫 목숨 감소를 1회 막습니다.",
	imprint_locked = "잠김",
	upgrade_noviceshield_name = "첫걸음 보호",
	wave_label_fmt = "웨이브 %d",
	upgrade_maxunit3_stat = "7 -> 8",
	upgrade_maxunit3_desc = "최대 배치 유닛 수가 추가로 1 증가합니다.",
	wave_countdown_judge = "심판",
	upgrade_maxunit3_name = "지휘 한도 III",
	upgrade_maxunit2_stat = "6 -> 7",
	wave_countdown_boss = "보스",
	upgrade_maxunit2_desc = "최대 배치 유닛 수가 추가로 1 증가합니다.",
	wave_banner_judge = "심판 웨이브",
	upgrade_maxunit2_name = "지휘 한도 II",
	upgrade_growthbranch_stat = "3성 특성 선택 비활성화 -> 활성화",
	upgrade_preptimerdisabled_stat = "80초 -> {infinity}",
	upgrade_preptime2_name = "정비 시간 II",
	upgrade_growthbranch_desc = "3성 전직 시 서로 다른 특성을 가진 후보 3개 중 하나를 선택할 수 있게 됩니다.",
	upgrade_preptime2_desc = "준비 시간이 추가로 10초 증가합니다.",
	upgrade_growthbranch_name = "성장 분기",
	upgrade_preptime2_stat = "70초 -> 80초",
	upgrade_dormantpower_stat = "각성 비활성화 -> 활성화",
	upgrade_preptimerdisabled_name = "정비 해방",
	upgrade_dormantpower_desc = "유닛 각성 시스템을 해금합니다.",
	upgrade_preptimerdisabled_desc = "준비 시간 제한이 사라집니다.",
	upgrade_dormantpower_name = "잠든 힘",
	btn_skip = "스킵",
	upgrade_interest_stat = "이자 {gold.png} 0 -> 50",
	stone_panel_title = "운명 스톤",
	upgrade_interest_desc = "전투 시작 시 보유 {gold.png} 100 당 {gold.png} 10 을 획득합니다. 최대 {gold.png} 50 까지 획득합니다.",
	pause_restart_confirm = "정말 게임을 다시 시작 하시겠습니까?",
	upgrade_interest_name = "전술적 이자",
	pause_mainmenu_confirm = "정말로 메인메뉴로 돌아가시겠습니까?",
	upgrade_preptime_stat = "60초 -> 70초",
	pause_yes = "예",
	upgrade_preptime_desc = "준비 시간이 10초 증가합니다.",
	pause_mainmenu_battle_locked = "전투 중에는 메인메뉴로 돌아갈 수 없습니다.",
	upgrade_preptime_name = "정비 시간 I",
	pause_ok = "확인",
	upgrade_slotnudge_stat = "넛지 스핀 비용 절감",
	stat_tooltip_aspd = "공격속도",
	upgrade_slotnudge_desc = "넛지를 사용했지만 새 당첨이 없으면 다음 스핀 비용 {gold.png} -50.",
	stat_tooltip_dist = "공격사거리",
	upgrade_slotnudge_name = "넛지 숙련",
	stat_tooltip_pwr = "전투력",
	upgrade_maxhp2_stat = "6 -> 7",
	upgrade_maxhp2_desc = "최대 목숨이 1 증가합니다.",
	slot_remaining_spins_tooltip = "남은 스핀 횟수",
	upgrade_maxhp2_name = "여분의 목숨 II",
	core_scroll_remaining_spins_tooltip = "다음 코어까지 남은 스핀",
	upgrade_maxhp_desc = "최대 목숨이 1 증가합니다.",
	joker_symbol_tooltip = "모든 유닛 심볼로 간주됩니다.",
	upgrade_maxhp_name = "여분의 목숨 I",
	upgrade_title = "업그레이드",
	settings_back = "뒤로가기",
	settings_chinese = "简体中文",
	settings_japanese = "日本語",
	settings_english = "English",
	settings_korean = "한국어",
	settings_disabled = "비활성화",
	settings_enabled = "활성화",
	settings_tutorial = "튜토리얼",
	settings_language = "언어",
	settings_battle_sfx_volume = "전투 효과음",
	settings_sfx_volume = "일반 효과음",
	settings_bgm_volume = "배경음",
	settings_master_volume = "마스터 볼륨",
	settings_screen_shake = "화면 흔들림",
	settings_max_fps_unlimited = "제한 없음",
	settings_max_fps = "최대 FPS",
	settings_vsync = "수직 동기화",
	settings_window_size = "창 크기",
	settings_fullscreen = "전체화면",
	settings_borderless = "테두리 없는 창",
	settings_windowed = "창모드",
	settings_display_mode = "화면 모드",
	settings_title = "설정",
	menu_no = "아니오",
	menu_yes = "예",
	menu_exit_confirm = "정말 게임을 종료하시겠습니까?",
	menu_stage_name_6 = "갈라진 우주",
	menu_stage_name_5 = "붉은 지옥",
	menu_stage_name_3 = "메마른 황야",
	menu_stage_name_2 = "깊은 동굴",
	menu_stage_name_1 = "열린 숲",
	menu_stage_1_title = "열린 숲",
	menu_stage = "스테이지",
	menu_pause = "일시정지",
	menu_difficulty_locked_hint = "이전 난이도를 클리어하면 해금됩니다.",
	menu_full_version_locked_hint = "풀버전에서 이용할 수 있어요",
	menu_collection_upgrade_hint = "업그레이드에서 열 수 있어요",
	menu_collection_locked_hint = "풀 버전에서 이용할 수 있어요",
	menu_achievement_locked_hint = "풀 버전에서 이용할 수 있어요",
	menu_discord = "디스코드",
	menu_achievement = "도전과제",
	menu_collection = "도감",
	menu_exit = "종료",
	menu_settings = "설정",
	upgrade_iteminventory2_desc = "아이템 슬롯이 1 증가합니다.",
	menu_play = "플레이",
	upgrade_iteminventory2_name = "아이템 슬롯 확장 II",
	menu_start = "게임 시작",
	upgrade_itemrefund_stat = "환급률 50% -> 80%",
	stat_tooltip_atk = "공격력",
	upgrade_itemrefund_desc = "아이템 삭제 시 환급률이 50%에서 80%로 증가합니다.",
	stat_tooltip_hp = "체력",
	upgrade_itemrefund_name = "재활용 장부",
	class_promotion = "클래스 전직",
	upgrade_iteminventory_stat = "아이템 슬롯 6 -> 7",
	defeat_title = "패배",
	upgrade_iteminventory_desc = "아이템 슬롯이 1 증가합니다.",
	play_time_label = "플레이 시간",
	upgrade_iteminventory_name = "아이템 슬롯 확장 I",
	upgrade_shopreroll_stat = "상점 리롤 비용 감소 0 -> 1",
	pause_no = "아니오",
	upgrade_shopreroll_desc = "상점 리롤 비용이 1 감소합니다.",
	upgrade_shopreroll_name = "상점 리롤",
	upgrade_firstcoreuncommon_stat = "코어 고급 등장",
	upgrade_firstcoreuncommon_desc = "첫 코어 선택지에 고급 이상 코어가 1개 반드시 등장합니다.",
	upgrade_firstcoreuncommon_name = "빛나는 각성",
	btn_reroll = "리롤",
	upgrade_firstcorespin_stat = "첫 코어 요구 스핀 0 -> -1",
	btn_confirm = "확인",
	upgrade_firstcorespin_desc = "첫 코어 선택에 필요한 스핀 수가 1 감소합니다.",
	btn_discard = "버리기",
	upgrade_firstcorespin_name = "빠른 각성",
	btn_back = "뒤로",
	upgrade_corereroll_stat = "무료 리롤 0회 -> 1회",
	reroll_desc = "상점 항목들을 리롤 합니다",
	upgrade_corereroll_desc = "코어 선택지를 런당 1회 무료 리롤할 수 있습니다.",
	reroll_name = "리롤",
	upgrade_corereroll_name = "코어 리롤",
	delete_mode_desc_upgraded = "보유한 아이템을 삭제합니다. 삭제 시 가격의 80%를 환급받습니다.",
	upgrade_slotrare_stat = "희귀 0% -> 2%",
	delete_mode_desc = "보유한 아이템을 삭제합니다. 삭제 시 가격의 50%를 환급받습니다.",
	upgrade_slotrare_desc = "희귀 유닛이 등장하기 시작합니다.",
	delete_mode_name = "삭제 모드",
	upgrade_slotrare_name = "희귀 잠금해제",
	item_type_training = "훈련",
	upgrade_slotadvanced3_stat = "고급 10% -> 15%",
	item_type_battle = "전투",
	upgrade_slotadvanced3_desc = "고급 유닛 등장 확률이 추가로 증가합니다.",
	passive_label = "패시브",
	upgrade_slotadvanced3_name = "고급 연구 II",
	cooldown_fmt = "쿨타임 %d초",
	upgrade_slotadvanced2_stat = "고급 5% -> 10%",
	spawn_chance_fmt = "확률 %s",
	upgrade_slotadvanced2_desc = "고급 유닛 등장 확률이 증가합니다.",
	spawn_jackpot_only = "잭팟 전용",
	upgrade_slotadvanced2_name = "고급 연구 I",
	spawn_orc_raider = "오크 습격자"
}
M.en = {
	upgrade_slotadvanced_stat = "Advanced 0% -> 5%",
	duration_waves_fmt = "%d waves",
	upgrade_slotadvanced_desc = "Advanced units begin to appear.",
	duration_permanent = "Permanent",
	upgrade_slotadvanced_name = "Advanced Unlock",
	wave_power_gap_label = "Pwr Gap",
	upgrade_slotodds_stat = "Locked -> Unsealed",
	wave_countdown_left = " left",
	upgrade_slotodds_desc = "The seal on upgrades is broken.",
	wave_countdown_until = " until ",
	upgrade_slotodds_name = "Sigil of Unsealing",
	wave_banner_boss = "Boss Wave",
	upgrade_startgold2_stat = "Starting {gold.png} 500 -> 550",
	upgrade_startgold2_desc = "Start with an additional {gold.png} 50.",
	upgrade_iteminventory2_stat = "Item slots 7 -> 8",
	upgrade_startgold2_name = "Supply Warehouse",
	upgrade_itemresearch_name = "Specialist Item Research I",
	upgrade_comebackgold_stat = "After defeat {gold.png} 0 -> 100",
	upgrade_itemresearch_desc = "Piercing Manual and Arcane Training can appear in the shop.",
	upgrade_comebackgold_desc = "Gain {gold.png} 100 after a defeat if the run continues.",
	upgrade_itemresearch_stat = "2 specialist items added",
	upgrade_comebackgold_name = "Retry Supply",
	upgrade_maxunit_name = "Command Limit I",
	upgrade_gateheal_stat = "Life recovery",
	upgrade_maxunit_desc = "Increases the maximum number of deployed units by 1.",
	upgrade_gateheal_desc = "Recover 1 life after clearing a Judgement or Boss wave.",
	upgrade_maxed = "MAX",
	upgrade_gateheal_name = "Gate Recovery",
	upgrade_action_upgrade = "Upgrade",
	upgrade_comebackspin_stat = "First spin guaranteed win",
	class_select_title = "Subclass Select",
	upgrade_comebackspin_desc = "After losing life, guarantee the next spin wins. Once per run.",
	class_option_fallback = "Option ",
	upgrade_comebackspin_name = "Comeback Lever",
	imprint_gained_label = "Imprint",
	upgrade_unlock_trait_desc = "Units can now roll this trait.",
	imprint_absorb_cancel = "Cancel",
	upgrade_unlock_trait_label = "Trait Unlock",
	imprint_convert_prefix = "Convert to Absorb LV +",
	upgrade_unlock_item_desc = "This item can now appear in the shop.",
	upgrade_action_back = "Back",
	upgrade_unlock_core_desc = "This core can now appear in core choices.",
	upgrade_action_zoom = "Zoom In / Out",
	upgrade_unlock_item_label = "Item Unlock",
	upgrade_action_select_move = "Select / Move",
	upgrade_unlock_label = "Core Unlock",
	imprint_mode_replace = "Replace",
	upgrade_startingmerccontract_desc = "Start each run with the expedition core \"Merc Contract\".",
	imprint_mode_keep = "Keep",
	upgrade_startingmerccontract_name = "Expedition Supply",
	imprint_absorb_stat_fmt = "ATK +%.1f%%  ASPD +%.1f%%  HP +%.1f%%",
	upgrade_startgold_stat = "Starting {gold.png} 450 -> 500",
	upgrade_shoppin_stat = "Pin product",
	upgrade_startgold_desc = "Start with an additional {gold.png} 50.",
	upgrade_shoppin_desc = "Keep 1 shop item through the next refresh. Once per run.",
	upgrade_startgold_name = "Initial Supply",
	upgrade_shoppin_name = "Product Pin",
	upgrade_noviceshield_stat = "First life loss 0 -> 1",
	imprint_empty_slot = "Empty",
	upgrade_noviceshield_desc = "Prevents the first life loss once during waves 1~4.",
	imprint_locked = "Locked",
	upgrade_noviceshield_name = "Novice Shield",
	wave_label_fmt = "Wave %d",
	upgrade_maxunit3_stat = "7 -> 8",
	upgrade_maxunit3_desc = "Increases the maximum deployed unit count by 1 more.",
	wave_countdown_judge = "Judgment",
	upgrade_maxunit3_name = "Command Limit III",
	upgrade_maxunit2_stat = "6 -> 7",
	wave_countdown_boss = "Boss",
	upgrade_maxunit2_desc = "Increases the maximum deployed unit count by 1 more.",
	wave_banner_judge = "Judgment Wave",
	upgrade_maxunit2_name = "Command Limit II",
	upgrade_growthbranch_stat = "3-star trait choice disabled -> enabled",
	upgrade_preptimerdisabled_stat = "80s -> {infinity}",
	upgrade_preptime2_name = "Prep Time II",
	upgrade_growthbranch_desc = "On 3-star promotion, choose one of three candidates with different traits.",
	upgrade_preptime2_desc = "Increases preparation time by an additional 10 seconds.",
	upgrade_growthbranch_name = "Growth Branch",
	upgrade_preptime2_stat = "70s -> 80s",
	upgrade_dormantpower_stat = "Awakening disabled -> enabled",
	upgrade_preptimerdisabled_name = "Unbound Preparation",
	upgrade_dormantpower_desc = "Unlocks the unit Awakening system.",
	upgrade_preptimerdisabled_desc = "Removes the preparation time limit.",
	upgrade_dormantpower_name = "Dormant Power",
	btn_skip = "Skip",
	upgrade_interest_stat = "Interest {gold.png} 0 -> 50",
	stone_panel_title = "Fate Stone",
	upgrade_interest_desc = "At battle start, gain {gold.png} 10 per {gold.png} 100 held, up to {gold.png} 50.",
	pause_restart_confirm = "Restart the game?",
	upgrade_interest_name = "Tactical Interest",
	pause_mainmenu_confirm = "Return to main menu?",
	upgrade_preptime_stat = "60s -> 70s",
	pause_yes = "Yes",
	upgrade_preptime_desc = "Increases preparation time by 10 seconds.",
	pause_mainmenu_battle_locked = "You can't return to the main menu during a battle.",
	upgrade_preptime_name = "Prep Time I",
	pause_ok = "OK",
	upgrade_slotnudge_stat = "Nudge spin cost reduction",
	stat_tooltip_aspd = "Attack Speed",
	upgrade_slotnudge_desc = "If a nudge creates no new win, the next spin costs {gold.png} 50 less.",
	stat_tooltip_dist = "Attack Range",
	upgrade_slotnudge_name = "Nudge Mastery",
	stat_tooltip_pwr = "Power",
	upgrade_maxhp2_stat = "6 -> 7",
	upgrade_maxhp2_desc = "Increases maximum lives by 1.",
	slot_remaining_spins_tooltip = "Spins Left",
	upgrade_maxhp2_name = "Extra Life II",
	core_scroll_remaining_spins_tooltip = "Spins Until Next Core",
	upgrade_maxhp_desc = "Increases maximum lives by 1.",
	joker_symbol_tooltip = "Counts as every unit symbol.",
	upgrade_maxhp_name = "Extra Life I",
	upgrade_title = "UPGRADE",
	settings_back = "Back",
	settings_chinese = "简体中文",
	settings_japanese = "日本語",
	settings_english = "English",
	settings_korean = "한국어",
	settings_disabled = "Disabled",
	settings_enabled = "Enabled",
	settings_tutorial = "Tutorial",
	settings_language = "Language",
	settings_battle_sfx_volume = "Combat SFX",
	settings_sfx_volume = "General SFX",
	settings_bgm_volume = "BGM",
	settings_master_volume = "Master Volume",
	settings_screen_shake = "Screen Shake",
	settings_max_fps_unlimited = "Unlimited",
	settings_max_fps = "Max FPS",
	settings_vsync = "V-Sync",
	settings_window_size = "Window Size",
	settings_fullscreen = "Fullscreen",
	settings_borderless = "Borderless",
	settings_windowed = "Windowed",
	settings_display_mode = "Display Mode",
	settings_title = "Settings",
	menu_no = "No",
	menu_yes = "Yes",
	menu_exit_confirm = "Are you sure you want to exit?",
	menu_stage_name_6 = "Split Space",
	menu_stage_name_5 = "Crimson Hell",
	menu_stage_name_3 = "Wasteland",
	menu_stage_name_2 = "Deep Cave",
	menu_stage_name_1 = "Open Forest",
	menu_stage_1_title = "Open Forest",
	menu_stage = "Stage",
	menu_pause = "Pause",
	menu_difficulty_locked_hint = "Clear the previous difficulty to unlock this.",
	menu_full_version_locked_hint = "Available in the full version",
	menu_collection_upgrade_hint = "Unlock it in Upgrades",
	menu_collection_locked_hint = "Available in the full version",
	menu_achievement_locked_hint = "Available in the full version",
	menu_discord = "Discord",
	menu_achievement = "ACHIEVEMENTS",
	menu_collection = "COLLECTION",
	menu_exit = "Exit",
	menu_settings = "Settings",
	upgrade_iteminventory2_desc = "Item slots increase by 1.",
	menu_play = "Play",
	upgrade_iteminventory2_name = "Item Slot Expansion II",
	menu_start = "Start Game",
	upgrade_itemrefund_stat = "Refund rate 50% -> 80%",
	stat_tooltip_atk = "Attack",
	upgrade_itemrefund_desc = "Item deletion refund rate increases from 50% to 80%.",
	stat_tooltip_hp = "Health",
	upgrade_itemrefund_name = "Recycling Ledger",
	class_promotion = "Class Promotion",
	upgrade_iteminventory_stat = "Item slots 6 -> 7",
	defeat_title = "Defeat",
	upgrade_iteminventory_desc = "Item slots increase by 1.",
	play_time_label = "Play Time",
	upgrade_iteminventory_name = "Item Slot Expansion I",
	upgrade_shopreroll_stat = "Shop reroll cost reduction 0 -> 1",
	pause_no = "No",
	upgrade_shopreroll_desc = "Shop reroll cost is reduced by 1.",
	upgrade_shopreroll_name = "Shop Reroll",
	upgrade_firstcoreuncommon_stat = "Uncommon core appears",
	upgrade_firstcoreuncommon_desc = "Guarantees 1 uncommon-or-higher core in the first core choices.",
	upgrade_firstcoreuncommon_name = "Radiant Awakening",
	btn_reroll = "Reroll",
	upgrade_firstcorespin_stat = "First core required spins 0 -> -1",
	btn_confirm = "Confirm",
	upgrade_firstcorespin_desc = "Reduces the spins required for the first core choice by 1.",
	btn_discard = "Discard",
	upgrade_firstcorespin_name = "Quick Awakening",
	btn_back = "Back",
	upgrade_corereroll_stat = "Free reroll 0 -> 1",
	reroll_desc = "Rerolls all items in the shop.",
	upgrade_corereroll_desc = "You can reroll core choices once per run for free.",
	reroll_name = "Reroll",
	upgrade_corereroll_name = "Core Reroll",
	delete_mode_desc_upgraded = "Delete a held item. Refunds 80% of its price.",
	upgrade_slotrare_stat = "Rare 0% -> 2%",
	delete_mode_desc = "Delete a held item. Refunds 50% of its price.",
	upgrade_slotrare_desc = "Rare units begin to appear.",
	delete_mode_name = "Delete Mode",
	upgrade_slotrare_name = "Rare Unlock",
	item_type_training = "Training",
	upgrade_slotadvanced3_stat = "Advanced 10% -> 15%",
	item_type_battle = "Battle",
	upgrade_slotadvanced3_desc = "Further increases the appearance chance of advanced units.",
	passive_label = "Passive",
	upgrade_slotadvanced3_name = "Advanced Research II",
	cooldown_fmt = "Cooldown: %ds",
	upgrade_slotadvanced2_stat = "Advanced 5% -> 10%",
	spawn_chance_fmt = "Chance: %s",
	upgrade_slotadvanced2_desc = "Increases the appearance chance of advanced units.",
	spawn_jackpot_only = "Jackpot Only",
	upgrade_slotadvanced2_name = "Advanced Research I",
	spawn_orc_raider = "Orc Raider"
}
M.unitNameMap = {
	["전사"] = "Warrior",
	["약탈자"] = "Raider",
	["해골 투사"] = "Skull Fighter",
	["화포수"] = "Artillerist",
	["야수 기사"] = "Beast Knight",
	["엘프 궁수"] = "Elf Archer",
	["심연술사"] = "Abyss Mage",
	["마법사"] = "Mage",
	["화염 정령"] = "Flame Spirit",
	["사신 기사"] = "Reaper Knight",
	["금단술사"] = "Forbidden Mage",
	["엔트"] = "Ent",
	["엘드가드"] = "Eldguard",
	["크러셔"] = "Crusher",
	["엘프 창병"] = "Elf Spearman",
	["주술사"] = "Shaman",
	["바그"] = "Bagg",
	["게이즈"] = "Gaze",
	["병사"] = "Soldier",
	["투사"] = "Fighter",
	["석궁수"] = "Crossbowman",
	["궁수"] = "Archer",
	["명궁"] = "Sharpshooter",
	["큐피드"] = "Cupid",
	["염투사"] = "Flame Fighter",
	["플레어"] = "Flare",
	["철퇴병"] = "Mace Soldier",
	["사수 병사"] = "Marksman Soldier",
	["해골궁수"] = "Skeleton Archer",
	MiniPrinceMan = "Duelist",
	["언데드 흉물"] = "Undead Abomination",
	["언데드 거한"] = "Undead Brute",
	["부패자"] = "Rotter",
	["망자"] = "Undead",
	["안틀러"] = "Antler",
	["현자 엘프"] = "Sage Elf",
	DecoyDummy = "Decoy Dummy",
	["수호 골렘"] = "Guardian Golem",
	["기병"] = "Cavalry",
	GuardianGolem = "Guardian Golem",
	MiniColossus = "Colossus",
	MiniPanther = "Black Panther",
	["해골 투사_aspd02"] = "Skull Fighter",
	MiniHorseMan03_hp03 = "Elf Cavalry",
	MiniHorseMan03_hp02 = "Holy Cavalier",
	MiniHorseMan = "Cavalry",
	MiniMage = "Mage",
	MiniSpearMan = "Spearman",
	MiniArcherMan = "Archer",
	MiniSwordMan = "Warrior",
	["켄타로우스"] = "Centaur",
	["늑대"] = "Wolf",
	["곰 (Bear)"] = "Bear",
	["후사르"] = "Hussar",
	["곰"] = "Bear",
	["멧돼지 (Boar.png)"] = "Boar",
	["중기병"] = "Heavy Cavalry",
	["멧돼지"] = "Boar",
	["거신 (Colossus)"] = "Colossus",
	["엘프 중기병"] = "Elf Lancer",
	["거신"] = "Colossus",
	["흑표범 (Black Panther)"] = "Black Panther",
	["검황"] = "Sword Emperor",
	["흑표범"] = "Black Panther",
	["해적왕"] = "Pirate King",
	["우드 워든"] = "Wood Warden",
	["황제"] = "Emperor",
	["암흑 장군"] = "Dark General",
	["광폭 기병"] = "Rampage Cavalry",
	["글룸"] = "Gloom",
	["엘프 기병"] = "Elf Cavalry",
	["글로리"] = "Glory",
	["돌격병"] = "Charger",
	["카오스"] = "Chaos",
	["철기병"] = "Iron Cavalry",
	["루시엘"] = "Luciel",
	["윙드 후사르"] = "Winged Hussar",
	["망령"] = "Wraith",
	["켄타우로스"] = "Centaur",
	["검성제"] = "Sword Emperor",
	["초원 기병"] = "Steppe Cavalry",
	["성황"] = "Holy Emperor",
	MiniSwordMan02 = "Soldier",
	MiniSwordMan03 = "Knight",
	["초승달 여왕"] = "Crescent Queen",
	["결투사"] = "Duelist",
	MiniArcherMan02 = "Crossbowman",
	["우르간"] = "Urgan",
	MiniArcherMan03 = "Longbowman",
	["데스 로드"] = "Death Lord",
	["월광사제"] = "Moon Priestess",
	["데스 나이트"] = "Death Knight",
	MiniSpearMan02 = "Spearguard",
	["그리즐"] = "Grizzle",
	MiniSpearMan03 = "Guard",
	["워베어"] = "Warbear",
	["사령기병"] = "Dread Cavalry",
	["성기병"] = "Holy Cavalier",
	["환수기병"] = "Beast Cavalry",
	["해골 중기병"] = "Skull Lancer",
	MiniHorseMan03 = "Heavy Cavalry",
	["이클립스"] = "Eclipse",
	["은빛사수"] = "Silver Sniper",
	["폭파대장"] = "Demolitionist",
	["척탄병"] = "Grenadier",
	["프랑켄슈타인"] = "Frankenstein",
	["빅터"] = "Victor",
	["성배기사"] = "Grail Knight",
	["백기사"] = "White Knight",
	["심판관"] = "Arbiter",
	["팔라딘"] = "Paladin",
	RarePaladin = "Paladin",
	["템플러"] = "Templar",
	["성기사"] = "Holy Knight",
	["페이즈"] = "Phase",
	["치유술사"] = "Healer",
	["리치로드"] = "Lich Lord",
	["리치"] = "Lich",
	["팬텀"] = "Phantom",
	["듀라한"] = "Dullahan",
	["레버넌트"] = "Revenant",
	["타이탄"] = "Titan",
	["경기병"] = "Light Cavalry",
	["스펙터"] = "Specter",
	["셰이드"] = "Shade",
	["아포칼립스"] = "Apocalypse",
	["나이트메어"] = "Nightmare",
	["워록"] = "Warlock",
	["흑마법사"] = "Dark Mage",
	["타락천사"] = "Fallen Angel",
	["망령병"] = "Wraith Spearman",
	["미라지"] = "Mirage",
	["환영사수"] = "Illusion Archer",
	["크로노워커"] = "Chrono Walker",
	["천사"] = "Angel",
	["예언자"] = "Oracle",
	["예지술사"] = "Diviner",
	["빙결여제"] = "Frost Empress",
	["서리칼날"] = "Frostblade",
	["샐러맨더"] = "Salamander",
	["화령술사"] = "Flamecaller",
	["스파르타"] = "Spartan",
	["고대 창병"] = "Ancient Spearman",
	["암흑 술사"] = "Dark Mage",
	["대천사"] = "Archangel",
	["발키리"] = "Valkyrie",
	["천공병"] = "Sky Spearman",
	["세라프"] = "Seraph",
	["근위병"] = "Guard",
	["루나 현자"] = "Luna Sage",
	["창위병"] = "Spearguard",
	["파멸의 천사"] = "Angel of Ruin",
	["장궁병"] = "Longbowman",
	["소울리퍼"] = "Soul Reaper",
	["리퍼"] = "Reaper",
	["아크메이지"] = "Archmage",
	["기사"] = "Knight",
	["처형자"] = "Executioner",
	["흑위병"] = "Black Guard",
	["레이븐"] = "Raven",
	["암흑사수"] = "Dark Archer",
	["마그누스"] = "Magnus",
	["암검사"] = "Dark Swordsman",
	["망자 검병"] = "Undead Swordman",
	["마검사"] = "Magic Swordsman",
	["해골 마도사"] = "Skull Mage",
	["총포수"] = "Gunslinger",
	["원시 법사"] = "Primitive Mage",
	["정찰병"] = "Scout",
	["야만 기병"] = "Barbarian Cavalry",
	["기본"] = "Basic",
	["엔트 로드"] = "Ent Lord",
	["마도사"] = "Sorcerer",
	["페럿 (Ferret)"] = "Ferret",
	["야생 법사"] = "Wild Mage",
	["드루이드"] = "Druid",
	["대주술사"] = "Arch-Shaman",
	["엘프 주술사"] = "Elf Shaman",
	["대마법사"] = "Archmage",
	["순찰자"] = "Patroller",
	["숲의 심장"] = "Wildheart",
	["실반"] = "Sylvan",
	["운디네"] = "Undine",
	["수정술사"] = "Crystal Mage",
	["트릭스터"] = "Trickster",
	["비술사"] = "Arcanist",
	["하이 엘프 기병"] = "High Elf Cavalry",
	["불 정령"] = "Fire Spirit",
	["엘프 현자"] = "Elf Sage",
	["엘프 법사"] = "Elf Mage",
	["화염 기사"] = "Fire Knight",
	["본 메이지"] = "Bone Mage",
	["공허 기사"] = "Void Knight",
	["미끼 인형"] = "Decoy Dummy",
	["암기사"] = "Shadow Knight",
	["해골술사"] = "Bone Mage",
	["엘프 기사"] = "Elf Knight",
	["해골 기사"] = "Skull Fighter",
	["엘프 병사"] = "Elf Soldier",
	FerretTamer = "Ferret Tamer",
	["글래디에이터"] = "Gladiator",
	["투기 창병"] = "Arena Spearman",
	["캐노니어"] = "Cannoneer",
	["슬레이어"] = "Slayer",
	RingmasterFerret = "Ferret",
	["침묵병"] = "Silencer",
	["망자 도살자"] = "Undead Butcher",
	["허스칼"] = "Huscarl",
	["광대"] = "Jester",
	["해골 근위병"] = "Skull Guard",
	["광대 (Jester)"] = "Jester",
	["엘프 근위병"] = "Elf Guard",
	["소울 리퍼"] = "Soul Reaper",
	["젠"] = "Zen",
	["해적"] = "Pirate",
	["랜스마스터"] = "Lance Master",
	["창술사"] = "Spear Adept",
	["트릭스터 (Trickster)"] = "Trickster",
	["환술사"] = "Illusionist",
	["환술사 (Illusionist)"] = "Illusionist",
	["페럿 조련사"] = "Ferret Tamer",
	["보병"] = "Infantry",
	["페럿 조련사 (Ferret Tamer)"] = "Ferret Tamer",
	["서커스 단장"] = "Ringmaster",
	["서커스 단장 (Ringmaster)"] = "Ringmaster",
	["페럿"] = "Ferret",
	["수호자"] = "Guardian",
	["창투사"] = "Spear Fighter",
	["유닛"] = "Unit",
	["도미니온"] = "Dominion",
	["최고 유닛"] = "Best Unit",
	["백골 창병"] = "Bone Spearman",
	["랜서"] = "Lancer",
	["창병"] = "Spearman",
	["바이올렛 둠"] = "Violet Doom",
	["그린 섀도우"] = "Green Shadow",
	["바이올"] = "Viol",
	["로빈 후드"] = "Robin Hood",
	["암사수"] = "Dark Archer",
	["해골 사수"] = "Skull Marksman",
	["엘프 사수"] = "Elf Marksman"
}
M.unitNameDisplayMap = {
	["셰이드 (Shade)"] = "셰이드",
	["Angel of Ruin"] = "파멸의 천사",
	["Fallen Angel"] = "타락천사",
	Dominion = "도미니온",
	["타락천사 (Fallen Angel)"] = "타락천사",
	["파멸의 천사 (Angel of Ruin)"] = "파멸의 천사",
	["스펙터 (Specter)"] = "스펙터",
	LegendarySpecter = "스펙터",
	["리퍼 (Reaper)"] = "리퍼",
	["타이탄 (Titan)"] = "타이탄",
	CrownRevenant = "타이탄",
	["소울리퍼 (Soul Reaper)"] = "소울리퍼",
	["성배기사 (Grail Knight)"] = "성배기사",
	["팬텀 (Phantom)"] = "팬텀",
	["백기사 (White Knight)"] = "백기사",
	["듀라한 (Dullahan)"] = "듀라한",
	["슬레이어 (Slayer)"] = "슬레이어",
	["명궁 (Sharpshooter)"] = "명궁",
	["금단술사 (Forbidden Mage)"] = "금단술사",
	["리치로드 (Lich Lord)"] = "리치로드",
	["리치 (Lich)"] = "리치",
	Sharpshooter = "명궁",
	["Lich Lord"] = "리치로드",
	Lich = "리치",
	Undead = "망자",
	Eclipse = "이클립스",
	["망자 검병 (Undead Swordman)"] = "망자 검병",
	["예지술사 (Diviner)"] = "예지술사",
	["예언자 (Oracle)"] = "예언자",
	["큐피드 (Cupid)"] = "큐피드",
	["은빛사수 (Silver Sniper)"] = "은빛사수",
	["세라프 (Seraph)"] = "세라프",
	["이클립스 (Eclipse)"] = "이클립스",
	["랜서 (Lancer)"] = "랜서",
	["천공병 (Sky Spearman)"] = "천공병",
	["창술사 (Spear Adept)"] = "창술사",
	["발키리 (Valkyrie)"] = "발키리",
	["랜스마스터 (Lance Master)"] = "랜스마스터",
	["켄타로우스"] = "켄타우로스",
	["Forbidden Mage"] = "금단술사",
	Diviner = "예지술사",
	Oracle = "예언자",
	["해골 투사_aspd02"] = "해골 투사",
	["망자 도살자 (Undead Butcher)"] = "망자 도살자",
	["Undead Abomination"] = "언데드 흉물",
	["언데드 흉물 (Undead Abomination)"] = "언데드 흉물",
	["Undead Brute"] = "언데드 거한",
	["언데드 거한 (Undead Brute)"] = "언데드 거한",
	Rotter = "부패자",
	Titan = "타이탄",
	["Undead Butcher"] = "망자 도살자",
	["부패자 (Rotter)"] = "부패자",
	Seraph = "세라프",
	Cupid = "큐피드",
	["Silver Sniper"] = "은빛사수",
	["도미니온 (Dominion)"] = "도미니온",
	["Soul Reaper"] = "소울리퍼",
	Reaper = "리퍼",
	Specter = "스펙터",
	Archangel = "대천사",
	["대천사 (Archangel)"] = "대천사",
	Angel = "천사",
	["Dark Mage"] = "흑마법사",
	Warlock = "워록",
	Archmage = "아크메이지",
	["Abyss Mage"] = "심연술사",
	Wildheart = "숲의 심장",
	Phase = "페이즈",
	["페이즈 (Phase)"] = "페이즈",
	Sylvan = "실반",
	["Grail Knight"] = "성배기사",
	Phantom = "팬텀",
	["White Knight"] = "백기사",
	Dullahan = "듀라한",
	Slayer = "슬레이어",
	["환수기병 (Beast Cavalry)"] = "환수기병",
	["Skull Fighter"] = "해골 투사",
	["아포칼립스 (Apocalypse)"] = "아포칼립스",
	["아크메이지 (Archmage)"] = "아크메이지",
	["Undead Swordman"] = "망자 검병",
	["워록 (Warlock)"] = "워록",
	["천사 (Angel)"] = "천사",
	["흑마법사 (Dark Mage)"] = "흑마법사",
	Nightmare = "나이트메어",
	["심연술사 (Abyss Mage)"] = "심연술사",
	["망자 (Undead)"] = "망자",
	["야수기사"] = "야수 기사",
	["공허기사"] = "공허 기사",
	["화염기사"] = "화염 기사",
	["사신기사"] = "사신 기사",
	["엔트로드"] = "엔트 로드",
	["우드워든"] = "우드 워든",
	["암흑장군"] = "암흑 장군",
	["엘프기병"] = "엘프 기병",
	["본메이지"] = "본 메이지",
	["암흑술사"] = "암흑 술사",
	["원시법사"] = "원시 법사",
	["야생법사"] = "야생 법사",
	["엘프법사"] = "엘프 법사",
	["엘프창병"] = "엘프 창병",
	["엘프궁수"] = "엘프 궁수",
	["Lance Master"] = "랜스마스터",
	Valkyrie = "발키리",
	["Spear Adept"] = "창술사",
	["Sky Spearman"] = "천공병",
	Lancer = "랜서",
	["해골기사"] = "해골 기사",
	["엘프기사"] = "엘프 기사",
	["엘프병사"] = "엘프 병사",
	["켄타로우스 (Centaur)"] = "켄타우로스",
	Apocalypse = "아포칼립스",
	["Crescent Queen"] = "초승달 여왕",
	["Moon Priestess"] = "월광사제",
	["Dread Cavalry"] = "사령기병",
	["사령기병 (Dread Cavalry)"] = "사령기병",
	["Beast Cavalry"] = "환수기병",
	["실반 (Sylvan)"] = "실반",
	["Chrono Walker"] = "크로노워커",
	["크로노워커 (Chrono Walker)"] = "크로노워커",
	["숲의 심장 (Wildheart)"] = "숲의 심장",
	["나이트메어 (Nightmare)"] = "나이트메어",
	["월광사제 (Moon Priestess)"] = "월광사제",
	["초승달 여왕 (Crescent Queen)"] = "초승달 여왕",
	Shade = "셰이드"
}

function M.normalizeUnitName(name)
	if name == "SpearRevenant" then
		name = "레버넌트"
	end

	return lookup("unit.display." .. tostring(name or ""), "ko", M.unitNameDisplayMap[name] or name)
end

M.classTypeMap = {
	["파쇄형"] = "Breaker",
	["증폭형"] = "Amplifier",
	["암살형"] = "Assassin",
	["치명형"] = "Critical",
	["확산형"] = "Diffusion",
	["균형형"] = "Balanced",
	["전면형"] = "Frontline",
	["방어형"] = "Defender",
	["공속형"] = "Swift",
	["일반형"] = "Normal",
	["회복형"] = "Healer",
	["철벽형"] = "Tank",
	["범위형"] = "Area",
	["소환형"] = "Summoner",
	["공격형"] = "Striker"
}

function M.translateClassType(classType, lang)
	lang = lang or "ko"

	if not classType then
		return classType
	end

	local fallback = lang == "en" and (M.classTypeMap[classType] or classType) or classType

	if lang == "en" then
		fallback = firstNonHangul(fallback, "")
	end

	return lookup("class_type." .. tostring(classType), lang, fallback)
end

function M.findUnitName(name, lang)
	local locale = M[lang]

	if type(name) ~= "string" or not locale then
		return nil
	end

	local normalized = M.normalizeUnitName(name)
	local found = locale["unit.name." .. name] or locale["unit.name." .. tostring(normalized)]

	if found then
		return found
	end

	local paren = trailingParenName(name)

	if paren then
		local base = name:match("^(.-)%s*%([^()]+%)%s*$")
		local alt = base and M.normalizeUnitName(base)
		local foundByBase = alt and locale["unit.name." .. alt]

		if foundByBase then
			return foundByBase
		end
	end

	local baseName = paren

	if not baseName then
		baseName = M.unitNameMap[normalized] or M.unitNameMap[name] or name
	end

	local foundByBaseName = locale["unit.name." .. tostring(M.normalizeUnitName(baseName))] or locale["unit.name." .. baseName]

	if foundByBaseName then
		return foundByBaseName
	end

	for _, alias in ipairs((M.unitNameAliasKeys or {})[baseName] or {}) do
		local value = locale["unit.name." .. alias]

		if value then
			return value
		end
	end

	return nil
end

function M.translateUnitName(name, lang)
	lang = lang or "ko"

	if type(name) ~= "string" then
		return name
	end

	local base = name
	local inner = name:match("^그림자 (.+)$") or name:match("^ENEMY_(.+)$")

	if inner then
		local display

		if M.enemyNameMap[inner] or M.enemyNameKoMap[inner] or (M.en and M.en["enemy.name." .. inner]) or (M.ko and M.ko["enemy.name." .. inner]) then
			display = M.getEnemyName(inner, nil, lang)
		else
			display = M.translateUnitName(inner, lang)
		end

		return string.format(M.getText("unit_shadow_name_fmt", lang), display)
	end

	if lang == "en" then
		local found = lookup("unit.name." .. tostring(base or ""), lang, nil)

		if found then
			return found
		end

		local paren = trailingParenName(base)

		if paren then
			return M.findUnitName(base, lang) or paren
		end
	end

	local found = M.findUnitName(name, lang)

	if found then
		return found
	end

	name = M.normalizeUnitName(name)

	if not name then
		return name
	end

	local fallback

	if lang == "en" then
		fallback = M.unitNameMap[name] or M.unitNameMap[base] or name
	else
		fallback = name
	end

	if lang ~= "ko" and lang ~= "en" then
		fallback = M.findUnitName(base, "en") or M.unitNameMap[name] or M.unitNameMap[base] or trailingParenName(base) or name
	end

	if lang == "en" then
		fallback = firstNonHangul(fallback, trailingParenName(base) or tostring(base or name or "")) or "Unknown"
	end

	return lookup("unit.name." .. tostring(name), lang, fallback)
end

M.imprintNameMap = {
	chill = "Chill",
	lifesteal = "Lifesteal",
	colossus_descent = "Colossus",
	block = "Block",
	ruin = "Ruin",
	poison = "Poison",
	majesty = "Majesty",
	knockback = "Knockback",
	revival = "Revival",
	bash = "Bash",
	skyward_strike = "Skyward Strike",
	relentless = "Relentless",
	soul_split = "Soul Split",
	overdrive = "Overdrive",
	shadow_clone = "Shadow Clone",
	transfer = "Transfer",
	meteor = "Meteor",
	blind = "Blind",
	earthquake = "Earthquake",
	volley = "Volley",
	enlarge = "Enlarge",
	brace = "Buildup",
	shrink = "Shrink",
	pierce = "Pierce",
	overlord = "Overlord",
	fortify = "Fortify",
	undying_soul = "Undying Soul",
	chain = "Chain",
	execute = "Execute",
	fear = "Fear",
	timeless = "Timeless",
	self_destruct = "Self-Destruct"
}
M.imprintShortDescMap = {
	chill = "Slow",
	lifesteal = "Lifesteal",
	colossus_descent = "Colossus",
	block = "Block",
	ruin = "DoT Aura",
	poison = "Poison",
	majesty = "Debuff Foes",
	knockback = "Knockback",
	revival = "Revive",
	bash = "Stun",
	skyward_strike = "Launch",
	relentless = "Combo Speed",
	soul_split = "Soul Split",
	overdrive = "Kill Boost",
	shadow_clone = "Clone",
	transfer = "Spread",
	meteor = "Cataclysm",
	blind = "Blind",
	earthquake = "AoE Stun",
	volley = "Extra Strike",
	enlarge = "Giant Form",
	brace = "Strike Boost",
	shrink = "Weaken",
	pierce = "Piercing Hit",
	overlord = "Shadow Lord",
	fortify = "DMG Reduce",
	undying_soul = "Soul",
	chain = "Chain Hit",
	execute = "Execute",
	fear = "Panic",
	timeless = "Time Stop",
	self_destruct = "Explosion"
}
M.imprintDescMap = {
	skyward_strike_4 = "Hits have a 12% chance to launch the enemy into the air for 1.1s. When it lands, nearby enemies take 175% {atk.png} damage.",
	knockback_5 = "18% chance on attack: launch target far away",
	skyward_strike_3 = "Hits have a 12% chance to launch the enemy into the air for 1s. When it lands, nearby enemies take 150% {atk.png} damage.",
	knockback_4 = "18% chance on attack: powerfully knock back target",
	skyward_strike_2 = "Hits have a 12% chance to launch the enemy into the air for 0.9s. When it lands, nearby enemies take 130% {atk.png} damage.",
	knockback_3 = "18% chance on attack: push target back far",
	skyward_strike_1 = "Hits have a 12% chance to launch the enemy into the air for 0.8s. When it lands, nearby enemies take 110% {atk.png} damage.",
	knockback_2 = "18% chance on attack: firmly knock back target",
	soul_split_5 = "Basic attack hits pull the enemy's soul out of its body for 5s. Damage dealt to the soul is also dealt to the body.",
	knockback_1 = "18% chance on attack: slightly knock back target",
	soul_split_4 = "Basic attack hits pull the enemy's soul out of its body for 4.5s. Damage dealt to the soul is also dealt to the body.",
	bash_5 = "18% chance on attack: stun target for 1.3s",
	soul_split_3 = "Basic attack hits pull the enemy's soul out of its body for 4s. Damage dealt to the soul is also dealt to the body.",
	bash_4 = "18% chance on attack: stun target for 1.1s",
	soul_split_2 = "Basic attack hits pull the enemy's soul out of its body for 3.5s. Damage dealt to the soul is also dealt to the body.",
	bash_3 = "18% chance on attack: stun target for 0.9s",
	soul_split_1 = "Basic attack hits pull the enemy's soul out of its body for 3s. Damage dealt to the soul is also dealt to the body.",
	bash_2 = "18% chance on attack: stun target for 0.7s",
	shadow_clone_5 = "Summon a clone (75% of this unit's {hp.png}, 90% of its {atk.png}) to fight alongside it for 8s. A new clone appears 2s after the last one is gone.",
	bash_1 = "18% chance on attack: stun target for 0.5s",
	shadow_clone_4 = "Summon a clone (70% of this unit's {hp.png}, 85% of its {atk.png}) to fight alongside it for 8s. A new clone appears 2s after the last one is gone.",
	relentless_5 = "Gain {aspd.png} +6% per consecutive attack (max 6 stacks)",
	shadow_clone_3 = "Summon a clone (65% of this unit's {hp.png}, 80% of its {atk.png}) to fight alongside it for 8s. A new clone appears 2s after the last one is gone.",
	relentless_4 = "Gain {aspd.png} +6% per consecutive attack (max 5 stacks)",
	shadow_clone_2 = "Summon a clone (60% of this unit's {hp.png}, 75% of its {atk.png}) to fight alongside it for 8s. A new clone appears 2s after the last one is gone.",
	relentless_3 = "Gain {aspd.png} +5% per consecutive attack (max 5 stacks)",
	shadow_clone_1 = "Summon a clone (55% of this unit's {hp.png}, 70% of its {atk.png}) to fight alongside it for 8s. A new clone appears 2s after the last one is gone.",
	relentless_2 = "Gain {aspd.png} +5% per consecutive attack (max 4 stacks)",
	meteor_5 = "Basic attacks have a 10% chance to call down a meteor, dealing 300% {atk.png} damage to each of up to 3 nearby enemies. Higher maximum {hp.png} increases the meteor size and blast radius.",
	relentless_1 = "Gain {aspd.png} +4% per consecutive attack (max 4 stacks)",
	meteor_4 = "Basic attacks have a 10% chance to call down a meteor, dealing 270% {atk.png} damage to each of up to 3 nearby enemies. Higher maximum {hp.png} increases the meteor size and blast radius.",
	overdrive_5 = "After defeating an enemy, the next basic attack is empowered by {atk.png} +300%.",
	meteor_3 = "Basic attacks have a 10% chance to call down a meteor, dealing 240% {atk.png} damage to each of up to 3 nearby enemies. Higher maximum {hp.png} increases the meteor size and blast radius.",
	overdrive_4 = "After defeating an enemy, the next basic attack is empowered by {atk.png} +250%.",
	meteor_2 = "Basic attacks have a 10% chance to call down a meteor, dealing 210% {atk.png} damage to each of up to 3 nearby enemies. Higher maximum {hp.png} increases the meteor size and blast radius.",
	overdrive_3 = "After defeating an enemy, the next basic attack is empowered by {atk.png} +200%.",
	meteor_1 = "Basic attacks have a 10% chance to call down a meteor, dealing 180% {atk.png} damage to each of up to 3 nearby enemies. Higher maximum {hp.png} increases the meteor size and blast radius.",
	overdrive_2 = "After defeating an enemy, the next basic attack is empowered by {atk.png} +150%.",
	earthquake_5 = "Attacks have a 12% chance to deal 180% {atk.png} damage to all enemies on the battlefield and stun them.",
	overdrive_1 = "After defeating an enemy, the next basic attack is empowered by {atk.png} +100%.",
	earthquake_4 = "Attacks have a 12% chance to deal 160% {atk.png} damage to all enemies on the battlefield and stun them.",
	transfer_5 = "On attack, 30% of the damage dealt spreads to 3 other nearby enemies.",
	earthquake_3 = "Attacks have a 12% chance to deal 140% {atk.png} damage to all enemies on the battlefield and stun them.",
	transfer_4 = "On attack, 40% of the damage dealt spreads to 2 other nearby enemies.",
	earthquake_2 = "Attacks have a 12% chance to deal 120% {atk.png} damage to all enemies on the battlefield and stun them.",
	transfer_3 = "On attack, 35% of the damage dealt spreads to 2 other nearby enemies.",
	earthquake_1 = "Attacks have a 12% chance to deal 100% {atk.png} damage to all enemies on the battlefield and stun them.",
	transfer_2 = "On attack, 40% of the damage dealt spreads to 1 other nearby enemy.",
	execute_5 = "On hit, instantly kills enemies at 18% {hp.png} or less.",
	transfer_1 = "On attack, 30% of the damage dealt spreads to 1 other nearby enemy.",
	execute_4 = "On hit, instantly kills enemies at 16% {hp.png} or less.",
	blind_5 = "16% chance on attack: blind target for 1.3s (attacks miss)",
	execute_3 = "On hit, instantly kills enemies at 14% {hp.png} or less.",
	blind_4 = "16% chance on attack: blind target for 1s (attacks miss)",
	execute_2 = "On hit, instantly kills enemies at 12% {hp.png} or less.",
	blind_3 = "16% chance on attack: blind target for 0.8s (attacks miss)",
	execute_1 = "On hit, instantly kills enemies at 10% {hp.png} or less.",
	blind_2 = "16% chance on attack: blind target for 0.6s (attacks miss)",
	blind_1 = "16% chance on attack: blind target for 0.4s (attacks miss)",
	volley_5 = "Every 3rd basic attack immediately strikes the same target again for {atk.png} 130% damage.",
	volley_4 = "Every 3rd basic attack immediately strikes the same target again for {atk.png} 100% damage.",
	volley_3 = "Every 3rd basic attack immediately strikes the same target again for {atk.png} 80% damage.",
	volley_2 = "Every 3rd basic attack immediately strikes the same target again for {atk.png} 60% damage.",
	volley_1 = "Every 3rd basic attack immediately strikes the same target again for {atk.png} 40% damage.",
	brace_5 = "After a basic attack, the next basic attack is empowered by {atk.png} +80%.",
	brace_4 = "After a basic attack, the next basic attack is empowered by {atk.png} +65%.",
	brace_3 = "After a basic attack, the next basic attack is empowered by {atk.png} +50%.",
	brace_2 = "After a basic attack, the next basic attack is empowered by {atk.png} +35%.",
	brace_1 = "After a basic attack, the next basic attack is empowered by {atk.png} +25%.",
	pierce_5 = "Basic attacks pierce up to 3 additional targets, dealing {atk.png} 35% damage.",
	pierce_4 = "Basic attacks pierce up to 2 additional targets, dealing {atk.png} 45% damage.",
	pierce_3 = "Basic attacks pierce up to 2 additional targets, dealing {atk.png} 35% damage.",
	pierce_2 = "Basic attacks pierce up to 1 additional target, dealing {atk.png} 35% damage.",
	pierce_1 = "Basic attacks pierce up to 1 additional target, dealing {atk.png} 25% damage.",
	fortify_5 = "DMG taken -34%",
	fortify_4 = "DMG taken -31%",
	fortify_3 = "DMG taken -27%",
	fortify_2 = "DMG taken -22%",
	fortify_1 = "DMG taken -15%",
	enlarge_5 = "When hit: 15% chance to become Giant for 5s, gaining +40% max {hp.png} and +35% {atk.png}.",
	enlarge_4 = "When hit: 15% chance to become Giant for 4.5s, gaining +38% max {hp.png} and +33% {atk.png}.",
	enlarge_3 = "When hit: 15% chance to become Giant for 4s, gaining +35% max {hp.png} and +30% {atk.png}.",
	enlarge_2 = "When hit: 15% chance to become Giant for 3.5s, gaining +32% max {hp.png} and +27% {atk.png}.",
	enlarge_1 = "When hit: 15% chance to become Giant for 3s, gaining +30% max {hp.png} and +25% {atk.png}.",
	shrink_5 = "On basic attack, has a 20% chance to shrink the enemy for 3 seconds. Shrunk enemies have {atk.png} -40%, and their {aspd.png} becomes slower than this unit.",
	shrink_4 = "On basic attack, has a 16% chance to shrink the enemy for 3 seconds. Shrunk enemies have {atk.png} -35%, and their {aspd.png} becomes slower than this unit.",
	shrink_3 = "On basic attack, has a 14% chance to shrink the enemy for 3 seconds. Shrunk enemies have {atk.png} -30%, and their {aspd.png} becomes slower than this unit.",
	shrink_2 = "On basic attack, has a 12% chance to shrink the enemy for 3 seconds. Shrunk enemies have {atk.png} -25%, and their {aspd.png} becomes slower than this unit.",
	timeless_5 = "18% chance on attack: stop time for 6s",
	shrink_1 = "On basic attack, has a 10% chance to shrink the enemy for 3 seconds. Shrunk enemies have {atk.png} -20%, and their {aspd.png} becomes slower than this unit.",
	timeless_4 = "15% chance on attack: stop time for 5s",
	chill_5 = "On attack: reduces the target's {aspd.png} and {spd.png} by 45% for 2s (half against bosses).",
	timeless_3 = "12% chance on attack: stop time for 4s",
	chill_4 = "On attack: reduces the target's {aspd.png} and {spd.png} by 40% for 2s (half against bosses).",
	timeless_2 = "10% chance on attack: stop time for 3.5s",
	chill_3 = "On attack: reduces the target's {aspd.png} and {spd.png} by 35% for 2s (half against bosses).",
	timeless_1 = "8% chance on attack: stop time for 3s",
	chill_2 = "On attack: reduces the target's {aspd.png} and {spd.png} by 30% for 2s (half against bosses).",
	undying_soul_5 = "On death: remain in battle as a Soul (80% {atk.png})",
	chill_1 = "On attack: reduces the target's {aspd.png} and {spd.png} by 25% for 2s (half against bosses).",
	undying_soul_4 = "On death: remain in battle as a Soul (70% {atk.png})",
	chain_5 = "On hit: chain to 5 nearest enemies",
	undying_soul_3 = "On death: remain in battle as a Soul (60% {atk.png})",
	chain_4 = "On hit: chain to 4 nearest enemies",
	undying_soul_2 = "On death: remain in battle as a Soul (50% {atk.png})",
	chain_3 = "On hit: chain to 3 nearest enemies",
	undying_soul_1 = "On death: remain in battle as a Soul (40% {atk.png})",
	chain_2 = "On hit: chain to 2 nearest enemies",
	overlord_5 = "Turn up to 4 slain enemies into followers with +50% {hp.png} and {atk.png}. Boss followers get no bonus and stay only until the next boss fight.",
	chain_1 = "On hit: chain to 1 nearest enemy",
	overlord_4 = "Turn up to 4 slain enemies into followers with +25% {hp.png} and {atk.png}. Boss followers get no bonus and stay only until the next boss fight.",
	fear_5 = "Hits have a 25% chance to make the target flee in fear for 1.2s.",
	overlord_3 = "Turn up to 4 slain enemies into followers. Boss followers stay only until the next boss fight.",
	fear_4 = "Hits have a 22% chance to make the target flee in fear for 1.1s.",
	overlord_2 = "Turn up to 3 slain enemies into followers. Boss followers stay only until the next boss fight.",
	fear_3 = "Hits have a 19% chance to make the target flee in fear for 1s.",
	overlord_1 = "Turn up to 2 slain enemies into followers. Boss followers stay only until the next boss fight.",
	fear_2 = "Hits have a 17% chance to make the target flee in fear for 0.9s.",
	colossus_descent_5 = "Summon a Colossus ({hp.png} 400%, {atk.png} 90%). Knockback stuns 0.8s",
	fear_1 = "Hits have a 15% chance to make the target flee in fear for 0.8s.",
	colossus_descent_4 = "Summon a Colossus ({hp.png} 340%, {atk.png} 75%). Knockback stuns 0.6s",
	self_destruct_5 = "On death, explodes, dealing 100% of its max {hp.png} to each nearby enemy and stunning them for 1s.",
	colossus_descent_3 = "Summon a Colossus ({hp.png} 300%, {atk.png} 60%). Knockback stuns 0.4s",
	self_destruct_4 = "On death, explodes, dealing 90% of its max {hp.png} to each nearby enemy and stunning them for 1s.",
	colossus_descent_2 = "Summon a Colossus ({hp.png} 240%, {atk.png} 50%)",
	self_destruct_3 = "On death, explodes, dealing 80% of its max {hp.png} to each nearby enemy and stunning them for 1s.",
	colossus_descent_1 = "Summon a Colossus ({hp.png} 200%, {atk.png} 40%)",
	self_destruct_2 = "On death, explodes, dealing 70% of its max {hp.png} to each nearby enemy and stunning them for 1s.",
	ruin_5 = "Presence: all enemies take 20% {atk.png} as DoT/sec",
	self_destruct_1 = "On death, explodes, dealing 60% of its max {hp.png} to each nearby enemy and stunning them for 1s.",
	ruin_4 = "Presence: all enemies take 16% {atk.png} as DoT/sec",
	lifesteal_5 = "Recover 12% of dmg dealt as HP",
	ruin_3 = "Presence: all enemies take 12% {atk.png} as DoT/sec",
	lifesteal_4 = "Recover 10% of dmg dealt as HP",
	ruin_2 = "Presence: all enemies take 9% {atk.png} as DoT/sec",
	lifesteal_3 = "Recover 8% of dmg dealt as HP",
	ruin_1 = "Presence: all enemies take 6% {atk.png} as DoT/sec",
	lifesteal_2 = "Recover 6% of dmg dealt as HP",
	majesty_5 = "Presence: all enemies -42% {atk.png}, -45% Max {hp.png}",
	lifesteal_1 = "Recover 4% of dmg dealt as HP",
	majesty_4 = "Presence: all enemies -35% {atk.png}, -38% Max {hp.png}",
	block_5 = "30% chance to block incoming attacks",
	majesty_3 = "Presence: all enemies -27% {atk.png}, -30% Max {hp.png}",
	block_4 = "26% chance to block incoming attacks",
	majesty_2 = "Presence: all enemies -20% {atk.png}, -23% Max {hp.png}",
	block_3 = "22% chance to block incoming attacks",
	majesty_1 = "Presence: all enemies -12% {atk.png}, -15% Max {hp.png}",
	block_2 = "18% chance to block incoming attacks",
	revival_5 = "Revive once at 80% {hp.png} with +40% {atk.png} for 16s",
	block_1 = "15% chance to block incoming attacks",
	revival_4 = "Revive once at 70% {hp.png} with +35% {atk.png} for 14s",
	poison_5 = "25% chance on attack: poison the target for 5s, dealing 2% of its max {hp.png} every 0.5s",
	revival_3 = "Revive once at 60% {hp.png} with +30% {atk.png} for 12s",
	poison_4 = "25% chance on attack: poison the target for 4s, dealing 1.8% of its max {hp.png} every 0.5s",
	revival_2 = "Revive once at 50% {hp.png} with +25% {atk.png} for 10s",
	poison_3 = "25% chance on attack: poison the target for 3s, dealing 1.6% of its max {hp.png} every 0.5s",
	revival_1 = "Revive once at 40% {hp.png} with +20% {atk.png} for 8s",
	poison_2 = "25% chance on attack: poison the target for 2.5s, dealing 1.4% of its max {hp.png} every 0.5s",
	skyward_strike_5 = "Hits have a 12% chance to launch the enemy into the air for 1.2s. When it lands, nearby enemies take 200% {atk.png} damage.",
	poison_1 = "25% chance on attack: poison the target for 2s, dealing 1.2% of its max {hp.png} every 0.5s"
}
M.randomOptionNameMap = {
	["17"] = "Lone Wolf",
	["11"] = "Blood Pact",
	["18"] = "Emergency Fund",
	["10"] = "Battle Fervor",
	["19"] = "Base Guardian",
	["09"] = "Blood Rage",
	["20"] = "Reckoning Day",
	["08"] = "Berserk",
	["21"] = "Boss Slayer",
	["07"] = "Undying",
	["22"] = "Skill Acceleration",
	["06"] = "Kill Haste",
	["23"] = "Calculated Luck",
	["05"] = "Finishing Blow",
	["24"] = "Combat Experience",
	["04"] = "Opening Strike",
	["25"] = "Predatory Instinct",
	["03"] = "Reflex",
	["26"] = "Versatile",
	["02"] = "Survival Instinct",
	["27"] = "Opportunity Strikes",
	["01"] = "Battle Instinct",
	["28"] = "Rapid Strikes",
	["16"] = "Kill Recovery",
	["29"] = "Anchored Stance",
	["15"] = "Combat Shift",
	["30"] = "Chain Casting",
	["14"] = "Leadership",
	["31"] = "Bounty",
	["13"] = "Golden Egg",
	["32"] = "Heavyweight",
	["12"] = "Packed Lunch"
}
M.randomOptionEffectMap = {
	["17"] = "If there are no other allies of the same class: {atk.png} +8~16%, damage taken -3~7%",
	["11"] = "{atk.png} +4~8% per fallen ally",
	["18"] = "On absorb: {gold.png} +50~250",
	["10"] = "Every 2s after combat begins: {atk.png} +3~7% per stack (max 5 stacks)",
	["19"] = "Prioritize enemies near the base and deal {atk.png} +15~35% damage to that enemy",
	["09"] = "Missing HP grants up to {atk.png} +25~45%",
	["20"] = "{atk.png} +30~50% in Judgment Wave",
	["08"] = "{atk.png} +18~32% / Damage Taken +10~18%",
	["21"] = "{atk.png} +30~50% in Boss Wave",
	["07"] = "On death: survive once for 1s at 1 {hp.png}",
	["22"] = "Active skill cooldown -8~16%",
	["06"] = "On kill: {aspd.png} +15~35% for 5s",
	["23"] = "Every 2 nudges or blasts that create a new winning line grant {atk.png} +1%.",
	["05"] = "Last enemy {atk.png} +15~35%",
	["24"] = "Every 10 enemies killed: basic attack damage +1%.",
	["04"] = "First attack {atk.png} +25~45%",
	["25"] = "Basic attacks prioritize the attackable enemy with the lowest current {hp.png}.",
	["03"] = "{aspd.png} +4~8%",
	["26"] = "Receives the effects of every class's basic training manuals you own, regardless of its own class.",
	["02"] = "{hp.png} +8~12%",
	["27"] = "Basic attack damage +15~35% against debuffed enemies.",
	["01"] = "{atk.png} +6~10%",
	["28"] = "{aspd.png} +40%. {atk.png} -30%.",
	["16"] = "On kill, restore 4~8% of max {hp.png}. Up to 3 times per battle",
	["29"] = "Cannot move voluntarily. {dist.png} +40, {atk.png} +15%.",
	["15"] = "Above 50% HP: {atk.png} +20%. At 50% HP or below: Damage Taken -20%",
	["30"] = "Kills with an attack skill reduce its remaining cooldown by 15~35%. Once per cast.",
	["14"] = "This unit doesn't count toward max units",
	["31"] = "Gain {gold.png} +5~9 for each enemy killed.",
	["13"] = "On absorb: {essence.png} +1~5",
	["32"] = "Occupies 2 unit slots. {hp.png} +50%, {atk.png} +35%.",
	["12"] = "On absorb: Absorb LV +1~5"
}

function M.getRandomOptionEffect(id, fallbackText, lang, progress)
	lang = lang or "ko"

	if not id then
		return lang == "en" and firstNonHangul(fallbackText, "") or fallbackText
	end

	local idStr = tostring(id)
	local fallback = fallbackText

	if lang == "en" then
		fallback = M.randomOptionEffectMap[idStr] or fallbackText
	end

	if lang == "en" then
		fallback = firstNonHangul(fallback, "")
	end

	local result = lookup("random_option.effect." .. idStr, lang, fallback)

	if idStr == "23" and progress then
		local totalFormat = lookup("random_option.calculated_luck_total", lang, lang == "en" and "Accumulated: {atk.png} +%d%%" or "누적: {atk.png} +%d%%")
		local totalValue, progressValue = require("src.data.randomoption").getCalculatedLuckProgress(progress)
		local progressFormat = lookup("random_option.calculated_luck_progress", lang, lang == "en" and "Progress to next increase: %d / 2" or "다음 성장까지 %d / 2")

		result = result .. "\n" .. string.format(totalFormat, totalValue) .. "\n" .. string.format(progressFormat, progressValue)
	elseif idStr == "24" and progress then
		local totalValue, progressValue = require("src.data.randomoption").getCombatExperienceProgress(progress)
		local totalFormat = lookup("random_option.combat_experience_total", lang, lang == "en" and "Basic attack damage +%d%%" or "기본 공격 피해 +%d%%")
		local progressFormat = lookup("random_option.combat_experience_progress", lang, lang == "en" and "Progress to next increase: %d / 10" or "다음 성장까지 %d / 10")

		result = result .. "\n" .. string.format(totalFormat, totalValue) .. "\n" .. string.format(progressFormat, progressValue)
	end

	return result
end

-- 随机词条文本里的数值区间替换: 先在文本里定位 "数字 ~ 数字" 形式的区间,
-- 再把区间整体换成给定的数值 (applyRandomOptionVariant 用)
local DASH_VARIANTS = {
	"~",
	"～",
	"–",
	"—"
}

local function findNumberRange(text)
	local bestStart, bestEnd = nil, nil

	for _, dash in ipairs(DASH_VARIANTS) do
		local s, e = text:find("[%+%-]?%d*%.?%d+%s*" .. dash .. "%s*[%+%-]?%d*%.?%d+%%?")

		if s and (not bestStart or s < bestStart) then
			bestEnd = e
			bestStart = s
		end
	end

	return bestStart, bestEnd
end

local function replaceNumberInText(text, value)
	if value == nil then
		return text
	end

	value = tostring(value)

	if text == "" then
		return value
	end

	local startPos, endPos = findNumberRange(text)

	if not startPos then
		return text
	end

	local segment = text:sub(startPos, endPos)

	if segment:sub(-1) == "%" and not value:find("%", 1, true) then
		value = value .. "%"
	end

	if not segment:find("^[%+%-]") then
		value = value:gsub("^[%+%-]", "")
	end

	return text:sub(1, startPos - 1) .. value .. text:sub(endPos + 1)
end

-- 把随机词条的数值 (value, 然后 damageReduction/dmgTaken) 填进效果文本的区间里
function M.applyRandomOptionVariant(text, stats)
	text = tostring(text or "")

	if type(stats) ~= "table" then
		return text
	end

	return replaceNumberInText(replaceNumberInText(text, stats.value), stats.damageReduction or stats.dmgTaken)
end

M.gradeLabelMap = {
	special = "Special",
	normal = "Normal",
	legendary = "Legendary",
	prism = "Prism",
	rare = "Rare",
	advanced = "Advanced"
}

function M.getGradeLabel(grade, fallback, lang)
	lang = lang or "ko"

	if not grade then
		return fallback
	end

	local fb = fallback

	if lang == "en" then
		fb = M.gradeLabelMap[grade] or fallback
	end

	if lang == "en" then
		fb = firstNonHangul(fb, tostring(grade))
	end

	return lookup("grade.label." .. tostring(grade), lang, fb)
end

function M.spawnChanceText(slot, lang)
	if type(slot) ~= "table" then
		slot = {}
	end

	local chance = tonumber(slot.gradeChance)
	local hasChance = chance and chance > 0

	if slot.grade == "prism" and slot.sandboxForcedGrade ~= true and not hasChance and slot.goldenLeverUpgrade ~= true then
		return M.getText("spawn_jackpot_only", lang)
	end

	if not chance or chance < 0 then
		return ""
	end

	local percent = chance * 100

	if math.abs(percent - math.floor(percent + 0.5)) < 1e-09 then
		return string.format("%d%%", math.floor(percent + 0.5))
	end

	if percent < 1 then
		return string.format("%.2f", percent):gsub("0+$", ""):gsub("%.$", "") .. "%"
	end

	return string.format("%.1f%%", percent)
end

function M.getImprintName(id, fallback, lang)
	lang = lang or "ko"

	if not id then
		return lang == "en" and firstNonHangul(fallback, "") or fallback
	end

	local idStr = tostring(id)
	local fb = fallback

	if lang == "en" then
		fb = M.imprintNameMap[id] or M.randomOptionNameMap[idStr] or fallback
	end

	if lang == "en" then
		fb = firstNonHangul(fb, idStr)
	end

	return lookup("imprint.name." .. idStr, lang, lookup("random_option.name." .. idStr, lang, fb))
end

function M.getImprintShortDesc(id, fallback, lang)
	lang = lang or "ko"

	if not id then
		return lang == "en" and firstNonHangul(fallback, "") or fallback
	end

	local idStr = tostring(id)
	local fb = fallback

	if lang == "en" then
		fb = M.imprintShortDescMap[id] or fallback
	end

	if lang == "en" then
		fb = firstNonHangul(fb, "")
	end

	return lookup("imprint.short." .. idStr, lang, fb)
end

function M.getImprintDesc(id, level, fallback, lang)
	lang = lang or "ko"

	if not id then
		return lang == "en" and firstNonHangul(fallback, "") or fallback
	end

	local key = tostring(id) .. "_" .. tostring(tonumber(level) or 1)
	local fb = fallback

	if lang == "en" then
		fb = M.imprintDescMap[key] or fallback
	end

	if lang == "en" then
		fb = firstNonHangul(fb, "")
	end

	return lookup("imprint.desc." .. key, lang, fb)
end

function M.getText(key, lang)
	return lookup(key, lang or "ko", key)
end

function M.pluralCategory(n, lang)
	n = math.floor(math.abs(tonumber(n) or 0))
	lang = lang or "ko"

	if lang == "ru" or lang == "pl" then
		local mod10 = n % 10
		local mod100 = n % 100

		if (lang == "ru" and mod10 == 1 and mod100 ~= 11) or (lang == "pl" and n == 1) then
			return "one"
		end

		if mod10 >= 2 and mod10 <= 4 and not (mod100 >= 12 and mod100 <= 14) then
			return "few"
		end

		return "many"
	end

	if lang == "fr" or lang == "pt" then
		return n <= 1 and "one" or "other"
	end

	if lang == "en" or lang == "de" or lang == "it" or lang == "es" or lang == "tr" then
		return n == 1 and "one" or "other"
	end

	return "other"
end

function M.getPlural(key, count, lang)
	lang = lang or "ko"

	local text = M[lang] and M[lang][key .. "_" .. M.pluralCategory(count, lang)]

	if not text then
		text = lookup(key .. "_other", lang, key .. "_other")
	end

	local textStr = tostring(text)

	return textStr:gsub("{n}", tostring(count)), textStr
end

function M.getAwakeningText(data, stage, field, subkey, lang)
	lang = lang or "ko"

	local node = stage

	if subkey then
		node = stage.stages[subkey] or stage
	end

	local fallback = (node and node[field]) or ""

	if field == "name" and lang == "ko" then
		fallback = stage.english or fallback
	end

	return lookup("awakening." .. data.version .. "." .. stage.id .. "." .. (subkey and subkey .. "." or "") .. field, lang, fallback)
end

function M.getSkillName(id, fallback, lang)
	lang = lang or "ko"

	if not id then
		return lang == "en" and firstNonHangul(fallback, "") or fallback
	end

	local fb = fallback

	if lang == "en" then
		fb = firstNonHangul(fallback, tostring(id)) or fallback
	end

	return lookup("skill.name." .. tostring(id), lang, fb)
end

function M.getSkillDesc(id, fallback, lang)
	lang = lang or "ko"

	if not id then
		return lang == "en" and firstNonHangul(fallback, "") or fallback
	end

	local fb = fallback

	if lang == "en" then
		fb = firstNonHangul(fallback, "") or fallback
	end

	return lookup("skill.desc." .. tostring(id), lang, fb)
end

M.questNameMap = {
	same_unit_4 = "Own 4 of the Same Unit",
	advanced_promotion = "Promote a Unit Using Only Advanced+ Units",
	essence_15_total = "Reach 15 Essence",
	no_shop_5_waves = "Don't Use the Shop for 5 Waves",
	spin_20_total = "Spin the Slot Machine 20 Times",
	no_item_5_waves = "Don't Use Items for 5 Waves",
	spin_6_in_one_round = "Spin 6 Times in One Round",
	ranged_units_only = "Keep Only Ranged Units",
	no_nudge_5_waves = "Don't Use Nudge for 5 Waves",
	win_with_5_or_fewer_units = "Win with 5 or Fewer Units",
	no_absorb_5_waves = "Survive 5 Waves Without Absorbing",
	clutch_win = "Win a Spin in the Last 2 Seconds Before Battle",
	normal_units_only_5_waves = "Use Only Normal Units for 5 Waves",
	reach_wave_10_no_3_star = "Reach Wave 10 Without Any 3-Star Units",
	spin_35_total = "Spin the Slot Machine 35 Times",
	spin_60_total = "Spin the Slot Machine 60 Times",
	absorb_3_unique_symbols = "Absorb 3 Different Unit Types into One Unit",
	win_with_1_hp = "Win a Wave with 1 HP",
	win_with_last_unit = "Win with Only 1 Unit Remaining",
	normal_units_only_judgement = "Clear a Judgment Wave with Only Normal Units",
	wave_death_limit_1 = "Lose 1 or Fewer Units in a Wave",
	win_with_one_4_star = "Win a Wave with a Single 4-Star+ Unit",
	rank_up_to_2 = "Promote a Unit to 2-Star",
	win_with_3_or_fewer_units = "Win with 3 or Fewer Units",
	unit_with_3_imprints = "Own a Unit with 3+ Imprints",
	["3_units_absorbed_once"] = "Absorb at Least Once into 3 Different Units",
	absorb_5 = "Absorb 5 Times",
	unique_unit_4 = "Own 4 Different Unit Types"
}

M.ko.quest_status_complete = "수령"
M.ko.quest_status_incomplete = "미완료"
M.ko.quest_status_locked = "닫힘"
M.en.quest_status_complete = "Claim"
M.en.quest_status_incomplete = "Incomplete"
M.en.quest_status_locked = "Locked"

function M.getQuestName(id, fallback, lang)
	lang = lang or "ko"

	if not id then
		return lang == "en" and firstNonHangul(fallback, "") or fallback
	end

	local fb = fallback

	if lang == "en" then
		fb = M.questNameMap[id] or fallback
	end

	if lang == "en" then
		fb = firstNonHangul(fb, tostring(id))
	end

	return lookup("quest.name." .. tostring(id), lang, fb)
end

M.stoneNameMap = {
	ConstellationStone = "Constellation Stone",
	BreezeStone = "Breeze Stone",
	GambitStone = "Gambit Stone",
	OriginStone = "Origin Stone",
	BlessingStone = "Blessing Stone",
	EclipseStone = "Eclipse Stone",
	MasteryStone = "Mastery Stone",
	GalaxyStone = "Galaxy Stone",
	OmenStone = "Omen Stone",
	RiftStone = "Rift Stone",
	MileStone = "MileStone",
	ZenithStone = "Zenith Stone",
	SpecialStone = "Special Stone",
	SanctumStone = "Sanctum Stone",
	TwinStone = "Twin Stone"
}
M.stoneDescMap = {
	ConstellationStone = "Summon 3 units.",
	BreezeStone = "",
	GambitStone = "",
	OriginStone = "",
	BlessingStone = "",
	EclipseStone = "",
	MasteryStone = "{pwr.png}2: Summon 1 unit.\nChoose between 2 subclasses.",
	GalaxyStone = "{pwr.png}3: Summon 1 unit.\nChoose between 2 subclasses.",
	OmenStone = "Choose 1 of 3 units.",
	RiftStone = "",
	MileStone = "",
	ZenithStone = "",
	SpecialStone = "",
	SanctumStone = "",
	TwinStone = "Summon 2 units."
}

function M.getStoneName(id, fallback, lang)
	lang = lang or "ko"

	if not id then
		return lang == "en" and firstNonHangul(fallback, "") or fallback
	end

	local fb = fallback

	if lang == "en" then
		fb = M.stoneNameMap[id] or fallback
	end

	if lang == "en" then
		fb = firstNonHangul(fb, tostring(id))
	end

	return lookup("stone.name." .. tostring(id), lang, fb)
end

function M.getStoneDesc(id, fallback, lang)
	lang = lang or "ko"

	if not id then
		return lang == "en" and firstNonHangul(fallback, "") or fallback
	end

	local fb = fallback

	if lang == "en" then
		fb = M.stoneDescMap[id] or fallback
	end

	if lang == "en" then
		fb = firstNonHangul(fb, "")
	end

	return lookup("stone.desc." .. tostring(id), lang, fb)
end

M.coreNameMap = {
	Calmcore = "Calmcore",
	ReverseShell = "Reverse Shell",
	EntropySpoon = "Entropy Spoon",
	OracleSigil = "Oracle's Sigil",
	StellarBlessing = "Stellar Blessing",
	MirageGoblet = "Mirage Goblet",
	Prosperfang = "Prosperfang",
	Resonoscope = "Resonoscope",
	EchoMirror = "Echo Mirror",
	Wishlamp = "Wishlamp",
	Fatecore = "Fatecore",
	Triggerchest = "Triggerchest",
	Revoltail = "Revoltail",
	Rushtrail = "Rushtrail",
	Aetherforge = "Aetherforge",
	Firstflag = "Firstflag",
	Harmoncore = "Harmoncore",
	PurusaVerdict = "Purusa's Verdict",
	Chainshroom = "Chainshroom",
	LuckyCharm = "Lucky Charm"
}
M.coreDescMap = {
	Calmcore = "After 3 consecutive spin failures, the next spin's reward is doubled.",
	ReverseShell = "After 3 consecutive spin failures, the next spin is guaranteed to win.",
	EntropySpoon = "On spin fail, 10% chance to automatically re-roll.",
	OracleSigil = "Every 6th spin has a jackpot chance of 1%.",
	StellarBlessing = "On 2 consecutive wins, each unit on the next spin has a 2% chance to appear as a Prism unit.",
	MirageGoblet = "For 3 spins after a jackpot, the chance of the same symbol appearing consecutively +5%.",
	Prosperfang = "After 3 consecutive wins, units spawned on the next spin gain +10% stats.",
	Resonoscope = "When 3+ rows match the same symbol, next spin's jackpot chance +3%. (Once per wave.)",
	EchoMirror = "On each spin, every unit has a 10% chance to be summoned once more.",
	Wishlamp = "On jackpot, next spin has a 10% chance to trigger a chain jackpot.",
	Fatecore = "After 3 consecutive fails, next spin's win chance +60%.",
	Triggerchest = "At the end of every wave, gain 1 free spin.",
	Revoltail = "Each spin fail increases next spin's win chance by +5%. (Max +25%; resets on win.)",
	Rushtrail = "Each consecutive win increases next spin's win chance by +6%. (Max +30%; resets on fail.)",
	Aetherforge = "All spins' base win chance +5%.",
	Firstflag = "When the first spin of each round fails, next spin's win chance +25%.",
	Harmoncore = "After 3 consecutive spin failures, next spin's win chance +30%.",
	PurusaVerdict = "First spin of each round: win chance +15%, jackpot chance +0.4%.",
	Chainshroom = "On 2 consecutive wins, 1 unit from that spin is summoned once more.",
	LuckyCharm = "On spin fail, next spin's win chance +8%. Max 3 stacks; resets on win."
}

function M.getCoreName(id, fallback, lang)
	lang = lang or "ko"

	if not id then
		return lang == "en" and firstNonHangul(trailingParenName(fallback) or fallback, "Core") or fallback
	end

	local fb = fallback

	if lang == "en" then
		fb = M.coreNameMap[id] or trailingParenName(fallback) or fallback
	end

	if lang == "en" then
		fb = firstNonHangul(fb, tostring(id))
	end

	return lookup("core.name." .. tostring(id), lang, fb)
end

-- 把核心描述里的 {key} 占位符换成 src.game.cores 给出的数值
function M.formatCoreDesc(coreId, desc)
	if type(desc) ~= "string" or not desc:find("{%w+}") then
		return desc
	end

	local ok, cores = pcall(require, "src.game.cores")
	local values

	if ok and type(cores) == "table" and cores.descValues then
		values = cores.descValues(coreId)
	end

	if not values then
		return desc
	end

	return (desc:gsub("{(%w+)}", function(key)
		if values[key] ~= nil then
			return tostring(values[key])
		end
	end))
end

function M.getCoreDesc(id, fallback, lang)
	lang = lang or "ko"

	if not id then
		return lang == "en" and firstNonHangul(fallback, "") or fallback
	end

	local fb = fallback

	if lang == "en" then
		fb = M.coreDescMap[id] or fallback
	end

	if lang == "en" then
		fb = firstNonHangul(fb, "")
	end

	return M.formatCoreDesc(id, lookup("core.desc." .. tostring(id), lang, fb))
end

function M.getCoreTrigger(id, fallback, lang)
	lang = lang or "ko"

	if not id then
		return lang == "en" and firstNonHangul(fallback, "") or fallback
	end

	return lookup("core.trigger." .. tostring(id), lang, lang == "en" and firstNonHangul(fallback, "") or fallback)
end

M.itemNameMap = {
	["72"] = "Drowned Scepter",
	["27"] = "Tunnel",
	["70"] = "Ancient Boomerang",
	["68"] = "Mud Armor",
	["25"] = "Guardian Blades",
	["67"] = "Hardening Powder",
	["24"] = "Guardian Totem",
	["66"] = "Wasteland Camel",
	["23"] = "Overflowing Chalice",
	["65"] = "Broken Piper Mask",
	["64"] = "Spiked Buckler",
	["61"] = "Rusty Blade",
	["20"] = "Command Banner",
	["45"] = "Peddler’s Pack",
	["48"] = "Burning Heart",
	["18"] = "Tense String",
	["40"] = "Magic Circle",
	["17"] = "Ricochet Stone",
	["16"] = "Solitary Oath",
	["15"] = "Scatter Scope",
	["14"] = "Oath Helm",
	["38"] = "Volley Manual",
	["11"] = "Healing Spring",
	["37"] = "Shield Manual",
	["10"] = "Ankle Trap",
	["36"] = "Duelist Manual",
	["09"] = "Vanguard Drum",
	["35"] = "Cavalry Manual",
	["08"] = "Cursed Mushroom",
	["34"] = "Mage Manual",
	["07"] = "Dust Cloak",
	["33"] = "Spearman Manual",
	["06"] = "Frontline Armor",
	["05"] = "Hunter’s Lens",
	["57"] = "Crossfire Flare",
	["04"] = "Broken Shield",
	["03"] = "First Aid",
	["84"] = "Rift Star",
	["02"] = "Sturdy Shield",
	["83"] = "Dark Hood",
	["01"] = "Sturdy Fist",
	["82"] = "Gale Sword",
	["32"] = "Archer Manual",
	["79"] = "Magnet Boots",
	["31"] = "Warrior Manual",
	["78"] = "Blast Shield",
	["76"] = "Demon Pact",
	["29"] = "Wooden Watchtower",
	["75"] = "Brimstone Gust",
	["28"] = "Reaper’s Hourglass"
}
M.itemEffectFnMap = {
	["01"] = function (slot0)
		return string.format("All allies basic attack damage +%d%%. (Lv.%d)", ({
			6,
			9,
			12
		})[math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))] or 12, slot0)
	end,
	["02"] = function (slot0)
		return string.format("At battle start, all allies gain a shield equal to %d%% of max {hp.png}. Lasts 5 seconds after the first hit. (Lv.%d)", ({
			8,
			12,
			16
		})[math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))] or 16, slot0)
	end,
	["03"] = function (slot0)
		return string.format("Once per battle, instantly heals the first ally to fall to 30%% {hp.png} or less for %d%% of max {hp.png}. (Lv.%d)", ({
			20,
			28,
			36
		})[math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))] or 36, slot0)
	end,
	["04"] = function (slot0)
		return string.format("When an ally's shield breaks, one other ally with the lowest {hp.png} percentage gains a shield of %d%% of max {hp.png}. (Lv.%d)", ({
			6,
			9,
			12
		})[math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))] or 12, slot0)
	end,
	["05"] = function (slot0)
		return string.format("If a ranged basic attack's target dies while the projectile is in flight, it tracks another enemy and deals %d%% bonus damage. (Lv.%d)", ({
			20,
			35,
			50
		})[math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))] or 50, slot0)
	end,
	["06"] = function (slot0)
		return string.format("The ally placed furthest forward takes %d%% less damage. (Lv.%d)", ({
			10,
			15,
			20
		})[math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))] or 20, slot0)
	end,
	["07"] = function (slot0)
		if (({
			1,
			2,
			3,
			4
		})[math.max(1, math.min(tonumber(slot0 or 1) or 1, 4))] or 3) == 1 then
			return string.format("Each battle, ranged allies completely block the first enemy ranged basic attack that hits them. (Lv.%d)", slot0)
		end

		return string.format("Each battle, ranged allies completely block the first %d enemy ranged basic attacks that hit them. (Lv.%d)", slot1, slot0)
	end,
	["08"] = function (slot0)
		return string.format("Once per battle, when there are 6+ enemies, all enemies take %d%% of current {hp.png}. (Lv.%d)", ({
			5,
			7,
			9
		})[math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))] or 9, slot0)
	end,
	["09"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))

		return string.format("The drum sounds on the first enemy kill. All allies' next basic attack deals %d%% more damage. (Lv.%d)", ({
			25,
			40,
			55
		})[slot0], slot0)
	end,
	["10"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))

		return string.format("The first basic attack to hit each moving enemy roots them for %.1fs. (Lv.%d)", ({
			0.8,
			1.2,
			1.6
		})[slot0], slot0)
	end,
	["11"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))

		return string.format("A spring rises in your camp. Allies standing in it recover %.1f%% of max {hp.png} every second. (Lv.%d)", ({
			1.5,
			2.5,
			3.5
		})[slot0], slot0)
	end,
	["14"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 2))

		return string.format("The first ally to fall survives as a statue for %gs, then recovers %d%% of max {hp.png}. (Lv.%d)", ({
			1.5,
			2
		})[slot0], ({
			15,
			22
		})[slot0], slot0)
	end,
	["15"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 2))

		return string.format("Ranged allies cycle through enemies. Basic attacks deal %d%% more damage when switching targets. (Lv.%d)", ({
			15,
			25
		})[slot0], slot0)
	end,
	["16"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 2))

		return string.format("If you deploy 3 or fewer allies, each gains a shield equal to %d%% of max {hp.png}. (Lv.%d)", ({
			20,
			30
		})[slot0], slot0)
	end,
	["17"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))

		return string.format("On a kill, a ricochet stone flies at another enemy, dealing %d%% of the excess damage. (Lv.%d)", ({
			50,
			80,
			100
		})[slot0], slot0)
	end,
	["18"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 2))

		return string.format("Ranged allies deal %d%% more basic attack damage, but {aspd.png} -25%%. (Lv.%d)", ({
			45,
			65
		})[slot0], slot0)
	end,
	["20"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 2))

		return string.format("Every 6 seconds, all allies focus their attacks on the foremost enemy for %d seconds. (Lv.%d)", ({
			2,
			3
		})[slot0], slot0)
	end,
	["23"] = function (slot0)
		return string.format("%d%% of an ally's overflowing healing stays as a shield. It lasts 5 seconds and stacks up to 20%% of max {hp.png}.%s", math.max(1, math.min(tonumber(slot0 or 1) or 1, 2)) > 1 and 100 or 75, slot0 > 1 and " (Lv." .. slot0 .. ")" or "")
	end,
	["24"] = function (slot0)
		return string.format("A Guardian Totem stands before the base. Enemies touching its line take %d%% of the highest ally {atk.png} as damage every 2 seconds.%s", math.max(1, math.min(tonumber(slot0 or 1) or 1, 2)) > 1 and 120 or 80, slot0 > 1 and " (Lv." .. slot0 .. ")" or "")
	end,
	["27"] = function (slot0)
		return string.format("At battle start, the rearmost melee ally burrows and pops out behind the rearmost enemy 2 s later. Its first attack after that deals +%d%% damage.%s", math.max(1, math.min(tonumber(slot0 or 1) or 1, 2)) > 1 and 120 or 80, slot0 > 1 and " (Lv." .. slot0 .. ")" or "")
	end,
	["28"] = function (slot0)
		return string.format("Killing an enemy with a skill refunds %d%% of that skill’s cooldown. Triggers once every 8 seconds per unit.%s", math.max(1, math.min(tonumber(slot0 or 1) or 1, 2)) > 1 and 45 or 30, slot0 > 1 and " (Lv." .. slot0 .. ")" or "")
	end,
	["40"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))

		return string.format("A magic circle is drawn on your side of the field. Mages standing on it get -%d%% skill cooldown but take +10%% damage. (Lv.%d)", ({
			20,
			30,
			40
		})[slot0], slot0)
	end,
	["48"] = function (slot0)
		return string.format("Allies' basic attacks deal %d%% more damage, but their max {hp.png} is -20%%.%s", math.max(1, math.min(tonumber(slot0 or 1) or 1, 2)) > 1 and 70 or 50, slot0 > 1 and " (Lv." .. slot0 .. ")" or "")
	end,
	["83"] = function (slot0)
		return string.format("When one lane is cleared of enemies, up to %d melee allies there cross to the opposite lane 1 s later. Once per battle.%s", math.max(1, math.min(tonumber(slot0 or 1) or 1, 2)) > 1 and 3 or 2, slot0 > 1 and " (Lv.2)" or "")
	end,
	["84"] = function (slot0)
		return string.format("Enemy attacks from the opposite lane deal %d%% less damage to allies, and allies deal %d%% more damage to enemies in the opposite lane.%s", math.max(1, math.min(tonumber(slot0 or 1) or 1, 2)) > 1 and 35 or 25, slot0 > 1 and 35 or 25, slot0 > 1 and " (Lv.2)" or "")
	end,
	["82"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))

		return string.format("A melee ally with no enemy close enough to strike sends a spatial slash at a distant enemy every 4 s for %d%% of its {atk.png}. It can also hit the opposite lane. (Lv.%d)", ({
			90,
			140,
			190
		})[slot0], slot0)
	end,
	["79"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 4))

		return string.format("Allies knocked back or thrown by enemies travel %d%% less distance. (Lv.%d)", ({
			40,
			60,
			80,
			90
		})[slot0], slot0)
	end,
	["78"] = function (slot0)
		slot1 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 2)) > 1 and 35 or 25

		return string.format("Enemy self-destructs deal %d%% less damage to allies and %d%% more to other enemies.%s", slot1, slot1, slot0 > 1 and " (Lv.2)" or "")
	end,
	["76"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))

		return string.format("The 2 allies with an active skill and the highest {atk.png} start with their first skill ready. In return, each pays %d%% of their current {hp.png} when first using it. (Lv.%d)", ({
			15,
			10,
			5
		})[slot0], slot0)
	end,
	["75"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))

		return string.format("When an enemy first drops to %d%% {hp.png} or less, a brimstone gust pushes it back 40. Bosses are never pushed. (Lv.%d)", ({
			30,
			40,
			50
		})[slot0], slot0)
	end,
	["72"] = function (slot0)
		slot1 = "When an ally in a marsh uses a skill, 2 enemies in that marsh sink into the mud and stop for " .. (math.max(1, math.min(tonumber(slot0 or 1) or 1, 2)) > 1 and "1.5" or "1") .. " s. Once every 8 s for the whole squad. Bosses never sink."

		return slot0 > 1 and slot1 .. " (Lv.2)" or slot1
	end,
	["70"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))

		return string.format("Every 5th basic attack of a ranged ally also throws a boomerang that deals %d%% of the ally's {atk.png} to every enemy on its way to the target and back. (Lv.%d)", ({
			50,
			80,
			110
		})[slot0], slot0)
	end,
	["68"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 4))

		return string.format("Allies standing in a marsh take %d%% less damage. (Lv.%d)", ({
			15,
			20,
			25,
			30
		})[slot0], slot0)
	end,
	["67"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 4))

		return string.format("A marsh an ally steps in hardens for %d s and no longer reduces {spd.png} or {aspd.png}. Once per marsh per battle. (Lv.%d)", ({
			4,
			6,
			8,
			10
		})[slot0], slot0)
	end,
	["65"] = function (slot0)
		return string.format("The ally with the highest {atk.png} gains %d%% max {hp.png}. Its first charm, fear or petrification breaks the mask and is removed.%s", math.max(1, math.min(tonumber(slot0 or 1) or 1, 2)) > 1 and 30 or 20, slot0 > 1 and " (Lv." .. slot0 .. ")" or "")
	end,
	["66"] = function (slot0)
		return string.format("A camel appears on the battlefield. The ally riding it gets {spd.png} +60%% and {atk.png} +%d%%. The camel takes hits first; when it falls, the rider dismounts and fights on.%s", math.max(1, math.min(tonumber(slot0 or 1) or 1, 2)) > 1 and 35 or 25, slot0 > 1 and " (Lv.2)" or "")
	end,
	["64"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))

		return string.format("Melee allies' basic attacks deal %d%% more damage, and the enemy hit receives %d%% less healing for 3 s. (Lv.%d)", ({
			8,
			12,
			16
		})[slot0], ({
			30,
			50,
			70
		})[slot0], slot0)
	end,
	["61"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 4))

		return string.format("A melee ally's first cut on an enemy opens a wound: it bleeds for %d%% of that ally's {atk.png} every second for 3 s. Once per enemy. (Lv.%d)", ({
			20,
			30,
			40,
			50
		})[slot0], slot0)
	end,
	["45"] = function (slot0)
		return string.format("At the start of each battle, %d random items you don't own come out of the pack. They work at Lv.1 for that battle only.%s", math.max(1, math.min(tonumber(slot0 or 1) or 1, 2)) > 1 and 3 or 2, slot0 > 1 and " (Lv." .. slot0 .. ")" or "")
	end,
	["25"] = function (slot0)
		return "Two guardian blades float behind the ally with the highest LV and slash nearby enemies."
	end,
	["57"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))

		return string.format("When a melee ally kills an enemy, the strongest ranged ally immediately attacks. Ranged kills trigger the reverse. Triggers once every %ds. (Lv.%d)", ({
			4,
			3,
			2
		})[slot0], slot0)
	end,
	["31"] = function (slot0)
		return string.format("Warriors max {hp.png} +%d%%.%s (Lv.%d)", ({
			6,
			12,
			18
		})[slot0], math.max(1, math.min(tonumber(slot0 or 1) or 1, 3)) >= 3 and " After first engagement, damage taken -5% for 3s." or "", slot0)
	end,
	["32"] = function (slot0)
		return string.format("Archers {aspd.png} +%d%%.%s (Lv.%d)", ({
			5,
			10,
			15
		})[slot0], math.max(1, math.min(tonumber(slot0 or 1) or 1, 3)) >= 3 and " First 3 basic attacks gain an additional 10% {aspd.png}." or "", slot0)
	end,
	["33"] = function (slot0)
		return string.format("Spearmen {atk.png} +%d%%.%s (Lv.%d)", ({
			6,
			12,
			18
		})[slot0], math.max(1, math.min(tonumber(slot0 or 1) or 1, 3)) >= 3 and " First attack slows movement by 20% for 1.5s." or "", slot0)
	end,
	["34"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 3))

		return string.format("Mages {atk.png} +%d%% and {aspd.png} +%d%%. (Lv.%d)", ({
			5,
			10,
			15
		})[slot0], ({
			4,
			8,
			12
		})[slot0], slot0)
	end,
	["35"] = function (slot0)
		return string.format("Cavalry max {hp.png} and {atk.png} +%d%%.%s (Lv.%d)", ({
			4,
			8,
			12
		})[slot0], math.max(1, math.min(tonumber(slot0 or 1) or 1, 3)) >= 3 and " First attack damage +10%." or "", slot0)
	end,
	["36"] = function (slot0)
		return string.format("Duelists {atk.png} +%d%%.%s (Lv.%d)", ({
			6,
			12,
			18
		})[slot0], math.max(1, math.min(tonumber(slot0 or 1) or 1, 3)) >= 3 and " Every 3rd consecutive basic attack against the same target deals an additional 40% {atk.png} damage." or "", slot0)
	end,
	["37"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 2))

		return string.format("After their first engagement, warriors take %d%% less damage for 6s. (Lv.%d)", ({
			10,
			18
		})[slot0], slot0)
	end,
	["38"] = function (slot0)
		slot0 = math.max(1, math.min(tonumber(slot0 or 1) or 1, 2))

		return string.format("Every 5th basic attack by each archer deals an additional %d%% {atk.png} damage. (Lv.%d)", ({
			45,
			75
		})[slot0], slot0)
	end
}

function M.getItemName(id, fallback, lang)
	lang = lang or "ko"

	if not id then
		return lang == "en" and firstNonHangul(trailingParenName(fallback) or fallback, "") or fallback
	end

	local idStr = tostring(id)
	local fb = fallback

	if lang == "en" then
		fb = M.itemNameMap[idStr] or trailingParenName(fallback) or fallback
	end

	if lang == "en" then
		fb = firstNonHangul(fb, idStr)
	end

	return lookup("item.name." .. idStr, lang, fb)
end

function M.getItemEffect(id, level, fallback, lang)
	lang = lang or "ko"

	if id then
		local idStr = tostring(id)
		local stoneId = idStr:match("^stone_(.+)$")

		if stoneId then
			return M.getStoneDesc(stoneId, fallback, lang)
		end

		local effect = lookup("item.effect." .. idStr .. "." .. tostring(math.max(1, tonumber(level or 1) or 1)), lang, nil)

		if effect then
			return effect
		end

		local fn

		if lang == "en" then
			fn = M.itemEffectFnMap[idStr]
		end

		if fn then
			return fn(level or 1)
		end
	end

	if lang == "en" then
		return firstNonHangul(fallback, "")
	end

	return fallback
end

M.enemyNameMap = {
	["Twin Star Lords"] = "Twin Star Lords",
	["Star Priestess"] = "Star Priestess",
	["Starlight Paladin"] = "Starlight Paladin",
	["Crystal Guard"] = "Crystal Guard",
	["Crescent Raider"] = "Crescent Raider",
	["Space Wizard"] = "Space Wizard",
	["Space Cavalry"] = "Space Cavalry",
	["Space Knight"] = "Space Knight",
	["Space Hunter"] = "Space Hunter",
	["Space Guardian"] = "Space Guardian",
	["Space Assassin"] = "Space Assassin",
	["해골 드래곤 (Skeleton Dragon)"] = "Skeleton Dragon",
	["해골 드래곤"] = "Skeleton Dragon",
	["Skeleton Dragon"] = "Skeleton Dragon",
	["Dark Lord"] = "Dark Lord",
	["Demon Lord"] = "Demon Lord",
	["Hell Enforcer"] = "Hell Enforcer",
	["Hell Witch"] = "Hell Witch",
	["High Demon"] = "High Demon",
	["Clawed Demon"] = "Clawed Demon",
	["Razorscale Elder"] = "Razorscale Elder",
	["Spine Tyrant"] = "Spine Tyrant",
	["Dragonkin Shaman"] = "Dragonkin Shaman",
	["Lizard Warlord"] = "Lizard Warlord",
	["Lizard Shaman"] = "Lizard Shaman",
	["Lizard Brute"] = "Lizard Brute",
	["Lizard Guard"] = "Lizard Guard",
	["Cave Basilisk"] = "Cave Basilisk",
	["Orc Berserker"] = "Orc Berserker",
	["Howl Orc"] = "Howl Orc",
	["Grimwolf Orc"] = "Grimwolf Orc",
	["Warg Orc"] = "Warg Orc",
	["Charge Orc"] = "Charge Orc",
	["Orc Veteran"] = "Orc Veteran",
	["Orc Axe Raider"] = "Orc Axe Raider",
	GoblinTheif = "Goblin Thief",
	["Goblin Rider"] = "Goblin Rider",
	MiniWolfRider = "Goblin Rider",
	["Orc War Chief"] = "Orc War Chief",
	Orc_War_Chief = "Orc War Chief",
	Orc = "Orc",
	MiniOrc = "Orc",
	GoblinThief = "Goblin Thief",
	MiniGoblinThief = "GoblinThief",
	Goblin = "Goblin",
	MiniGoblin = "Goblin",
	Wolf = "Wolf",
	["쌍성 군주 (Twin Star Lords)"] = "Twin Star Lords",
	["쌍성 군주"] = "Twin Star Lords",
	["별의 심판관 (Star Judge)"] = "Star Judge",
	["별의 심판관"] = "Star Judge",
	["우주 제왕 (Cosmic Sovereign)"] = "Cosmic Sovereign",
	["우주 제왕"] = "Cosmic Sovereign",
	["Cosmic Sovereign"] = "Cosmic Sovereign",
	["Star Judge"] = "Star Judge"
}
M.enemyNameKoMap = {
	["별의 여사제 (Star Priestess)"] = "별의 여사제",
	["별의 여사제"] = "별의 여사제",
	["별빛 성기사 (Starlight Paladin)"] = "별빛 성기사",
	["별빛 성기사"] = "별빛 성기사",
	["수정 근위병 (Crystal Guard)"] = "수정 근위병",
	["수정 근위병"] = "수정 근위병",
	["초승달 약탈자 (Crescent Raider)"] = "초승달 약탈자",
	["초승달 약탈자"] = "초승달 약탈자",
	["우주 마법사 (Space Wizard)"] = "우주 마법사",
	["우주 마법사"] = "우주 마법사",
	["우주 기병 (Space Cavalry)"] = "우주 기병",
	["우주 기병"] = "우주 기병",
	["우주 기사 (Space Knight)"] = "우주 기사",
	["우주 기사"] = "우주 기사",
	["우주 사냥꾼 (Space Hunter)"] = "우주 사냥꾼",
	["우주 사냥꾼"] = "우주 사냥꾼",
	["우주 수호자 (Space Guardian)"] = "우주 수호자",
	["우주 수호자"] = "우주 수호자",
	["우주 암살자 (Space Assassin)"] = "우주 암살자",
	["우주 암살자"] = "우주 암살자",
	["암흑 군주 (Dark Lord)"] = "암흑 군주",
	["암흑 군주"] = "암흑 군주",
	["마왕 (Demon Lord)"] = "마왕",
	["마왕"] = "마왕",
	["지옥 집행관 (Hell Enforcer)"] = "지옥 집행관",
	["지옥 집행관"] = "지옥 집행관",
	["지옥 마녀 (Hell Witch)"] = "지옥 마녀",
	["지옥 마녀"] = "지옥 마녀",
	["상급 악마 (High Demon)"] = "상급 악마",
	["상급 악마"] = "상급 악마",
	["발톱 악마 (Clawed Demon)"] = "발톱 악마",
	["발톱 악마"] = "발톱 악마",
	["칼비늘 장로 (Razorscale Elder)"] = "칼비늘 장로",
	["칼비늘 장로"] = "칼비늘 장로",
	["역가시 폭군 (Spine Tyrant)"] = "역가시 폭군",
	["역가시 폭군"] = "역가시 폭군",
	["용혈 주술사 (Dragonkin Shaman)"] = "용혈 주술사",
	["용혈 주술사"] = "용혈 주술사",
	["Venom Maw"] = "맹독아귀",
	Wolf = "늑대",
	["쌍성 군주 (Twin Star Lords)"] = "쌍성 군주",
	["쌍성 군주"] = "쌍성 군주",
	["별의 심판관 (Star Judge)"] = "별의 심판관",
	["별의 심판관"] = "별의 심판관",
	["우주 제왕 (Cosmic Sovereign)"] = "우주 제왕",
	["우주 제왕"] = "우주 제왕",
	["Cosmic Sovereign"] = "우주 제왕",
	["Star Judge"] = "별의 심판관",
	["Twin Star Lords"] = "쌍성 군주",
	["Star Priestess"] = "별의 여사제",
	["Starlight Paladin"] = "별빛 성기사",
	["Crystal Guard"] = "수정 근위병",
	["Crescent Raider"] = "초승달 약탈자",
	["Space Wizard"] = "우주 마법사",
	["Space Cavalry"] = "우주 기병",
	["Space Knight"] = "우주 기사",
	["Space Hunter"] = "우주 사냥꾼",
	["Space Guardian"] = "우주 수호자",
	["Space Assassin"] = "우주 암살자",
	["해골 드래곤 (Skeleton Dragon)"] = "해골 드래곤",
	["해골 드래곤"] = "해골 드래곤",
	["Skeleton Dragon"] = "해골 드래곤",
	["Dark Lord"] = "암흑 군주",
	["Demon Lord"] = "마왕",
	["Hell Enforcer"] = "지옥 집행관",
	["Hell Witch"] = "지옥 마녀",
	["High Demon"] = "상급 악마",
	["Clawed Demon"] = "발톱 악마",
	["Razorscale Elder"] = "칼비늘 장로",
	["Spine Tyrant"] = "역가시 폭군",
	["Dragonkin Shaman"] = "용혈 주술사",
	["Lizard Warlord"] = "리자드 군벌",
	["Lizard Shaman"] = "리자드 주술사",
	["Lizard Brute"] = "거대 리자드",
	["Lizard Guard"] = "리자드 수호병",
	["Cave Basilisk"] = "암굴 바실리스크",
	["Orc Berserker"] = "오크 광전사",
	["Howl Orc"] = "하울 오크",
	["Grimwolf Orc"] = "그림울프 오크",
	["Warg Orc"] = "워그 오크",
	["Charge Orc"] = "돌격 오크",
	["Orc Veteran"] = "정예 오크",
	["Orc Axe Raider"] = "오크 습격자",
	GoblinTheif = "고블린 도적",
	["Goblin Rider"] = "고블린 라이더",
	["Orc War Chief"] = "오크 족장",
	Orc = "오크",
	GoblinThief = "고블린 도적",
	Goblin = "고블린"
}

function M.findEnemyName(name, altName, lang)
	local locale = M[lang]

	if not locale then
		return nil
	end

	for _, candidate in ipairs({ name or "", altName or "" }) do
		if type(candidate) == "string" and candidate ~= "" then
			local direct = locale["enemy.name." .. candidate]

			if direct then
				return direct
			end

			local mapped = M.enemyNameMap[candidate] or trailingParenName(candidate)
			local viaMap = mapped and locale["enemy.name." .. mapped]

			if viaMap then
				return viaMap
			end

			for _, alias in ipairs((M.enemyNameAliasKeys or {})[candidate] or {}) do
				local value = locale["enemy.name." .. alias]

				if value then
					return value
				end
			end
		end
	end

	return nil
end

function M.getEnemyName(name, altName, lang)
	lang = lang or "ko"

	local found = M.findEnemyName(name, altName, lang)

	if found then
		return found
	end

	if lang == "en" then
		if name then
			local value = lookup("enemy.name." .. tostring(name), lang, nil)

			if value then
				return value
			end

			if M.enemyNameMap[name] then
				return M.enemyNameMap[name]
			end

			local paren = trailingParenName(name, nil)

			if paren then
				return paren
			end
		end

		if altName then
			local value = lookup("enemy.name." .. tostring(altName), lang, nil)

			if value then
				return value
			end

			local paren = trailingParenName(M.translateUnitName(altName, lang), nil)

			if paren then
				return paren
			end
		end

		return "Enemy"
	end

	if name then
		local value = lookup("enemy.name." .. tostring(name), lang, M.enemyNameKoMap[name] or altName or name)

		if lang == "ko" and type(value) == "string" and containsHangul(value) then
			local stripped = value:gsub("%s*%([^()]*[A-Za-z][^()]*%)%s*$", "")

			if stripped ~= "" then
				return stripped
			end
		end

		return value
	end

	return altName or "Enemy"
end

loadLocaleOverrides()

-- 单位名别名索引: 显示名 -> 归一化原名列表 (findUnitName 用)
M.unitNameAliasKeys = {}

for name, display in pairs(M.unitNameMap) do
	local list = M.unitNameAliasKeys[display] or {}

	list[#list + 1] = M.normalizeUnitName(name)
	M.unitNameAliasKeys[display] = list
end

for _, list in pairs(M.unitNameAliasKeys) do
	table.sort(list)
end

-- 敌人名别名索引: 韩文名 -> ko 表里 "enemy.name.<x>" 的 x 列表 (findEnemyName 用)
M.enemyNameAliasKeys = {}

for key, value in pairs(M.ko or {}) do
	local captured = key:match("^enemy%.name%.(.+)$")

	if captured and type(value) == "string" then
		local list = M.enemyNameAliasKeys[value] or {}

		list[#list + 1] = captured
		M.enemyNameAliasKeys[value] = list
	end
end

for _, list in pairs(M.enemyNameAliasKeys) do
	table.sort(list)
end

return M
