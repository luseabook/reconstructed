-- src/ui/tutorial.lua
-- Reconstructed from Slotbound LuaJIT bytecode (ljd draft + manual fixes
-- against the bytecode listing). Drives the first-run tutorial: a 48-step
-- state machine (STEP_* globals) that highlights UI regions, shows tip
-- boxes and gates player input until each step's goal is met.
-- The STEP_* constants are intentionally global (other modules read them).

if jit then
	jit.off(true, true)
end

local language = require("src.data.language")

-- The gamepad controller singleton, if present and in pad mode.
local function getController()
	local controller = rawget(_G, "Controller")

	return controller and controller.isPad and controller.isPad() and controller or nil
end

-- Localized tutorial string; pad-specific wording wins when a pad is used.
local function tutorialText(key)
	local lang = _G.currentGameLang or "ko"

	if getController() then
		local padKey = "tutorial_pad_" .. tostring(key)
		local padText = language.getText(padKey, lang)

		if padText ~= padKey then
			return padText
		end
	end

	return language.getText("tutorial_" .. tostring(key), lang)
end

local state = {
	t = 0,
	step = 0,
	running = false,
	pending = false,
	active = false,
	skipped = false
}

-- Font / image caches (filled lazily by the getters below).
local font = nil
local windowImageCache = nil
local titleImageCache = nil
local goldIconCache = nil
local waveIconCache = nil
local waveQuadCache = nil
local coreButtonImageCache = nil
local coreButtonDataCache = nil
local outlineShaderCache = nil
local cutoutShaderCache = nil
local mouseIconCache = {}
local iconTried = {}
local quadCache = {}

STEP_SLOT = 1
STEP_GOLD = 2
STEP_ARCHER_WIN = 3
STEP_SECOND_SPIN = 4
STEP_SECOND_SPINNING = 5
STEP_WARRIOR_WIN = 6
STEP_UNIT_HOVER = 7
STEP_POSITION = 8
STEP_BATTLE_READY = 9
STEP_BATTLE_FREE = 10
STEP_WAVE_REWARD = 11
STEP_REWARD_SPIN = 12
STEP_REWARD_SPINNING = 13
STEP_MORE_SPIN = 14
STEP_MORE_SPINNING = 15
STEP_NUDGE_MISS = 16
STEP_NUDGE_ACTION = 17
STEP_NUDGE_WIN = 18
STEP_ABSORB_BUTTON = 19
STEP_ABSORB_DRAG = 20
STEP_ABSORB_MODAL = 21
STEP_IMPRINT_INSPECT = 22
STEP_TRAIT_INSPECT = 23
STEP_FINAL_READY = 24
STEP_CORE_COUNTER = 25
STEP_CORE_SPIN = 26
STEP_CORE_SPINNING = 27
STEP_CORE_SELECT = 28
STEP_POST_CORE_SLOT = 29
STEP_POST_CORE_SPINNING = 30
STEP_POST_CORE_ARCHER_WIN = 31
STEP_POST_CORE_SECOND_SPIN = 32
STEP_POST_CORE_SECOND_SPINNING = 33
STEP_SLOT_BROKEN = 34
STEP_MAX_UNIT_NOTICE = 35
STEP_FREE_ABSORB_BUTTON = 36
STEP_FREE_ABSORB = 37
STEP_CLASS_PROMOTION = 38
STEP_CLASS_SKILL_HOVER = 39
STEP_CLASS_CHOOSE = 40
STEP_PROMOTED_ARCHER = 41
STEP_SHOP_INTRO = 42
STEP_SHOP_CURRENCY = 43
STEP_SHOP_BUY = 44
STEP_SHOP_ITEM_BOUGHT = 45
STEP_SHOP_RETURN = 46
STEP_WAVE_TYPES = 47
STEP_TUTORIAL_COMPLETE = 48

local CONTINUE_DELAY = 1.2
local SKIP_LOCK_SECONDS = 5
local HOVER_COUNT_TARGET = 3
local HOVER_TIME_TARGET = 2.5
local TRAIT_HOVER_TARGET = 1.6

-- Forward declaration; assigned near the end of this file.
local isModalOpen = nil

local function resetCoreChoiceState()
	local setState = rawget(_G, "setCoreChoiceState")
	local made = tonumber(rawget(_G, "coreSelectionsMade")) or 0

	if type(setState) == "function" and made <= 0 then
		setState()
	end
end

local function canSkip()
	return SKIP_LOCK_SECONDS <= (state.skipLockElapsed or 0)
end

local function loadFont(path)
	if not love or not love.graphics or not love.graphics.newFont then
		return nil
	end

	local resolver = require("src.data.font_resolver")
	local ok, loadedFont = pcall(love.graphics.newFont, resolver.resolve(path))

	if ok and loadedFont then
		loadedFont:setFilter("nearest", "nearest")

		return resolver.attachFallbacks(loadedFont, path)
	end

	return nil
end

local fontLoadTried = false

local function ensureFont()
	if font or fontLoadTried then
		return
	end

	fontLoadTried = true
	font = loadFont("src/data/font/Galmuri9W.fnt")
end

local function getWindowImage()
	if windowImageCache ~= nil then
		return windowImageCache or nil
	end

	if not love or not love.graphics or not love.graphics.newImage then
		return nil
	end

	local ok, img = pcall(love.graphics.newImage, "src/sprites/background/mainbackground/tutorialwindow.png")

	if ok and img then
		img:setFilter("nearest", "nearest")

		windowImageCache = img

		return windowImageCache
	end

	windowImageCache = false

	return nil
end

local function getTitleImage()
	if titleImageCache ~= nil then
		return titleImageCache or nil
	end

	if not love or not love.graphics or not love.graphics.newImage then
		return nil
	end

	local ok, img = pcall(love.graphics.newImage, "src/sprites/mainmenu/tutorial.png")

	if ok and img then
		img:setFilter("nearest", "nearest")

		titleImageCache = img

		return titleImageCache
	end

	titleImageCache = false

	return nil
end

local function getGoldIcon()
	if goldIconCache then
		return goldIconCache
	end

	if iconTried.gold then
		return nil
	end

	if not love or not love.graphics or not love.graphics.newImage then
		return nil
	end

	iconTried.gold = true

	for _, path in ipairs({
		"src/sprites/icons/tooltip/gold.png",
		"src/sprites/icons/menu/gold.png"
	}) do
		local ok, img = pcall(love.graphics.newImage, path)

		if ok and img then
			img:setFilter("nearest", "nearest")

			goldIconCache = img

			return goldIconCache
		end
	end

	return nil
end

local function getMouseIcon(name)
	name = name == "mouseLeft" and "mouseLeft" or "mouseRight"

	local controller = getController()

	if controller and controller.actionGlyphImage then
		local glyph = controller.actionGlyphImage(name == "mouseLeft" and "confirm" or "inspect")

		if glyph then
			return glyph
		end
	end

	if mouseIconCache[name] then
		return mouseIconCache[name]
	end

	if iconTried[name] then
		return nil
	end

	if not love or not love.graphics or not love.graphics.newImage then
		return nil
	end

	iconTried[name] = true

	local ok, img = pcall(love.graphics.newImage, "src/sprites/icons/tooltip/" .. (name == "mouseLeft" and "mouserleftsmall.png" or "mouserightsmall.png"))

	if ok and img then
		img:setFilter("nearest", "nearest")

		mouseIconCache[name] = img
	end

	return mouseIconCache[name]
end

local judgementIconCache = nil
local bossIconCache = nil

local function getWaveIcon(kind)
	if kind == "judgement" and judgementIconCache then
		return judgementIconCache
	end

	if kind == "boss" and bossIconCache then
		return bossIconCache
	end

	local flagKey = kind == "judgement" and "waveJudgement" or "waveBoss"

	if iconTried[flagKey] then
		return nil
	end

	if not love or not love.graphics or not love.graphics.newImage then
		return nil
	end

	iconTried[flagKey] = true

	local ok, img = pcall(love.graphics.newImage, kind == "judgement" and "src/sprites/icons/battlefieldicons/battle_small.png" or "src/sprites/icons/battlefieldicons/boss.png")

	if ok and img then
		img:setFilter("nearest", "nearest")

		if kind == "judgement" then
			judgementIconCache = img
		else
			bossIconCache = img
		end

		return img
	end

	return nil
end

local function getCoreButtonImage()
	if not coreButtonImageCache and not iconTried.coreButton and love and love.graphics then
		iconTried.coreButton = true

		local path = "src/sprites/background/button/corescrollbutton.png"
		local ok, img = pcall(love.graphics.newImage, path)

		if ok and img then
			img:setFilter("nearest", "nearest")

			coreButtonImageCache = img
		end

		if love.image and love.image.newImageData then
			local okData, data = pcall(love.image.newImageData, path)

			if okData then
				coreButtonDataCache = data
			end
		end
	end

	return coreButtonImageCache
end

local function getOutlineShader()
	if outlineShaderCache or not love or not love.graphics or not love.graphics.newShader then
		return outlineShaderCache
	end

	local ok, shader = pcall(love.graphics.newShader, [[
    extern vec2 texelStep;
    extern vec4 outlineColor;
    extern float threshold;
    extern float radiusPx;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      float a0 = Texel(tex, tc).a;
      if (a0 <= threshold) {
        vec2 s = texelStep;
        float a1 = Texel(tex, tc + vec2( s.x, 0.0)).a;
        float a2 = Texel(tex, tc + vec2(-s.x, 0.0)).a;
        float a3 = Texel(tex, tc + vec2(0.0,  s.y)).a;
        float a4 = Texel(tex, tc + vec2(0.0, -s.y)).a;
        float a5 = Texel(tex, tc + vec2( s.x,  s.y)).a;
        float a6 = Texel(tex, tc + vec2(-s.x, -s.y)).a;
        float a7 = Texel(tex, tc + vec2( s.x, -s.y)).a;
        float a8 = Texel(tex, tc + vec2(-s.x,  s.y)).a;
        float neighbor = max(max(max(a1,a2),max(a3,a4)), max(max(a5,a6),max(a7,a8)));
        if (radiusPx > 1.5) {
          vec2 t = s * 2.0;
          float b1 = Texel(tex, tc + vec2( t.x, 0.0)).a;
          float b2 = Texel(tex, tc + vec2(-t.x, 0.0)).a;
          float b3 = Texel(tex, tc + vec2(0.0,  t.y)).a;
          float b4 = Texel(tex, tc + vec2(0.0, -t.y)).a;
          float b5 = Texel(tex, tc + vec2( t.x,  t.y)).a;
          float b6 = Texel(tex, tc + vec2(-t.x, -t.y)).a;
          float b7 = Texel(tex, tc + vec2( t.x, -t.y)).a;
          float b8 = Texel(tex, tc + vec2(-t.x,  t.y)).a;
          float neighbor2 = max(max(max(b1,b2),max(b3,b4)), max(max(b5,b6),max(b7,b8)));
          neighbor = max(neighbor, neighbor2);
          // The cells between those rays (1-2 and 2-1 away): without them the
          // ring had a hole every other cell along a slanted edge.
          float k1 = Texel(tex, tc + vec2( s.x,  t.y)).a;
          float k2 = Texel(tex, tc + vec2(-s.x,  t.y)).a;
          float k3 = Texel(tex, tc + vec2( s.x, -t.y)).a;
          float k4 = Texel(tex, tc + vec2(-s.x, -t.y)).a;
          float k5 = Texel(tex, tc + vec2( t.x,  s.y)).a;
          float k6 = Texel(tex, tc + vec2(-t.x,  s.y)).a;
          float k7 = Texel(tex, tc + vec2( t.x, -s.y)).a;
          float k8 = Texel(tex, tc + vec2(-t.x, -s.y)).a;
          neighbor = max(neighbor, max(max(max(k1,k2),max(k3,k4)), max(max(k5,k6),max(k7,k8))));
        }
        if (neighbor > threshold) return outlineColor;
      }
      return vec4(0.0);
    }
  ]])

	if ok then
		outlineShaderCache = shader
	end

	return outlineShaderCache
end

local function getCutoutShader()
	if cutoutShaderCache or not love or not love.graphics or not love.graphics.newShader then
		return cutoutShaderCache
	end

	local ok, shader = pcall(love.graphics.newShader, [[
    extern float threshold;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 px = Texel(tex, tc) * color;
      if (px.a <= threshold) discard;
      return px;
    }
  ]])

	if ok then
		cutoutShaderCache = shader

		cutoutShaderCache:send("threshold", 0.01)
	end

	return cutoutShaderCache
end

local function pointInRect(x, y, rect)
	return rect and rect.x <= x and x <= rect.x + rect.w and rect.y <= y and y <= rect.y + rect.h
end

local function unitScaleOf(ui)
	if ui and ui.battle and tonumber(ui.battle.allySize32) and ui.battle.allySize32 > 0 then
		return math.max(1, math.floor(ui.battle.allySize32 / 32 + 0.5))
	end

	return math.max(1, math.floor(tonumber(ui and ui.battle and ui.battle.unitScale) or 2))
end

local WRAP_WIDTH = 168

local function getClassCardFont(ui)
	ensureFont()

	return ui and ui.classCard and ui.classCard.font or ui and ui.fontClassCard or font or love and love.graphics and love.graphics.getFont()
end

local function welcomeLineParts(lineIndex, colors)
	colors = colors or {}

	local lang = _G.currentGameLang or "ko"

	if lineIndex == 1 then
		return {
			{
				text = "SlotBound",
				color = colors.brand
			},
			{
				text = tutorialText("welcome_suffix")
			}
		}
	end

	return {
		{
			text = tutorialText("welcome_body_" .. lineIndex - 1 .. "_prefix")
		},
		{
			text = tutorialText("welcome_body_" .. lineIndex - 1 .. "_keyword"),
			color = colors.keyword
		},
		{
			text = lineIndex ~= 2 and (lang == "ja" and "。" or ".") or lang == "ja" and "、" or ","
		}
	}
end

