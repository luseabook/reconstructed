-- src/ui/ranking.lua
-- Reconstructed from LuaJIT bytecode (Slotbound iOS port).
-- Leaderboard / ranking panel UI: paper-window panel with view switching
-- (global / around / friends / country / previous season), difficulty
-- selector for campaign stages, scrolling rows, scrollbar dragging, plus
-- the main-menu crown button and per-stage place badges. Text is laid out
-- per glyph run with pluggable font faces (bitmap fonts + a Chinese TTF).

if jit then
	jit.off(true, true)
end

local language = require("src.data.language")

local M = {
	LAYOUT = {
		selector = 34,
		scrollX = 437,
		nameX = 231,
		rankR = 223,
		x1 = 427,
		x0 = 210,
		pitch = 15,
		rows = 132,
		headerRule = 128,
		header = 119,
		firstLine = 100,
		titleY = 23,
		bottomRule = 262,
		topRule = 93,
		artBottom = 285,
		artTop = 131,
		paperR = 463,
		paperX = 179,
		paperTop = 72
	}
}

local function rgb(r, g, b)
	return {
		r / 255,
		g / 255,
		b / 255
	}
end

local INK = rgb(18, 17, 14)
local PLUM = rgb(46, 34, 47)
local TAN = rgb(138, 122, 95)
local SAND = rgb(187, 173, 133)
local PALE = rgb(207, 201, 164)
local GOLD = rgb(232, 214, 140)
local RUST = rgb(150, 62, 40)

local LAYOUT = M.LAYOUT

M.VIEWS = {
	"global",
	"around",
	"friends",
	"country"
}
M.VIEWS_WITH_PREVIOUS = {
	"global",
	"around",
	"friends",
	"country",
	"previous"
}
M.VIEW_KEYS = {
	friends = "ranking_view_friends",
	around = "ranking_view_around",
	global = "ranking_view_global",
	previous = "ranking_view_previous",
	country = "ranking_view_country"
}
M.COUNTRY_MAX = 100
M.SEASON_INK = rgb(118, 94, 104)
M.state = {
	paperT = 0,
	backScale = 0.9,
	scroll = 0,
	view = 1,
	closing = false,
	open = false,
	v = 0,
	stage = 1,
	y = -360,
	t = 0
}

local state = M.state

local hitRects = {}

local function getLeaderboard()
	return require("src.leaderboard")
end

function M.available()
	local lb = getLeaderboard()

	return lb.enabled and lb.enabled() == true
end

function M.isOpen()
	return state.open == true
end

function M.isCampaign()
	return state.open == true and state.difficulty ~= nil
end

local function callGlobal(name, ...)
	local fn = rawget(_G, name)

	if type(fn) == "function" then
		return fn(...)
	end
end

function M.openResult(result)
	local finished = require("src.game.run_report").finishedCampaign(result)

	if finished then
		return M.open(finished.stage, finished.difficulty)
	end

	return M.open(type(result) == "table" and (result.stage or result.currentStage) or 1)
end

function M.open(stage, difficulty)
	if not state.open then
		state.v = 0
		state.y = M.motion().hiddenY
	end

	state.paperT = 0
	state.t = 0
	state.closing = false
	state.open = true
	state.stage = math.max(1, math.floor(tonumber(stage) or 1))
	state.difficulty = tonumber(difficulty) and math.max(1, math.min(3, math.floor(tonumber(difficulty)))) or nil
	state.key = state.difficulty and getLeaderboard().campaignKey(state.stage, state.difficulty) or state.stage
	state.bar = nil
	state.drag = nil
	state.pressed = nil
	state.hover = nil
	state.scroll = 0
	state.view = 1
	state.backScale = 0.9

	hitRects = {}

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

local imageCache = {}

local function imageFor(path)
	if M._images and M._images[path] ~= nil then
		return M._images[path] or nil
	end

	if imageCache[path] == nil then
		local ok, img = pcall(love.graphics.newImage, path)

		if ok and img then
			img:setFilter("nearest", "nearest")
		end

		imageCache[path] = ok and img or false
	end

	return imageCache[path] or nil
end

M.CROWN = "src/sprites/mainmenu/crownbutton.png"

local TROPHY_PATHS = {
	"src/sprites/icons/menu/trophy.png",
	"src/sprites/icons/menu/trophy_silver.png",
	"src/sprites/icons/menu/trophy_bronze.png",
	"src/sprites/icons/menu/trophy_plain.png"
}

function M.crownImage()
	return imageFor(M.CROWN)
end

function M.drawCrownGlyph(img, cx, cy, scale, ox, oy, place, alpha)
	if not img or not tonumber(place) or tonumber(place) > 3 then
		return
	end

	local time = love.timer and love.timer.getTime and love.timer.getTime() or 0

	require("src.ui.effects").stone_ready.drawMedal(img, cx, cy, scale, ox, oy, place, time, alpha)
end

local BASE_FONT = "src/data/font/Galmuri9W.fnt"

local FONT_FACES = {
	"src/data/font/Latin/Galmuri9W_La.fnt",
	BASE_FONT,
	"src/data/font/Other/Galmuri9W_L.fnt",
	"src/data/font/Japanese/Galmuri9W_J.fnt",
	"src/data/font/Russian/Galmuri9W_Ru.fnt"
}

local CHINESE_TTF = "src/data/font/Chinese/arkpixel10.ttf"
local CHINESE_SIZE = 10

local sizedFontCache = {}

local function sizedFont(path, size)
	local key = path .. ":" .. tostring(size)

	if sizedFontCache[key] == nil then
		local ok, font = pcall(love.graphics.newFont, path, size, size and "normal" or nil)

		if ok and font then
			font:setFilter("nearest", "nearest")
		end

		sizedFontCache[key] = ok and font or false
	end

	return sizedFontCache[key] or nil
end

local faceCache = {}

