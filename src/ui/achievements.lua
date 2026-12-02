-- src/ui/achievements.lua
-- 成就面板 UI：在菜单纸面上按分类列出成就（图标/名称/状态/进度），
-- 支持分类切换、滚动、悬停与选中、派系协同提示，带纸面升降与
-- 弹簧开关动画。

if jit then
	jit.off(true, true)
end

local language = require("src.data.language")

local M = {}

local function game()
	return M._game or require("src.game.achievements")
end

M.CATEGORIES = {
	{
		key = "campaign",
		label = "menu_mode_campaign",
		ids = {
			"ACH_FIRST_WIN",
			"ACH_FIRST_CLEAR",
			"ACH_HARD_S1",
			"ACH_HARD_S2",
			"ACH_HARD_S3",
			"ACH_HARD_S4",
			"ACH_HARD_S5",
			"ACH_HARD_S6",
			"ACH_ALL_CLEARS",
		},
	},
	{
		key = "endless",
		label = "menu_mode_endless",
		ids = {
			"ACH_ENDLESS_10",
			"ACH_ENDLESS_50",
			"ACH_ENDLESS_70",
			"ACH_ENDLESS_90",
			"ACH_ENDLESS_110",
			"ACH_ENDLESS_130",
			"ACH_ENDLESS_ALL_ABYSS",
		},
	},
	{
		key = "ranking",
		label = "ach_cat_ranking",
		ids = {
			"ACH_RANKED",
			"ACH_SPEEDRUN",
		},
	},
	{
		key = "slot",
		label = "ach_cat_slot",
		ids = {
			"ACH_JACKPOT",
			"ACH_FIRST_JUDGEMENT_LOSS",
			"ACH_FOUR_LINES",
			"ACH_STONE",
			"ACH_BLAST_6",
			"ACH_QUEST_30",
		},
	},
	{
		key = "army",
		label = "ach_cat_army",
		ids = {
			"ACH_ABSORB",
			"ACH_RANK3",
			"ACH_LEGENDARY",
			"ACH_PRISM",
			"ACH_IMPRINT",
			"ACH_SYNERGY_MAX",
			"ACH_SYNERGY_ALL",
			"ACH_FIVE_RANK3",
			"ACH_ABSORB_SIX",
			"ACH_ABSORB_LV100",
			"ACH_JOKERS_2",
		},
	},
	{
		key = "challenge",
		label = "ach_cat_challenge",
		ids = {
			"ACH_NO_BASE_DAMAGE",
			"ACH_NO_DEATHS",
			"ACH_NORMAL_ONLY_BOSS",
			"ACH_SOLO_WIN",
			"ACH_CLOSE_CALL",
			"ACH_NO_SHOP",
			"ACH_JUDGE_CLEAN",
			"ACH_GOLD_10000",
			"ACH_LAST_HEART",
			"ACH_DAVID",
			"ACH_THREE_UNITS",
			"ACH_BABYLON",
			"ACH_NO_RANK2",
			"ACH_LOYAL",
			"ACH_NO_ASSIST",
			"ACH_NUDGE_3LINES",
			"ACH_BLAST_4LINES",
			"ACH_PURE_FACTION",
			"ACH_EIGHT_SUMMONS",
		},
	},
	{
		key = "collection",
		label = "ach_cat_collection",
		ids = {
			"ACH_CODEX_UNITS",
			"ACH_CODEX_ENEMIES",
			"ACH_CODEX_CORES",
			"ACH_CODEX_ITEMS",
			"ACH_UPGRADE_30",
			"ACH_UPGRADE_ALL",
		},
	},
	{
		key = "records",
		label = "ach_cat_records",
		ids = {
			"ACH_PLAY_50H",
			"ACH_RUNS_100",
			"ACH_BOSS_100",
			"ACH_ALL",
		},
	},
}