local function wrapParts(font, parts, maxWidth)
	local lines = {}
	local cur = {}
	local curW = 0

	local function flush()
		if #cur > 0 then
			cur[#cur].text = cur[#cur].text:gsub("%s+$", "")

			lines[#lines + 1] = cur
		end

		curW = 0
		cur = {}
	end

	for _, part in ipairs(parts) do
		for word in tostring(part.text or ""):gmatch("%s*%S+%s*") do
			local w = word

			if #cur == 0 then
				w = w:gsub("^%s+", "")
			end

			if #cur > 0 and maxWidth < curW + font:getWidth(w:gsub("%s+$", "")) then
				flush()

				w = word:gsub("^%s+", "")
			end

			cur[#cur + 1] = {
				text = w,
				color = part.color
			}
			curW = curW + font:getWidth(w)
		end
	end

	flush()

	return lines
end

local function drawTiledWindow(img, x, y, scale, extraRows)
	if (extraRows or 0) <= 0 then
		love.graphics.draw(img, x, y, 0, scale, scale)

		return
	end

	local imgW, imgH = img:getDimensions()

	local function quadAt(rowY, rowH)
		local key = rowY * 1000 + rowH

		if not quadCache[key] then
			quadCache[key] = love.graphics.newQuad(0, rowY, imgW, rowH, imgW, imgH)
		end

		return quadCache[key]
	end

	love.graphics.draw(img, quadAt(0, 37), x, y, 0, scale, scale)

	local curY = y + 37 * scale
	local remaining = extraRows

	while remaining > 0 do
		local chunk = math.min(3, remaining)

		love.graphics.draw(img, quadAt(34, chunk), x, curY, 0, scale, scale)

		remaining = remaining - chunk
		curY = curY + chunk * scale
	end

	love.graphics.draw(img, quadAt(37, imgH - 37), x, curY, 0, scale, scale)
end

local function welcomeLayout(ui)
	local W = ui and ui.virtual and ui.virtual.W or 640
	local H = ui and ui.virtual and ui.virtual.H or 360
	local scale = unitScaleOf(ui)
	local windowImg = getWindowImage()
	local coreBtnImg = getCoreButtonImage()
	local winW = (windowImg and windowImg:getWidth() or 107) * scale
	local winH = (windowImg and windowImg:getHeight() or 109) * scale
	local buttonScale = ui and ui.coreSelect and ui.coreSelect.buttons and ui.coreSelect.buttons.scale or 2
	local font = getClassCardFont(ui)
	local bodyLines = ui and ui.tutorial and ui.tutorial.bodyLines or {}
	local lineH = (tonumber((bodyLines[3] or {}).offsetY) or 77) - (tonumber((bodyLines[2] or {}).offsetY) or 61)
	local totalLines = 2
	local buttonExtraSrc = 0

	if font then
		totalLines = #wrapParts(font, welcomeLineParts(2), WRAP_WIDTH) + #wrapParts(font, welcomeLineParts(3), WRAP_WIDTH)
		buttonExtraSrc = require("src.ui.widgets").core_button.extraFor(math.max(font:getWidth(tutorialText("start")), font:getWidth(tutorialText("skip"))) * (ui and ui.coreSelect and ui.coreSelect.buttons and ui.coreSelect.buttons.labelScale or 1), buttonScale)
	end

	local windowExtraRows = math.ceil(math.max(0, totalLines - 2) * lineH / scale)

	winH = winH + windowExtraRows * scale

	local btnW = ((coreBtnImg and coreBtnImg:getWidth() or 64) + buttonExtraSrc) * buttonScale
	local btnH = (coreBtnImg and coreBtnImg:getHeight() or 16) * buttonScale
	local gap = ui and ui.coreSelect and ui.coreSelect.buttons and ui.coreSelect.buttons.gapPx or 20
	local gapY = 8
	local panelY = math.floor((H - (winH + gapY + btnH)) * 0.5 / scale + 0.5) * scale
	local startX = math.floor((W - (btnW * 2 + gap)) * 0.5 + 0.5)
	local startY = panelY + winH + gapY

	return {
		W = W,
		H = H,
		panel = {
			x = math.floor((W - winW) * 0.5 / scale + 0.5) * scale,
			y = panelY,
			w = winW,
			h = winH,
			scale = scale
		},
		buttonScale = buttonScale,
		buttonExtraSrc = buttonExtraSrc,
		windowExtraRows = windowExtraRows,
		start = {
			x = startX,
			y = startY,
			w = btnW,
			h = btnH
		},
		skip = {
			x = startX + btnW + gap,
			y = startY,
			w = btnW,
			h = btnH
		}
	}
end

local function buttonRect(layouts, name, ui)
	if not (layouts and layouts[name]) then
		return nil
	end

	local rect = layouts[name]
	local cfg = ui and ui.coreSelect and ui.coreSelect.buttons or {}

	return {
		x = rect.x,
		y = rect.y - math.floor((cfg.hover and cfg.hover.liftPx or 4) * (name == "start" and (state.hoverStart or 0) or state.hoverSkip or 0) + 0.5),
		w = rect.w,
		h = rect.h
	}
end

local function hitTestButtonPixel(mx, my, rect, scale, btnName)
	if not pointInRect(mx, my, rect) then
		return false
	end

	if not coreButtonDataCache then
		return true
	end

	local row = math.floor((my - rect.y) / scale)
	local dataW, dataH = coreButtonDataCache:getDimensions()
	local srcX = math.floor(require("src.ui.widgets").core_button.sourceX((mx - rect.x) / scale, btnName))

	if srcX < 0 or row < 0 or dataW <= srcX or dataH <= row then
		return false
	end

	local _, _, _, alpha = coreButtonDataCache:getPixel(srcX, row)

	return (alpha or 0) > 0.05
end

local function hasAnyImprint(unit)
	if not unit or type(unit.imprints) ~= "table" then
		return false
	end

	for _, imprint in pairs(unit.imprints) do
		if imprint ~= nil then
			return true
		end
	end

	return false
end

local function rosterUnitAt(index)
	local bf = rawget(_G, "battlefield")

	return bf and bf.rosterUnits and index and bf.rosterUnits[index] or nil
end

local function isArcherUnit(unit)
	return unit ~= nil and (unit.sym == "A" or unit == rosterUnitAt(state.archerRosterIndex) or unit == state.archerRef or unit == rosterUnitAt(state.postCoreArcherRosterIndex) or unit == state.postCoreArcherRef or unit == state.promotedUnitRef)
end

local function findAbsorbTarget()
	local candidates = {
		rosterUnitAt(state.archerRosterIndex),
		state.archerRef,
		rosterUnitAt(state.postCoreArcherRosterIndex),
		state.postCoreArcherRef,
		state.promotedUnitRef
	}
	local bf = rawget(_G, "battlefield")

	if bf and bf.rosterUnits then
		for _, unit in ipairs(bf.rosterUnits) do
			if unit and unit.sym == "A" then
				table.insert(candidates, unit)
			end
		end
	end

	for _, unit in ipairs(candidates) do
		if isArcherUnit(unit) and hasAnyImprint(unit) then
			return unit
		end
	end

	return nil
end

local function onWelcomeChoice(choice)
	if not state.active then
		return nil
	end

	state.pending = false

	if choice == "start" then
		state.active = false
		state.running = true
		state.skipped = false
		state.step = STEP_SLOT
		state.spinStarted = false
		state.stepT = 0
		state.stepElapsed = 0
		state.winLayout = nil
		state.winRosterIndex = nil
		state.archerRosterIndex = nil
		state.archerRef = nil
		state.warriorRosterIndex = nil
		state.mageRosterIndex = nil
		state.spearRosterIndex = nil
		state.extraWarriorRosterIndex = nil
		state.postCoreArcherRosterIndex = nil
		state.postCoreArcherRef = nil
		state.promotedUnitRef = nil
		state.postCoreSpearCount = 0
		state.classSkillHovered = nil
		state.classSkillCompleteT = nil
		state.promotedName = nil
		state.unitHoverT = 0
		state.unitHoverCount = 0
		state.unitHoverWasOver = false
		state.movedArcher = false
		state.movedWarrior = false
		state.dragStartY = nil
		state.dragStartX = nil
		state.dragStartRef = nil

		return "start"
	elseif choice == "skip" then
		state.active = false
		state.running = false
		state.skipped = true
		state.step = 0

		resetCoreChoiceState()

		return "skip"
	end

	return nil
end

local function drawCenteredText(font, text, cx, y, color)
	if font then
		love.graphics.setFont(font)
	end

	local measureFont = love.graphics.getFont()

	love.graphics.setColor(color)
	love.graphics.print(text, math.floor(cx - measureFont:getWidth(text) * 0.5 + 0.5), math.floor(y + 0.5))
end

local function clamp01(x)
	if x < 0 then
		return 0
	end

	if x > 1 then
		return 1
	end

	return x
end

local function easeOutCubic(x)
	x = clamp01(x)

	return 1 - (1 - x) * (1 - x) * (1 - x)
end

local function smoothstep(x)
	x = clamp01(x)

	return x * x * (3 - 2 * x)
end

local function drawPartsCentered(font, parts, cx, y, color)
	if font then
		love.graphics.setFont(font)
	end

	local activeFont = love.graphics.getFont()
	local totalW = 0

	for _, part in ipairs(parts or {}) do
		totalW = totalW + activeFont:getWidth(part.text or "")
	end

	local x = math.floor(cx - totalW * 0.5 + 0.5)
	local py = math.floor(y + 0.5)

	for _, part in ipairs(parts or {}) do
		local text = part.text or ""

		love.graphics.setColor(part.color or color)
		love.graphics.print(text, x, py)

		x = x + activeFont:getWidth(text)
	end
end

local function drawBox(ui, x, y, w, h, alpha, color)
	local thickness = math.max(1, math.floor(unitScaleOf(ui) + 0.5))
	local layers = 2
	local palette = color or {
		0.4627450980392157,
		0.3215686274509804,
		0.3568627450980392,
		0.98
	}

	love.graphics.setColor(palette[1] or 1, palette[2] or 1, palette[3] or 1, (palette[4] or 1) * alpha)

	for i = 0, layers - 1 do
		local inset = (layers - i) * thickness

		love.graphics.rectangle("fill", x + inset, y + i * thickness, w - inset * 2, thickness)
		love.graphics.rectangle("fill", x + inset, y + h - (i + 1) * thickness, w - inset * 2, thickness)
	end

	love.graphics.rectangle("fill", x, y + layers * thickness, w, h - layers * thickness * 2)
end

local function partsOf(input)
	if type(input) == "table" and input.parts then
		return input.parts
	end

	if type(input) == "table" and input[1] then
		return input
	end

	return {
		{
			text = tostring(input or "")
		}
	}
end

local function measureParts(font, input, scale)
	local parts = partsOf(input)
	local total = 0

	for i, part in ipairs(parts) do
		if part.icon == "gold" or part.icon == "mouseRight" or part.icon == "mouseLeft" or part.icon == "judgement" or part.icon == "boss" then
			local icon = (part.icon == "gold" and getGoldIcon()) or ((part.icon == "mouseRight" or part.icon == "mouseLeft") and getMouseIcon(part.icon)) or getWaveIcon(part.icon)
			local nextText = parts[i + 1] and parts[i + 1].text or ""
			local spacing = tostring(nextText):match("^%s") and 0 or font and font:getWidth(" ") or 4

			total = total + (icon and icon:getWidth() or 8) * scale + spacing
		else
			total = total + (font and font:getWidth(part.text or "") or 0)
		end
	end

	return total
end

local function drawParts(font, input, x, y, color, alpha, scale, dy, digitColor)
	if font then
		love.graphics.setFont(font)
	end

	local parts = partsOf(input)
	local curX = x

	for i, part in ipairs(parts) do
		if part.icon == "gold" or part.icon == "mouseRight" or part.icon == "mouseLeft" or part.icon == "judgement" or part.icon == "boss" then
			local icon = (part.icon == "gold" and getGoldIcon()) or ((part.icon == "mouseRight" or part.icon == "mouseLeft") and getMouseIcon(part.icon)) or getWaveIcon(part.icon)

			if icon then
				local fontH = (font and font.getHeight and font:getHeight()) or icon:getHeight()
				local drawY = math.floor(y + (fontH - icon:getHeight() * scale) * 0.5 + (dy or 0) + 0.5)

				love.graphics.setColor(1, 1, 1, alpha)
				love.graphics.draw(icon, math.floor(curX + 0.5), drawY, 0, scale, scale)

				local nextText = parts[i + 1] and parts[i + 1].text or ""
				local spacing = tostring(nextText):match("^%s") and 0 or font and font:getWidth(" ") or 4

				curX = curX + icon:getWidth() * scale + spacing
			end
		else
			local text = part.text or ""
			local partColor = part.color or color
			local pos = 1

			while pos <= #text do
				local first, last = string.find(text, "%d+", pos)
				local segEnd = first and first - 1 or #text

				if pos <= segEnd then
					local seg = string.sub(text, pos, segEnd)

					love.graphics.setColor(partColor[1] or 1, partColor[2] or 1, partColor[3] or 1, alpha)
					love.graphics.print(seg, math.floor(curX + 0.5), math.floor(y + 0.5))

					curX = curX + (font and font:getWidth(seg) or 0)
				end

				if not first then
					break
				end

				local digits = string.sub(text, first, last)
				local dcol = digitColor or {
					0.96,
					0.78,
					0.32
				}

				love.graphics.setColor(dcol[1] or 1, dcol[2] or 1, dcol[3] or 1, alpha)
				love.graphics.print(digits, math.floor(curX + 0.5), math.floor(y + 0.5))

				curX = curX + (font and font:getWidth(digits) or 0)
				pos = last + 1
			end
		end
	end
end

local function drawLeftText(font, text, x, y, color)
	if font then
		love.graphics.setFont(font)
	end

	love.graphics.setColor(color)
	love.graphics.print(text, math.floor(x + 0.5), math.floor(y + 0.5))
end

local function slotLayout(ui, layouts)
	local W = ui and ui.virtual and ui.virtual.W or 640
	local H = ui and ui.virtual and ui.virtual.H or 360
	local panel = layouts and layouts.slotPanel

	if not panel then
		return {
			x = 0,
			y = 0,
			w = math.floor(W * 0.48),
			h = H
		}
	end

	local focus = ui and ui.tutorial and ui.tutorial.slotFocus or {}
	local bgY = ui and ui.slot and ui.slot.bgAnimY or 0
	local x = panel.x + (tonumber(focus.offsetX) or -20)
	local y = panel.y + bgY + (tonumber(focus.offsetY) or -24)
	local w = panel.w + (tonumber(focus.extraW) or 64)
	local h = panel.h + (tonumber(focus.extraH) or 54)

	if x < 0 then
		w = w + x
		x = 0
	end

	if y < 0 then
		h = h + y
		y = 0
	end

	if x + w > W then
		w = W - x
	end

	if y + h > H then
		h = H - y
	end

	return {
		x = math.floor(x + 0.5),
		y = math.floor(y + 0.5),
		w = math.floor(w + 0.5),
		h = math.floor(h + 0.5)
	}
end

local function drawImageFit(img, x, y, w, h)
	if not img then
		return
	end

	local iw = img:getWidth()
	local ih = img:getHeight()

	if iw <= 0 or ih <= 0 then
		return
	end

	if iw == w and ih == h then
		love.graphics.draw(img, x or 0, y or 0)
	else
		love.graphics.draw(img, x or 0, y or 0, 0, w / iw, h / ih)
	end
end

local function drawSlotBackground(ui, layouts)
	local shader = getCutoutShader()

	if shader then
		love.graphics.setShader(shader)
	end

	love.graphics.setColor(1, 1, 1, 1)

	local W = ui and ui.virtual and ui.virtual.W or 640
	local H = ui and ui.virtual and ui.virtual.H or 360
	local panel = layouts and layouts.slotPanel
	local shakeX = _G.spinShake and spinShake.x or 0
	local shakeY = _G.spinShake and spinShake.y or 0
	local bgAnimY = _G.slotBgAnim and slotBgAnim.y or 0
	local stickyY = ui and ui.slot and ui.slot.stickyOffsetY or 0
	local pressY = _G.spinPressShake and spinPressShake.y or 0
	local jitX = _G.slotBgJitter and slotBgJitter.x or 0
	local jitY = _G.slotBgJitter and slotBgJitter.y or 0
	local ropeY = ui and ui.slot and ui.slot.ropeOffsetY or 0
	local squashSX = _G.slotBgSquash and slotBgSquash.sx or 1
	local squashSY = _G.slotBgSquash and slotBgSquash.sy or 1
	local cx = math.floor(shakeX + 0.5) + jitX
	local cy = math.floor(bgAnimY + shakeY + pressY + stickyY + 0.5) + jitY
	local anchorX = W * 0.5
	local anchorY = H * 0.5

	if panel then
		local squash = ui and ui.slot and ui.slot.lineHitSquash or {}

		anchorX = panel.x + panel.w * 0.5 + (squash.anchorOffsetX or 0)
		anchorY = panel.y + panel.h * 0.5 + (squash.anchorOffsetY or 0)
	end

	local bgImg = _G.backgroundSlotImage

	if bgImg then
		local iw = bgImg:getWidth()
		local ih = bgImg:getHeight()

		if iw > 0 and ih > 0 then
			love.graphics.draw(bgImg, cx + (squashSX - 1) * anchorX, cy + (squashSY - 1) * anchorY, 0, W / iw * squashSX, H / ih * squashSY)
		end
	end

	drawImageFit(_G.backgroundSlotRopeImage, math.floor(shakeX + 0.5) + jitX, math.floor(bgAnimY + shakeY + stickyY + ropeY + 0.5) + jitY, W, H)
	drawImageFit(_G.backgroundMonsterBodyImage, math.floor(shakeX + 0.5) + jitX, math.floor(bgAnimY + shakeY + stickyY + 0.5) + jitY, W, H)

	local headImg = _G.backgroundMonsterHeadImage

	if _G.monsterHeadAnim and monsterHeadAnim.mode == "laugh" and _G.backgroundMonsterHeadLaughImage then
		headImg = _G.backgroundMonsterHeadLaughImage
	end

	local headDY = 0
	local headCfg = ui and ui.monster and ui.monster.headIdle or {
		freq = 0.5,
		ampPx = 1
	}
	local headAmp = math.max(0, headCfg.ampPx or 1)
	local headFreq = headCfg.freq or 0.5

	if headAmp > 0 and headFreq > 0 then
		if not (_G.monsterHeadAnim and monsterHeadAnim.mode == "laugh") then
			headDY = math.floor(math.sin(2 * math.pi * headFreq * (_G.monsterHeadIdleT or 0)) * headAmp + 0.5)
		else
			headDY = math.floor(math.sin(2 * math.pi * (monsterHeadAnim.freq or 12) * (monsterHeadAnim.t or 0)) * (monsterHeadAnim.ampPx or 2) + 0.5)
		end
	end

	drawImageFit(_G.backgroundMonsterHeadShadowImage, math.floor(shakeX + 0.5) + jitX, math.floor(bgAnimY + shakeY + stickyY + headDY + 0.5) + jitY, W, H)
	drawImageFit(headImg, math.floor(shakeX + 0.5) + jitX, math.floor(bgAnimY + shakeY + stickyY + headDY + 0.5) + jitY, W, H)
	drawImageFit(_G.backgroundSlotLeftImage, math.floor(shakeX + 0.5) + jitX, math.floor(bgAnimY + shakeY + stickyY + 0.5) + jitY, W, H)

	local shadowSX = _G.slotBgSquash and slotBgSquash.sx or 1
	local shadowSY = _G.slotBgSquash and slotBgSquash.sy or 1
	local shadowCX = math.floor(shakeX + 0.5) + jitX
	local shadowCY = math.floor(bgAnimY + shakeY + stickyY + 0.5) + jitY
	local shadowAnchorX = W * 0.5
	local shadowAnchorY = H * 0.5

	if panel then
		local squash = ui and ui.slot and ui.slot.lineHitSquash or {}

		shadowAnchorX = panel.x + panel.w * 0.5 + (squash.anchorOffsetX or 0)
		shadowAnchorY = panel.y + panel.h * 0.5 + (squash.anchorOffsetY or 0)
	end

	local shadowImg = _G.backgroundSlotShadowImage

	if shadowImg then
		local iw = shadowImg:getWidth()
		local ih = shadowImg:getHeight()

		if iw > 0 and ih > 0 then
			love.graphics.draw(shadowImg, shadowCX + (shadowSX - 1) * shadowAnchorX, shadowCY + (shadowSY - 1) * shadowAnchorY, 0, W / iw * shadowSX, H / ih * shadowSY)
		end
	end

	local stick = _G.loadedAssets and loadedAssets.ui and loadedAssets.ui.spinstick

	if stick and stick.image and stick.quads and stick.quads[1] and panel then
		local stickCfg = ui and ui.spinstick or {}
		local stickX = panel.x + panel.w + (stickCfg.offsetX or 4)
		local stickY = panel.y + (stickCfg.offsetY or 0)
		local drawX = math.floor(stickX + shakeX + jitX + 0.5)
		local drawY = math.floor(stickY + bgAnimY + shakeY + stickyY + jitY + 0.5)
		local frameCount = stick.frames or #stick.quads
		local frame = 1

		if _G.spinStickAnim and spinStickAnim.playing and frameCount > 1 then
			frame = math.max(1, math.min(frameCount, spinStickAnim.frame or 1))
		end

		love.graphics.draw(stick.image, stick.quads[frame] or stick.quads[1], drawX, drawY)
	end

	if layouts and layouts.nudgeBtns then
		local nudgeImg = _G.loadedAssets and loadedAssets.ui and loadedAssets.ui.nudgeButton
		local nudgeQuads = _G.loadedAssets and loadedAssets.ui and loadedAssets.ui.nudgeButtonQuads

		if nudgeImg and nudgeQuads and nudgeQuads[1] then
			local btnScale = math.max(1, math.floor((ui and ui.scale or 1) + 0.5))
			local ox = math.floor(shakeX + jitX + 0.5)
			local oy = math.floor(bgAnimY + shakeY + stickyY + pressY + jitY + 0.5)

			for _, btn in ipairs(layouts.nudgeBtns) do
				love.graphics.draw(nudgeImg, nudgeQuads[1], math.floor(btn.x + ox + 0.5), math.floor(btn.y + oy + 0.5), 0, btnScale, btnScale)
			end
		end
	end

	love.graphics.setShader()
end

local function drawGoldFocus(ui)
	local focus = ui and ui.tutorial and ui.tutorial.goldFocus or {}
	local disp = ui and ui.goldDisplay or {}
	local w = tonumber(focus.w) or 70
	local h = tonumber(focus.h) or 22
	local x = tonumber(focus.x)

	if not x then
		local baseX = tonumber(disp.x) or 288

		if (disp.align or "right") == "right" then
			x = baseX - w
		else
			x = baseX
		end
	end

	local y = tonumber(focus.y)

	if not y then
		y = (tonumber(disp.y) or 10) - 6
	end

	love.graphics.rectangle("fill", math.floor(x + 0.5), math.floor(y + 0.5), math.floor(w + 0.5), math.floor(h + 0.5))
end

local function winUnit(ui)
	local bf = rawget(_G, "battlefield")
	local unit = nil

	if state.step == STEP_PROMOTED_ARCHER then
		unit = state.promotedUnitRef
	elseif state.step == STEP_POST_CORE_ARCHER_WIN then
		unit = state.postCoreArcherRef or bf and bf.rosterUnits and state.postCoreArcherRosterIndex and bf.rosterUnits[state.postCoreArcherRosterIndex]
	end

	return bf, unit or bf and bf.rosterUnits and state.winRosterIndex and bf.rosterUnits[state.winRosterIndex]
end

local function drawUnitFocusRect(ui)
	local _, unit = winUnit(ui)

	if not unit or not unit.x or not unit.y then
		return
	end

	local size = tonumber(ui and ui.battle and ui.battle.allySize32) or 64
	local focus = ui and ui.tutorial and ui.tutorial.unitFocus or {}
	local padX = tonumber(focus.padX) or 8
	local padY = tonumber(focus.padY) or 6

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.rectangle("fill", math.floor(unit.x - size * 0.5 - padX + 0.5), math.floor(unit.y - size * 0.5 - padY + 0.5), math.floor(size + padX * 2 + 0.5), math.floor(size + padY * 2 + 0.5))
end

local function drawImprintFocus(ui)
	local ok, imprintMod = pcall(require, "src.ui.imprint")
	local rect = ok and imprintMod and imprintMod._panelRect

	if not rect or not rect.w or not rect.h then
		return
	end

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.rectangle("fill", math.floor(rect.x + 0.5), math.floor(rect.y + 0.5), math.floor(rect.w + 0.5), math.floor(rect.h + 0.5))

	-- [?] The bytecode contains a fallback panel-rect computation after this
	-- point (derived from ui.imprintPanel: tutorialFocusX, tutorialFocusY,
	-- tutorialFocusW, tutorialFocusH, tutorialFocusPad, slotX/slotY/slotW,
	-- tutorialFocusSlotH * tutorialFocusRows + slotGap terms, clamped to
	-- the virtual screen), but every guard path above returns first, so it
	-- is unreachable in the shipped bytecode; verified by running the
	-- original with _panelRect unset (no draw calls). It is not reproduced
	-- as live code here.
end

local function battleReadyIconLayout(ui, layouts)
	local bf = rawget(_G, "battlefield")
	local assets = rawget(_G, "loadedAssets")
	local right = layouts and layouts.right
	local waveTimer = bf and bf.waveTimer

	if not bf or not assets or not assets.ui or not right or not waveTimer then
		return nil
	end

	local t = waveTimer.t or 0
	local dur = waveTimer.dur or 0
	local icon

	if dur <= t or waveTimer.state == "fading" then
		icon = assets.ui.battleReadyOpen or assets.ui.battleReadyClosed
	else
		icon = assets.ui.battleReadyClosed or assets.ui.battleReadyOpen
	end

	if not icon then
		return nil
	end

	local baseSize = 32
	local size32 = tonumber(ui and ui.battle and ui.battle.allySize32) or 64
	local sprite = assets.units and (assets.units.MiniSwordMan or assets.units.MiniArcherMan or assets.units.MiniSpearMan)
	local iconScale = size32 / math.max(1, sprite and sprite.frameW or baseSize)
	local readyCfg = ui and ui.battle and ui.battle.readyIcon or {}
	local uiScale = ui and ui.scale or 1
	local padX = math.floor((readyCfg.padX or 8) * uiScale)
	local padY = math.floor((readyCfg.padY or 12) * uiScale)
	local iconW = math.floor(icon:getWidth() * iconScale + 0.5)
	local iconH = math.floor(icon:getHeight() * iconScale + 0.5)
	local x = math.floor(right.x + right.w - iconW - padX + 0.5)

	local render2 = rawget(_G, "Render2")

	if render2 and render2.battleReadyShiftX then
		x = x + render2.battleReadyShiftX(ui, assets, x + iconW)
	end

	local anchor = readyCfg.anchor or "bottom-right"
	local y

	if anchor == "bottom-right" then
		y = math.floor(right.y + math.max(0, math.floor(right.h * 0.12)) + 0.5)
	else
		y = math.floor(right.y + right.h - iconH - padY + 0.5)
	end

	return {
		icon = icon,
		x = x,
		y = y,
		w = iconW,
		h = iconH,
		scale = iconScale
	}
end

local function drawReadyFocus(ui, layouts)
	local layout = battleReadyIconLayout(ui, layouts)

	if not layout then
		return
	end

	local cfg = ui and ui.tutorial and ui.tutorial.readyFocus or {}
	local padX = tonumber(cfg.padX) or 6
	local padY = tonumber(cfg.padY) or 6

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.rectangle("fill", math.floor(layout.x - padX + 0.5), math.floor(layout.y - padY + 0.5), math.floor(layout.w + padX * 2 + 0.5), math.floor(layout.h + padY * 2 + 0.5))
end

local function drawNudgeFocus(ui, layouts)
	if not (layouts and layouts.nudgeBtns and layouts.nudgeBtns[2]) then
		return
	end

	local btn = layouts.nudgeBtns[2]
	local pad = 5

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.rectangle("fill", btn.x - pad, btn.y - pad, btn.w + pad * 2, btn.h + pad * 2)
end

local function drawFiremanFocus(ui)
	if not (ui and ui._tutorialFiremanRect) then
		return
	end

	local rect = ui._tutorialFiremanRect
	local cfg = ui and ui.tutorial and ui.tutorial.firemanFocus or {}
	local pad = tonumber(cfg.pad) or 6

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.rectangle("fill", rect.x - pad, rect.y - pad + (tonumber(cfg.offsetY) or 0), rect.w + pad * 2, rect.h + pad * 2)
end

local function maxUnitRect(ui)
	local cfg = ui and ui.maxUnit or {}
	local baseX = tonumber(cfg.x) or 369
	local align = cfg.align or "right"
	local focusW = tonumber(cfg.tutorialFocusW) or tonumber(cfg.focusW) or 44

	return {
		x = math.floor((tonumber(cfg.tutorialFocusX) or (align == "right" and baseX - focusW - 4 or align == "center" and baseX - focusW * 0.5 or baseX - 4)) + (tonumber(cfg.tutorialFocusOffsetX) or 8) + 0.5),
		y = math.floor((tonumber(cfg.y) or 9) + (tonumber(cfg.tutorialFocusOffsetY) or -5) + 0.5),
		w = math.floor(focusW + 0.5),
		h = math.floor((tonumber(cfg.tutorialFocusH) or tonumber(cfg.focusH) or 22) + 0.5)
	}
end

local function drawMaxUnitFocus(ui)
	local rect = maxUnitRect(ui)

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h)
end

local function shopSectionRect(ui, layouts)
	local section = ui and ui.battlefieldSections and ui.battlefieldSections.shop

	if not layouts or not layouts.right or not section then
		return nil
	end

	local right = layouts.right
	local scale = tonumber(section.scale) or 1
	local x = right.x + (ui and ui._shopMode and 376 or tonumber(section.x) or 382)

	if section.anchor == "right" then
		x = right.x + right.w + (tonumber(section.x) or 0)
	end

	return {
		x = x,
		y = right.y + (tonumber(section.y) or 0),
		w = tonumber(section.focusW) or 40 * scale,
		h = tonumber(section.focusH) or 32 * scale
	}
end

local function drawShopFocus(ui, layouts)
	local rect = shopSectionRect(ui, layouts)

	state.shopFocusRect = rect

	if not rect then
		return
	end

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.rectangle("fill", math.floor(rect.x - 6 + 0.5), math.floor(rect.y - 6 + 0.5), math.floor(rect.w + 12 + 0.5), math.floor(rect.h + 12 + 0.5))
end

local function jungsuRect(ui)
	local disp = ui and ui.jungsuDisplay or {}

	return {
		x = (tonumber(disp.x) or 400) - 22,
		y = (tonumber(disp.y) or 10) - 6,
		w = 44,
		h = 23
	}
end

local function shopOfferRect(ui)
	local rects = ui and ui._tutorialShopOfferRects

	return rects and rects[state.shopTargetIndex or 1] or nil
end

local function purchasedItemRect(ui)
	return ui and ui._tutorialPurchasedItemRect or nil
end

local function battlefieldReturnRect(ui, layouts)
	local section = ui and ui.battlefieldSections and ui.battlefieldSections.battlefield

	if not layouts or not layouts.right or not section then
		return nil
	end

	local right = layouts.right
	local scale = tonumber(section.scale) or 1

	return {
		x = right.x + (ui and ui._shopMode and 382 or tonumber(section.x) or 376),
		y = right.y + (tonumber(section.y) or 230),
		w = (tonumber(section.focusW) or 40) * scale,
		h = (tonumber(section.focusH) or 32) * scale
	}
end

local function drawRectPadded(rect, pad)
	if not rect then
		return
	end

	pad = tonumber(pad) or 6

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.rectangle("fill", math.floor(rect.x - pad + 0.5), math.floor(rect.y - pad + 0.5), math.floor(rect.w + pad * 2 + 0.5), math.floor(rect.h + pad * 2 + 0.5))
end

local function drawClassCardFocus(ui, layouts, mode)
	local bf = rawget(_G, "battlefield")
	local classSelect = bf and bf.classSelect
	local right = layouts and layouts.right
	local rects = classSelect and classSelect._tutorialCardRects

	if not rects and right then
		local cardW = math.floor(math.min(180, right.w * 0.28))
		local cardH = math.floor(math.min(320, right.h * 0.8))
		local gap = math.floor(cardW * (ui and ui.classCard and ui.classCard.gapMul or 0.2))
		local startX = right.x + math.floor((right.w - (cardW * 2 + gap)) / 2)
		local startY = right.y + math.floor((right.h - cardH) / 2)

		rects = {
			{
				x = startX,
				y = startY,
				w = cardW,
				h = cardH
			},
			{
				x = startX + cardW + gap,
				y = startY,
				w = cardW,
				h = cardH
			}
		}
	end

	if not rects then
		return
	end

	love.graphics.setColor(1, 1, 1, 1)

	for i = 1, 2 do
		local rect

		if mode == "skill" and classSelect and classSelect._tutorialSkillRects and classSelect._tutorialSkillRects[i] then
			rect = classSelect._tutorialSkillRects[i]
		else
			rect = rects[i]
		end

		if rect then
			local pad = mode == "skill" and 5 or 8

			love.graphics.rectangle("fill", math.floor(rect.x - pad + 0.5), math.floor(rect.y - pad + 0.5), math.floor(rect.w + pad * 2 + 0.5), math.floor(rect.h + pad * 2 + 0.5))
		end
	end
end

local function coreCounterRect(ui)
	local focus = ui and ui.tutorial and ui.tutorial.coreCounterFocus or {}
	local intro = ui and ui.scrollIntroAnim or {}
	local introGlobal = rawget(_G, "scrollIntroAnim")
	local scale = tonumber(intro.scale) or 2

	return {
		x = math.floor((tonumber(focus.x) or tonumber(intro.x) or 167) + 0.5),
		y = math.floor(((tonumber(focus.y) or tonumber(intro.y) or -16) + (introGlobal and tonumber(introGlobal.slideY) or 0)) + 0.5),
		w = math.floor((tonumber(focus.w) or 21 * scale) + 0.5),
		h = math.floor((tonumber(focus.h) or 20 * scale) + 0.5)
	}
end

local function drawCoreCounterFocus(ui)
	local rect = coreCounterRect(ui)
	local pad = tonumber((ui and ui.tutorial and ui.tutorial.coreCounterFocus or {}).pad) or 3

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.rectangle("fill", rect.x - pad, rect.y - pad, rect.w + pad * 2, rect.h + pad * 2)
end

local function drawTipBox(ui, font, lines, x, y, opts, alpha)
	local lineGap = tonumber(opts.lineGap) or 16
	local padX = tonumber(opts.padX) or 12
	local padY = tonumber(opts.padY) or 12
	local iconScale = tonumber(opts.iconScale) or 1
	local iconOffsetY = tonumber(opts.iconOffsetY) or 0
	local numberColor = opts.numberColor or ui and ui.tutorial and ui.tutorial.numberColor
	local fontH = font and font.getHeight and font:getHeight() or 12
	local maxW = 0

	for _, line in ipairs(lines) do
		maxW = math.max(maxW, measureParts(font, line, iconScale))
	end

	local contentH = fontH + lineGap * (#lines - 1)
	local boxW = math.max(tonumber(opts.minW) or 0, math.floor(maxW + padX * 2 + 0.5))
	local boxH = math.max(tonumber(opts.minH) or 0, math.floor(contentH + padY * 2 + 0.5))

	if tonumber(opts.w) and opts.autoSize == false then
		boxW = tonumber(opts.w)
	end

	if tonumber(opts.h) and opts.autoSize == false then
		boxH = tonumber(opts.h)
	end

	drawBox(ui, x, y, boxW, boxH, alpha)

	local textX = x + padX + (tonumber(opts.textOffsetX) or 0)
	local textY = y + math.floor((boxH - contentH) * 0.5 + 0.5) + (tonumber(opts.textOffsetY) or 0)
	local textColor = {
		0.9254901960784314,
		0.8980392156862745,
		0.8549019607843137,
		alpha
	}

	for i, line in ipairs(lines) do
		drawParts(font, line, textX, textY + lineGap * (i - 1), textColor, alpha, iconScale, iconOffsetY, numberColor)
	end

	return boxW, boxH
end

local function tipBoxSize(font, lines, opts)
	local lineGap = tonumber(opts.lineGap) or 16
	local padX = tonumber(opts.padX) or 12
	local padY = tonumber(opts.padY) or 12
	local iconScale = tonumber(opts.iconScale) or 1
	local fontH = font and font.getHeight and font:getHeight() or 12
	local maxW = 0

	for _, line in ipairs(lines) do
		maxW = math.max(maxW, measureParts(font, line, iconScale))
	end

	local boxW = math.max(tonumber(opts.minW) or 0, math.floor(maxW + padX * 2 + 0.5))
	local boxH = math.max(tonumber(opts.minH) or 0, math.floor(fontH + lineGap * (#lines - 1) + padY * 2 + 0.5))

	if tonumber(opts.w) and opts.autoSize == false then
		boxW = tonumber(opts.w)
	end

	if tonumber(opts.h) and opts.autoSize == false then
		boxH = tonumber(opts.h)
	end

	return boxW, boxH
end

isModalOpen = function(ui)
	local bf = rawget(_G, "battlefield")

	return bf and (bf.imprintModal and bf.imprintModal.active or bf.classSelect or bf.awakeningModal) or ui and ui._coreSelect and ui._coreSelect.active or false
end

local function focusDrawFor(ui, layouts)
	local step = state.step

	if step == STEP_ARCHER_WIN or step == STEP_WARRIOR_WIN or step == STEP_UNIT_HOVER or step == STEP_POST_CORE_ARCHER_WIN or step == STEP_PROMOTED_ARCHER then
		return function()
			drawUnitFocusRect(layouts)
		end
	elseif step == STEP_BATTLE_READY then
		return function()
			drawReadyFocus(ui, layouts)
		end
	elseif step == STEP_POSITION or step == STEP_ABSORB_DRAG or step == STEP_FREE_ABSORB or step == STEP_IMPRINT_INSPECT or step == STEP_TRAIT_INSPECT or step == STEP_FINAL_READY or step == STEP_WAVE_TYPES or step == STEP_TUTORIAL_COMPLETE then
		return function()
			local right = layouts and layouts.right

			if right then
				love.graphics.rectangle("fill", right.x, right.y, right.w, right.h)
			end

			if step == STEP_FREE_ABSORB then
				drawImprintFocus(ui)
			end

			if step == STEP_FINAL_READY then
				drawReadyFocus(ui, layouts)
			end
		end
	elseif step == STEP_NUDGE_ACTION then
		return function()
			drawNudgeFocus(ui, layouts)
		end
	elseif step == STEP_ABSORB_BUTTON or step == STEP_FREE_ABSORB_BUTTON then
		return function()
			drawFiremanFocus(ui)
		end
	elseif step == STEP_CORE_COUNTER then
		return function()
			drawCoreCounterFocus(ui)
		end
	elseif step == STEP_MAX_UNIT_NOTICE then
		return function()
			drawMaxUnitFocus(ui)
		end
	elseif step == STEP_SHOP_INTRO then
		return function()
			drawShopFocus(ui, layouts)
		end
	elseif step == STEP_SHOP_CURRENCY then
		return function()
			drawRectPadded(jungsuRect(ui), 5)
		end
	elseif step == STEP_SHOP_BUY then
		return function()
			drawRectPadded(shopOfferRect(ui), 6)
		end
	elseif step == STEP_SHOP_ITEM_BOUGHT then
		return function()
			drawRectPadded(purchasedItemRect(ui), 6)
		end
	elseif step == STEP_SHOP_RETURN then
		return function()
			drawRectPadded(battlefieldReturnRect(ui, layouts), 6)
		end
	end

	return function()
		if step == STEP_SLOT or step == STEP_GOLD or step == STEP_SECOND_SPIN or step == STEP_SECOND_SPINNING or step == STEP_REWARD_SPIN or step == STEP_REWARD_SPINNING or step == STEP_MORE_SPIN or step == STEP_MORE_SPINNING or step == STEP_NUDGE_MISS or step == STEP_NUDGE_WIN or step == STEP_CORE_SPIN or step == STEP_CORE_SPINNING or step == STEP_POST_CORE_SLOT or step == STEP_POST_CORE_SPINNING or step == STEP_POST_CORE_SECOND_SPIN or step == STEP_POST_CORE_SECOND_SPINNING or step == STEP_SLOT_BROKEN then
			drawSlotBackground(ui, layouts)
		end

		if step == STEP_GOLD or step == STEP_WAVE_REWARD then
			drawGoldFocus(ui)
		end
	end
end

local function imprintPanelInfo()
	local imprintMod = package.loaded["src.ui.imprint"]
	local rect = imprintMod and imprintMod._panelRect
	local now = love and love.timer and love.timer.getTime and love.timer.getTime() or 0

	if rect and rect.drawnAt and now - rect.drawnAt <= 0.25 and (rect.x or -1) >= 0 then
		return rect, imprintMod
	end

	return nil
end

local function drawTraitInspectDim(layouts, W, H, fade)
	local gfx = love.graphics
	local right = layouts and layouts.right
	local panel, panelMod = imprintPanelInfo()

	love.graphics.stencil(function()
		if panel then
			gfx.rectangle("fill", panel.x, panel.y, panel.w, panel.h)
		end

		if right then
			gfx.rectangle("fill", right.x, right.y, right.w, right.h)
		end
	end, "replace", panel and 2 or 1)

	if panel then
		local padRects = panelMod._padOptionRects

		gfx.stencil(function()
			if padRects and padRects[1] then
				for _, r in ipairs(padRects) do
					gfx.rectangle("fill", r.x - 3, r.y - 3, r.w + 6, r.h + 6)
				end
			else
				gfx.rectangle("fill", right.x, right.y, right.w, right.h)
			end
		end, "replace", 1, true)
	end

	gfx.setStencilTest("equal", 0)
	gfx.setColor(0, 0, 0, 0.65)
	gfx.rectangle("fill", 0, 0, W, H)

	if panel then
		gfx.setStencilTest("equal", 2)
		gfx.setColor(0, 0, 0, 0.65 * fade)
		gfx.rectangle("fill", 0, 0, W, H)
	end

	gfx.setStencilTest()
end

local function drawDimStencil(ui, layouts, W, H, fade)
	local step = state.step

	if step == STEP_CORE_SELECT or step == STEP_CLASS_PROMOTION or step == STEP_CLASS_SKILL_HOVER or step == STEP_CLASS_CHOOSE or step == STEP_ABSORB_MODAL then
		return
	end

	if state.boardGrey then
		return
	end

	if step == STEP_TRAIT_INSPECT then
		return drawTraitInspectDim(layouts, W, H, fade)
	end

	local gfx = love.graphics

	gfx.stencil(focusDrawFor(ui, layouts), "replace", 1)
	gfx.setStencilTest("equal", 0)

	if step == STEP_POSITION or step == STEP_ABSORB_DRAG or step == STEP_FREE_ABSORB or step == STEP_IMPRINT_INSPECT or step == STEP_FINAL_READY then
		gfx.setColor(0, 0, 0, 0.65)
		gfx.rectangle("fill", 0, 0, W, H)
		gfx.setStencilTest("equal", 1)
		gfx.setColor(0, 0, 0, 0.65 * (1 - fade))
		gfx.rectangle("fill", 0, 0, W, H)
	else
		gfx.setColor(0, 0, 0, 0.65 * fade)
		gfx.rectangle("fill", 0, 0, W, H)
	end

	gfx.setStencilTest()
end

local function drawTip(ui, layouts)
	ensureFont()

	local tipFont = ui and ui.restartConfirm and ui.restartConfirm.font or ui and ui.coreMessage and ui.coreMessage.font or ui and ui.font or font or love.graphics.getFont()

	if tipFont and tipFont.setFilter then
		tipFont:setFilter("nearest", "nearest")
	end

	local alpha = easeOutCubic(state.stepT or 0)
	local W = ui and ui.virtual and ui.virtual.W or 640
	local H = ui and ui.virtual and ui.virtual.H or 360
	local slotRect = slotLayout(ui, layouts)

	drawDimStencil(ui, layouts, W, H, alpha)

	if state.step == STEP_ABSORB_MODAL then
		return
	end

	local tipCfg = ui and ui.tutorial and ui.tutorial.slotTip or {}
	local nameColor = ui and ui.tutorial and ui.tutorial.unitNameColor or {
		1,
		0.82,
		0.36
	}
	local absorbColor = ui and ui.tutorial and ui.tutorial.absorbColor or {
		0.78,
		0.63,
		0.9
	}

	if state.step == STEP_CORE_SELECT then
		local coreSelect = ui and ui._coreSelect

		if not (coreSelect and coreSelect.left and coreSelect.left.done and coreSelect.mid and coreSelect.mid.done and coreSelect.right and coreSelect.right.done) then
			return
		end

		if state.coreSelectTipReady ~= true then
			state.coreSelectTipReady = true
			state.stepT = 0
			state.stepElapsed = 0
		end
	end

	local lines = nil

	if state.step == STEP_GOLD then
		lines = {
			{
				{
					text = tutorialText("slot_cost_prefix")
				},
				{
					icon = "gold"
				},
				{
					text = tutorialText("slot_cost_suffix")
				}
			}
		}
	elseif state.step == STEP_ARCHER_WIN then
		lines = {
			{
				{
					text = tutorialText("good_prefix")
				},
				{
					text = tutorialText("unit_archer"),
					color = nameColor
				},
				{
					text = tutorialText("archer_summoned_suffix")
				}
			}
		}
	elseif state.step == STEP_SECOND_SPIN or state.step == STEP_SECOND_SPINNING then
		lines = {
			tutorialText("second_spin")
		}
	elseif state.step == STEP_WARRIOR_WIN then
		lines = {
			{
				{
					text = tutorialText("this_time_prefix")
				},
				{
					text = tutorialText("unit_warrior"),
					color = nameColor
				},
				{
					text = tutorialText("warrior_summoned_suffix")
				}
			}
		}
	elseif state.step == STEP_UNIT_HOVER then
		lines = {
			tutorialText("unit_hover_1"),
			tutorialText("unit_hover_2")
		}
	elseif state.step == STEP_POSITION then
		lines = {
			tutorialText("position_1"),
			{
				{
					text = tutorialText("mouse_prefix")
				},
				{
					icon = "mouseLeft"
				},
				{
					text = tutorialText("position_drag_suffix")
				}
			},
			{
				{
					text = tutorialText("unit_warrior"),
					color = nameColor
				},
				{
					text = tutorialText("warrior_front_suffix")
				},
				{
					text = " "
				},
				{
					text = tutorialText("unit_archer"),
					color = nameColor
				},
				{
					text = tutorialText("archer_back_suffix")
				}
			}
		}
	elseif state.step == STEP_WAVE_REWARD then
		lines = {
			{
				{
					text = tutorialText("wave_reward_prefix")
				},
				{
					icon = "gold"
				},
				{
					text = tutorialText("wave_reward_suffix")
				}
			}
		}
	elseif state.step == STEP_REWARD_SPIN or state.step == STEP_REWARD_SPINNING then
		lines = {
			{
				{
					text = tutorialText("reward_spin_prefix")
				},
				{
					icon = "gold"
				},
				{
					text = tutorialText("reward_spin_suffix")
				}
			}
		}
	elseif state.step == STEP_MORE_SPIN or state.step == STEP_MORE_SPINNING then
		if state.step == STEP_MORE_SPINNING and state.nudgePressed then
			lines = {
				tutorialText("nudge_win_1"),
				tutorialText("nudge_win_2")
			}
		else
			lines = {
				tutorialText("more_spin_1"),
				tutorialText("more_spin_2")
			}
		end
	elseif state.step == STEP_NUDGE_MISS then
		lines = {
			tutorialText("nudge_miss_1"),
			tutorialText("nudge_miss_2")
		}
	elseif state.step == STEP_NUDGE_ACTION then
		if not state.nudgePressed then
			lines = {
				tutorialText("nudge_action")
			}
		else
			lines = {
				tutorialText("nudge_win_1"),
				tutorialText("nudge_win_2")
			}
		end
	elseif state.step == STEP_NUDGE_WIN then
		lines = {
			tutorialText("nudge_win_1"),
			tutorialText("nudge_win_2")
		}
	elseif state.step == STEP_ABSORB_BUTTON then
		lines = {
			{
				{
					text = tutorialText("absorb_intro_prefix")
				},
				{
					text = tutorialText("absorb_word"),
					color = absorbColor
				},
				{
					text = tutorialText("absorb_intro_suffix")
				}
			},
			{
				{
					text = tutorialText("absorb_word"),
					color = absorbColor
				},
				{
					text = tutorialText("absorb_button_suffix")
				}
			}
		}
	elseif state.step == STEP_ABSORB_DRAG then
		lines = {
			{
				{
					text = tutorialText("unit_spearman"),
					color = nameColor
				},
				{
					text = tutorialText("object_particle")
				},
				{
					text = tutorialText("unit_archer"),
					color = nameColor
				},
				{
					text = tutorialText("absorb_drag_middle")
				},
				{
					text = tutorialText("absorb_word"),
					color = absorbColor
				},
				{
					text = tutorialText("try_suffix")
				}
			}
		}
	elseif state.step == STEP_IMPRINT_INSPECT then
		lines = {
			{
				{
					text = tutorialText("unit_archer"),
					color = nameColor
				},
				{
					text = tutorialText("subject_particle_space")
				},
				{
					text = tutorialText("absorb_word"),
					color = absorbColor
				},
				{
					text = tutorialText("imprint_inspect_1_suffix")
				}
			},
			{
				{
					text = tutorialText("mouse_prefix")
				},
				{
					icon = "mouseRight"
				},
				{
					text = tutorialText("with_particle")
				},
				{
					text = tutorialText("unit_archer"),
					color = nameColor
				},
				{
					text = tutorialText("imprint_inspect_2_suffix")
				}
			}
		}
	elseif state.step == STEP_TRAIT_INSPECT then
		lines = {
			{
				{
					text = tutorialText("trait_1_prefix")
				},
				{
					text = tutorialText("trait_word"),
					color = ui and ui.tutorial and ui.tutorial.traitColor or {
						0.62,
						0.86,
						0.66
					}
				},
				{
					text = tutorialText("trait_1_suffix")
				}
			}
		}

		if not (imprintPanelInfo() ~= nil) then
			lines[2] = {
				{
					text = tutorialText("mouse_prefix")
				},
				{
					icon = "mouseRight"
				},
				{
					text = tutorialText("with_particle")
				},
				{
					text = tutorialText("unit_archer"),
					color = nameColor
				},
				{
					text = tutorialText("trait_reopen_suffix")
				}
			}
		else
			lines[2] = tutorialText("trait_2")
		end
	elseif state.step == STEP_FINAL_READY then
		lines = {
			tutorialText("final_ready")
		}
	elseif state.step == STEP_CORE_COUNTER then
		lines = {
			tutorialText("core_counter_1"),
			tutorialText("core_counter_2")
		}
	elseif state.step == STEP_CORE_SPIN or state.step == STEP_CORE_SPINNING then
		lines = {
			tutorialText("core_spin")
		}
	elseif state.step == STEP_CORE_SELECT then
		lines = {
			tutorialText("core_select_1"),
			tutorialText("core_select_2")
		}
	elseif state.step == STEP_POST_CORE_SLOT or state.step == STEP_POST_CORE_SPINNING then
		lines = {
			tutorialText("post_core_spin")
		}
	elseif state.step == STEP_POST_CORE_ARCHER_WIN then
		lines = {
			{
				{
					text = tutorialText("unit_archer"),
					color = nameColor
				},
				{
					text = tutorialText("archer_summoned_suffix")
				}
			}
		}
	elseif state.step == STEP_POST_CORE_SECOND_SPIN or state.step == STEP_POST_CORE_SECOND_SPINNING then
		lines = {
			tutorialText("one_more_spin")
		}
	elseif state.step == STEP_SLOT_BROKEN then
		lines = {
			tutorialText("slot_broken")
		}
	elseif state.step == STEP_MAX_UNIT_NOTICE then
		lines = {
			tutorialText("max_unit_notice")
		}
	elseif state.step == STEP_FREE_ABSORB_BUTTON then
		lines = {
			{
				{
					text = tutorialText("absorb_word"),
					color = absorbColor
				},
				{
					text = tutorialText("free_absorb_button_suffix")
				}
			}
		}
	elseif state.step == STEP_FREE_ABSORB then
		lines = {
			{
				{
					text = tutorialText("freely_prefix")
				},
				{
					text = tutorialText("absorb_word"),
					color = absorbColor
				},
				{
					text = tutorialText("through_particle")
				},
				{
					text = tutorialText("unit_archer"),
					color = nameColor
				},
				{
					text = tutorialText("free_absorb_suffix")
				}
			}
		}
	elseif state.step == STEP_CLASS_PROMOTION then
		lines = {
			{
				{
					text = tutorialText("class_promotion_prefix")
				},
				{
					text = tutorialText("unit_archer"),
					color = nameColor
				},
				{
					text = tutorialText("class_promotion_middle")
				}
			},
			tutorialText("class_promotion_2")
		}
	elseif state.step == STEP_CLASS_SKILL_HOVER then
		lines = {
			tutorialText("class_skill_1"),
			tutorialText("class_skill_2")
		}
	elseif state.step == STEP_CLASS_CHOOSE then
		lines = {
			tutorialText("class_choose")
		}
	elseif state.step == STEP_PROMOTED_ARCHER then
		lines = {
			{
				{
					text = tutorialText("unit_archer"),
					color = nameColor
				},
				{
					text = tutorialText("promoted_archer_suffix")
				}
			},
			{
				{
					text = tutorialText("new_class_prefix")
				},
				{
					text = tostring(state.promotedName or tutorialText("new_unit_fallback")),
					color = nameColor
				},
				{
					text = tutorialText("new_class_suffix")
				}
			}
		}
	elseif state.step == STEP_SHOP_INTRO then
		lines = {
			tutorialText("shop_intro")
		}
	elseif state.step == STEP_SHOP_CURRENCY then
		lines = {
			tutorialText("shop_currency_1"),
			tutorialText("shop_currency_2")
		}
	elseif state.step == STEP_SHOP_BUY then
		lines = {
			{
				{
					text = tutorialText("shop_buy_prefix")
				},
				{
					text = tutorialText("item_sturdy_fist"),
					color = nameColor
				},
				{
					text = tutorialText("shop_buy_suffix")
				}
			}
		}
	elseif state.step == STEP_SHOP_ITEM_BOUGHT then
		lines = {
			tutorialText("shop_item_bought")
		}
	elseif state.step == STEP_SHOP_RETURN then
		lines = {
			tutorialText("shop_return")
		}
	elseif state.step == STEP_WAVE_TYPES then
		lines = {
			{
				{
					text = tutorialText("wave_types_prefix")
				},
				{
					icon = "judgement"
				},
				{
					text = tutorialText("judgement_wave_suffix")
				}
			},
			{
				{
					icon = "boss"
				},
				{
					text = tutorialText("boss_wave_suffix")
				}
			},
			tutorialText("wave_types_3"),
			tutorialText("wave_types_4")
		}
	elseif state.step == STEP_TUTORIAL_COMPLETE then
		lines = {
			tutorialText("complete_1"),
			tutorialText("complete_2")
		}
	elseif state.step == STEP_BATTLE_READY then
		lines = {
			tutorialText("battle_ready_1"),
			tutorialText("battle_ready_2")
		}
	else
		lines = {
			tutorialText("slot_intro_1"),
			tutorialText("slot_intro_2"),
			tutorialText("slot_intro_3")
		}
	end

	local panel = layouts and layouts.slotPanel
	local focus = ui and ui.tutorial and ui.tutorial.slotFocus or {}
	local tipX = (panel and panel.x + (tonumber(focus.offsetX) or -20) or slotRect.x) + (panel and panel.w + (tonumber(focus.extraW) or 64) or slotRect.w) + (tonumber(tipCfg.gapX) or 14)
	local tipY = (panel and panel.y + (tonumber(focus.offsetY) or -24) or slotRect.y) + (tonumber(tipCfg.offsetY) or 24)

	if state.step == STEP_ARCHER_WIN or state.step == STEP_WARRIOR_WIN or state.step == STEP_UNIT_HOVER or state.step == STEP_POST_CORE_ARCHER_WIN or state.step == STEP_PROMOTED_ARCHER then
		local winTip = ui and ui.tutorial and ui.tutorial.winTip or {}
		local anchor = layouts and layouts.right or state.winLayout and state.winLayout.right

		if anchor then
			tipX = anchor.x + (tonumber(winTip.offsetX) or 56)
			tipY = anchor.y + (tonumber(winTip.offsetY) or 58)
		end
	elseif state.step == STEP_POSITION then
		local positionTip = ui and ui.tutorial and ui.tutorial.positionTip or {}

		if layouts and layouts.right then
			tipX = layouts.right.x + layouts.right.w * 0.5
			tipY = layouts.right.y + (tonumber(positionTip.topY) or 12)
		end
	elseif state.step == STEP_NUDGE_ACTION then
		if layouts and layouts.nudgeBtns and layouts.nudgeBtns[2] then
			local btn = layouts.nudgeBtns[2]

			tipX = btn.x + btn.w + 8
			tipY = btn.y
		end
	elseif state.step == STEP_ABSORB_BUTTON or state.step == STEP_FREE_ABSORB_BUTTON then
		if ui and ui._tutorialFiremanRect then
			local rect = ui._tutorialFiremanRect

			tipX = rect.x + rect.w + 8
			tipY = rect.y
		end
	elseif state.step == STEP_BATTLE_READY then
		local readyTip = ui and ui.tutorial and ui.tutorial.readyTip or {}
		local iconLayout = battleReadyIconLayout(ui, layouts)

		if iconLayout then
			tipX = iconLayout.x + iconLayout.w * 0.5
			tipY = iconLayout.y - (tonumber(readyTip.gapY) or 8)
		end
	end

	local rise = math.floor((1 - alpha) * 8 + 0.5)

	tipY = tipY + rise

	local opts = {}

	for key, value in pairs(tipCfg) do
		opts[key] = value
	end

	if state.step == STEP_ARCHER_WIN or state.step == STEP_WARRIOR_WIN or state.step == STEP_UNIT_HOVER or state.step == STEP_POST_CORE_ARCHER_WIN or state.step == STEP_PROMOTED_ARCHER then
		local winTip = ui and ui.tutorial and ui.tutorial.winTip or {}

		for key, value in pairs(winTip) do
			opts[key] = value
		end
	elseif state.step == STEP_POSITION or state.step == STEP_ABSORB_DRAG or state.step == STEP_FREE_ABSORB or state.step == STEP_IMPRINT_INSPECT or state.step == STEP_TRAIT_INSPECT or state.step == STEP_FINAL_READY then
		local positionTip = ui and ui.tutorial and ui.tutorial.positionTip or {}

		for key, value in pairs(positionTip) do
			opts[key] = value
		end
	elseif state.step == STEP_BATTLE_READY then
		local readyTip = ui and ui.tutorial and ui.tutorial.readyTip or {}

		for key, value in pairs(readyTip) do
			opts[key] = value
		end
	end

	local boxW, boxH = tipBoxSize(tipFont, lines, opts)

	if state.step == STEP_GOLD or state.step == STEP_WAVE_REWARD then
		local goldFocus = ui and ui.tutorial and ui.tutorial.goldFocus or {}
		local goldTip = ui and ui.tutorial and ui.tutorial.goldTip or {}
		local goldDisp = ui and ui.goldDisplay or {}
		local focusW = tonumber(goldFocus.w) or 70
		local baseX = tonumber(goldDisp.x) or 288

		tipX = (tonumber(goldFocus.x) or (goldDisp.align or "right") == "right" and baseX - focusW or baseX) + focusW * 0.5 - boxW * 0.5 + (tonumber(goldTip.offsetX) or 0)
		tipY = (tonumber(goldFocus.y) or (tonumber(goldDisp.y) or 10) - 6) + (tonumber(goldFocus.h) or 22) + (tonumber(goldTip.gapY) or 4) + (tonumber(goldTip.offsetY) or 0) + rise
	elseif state.step == STEP_CORE_COUNTER then
		local counterRect = coreCounterRect(ui)
		local counterTip = ui and ui.tutorial and ui.tutorial.coreCounterTip or {}

		tipX = counterRect.x + counterRect.w * 0.5 - boxW * 0.5 + (tonumber(counterTip.offsetX) or 0)
		tipY = counterRect.y + counterRect.h + (tonumber(counterTip.gapY) or 8) + (tonumber(counterTip.offsetY) or 0) + rise
	elseif state.step == STEP_CORE_SELECT then
		local selectTip = ui and ui.tutorial and ui.tutorial.coreSelectTip or {}

		tipX = W * 0.5 - boxW * 0.5 + (tonumber(selectTip.offsetX) or 0)
		tipY = (tonumber(selectTip.y) or 26) + (tonumber(selectTip.offsetY) or 0) + rise
	elseif state.step == STEP_MAX_UNIT_NOTICE then
		local rect = maxUnitRect(ui)

		tipX = rect.x + rect.w * 0.5 - boxW * 0.5
		tipY = rect.y + rect.h + 8 + rise
	elseif state.step == STEP_CLASS_PROMOTION or state.step == STEP_CLASS_SKILL_HOVER or state.step == STEP_CLASS_CHOOSE then
		if layouts and layouts.right then
			local right = layouts.right

			tipX = right.x + right.w * 0.5 - boxW * 0.5
			tipY = right.y + right.h - boxH - 16 + rise
		end
	elseif state.step == STEP_SHOP_INTRO then
		if state.shopFocusRect then
			local rect = state.shopFocusRect
			local shopTip = ui and ui.tutorial and ui.tutorial.shopTip or {}
			local side = shopTip.side or "below"

			if side == "below" then
				tipX = rect.x + rect.w * 0.5 - boxW * 0.5
				tipY = rect.y + rect.h + (tonumber(shopTip.gapY) or 8) + (tonumber(shopTip.offsetY) or 0) + rise
			elseif side == "right" then
				tipX = rect.x + rect.w + (tonumber(shopTip.gapX) or 8)
				tipY = rect.y + rect.h * 0.5 - boxH * 0.5 + (tonumber(shopTip.offsetY) or 0) + rise
			else
				tipX = rect.x - boxW - (tonumber(shopTip.gapX) or 8)
				tipY = rect.y + rect.h * 0.5 - boxH * 0.5 + (tonumber(shopTip.offsetY) or 0) + rise
			end
		end
	elseif state.step == STEP_SHOP_CURRENCY then
		local rect = jungsuRect(ui)

		tipX = rect.x + rect.w * 0.5 - boxW * 0.5
		tipY = rect.y + rect.h + 8 + rise
	elseif state.step == STEP_SHOP_BUY then
		local rect = shopOfferRect(ui)

		if rect then
			tipX = rect.x + rect.w * 0.5 - boxW * 0.5
			tipY = rect.y - boxH - 9 + rise
		end
	elseif state.step == STEP_SHOP_ITEM_BOUGHT then
		local rect = purchasedItemRect(ui)

		if rect then
			tipX = rect.x + rect.w * 0.5 - boxW * 0.5
			tipY = rect.y - boxH - 9 + rise
		end
	elseif state.step == STEP_SHOP_RETURN then
		local rect = battlefieldReturnRect(ui, layouts)

		if rect then
			tipX = rect.x - boxW - 9
			tipY = rect.y + rect.h * 0.5 - boxH * 0.5 + rise
		end
	elseif state.step == STEP_WAVE_TYPES then
		if layouts and layouts.right then
			local right = layouts.right

			tipX = right.x + right.w * 0.5 - boxW * 0.5
			tipY = right.y + 5 + rise
		end
	elseif state.step == STEP_TUTORIAL_COMPLETE then
		if layouts and layouts.right then
			local right = layouts.right

			tipX = right.x + right.w * 0.5 - boxW * 0.5
			tipY = right.y + 16 + rise
		end
	elseif state.step == STEP_ARCHER_WIN or state.step == STEP_WARRIOR_WIN or state.step == STEP_UNIT_HOVER or state.step == STEP_POST_CORE_ARCHER_WIN or state.step == STEP_PROMOTED_ARCHER then
		local _, unit = winUnit(ui)

		if unit and unit.x and unit.y then
			local winTip = ui and ui.tutorial and ui.tutorial.winTip or {}

			tipX = unit.x - boxW * 0.5 + (tonumber(winTip.unitOffsetX) or 0)
			tipY = unit.y - (tonumber(ui and ui.battle and ui.battle.allySize32) or 64) * 0.5 - boxH - (tonumber(winTip.unitGap) or 8) + (tonumber(winTip.unitOffsetY) or 0) + rise
		end
	elseif state.step == STEP_POSITION or state.step == STEP_ABSORB_DRAG or state.step == STEP_FREE_ABSORB or state.step == STEP_IMPRINT_INSPECT or state.step == STEP_TRAIT_INSPECT or state.step == STEP_FINAL_READY then
		local positionTip = ui and ui.tutorial and ui.tutorial.positionTip or {}

		if layouts and layouts.right then
			local right = layouts.right

			tipX = right.x + right.w * 0.5 - boxW * 0.5 + (tonumber(positionTip.offsetX) or 0)
			tipY = right.y + (tonumber(positionTip.topY) or 12) + (tonumber(positionTip.offsetY) or 0) + rise
		end
	elseif state.step == STEP_NUDGE_ACTION then
		if layouts and layouts.nudgeBtns and layouts.nudgeBtns[2] then
			local btn = layouts.nudgeBtns[2]

			tipX = btn.x + btn.w + 8
			tipY = btn.y + btn.h * 0.5 - boxH * 0.5 + rise
		end
	elseif state.step == STEP_ABSORB_BUTTON or state.step == STEP_FREE_ABSORB_BUTTON then
		if ui and ui._tutorialFiremanRect then
			local rect = ui._tutorialFiremanRect

			tipX = rect.x + rect.w + 8
			tipY = rect.y + rect.h * 0.5 - boxH * 0.5 + rise
		end
	elseif state.step == STEP_BATTLE_READY then
		local readyTip = ui and ui.tutorial and ui.tutorial.readyTip or {}
		local iconLayout = battleReadyIconLayout(ui, layouts)

		if iconLayout then
			tipX = iconLayout.x + iconLayout.w * 0.5 - boxW * 0.5 + (tonumber(readyTip.offsetX) or 0)
			tipY = iconLayout.y - boxH - (tonumber(readyTip.gapY) or 8) + (tonumber(readyTip.offsetY) or 0) + rise
		end
	end

	if tipX + boxW > W - 8 then
		tipX = W - boxW - 8
	end

	if tipX < 8 then
		tipX = 8
	end

	if tipY + boxH > H - 8 then
		tipY = H - boxH - 8
	end

	if tipY < 8 then
		tipY = 8
	end

	drawTipBox(ui, tipFont, lines, tipX, tipY, opts, alpha)

	local promptSteps = state.step == STEP_ARCHER_WIN or state.step == STEP_WARRIOR_WIN or state.step == STEP_WAVE_REWARD or state.step == STEP_NUDGE_MISS or state.step == STEP_NUDGE_WIN or state.step == STEP_CORE_COUNTER or state.step == STEP_POST_CORE_ARCHER_WIN or state.step == STEP_SLOT_BROKEN or state.step == STEP_MAX_UNIT_NOTICE or state.step == STEP_CLASS_PROMOTION or state.step == STEP_PROMOTED_ARCHER or state.step == STEP_SHOP_CURRENCY or state.step == STEP_SHOP_ITEM_BOUGHT or state.step == STEP_WAVE_TYPES or state.step == STEP_TUTORIAL_COMPLETE
	local promptT = math.max(0, math.min(1, ((state.stepElapsed or 0) - CONTINUE_DELAY) / 0.35))

	if promptSteps and promptT > 0 then
		local promptCfg = ui and ui.tutorial and ui.tutorial.continuePrompt or {}
		local controller = getController()
		local glyph = controller and controller.actionGlyphImage and controller.actionGlyphImage("confirm") or nil
		local promptText = tutorialText(state.step == STEP_TUTORIAL_COMPLETE and "finish_prompt" or "continue_prompt")

		love.graphics.setFont(tipFont)
		love.graphics.setColor(0.8627450980392157, 0.8274509803921568, 0.7607843137254902, promptT * alpha)

		local glyphW = glyph and glyph:getWidth() + 3 or 0
		local promptX = tipX + boxW * 0.5 - (tipFont:getWidth(promptText) + glyphW) * 0.5 + (tonumber(promptCfg.offsetX) or 0)
		local promptY

		if state.step ~= STEP_WAVE_REWARD and state.step ~= STEP_CORE_COUNTER and state.step ~= STEP_MAX_UNIT_NOTICE and state.step ~= STEP_CLASS_PROMOTION and state.step ~= STEP_SHOP_CURRENCY and state.step ~= STEP_SHOP_ITEM_BOUGHT and state.step ~= STEP_WAVE_TYPES and state.step ~= STEP_TUTORIAL_COMPLETE then
			promptY = tipY - tipFont:getHeight() - (tonumber(promptCfg.gapY) or 7) + (tonumber(promptCfg.offsetY) or 0)
		else
			promptY = tipY + boxH + (tonumber(promptCfg.gapY) or 7) + (tonumber(promptCfg.offsetY) or 0)
		end

		if state.step == STEP_WAVE_TYPES or state.step == STEP_TUTORIAL_COMPLETE then
			local padX = 7
			local padY = 4

			drawBox(ui, math.floor(promptX - padX + 0.5), math.floor(promptY - padY + 0.5), math.floor(tipFont:getWidth(promptText) + glyphW + padX * 2 + 0.5), math.floor(tipFont:getHeight() + padY * 2 + 0.5), promptT * alpha, {
				0.10980392156862745,
				0.10588235294117647,
				0.12156862745098039,
				0.78
			})
			love.graphics.setColor(0.8627450980392157, 0.8274509803921568, 0.7607843137254902, promptT * alpha)
		end

		local dy = (state.step == STEP_WAVE_TYPES or state.step == STEP_TUTORIAL_COMPLETE) and -1 or 0

		if glyph then
			local cr, cg, cb, ca = love.graphics.getColor()

			love.graphics.setColor(1, 1, 1, promptT * alpha)
			love.graphics.draw(glyph, math.floor(promptX + 0.5), math.floor(promptY + dy + (tipFont:getHeight() - glyph:getHeight()) * 0.5 + 0.5))
			love.graphics.setColor(cr, cg, cb, ca)
		end

		love.graphics.print(promptText, math.floor(promptX + glyphW + 0.5), math.floor(promptY + dy + 0.5))
	end
end

local M = {}

function M.beginForRun(a, b, ui)
	if (ui and ui.menuSettings and ui.menuSettings.tutorialEnabled == false) or tonumber(a) ~= 1 or tonumber(b) ~= 1 then
		state.active = false
		state.pending = false
		state.running = false

		return false
	end

	state.active = false
	state.pending = true
	state.running = false
	state.skipped = false
	state.step = 0
	state.t = 0
	state.skipLockElapsed = 0
	state.stepElapsed = 0
	state.hovered = nil
	state.hoverStart = 0
	state.hoverSkip = 0
	state.buttons = nil
	state.winRosterIndex = nil
	state.archerRosterIndex = nil
	state.archerRef = nil
	state.warriorRosterIndex = nil
	state.mageRosterIndex = nil
	state.spearRosterIndex = nil
	state.extraWarriorRosterIndex = nil
	state.postCoreArcherRosterIndex = nil
	state.postCoreArcherRef = nil
	state.promotedUnitRef = nil
	state.postCoreSpearCount = 0
	state.classSkillHovered = nil
	state.classSkillCompleteT = nil
	state.promotedName = nil
	state.unitHoverT = 0
	state.unitHoverCount = 0
	state.unitHoverWasOver = false
	state.movedArcher = false
	state.movedWarrior = false
	state.dragStartY = nil
	state.dragStartX = nil
	state.dragStartRef = nil
	state.boardGrey = false

	resetCoreChoiceState()

	return true
end

function M.isPending()
	return state.pending == true
end

function M.activatePending()
	if not state.pending then
		return false
	end

	state.pending = false
	state.active = true
	state.t = 0
	state.skipLockElapsed = 0
	state.hovered = nil
	state.hoverStart = 0
	state.hoverSkip = 0
	state.buttons = nil

	return true
end

function M.isActive()
	return state.active == true
end

function M.isRunning()
	return state.running == true
end

function M.isOverlayVisible()
	return state.active == true or state.running == true and state.step ~= STEP_BATTLE_FREE and STEP_SLOT <= state.step and state.step <= STEP_TUTORIAL_COMPLETE
end

function M.stop(ui)
	state.active = false
	state.pending = false
	state.running = false
	state.skipped = false
	state.step = 0
	state.t = 0
	state.skipLockElapsed = 0
	state.stepT = 0
	state.stepElapsed = 0
	state.spinStarted = false
	state.hovered = nil
	state.buttons = nil
	state.winLayout = nil
	state.winRosterIndex = nil
	state.archerRosterIndex = nil
	state.archerRef = nil
	state.warriorRosterIndex = nil
	state.mageRosterIndex = nil
	state.spearRosterIndex = nil
	state.extraWarriorRosterIndex = nil
	state.postCoreArcherRosterIndex = nil
	state.postCoreArcherRef = nil
	state.promotedUnitRef = nil
	state.postCoreSpearCount = 0
	state.classSkillHovered = nil
	state.classSkillCompleteT = nil
	state.promotedName = nil
	state.unitHoverT = 0
	state.unitHoverCount = 0
	state.unitHoverWasOver = false
	state.movedArcher = false
	state.movedWarrior = false
	state.dragStartY = nil
	state.dragStartX = nil
	state.dragStartRef = nil

	local slotMod = rawget(_G, "slot")

	if slotMod then
		slotMod._tutorialSpin = false
		slotMod.stopTimes = nil

		if slotMod._coreSpinMods then
			slotMod._coreSpinMods.forceCells = nil
		end
	end

	if ui then
		ui._tutorialBlockNonSlot = false
		ui._tutorialAllowReadyIcon = false
		ui._tutorialAllowUnitInteraction = false
		ui._tutorialCursorX = nil
		ui._tutorialCursorY = nil
		ui._tutorialRunning = nil
		ui._tutorialShopIntroFocus = nil
		ui._tutorialBattleReturnFocus = nil
	end

	return true
end

function M.getStep()
	return state.step or 0
end

function M.isSlotStep()
	return state.running == true and state.step ~= STEP_BATTLE_FREE and STEP_SLOT <= state.step and state.step <= STEP_TUTORIAL_COMPLETE
end

function M.isBattleReadyStep()
	return state.running == true and (state.step == STEP_BATTLE_READY or state.step == STEP_FINAL_READY)
end

function M.isUnitHoverStep()
	return state.running == true and state.step == STEP_UNIT_HOVER
end

function M.isPromotedUnitStep()
	return state.running == true and state.step == STEP_PROMOTED_ARCHER
end

function M.isPositionStep()
	return state.running == true and state.step == STEP_POSITION
end

function M.isNudgeActionStep()
	return state.running == true and state.step == STEP_NUDGE_ACTION
end

function M.isAbsorbButtonStep()
	return state.running == true and (state.step == STEP_ABSORB_BUTTON or state.step == STEP_FREE_ABSORB_BUTTON)
end

function M.isAbsorbDragStep()
	return state.running == true and state.step == STEP_ABSORB_DRAG
end

function M.isFreeAbsorbStep()
	return state.running == true and state.step == STEP_FREE_ABSORB
end

function M.isAbsorbModalStep()
	return state.running == true and state.step == STEP_ABSORB_MODAL
end

function M.isPanelOverGreyStep()
	return state.running == true and state.step == STEP_IMPRINT_INSPECT
end

function M.isImprintInspectStep()
	return state.running == true and (state.step == STEP_IMPRINT_INSPECT or state.step == STEP_TRAIT_INSPECT)
end

function M.isTraitInspectStep()
	return state.running == true and state.step == STEP_TRAIT_INSPECT
end

function M.getTraitIconPulse()
	if not M.isTraitInspectStep() then
		return nil
	end

	local imprint = package.loaded["src.ui.imprint"]
	local hovered = imprint and imprint._hoveredRandomOption

	if hovered and hovered.anchor and hovered.anchor.source == "imprint" then
		return nil
	end

	local pulse = 0.5 + 0.5 * math.sin((love and love.timer and love.timer.getTime and love.timer.getTime() or state.stepElapsed or 0) * math.pi * 2 * 1.35)

	return {
		alpha = 0.45 + 0.5 * pulse,
		radius = 1.8 + 0.8 * pulse
	}
end

function M.isFinalReadyStep()
	return state.running == true and state.step == STEP_FINAL_READY
end

function M.isCoreSelectStep()
	return state.running == true and state.step == STEP_CORE_SELECT
end

function M.isClassPromotionStep()
	return state.running == true and (state.step == STEP_CLASS_PROMOTION or state.step == STEP_CLASS_SKILL_HOVER or state.step == STEP_CLASS_CHOOSE)
end

function M.isClassSkillHoverStep()
	return state.running == true and state.step == STEP_CLASS_SKILL_HOVER
end

function M.isClassChooseStep()
	return state.running == true and state.step == STEP_CLASS_CHOOSE
end

function M.isShopIntroStep()
	return state.running == true and state.step == STEP_SHOP_INTRO
end

function M.isShopBuyStep()
	return state.running == true and state.step == STEP_SHOP_BUY
end

function M.isShopReturnStep()
	return state.running == true and state.step == STEP_SHOP_RETURN
end

function M.onShopIntroOpened()
	if not M.isShopIntroStep() then
		return false
	end

	state.step = STEP_SHOP_CURRENCY
	state.stepT = 0
	state.stepElapsed = 0

	return true
end

function M.prepareShopOffers(ui)
	if not state.running or STEP_SHOP_CURRENCY > state.step or state.step > STEP_SHOP_RETURN or not ui then
		return false
	end

	local ok, itemMod = pcall(require, "src.game.item")

	if not ok or not itemMod or not itemMod.getById then
		return false
	end

	local fist = itemMod.getById("SturdyFist")
	local shield = itemMod.getById("SturdyShield")
	local aid = itemMod.getById("FirstAid")

	if not fist or not shield or not aid then
		return false
	end

	ui._itemOffers = {fist, shield, aid}
	ui._itemShopPurchased = {}
	state.shopTargetIndex = 1

	return true
end

function M.hitTestShopBuy(ui, mx, my)
	if not M.isShopBuyStep() then
		return false
	end

	local rects = ui and ui._tutorialShopOfferRects
	local rect = rects and rects[state.shopTargetIndex or 1]

	return rect and rect.x <= mx and mx <= rect.x + rect.w and rect.y <= my and my <= rect.y + rect.h or false
end

function M.onShopItemPurchased(item, index)
	if not M.isShopBuyStep() then
		return false
	end

	if not item or item.key ~= "SturdyFist" or tonumber(index) ~= (state.shopTargetIndex or 1) then
		return false
	end

	state.step = STEP_SHOP_ITEM_BOUGHT
	state.stepT = 0
	state.stepElapsed = 0

	return true
end

function M.onBattlefieldReturned()
	if not M.isShopReturnStep() then
		return false
	end

	state.step = STEP_WAVE_TYPES
	state.stepT = 0
	state.stepElapsed = 0

	return true
end

function M.isFreeRosterControlStep()
	return state.running == true and state.step == STEP_FINAL_READY
end

function M.shouldDimMainBackground()
	if not state.running then
		return false
	end

	return state.step == STEP_POSITION or state.step == STEP_ABSORB_DRAG or state.step == STEP_FREE_ABSORB or state.step == STEP_IMPRINT_INSPECT or state.step == STEP_TRAIT_INSPECT or state.step == STEP_FINAL_READY or state.step == STEP_WAVE_TYPES or state.step == STEP_TUTORIAL_COMPLETE
end

function M.getMainBackgroundDimAlpha()
	if not M.shouldDimMainBackground() then
		return 1
	end

	if state.boardGrey then
		return 1
	end

	if state.step == STEP_ABSORB_DRAG or state.step == STEP_FREE_ABSORB then
		return 0.62
	end

	return 0.35
end

function M.isUnderway()
	return state.pending == true or state.active == true or state.running == true
end

function M.requiresAbsorbConfirmOnly()
	return M.isAbsorbModalStep()
end

function M.allowsUnitHover()
	return state.running == true and (state.step == STEP_UNIT_HOVER or state.step == STEP_POSITION or state.step == STEP_ABSORB_DRAG or state.step == STEP_FREE_ABSORB or state.step == STEP_IMPRINT_INSPECT or state.step == STEP_TRAIT_INSPECT or state.step == STEP_FINAL_READY or state.step == STEP_PROMOTED_ARCHER or state.step == STEP_SHOP_INTRO)
end

function M.getGuidedSpinKind()
	if not state.running then
		return nil
	end

	if state.step == STEP_SLOT then
		return "archer"
	end

	if state.step == STEP_SECOND_SPIN then
		return "warrior"
	end

	if state.step == STEP_REWARD_SPIN then
		return "mage_spear"
	end

	if state.step == STEP_MORE_SPIN then
		return "nudge_setup"
	end

	if state.step == STEP_CORE_SPIN then
		return "core_no_win"
	end

	if state.step == STEP_POST_CORE_SLOT then
		return "post_core_archer"
	end

	if state.step == STEP_POST_CORE_SECOND_SPIN then
		return "post_core_spears"
	end

	return nil
end

function M.canContinueFromWin()
	return state.running == true and (state.step == STEP_ARCHER_WIN or state.step == STEP_WARRIOR_WIN or state.step == STEP_WAVE_REWARD or state.step == STEP_NUDGE_MISS or state.step == STEP_NUDGE_WIN or state.step == STEP_CORE_COUNTER or state.step == STEP_POST_CORE_ARCHER_WIN or state.step == STEP_SLOT_BROKEN or state.step == STEP_MAX_UNIT_NOTICE or state.step == STEP_CLASS_PROMOTION or state.step == STEP_PROMOTED_ARCHER or state.step == STEP_SHOP_CURRENCY or state.step == STEP_SHOP_ITEM_BOUGHT or state.step == STEP_WAVE_TYPES or state.step == STEP_TUTORIAL_COMPLETE) and (state.stepElapsed or 0) >= CONTINUE_DELAY + 0.35
end

function M.continueFromWin()
	if not M.canContinueFromWin() then
		return false
	end

	if state.step == STEP_ARCHER_WIN then
		state.step = STEP_SECOND_SPIN
		state.stepT = 0
	elseif state.step == STEP_WARRIOR_WIN then
		state.step = STEP_UNIT_HOVER
		state.unitHoverT = 0
		state.unitHoverCount = 0
		state.unitHoverWasOver = false
		state.stepT = 1
	elseif state.step == STEP_WAVE_REWARD then
		state.step = STEP_REWARD_SPIN
		state.stepT = 0
	elseif state.step == STEP_NUDGE_MISS then
		state.step = STEP_NUDGE_ACTION
		state.stepT = 0
	elseif state.step == STEP_NUDGE_WIN then
		state.nudgePressed = false
		state.step = STEP_ABSORB_BUTTON
		state.stepT = 0
	elseif state.step == STEP_CORE_COUNTER then
		state.step = STEP_CORE_SPIN
		state.stepT = 0
	elseif state.step == STEP_POST_CORE_ARCHER_WIN then
		state.step = STEP_POST_CORE_SECOND_SPIN
		state.stepT = 0
	elseif state.step == STEP_SLOT_BROKEN then
		state.step = STEP_MAX_UNIT_NOTICE
		state.stepT = 0
	elseif state.step == STEP_MAX_UNIT_NOTICE then
		state.step = STEP_FREE_ABSORB_BUTTON
		state.stepT = 0
	elseif state.step == STEP_CLASS_PROMOTION then
		state.step = STEP_CLASS_CHOOSE
		state.stepT = 0
	elseif state.step == STEP_PROMOTED_ARCHER then
		state.step = STEP_SHOP_INTRO
		state.stepT = 0
	elseif state.step == STEP_SHOP_CURRENCY then
		state.step = STEP_SHOP_BUY
		state.stepT = 0
	elseif state.step == STEP_SHOP_ITEM_BOUGHT then
		state.step = STEP_SHOP_RETURN
		state.stepT = 0
	elseif state.step == STEP_WAVE_TYPES then
		state.step = STEP_TUTORIAL_COMPLETE
		state.stepT = 0
	elseif state.step == STEP_TUTORIAL_COMPLETE then
		M.stop(rawget(_G, "ui"))

		return "complete"
	end

	state.stepElapsed = 0

	return true
end

function M.canSpin()
	return state.running == true and (state.step == STEP_SLOT or state.step == STEP_SECOND_SPIN or state.step == STEP_REWARD_SPIN or state.step == STEP_MORE_SPIN or state.step == STEP_CORE_SPIN or state.step == STEP_POST_CORE_SLOT or state.step == STEP_POST_CORE_SECOND_SPIN) and state.spinStarted ~= true
end

function M.getSpinStickOutlinePulse()
	if not M.canSpin() then
		return nil
	end

	local pulse = 0.5 + 0.5 * math.sin((love and love.timer and love.timer.getTime and love.timer.getTime() or state.stepElapsed or state.stepT or 0) * math.pi * 2 * 1.35)

	return {
		alpha = 0.45 + 0.5 * pulse,
		radius = 1.8 + 0.8 * pulse
	}
end

function M.onSpinStarted()
	if not M.canSpin() then
		return false
	end

	local isSecond = state.step == STEP_SECOND_SPIN
	local isReward = state.step == STEP_REWARD_SPIN
	local isMore = state.step == STEP_MORE_SPIN
	local isCore = state.step == STEP_CORE_SPIN
	local isPostCore = state.step == STEP_POST_CORE_SLOT
	local isPostCoreSecond = state.step == STEP_POST_CORE_SECOND_SPIN

	state.spinStarted = true

	if state.step == STEP_MORE_SPIN then
		state.nudgePressed = false
	end

	if isSecond then
		state.step = STEP_SECOND_SPINNING
	elseif isReward then
		state.step = STEP_REWARD_SPINNING
	elseif isMore then
		state.step = STEP_MORE_SPINNING
	elseif isCore then
		state.step = STEP_CORE_SPINNING
	elseif isPostCore then
		state.step = STEP_POST_CORE_SPINNING
	elseif isPostCoreSecond then
		state.step = STEP_POST_CORE_SECOND_SPINNING
	else
		state.step = STEP_GOLD
	end

	state.stepT = (isSecond or isReward or isMore or isCore or isPostCore or isPostCoreSecond) and 1 or 0
	state.stepElapsed = 0

	return true
end

function M.onTutorialWinSpawned(ui, layouts, rosterIndex, kind)
	if not state.running then
		return false
	end

	if kind == "mage_spear" then
		local bf = rawget(_G, "battlefield")

		if (bf and bf.rosterSymbols and rosterIndex and bf.rosterSymbols[rosterIndex]) == "S" then
			state.spearRosterIndex = rosterIndex
		end

		if state.spearRosterIndex then
			state.step = STEP_MORE_SPIN
			state.stepT = 0
			state.stepElapsed = 0
			state.spinStarted = false
			state.nudgePressed = false
			state.winLayout = layouts

			return true
		end

		return false
	elseif kind == "post_core_archer" then
		state.step = STEP_POST_CORE_ARCHER_WIN
		state.postCoreArcherRosterIndex = rosterIndex
		state.postCoreArcherRef = rosterUnitAt(rosterIndex)
		state.winRosterIndex = rosterIndex
	elseif kind == "post_core_spears" then
		local bf = rawget(_G, "battlefield")

		if (bf and bf.rosterSymbols and rosterIndex and bf.rosterSymbols[rosterIndex]) == "S" then
			state.postCoreSpearCount = (state.postCoreSpearCount or 0) + 1
		end

		state.winLayout = layouts
		state.spinStarted = false

		if (state.postCoreSpearCount or 0) >= 2 then
			state.step = STEP_SLOT_BROKEN
			state.stepT = 0
			state.stepElapsed = 0

			return true
		end

		return false
	elseif kind == "nudge_setup" then
		if state.step == STEP_NUDGE_WIN and state.nudgePressed then
			state.extraWarriorRosterIndex = rosterIndex
			state.winLayout = layouts
			state.winRosterIndex = rosterIndex
			state.spinStarted = false

			return true
		end

		state.step = STEP_NUDGE_WIN
		state.extraWarriorRosterIndex = rosterIndex
	elseif kind == "warrior" then
		state.step = STEP_WARRIOR_WIN
		state.warriorRosterIndex = rosterIndex
	else
		state.step = STEP_ARCHER_WIN
		state.archerRosterIndex = rosterIndex
		state.archerRef = rosterUnitAt(rosterIndex)
	end

	state.stepT = 0
	state.stepElapsed = 0
	state.winLayout = layouts
	state.winRosterIndex = rosterIndex
	state.spinStarted = false

	return true
end

function M.onWaveEnded(ui, wave, reward)
	local waveId = tonumber(wave and wave.waveId) or 0

	if not state.running or state.step ~= STEP_BATTLE_FREE or not wave or not wave.victory then
		return false
	end

	if waveId == 1 then
		state.step = STEP_WAVE_REWARD
	elseif waveId == 2 then
		state.step = STEP_CORE_COUNTER

		local intro = rawget(_G, "scrollIntroAnim")

		if intro then
			intro.spinCountdown = 1
			intro.countdownModalPending = false
			intro.countdownModalTriggered = false
			intro.squashT = love and love.timer and love.timer.getTime and love.timer.getTime() or intro.squashT
		end
	else
		return false
	end

	state.stepT = 0
	state.stepElapsed = 0
	state.waveReward = tonumber(reward) or 0

	if ui then
		ui._shopMode = false
		ui._stoneMode = false
	end

	return true
end

function M.onCoreSelected()
	if not M.isCoreSelectStep() then
		return false
	end

	state.step = STEP_POST_CORE_SLOT
	state.stepT = 0
	state.stepElapsed = 0
	state.spinStarted = false

	return true
end

function M.onNudgePressed(index)
	if not state.running or state.step ~= STEP_NUDGE_ACTION or index ~= 2 then
		return false
	end

	state.step = STEP_NUDGE_WIN
	state.stepT = 0
	state.stepElapsed = 0
	state.nudgePressed = true

	return true
end

function M.onAbsorbButtonPressed()
	if not M.isAbsorbButtonStep() then
		return false
	end

	if state.step == STEP_FREE_ABSORB_BUTTON then
		state.step = STEP_FREE_ABSORB
	else
		state.step = STEP_ABSORB_DRAG
	end

	state.stepT = 0
	state.stepElapsed = 0

	return true
end

function M.onAbsorbModalOpened()
	if not M.isAbsorbDragStep() then
		return false
	end

	state.step = STEP_ABSORB_MODAL
	state.stepT = 1

	return true
end

function M.isAllowedAbsorbVictim(unit)
	if unit == nil then
		return false
	end

	if state.running and state.step == STEP_FREE_ABSORB then
		if isArcherUnit(unit) and hasAnyImprint(unit) then
			return false
		end

		return true
	end

	return unit == rosterUnitAt(state.spearRosterIndex)
end

function M.isAllowedAbsorbPair(dragged, target)
	if not dragged or not target then
		return false
	end

	if state.running and state.step == STEP_FREE_ABSORB then
		return M.isAllowedAbsorbVictim(dragged) and target == findAbsorbTarget()
	end

	return M.isAllowedAbsorbVictim(dragged) and target == rosterUnitAt(state.archerRosterIndex)
end

function M.onAbsorbCompleted(ui, result)
	if state.running and state.step == STEP_FREE_ABSORB then
		return true
	end

	if not state.running or state.step ~= STEP_ABSORB_MODAL and state.step ~= STEP_ABSORB_DRAG then
		return false
	end

	if not result or result.absorber ~= rosterUnitAt(state.archerRosterIndex) then
		return false
	end

	state.step = STEP_IMPRINT_INSPECT
	state.stepT = 0
	state.stepElapsed = 0
	state.imprintInspectT = 0

	local bf = rawget(_G, "battlefield")

	if bf then
		bf.absorbMode = false
	end

	return true
end

function M.isTutorialRosterUnit(unit)
	return unit ~= nil and (unit == rosterUnitAt(state.archerRosterIndex) or unit == rosterUnitAt(state.warriorRosterIndex))
end

function M.isArcherUnit(unit)
	return unit ~= nil and (unit == rosterUnitAt(state.archerRosterIndex) or unit == state.archerRef or unit == rosterUnitAt(state.postCoreArcherRosterIndex) or unit == state.postCoreArcherRef or unit == state.promotedUnitRef)
end

function M.onClassSkillHovered(index)
	if not state.running or state.step ~= STEP_CLASS_SKILL_HOVER then
		return false
	end

	if (tonumber(index) or 0) <= 0 then
		return false
	end

	state.classSkillHovered = state.classSkillHovered or {}
	state.classSkillHovered[index] = true

	if state.classSkillHovered[1] and state.classSkillHovered[2] and state.classSkillCompleteT == nil then
		state.classSkillCompleteT = 0
	end

	return true
end

function M.onRosterDragStarted(unit)
	if not state.running or state.step ~= STEP_POSITION or not M.isTutorialRosterUnit(unit) then
		return false
	end

	state.dragStartRef = unit
	state.dragStartX = unit.x
	state.dragStartY = unit.y

	return true
end

function M.onRosterDropped(unit)
	if not state.running or state.step ~= STEP_POSITION or not unit then
		return false
	end

	local archer = rosterUnitAt(state.archerRosterIndex)
	local warrior = rosterUnitAt(state.warriorRosterIndex)
	local moved = state.dragStartRef == unit and (math.abs((unit.x or 0) - (state.dragStartX or unit.x or 0)) >= 2 or math.abs((unit.y or 0) - (state.dragStartY or unit.y or 0)) >= 2)

	state.dragStartY = nil
	state.dragStartX = nil
	state.dragStartRef = nil

	if moved and unit == archer then
		state.movedArcher = true
	end

	if moved and unit == warrior then
		state.movedWarrior = true
	end

	if state.movedArcher and state.movedWarrior and archer and warrior and (warrior.x or 0) > (archer.x or 0) + 4 then
		state.step = STEP_BATTLE_READY
		state.stepT = 0
		state.stepElapsed = 0

		return true
	end

	return false
end

function M.update(dt, mx, my, ui)
	if ui then
		ui._tutorialShopIntroFocus = state.running == true and state.step == STEP_SHOP_INTRO or nil
		ui._tutorialBattleReturnFocus = state.running == true and state.step == STEP_SHOP_RETURN or nil
		ui._tutorialRunning = state.running == true or nil
	end

	if state.running then
		state.stepT = math.min(1, (state.stepT or 0) + (dt or 0) * 3)
		state.stepElapsed = (state.stepElapsed or 0) + (dt or 0)
		state.boardGrey = isModalOpen(ui) and true or false

		if state.step == STEP_UNIT_HOVER then
			local size = tonumber(ui and ui.battle and ui.battle.allySize32) or 64
			local over = false

			for _, rosterIndex in ipairs({state.archerRosterIndex, state.warriorRosterIndex}) do
				local unit = rosterUnitAt(rosterIndex)

				if unit and unit.x and unit.y and math.abs((mx or -9999) - unit.x) <= size * 0.5 and math.abs((my or -9999) - unit.y) <= size * 0.5 then
					over = true

					break
				end
			end

			if over and not state.unitHoverWasOver then
				state.unitHoverCount = math.min(HOVER_COUNT_TARGET, (state.unitHoverCount or 0) + 1)
			end

			state.unitHoverWasOver = over

			if over then
				state.unitHoverT = math.min(HOVER_TIME_TARGET, (state.unitHoverT or 0) + (dt or 0))
			else
				state.unitHoverT = 0
			end

			if HOVER_COUNT_TARGET <= (state.unitHoverCount or 0) or HOVER_TIME_TARGET <= (state.unitHoverT or 0) then
				state.step = STEP_POSITION
				state.stepT = 0
				state.stepElapsed = 0
			end
		elseif state.step == STEP_MORE_SPINNING then
			local slotMod = rawget(_G, "slot")

			if not state.nudgePressed and slotMod and slotMod.spin and not slotMod.spin.active and slotMod.result and slotMod.result.checked and not slotMod.result.won and (not slotMod.result.winSeq or not slotMod.result.winSeq.active) then
				state.step = STEP_NUDGE_ACTION
				state.stepT = 0
				state.stepElapsed = 0
				state.spinStarted = false
			end
		elseif state.step == STEP_CORE_SPINNING then
			if ui and ui._coreSelect and ui._coreSelect.active then
				state.step = STEP_CORE_SELECT
				state.stepT = 0
				state.stepElapsed = 0
				state.spinStarted = false
				state.coreSelectTipReady = false
			end
		elseif state.step == STEP_POST_CORE_SPINNING then
			local slotMod = rawget(_G, "slot")

			if slotMod and slotMod.spin and not slotMod.spin.active and slotMod.result and slotMod.result.checked and (not slotMod.result.winSeq or not slotMod.result.winSeq.active) then
				state.step = STEP_POST_CORE_ARCHER_WIN
				state.stepT = 0
				state.stepElapsed = 0
				state.spinStarted = false
			end
		elseif state.step == STEP_POST_CORE_SECOND_SPINNING then
			local slotMod = rawget(_G, "slot")

			if slotMod and slotMod.spin and not slotMod.spin.active and slotMod.result and slotMod.result.checked and (not slotMod.result.winSeq or not slotMod.result.winSeq.active) then
				state.step = STEP_SLOT_BROKEN
				state.stepT = 0
				state.stepElapsed = 0
				state.spinStarted = false
			end
		elseif state.step == STEP_FREE_ABSORB then
			local bf = rawget(_G, "battlefield")

			if bf and bf.classSelect and bf.classSelect.ru and bf.classSelect.ru.sym == "A" then
				state.promotedUnitRef = bf.classSelect.ru
				state.step = STEP_CLASS_PROMOTION
				state.stepT = 0
				state.stepElapsed = 0
				state.classSkillHovered = {}
			end
		elseif state.step == STEP_CLASS_SKILL_HOVER then
			local bf = rawget(_G, "battlefield")

			if bf and bf.classSelect and bf.classSelect._hoveredSkill and bf.classSelect._hoveredSkill.cardIndex then
				M.onClassSkillHovered(bf.classSelect._hoveredSkill.cardIndex)
			end

			if state.classSkillCompleteT ~= nil then
				state.classSkillCompleteT = state.classSkillCompleteT + math.max(0, dt or 0)

				if state.classSkillCompleteT >= 0.7 then
					state.step = STEP_CLASS_CHOOSE
					state.stepT = 0
					state.stepElapsed = 0
					state.classSkillCompleteT = nil
				end
			end
		elseif state.step == STEP_CLASS_CHOOSE then
			local bf = rawget(_G, "battlefield")

			if not bf or not bf.classSelect then
				local promoted = state.promotedUnitRef or state.postCoreArcherRef or rosterUnitAt(state.postCoreArcherRosterIndex)

				state.promotedName = language.translateUnitName(tostring(promoted and (promoted.subclassName or promoted.subclass or promoted.subclassKey or promoted.name) or tutorialText("unit_archer")), _G.currentGameLang or "ko")

				if bf then
					bf.absorbMode = false
				end

				local firemanSetAnim = rawget(_G, "firemanSetAnim")

				if firemanSetAnim then
					pcall(firemanSetAnim, "off")
				end

				state.step = STEP_PROMOTED_ARCHER
				state.stepT = 0
				state.stepElapsed = 0
			end
		elseif state.step == STEP_ABSORB_DRAG then
			local bf = rawget(_G, "battlefield")

			if bf and bf.imprintModal and bf.imprintModal.active then
				M.onAbsorbModalOpened()
			end
		elseif state.step == STEP_IMPRINT_INSPECT then
			local archer = rosterUnitAt(state.archerRosterIndex)

			if ui and ui.tooltip and ui.tooltip.locked and ui.tooltip.target and ui.tooltip.target.ref == archer then
				state.imprintInspectT = (state.imprintInspectT or 0) + (dt or 0)
			else
				state.imprintInspectT = 0
			end

			if (state.imprintInspectT or 0) >= 3 then
				state.step = STEP_TRAIT_INSPECT
				state.stepT = 0
				state.stepElapsed = 0
				state.traitHoverT = 0
			end
		elseif state.step == STEP_TRAIT_INSPECT then
			local imprint = package.loaded["src.ui.imprint"]
			local hovered = imprint and imprint._hoveredRandomOption

			if not (hovered and hovered.anchor and hovered.anchor.source == "imprint") then
				state.traitHoverT = math.max(0, (state.traitHoverT or 0) - (dt or 0) * 0.5)
			else
				state.traitHoverT = (state.traitHoverT or 0) + (dt or 0)
			end

			if TRAIT_HOVER_TARGET <= (state.traitHoverT or 0) then
				state.step = STEP_FINAL_READY
				state.stepT = 0
				state.stepElapsed = 0
			end
		end

		return
	end

	if not state.active then
		return
	end

	state.t = math.min(1, (state.t or 0) + (dt or 0) * 3.2)
	state.skipLockElapsed = math.min(SKIP_LOCK_SECONDS, (state.skipLockElapsed or 0) + math.max(0, dt or 0))
	state.buttons = welcomeLayout(ui)

	local layouts = state.buttons

	if hitTestButtonPixel(mx or -9999, my or -9999, layouts.start, layouts.buttonScale, layouts.buttonExtraSrc) then
		state.hovered = "start"
	elseif canSkip() and hitTestButtonPixel(mx or -9999, my or -9999, layouts.skip, layouts.buttonScale, layouts.buttonExtraSrc) then
		state.hovered = "skip"
	else
		state.hovered = nil
	end

	state.hoverStart = (state.hoverStart or 0) + ((state.hovered == "start" and 1 or 0) - (state.hoverStart or 0)) * 0.25
	state.hoverSkip = (state.hoverSkip or 0) + ((state.hovered == "skip" and 1 or 0) - (state.hoverSkip or 0)) * 0.25
end

function M.mousepressed(mx, my, button, ui)
	if not state.active then
		return nil
	end

	if button ~= 1 then
		return "blocked"
	end

	if (state.t or 0) < 0.82 then
		return "blocked"
	end

	local layouts = state.buttons or welcomeLayout(ui)
	local skipRect = buttonRect(layouts, "skip", ui)

	if hitTestButtonPixel(mx, my, buttonRect(layouts, "start", ui), layouts.buttonScale, layouts.buttonExtraSrc) then
		return onWelcomeChoice("start")
	end

	if canSkip() and hitTestButtonPixel(mx, my, skipRect, layouts.buttonScale, layouts.buttonExtraSrc) then
		return onWelcomeChoice("skip")
	end

	return "blocked"
end

function M.padTargets(ui)
	local targets = {}

	if not state.active then
		return targets
	end

	local layouts = state.buttons or welcomeLayout(ui)
	local startRect = buttonRect(layouts, "start", ui)

	if startRect then
		targets[#targets + 1] = {
			group = "tutorial",
			id = "start",
			order = 1,
			default = true,
			x = startRect.x,
			y = startRect.y,
			w = startRect.w,
			h = startRect.h
		}
	end

	local skipRect = buttonRect(layouts, "skip", ui)

	if canSkip() and skipRect then
		targets[#targets + 1] = {
			group = "tutorial",
			id = "skip",
			order = 2,
			x = skipRect.x,
			y = skipRect.y,
			w = skipRect.w,
			h = skipRect.h
		}
	end

	return targets
end

function M.keypressed(key)
	if not state.active then
		return nil
	end

	if (state.t or 0) < 0.82 then
		return "blocked"
	end

	if key == "return" or key == "kpenter" or key == "space" then
		return onWelcomeChoice("start")
	end

	return "blocked"
end

function M.hitTestBattleReady(ui, layouts, mx, my)
	if not M.isBattleReadyStep() then
		return false
	end

	local layout = battleReadyIconLayout(ui, layouts)

	if not layout then
		return false
	end

	local pad = 5

	return mx >= layout.x - pad and mx <= layout.x + layout.w + pad and my >= layout.y - pad and my <= layout.y + layout.h + pad
end

function M.onBattleStarted(ui)
	if not M.isBattleReadyStep() then
		return false
	end

	state.step = STEP_BATTLE_FREE
	state.stepT = 0
	state.stepElapsed = 0

	local slotMod = rawget(_G, "slot")

	if slotMod then
		slotMod._tutorialSpin = false
		slotMod.stopTimes = nil

		if slotMod._coreSpinMods then
			slotMod._coreSpinMods.forceCells = nil
		end
	end

	if ui then
		ui._tutorialBlockNonSlot = false
		ui._tutorialAllowReadyIcon = false
		ui._tutorialAllowUnitInteraction = false
		ui._tutorialCursorX = nil
		ui._tutorialCursorY = nil
	end

	return true
end

function M.hitTestBattlefieldReturn(ui, layouts, mx, my)
	if not M.isShopReturnStep() then
		return false
	end

	local pad = 7
	local rect = battlefieldReturnRect(ui, layouts)

	return rect and mx >= rect.x - pad and mx <= rect.x + rect.w + pad and my >= rect.y - pad and my <= rect.y + rect.h + pad or false
end

function M.hitTestShopIntro(ui, layouts, mx, my)
	if not M.isShopIntroStep() then
		return false
	end

	local rect = shopSectionRect(ui, layouts)

	if not rect then
		return false
	end

	local pad = 8

	return mx >= rect.x - pad and mx <= rect.x + rect.w + pad and my >= rect.y - pad and my <= rect.y + rect.h + pad
end

function M.draw(ui, layouts)
	if ui then
		ui._tutorialShopIntroFocus = state.running == true and state.step == STEP_SHOP_INTRO or nil
		ui._tutorialBattleReturnFocus = state.running == true and state.step == STEP_SHOP_RETURN or nil
	end

	if state.running and state.step ~= STEP_BATTLE_FREE and STEP_SLOT <= state.step and state.step <= STEP_TUTORIAL_COMPLETE then
		drawTip(ui, layouts)

		return
	end

	if not state.active then
		return
	end

	ensureFont()

	local drawFont = (ui and ui.classCard and ui.classCard.font) or (ui and ui.fontClassCard) or font or love.graphics.getFont()

	if drawFont and drawFont.setFilter then
		drawFont:setFilter("nearest", "nearest")
	end

	local welcome = welcomeLayout(ui)

	state.buttons = welcome

	local panel = welcome.panel
	local t01 = clamp01(state.t or 0)
	local fade = easeOutCubic(t01)
	local alpha = smoothstep((t01 - 0.18) / 0.82)
	local zoom = 0.96 + 0.04 * fade + math.sin(math.min(1, t01) * math.pi) * 0.012
	local cx = panel.x + panel.w * 0.5
	local cy = panel.y + panel.h * 0.5
	local tutorialCfg = ui and ui.tutorial or {}
	local contentX = cx + (tonumber(tutorialCfg.contentOffsetX) or 0)
	local contentOffY = tonumber(tutorialCfg.contentOffsetY) or 25
	local palette = {
		body = {0.22745098039215686, 0.19607843137254902, 0.25098039215686274, alpha},
		brand = {0.4549019607843137, 0.2627450980392157, 0.4627450980392157, alpha},
		keyword = {0.4, 0.3254901960784314, 0.5725490196078431, alpha},
		prompt = {0.21568627450980393, 0.4627450980392157, 0.27450980392156865, alpha},
		buttonText = {0.18823529411764706, 0.1607843137254902, 0.21176470588235294, alpha},
		buttonOutline = {0.43529411764705883, 0.26666666666666666, 0.2980392156862745, alpha},
		startButtonOutline = {0.28627450980392155, 0.49411764705882355, 0.3058823529411765, alpha}
	}
	local bodyColor = palette.body

	love.graphics.setColor(0, 0, 0, 0.65 * fade)
	love.graphics.rectangle("fill", 0, 0, welcome.W, welcome.H)
	love.graphics.push()
	love.graphics.translate(cx, cy + math.floor((1 - fade) * 10 + 0.5))
	love.graphics.scale(zoom, zoom)
	love.graphics.translate(-cx, -cy)

	local windowImg = getWindowImage()

	if windowImg then
		love.graphics.setColor(1, 1, 1, fade)
		drawTiledWindow(windowImg, panel.x, panel.y, panel.scale, welcome.windowExtraRows)
	end

	local titleImg = getTitleImage()

	if titleImg then
		local titleCfg = tutorialCfg.titleImage or {}
		local titleScale = tonumber(titleCfg.scale) or 1
		local titleX = math.floor(contentX + (tonumber(titleCfg.offsetX) or 0) - titleImg:getWidth() * titleScale * 0.5 + 0.5)
		local titleY = math.floor(panel.y + (tonumber(titleCfg.offsetY) or 10) + 0.5)

		love.graphics.setColor(1, 1, 1, alpha)
		love.graphics.draw(titleImg, titleX, titleY, 0, titleScale, titleScale)
	end

	local bodyLines = tutorialCfg.bodyLines or {}

	local function lineOffset(lineIndex, defaultY)
		local line = bodyLines[lineIndex] or {}

		return tonumber(line.offsetX) or 0, tonumber(line.offsetY) or defaultY
	end

	local ox1, oy1 = lineOffset(1, 37)

	drawPartsCentered(drawFont, welcomeLineParts(1, palette), contentX + ox1, panel.y + contentOffY + oy1, bodyColor)

	local ox2, oy2 = lineOffset(2, 61)
	local ox3, oy3 = lineOffset(3, 77)
	local lineK = 0

	for lineIndex = 2, 3 do
		local lineOX = lineOffset(lineIndex, 0)

		for _, wrappedLine in ipairs(wrapParts(drawFont, welcomeLineParts(lineIndex, palette), WRAP_WIDTH)) do
			drawPartsCentered(drawFont, wrappedLine, contentX + lineOX, panel.y + contentOffY + oy2 + (oy3 - oy2) * lineK, bodyColor)

			lineK = lineK + 1
		end
	end

	local startPrompt = tutorialCfg.startPrompt or {}

	drawCenteredText(drawFont, tutorialText("welcome_question"), contentX + (tonumber(startPrompt.offsetX) or 0), panel.y + contentOffY + (tonumber(startPrompt.offsetY) or 121) + (welcome.windowExtraRows or 0) * panel.scale, palette.prompt)
	love.graphics.setFont(drawFont)

	local startText = tutorialText("start")
	local skipText = tutorialText("skip")
	local btnImg = getCoreButtonImage()

	if btnImg then
		local btnCfg = ui and ui.coreSelect and ui.coreSelect.buttons or {}
		local welcomeSkip = tutorialCfg.welcomeSkip or {}
		local canSkipNow = canSkip()
		local labelAlpha = canSkipNow and 1 or tonumber(welcomeSkip.lockedLabelAlpha) or 0.85
		local liftPx = btnCfg.hover and btnCfg.hover.liftPx or 4
		local startBtnY = welcome.start.y - math.floor(liftPx * (state.hoverStart or 0) + 0.5)
		local skipBtnY = welcome.skip.y - math.floor(liftPx * (state.hoverSkip or 0) + 0.5)
		local coreButton = require("src.ui.widgets").core_button

		love.graphics.setColor(1, 1, 1, alpha)
		coreButton.draw(btnImg, welcome.start.x, startBtnY, welcome.buttonScale, welcome.buttonExtraSrc)
		love.graphics.setColor(1, 1, 1, alpha * (canSkipNow and 1 or (tonumber(welcomeSkip.lockedAlpha) or 0.35)))
		coreButton.draw(btnImg, welcome.skip.x, skipBtnY, welcome.buttonScale, welcome.buttonExtraSrc)

		local shader = getOutlineShader()

		if shader then
			shader:send("texelStep", {
				1 / (btnImg:getWidth() * welcome.buttonScale),
				1 / (btnImg:getHeight() * welcome.buttonScale)
			})
			shader:send("outlineColor", palette.buttonOutline)
			shader:send("threshold", 0.01)
			shader:send("radiusPx", btnCfg.hover and btnCfg.hover.outlineRadiusPx or 2)

			if (state.hoverStart or 0) > 0.01 then
				shader:send("outlineColor", palette.startButtonOutline)
				love.graphics.setShader(shader)
				coreButton.draw(btnImg, welcome.start.x, startBtnY, welcome.buttonScale, welcome.buttonExtraSrc)
				love.graphics.setShader()
			end

			if canSkipNow and (state.hoverSkip or 0) > 0.01 then
				shader:send("outlineColor", palette.buttonOutline)
				love.graphics.setShader(shader)
				coreButton.draw(btnImg, welcome.skip.x, skipBtnY, welcome.buttonScale, welcome.buttonExtraSrc)
				love.graphics.setShader()
			end
		end

		local labelScale = btnCfg.labelScale or 1
		local labelDY = btnCfg.labelYOffsetPx or -2

		local function drawButtonLabel(text, rect, baseY, alphaMul)
			local px = math.floor(rect.x + (rect.w - drawFont:getWidth(text) * labelScale) * 0.5 + 0.5)
			local py = math.floor(baseY + (rect.h - drawFont:getHeight() * labelScale) * 0.5 + labelDY + 0.5)

			love.graphics.setColor(palette.buttonText[1], palette.buttonText[2], palette.buttonText[3], (palette.buttonText[4] or 1) * (alphaMul or 1))
			love.graphics.print(text, px, py, 0, labelScale, labelScale)
		end

		drawButtonLabel(startText, welcome.start, startBtnY)
		drawButtonLabel(skipText, welcome.skip, skipBtnY, labelAlpha)

		if not canSkipNow then
			local countdownText = string.format(tutorialText("skip_countdown_fmt"), math.max(1, math.ceil(SKIP_LOCK_SECONDS - (state.skipLockElapsed or 0))))
			local counterFont = (ui and ui.restartConfirm and ui.restartConfirm.font) or (ui and ui.coreMessage and ui.coreMessage.font) or (ui and ui.font) or font or drawFont

			if counterFont and counterFont.setFilter then
				counterFont:setFilter("nearest", "nearest")
			end

			love.graphics.setFont(counterFont)

			local counterScale = tonumber(welcomeSkip.counterScale) or 1
			local counterColor = welcomeSkip.counterColor or {0.9254901960784314, 0.8980392156862745, 0.8549019607843137, 1}
			local counterX = math.floor(welcome.skip.x + (welcome.skip.w - counterFont:getWidth(countdownText) * counterScale) * 0.5 + 0.5)
			local counterY = math.floor(skipBtnY + welcome.skip.h + (tonumber(welcomeSkip.counterGapY) or 2) + 0.5)

			love.graphics.setColor(counterColor[1] or 1, counterColor[2] or 1, counterColor[3] or 1, alpha * (tonumber(welcomeSkip.counterAlpha) or 1))
			love.graphics.print(countdownText, counterX, counterY, 0, counterScale, counterScale)
			love.graphics.setFont(drawFont)
		end
	end

	love.graphics.pop()
	love.graphics.setColor(1, 1, 1, 1)
end

return M