local function loadFont(path)
	if faceCache[path] == nil then
		local ok, font = pcall(love.graphics.newFont, path)

		if ok and font then
			font:setFilter("nearest", "nearest")

			local fallbacks = {}

			for _, p in ipairs(FONT_FACES) do
				if p ~= path then
					fallbacks[#fallbacks + 1] = sizedFont(p)
				end
			end

			if #fallbacks > 0 then
				pcall(font.setFallbacks, font, unpack(fallbacks))
			end

			require("src.data.font_resolver").rememberPath(font, path)
		end

		faceCache[path] = ok and font or false
	end

	return faceCache[path] or nil
end

function M.koreanFace()
	return loadFont(require("src.data.font_resolver").resolve(BASE_FONT, "ko"))
end

local wrapCache = {}

local layoutCache = setmetatable({}, {
	__mode = "k"
})

local function wrapOne(font)
	wrapCache[font] = wrapCache[font] or {
		{
			font = font
		}
	}

	return wrapCache[font]
end

local langFaceCache = {}

local function facesForLang()
	local lang = _G.currentGameLang or "ko"

	if M._plain then
		return wrapOne(M._plain)
	end

	if langFaceCache[lang] == nil then
		local fontResolver = require("src.data.font_resolver")
		local list

		if fontResolver.isChinese(lang) then
			local fontA = loadFont(BASE_FONT)

			list = {
				{
					ascii = true,
					font = fontA
				},
				{
					font = sizedFont(CHINESE_TTF, CHINESE_SIZE)
				},
				{
					font = fontA
				}
			}
		else
			list = {
				{
					font = loadFont(fontResolver.resolve(BASE_FONT, lang))
				},
				{
					font = sizedFont(CHINESE_TTF, CHINESE_SIZE)
				}
			}
		end

		local filtered = {}

		for _, entry in ipairs(list) do
			if entry.font then
				filtered[#filtered + 1] = entry
			end
		end

		if #filtered == 0 then
			filtered[1] = {
				font = love.graphics.getFont()
			}
		end

		langFaceCache[lang] = filtered
	end

	return langFaceCache[lang]
end

local function plainFont()
	return facesForLang()[1].font
end

local function smallFontTriple()
	if M._small then
		return wrapOne(M._small), M._smallScale or 1, 7
	end

	local f, s = require("src.ui.widgets").text_fit.smallFont(_G.currentGameLang or "ko", plainFont())

	if f then
		return wrapOne(f), s, 7
	end

	return facesForLang(), 1, 9
end

local UTF8_PATTERN = "[%z\1-\127\194-\244][\128-\191]*"

local function pickFace(text, faces)
	for _, face in ipairs(faces) do
		if not face.ascii or #text <= 1 then
			local ok, has = pcall(face.font.hasGlyphs, face.font, text)

			if ok and has then
				return face
			end
		end
	end

	return nil
end

local function layoutText(text, faces, flag)
	local perFaces = layoutCache[faces]

	if not perFaces then
		perFaces = {}
		layoutCache[faces] = perFaces
	end

	if perFaces[text] then
		return perFaces[text]
	end

	local runs = {}
	local total = 0
	local current = nil

	for char in text:gmatch(UTF8_PATTERN) do
		local face = pickFace(char, faces)

		if not face then
			char = "?"
			face = faces[1]
		end

		if not current or current.face ~= face then
			current = {
				face = face,
				text = char
			}
			runs[#runs + 1] = current
		else
			current.text = current.text .. char
		end
	end

	for i, run in ipairs(runs) do
		run.w = run.face.font:getWidth(run.text)
		run.gap = i > 1 and ((runs[i - 1].face.ascii == true) ~= (run.face.ascii == true)) and 2 or 0
		total = total + run.gap + run.w
	end

	local result = {
		runs = runs,
		width = total
	}

	if flag ~= false then
		perFaces[text] = result
	end

	return result
end

local function textWidth(text, faces, scale)
	return math.floor(layoutText(text, faces or facesForLang()).width * (scale or 1) + 0.5)
end

local function tr(key)
	return language.getText(key, _G.currentGameLang or "ko")
end

local function setColor(color, alpha)
	love.graphics.setColor(color[1], color[2], color[3], alpha or 1)
end

local function fillRect(x, y, w, h, color)
	setColor(color)
	love.graphics.rectangle("fill", x, y, w, h)
end

local function drawText(text, x, y, color, align, faces, scale)
	faces = faces or facesForLang()
	scale = scale or 1

	local layout = layoutText(text, faces)
	local w = math.floor(layout.width * scale + 0.5)

	if align == "right" then
		x = x - (w - 1) + 1
	elseif align == "center" then
		x = math.floor(x - (w - 1) / 2 + 0.5)
	end

	setColor(color)

	local penX = math.floor(x)
	local penY = math.floor(y - scale)

	for _, run in ipairs(layout.runs) do
		penX = penX + run.gap * scale

		love.graphics.setFont(run.face.font)
		love.graphics.print(run.text, penX, penY, 0, scale, scale)

		penX = penX + run.w * scale
	end
end

local function drawSmallText(text, x, y, color, align)
	local f, s = smallFontTriple()

	drawText(text, x, y, color, align, f, s)
end

local ZERO_RANGES = {
	{ 0, 31 },
	{ 127, 159 },
	{ 173, 173 },
	{ 847, 847 },
	{ 1564, 1564 },
	{ 4447, 4448 },
	{ 6068, 6069 },
	{ 6158, 6158 },
	{ 8203, 8207 },
	{ 8234, 8238 },
	{ 8288, 8303 },
	{ 12644, 12644 },
	{ 65024, 65039 },
	{ 65279, 65279 },
	{ 65440, 65440 },
	{ 119155, 119162 },
	{ 917504, 921599 }
}

local function decodeUtf8(s)
	local b1, b2, b3, b4 = s:byte(1, 4)

	if #s == 1 then
		return b1
	end

	if #s == 2 then
		return b1 % 32 * 64 + b2 % 64
	end

	if #s == 3 then
		return b1 % 16 * 4096 + b2 % 64 * 64 + b3 % 64
	end

	return b1 % 8 * 262144 + b2 % 64 * 4096 + b3 % 64 * 64 + (b4 or 0) % 64
end

local function inRanges(cp)
	for _, r in ipairs(ZERO_RANGES) do
		if r[1] <= cp and cp <= r[2] then
			return true
		end
	end

	return false
end

local fitNameCache = setmetatable({}, {
	__mode = "k"
})

function M.fitName(name, faces, maxWidth)
	if type(faces) ~= "table" then
		faces = wrapOne(faces)
	end

	name = tostring(name or "")

	if not fitNameCache[faces] then
		fitNameCache[faces] = {}
	end

	local cache = fitNameCache[faces]
	local key = name .. "\0" .. maxWidth

	if cache[key] ~= nil then
		return cache[key] or nil
	end

	local chars = {}

	for char in name:gmatch(UTF8_PATTERN) do
		if not inRanges(decodeUtf8(char)) then
			chars[#chars + 1] = pickFace(char, faces) and char or "?"
		end
	end

	local joined = table.concat(chars)

	if not joined:find("%S") then
		cache[key] = false

		return nil
	end

	local result = joined

	if maxWidth < layoutText(joined, faces, false).width then
		result = nil

		while #chars > 0 do
			chars[#chars] = nil

			local cand = table.concat(chars):gsub("%s+$", "") .. "..."

			if layoutText(cand, faces, false).width <= maxWidth then
				result = cand

				break
			end
		end

		if #chars == 0 then
			result = "..."
		end
	end

	cache[key] = result

	return result
end

function M.topPercent(rank, total)
	local r = tonumber(rank)
	local t = tonumber(total)

	if not r or not t or t <= 0 or r < 1 then
		return nil
	end

	return math.max(1, math.min(100, math.ceil(r / t * 100)))
end

function M.waveOf(score)
	return math.floor((tonumber(score) or 0) / 100)
end

function M.formatClear(cs)
	local t = math.floor((tonumber(cs) or 0) / 10 + 0.5)
	local h = math.floor(t / 360000)
	local m = math.floor(t % 360000 / 6000)
	local s = t % 6000 / 100

	if h > 0 then
		return string.format("%d:%02d:%05.2f", h, m, s)
	end

	return string.format("%d:%05.2f", m, s)
end

local function scoreText(score)
	if state.difficulty then
		local s = M.formatClear(score)

		if s then
			return s
		end
	end

	return tostring(M.waveOf(score))
end

local function mousePos()
	local mx, my = love.mouse.getPosition()
	local scale = rawget(_G, "screenScale") or 1
	local ox = rawget(_G, "screenOffsetX") or 0
	local oy = rawget(_G, "screenOffsetY") or 0

	return (mx - ox) / scale, (my - oy) / scale
end

function M.motion()
	local ui = rawget(_G, "ui")
	local overlay = (type(ui) == "table" and ui.pauseOverlay) or {}
	local spring = overlay.spring or {}

	return {
		hiddenY = overlay.hiddenY or -360,
		visibleY = overlay.visibleY or 0,
		snapEps = overlay.snapEps or 0.5,
		k = spring.k or 90,
		damping = spring.damping or 14,
		maxVel = spring.maxVel or 2000
	}
end

M.PAPER_RISE = 40
M.PAPER_DROP = 0.45
M.PAPER_DELAY = 0.08

local function stepMotion(dt)
	local m = M.motion()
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

local function paperOffset()
	local x = (state.paperT or 0) - M.PAPER_DELAY

	if x < 0 then
		return nil
	end

	local p = math.min(1, x / M.PAPER_DROP)

	return -M.PAPER_RISE * (1 - (1 - (1 - p) * (1 - p) * (1 - p)))
end

local function hitRect(rect, x, y)
	return rect and rect.x <= x and x < rect.x + rect.w and rect.y <= y and y < rect.y + rect.h
end

local filterCache = {}

local function viewsList()
	local lb = getLeaderboard()
	local season = lb.season and lb.season()
	local base = season and season.previousId and M.VIEWS_WITH_PREVIOUS or M.VIEWS

	if lb.noFriends and lb.noFriends() then
		if not filterCache[base] then
			local filtered = {}

			for _, v in ipairs(base) do
				if v ~= "friends" then
					filtered[#filtered + 1] = v
				end
			end

			filterCache[base] = filtered
		end

		return filterCache[base]
	end

	return base
end

local function currentView()
	return viewsList()[state.view] or "global"
end

local function isGlobalLike(view)
	return view == "global" or view == "previous" or view == "country"
end

local function rowsShown()
	return isGlobalLike(currentView()) and 7 or 8
end

local function rowsOf(viewObj)
	return viewObj and viewObj.rows or {}
end

local scrollTimes = {}

local function drawScrollingName(text, cx, y, color, maxWidth)
	local maxScroll = math.max(0, textWidth(text) - 1 - maxWidth)
	local t = love.timer and love.timer.getTime and love.timer.getTime() or 0

	if not scrollTimes[text] then
		scrollTimes[text] = t
	end

	local offset = require("src.ui.effects").text_scroll_motion.offset(t - scrollTimes[text], maxScroll) or 0
	local centerX = math.floor(cx - (maxWidth - 1) / 2 + 0.5)

	love.graphics.push("all")

	local ax, ay = love.graphics.transformPoint(centerX - 1, y - 6)
	local bx, by = love.graphics.transformPoint(centerX + maxWidth + 1, y + 16)

	love.graphics.intersectScissor(math.ceil(ax), math.ceil(ay), math.max(0, math.floor(bx) - math.ceil(ax)), math.max(0, math.floor(by) - math.ceil(ay)))
	drawText(text, centerX - math.floor(offset + 0.5), y, color)
	love.graphics.pop()
end

function M._viewLabel(view)
	if view ~= "country" then
		local label = tr(M.VIEW_KEYS[view])

		return label, textWidth(label) - 1
	end

	local lb = getLeaderboard()
	local code = lb.countryCode and lb.countryCode(state.key or state.stage)
	local label = code and "country_" .. code
	local text = label and tr(label)

	if not label or not text or text == label then
		label = tr(M.VIEW_KEYS.country)
	else
		label = text
	end

	local w = textWidth(label) - 1

	if w <= M.COUNTRY_MAX then
		return label, w
	end

	local f, s, lh = smallFontTriple()
	local w2 = textWidth(label, f, s) - 1

	if w2 <= M.COUNTRY_MAX then
		return label, w2, f, s, lh
	end

	return label, M.COUNTRY_MAX, nil, nil, nil, true
end

function M._measureLabel(text)
	local f, s = smallFontTriple()
	local count = 0

	for char in text:gmatch(UTF8_PATTERN) do
		if not pickFace(char, facesForLang()) then
			count = count + 1
		end
	end

	return textWidth(text) - 1, textWidth(text, f, s) - 1, count
end

local function drawWordRow(words, x, y, align, color)
	local f, s, lh = smallFontTriple()
	local widths = {}
	local total = 0

	for i, word in ipairs(words) do
		widths[i] = textWidth(word, f, s) - 1
		total = total + widths[i]
	end

	total = total + (#words - 1) * 9

	if not x then
		return total
	end

	if align == "right" then
		x = x - total + 1
	end

	for i, word in ipairs(words) do
		drawText(word, x, y, color, nil, f, s)

		x = x + widths[i]

		if i < #words then
			fillRect(x + 4, y + math.floor((lh - 1) / 2), 1, 1, color)

			x = x + 9
		end
	end

	return total
end

local function seasonLines(view)
	local lb = getLeaderboard()
	local season = lb.season and lb.season()

	if not season then
		return nil
	end

	local lang = _G.currentGameLang or "ko"

	if view == "previous" then
		return season.previousId and {
			string.format(tr("ranking_season_final_fmt"), season.previousId)
		} or nil
	end

	local lines = {
		string.format(tr("ranking_season_fmt"), season.id)
	}

	if season.secondsLeft then
		if season.secondsLeft <= 0 then
			lines[2] = tr("ranking_season_soon")
		elseif season.secondsLeft < 86400 then
			lines[2] = language.getPlural("ranking_hours_left", math.max(1, math.ceil(season.secondsLeft / 3600)), lang)
		else
			lines[2] = language.getPlural("ranking_days_left", math.floor(season.secondsLeft / 86400), lang)
		end
	end

	return lines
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

	stepMotion(dt)

	if not state.open then
		return
	end

	local mx, my = mousePos()

	if state.drag then
		if not love.mouse.isDown(1) then
			state.drag = nil
		else
			M.dragBarTo(my)
		end
	end

	local hover = nil

	for name, rect in pairs(hitRects) do
		if hitRect(rect, mx, my) then
			hover = name
		end
	end

	if hover ~= state.hover and hover and not (rawget(_G, "Controller") and Controller.muteHover and Controller.muteHover()) then
		callGlobal("playMenuHoverSound")
	end

	state.hover = hover

	local backTarget = state.pressed == "back" and 0.85 or hover == "back" and 1 or 0.9

	state.backScale = state.backScale + (backTarget - state.backScale) * math.min(1, dt * 12)
end

function M.switchView(delta)
	state.view = (state.view - 1 + delta) % #viewsList() + 1
	state.drag = nil
	state.scroll = 0

	callGlobal("playButtonClickSound")

	return true
end

M.DIFFICULTY_KEYS = {
	"difficulty_easy",
	"difficulty_normal",
	"difficulty_hard"
}

function M.switchDifficulty(delta)
	if not state.difficulty then
		return false
	end

	state.difficulty = (state.difficulty - 1 + delta) % 3 + 1
	state.key = getLeaderboard().campaignKey(state.stage, state.difficulty)
	state.drag = nil
	state.scroll = 0

	callGlobal("playButtonClickSound")

	return true
end

function M.scrollBy(delta)
	local lb = getLeaderboard()
	local viewObj = lb.view(state.key or state.stage, currentView())
	local maxScroll = math.max(0, #rowsOf(viewObj) - rowsShown())
	local newScroll = math.max(0, math.min(maxScroll, state.scroll + delta))

	if newScroll == state.scroll then
		return false
	end

	state.scroll = newScroll

	return true
end

M.BAR_PAD = 5

local function thumbFor(bar)
	return M.kit.scrollThumb(bar.y, bar.h, state.scroll, bar.count, bar.shown)
end

function M.dragBarTo(my)
	local bar = state.bar
	local drag = state.drag

	if not bar or not drag then
		return
	end

	local ty, th, travel = thumbFor(bar)
	local range = bar.count - bar.shown
	local frac = travel > 0 and (my - drag.grabY - bar.y) / travel or 0

	state.scroll = math.max(0, math.min(range, math.floor(frac * range + 0.5)))
end

function M.beginBarDrag(x, y)
	local bar = state.bar

	if not bar or bar.count <= bar.shown then
		return false
	end

	if x < bar.x - M.BAR_PAD or x > bar.x + bar.w + M.BAR_PAD or y < bar.y or y > bar.y + bar.h then
		return false
	end

	local ty, th = thumbFor(bar)
	local onThumb = ty <= y and y <= ty + th

	state.drag = {
		grabY = onThumb and y - ty or th * 0.5
	}

	if not onThumb then
		M.dragBarTo(y)
	end

	return true
end

function M.mousepressed(x, y, button)
	if not state.open then
		return false
	end

	if state.closing or (state.paperT or 0) < M.PAPER_DELAY + 0.15 then
		return true
	end

	state.pressed = nil

	if (button == nil or button == 1) and M.beginBarDrag(x, y) then
		return true
	end

	for name, rect in pairs(hitRects) do
		if hitRect(rect, x, y) then
			state.pressed = name
		end
	end

	return true
end

function M.mousereleased(x, y, button)
	if not state.open then
		return false
	end

	if state.drag then
		state.pressed = nil
		state.drag = nil

		return true
	end

	local pressed = state.pressed

	state.pressed = nil

	if pressed and hitRect(hitRects[pressed], x, y) then
		if pressed == "back" then
			callGlobal("playButtonClickSound")
			M.close()
		elseif pressed == "prev" then
			M.switchView(-1)
		elseif pressed == "next" then
			M.switchView(1)
		elseif pressed == "dprev" then
			M.switchDifficulty(-1)
		elseif pressed == "dnext" then
			M.switchDifficulty(1)
		end
	end

	return true
end

function M.wheelmoved(dx, dy)
	if not state.open then
		return false
	end

	dy = tonumber(dy) or 0

	if dy ~= 0 then
		M.scrollBy(dy > 0 and -1 or 1)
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
		M.switchView(-1)
	elseif key == "right" or key == "d" then
		M.switchView(1)
	elseif key == "up" or key == "w" then
		M.scrollBy(-1)
	elseif key == "down" or key == "s" then
		M.scrollBy(1)
	end

	return true
end

local quadCache = {}

local function drawTrophy(path, x, y)
	local img = imageFor(TROPHY_PATHS[path])

	if not img then
		return
	end

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(img, x - 1, y - 2)
end

local function drawRow(row, y, isMine, zebra)
	local x0, x1, pitch = LAYOUT.x0, LAYOUT.x1, LAYOUT.pitch

	if isMine then
		fillRect(x0 - 5, y, x1 - x0 + 11, pitch, GOLD)
	elseif zebra then
		fillRect(x0 - 5, y, x1 - x0 + 11, pitch, PALE)
	end

	local textY = y + math.floor((pitch - 1) / 2) - 4
	local color = isMine and RUST or INK
	local rank = tonumber(row.rank) or 0

	if rank >= 1 and rank <= 3 then
		drawTrophy(rank, LAYOUT.rankR - 13, y + math.floor((pitch - 12) / 2))
	else
		drawText(tostring(rank), LAYOUT.rankR, textY, color, "right")
	end

	local scoreStr = scoreText(row.score)

	drawText(scoreStr, x1, textY, color, "right")

	local name = row.name or getLeaderboard().nameOf(row)
	local maxW = x1 - (textWidth(scoreStr) - 1) + 1 - 10 - LAYOUT.nameX
	local fitted = name and M.fitName(name, facesForLang(), maxW)

	if fitted then
		drawText(fitted, LAYOUT.nameX, textY, color)
	else
		drawText(name and "-" or "...", LAYOUT.nameX, textY, TAN)
	end
end

local function drawCentered(key, y, h)
	drawText(tr(key), LAYOUT.paperX + math.floor((LAYOUT.paperR - LAYOUT.paperX) / 2), y + math.floor((h - 9) / 2), TAN, "center")
end

local function drawPanel(dy)
	local x0, x1 = LAYOUT.x0, LAYOUT.x1
	local lb = getLeaderboard()
	local viewName = currentView()
	local viewObj = lb.view(state.key or state.stage, viewName)
	local rows = rowsOf(viewObj)
	local myId = lb.myId()
	local firstLineY = LAYOUT.firstLine + dy
	local lang = _G.currentGameLang or "ko"
	local stageKey = "menu_stage_name_" .. tostring(state.stage)
	local stageName = language.getText(stageKey, lang)

	if stageName == stageKey then
		stageName = "STAGE " .. tostring(state.stage)
	end

	local selectorW = LAYOUT.selector

	for _, vn in ipairs(state.difficulty and {
		viewName
	} or viewsList()) do
		local _, w = M._viewLabel(vn)

		selectorW = math.max(selectorW, math.ceil(w / 2) + 9)
	end

	local rightEdge = x1
	local availW = x1 - selectorW - selectorW - 2 - 12

	if state.difficulty then
		local diffLabelW = 0

		for _, k in ipairs(M.DIFFICULTY_KEYS) do
			diffLabelW = math.max(diffLabelW, textWidth(tr(k)) - 1)
		end

		local halfW = math.ceil(diffLabelW / 2) + 6
		local stageW = textWidth(stageName) - 1

		if availW - x0 - 11 - 2 * halfW < stageW then
			local f, s, lh = smallFontTriple()
			local w2 = textWidth(stageName, f, s) - 1

			if availW - x0 - 11 - 2 * halfW >= w2 then
				drawText(stageName, x0, firstLineY + math.floor((9 - lh) / 2), PLUM, nil, f, s)

				stageW = w2
			else
				stageW = math.max(1, availW - x0 - 11 - 2 * halfW)

				drawScrollingName(stageName, x0 + (stageW - 1) / 2, firstLineY, PLUM, stageW)
			end
		else
			drawText(stageName, x0, firstLineY, PLUM)
		end

		fillRect(x0 + stageW + 4, firstLineY + 4, 1, 1, PLUM)

		local diffX = x0 + stageW + 9 + 2
		local midX = diffX + halfW
		local rightX = diffX + 2 * halfW

		drawText("<", diffX, firstLineY, state.hover == "dprev" and RUST or INK, "center")
		drawText(tr(M.DIFFICULTY_KEYS[state.difficulty]), midX, firstLineY, INK, "center")
		drawText(">", rightX, firstLineY, state.hover == "dnext" and RUST or INK, "right")

		hitRects.dprev = {
			x = diffX - 8,
			y = firstLineY - 4,
			w = 16,
			h = 17
		}
		hitRects.dnext = {
			x = rightX - 11,
			y = firstLineY - 4,
			w = 16,
			h = 17
		}
	else
		if textWidth(stageName) - 1 <= availW - x0 then
			drawText(stageName, x0, firstLineY, PLUM)
		else
			local f, s, lh = smallFontTriple()

			drawText(stageName, x0, firstLineY + math.floor((9 - lh) / 2), PLUM, nil, f, s)
		end

		hitRects.dnext = nil
		hitRects.dprev = nil
	end

	local prevX = x1 - 2 * selectorW

	drawText("<", prevX, firstLineY, state.hover == "prev" and RUST or INK, "center")
	drawText(">", rightEdge, firstLineY, state.hover == "next" and RUST or INK, "right")

	local label, lw, lf, ls, llh, scrollFlag = M._viewLabel(viewName)

	if scrollFlag then
		drawScrollingName(label, x1 - selectorW, firstLineY, INK, M.COUNTRY_MAX)
	else
		drawText(label, x1 - selectorW, firstLineY + (lf and math.floor((9 - llh) / 2) or 0), INK, "center", lf, ls)
	end

	hitRects.prev = {
		x = prevX - 8,
		y = firstLineY - 4,
		w = 16,
		h = 17
	}
	hitRects.next = {
		x = rightEdge - 11,
		y = firstLineY - 4,
		w = 16,
		h = 17
	}

	local f2, s2, lh2 = smallFontTriple()
	local headerY = LAYOUT.header + dy - (lh2 - 7)

	drawSmallText("#", LAYOUT.rankR, headerY, TAN, "right")
	drawSmallText(tr("ranking_col_player"), LAYOUT.nameX, headerY, TAN)
	drawSmallText(tr(state.difficulty and "ranking_col_time" or "endless_best_label"), x1, headerY, TAN, "right")
	fillRect(x0 - 5, LAYOUT.headerRule + dy, x1 - x0 + 11, 1, SAND)

	local rowsY = LAYOUT.rows + dy
	local rowCount = rowsShown()
	local rowsH = rowCount * LAYOUT.pitch

	if #rows == 0 then
		drawCentered(viewObj.status == "loading" and "ranking_loading" or (viewObj.status == "error" or viewObj.status == "unavailable") and "ranking_error" or viewName == "friends" and "ranking_friends_empty" or "ranking_empty", rowsY, rowsH)
	else
		state.scroll = math.max(0, math.min(state.scroll, math.max(0, #rows - rowCount)))

		for i = 1, rowCount do
			local row = rows[state.scroll + i]

			if not row then
				break
			end

			drawRow(row, rowsY + (i - 1) * LAYOUT.pitch, myId ~= nil and row.id == myId, (state.scroll + i) % 2 == 0)
		end
	end

	M.kit.drawScrollbar(LAYOUT.scrollX, rowsY, rowsH, state.scroll, #rows, rowCount)

	state.bar = {
		x = LAYOUT.scrollX,
		y = rowsY,
		w = 5,
		h = rowsH,
		count = #rows,
		shown = rowCount
	}

	local meView = lb.view(state.key or state.stage, viewName == "previous" and "previousMe" or "me")
	local meRow = meView and meView.rows and meView.rows[1]

	if meRow and myId and meRow.id ~= myId then
		meRow = nil
	end

	if viewName == "country" then
		meRow = meRow and (viewObj.myRank and {
			id = meRow.id,
			user = meRow.user,
			name = meRow.name,
			rank = viewObj.myRank,
			score = meRow.score
		} or nil)
	end

	if isGlobalLike(viewName) then
		local ruleY = LAYOUT.bottomRule + dy - 3 - LAYOUT.pitch

		fillRect(x0 - 5, ruleY - 4, x1 - x0 + 11, 1, SAND)

		if not meRow then
			fillRect(x0 - 5, ruleY, x1 - x0 + 11, LAYOUT.pitch, GOLD)
			drawText(tr(meView.status == "loading" and "ranking_loading" or "ranking_no_entry"), LAYOUT.paperX + math.floor((LAYOUT.paperR - LAYOUT.paperX) / 2), ruleY + math.floor((LAYOUT.pitch - 1) / 2) - 4, RUST, "center")
		else
			drawRow(meRow, ruleY, true, false)
		end
	end

	local bottomY = LAYOUT.bottomRule + dy + 7
	local season = seasonLines(viewName)
	local total = tonumber(viewObj.total) or tonumber(meView and meView.total)
	local foot = nil

	if total and total > 0 then
		foot = {
			language.getPlural("ranking_players", total, lang)
		}

		if meRow and M.topPercent(meRow.rank, total) then
			foot[2] = string.format(tr("ranking_top_fmt"), M.topPercent(meRow.rank, total))
		end
	end

	local availFoot = x1 - x0 + 1 - 12

	if season and foot and #foot > 1 and availFoot < drawWordRow(season) + drawWordRow(foot) then
		foot[2] = nil
	end

	if season then
		drawWordRow(season, x0, bottomY, "left", M.SEASON_INK)
	end

	if foot then
		drawWordRow(foot, x1, bottomY, "right", TAN)
	end
end

function M.draw()
	if not state.open then
		return
	end

	love.graphics.push("all")

	local fade = state.closing and 0 or 1

	if not state.closing then
		love.graphics.setColor(0, 0, 0, 0.65)
		love.graphics.rectangle("fill", 0, 0, 640, 360)
	end

	local winY = math.floor((state.y or -360) + 0.5)
	local paperOff = paperOffset()

	love.graphics.push()
	love.graphics.translate(0, winY)
	love.graphics.setColor(1, 1, 1, 1)

	local rope = imageFor("src/sprites/background/menu/optionwindowrope.png")
	local win = imageFor("src/sprites/background/menu/optionwindow.png")
	local paper = imageFor("src/sprites/background/menu/optionpaperbackground.png")
	local topbar = imageFor("src/sprites/background/menu/optionwindow_topbar.png")

	if rope then
		love.graphics.draw(rope, 0, 0)
	end

	if win then
		love.graphics.draw(win, 0, 0)
	end

	if paper and paperOff then
		M.kit.drawPaper(paper, LAYOUT.paperTop + math.floor(paperOff + 0.5), math.floor(paperOff + 0.5))
	end

	love.graphics.setColor(1, 1, 1, 1)

	if topbar then
		love.graphics.draw(topbar, 0, 0)
	end

	local title = imageFor("src/sprites/mainmenu/rankingtitle.png")

	if title then
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(title, 320 - math.floor(title:getWidth() / 2), LAYOUT.titleY)
	end

	love.graphics.pop()

	if paperOff then
		drawPanel(winY + math.floor(paperOff + 0.5))
	else
		state.bar = nil
		hitRects.dnext = nil
		hitRects.dprev = nil
		hitRects.next = nil
		hitRects.prev = nil
	end

	local back = imageFor("src/sprites/mainmenu/backbutton.png")

	if back and not state.closing then
		local bw, bh = back:getDimensions()
		local scale = state.backScale or 0.9

		love.graphics.setColor(1, 1, 1, math.min(1, fade))
		love.graphics.draw(back, 60, 60, 0, scale, scale, bw / 2, bh / 2)

		hitRects.back = {
			x = 60 - bw * 0.45,
			y = 60 - bh * 0.45,
			w = bw * 0.9,
			h = bh * 0.9
		}
	end

	local controller = rawget(_G, "Controller")

	if controller and controller.mark and not state.closing then
		for _, name in ipairs({
			"back",
			"dprev",
			"dnext",
			"prev",
			"next"
		}) do
			local rect = hitRects[name]

			if rect then
				controller.mark("ranking", name, rect.x, rect.y, rect.w, rect.h)
			end
		end
	end

	love.graphics.pop()
end

M.kit = {
	drawPaper = function(img, top, extra)
		local w, h = img:getDimensions()
		local paperW = LAYOUT.paperR - LAYOUT.paperX + 1

		local function drawSlice(y0, y1, drawY)
			local key = y0 .. ":" .. y1

			quadCache[key] = quadCache[key] or love.graphics.newQuad(LAYOUT.paperX, y0, paperW, y1 - y0 + 1, w, h)

			love.graphics.draw(img, quadCache[key], LAYOUT.paperX, drawY)
		end

		drawSlice(LAYOUT.artTop, 160, top)

		local y = top + 30
		local bottom = 231 + (extra or 0)

		while y < bottom do
			local step = math.min(70, bottom - y)

			drawSlice(161, 161 + step - 1, y)

			y = y + step
		end

		drawSlice(231, LAYOUT.artBottom, bottom)
	end,
	scrollThumb = function(y, h, scroll, count, shown)
		local thumbH = math.max(16, math.floor(h * math.min(1, shown / math.max(1, count)) + 0.5))

		thumbH = math.min(h, thumbH)

		local travel = h - thumbH
		local thumbY = math.floor(y + travel * math.min(1, scroll / math.max(1, count - shown)) + 0.5)

		if count <= shown then
			thumbY = y
		end

		return thumbY, thumbH, travel
	end,
	drawScrollbar = function(x, y, h, scroll, count, shown)
		love.graphics.setColor(0.19607843137254902, 0.16862745098039217, 0.2196078431372549, 0.4)
		love.graphics.rectangle("fill", x, y, 5, h)

		local ty, th = M.kit.scrollThumb(y, h, scroll, count, shown)
		local bx = x - 1
		local bw = 7

		love.graphics.setColor(0.7215686274509804, 0.6784313725490196, 0.5137254901960784, 0.95)
		love.graphics.rectangle("fill", bx + 1, ty, bw - 2, th)
		love.graphics.rectangle("fill", bx, ty + 1, bw, th - 2)
		love.graphics.setColor(0.22745098039215686, 0.19215686274509805, 0.25882352941176473, 0.98)
		love.graphics.rectangle("fill", bx + 1, ty, bw - 2, 1)
		love.graphics.rectangle("fill", bx + 1, ty + th - 1, bw - 2, 1)
		love.graphics.rectangle("fill", bx, ty + 1, 1, th - 2)
		love.graphics.rectangle("fill", bx + bw - 1, ty + 1, 1, th - 2)

		local gripY = math.floor(ty + th * 0.5 - 2 + 0.5)

		love.graphics.setColor(0.3568627450980392, 0.2901960784313726, 0.37254901960784315, 0.95)
		love.graphics.rectangle("fill", bx + 2, gripY, 3, 1)
		love.graphics.rectangle("fill", bx + 2, gripY + 4, 3, 1)
	end
}

M.menuCrown = {
	pressed = false,
	hovered = false,
	scale = 0.9,
	alpha = 0
}

local function crownPlace(stage)
	local best, bestRank = nil, nil

	for d = 3, 1, -1 do
		local r = M.myPlace(stage, d)

		if r and (not bestRank or r < bestRank) then
			bestRank = r
			best = d
		end
	end

	if best then
		return best, bestRank
	end

	local mm = package.loaded["src.ui.mainmenu"]

	for d = 3, 1, -1 do
		if mm and mm.isDifficultyCleared and mm.isDifficultyCleared(stage, d) then
			return d, nil
		end
	end

	return 1, nil
end

function M.menuCrownUpdate(dt, mx, my, enabled, alphaScale)
	local menuCrown = M.menuCrown
	local target = (enabled and M.available() and (tonumber(alphaScale) or 1)) or 0

	menuCrown.alpha = menuCrown.alpha + (target - menuCrown.alpha) * math.min(1, (tonumber(dt) or 0) * 10)

	if menuCrown.alpha < 0.02 then
		menuCrown.hovered = false
		menuCrown.rect = nil

		return
	end

	local img = M.crownImage()

	if not img then
		return
	end

	local w, h = img:getDimensions()

	menuCrown.rect = {
		x = 580 - w * menuCrown.scale / 2,
		y = 60 - h * menuCrown.scale / 2,
		w = w * menuCrown.scale,
		h = h * menuCrown.scale
	}

	local hovered = not state.open and hitRect(menuCrown.rect, mx, my)

	if hovered and not menuCrown.hovered and not (rawget(_G, "Controller") and Controller.muteHover and Controller.muteHover()) then
		callGlobal("playMenuHoverSound")
	end

	menuCrown.hovered = hovered

	local scaleTarget = menuCrown.pressed and 0.85 or hovered and 1 or 0.9
	local rate = menuCrown.pressed and 20 or hovered and 12 or 10

	menuCrown.scale = menuCrown.scale + (scaleTarget - menuCrown.scale) * math.min(1, (tonumber(dt) or 0) * rate)
end

function M.drawMenuCrown(stage, withGlyph)
	local menuCrown = M.menuCrown

	if menuCrown.alpha < 0.02 then
		return
	end

	local img = M.crownImage()

	if not img then
		return
	end

	local w, h = img:getDimensions()
	local s = 0.82 + 0.18 * math.min(1, menuCrown.alpha)

	love.graphics.setColor(1, 1, 1, menuCrown.alpha)
	love.graphics.draw(img, 580, 60, 0, menuCrown.scale * s, menuCrown.scale * s, w / 2, h / 2)

	menuCrown.difficulty = nil

	if stage then
		local place

		if withGlyph then
			menuCrown.difficulty, place = crownPlace(stage)
		else
			place = M.myPlace(stage)
		end

		M.drawCrownGlyph(img, 580, 60, menuCrown.scale * s, w / 2, h / 2, place, menuCrown.alpha)
	end

	local controller = rawget(_G, "Controller")

	if controller and controller.mark and menuCrown.rect and menuCrown.alpha > 0.5 then
		controller.mark("stage", "ranking", menuCrown.rect.x, menuCrown.rect.y, menuCrown.rect.w, menuCrown.rect.h)
	end
end

function M.menuCrownPress(x, y)
	local menuCrown = M.menuCrown

	if menuCrown.alpha > 0.5 and hitRect(menuCrown.rect, x, y) then
		menuCrown.pressed = true

		return true
	end

	return false
end

function M.menuCrownRelease(x, y, stage)
	local menuCrown = M.menuCrown

	if not menuCrown.pressed then
		return false
	end

	menuCrown.pressed = false

	if hitRect(menuCrown.rect, x, y) then
		callGlobal("playButtonClickSound")
		M.open(stage, menuCrown.difficulty)
	end

	return true
end

M.menuPlace = {
	drawn = {},
	rects = {}
}

function M.myPlace(stage, difficulty)
	if not M.available() then
		return nil
	end

	local lb = getLeaderboard()
	local myId = lb.myId()
	local view = lb.view(difficulty and lb.campaignKey(stage, difficulty) or stage, "me")

	if view and view.rows and view.rows[1] and myId ~= nil and view.rows[1].id == myId then
		return tonumber(view.rows[1].rank)
	end

	return nil
end

function M.trophyImage(rank)
	return imageFor(TROPHY_PATHS[math.max(1, math.min(4, math.floor(tonumber(rank) or 1)))])
end

local CHEVRON_POINTS = {
	{ 0, 0 },
	{ 1, 1 },
	{ 2, 2 },
	{ 1, 3 },
	{ 0, 4 }
}

function M.drawChevron(x, y, color, alpha, outline)
	local function plot(dx, dy)
		for _, p in ipairs(CHEVRON_POINTS) do
			love.graphics.rectangle("fill", x + p[1] + dx, y + p[2] + dy, 1, 1)
		end
	end

	if outline then
		love.graphics.setColor(0.1803921568627451, 0.13333333333333333, 0.1843137254901961, alpha)

		for _, o in ipairs({
			{ -1, 0 },
			{ 1, 0 },
			{ 0, -1 },
			{ 0, 1 }
		}) do
			plot(o[1], o[2])
		end
	end

	love.graphics.setColor(color[1], color[2], color[3], alpha)
	plot(0, 0)
end

function M.setMenuPlace(stage, x, y, w, h, alpha, difficulty)
	if not stage or (tonumber(alpha) or 0) < 0.5 then
		return
	end

	M.menuPlace.drawn[difficulty or "e"] = {
		x = x,
		y = y,
		w = w,
		h = h,
		stage = stage,
		difficulty = difficulty
	}

	local controller = rawget(_G, "Controller")

	if controller and controller.mark then
		controller.mark("stage", "rankplace" .. (difficulty or ""), x, y, w, h)
	end
end

function M.menuPlaceHovered(difficulty)
	return M.menuPlace.hovered ~= nil and M.menuPlace.hovered == (difficulty or "e")
end

local function placeRects()
	return next(M.menuPlace.drawn) and M.menuPlace.drawn or M.menuPlace.rects
end

function M.menuPlaceUpdate(mx, my, active)
	local menuPlace = M.menuPlace

	menuPlace.rects = menuPlace.drawn
	menuPlace.drawn = {}

	if not active then
		menuPlace.pressed = nil
		menuPlace.hovered = nil
		menuPlace.rects = {}

		return
	end

	local hovered = nil

	if not state.open then
		for key, rect in pairs(menuPlace.rects) do
			if hitRect(rect, mx, my) then
				hovered = key
			end
		end
	end

	if hovered and hovered ~= menuPlace.hovered and not (rawget(_G, "Controller") and Controller.muteHover and Controller.muteHover()) then
		callGlobal("playMenuHoverSound")
	end

	menuPlace.hovered = hovered
end

function M.menuPlacePress(x, y)
	if state.open then
		return false
	end

	for key, rect in pairs(placeRects()) do
		if hitRect(rect, x, y) then
			M.menuPlace.pressed = key

			return true
		end
	end

	return false
end

function M.menuPlaceRelease(x, y)
	if not M.menuPlace.pressed then
		return false
	end

	local entry = placeRects()[M.menuPlace.pressed]

	M.menuPlace.pressed = nil

	if entry and hitRect(entry, x, y) then
		callGlobal("playButtonClickSound")
		M.open(entry.stage, entry.difficulty)
	end

	return true
end

function M._reset()
	local menuCrown = M.menuCrown
	local menuPlace = M.menuPlace

	state.pressed = nil
	state.hover = nil
	state.scroll = 0
	state.view = 1
	state.t = 0
	state.closing = false
	state.open = false
	state.paperT = 0
	state.v = 0
	state.y = -360

	menuCrown.hovered = false
	menuCrown.pressed = false
	menuCrown.rect = nil
	menuCrown.alpha = 0
	menuCrown.scale = 0.9

	menuPlace.pressed = nil
	menuPlace.hovered = nil
	menuPlace.rects = {}
	menuPlace.drawn = {}

	state.bar = nil
	state.drag = nil
	state.key = nil
	state.difficulty = nil

	hitRects = {}
end

return M