M.ICONS = {
	ACH_FIRST_WIN = { glyph = "swords" },
	ACH_FIRST_CLEAR = { glyph = "check" },
	ACH_HARD_S1 = { glyph = "stage1" },
	ACH_HARD_S2 = { glyph = "stage2" },
	ACH_HARD_S3 = { glyph = "stage3" },
	ACH_HARD_S4 = { glyph = "stage4" },
	ACH_HARD_S5 = { glyph = "stage5" },
	ACH_HARD_S6 = { glyph = "stage6" },
	ACH_ALL_CLEARS = { glyph = "crown" },
	ACH_ENDLESS_10 = { glyph = "endless" },
	ACH_ENDLESS_50 = { glyph = "endless" },
	ACH_ENDLESS_70 = { glyph = "endless" },
	ACH_ENDLESS_90 = { glyph = "endless" },
	ACH_ENDLESS_110 = { glyph = "endless" },
	ACH_ENDLESS_130 = { glyph = "enemies" },
	ACH_ENDLESS_ALL_ABYSS = { glyph = "crown" },
}

-- 未显式指定图标的成就按分类默认字形补齐
local CATEGORY_GLYPHS = {
	challenge = "enemies",
	ranking = "crown",
	army = "swords",
	collection = "check",
	records = "endless",
	slot = "check",
}

for _, category in ipairs(M.CATEGORIES) do
	for _, id in ipairs(category.ids) do
		if not M.ICONS[id] then
			M.ICONS[id] = { glyph = CATEGORY_GLYPHS[category.key] or "check" }
		end
	end
end

M.ICONS.ACH_ALL = { glyph = "crown" }

local function rgb(r, g, b)
	return { r / 255, g / 255, b / 255 }
end

-- 面板配色（9 个 rgb 局部量，各使用点的归属由原版绘制日志逐一核对）
local COLOR_PLUM = rgb(62, 53, 70) -- 字形图标着色（与派系浮窗 rim 同色）
local COLOR_CREAM = rgb(216, 211, 175) -- 已完成节点的底方块
local COLOR_INK = rgb(18, 17, 14) -- 箭头/分类名的常态色、已完成成就名
local COLOR_GRAPE = rgb(46, 34, 47) -- 计数/描述的墨色、已完成状态行
local COLOR_TAUPE = rgb(138, 122, 95) -- 普通成就名/状态/进度、底部总计
local COLOR_SAND = rgb(187, 173, 133) -- 分隔线
local COLOR_PALE = rgb(207, 201, 164) -- 交替行底色
local COLOR_GOLD = rgb(232, 214, 140) -- 选中行底色
local COLOR_RUST = rgb(150, 62, 40) -- 选中行的成就名/状态
local COLOR_HOVER = rgb(150, 62, 40) -- 箭头悬停色（经绘制日志核对，与选中行文字同值）
local GLYPH_DIM_ALPHA = 0.32

M.LAYOUT = {
	firstLine = 98,
	x1 = 427,
	x0 = 210,
	paperTop = 72,
	bottomRule = 262,
	descH = 32,
	descY = 227,
	descRule = 223,
	scrollX = 437,
	pitch = 26,
	rows = 116,
	headerRule = 112,
}

local LAYOUT = M.LAYOUT

M.ROWS_SHOWN = 4

-- 各元素在字体行高中的基线偏移 {上, 下}
M.INK_ROWS = {
	text = { 1, 9 },
	arrow = { 3, 7 },
	small = { 1, 7 },
	medal = { 0, 13 },
	node = { 0, 17 },
	coin = { 0, 23 },
	check = { 0, 8 },
}

-- 把一行墨迹垂直居中到 centerY 上
local function centerOffset(centerY, rows)
	return math.floor(centerY - (rows[1] + rows[2]) / 2 + 0.5)
end

local state = {
	scroll = 0,
	sel = 1,
	cat = 1,
	closing = false,
	paperT = 0,
	open = false,
	backScale = 0.9,
	t = 0,
	v = 0,
	y = -360,
}
M.state = state

local hits = {}
local barState = nil

-- 调用一个全局回调（如音效函数），不存在时静默跳过
local function callGlobal(name, ...)
	local fn = rawget(_G, name)

	if type(fn) == "function" then
		return fn(...)
	end
end

function M.isOpen()
	return state.open == true
end

local imageCache = {}

local function image(path)
	if imageCache[path] == nil then
		local ok, img = pcall(love.graphics.newImage, path)

		if ok and img then
			img:setFilter("nearest", "nearest")
		end

		imageCache[path] = ok and img or false
	end

	return imageCache[path] or nil
end

local MENU_DIR = "src/sprites/background/menu/"
local ICON_DIR = "src/sprites/icons/achievements/"

local function lang()
	return _G.currentGameLang or "ko"
end

local function text(key)
	return language.getText(key, lang())
end

local function uiFont()
	local ui = rawget(_G, "ui")

	return ui and ui.font or love.graphics.getFont()
end

local function widgets()
	return require("src.ui.widgets").text_fit
end

local function smallFont()
	local font, scale = widgets().smallFont(lang(), uiFont())

	return font or uiFont(), scale or 1
end

local function setColor(color, alpha)
	love.graphics.setColor(color[1], color[2], color[3], alpha or 1)
end

local function fillRect(x, y, w, h, color, alpha)
	setColor(color, alpha)
	love.graphics.rectangle("fill", x, y, w, h)
end

-- 单行自适应文本，返回 fit 结果
local function drawTextFit(str, x, y, w, color, align)
	local font = uiFont()
	local fontH = font:getHeight()
	local fitted = widgets().fit(str, w, font, {
		maxLines = 1,
		lang = lang(),
		maxH = fontH,
	})

	setColor(color)
	widgets().draw(fitted, x, y, w, fontH, {
		align = align or "left",
		key = "ach:" .. str,
	})

	return fitted
end

-- 多行文本块，返回 fitBlock 结果
local function drawTextBlock(str, x, y, w, h, color)
	local font = uiFont()
	local fitted = widgets().fitBlock(str, w, h, font, {
		lang = lang(),
		lineH = font:getHeight() + 3,
	})

	setColor(color)
	widgets().drawBlock(fitted, x, y, w, h, {
		key = "ach:block:" .. str,
	})

	return fitted
end

-- 在 (cx, cy) 居中绘制成就字形图标，未解锁时调暗
local function drawGlyph(glyph, cx, cy, scale, bright)
	local img = image("src/sprites/icons/achievements/glyph_" .. tostring(glyph) .. ".png")

	if not img then
		return
	end

	local w, h = img:getDimensions()

	setColor(COLOR_PLUM, bright and 1 or GLYPH_DIM_ALPHA)
	love.graphics.draw(img, math.floor(cx - w * scale / 2 + 0.5), math.floor(cy - h * scale / 2 + 0.5), 0, scale, scale)
end

local function achImage(id, unlocked)
	return image(ICON_DIR .. "ach_" .. id:gsub("^ACH_", ""):lower() .. (unlocked and "" or "_locked") .. ".png")
end

local function achKey(id)
	return "ach_" .. id:gsub("^ACH_", ""):lower()
end

local function info(id)
	local g = game()
	local have, need = g.progress(id)
	local hidden = g.isHidden and g.isHidden(id) or false

	return {
		id = id,
		done = g.isUnlocked(id),
		have = have,
		need = need,
		at = g.unlockedAt(id),
		glyph = (M.ICONS[id] or {}).glyph,
		hidden = hidden,
		name = text(hidden and "achievements_hidden_name" or achKey(id) .. "_name"),
		desc = text(hidden and "achievements_hidden_desc" or achKey(id) .. "_desc"),
	}
end

M.info = info

local function status(infoValue)
	if infoValue.done then
		return text("achievements_done"), true
	end

	return text("achievements_locked"), false
end

M.status = status

local function progressText(infoValue)
	if not infoValue.done and infoValue.have and infoValue.need then
		return string.format("%d/%d", infoValue.have, infoValue.need)
	end

	return nil
end

M.progressText = progressText

local function currentCategory()
	return M.CATEGORIES[state.cat] or M.CATEGORIES[1]
end

local function currentInfos()
	local infos = {}

	for i, id in ipairs(currentCategory().ids) do
		infos[i] = info(id)
	end

	return infos
end

local function counts(category)
	local unlocked, total = 0, 0
	local categories = category and { category } or M.CATEGORIES

	for _, cat in ipairs(categories) do
		for _, id in ipairs(cat.ids) do
			total = total + 1

			if game().isUnlocked(id) then
				unlocked = unlocked + 1
			end
		end
	end

	return unlocked, total
end

M.counts = counts

local function motion()
	return require("src.ui.ranking").motion()
end

function M.open()
	if not state.open then
		state.v = 0
		state.y = motion().hiddenY
	end

	state.paperT = 0
	state.t = 0
	state.closing = false
	state.open = true
	state.drag = nil
	state.pressed = nil
	state.hover = nil
	state.scroll = 0
	state.sel = 1
	state.backScale = 0.9
	barState = nil
	hits = {}

	callGlobal("playWoodDropSoundDelayed", 0.2)
end

function M.close()
	if not state.open or state.closing then
		return
	end

	state.closing = true
	state.drag = nil
	state.pressed = nil

	callGlobal("playWoodUpSound")
end

function M.switchCategory(delta)
	state.cat = (state.cat - 1 + delta) % #M.CATEGORIES + 1
	state.drag = nil
	state.scroll = 0
	state.sel = 1

	callGlobal("playButtonClickSound")

	return true
end

function M.setCategory(index)
	if index == state.cat or not M.CATEGORIES[index] then
		return false
	end

	state.drag = nil
	state.scroll = 0
	state.sel = 1
	state.cat = index

	callGlobal("playButtonClickSound")

	return true
end

function M.scrollBy(delta)
	local newScroll = math.max(0, math.min(math.max(0, #currentCategory().ids - M.ROWS_SHOWN), state.scroll + delta))

	if newScroll == state.scroll then
		return false
	end

	state.scroll = newScroll

	return true
end

function M.step(delta)
	state.sel = math.max(1, math.min(#currentCategory().ids, state.sel + delta))

	if state.sel <= state.scroll then
		state.scroll = state.sel - 1
	end

	if state.sel > state.scroll + M.ROWS_SHOWN then
		state.scroll = state.sel - M.ROWS_SHOWN
	end

	return true
end

local SCROLL_SLACK = 5

local function scrollThumb(bar)
	return require("src.ui.ranking").kit.scrollThumb(bar.y, bar.h, state.scroll, bar.count, bar.shown)
end

local function dragScrollTo(my)
	local bar = barState

	if not bar or not state.drag then
		return
	end

	local _, _, travel = scrollThumb(bar)
	local range = bar.count - bar.shown
	local frac = travel > 0 and (my - state.drag.grabY - bar.y) / travel or 0

	state.scroll = math.max(0, math.min(range, math.floor(frac * range + 0.5)))
end

local function scrollHit(mx, my)
	local bar = barState

	if not bar or bar.count <= bar.shown then
		return false
	end

	if mx < bar.x - SCROLL_SLACK or mx > bar.x + bar.w + SCROLL_SLACK or my < bar.y or my > bar.y + bar.h then
		return false
	end

	local thumbY, thumbH = scrollThumb(bar)
	local onThumb = thumbY <= my and my <= thumbY + thumbH

	state.drag = {
		grabY = onThumb and my - thumbY or thumbH * 0.5,
	}

	if not onThumb then
		dragScrollTo(my)
	end

	return true
end

local function mousePos()
	local mx, my = love.mouse.getPosition()
	local scale = rawget(_G, "screenScale") or 1

	return (mx - (rawget(_G, "screenOffsetX") or 0)) / scale, (my - (rawget(_G, "screenOffsetY") or 0)) / scale
end

local function hitRect(rect, mx, my)
	return rect and rect.x <= mx and mx < rect.x + rect.w and rect.y <= my and my < rect.y + rect.h
end

M.PAPER_RISE = 40
M.PAPER_DROP = 0.45
M.PAPER_DELAY = 0.08

-- 纸面落下偏移：延迟后以三次曲线收回，未开始时返回 nil
local function paperOffset()
	local t = (state.paperT or 0) - M.PAPER_DELAY

	if t < 0 then
		return nil
	end

	local p = math.min(1, t / M.PAPER_DROP)
	local q = 1 - p

	return -M.PAPER_RISE * (q * q * q)
end

-- 纸面位置的弹簧积分（参数来自 ranking 的 motion 配置）
local function springStep(dt)
	local m = motion()
	local target = state.closing and m.hiddenY or m.visibleY
	local y = state.y or m.hiddenY
	local v = state.v or 0

	v = v + ((target - y) * m.k - m.damping * v) * dt

	if m.maxVel and m.maxVel > 0 then
		v = math.max(-m.maxVel, math.min(m.maxVel, v))
	end

	y = y + v * dt

	if math.abs(v) < 0.02 and math.abs(target - y) < m.snapEps then
		v = 0
		y = target
	end

	state.v = v
	state.y = y

	if state.closing and y <= m.hiddenY + m.snapEps then
		state.v = 0
		state.y = m.hiddenY
		state.t = 0
		state.closing = false
		state.open = false
	end
end

function M.update(dt)
	if not state.open then
		return
	end

	dt = tonumber(dt) or 0

	if not state.closing then
		state.t = state.t + dt
		state.paperT = (state.paperT or 0) + dt
	end

	springStep(dt)

	if not state.open then
		return
	end

	local mx, my = mousePos()

	if state.drag then
		if not love.mouse.isDown(1) then
			state.drag = nil
		else
			dragScrollTo(my)
		end
	end

	local hover = nil

	for key, rect in pairs(hits) do
		if hitRect(rect, mx, my) then
			hover = key
		end
	end

	local controller = rawget(_G, "Controller")

	if hover ~= state.hover and hover and (not controller or not controller.muteHover or not controller.muteHover()) then
		callGlobal("playMenuHoverSound")
	end

	state.hover = hover

	if hover then
		local itemIndex = tonumber(hover:match("^item(%d+)$"))

		if itemIndex then
			state.sel = itemIndex
		end
	end

	local targetScale = state.pressed == "back" and 0.85 or hover == "back" and 1 or 0.9

	state.backScale = state.backScale + (targetScale - state.backScale) * math.min(1, dt * 12)
end

function M.mousepressed(x, y, button)
	if not state.open then
		return false
	end

	if state.closing or (state.paperT or 0) < M.PAPER_DELAY + 0.15 then
		return true
	end

	state.pressed = nil

	if button == 1 and scrollHit(x, y) then
		return true
	end

	for key, rect in pairs(hits) do
		if hitRect(rect, x, y) then
			state.pressed = key
		end
	end

	return true
end

function M.mousereleased(x, y, button)
	if not state.open then
		return false
	end

	if state.drag then
		state.drag = nil

		return true
	end

	local pressed = state.pressed

	state.pressed = nil

	if pressed and hitRect(hits[pressed], x, y) then
		if pressed == "back" then
			callGlobal("playButtonClickSound")
			M.close()
		elseif pressed == "prev" then
			M.switchCategory(-1)
		elseif pressed == "next" then
			M.switchCategory(1)
		elseif pressed:match("^item%d+$") then
			state.sel = tonumber(pressed:match("%d+"))

			callGlobal("playButtonClickSound")
		end
	end

	return true
end

function M.wheelmoved(x, y)
	if not state.open then
		return false
	end

	if (tonumber(y) or 0) ~= 0 then
		M.scrollBy(y > 0 and -1 or 1)
	end

	return true
end

function M.keypressed(key)
	if not state.open then
		return false
	end

	if type(key) == "string" and key:match("^f%d+$") then
		return false
	end

	if key == "escape" then
		M.close()
	elseif key == "left" or key == "a" then
		M.switchCategory(-1)
	elseif key == "right" or key == "d" then
		M.switchCategory(1)
	elseif key == "up" or key == "w" then
		M.step(-1)
	elseif key == "down" or key == "s" then
		M.step(1)
	end

	return true
end

-- 绘制一行成就：选中/交替底色、节点或金币图标、完成勾/进度、名称与状态
local function drawRow(infoValue, index, y, alt)
	local g = love.graphics
	local x0 = LAYOUT.x0
	local x1 = LAYOUT.x1
	local pitch = LAYOUT.pitch
	local ink = M.INK_ROWS
	local selected = index == state.sel

	if selected then
		fillRect(x0 - 5, y, x1 - x0 + 11, pitch, COLOR_GOLD)
	elseif alt then
		fillRect(x0 - 5, y, x1 - x0 + 11, pitch, COLOR_PALE)
	end

	local centerY = y + (pitch - 1) / 2
	local achImg = achImage(infoValue.id, infoValue.done)

	if not achImg then
		local nodeY = centerOffset(centerY, ink.node)
		local nodeImg = image(MENU_DIR .. "collection_node.png")

		if nodeImg then
			g.setColor(1, 1, 1, infoValue.done and 1 or 0.55)
			g.draw(nodeImg, x0, nodeY)
		end

		if infoValue.done then
			fillRect(x0 + 1, nodeY + 1, 16, 16, COLOR_CREAM)
		end

		drawGlyph(infoValue.glyph, x0 + 9, nodeY + 9, 0.5, infoValue.done)
	else
		g.setColor(1, 1, 1, 1)
		g.draw(achImg, x0 - 3, centerOffset(centerY, ink.coin))
	end

	local nameRight = x1
	local progress = progressText(infoValue)

	if infoValue.done then
		local checkImg = image(ICON_DIR .. "done_check.png")

		if checkImg then
			local checkW = checkImg:getWidth()

			g.setColor(1, 1, 1, 1)
			g.draw(checkImg, x1 - checkW + 1, centerOffset(centerY, ink.check))

			nameRight = x1 - checkW - 8
		end
	elseif progress then
		local progressW = math.ceil(uiFont():getWidth(progress))

		drawTextFit(progress, x1 - progressW, centerOffset(centerY, ink.text), progressW, selected and COLOR_RUST or COLOR_TAUPE, "right")

		nameRight = x1 - progressW - 8
	end

	local nameX = x0 + 25
	local nameBaseY = y + 4

	drawTextFit(infoValue.name, nameX, nameBaseY - ink.text[1], nameRight - nameX, selected and COLOR_RUST or (infoValue.done and COLOR_INK or COLOR_TAUPE))

	local statusText, statusDone = status(infoValue)
	local smallFontObj, smallScale = smallFont()

	g.setFont(smallFontObj)
	setColor(selected and COLOR_RUST or (statusDone and COLOR_GRAPE or COLOR_TAUPE))
	g.print(statusText, nameX, nameBaseY + (ink.text[2] - ink.text[1]) + 1 + 3 - ink.small[1], 0, smallScale, smallScale)

	hits["item" .. index] = {
		x = x0 - 5,
		y = y,
		w = x1 - x0 + 11,
		h = pitch,
	}
end

function M.factionRows()
	local g = game()
	local rows = {}

	for i, id in ipairs(require("src.data.faction").ids) do
		rows[i] = {
			id = id,
			name = text("faction." .. id),
			done = g.factionDone and g.factionDone(id) == true,
			icon = "src/sprites/icons/sloticons/" .. id .. ".png",
		}
	end

	return rows
end

local FACTION_TIP = {
	gap = 6,
	textX = 26,
	x = 492,
	row = 20,
	pad = 8,
	right = 636,
	y = 92,
	rim = {
		0.24313725490196078,
		0.20784313725490197,
		0.27450980392156865,
		1,
	},
}
M.FACTION_TIP = FACTION_TIP

function M.factionTipSize(font)
	local checkImg = image(ICON_DIR .. "done_check.png")
	local rows = M.factionRows()
	local maxNameW = 0

	for _, row in ipairs(rows) do
		maxNameW = math.max(maxNameW, font:getWidth(row.name))
	end

	return FACTION_TIP.textX + maxNameW + FACTION_TIP.gap + (checkImg and checkImg:getWidth() or 0) + FACTION_TIP.pad * 2,
		#rows * FACTION_TIP.row + FACTION_TIP.pad * 2 - 2
end

-- 选中 ACH_SYNERGY_ALL 时旁置的派系完成情况浮窗
local function drawFactionTip(dy)
	local g = love.graphics
	local ui = rawget(_G, "ui")
	local tooltip = ui and ui.tooltip
	local checkImg = image(ICON_DIR .. "done_check.png")
	local font = tooltip and tooltip.font or uiFont()
	local w, h = M.factionTipSize(font)
	local x = math.min(FACTION_TIP.x, FACTION_TIP.right - w)
	local y = FACTION_TIP.y + dy

	if not tooltip or not tooltip.drawPixelRoundedRect then
		fillRect(x, y, w, h, { 0, 0, 0 }, 0.95)
	else
		tooltip:drawPixelRoundedRect(x, y, w, h, { 0, 0, 0, 0.95 }, nil)
	end

	g.setFont(font)

	for i, row in ipairs(M.factionRows()) do
		local rowY = y + FACTION_TIP.pad + (i - 1) * FACTION_TIP.row

		require("src.ui.widgets").faction_badge.drawIcon(image(row.icon), x + FACTION_TIP.pad, rowY, 1, 1, FACTION_TIP.rim, not row.done and 0.55 or nil)

		local grey = row.done and 1 or 0.55

		g.setColor(grey, grey, grey, 1)
		g.print(row.name, x + FACTION_TIP.pad + FACTION_TIP.textX, rowY + 4)

		if row.done and checkImg then
			g.setColor(1, 1, 1, 1)
			g.draw(checkImg, x + w - FACTION_TIP.pad - checkImg:getWidth(), rowY + math.floor((18 - checkImg:getHeight()) / 2))
		end
	end
end

local function drawPanel(dy)
	local g = love.graphics
	local x0 = LAYOUT.x0
	local x1 = LAYOUT.x1
	local font = uiFont()
	local ink = M.INK_ROWS
	local labelY = LAYOUT.firstLine + dy - ink.text[1]
	local centerY = labelY + (ink.text[1] + ink.text[2]) / 2

	local medal = image(ICON_DIR .. "header_medal.png")

	if medal then
		g.setColor(1, 1, 1, 1)
		g.draw(medal, x0 + 3, centerOffset(centerY, ink.medal))
	end

	local unlocked, total = counts(currentCategory())

	g.setFont(font)
	setColor(COLOR_GRAPE)
	g.print(string.format("%d/%d", unlocked, total), x0 + 18, labelY)

	local maxLabelW = 0

	for _, category in ipairs(M.CATEGORIES) do
		maxLabelW = math.max(maxLabelW, font:getWidth(text(category.label)))
	end

	local labelPad = math.ceil(maxLabelW / 2) + 12
	local centerX = x1 - labelPad
	local arrowY = centerOffset(centerY, ink.arrow)
	local arrowW = font:getWidth(">")

	setColor(state.hover == "prev" and COLOR_HOVER or COLOR_INK)
	g.print("<", centerX - labelPad - 2, arrowY)
	setColor(state.hover == "next" and COLOR_HOVER or COLOR_INK)
	g.print(">", x1 - arrowW + 1, arrowY)

	local label = text(currentCategory().label)

	setColor(COLOR_INK)
	g.print(label, math.floor(centerX - font:getWidth(label) / 2 + 0.5), labelY)

	hits.prev = { x = centerX - labelPad - 8, y = labelY - 4, w = 16, h = 17 }
	hits.next = { x = x1 - 11, y = labelY - 4, w = 16, h = 17 }

	fillRect(x0 - 5, LAYOUT.headerRule + dy, x1 - x0 + 11, 1, COLOR_SAND)

	local infos = currentInfos()
	local rowsTop = LAYOUT.rows + dy
	local shown = M.ROWS_SHOWN

	state.scroll = math.max(0, math.min(state.scroll, math.max(0, #infos - shown)))

	for key in pairs(hits) do
		if key:match("^item") then
			hits[key] = nil
		end
	end

	for i = 1, shown do
		local index = state.scroll + i
		local infoValue = infos[index]

		if not infoValue then
			break
		end

		drawRow(infoValue, index, rowsTop + (i - 1) * LAYOUT.pitch, index % 2 == 0)
	end

	local kit = require("src.ui.ranking").kit

	if kit then
		kit.drawScrollbar(LAYOUT.scrollX, rowsTop, shown * LAYOUT.pitch, state.scroll, #infos, shown)
	end

	barState = {
		x = LAYOUT.scrollX - 1,
		y = rowsTop,
		w = 7,
		h = shown * LAYOUT.pitch,
		count = #infos,
		shown = shown,
	}

	fillRect(x0 - 5, LAYOUT.descRule + dy, x1 - x0 + 11, 1, COLOR_SAND)

	local selInfo = infos[state.sel]

	if selInfo then
		drawTextBlock(selInfo.desc, x0, LAYOUT.descY + dy, x1 - x0 + 1, LAYOUT.descH, COLOR_GRAPE)
	end

	local totalUnlocked, totalCount = counts()
	local smallFontObj, smallScale = smallFont()
	local totalText = text("achievements_total") .. " " .. string.format("%d/%d", totalUnlocked, totalCount)

	g.setFont(smallFontObj)
	setColor(COLOR_TAUPE)
	g.print(totalText, x1 - math.ceil(smallFontObj:getWidth(totalText) * smallScale) + 1, LAYOUT.bottomRule + dy + 6, 0, smallScale, smallScale)

	if selInfo and selInfo.id == "ACH_SYNERGY_ALL" then
		drawFactionTip(dy)
	end
end

function M.draw()
	if not state.open then
		return
	end

	local g = love.graphics

	g.push("all")

	hits.next = nil
	hits.prev = nil

	if not state.closing then
		g.setColor(0, 0, 0, 0.65)
		g.rectangle("fill", 0, 0, 640, 360)
	end

	local translateY = math.floor((state.y or -360) + 0.5)
	local paperY = paperOffset()

	g.push()
	g.translate(0, translateY)
	g.setColor(1, 1, 1, 1)

	local rope = image(MENU_DIR .. "optionwindowrope.png")
	local windowImg = image(MENU_DIR .. "optionwindow.png")
	local paper = image(MENU_DIR .. "optionpaperbackground.png")
	local topbar = image(MENU_DIR .. "optionwindow_topbar.png")
	local kit = require("src.ui.ranking").kit

	if rope then
		g.draw(rope, 0, 0)
	end

	if windowImg then
		g.draw(windowImg, 0, 0)
	end

	if paper and paperY and kit then
		local yy = math.floor(paperY + 0.5)

		kit.drawPaper(paper, LAYOUT.paperTop + yy, yy)
	end

	g.setColor(1, 1, 1, 1)

	if topbar then
		g.draw(topbar, 0, 0)
	end

	local title = image("src/sprites/mainmenu/achievementtitle.png")

	if title then
		g.draw(title, 320 - math.floor(title:getWidth() / 2), 23)
	end

	g.pop()

	if paperY then
		local ok, err = pcall(drawPanel, translateY + math.floor(paperY + 0.5))

		if not ok then
			print("[achievements] draw failed: " .. tostring(err))
		end
	end

	local backImg = image("src/sprites/mainmenu/backbutton.png")

	if backImg and not state.closing then
		local bw, bh = backImg:getDimensions()
		local scale = state.backScale or 0.9

		g.setColor(1, 1, 1, 1)
		g.draw(backImg, 60, 60, 0, scale, scale, bw / 2, bh / 2)

		hits.back = {
			x = 60 - bw * 0.45,
			y = 60 - bh * 0.45,
			w = bw * 0.9,
			h = bh * 0.9,
		}
	end

	local controller = rawget(_G, "Controller")

	if controller and controller.mark and not state.closing then
		local keys = { "back", "prev", "next" }

		for i = 1, #currentCategory().ids do
			keys[#keys + 1] = "item" .. i
		end

		for _, key in ipairs(keys) do
			local rect = hits[key]

			if rect then
				controller.mark("achievements", key, rect.x, rect.y, rect.w, rect.h)
			end
		end
	end

	g.pop()
end

function M._hits()
	return hits
end

function M._bar()
	return barState
end

function M._reset()
	state.drag = nil
	state.scroll = 0
	state.sel = 1
	state.cat = 1
	state.closing = false
	state.open = false
	barState = nil
	hits = {}
end

return M
