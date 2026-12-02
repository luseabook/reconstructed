-- src/ui/widgets.lua
-- Reconstructed from stripped LuaJIT 2.1 bytecode (Slotbound mobile port).
-- Shared UI widgets: soft shadows, progress bars, impact counters, floating
-- damage/gold popups (pre-rendered into a texture atlas), sprite anchoring
-- helpers, faction badges, smooth scrolling, rich text, buttons and ink text.
-- All string/number constants, field names and export names are preserved
-- verbatim from the bytecode; control flow follows the disassembly.

if jit then
	jit.off(true, true)
end

local shadowCache = {}

local function clamp01(x)
	if x < 0 then
		return 0
	end
	if x > 1 then
		return 1
	end
	return x
end

local function makeShadowImage(w, h, power)
	local imgData = love.image.newImageData(w, h)
	local cx = (w - 1) * 0.5
	local cy = (h - 1) * 0.62
	local rx = math.max(1, (w - 2) * 0.5)
	local ry = math.max(1, (h - 2) * 0.5)
	power = power or 2
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local dx = (x - cx) / rx
			local dy = (y - cy) / ry
			local d = math.pow(math.abs(dx), power) + math.pow(math.abs(dy), power)
			local alpha = 0
			if y < h - 1 and d <= 1 then
				alpha = 0.36
			end
			imgData:setPixel(x, y, 0, 0, 0, alpha)
		end
	end
	local img = love.graphics.newImage(imgData)
	img:setFilter("nearest", "nearest")
	return img
end

local function shadowKey(w, h, p)
	return tostring(w) .. "x" .. tostring(h) .. "p" .. tostring(p or 2)
end

local shadow = {}

function shadow.get(w, h, p)
	w = math.max(1, math.floor(w or 1))
	h = math.max(1, math.floor(h or 1))
	local key = shadowKey(w, h, p)
	if not shadowCache[key] then
		shadowCache[key] = makeShadowImage(w, h, p)
	end
	return shadowCache[key], w, h
end

function shadow.draw(x, y, w, h, scale, alpha, color, power)
	if not scale or scale <= 0 then
		return
	end
	local img, iw, ih = shadow.get(w, h, power)
	if not img then
		return
	end
	alpha = clamp01(alpha or 1)
	local prevBlend, prevAlphaMode = love.graphics.getBlendMode()
	love.graphics.setBlendMode("alpha")
	local r, g, b = 1, 1, 1
	if color and type(color) == "table" then
		r = color[1] or 1
		g = color[2] or 1
		b = color[3] or 1
	end
	love.graphics.setColor(r, g, b, alpha)
	love.graphics.draw(img, math.floor(x + 0.5), math.floor(y + 0.5), 0, scale, scale, iw / 2, ih)
	love.graphics.setColor(1, 1, 1, 1)
	if prevBlend then
		love.graphics.setBlendMode(prevBlend, prevAlphaMode)
	end
end

local progressBar = {}

local function clampProgress(value)
	value = tonumber(value) or 0
	if value < 0 then
		return 0
	end
	if value > 1 then
		return 1
	end
	return value
end

function progressBar.drawTrack(bar)
	bar = bar or {}
	local g = love.graphics
	local bg = bar.bgColor or { 0.05, 0.05, 0.05, 0.85 }
	local alphaMul = tonumber(bar.alphaMul) or 1
	g.setColor(bg[1] or 0, bg[2] or 0, bg[3] or 0, (bg[4] or 1) * alphaMul)
	g.rectangle("fill", bar.x or 0, bar.y or 0, math.max(0, tonumber(bar.w) or 0), math.max(0, tonumber(bar.h) or 0))
end

function progressBar.drawFill(bar)
	bar = bar or {}
	local g = love.graphics
	local x = tonumber(bar.x) or 0
	local y = tonumber(bar.y) or 0
	local w = math.max(0, tonumber(bar.w) or 0)
	local h = math.max(0, tonumber(bar.h) or 0)
	local fillW = w * clampProgress(bar.progress)
	if fillW <= 0 or h <= 0 then
		return 0
	end
	local fill = bar.fillColor or { 0.2, 0.8, 0.4, 0.95 }
	local alphaMul = tonumber(bar.alphaMul) or 1
	g.setColor(fill[1] or 1, fill[2] or 1, fill[3] or 1, (fill[4] or 1) * alphaMul)
	g.rectangle("fill", x, y, fillW, h)
	if bar.bloom == false then
		return fillW
	end
	local bloom = bar.bloom
	if type(bloom) == "table" and bloom.enabled == false then
		return fillW
	end
	local bloomProgress = bar.bloomProgress
	if bloomProgress == nil then
		bloomProgress = clampProgress(bar.progress)
	end
	local bloomWidth = w * clampProgress(bloomProgress)
	if bloomWidth <= 0 then
		return fillW
	end
	bloom = bloom or {}
	local bloomColor = bloom.color or bar.previewColor or fill
	local bloomAlpha = tonumber(bloom.alpha) or 0.16
	local pulseAmp = tonumber(bloom.pulseAmp) or 0
	local pulseHz = tonumber(bloom.pulseHz) or 0
	local expand = tonumber(bloom.expand) or 6
	local layers = math.max(1, math.floor(tonumber(bloom.layers) or 12))
	local softness = tonumber(bloom.softness) or 2.4
	local pulse = 1
	if pulseAmp > 0 and pulseHz > 0 then
		pulse = 0.5 + 0.5 * math.sin(love.timer.getTime() * math.pi * 2 * pulseHz)
	end
	local strength = (bloomAlpha + pulseAmp * pulse) * alphaMul
	local prevBlend, prevAlphaMode = g.getBlendMode()
	g.setBlendMode("add", "alphamultiply")
	local expandScaled = expand * (tonumber(bar.scale) or 1)
	local cr = bloomColor[1] or 1
	local cg = bloomColor[2] or 1
	local cb = bloomColor[3] or 1
	local ca = bloomColor[4] or 1
	for i = 1, layers do
		local t = (i - 0.5) / layers
		local grow = expandScaled * t ^ 1.05
		local layerAlpha = strength * math.exp(-t * softness) * 0.7
		g.setColor(cr, cg, cb, ca * layerAlpha)
		local radius = math.max(2, h * 0.6 + grow)
		g.rectangle("fill", x - grow, y - grow, bloomWidth + grow * 2, h + grow * 2, radius, radius)
	end
	g.setBlendMode(prevBlend or "alpha", prevAlphaMode or "alphamultiply")
	return fillW
end

function progressBar.drawGrid(bar)
	bar = bar or {}
	local g = love.graphics
	local steps = math.max(1, math.floor(tonumber(bar.steps) or 1))
	if steps <= 1 then
		return
	end
	local x = tonumber(bar.x) or 0
	local y = tonumber(bar.y) or 0
	local w = math.max(0, tonumber(bar.w) or 0)
	local h = math.max(0, tonumber(bar.h) or 0)
	local grid = bar.gridColor or { 0, 0, 0, 0.15 }
	local tint = bar.cellTintColor
	local alphaMul = tonumber(bar.alphaMul) or 1
	if tint then
		g.setColor(tint[1] or 0, tint[2] or 0, tint[3] or 0, (tint[4] or 1) * alphaMul)
		for i = 2, steps, 2 do
			local x0 = math.floor(x + w / steps * (i - 1))
			local x1 = math.floor(x + w / steps * i)
			g.rectangle("fill", x0, y, math.max(0, x1 - x0), h)
		end
	end
	g.setColor(grid[1] or 0, grid[2] or 0, grid[3] or 0, (grid[4] or 1) * alphaMul)
	for i = 1, steps - 1 do
		local gx = math.floor(x + w / steps * i)
		g.rectangle("fill", gx, y, 1, h)
	end
end

function progressBar.draw(bar)
	progressBar.drawTrack(bar)
	local fillW = progressBar.drawFill(bar)
	progressBar.drawGrid(bar)
	return fillW
end

local counterCache = setmetatable({}, { __mode = "k" })

local function impactNow()
	return love.timer and love.timer.getTime and love.timer.getTime() or 0
end

local function playHoverSound(state, ctx)
	local t = impactNow()
	if t - (state.lastSoundT or -10) < 0.035 then
		return
	end
	local assets = rawget(_G, "loadedAssets")
	local source = assets and assets.audio and assets.audio.buttonHover
	if not source or not source.clone then
		return
	end
	if not state.sounds then
		state.sounds = {}
	end
	local sounds = state.sounds
	local free = nil
	for _, snd in ipairs(sounds) do
		if snd and snd.isPlaying and not snd:isPlaying() then
			free = snd
			break
		end
	end
	if not free and #sounds < 4 then
		free = source:clone()
		sounds[#sounds + 1] = free
	end
	if not free then
		return
	end
	local volume = ctx and ctx.menuSettings and ctx.menuSettings.sfxVolume or 1
	if free.setVolume then
		free:setVolume(volume * 0.28)
	end
	if free.setPitch then
		free:setPitch(1.15 + 0.03 * ((state.serial or 0) % 2))
	end
	free:play()
	state.lastSoundT = t
end

local countImpact = {}

function countImpact.track(state, value, ctx)
	if not state then
		return
	end
	local v = math.floor((tonumber(value) or 0) + 0.5)
	if state.value == nil then
		state.value = v
		return
	end
	if v == state.value then
		return
	end
	local delta = v - state.value
	state.value = v
	local t = impactNow()
	state.impactT = t
	state.serial = (state.serial or 0) + 1
	if delta < 0 then
		state.damageT = t
		state.damageSerial = state.serial
	end
	playHoverSound(state, ctx)
end

function countImpact.getPunch(state)
	if not state then
		return 1, 1, 0
	end
	local t = impactNow() - (state.impactT or -10)
	local punch = 0
	if t >= 0 and t < 0.09 then
		punch = math.exp(-32 * t)
	end
	local dir = ((state.serial or 0) % 2 == 0) and -1 or 1
	return 1 + 0.18 * punch, 1 - 0.09 * punch, dir * 1.5 * punch
end

function countImpact.getDamageSlice(state)
	if not state then
		return 0, 0
	end
	local t = impactNow() - (state.damageT or -10)
	if t < 0 or t >= 0.28 then
		return 0, 0
	end
	local u = t / 0.28
	local v
	if u < 0.18 then
		v = u / 0.18
	else
		v = 1 - (u - 0.18) / 0.82
	end
	local dir = ((state.damageSerial or 0) % 2 == 0) and -1 or 1
	return math.max(0, math.min(1, v)), dir
end

function countImpact.drawCounter(key, value, font, x, y, scale, color)
	local entry = counterCache[key]
	local t = impactNow()
	if not entry then
		entry = { value = value }
		counterCache[key] = entry
	end
	if entry.value ~= value then
		entry.previous = entry.displayed or entry.value
		entry.started = t
		entry.value = value
	end
	if value == nil then
		entry.displayed = nil
		entry.started = nil
		entry.previous = nil
		return
	end
	local frac = math.max(0, math.min(1, (t - (entry.started or t - 1)) / 0.62))
	local p = 1 - (1 - frac) ^ 3
	local scaleMul, xOff, yOff, white = 1, 0, 0, 0
	if entry.previous ~= nil then
		if frac < 0.16 then
			local u = frac / 0.16
			scaleMul = 0.72 + 0.73 * u
			yOff = -3 * (1 - u)
			white = u
		elseif frac < 0.3 then
			local u = (frac - 0.16) / 0.14
			scaleMul = 1.45 - 0.57 * u
			xOff = math.floor(math.sin(u * math.pi * 5) * 1.5 * (1 - u) + 0.5)
			white = 1 - u
		elseif frac < 0.46 then
			scaleMul = 0.88 + 0.2 * ((frac - 0.3) / 0.16)
		else
			scaleMul = 1.08 - 0.08 * ((frac - 0.46) / 0.54)
		end
	end
	local from = entry.previous or value
	entry.displayed = math.max(0, math.floor(from + (value - from) * p + 0.5))
	local text = tostring(entry.displayed)
	local g = love.graphics
	g.push("all")
	g.setShader()
	g.setFont(font)
	g.translate(x + xOff, y + yOff)
	local s = scale * scaleMul
	g.scale(s, s)
	g.setColor(color[1] + (1 - color[1]) * white, color[2] + (1 - color[2]) * white, color[3] + (1 - color[3]) * white, color[4] or 1)
	g.print(text, -font:getWidth(text) * 0.5, -font:getHeight() * 0.5)
	g.pop()
	if frac >= 1 then
		entry.started = nil
		entry.previous = nil
	end
end


local fontResolver = require("src.data.font_resolver")

local POPUP_W = 640
local POPUP_H = 360
local POPUP_PAD = 3
local POPUP_GAP = 2
local popupCanvas = nil
local popupPrepared = false
local popupQuad = nil
local popupEntries = {}
local popupCache = {}
local popupCount = 0
local popupTint = { 1, 1, 1, 1 }

local popupText = {}

local function clearPopupCache()
	for k in pairs(popupCache) do
		popupCache[k] = nil
	end
end

local function trimPopupEntries(from)
	for i = from, #popupEntries do
		local e = popupEntries[i]
		e.key = nil
		e.text = nil
		e.font = nil
		e.ready = false
	end
end

local function releasePopupAtlas()
	if popupCanvas and popupCanvas ~= false and popupCanvas.release then
		pcall(popupCanvas.release, popupCanvas)
	end
	if popupQuad and popupQuad ~= false and popupQuad.release then
		pcall(popupQuad.release, popupQuad)
	end
	popupCanvas = false
	popupPrepared = false
	popupQuad = false
	clearPopupCache()
end

local function ensurePopupCanvas()
	if popupCanvas ~= nil then
		return popupCanvas or nil
	end
	local ok, cv = pcall(love.graphics.newCanvas, POPUP_W, POPUP_H, { format = "rgba8", dpiscale = 1, msaa = 0 })
	if not ok or not cv then
		popupCanvas = false
		popupQuad = false
		return nil
	end
	cv:setFilter("nearest", "nearest")
	local ok2, q = pcall(love.graphics.newQuad, 0, 0, 1, 1, POPUP_W, POPUP_H)
	if not ok2 or not q then
		pcall(cv.release, cv)
		popupCanvas = false
		popupQuad = false
		return nil
	end
	popupCanvas = cv
	popupPrepared = false
	popupQuad = q
	return popupCanvas
end

local function popupFontFor(unit)
	if not unit then
		return nil
	end
	if unit.combatNumberFont then
		return unit.combatNumberFont
	end
	local path = fontResolver.resolve("src/data/font/Galmuri9W.fnt")
	if unit.fontInfo and unit.fontInfo.path == path then
		return unit.font
	end
	return nil
end

local function queuePopup(key, text, font, scale, r, g, b, outline)
	if not key or not text or not font or popupCache[key] ~= nil then
		return
	end
	popupCount = popupCount + 1
	if not popupEntries[popupCount] then
		popupEntries[popupCount] = {}
	end
	local e = popupEntries[popupCount]
	e.key = key
	e.text = tostring(text)
	e.font = font
	e.scale = tonumber(scale) or 1
	e.fillR = r or 1
	e.fillG = g or 1
	e.fillB = b or 1
	e.outline = math.max(0, math.min(1, tonumber(outline) or 0))
	e.ready = false
	popupCache[key] = false
end

local function queueAmounts(list, font, scale, posR, posG, posB, negR, negG, negB)
	if list then
		for i = #list, 1, -1 do
			local item = list[i]
			local amt = item.amt or 0
			local positive = amt >= 0
			local text = (positive and "+" or "-") .. tostring(math.abs(amt))
			if not positive then
				queuePopup(item, text, font, scale, negR, negG, negB, 0)
			else
				queuePopup(item, text, font, scale, posR, posG, posB, 0)
			end
		end
	end
end

local function queueDamagePopups(units, font)
	if not units then
		return
	end
	for _, unit in ipairs(units) do
		local popups = unit and unit.damagePopups
		if popups then
			for i = #popups, 1, -1 do
				local p = popups[i]
				local life = math.min(1, (tonumber(p.t) or 0) / math.max(0.0001, tonumber(p.dur) or 0.0001))
				local eased = math.min(1, life / 0.24)
				local scale = 0.36 + 0.64 * (eased * eased * (3 - 2 * eased))
				local big = p.skillBig == true
				local text
				if big then
					text = tostring(math.abs(p.amt)) .. "!"
				else
					text = tostring(math.abs(p.amt))
				end
				local r, g, b
				if p.kind == "heal" then
					r, g, b = 0.3, 1, 0.48
				elseif p.kind == "enemySkill" then
					r, g, b = 1, 0.26, 0.14
				elseif big then
					r, g, b = 1, 0.86, 0.25
				elseif unit.side == "enemy" then
					r, g, b = 0.86, 0.86, 0.86
				else
					r, g, b = 1, 0.6, 0.2
				end
				local span = big and 0.19 or 0.15
				local w = math.max(0, math.min(1, (tonumber(p.t) or 0) / span))
				local thresh = big and 0.38 or 0.33
				local whiten
				if w < thresh then
					whiten = 1
				else
					local u = (w - thresh) / math.max(0.001, 1 - thresh)
					whiten = 1 - u * u
				end
				whiten = math.max(0, math.min(1, whiten))
				queuePopup(p, text, font, scale, r + (1 - r) * whiten, g + (1 - g) * whiten, b + (1 - b) * whiten, whiten)
			end
		end
	end
end

local function queueUnitPopups(unit, bf)
	local font = popupFontFor(unit)
	if not font then
		return
	end
	local goldDisplay = unit.goldDisplay or {}
	if goldDisplay.enabled then
		local s = goldDisplay.scale or 1
		if goldDisplay.integerScale then
			s = math.max(1, math.floor(s + 0.5))
		end
		queueAmounts(unit._goldPopups, font, s, 0.6274509803921569, 0.9019607843137255, 0.6274509803921569, 1, 0.42, 0.37)
	end
	local jungsuDisplay = unit.jungsuDisplay or {}
	if jungsuDisplay.enabled then
		local s = jungsuDisplay.scale or 1
		if jungsuDisplay.integerScale then
			s = math.max(1, math.floor(s + 0.5))
		end
		local color = unit.heartNumber and unit.heartNumber.color or { 1, 0.5215686274509804, 0.5215686274509804, 1 }
		queueAmounts(unit._jungsuPopups, font, s, 0.6274509803921569, 0.9019607843137255, 0.6274509803921569, color[1] or 1, color[2] or 0.52, color[3] or 0.52)
	end
	if bf and bf.baseHP ~= nil then
		local heartNumber = unit.heartNumber or {}
		queueAmounts(unit._hpPopups, font, heartNumber.popupScale or 1, 0.6274509803921569, 0.9019607843137255, 0.6274509803921569, 1, 0.42, 0.37)
	end
	queueDamagePopups(bf and bf.allies, font)
	queueDamagePopups(bf and bf.enemies, font)
end

local function packPopupEntries()
	local cursorX = POPUP_PAD
	local cursorY = POPUP_PAD
	local rowH = 0
	for i = 1, popupCount do
		local e = popupEntries[i]
		local w = math.max(1, math.ceil(e.font:getWidth(e.text) * e.scale)) + POPUP_GAP * 2
		local h = math.max(1, math.ceil(e.font:getHeight() * e.scale)) + POPUP_GAP * 2
		if cursorX + w > POPUP_W - POPUP_PAD then
			cursorX = POPUP_PAD
			cursorY = cursorY + rowH + POPUP_PAD
			rowH = 0
		end
		if w <= POPUP_W - POPUP_PAD * 2 and h <= POPUP_H - POPUP_PAD * 2 and cursorY + h <= POPUP_H - POPUP_PAD then
			e.x = cursorX
			e.y = cursorY
			e.w = w
			e.h = h
			e.ready = true
			popupCache[e.key] = e
			cursorX = cursorX + w + POPUP_PAD
			rowH = math.max(rowH, h)
		end
	end
end

local function drawPopupEntry(e)
	local px = e.x + POPUP_PAD
	local py = e.y + POPUP_PAD
	local scale = e.scale
	local outline = e.outline
	local g = love.graphics
	g.setShader()
	g.setFont(e.font)
	g.setColor(outline, outline, outline, 1)
	g.print(e.text, px - 1, py, 0, scale, scale)
	g.print(e.text, px + 1, py, 0, scale, scale)
	g.print(e.text, px, py - 1, 0, scale, scale)
	g.print(e.text, px, py + 1, 0, scale, scale)
	g.print(e.text, px - 1, py - 1, 0, scale, scale)
	g.print(e.text, px + 1, py - 1, 0, scale, scale)
	g.print(e.text, px - 1, py + 1, 0, scale, scale)
	g.print(e.text, px + 1, py + 1, 0, scale, scale)
	local tinted = rawget(_G, "__slotPrintPixelTextTinted")
	if type(tinted) == "function" then
		popupTint[4] = 1
		popupTint[3] = e.fillB
		popupTint[2] = e.fillG
		popupTint[1] = e.fillR
		tinted(e.text, e.font, px, py, scale, popupTint)
	else
		g.setColor(e.fillR, e.fillG, e.fillB, 1)
		g.print(e.text, px, py, 0, scale, scale)
	end
end

function popupText.prepare(unit, bf)
	clearPopupCache()
	trimPopupEntries(1)
	popupCount = 0
	if not love or not love.graphics or not ensurePopupCanvas() then
		return false
	end
	queueUnitPopups(unit, bf)
	if popupCount > 0 then
		packPopupEntries()
	elseif popupPrepared then
		return true
	end
	love.graphics.push("all")
	local ok = pcall(function()
		love.graphics.setCanvas(popupCanvas)
		love.graphics.origin()
		love.graphics.setScissor()
		love.graphics.setStencilTest()
		if love.graphics.setDepthMode then
			love.graphics.setDepthMode()
		end
		love.graphics.setColorMask(true, true, true, true)
		love.graphics.setShader()
		love.graphics.setBlendMode("alpha", "alphamultiply")
		love.graphics.clear(0, 0, 0, 0)
		for i = 1, popupCount do
			local e = popupEntries[i]
			if e.ready then
				drawPopupEntry(e)
			end
		end
	end)
	love.graphics.pop()
	if not ok then
		releasePopupAtlas()
		return false
	end
	popupPrepared = true
	return true
end

function popupText.prewarm()
	return popupText.prepare(nil, nil)
end

function popupText.draw(key, text, font, scale, x, y, alpha)
	if not popupCanvas or popupCanvas == false or not popupQuad or popupQuad == false or not key then
		return false
	end
	local entry = popupCache[key]
	scale = tonumber(scale) or 1
	if not entry or entry.text ~= tostring(text) or entry.font ~= font or math.abs(entry.scale - scale) > 1e-06 then
		return false
	end
	local savedShader = love.graphics.getShader()
	local blend, blendAlpha = love.graphics.getBlendMode()
	local cr, cg, cb, ca = love.graphics.getColor()
	local a = math.max(0, math.min(1, tonumber(alpha) or 1))
	local ok = pcall(function()
		popupQuad:setViewport(entry.x, entry.y, entry.w, entry.h, POPUP_W, POPUP_H)
		love.graphics.setShader()
		love.graphics.setBlendMode("alpha", "premultiplied")
		love.graphics.setColor(a, a, a, a)
		love.graphics.draw(popupCanvas, popupQuad, math.floor((tonumber(x) or 0) + 0.5) - POPUP_PAD, math.floor((tonumber(y) or 0) + 0.5) - POPUP_PAD)
	end)
	love.graphics.setBlendMode(blend, blendAlpha)
	love.graphics.setShader(savedShader)
	love.graphics.setColor(cr, cg, cb, ca)
	if not ok then
		popupText.release()
		return false
	end
	return true
end

function popupText.release()
	if popupCanvas and popupCanvas ~= false and popupCanvas.release then
		pcall(popupCanvas.release, popupCanvas)
	end
	if popupQuad and popupQuad ~= false and popupQuad.release then
		pcall(popupQuad.release, popupQuad)
	end
	popupCanvas = nil
	popupPrepared = false
	popupQuad = nil
	clearPopupCache()
	trimPopupEntries(1)
	popupCount = 0
end


local coreInvHit = {}

local function coreHitBounds(hit)
	if type(hit) ~= "table" or hit.hidden == true then
		return nil
	end
	local iw = math.max(0, tonumber(hit.iw) or 0)
	local ih = math.max(0, tonumber(hit.ih) or 0)
	local asx = math.abs(tonumber(hit.sx) or 0)
	local asy = math.abs(tonumber(hit.sy) or 0)
	local absx = math.abs(tonumber(hit.baseSx) or asx)
	local absy = math.abs(tonumber(hit.baseSy) or asy)
	local cx = tonumber(hit.cx)
	local cy = tonumber(hit.cy)
	if not cx or not cy or iw <= 0 or ih <= 0 then
		return nil
	end
	local rcx = tonumber(hit.restCX) or cx
	local rcy = tonumber(hit.restCY) or cy
	local slop = math.max(0, tonumber(hit.hitSlopPx) or 0)
	local hw = math.max(iw * asx, iw * absx) * 0.5 + slop
	local hh = math.max(ih * asy, ih * absy) * 0.5 + slop
	return math.min(cx, rcx) - hw, math.min(cy, rcy) - hh, math.max(cx, rcx) + hw, math.max(cy, rcy) + hh
end

coreInvHit.getBounds = coreHitBounds

local function coreHitProbe(idata, iw, ih, sx, sy, cx, cy, mx, my, slop, thresh)
	if not idata or type(idata.getPixel) ~= "function" or sx <= 0 or sy <= 0 then
		return false
	end
	local u = (mx - cx) / sx + iw * 0.5
	local v = (my - cy) / sy + ih * 0.5
	local rx = math.ceil(slop / sx)
	local ry = math.ceil(slop / sy)
	local x0 = math.max(0, math.floor(u) - rx)
	local x1 = math.min(iw - 1, math.floor(u) + rx)
	local y0 = math.max(0, math.floor(v) - ry)
	local y1 = math.min(ih - 1, math.floor(v) + ry)
	for py = y0, y1 do
		for px = x0, x1 do
			local _, _, _, a = idata:getPixel(px, py)
			a = a or 0
			if a > thresh then
				local dx = 0
				if u < px then
					dx = px - u
				elseif u > px + 1 then
					dx = u - (px + 1)
				end
				local dy = 0
				if v < py then
					dy = py - v
				elseif v > py + 1 then
					dy = v - (py + 1)
				end
				if (dx * sx) ^ 2 + (dy * sy) ^ 2 <= slop ^ 2 then
					return true
				end
			end
		end
	end
	return false
end

function coreInvHit.contains(hit, mx, my)
	mx = tonumber(mx)
	my = tonumber(my)
	if not mx or not my then
		return false
	end
	local l, t, r, b = coreInvHit.getBounds(hit)
	if not l then
		return false
	end
	if mx < l or mx >= r or my < t or my > b then
		return false
	end
	local idata = hit.idata
	if not idata then
		return true
	end
	local iw = math.max(0, tonumber(hit.iw) or 0)
	local ih = math.max(0, tonumber(hit.ih) or 0)
	local scaleX = math.max(math.abs(tonumber(hit.sx) or 0), math.abs(tonumber(hit.baseSx) or 0))
	local scaleY = math.max(math.abs(tonumber(hit.sy) or 0), math.abs(tonumber(hit.baseSy) or 0))
	local baseScaleX = math.abs(tonumber(hit.baseSx) or scaleX)
	local baseScaleY = math.abs(tonumber(hit.baseSy) or scaleY)
	local cx = tonumber(hit.cx)
	local cy = tonumber(hit.cy)
	local restCX = tonumber(hit.restCX) or cx
	local restCY = tonumber(hit.restCY) or cy
	local slop = math.max(0, tonumber(hit.hitSlopPx) or 0)
	local thresh = math.max(0, tonumber(hit.alphaThreshold) or 0.05)
	if coreHitProbe(idata, iw, ih, scaleX, scaleY, cx, cy, mx, my, slop, thresh) then
		return true
	end
	return coreHitProbe(idata, iw, ih, baseScaleX, baseScaleY, restCX, restCY, mx, my, slop, thresh)
end

local fpsFont = nil

local fpsCounter = {}

local function ensureFpsFont()
	if fpsFont then
		return fpsFont
	end
	if love and love.graphics and love.graphics.newFont then
		local ok, f = pcall(love.graphics.newFont, 16)
		if ok then
			fpsFont = f
		end
	end
	if fpsFont then
		return fpsFont
	end
	if love and love.graphics and love.graphics.getFont then
		return love.graphics.getFont()
	end
	return nil
end

function fpsCounter.draw()
	if not (love and love.graphics and love.timer and love.timer.getFPS) then
		return
	end
	local font = ensureFpsFont()
	if not font then
		return
	end
	local g = love.graphics
	local fps = math.max(0, math.floor((tonumber(love.timer.getFPS()) or 0) + 0.5))
	local text = ("FPS: %d"):format(fps)
	local x, y = 8, 8
	local padX, padY = 7, 4
	local w = font:getWidth(text) + padX * 2
	local h = font:getHeight() + padY * 2
	g.push("all")
	g.setCanvas()
	g.origin()
	g.setShader()
	g.setScissor()
	g.setStencilTest()
	g.setBlendMode("alpha", "alphamultiply")
	g.setFont(font)
	g.setColor(0.025, 0.03, 0.07, 0.86)
	g.rectangle("fill", x, y, w, h)
	g.setColor(0.44, 0.48, 0.7, 0.95)
	g.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1)
	g.setColor(0, 0, 0, 0.8)
	g.print(text, x + padX + 1, y + padY + 1)
	g.setColor(0.92, 0.94, 1, 1)
	g.print(text, x + padX, y + padY)
	g.pop()
end


local spriteAnchor = {}

local function magnusOffset(unit, asset, size, vis, x)
	local isMagnus = unit.subclass == "마그누스" or unit.subclassName == "마그누스" or unit.subclassKey == "마그누스"
	if not isMagnus then
		return 0, 0
	end
	if unit.promoteVis and (unit.promoteVis.t or 0) < (unit.promoteVis.hold or 0.45) then
		return 0, 0
	end
	size = tonumber(size) or 32
	x = tonumber(x) or tonumber(unit.x) or 0
	local frameW = asset.frameW or 32
	local unitScale = size / math.max(1, asset.frameH or 32)
	local drawnW = frameW * unitScale
	local idle1 = asset.bounds and asset.bounds.idle and asset.bounds.idle[1]
	local centerOff = 0
	if idle1 then
		centerOff = (idle1.x + idle1.w * 0.5 - frameW * 0.5) * unitScale or 0
	end
	local ox = math.floor(x - size / 2) + math.floor((size - drawnW) / 2 + 0.5) - centerOff - math.floor(x - drawnW * 0.5)
	local oy = idle1 and math.floor(size - (idle1.y + idle1.h) * unitScale + 0.5) or 0
	local off = vis and vis.magnusSpriteOffset
	ox = ox + math.floor((off and off.x or -3) * unitScale + 0.5)
	oy = oy + math.floor((off and off.y or -1) * unitScale + 0.5)
	return ox, oy
end

function spriteAnchor.uniformScale(asset, size)
	local base = tonumber(asset and (asset.pixelScaleBase or asset.frameH)) or 32
	return (tonumber(size) or 32) / (base > 0 and base or 32)
end

function spriteAnchor.classCardY(asset, scale, w, h, y)
	local s = math.min(w / 32, h / 32)
	if s >= 1 then
		s = math.floor(s)
	end
	local cell = 32 * s
	local top = y + math.floor((h - cell) * 0.5 + 0.5) + cell
	local idle = asset and asset.bounds and asset.bounds.idle
	local first = idle and idle[1]
	local footH
	if first then
		footH = first.y + first.h
	end
	if not footH then
		footH = (asset and asset.frameH) or 32
	end
	return top - footH * scale, top
end

function spriteAnchor.classCardShadow(asset, sym, x, y, scale, opts, magnus)
	opts = opts or {}
	local shadowOpts = opts.shadow or {}
	local frameW = asset.frameW or 32
	local frameH = math.max(1, asset.frameH or 32)
	local size = tonumber(opts.allySize32) or 64
	if size <= 0 then
		size = 64
	end
	local drawScale = spriteAnchor.uniformScale(asset, size)
	if spriteAnchor.quantized(sym, asset) then
		if frameW >= 48 or frameH >= 48 then
			drawScale = math.max(1, math.ceil(size / frameW - 1e-06)) or drawScale
		else
			drawScale = math.max(1, math.floor(size / frameW + 0.5))
		end
	elseif type(sym) == "string" and sym:find("ENEMY_", 1, true) then
		drawScale = spriteAnchor.enemyScale(size)
	end
	local baseScale = drawScale
	local footX = frameW * 0.5
	local footY = frameH
	if sym ~= "W" and sym ~= "A" and sym ~= "S" and sym ~= "M" and sym ~= "D" and sym ~= "H" then
		if spriteAnchor.isEnemySym(sym) then
			drawScale = spriteAnchor.enemyScale(size) or drawScale
		else
			drawScale = math.max(1, math.floor(size / frameW + 0.5))
		end
		footX = (math.floor((size - frameW * baseScale) * 0.5 + 0.5) + frameW * baseScale * 0.5 - math.floor((size - frameW * drawScale) * 0.5 + 0.5)) / drawScale
	end
	local idle1 = asset.bounds and asset.bounds.idle and asset.bounds.idle[1]
	if magnus then
		local off = opts.magnusSpriteOffset or {}
		local cxv = idle1 and (idle1.x + idle1.w * 0.5) or footX
		footX = cxv - math.floor((off.x or -3) * drawScale + 0.5) / drawScale
		local above = 0
		if idle1 then
			above = math.floor(size - (idle1.y + idle1.h) * drawScale + 0.5) or 0
		end
		footY = (size - above - math.floor((off.y or -1) * drawScale + 0.5)) / drawScale
	end
	if asset.shadowFromIdleFoot then
		footX = footX + spriteAnchor.footOffsetX(asset, baseScale / drawScale, 1)
	end
	local cavX = 0
	if sym == "H" then
		cavX = shadowOpts.cavalryOffsetXPx or 0
	end
	return x + (footX + cavX / drawScale) * scale, y + (footY + (shadowOpts.yOffsetPx or 0) / drawScale) * scale, scale * baseScale / drawScale
end

function spriteAnchor.idleFootScan(asset)
	if not asset then
		return nil
	end
	if asset._idleFootScan ~= nil then
		return asset._idleFootScan or nil
	end
	local quad = asset.quads and asset.quads.idle and asset.quads.idle[1]
	if not quad or not asset.imageData then
		return nil
	end
	asset._idleFootScan = false
	local idata = asset.imageData
	local vx, vy, vw, vh = quad:getViewport()
	local filled = {}
	local rows = {}
	local firstRow, lastRow = nil, nil
	local minL = vw
	local maxR = -1
	for row = 0, vh - 1 do
		local segs = {}
		local x = 0
		while x < vw do
			local _, _, _, a = idata:getPixel(vx + x, vy + row)
			if a > 0 then
				local l = x
				while x + 1 < vw and select(4, idata:getPixel(vx + x + 1, vy + row)) > 0 do
					x = x + 1
				end
				segs[#segs + 1] = { l = l, r = x }
				for px = l, x do
					filled[row * vw + px] = true
				end
				maxR = math.max(maxR, x)
				minL = math.min(minL, l)
			end
			x = x + 1
		end
		rows[row] = segs
		if #segs > 0 then
			firstRow = firstRow or row
			lastRow = row
		end
	end
	if not lastRow then
		asset._idleFootCenterX = false
		return nil
	end
	local lastSegs = rows[lastRow]
	local center = (lastSegs[1].l + lastSegs[#lastSegs].r + 1) * 0.5
	local result = {
		foot = center,
		row = lastRow,
		lowest = center,
	}
	local dist = {}
	local maxDist = 0
	local function getDist(dx, dy)
		if dx < 0 or dy < 0 or dx >= vw or dy >= vh then
			return 0
		end
		return dist[dy * vw + dx]
	end
	for row = 0, vh - 1 do
		for col = 0, vw - 1 do
			local idx = row * vw + col
			local d = 0
			if filled[idx] then
				d = math.min(getDist(col - 1, row), getDist(col - 1, row - 1), getDist(col, row - 1), getDist(col + 1, row - 1)) + 1
			end
			dist[idx] = d
		end
	end
	for row = vh - 1, 0, -1 do
		for col = vw - 1, 0, -1 do
			local idx = row * vw + col
			if dist[idx] > 0 then
				dist[idx] = math.min(dist[idx], getDist(col + 1, row) + 1, getDist(col + 1, row + 1) + 1, getDist(col, row + 1) + 1, getDist(col - 1, row + 1) + 1)
				maxDist = math.max(maxDist, dist[idx])
			end
		end
	end
	local thresh = math.max(2, math.ceil(maxDist * 0.5))
	local cols = {}
	for k, v in pairs(dist) do
		if v >= thresh then
			cols[#cols + 1] = k % vw
		end
	end
	if #cols > 0 then
		table.sort(cols)
		local mid = cols[math.floor((#cols + 1) / 2)] + 0.5
		result.mid = mid
		local gapLimit = math.max(3, (maxR - minL + 1) * 0.2)
		local function segGap(seg)
			return math.max(0, seg.l - mid, mid - (seg.r + 1))
		end
		local accepted = {}
		for row = lastRow, lastRow - math.floor((lastRow - firstRow + 1) * 0.5), -1 do
			local fresh = {}
			local carried = {}
			local near = false
			local lo, hi = nil, nil
			for _, seg in ipairs(rows[row]) do
				local overlaps = false
				for _, acc in ipairs(accepted) do
					if seg.r >= acc.l - 1 and seg.l <= acc.r + 1 then
						overlaps = true
					end
				end
				if not overlaps then
					fresh[#fresh + 1] = seg
					if segGap(seg) <= gapLimit then
						near = true
					end
					lo = math.min(lo or seg.l, seg.l)
					hi = math.max(hi or seg.r, seg.r)
				else
					carried[#carried + 1] = seg
				end
			end
			if near or (lo and lo <= mid and mid <= hi + 1) then
				result.row = row
				result.foot = (lo + hi + 1) * 0.5
				break
			end
			for _, seg in ipairs(fresh) do
				carried[#carried + 1] = seg
			end
			accepted = carried
		end
	end
	asset._idleFootScan = result
	asset._idleFootCenterX = result.foot
	return result
end

function spriteAnchor.idleBodyTop(asset)
	if not asset then
		return nil
	end
	if asset._idleBodyTop ~= nil then
		return asset._idleBodyTop or nil
	end
	local quad = asset.quads and asset.quads.idle and asset.quads.idle[1]
	if not quad or not asset.imageData then
		return nil
	end
	asset._idleBodyTop = false
	local idata = asset.imageData
	local vx, vy, vw, vh = quad:getViewport()
	for row = 0, vh - 1 do
		local count = 0
		for col = 0, vw - 1 do
			if select(4, idata:getPixel(vx + col, vy + row)) > 0 then
				count = count + 1
			end
		end
		if count >= 6 then
			asset._idleBodyTop = row
			return row
		end
	end
	return nil
end

function spriteAnchor.idleFootX(asset)
	if not asset then
		return nil
	end
	if asset.reviewedFootX then
		return asset.reviewedFootX
	end
	local scan = spriteAnchor.idleFootScan(asset)
	return scan and scan.foot or nil
end

function spriteAnchor.idleMark(ctx, unit, ratio)
	if not ctx or not unit then
		return nil
	end
	local isAlly = unit.side == "ally"
	local asset = nil
	if isAlly then
		local f = ctx.getUnitAssetForAlly
		asset = f and f(ctx, unit)
	else
		local f = ctx.getUnitAssetForEnemy
		asset = f and f(ctx, unit)
	end
	local footX = asset and spriteAnchor.idleFootX(asset)
	if not footX then
		return nil
	end
	local frameW = asset.frameW or 32
	local frameH = asset.frameH or 32
	local idle1 = asset.bounds and asset.bounds.idle and asset.bounds.idle[1]
	local markY
	if idle1 then
		markY = idle1.y + idle1.h * (ratio or 0.66)
	end
	if not markY then
		markY = frameH * (ratio or 0.66)
	end
	local ui = ctx.ui and ctx.ui.battle
	local size = tonumber(ui and ui.allySize32) or 64
	if size <= 0 then
		size = 64
	end
	if isAlly then
		local fx, fy, sc = spriteAnchor.allyTransform(unit, asset, size, ui)
		local facing = tonumber(unit.facing) or 1
		local foot = footX
		if facing < 0 then
			foot = frameW - footX
		end
		return fx + foot * sc, fy + markY * sc
	else
		local escale = math.max(1, math.floor(size / 32 + 0.5))
		local facing = tonumber(unit.facing) or -1
		local foot = footX
		if facing < 0 then
			foot = frameW - footX
		end
		local turnX = tonumber(unit._enemyTurnX) or 0
		return (unit.x or 0) + (foot - frameW * 0.5) * escale + turnX, (unit.y or 0) + (markY - frameH * 0.5) * escale
	end
end

function spriteAnchor.footOffsetX(asset, scale, dir)
	local footX = spriteAnchor.idleFootX(asset)
	if not footX then
		return 0
	end
	local sign = tonumber(dir) or 1
	if sign >= 0 then
		sign = 1
	else
		sign = -1
	end
	return (footX - (asset.frameW or 32) * 0.5) * math.abs(scale or 1) * sign
end

function spriteAnchor.turnPx(asset)
	if not asset then
		return nil
	end
	if asset._turnPx == nil then
		local anchor = asset.shadowFootAnchor
		local v = false
		if type(anchor) == "table" then
			v = tonumber(anchor.x)
		end
		local base = v or spriteAnchor.idleFootX(asset)
		local result = false
		if base then
			result = base * 2 - (tonumber(asset.frameW) or 32)
		end
		asset._turnPx = result
	end
	return asset._turnPx or nil
end

function spriteAnchor.enemyTurnX(unit, asset, scale)
	if not unit or not asset then
		return 0
	end
	local facing = tonumber(unit._spaceKnightWindupFacing) or tonumber(unit._twinStarBarrierFacing) or tonumber(unit._starJudgeScaleFacing) or tonumber(unit.facing) or -1
	if facing < 0 then
		return 0
	end
	local tp = spriteAnchor.turnPx(asset)
	if not tp then
		return 0
	end
	return -math.floor(tp * math.abs(tonumber(scale) or 1) + 0.5)
end

function spriteAnchor.turnShift(unit, asset, scale)
	if not unit or not asset then
		return 0
	end
	local facing = tonumber(unit._spaceKnightWindupFacing) or tonumber(unit.facing) or 1
	if facing >= 0 then
		return 0
	end
	local tp = spriteAnchor.turnPx(asset)
	if not tp then
		return 0
	end
	return math.floor(tp * math.abs(tonumber(scale) or 1) + 0.5)
end

function spriteAnchor.allyShift(unit, asset, size, vis, x, scaleOverride)
	local mx, my = magnusOffset(unit, asset, size, vis, x)
	return mx + spriteAnchor.turnShift(unit, asset, scaleOverride or spriteAnchor.uniformScale(asset, size)), my
end

function spriteAnchor.isEnemySym(sym)
	if type(sym) ~= "string" then
		return false
	end
	return sym:find("ENEMY_", 1, true) == 1
end

function spriteAnchor.enemyScale(size)
	return math.max(1, math.floor((tonumber(size) or 32) / 32 + 0.5))
end

function spriteAnchor.allyTransform(unit, asset, size, opts)
	local fx, fy, sc, sc2 = spriteAnchor.allyFrame(unit, asset, size, opts)
	if unit then
		unit._turnShiftPx = spriteAnchor.turnPx(asset)
	end
	return fx + spriteAnchor.turnShift(unit, asset, sc), fy, sc, sc2
end

function spriteAnchor.allyFrame(unit, asset, size, opts)
	unit = unit or {}
	asset = asset or {}
	size = tonumber(size) or 32
	local frameW = tonumber(asset.frameW) or 32
	local frameH = math.max(1, tonumber(asset.frameH) or 32)
	local cx = tonumber(unit.x) or 0
	local cy = tonumber(unit.y) or 0
	local sym = unit.sym
	local scale = spriteAnchor.uniformScale(asset, size)
	local fx = math.floor(cx - size * 0.5)
	local fy = math.floor(cy - size * 0.5)
	if asset.pixelScaleBase then
		fx = math.floor(cx - frameW * scale * 0.5)
		fy = fy + size - frameH * scale
	elseif sym == "W" or sym == "S" or unit.isFlameSpirit then
		fx = math.floor(cx - frameW * scale * 0.5)
		if sym == "W" then
			local mx, my = magnusOffset(unit, asset, size, opts, cx)
			fx = fx + mx
			fy = fy + my
		end
	elseif sym == "M" or sym == "D" then
		if frameW >= 40 or frameH >= 40 then
			local effSize = size / math.max(1, frameW)
			if frameW >= 48 or frameH >= 48 then
				scale = math.max(1, math.ceil(effSize - 1e-06)) or scale
			else
				scale = math.max(1, math.floor(effSize + 0.5))
			end
			fx = math.floor(cx - frameW * scale * 0.5)
			fy = fy + size - frameH * scale
		end
	elseif sym == "A" or sym == "H" then
		-- no adjustment
	else
		if spriteAnchor.isEnemySym(sym) then
			scale = spriteAnchor.enemyScale(size) or scale
		else
			scale = math.max(1, math.floor(size / math.max(1, frameW) + 0.5))
		end
		fx = math.floor(cx - frameW * scale * 0.5)
		fy = fy + size - frameH * scale
	end
	return fx, fy, scale, scale
end

function spriteAnchor.quantized(sym, asset)
	if sym ~= "D" and sym ~= "M" then
		return false
	end
	if asset == nil or asset.pixelScaleBase then
		return false
	end
	if (tonumber(asset.frameW) or 0) >= 40 then
		return true
	end
	if (tonumber(asset.frameH) or 0) >= 40 then
		return true
	end
	return false
end

function spriteAnchor.rosterOffset(asset, size, scale, dir)
	local ox = math.floor((size - asset.frameW * scale * dir) * 0.5 + 0.5)
	local oy = (size - asset.frameH * scale) - math.floor(asset.frameH * scale * (dir - 1) * 0.5 + 0.5)
	return ox, oy
end


local coreRim = {}

function coreRim.draw(id, x, y, sx, sy, ox, oy, color, radiusPx)
	local cores = require("src.game.cores")
	local img, pad = cores.getOutlineIcon(id)
	if not img then
		pad = 0
		img = cores.getIcon(id)
	end
	local ok, renderMod = pcall(require, "src.ui.render")
	local shader = ok and renderMod.getImageOutlineShader and renderMod.getImageOutlineShader()
	if not img or not shader then
		return false
	end
	sx = sx or 1
	sy = sy or sx
	local iw, ih = img:getDimensions()
	local g = love.graphics
	local prevShader = g.getShader()
	g.setShader(shader)
	shader:send("texelStep", { 1 / (iw * math.abs(sx)), 1 / (ih * math.abs(sy)) })
	shader:send("outlineColor", color or { 1, 1, 1, 1 })
	shader:send("threshold", 0.01)
	shader:send("radiusPx", radiusPx or 1)
	g.draw(img, x, y, 0, sx, sy, (ox or 0) + pad, (oy or 0) + pad)
	g.setShader(prevShader)
	return true
end

local factionIconCache = {}
local outlineShaderCache = nil
local greyShaderCache = nil

local function getOutlineShader()
	if outlineShaderCache then
		return outlineShaderCache
	end
	outlineShaderCache = love.graphics.newShader([[    extern vec2 texelStep;      // texture coord offset equal to 1 screen pixel
    extern vec4 outlineColor;   // RGBA
    extern float threshold;     // alpha threshold
    extern float radiusPx;      // outline radius in px (1.0 to 2.0 for sub-pixel logic)
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      float a0 = Texel(tex, tc).a;
      if (a0 <= threshold){
        vec2 s = texelStep;

        // Layer 1: Immediate cardinal neighbors (1px) -> Always Solid
        float aL = Texel(tex, tc + vec2(-s.x, 0.0)).a;
        float aR = Texel(tex, tc + vec2( s.x, 0.0)).a;
        float aU = Texel(tex, tc + vec2(0.0, -s.y)).a;
        float aD = Texel(tex, tc + vec2(0.0,  s.y)).a;
        
        if (max(max(aL, aR), max(aU, aD)) > threshold) {
            return outlineColor;
        }

        // Layer 2: Sub-pixel extension (Hard Cut)
        // If radius is 1.15, we draw 15% of the 2nd pixel layer solid, then cut off.
        if (radiusPx > 1.0) {
            float extra = radiusPx - 1.0;
            vec2 pos = tc / texelStep;
            vec2 f = fract(pos); // 0..1 within current texel

            // Left-Left Source (Expanding Right)
            float aLL = Texel(tex, tc + vec2(-s.x * 2.0, 0.0)).a;
            if (aLL > threshold && f.x < extra) return outlineColor;

            // Right-Right Source (Expanding Left)
            float aRR = Texel(tex, tc + vec2( s.x * 2.0, 0.0)).a;
            if (aRR > threshold && f.x > (1.0 - extra)) return outlineColor;

            // Up-Up Source (Expanding Down)
            float aUU = Texel(tex, tc + vec2(0.0, -s.y * 2.0)).a;
            if (aUU > threshold && f.y < extra) return outlineColor;

            // Down-Down Source (Expanding Up)
            float aDD = Texel(tex, tc + vec2(0.0,  s.y * 2.0)).a;
            if (aDD > threshold && f.y > (1.0 - extra)) return outlineColor;
        }
      }
      return vec4(0.0);
    }
  ]])
	return outlineShaderCache
end

local factionBadge = {}

function factionBadge.greyShader()
	if greyShaderCache then
		return greyShaderCache
	end
	greyShaderCache = love.graphics.newShader([[
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      vec4 t = Texel(tex, tc);
      float g = dot(t.rgb, vec3(0.299, 0.587, 0.114));
      return vec4(vec3(g) * color.rgb, t.a * color.a);
    }
  ]])
	return greyShaderCache
end

function factionBadge.drawIcon(img, x, y, scale, alpha, color, grey)
	if not img then
		return
	end
	scale = scale or 1
	alpha = alpha or 1
	color = color or { 0.55, 0.48, 0.43, 1 }
	local iw, ih = img:getDimensions()
	local shader = getOutlineShader()
	shader:send("texelStep", { 1 / iw, 1 / ih })
	shader:send("outlineColor", { color[1], color[2], color[3], (color[4] or 1) * alpha })
	shader:send("threshold", 0.05)
	shader:send("radiusPx", 1.15)
	local g = love.graphics
	g.push("all")
	g.setBlendMode("alpha", "alphamultiply")
	g.setColor(1, 1, 1, alpha)
	g.setShader(shader)
	g.draw(img, x, y, 0, scale, scale)
	g.setShader()
	if grey then
		g.setShader(factionBadge.greyShader())
		g.setColor(grey, grey, grey, alpha)
	end
	g.draw(img, x, y, 0, scale, scale)
	g.pop()
end

function factionBadge.drawChoice(a, b, x, y, size, alpha, opts, mx, my, dpiScale)
	local faction = require("src.data.faction")
	local factionId = faction.getForChoice(a, b)
	local locked = nil
	if not factionId then
		factionId = faction.getLockedForChoice(a, b)
		locked = factionId ~= nil or nil
	end
	local path = factionId and faction.getIconPath(factionId)
	if not path then
		return
	end
	local img = factionIconCache[path]
	if img == nil then
		local ok, newImg = pcall(love.graphics.newImage, path)
		img = ok and newImg or false
		if img then
			img:setFilter("nearest", "nearest")
		end
		factionIconCache[path] = img
	end
	if not img then
		return
	end
	local iw, ih = img:getDimensions()
	local g = love.graphics
	local tx0, ty0 = g.transformPoint(0, 0)
	local tx1, ty1 = g.transformPoint(1, 1)
	local canvas = g.getCanvas()
	local dpi = canvas and canvas.getDPIScale and canvas:getDPIScale() or g.getDPIScale()
	local unitX = math.max(0.01, math.abs(tx1 - tx0) * dpi)
	local unitY = math.max(0.01, math.abs(ty1 - ty0) * dpi)
	dpiScale = math.max(0.01, tonumber(dpiScale) or 1)
	local quant = math.floor(math.min(unitX, unitY) / dpiScale * 1000000 + 0.5) / 1000000
	local scale = 2 * require("src.game.unit_abilities").shrink_imprint.snapVisualScale(size / (math.max(iw, ih) * 2), 2, quant)
	local dispW = iw * scale
	local dispH = ih * scale
	y = y + (size - dispH) * 0.5
	x = x + size - dispW
	if dpiScale == 1 then
		local px, py = g.transformPoint(x, y)
		x, y = g.inverseTransformPoint(math.floor(px * dpi + 0.5) / dpi, math.floor(py * dpi + 0.5) / dpi)
	end
	local hover = false
	if mx and my then
		hover = mx >= x - 2 and mx <= x + dispW + 2 and my >= y - 2 and my <= y + dispH + 2
	end
	local optEntry = opts and opts.imprintPanel and opts.imprintPanel.randomOption
	local color = optEntry and optEntry.outlineColor or { 0.55, 0.48, 0.43, 1 }
	local alphaV = alpha or 1
	local shader = getOutlineShader()
	shader:send("texelStep", { 1 / iw, 1 / ih })
	shader:send("outlineColor", { color[1], color[2], color[3], (color[4] or 1) * alphaV })
	shader:send("threshold", 0.05)
	shader:send("radiusPx", 1.15)
	g.push("all")
	g.setBlendMode("alpha", "alphamultiply")
	g.setColor(1, 1, 1, alphaV)
	g.setShader(shader)
	g.draw(img, x, y, 0, scale, scale)
	g.setShader(locked and factionBadge.greyShader() or nil)
	g.draw(img, x, y, 0, scale, scale)
	if hover then
		g.setBlendMode("add", "alphamultiply")
		g.setColor(1, 1, 1, 0.22 * alphaV)
		g.draw(img, x, y, 0, scale, scale)
	end
	g.setShader()
	g.pop()
	if hover then
		return {
			factionId = factionId,
			locked = locked,
			anchor = {
				source = "classSelectFaction",
				x = x - 2,
				y = y - 2,
				w = dispW + 4,
				h = dispH + 4,
			},
		}
	end
end

local function clampScroll(v, maximum)
	return math.max(0, math.min(maximum, v))
end

local function getScrollMotion(state, key, maximum)
	maximum = math.max(0, tonumber(maximum) or 0)
	local shown = tonumber(state[key]) or 0
	local m = state._scrollMotion
	if not m or m.key ~= key or m.shown ~= shown then
		m = { key = key, position = shown, target = shown, shown = shown }
		state._scrollMotion = m
	end
	local clampedPosition = clampScroll(m.position, maximum)
	local clampedTarget = clampScroll(m.target, maximum)
	m.target = clampedTarget
	m.position = clampedPosition
	m.maximum = maximum
	return m
end

local function syncScrollShown(state, motion)
	motion.shown = clampScroll(math.floor(motion.position + 0.5), motion.maximum)
	state[motion.key] = motion.shown
end

local smoothScroll = {}

function smoothScroll.to(state, key, target, maximum)
	local m = getScrollMotion(state, key, maximum)
	m.target = clampScroll(target, m.maximum)
end

function smoothScroll.shift(state, key, delta, maximum, snapStep)
	local m = getScrollMotion(state, key, maximum)
	local target = m.target + delta
	if snapStep and snapStep > 0 then
		target = math.floor(target / snapStep + 0.5) * snapStep
	end
	m.target = clampScroll(target, m.maximum)
end

function smoothScroll.snap(state, key, target, maximum)
	local m = getScrollMotion(state, key, maximum)
	m.target = clampScroll(target, m.maximum)
	m.position = clampScroll(target, m.maximum)
	syncScrollShown(state, m)
end

function smoothScroll.stop(state, key)
	if state._scrollMotion and state._scrollMotion.key == key then
		state._scrollMotion = nil
	end
end

function smoothScroll.update(state, key, dt, maximum)
	local m = getScrollMotion(state, key, maximum)
	m.position = m.position + (m.target - m.position) * (1 - math.exp(-22 * math.max(0, dt or 0)))
	if math.abs(m.target - m.position) < 0.05 then
		m.position = m.target
	end
	syncScrollShown(state, m)
end


local function splitUnitsSimple(text)
	local units = {}
	local i = 1
	while i <= #text do
		local unit = text:sub(i):match("^%{[%w_%-]+%.png%}") or text:sub(i):match("^[%z\001-\127\194-\244][\128-\191]*") or text:sub(i, i)
		units[#units + 1] = unit
		i = i + #unit
	end
	return units
end

local function withAlpha(color, alpha)
	return { color[1], color[2], color[3], (color[4] or 1) * alpha }
end

local scrollingText = {}

function scrollingText.draw(state, key, text, x, y, width, height, opts)
	opts = opts or {}
	text = tostring(text or "")
	local font = opts.font or love.graphics.getFont()
	local scale = opts.scale or 1
	local gap = opts.lineGapPx or 0
	local inkBottom = opts.inkBottomPx or 4
	local now = opts.now or love.timer.getTime()
	local cps = tonumber(opts.typeCharsPerSec) or 0
	local whole = opts.wholeLines == true
	if not (state and state.key == key and state.text == text and state.font == font and state.width == width and state.height == height and state.scale == scale and state.gap == gap and state.cps == cps and state.inkBottom == inkBottom and state.whole == whole) then
		state = {
			key = key,
			text = text,
			font = font,
			width = width,
			height = height,
			scale = scale,
			gap = gap,
			cps = cps,
			inkBottom = inkBottom,
			whole = whole,
			started = now,
			lines = {},
			units = {},
		}
		for para in (text .. "\n"):gmatch("(.-)\n") do
			for _, line in ipairs(opts.wrap(para, width, opts)) do
				state.lines[#state.lines + 1] = line
				state.units[#state.units + 1] = splitUnitsSimple(line)
			end
		end
		state.lineStep = math.max(1, math.floor(font:getHeight() * scale + gap + 0.5))
		state.contentHeight = math.max(0, (#state.lines - 1) * state.lineStep + font:getHeight() * scale + inkBottom * scale)
		state.viewHeight = height
		if whole then
			local fh = font:getHeight() * scale + inkBottom * scale
			state.lineCount = math.max(1, math.floor((height - fh) / state.lineStep) + 1)
			state.viewHeight = math.min(height, (state.lineCount - 1) * state.lineStep + fh)
		end
		state.overflow = math.max(0, math.ceil(state.contentHeight - state.viewHeight))
		local total = 0
		for i, lineUnits in ipairs(state.units) do
			if height <= (i - 1) * state.lineStep then
				break
			end
			total = total + #lineUnits + 1
		end
		state.revealDelay = 0
		if state.overflow == 0 and cps > 0 then
			state.revealDelay = total / cps
		end
	end
	if opts.manual then
		state.manualOffset = math.max(0, math.min(state.overflow, tonumber(opts.offset) or 0))
	end
	local elapsed = math.max(0, now - state.started)
	local offset = 0
	local alpha = 1
	if state.manualOffset ~= nil then
		offset = state.manualOffset
	elseif state.overflow > 0 then
		local topHold = opts.topHoldSec or 0.85
		local bottomHold = opts.bottomHoldSec or 1.65
		local resetFade = math.max(0.01, opts.resetFadeSec or 0.22)
		local ramp = math.max(0.01, opts.rampSec or 0.4)
		local cycle = math.max(0.9, state.overflow / math.max(1, opts.speedPxPerSec or 18) + ramp)
		ramp = math.min(ramp, cycle * 0.5)
		local speed = state.overflow / (cycle - ramp)
		local period = topHold + cycle + bottomHold + resetFade * 2
		local t = math.max(0, elapsed - state.revealDelay) % period
		if t < topHold then
			offset = 0
		elseif t < topHold + cycle then
			local u = t - topHold
			if u < ramp then
				local e = u / ramp
				offset = speed * ramp * (e ^ 3 - 0.5 * e ^ 4)
			elseif u > cycle - ramp then
				local e = (cycle - u) / ramp
				offset = state.overflow - speed * ramp * (e ^ 3 - 0.5 * e ^ 4)
			else
				offset = speed * (u - ramp * 0.5)
			end
		elseif t < topHold + cycle + bottomHold then
			offset = state.overflow
		elseif t < period - resetFade then
			offset = state.overflow
			alpha = (period - resetFade - t) / resetFade
		else
			alpha = (period - resetFade - t) / resetFade
		end
	end
	state.alpha = alpha
	state.offset = math.floor(offset + 0.5)
	state.lastDraw = now
	local drawOpts = {}
	for k, v in pairs(opts) do
		drawOpts[k] = v
	end
	drawOpts.bodyColor = withAlpha(opts.bodyColor or { 1, 1, 1, 1 }, alpha)
	drawOpts.numberColor = withAlpha(opts.numberColor or opts.bodyColor or { 1, 1, 1, 1 }, alpha)
	drawOpts.outlineColor = withAlpha(opts.outlineColor or { 0.1294, 0.098, 0.1333, 1 }, alpha)
	if tostring(key):match("^08:") then
		local lang = tostring(key):match("^08:(%a%a)") or "ko"
		local item = require("src.game.item").getById("08")
		drawOpts.termColors = item and item.effectTermColors and item.effectTermColors[lang]
	end
	local limit
	if state.overflow == 0 and cps > 0 then
		limit = math.floor(elapsed * cps)
	else
		limit = math.huge
	end
	local g = love.graphics
	g.push("all")
	local sx0, sy0 = g.transformPoint(x - 1, y - 1)
	local sx1, sy1 = g.transformPoint(x + width + 1, y + state.viewHeight)
	local scx = math.ceil(sx0)
	local scy = math.ceil(sy0)
	local scx2 = math.floor(sx1)
	local scy2 = math.floor(sy1)
	g.intersectScissor(scx, scy, math.max(0, scx2 - scx), math.max(0, scy2 - scy))
	local remaining = limit
	for i, line in ipairs(state.lines) do
		if remaining <= 0 then
			break
		end
		local lineUnits = state.units[i]
		local lineY = y + (i - 1) * state.lineStep - state.offset
		local visible = lineY + state.lineStep >= y - 1 and lineY < y + height
		if whole then
			visible = lineY > y - state.lineStep and lineY < y + state.lineCount * state.lineStep
		end
		if visible then
			local text
			if #lineUnits <= remaining then
				text = line
			else
				text = table.concat(lineUnits, "", 1, remaining)
			end
			opts.draw(text, x, lineY, drawOpts)
		end
		remaining = remaining - #lineUnits - 1
	end
	g.pop()
	return state
end

function scrollingText.wheel(state, dy)
	if not state or state.overflow <= 0 or not dy or dy == 0 then
		return false
	end
	state.manualOffset = math.max(0, math.min(state.overflow, (state.manualOffset or state.offset or 0) - dy * state.lineStep * 2))
	state.alpha = 1
	state.offset = math.floor(state.manualOffset + 0.5)
	return true
end

function scrollingText.drawHorizontal(state, key, text, x, y, width, height, opts)
	opts = opts or {}
	text = tostring(text or ""):gsub("[\r\n]+", " ")
	local g = love.graphics
	local font = opts.font or g.getFont()
	local now = opts.now or love.timer.getTime()
	if not (state and state.key == key and state.text == text and state.font == font and state.width == width and state.height == height) then
		state = {
			key = key,
			text = text,
			font = font,
			width = width,
			height = height,
			started = now,
			overflow = math.max(0, font:getWidth(text) - width),
		}
	end
	state.offset = require("src.ui.effects").text_scroll_motion.offset(now - state.started, state.overflow)
	g.push("all")
	g.setFont(font)
	local sx0, sy0 = g.transformPoint(x - 1, y - (opts.inkTop or 1))
	local sx1, sy1 = g.transformPoint(x + width + 1, y + height)
	local scx = math.ceil(sx0)
	local scy = math.ceil(sy0)
	local scx2 = math.floor(sx1)
	local scy2 = math.floor(sy1)
	g.intersectScissor(scx, scy, math.max(0, scx2 - scx), math.max(0, scy2 - scy))
	local canvas = g.getCanvas()
	while type(canvas) == "table" do
		canvas = canvas[1] or canvas.canvas
	end
	local dpi = canvas and canvas.getDPIScale and canvas:getDPIScale() or g.getDPIScale()
	local px, py = g.transformPoint(x - state.offset, y)
	local qx, qy = g.inverseTransformPoint(math.floor(px * dpi + 0.5) / dpi, math.floor(py * dpi + 0.5) / dpi)
	g.print(text, qx, qy)
	g.pop()
	return state
end


local function drawBadgeIcon(ctx, assets, sym, x, y, size, outlinePx, bright)
	local icon = assets and assets.iconsSmall and assets.iconsSmall[sym]
	local level = bright and 1 or 0.4
	local g = love.graphics
	g.push("all")
	g.setShader()
	g.setBlendMode("alpha", "alphamultiply")
	if not icon then
		g.setColor(level, level, level, 1)
		require("src.ui.render").drawSymbol(sym, x, y, size, assets)
	else
		local iw = icon:getWidth()
		local ih = icon:getHeight()
		local scale = math.min(outlinePx, size / math.max(1, iw), size / math.max(1, ih))
		local dx = math.floor(x + (size - iw * scale) * 0.5 + 0.5)
		local dy = math.floor(y + (size - ih * scale) * 0.5 + 0.5)
		g.setColor(0, 0, 0, 1)
		g.draw(icon, dx - outlinePx, dy, 0, scale, scale)
		g.draw(icon, dx + outlinePx, dy, 0, scale, scale)
		g.draw(icon, dx, dy - outlinePx, 0, scale, scale)
		g.draw(icon, dx, dy + outlinePx, 0, scale, scale)
		g.setColor(level, level, level, 1)
		g.draw(icon, dx, dy, 0, scale, scale)
	end
	g.pop()
end

local itemTargetBadge = {}

function itemTargetBadge.draw(ctx, assets, x, y, w, h, scale)
	local target = require("src.game.combat").frontline_armor.target(ctx)
	local sym = target and target.sym
	if not sym then
		return
	end
	scale = scale or 1
	local size = math.max(scale * 8, math.floor(math.min(w, h) * 0.42 + 0.5))
	local bx = math.floor(x + w - size + scale * 2 + 0.5)
	local by = math.floor(y + h - size + scale * 2 + 0.5)
	local bright
	if ctx.mode ~= "battle" then
		bright = true
	elseif not target.alive then
		bright = target.alive
	elseif target.dying then
		bright = false
	else
		bright = (target.hp or 0) > 0
	end
	drawBadgeIcon(ctx, assets, sym, bx, by, size, scale, bright)
end

function itemTargetBadge.drawPact(ctx, assets, x, y, w, h, scale)
	local pact = require("src.game.combat").demon_pact
	scale = scale or 1
	local size = math.max(scale * 8, math.floor(math.min(w, h) * 0.42 + 0.5))
	local by = math.floor(y + h - size + scale * 2 + 0.5)
	for idx, target in ipairs(pact.targets(ctx)) do
		local sym = target.sym
		if sym and idx <= 2 then
			local bx
			if idx == 1 then
				bx = math.floor(x + w - size + scale * 2 + 0.5)
			else
				bx = math.floor(x - scale * 2 + 0.5)
			end
			local bright
			if ctx.mode ~= "battle" then
				bright = true
			elseif not target.alive then
				bright = target.alive
			elseif target.dying then
				bright = false
			elseif (target.hp or 0) <= 0 then
				bright = false
			else
				bright = not pact.spent(target)
			end
			drawBadgeIcon(ctx, assets, sym, bx, by, size, scale, bright)
		end
	end
end

function itemTargetBadge.piper(ctx)
	if not ctx or ctx.mode ~= "battle" then
		return nil
	end
	local wearer = require("src.game.combat").piper_mask.wearer(ctx)
	local sym = wearer and wearer.sym or nil
	if not sym then
		return nil
	end
	local mask = wearer._piperMask
	local bright = false
	if mask and mask.intact and wearer.alive and not wearer.dying and (wearer.hp or 0) > 0 then
		bright = true
	end
	return wearer, bright
end

function itemTargetBadge.drawPiper(ctx, assets, x, y, w, h, scale)
	local wearer, bright = itemTargetBadge.piper(ctx)
	if not wearer then
		return
	end
	scale = scale or 1
	local size = math.max(scale * 8, math.floor(math.min(w, h) * 0.42 + 0.5))
	local bx = math.floor(x + w - size + scale * 2 + 0.5)
	local by = math.floor(y + h - size + scale * 2 + 0.5)
	drawBadgeIcon(ctx, assets, wearer.sym, bx, by, size, scale, bright)
end

local gradientImage = nil

local verticalGradient = {}

function verticalGradient.get()
	if not gradientImage then
		local data = love.image.newImageData(1, 256)
		for i = 0, 255 do
			data:setPixel(0, i, 1, 1, 1, i / 255)
		end
		gradientImage = love.graphics.newImage(data)
		gradientImage:setFilter("linear", "linear")
		gradientImage:setWrap("clamp", "clamp")
		data:release()
	end
	return gradientImage
end


local textWrap = {}
local unitPattern = "[%z\001-\127\194-\244][\128-\191]*"
local noBreakBeforeSet = {}
local noBreakAfterSet = {}

for ch in (".。,，、!！?？;；:：%％‰)]}）］｝〉》」』】〕〗〙〛’”»…"):gmatch(unitPattern) do
	noBreakBeforeSet[ch] = true
end

for ch in ("([{（［｛〈《「『【〔〖〘〚‘“«"):gmatch(unitPattern) do
	noBreakAfterSet[ch] = true
end

local function splitUnits(text)
	local units = {}
	local i = 1
	while i <= #text do
		local rest = text:sub(i)
		local unit = rest:match("^%{[%w_%-]+%.png%}")
		if unit then
			local num = rest:sub(#unit + 1):match("^%s*[%+%-]?%d[%d,%.]*%%?")
			if num then
				unit = unit .. num
			end
		else
			unit = rest:match("^[%+%-]?%d[%d,%.]*%%?") or rest:match("^" .. unitPattern)
		end
		if not unit then
			break
		end
		local prev = units[#units]
		local lastChar = nil
		if prev then
			for ch in prev:gmatch(unitPattern) do
				lastChar = ch
			end
		end
		if prev and (noBreakBeforeSet[unit] or noBreakAfterSet[lastChar]) then
			units[#units] = prev .. unit
		else
			units[#units + 1] = unit
		end
		i = i + #unit
	end
	return units
end

local function wrapText(text, maxWidth, measure, glueNumbers)
	text = tostring(text or "")
	maxWidth = math.max(1, tonumber(maxWidth) or 1)
	local lines = {}
	for para in (text .. "\n"):gmatch("(.-)\n") do
		local words = {}
		for word in para:gmatch("%S+") do
			local prev = words[#words]
			local lastChar = nil
			if prev then
				for ch in prev:gmatch(unitPattern) do
					lastChar = ch
				end
			end
			local allPunct = true
			for ch in word:gmatch(unitPattern) do
				if not noBreakBeforeSet[ch] then
					allPunct = false
					break
				end
			end
			if prev and (allPunct or noBreakAfterSet[lastChar]) then
				words[#words] = prev .. word
			elseif prev and ((prev:match("%{[%w_%-]+%.png%}$") and word:match("^[%+%-]?%d")) or (glueNumbers and prev:match("^[%+%-]?%d[%d,%.]*%%?$"))) then
				words[#words] = prev .. " " .. word
			else
				words[#words + 1] = word
			end
		end
		local cur = ""
		for _, word in ipairs(words) do
			local cand = cur == "" and word or (cur .. " " .. word)
			if measure(cand) <= maxWidth then
				cur = cand
			elseif maxWidth < measure(word) and word:find("[\227-\233]") then
				if cur ~= "" then
					cur = cur .. " "
				end
				for _, unit in ipairs(textWrap.splitUnits(word)) do
					if cur ~= "" and maxWidth < measure(cur .. unit) then
						local trimmed = cur:gsub(" +$", "")
						if trimmed ~= "" then
							lines[#lines + 1] = trimmed
						end
						cur = ""
					end
					cur = cur .. unit
				end
			else
				if cur ~= "" then
					lines[#lines + 1] = cur
				end
				cur = ""
				if measure(word) <= maxWidth then
					cur = word
				else
					for _, unit in ipairs(textWrap.splitUnits(word)) do
						if cur ~= "" and maxWidth < measure(cur .. unit) then
							lines[#lines + 1] = cur
							cur = ""
						end
						cur = cur .. unit
					end
				end
			end
		end
		if cur ~= "" or #words == 0 then
			lines[#lines + 1] = cur
		end
	end
	return lines
end

textWrap.splitUnits = splitUnits
textWrap.wrap = wrapText


local textColor = {}

local function codepointLower(cp)
	if cp >= 192 and cp <= 222 and cp ~= 215 then
		return cp + 32
	end
	if (cp >= 256 and cp <= 311) or (cp >= 330 and cp <= 375) then
		return cp % 2 == 0 and cp + 1 or cp
	end
	if (cp >= 313 and cp <= 328) or (cp >= 377 and cp <= 382) then
		return cp % 2 == 1 and cp + 1 or cp
	end
	if cp >= 1040 and cp <= 1071 then
		return cp + 32
	end
	if cp >= 1024 and cp <= 1039 then
		return cp + 80
	end
	return cp
end

local function lowerText(s)
	local lowered = tostring(s or ""):gsub("[\192-\223][\128-\191]", function(pair)
		local b1, b2 = pair:byte(1, 2)
		local cp = (b1 - 192) * 64 + (b2 - 128)
		local low = codepointLower(cp)
		if low == cp or low > 2047 then
			return pair
		end
		return string.char(192 + math.floor(low / 64), 128 + low % 64)
	end):gsub("%u", string.lower)
	return lowered
end

local function isCasedAt(text, pos)
	local b = text:byte(pos)
	if not b then
		return false
	end
	if (b >= 48 and b <= 57) or (b >= 65 and b <= 90) or (b >= 97 and b <= 122) then
		return true
	end
	local i = pos
	while i > 1 and b >= 128 and b <= 191 do
		i = i - 1
		b = text:byte(i)
	end
	return b >= 195 and b <= 212
end

local function isCasedBoundary(text, left)
	if left then
		return isCasedAt(text, 1)
	end
	return isCasedAt(text, #text)
end

local lexicons = {}

local function getLexicon(lang)
	if lexicons[lang] then
		return lexicons[lang]
	end
	local language = require("src.data.language")
	local function getText(key)
		local t = language.getText(key, lang)
		if type(t) ~= "string" or t == key then
			return ""
		end
		return t
	end
	local entries = {}
	local seen = {}
	local function addEntry(text, kind, grade)
		text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if text == "" then
			return
		end
		local low = textColor.lower(text)
		if seen[low] then
			return
		end
		seen[low] = true
		entries[#entries + 1] = {
			low = low,
			len = #low,
			kind = kind,
			grade = grade,
			leftCased = isCasedBoundary(text, true),
			rightCased = isCasedBoundary(text, false),
		}
	end
	for chunk in getText("upgrade.grade_terms"):gmatch("[^;]+") do
		local grade, rest = chunk:match("^%s*([%a]+)%s*:(.*)$")
		if grade then
			for term in rest:gmatch("[^,]+") do
				addEntry(term, "grade", grade)
			end
		end
	end
	for _, g in ipairs(textColor.GRADES) do
		addEntry(language.getGradeLabel(g, nil, lang), "grade", g)
	end
	addEntry(getText("rarity_title"), "plain")
	for term in getText("upgrade.highlight_terms"):gmatch("[^|]+") do
		addEntry(term, "term")
	end
	table.sort(entries, function(a, b)
		if a.len ~= b.len then
			return b.len < a.len
		end
		return a.low < b.low
	end)
	local lexicon = { entries = entries }
	lexicons[lang] = lexicon
	return lexicon
end

local segmentCache = {}
local segmentCacheCount = 0

local function segmentsText(text, lang, includeTerms, extra)
	text = tostring(text or "")
	lang = lang or _G.currentGameLang or "ko"
	local key = lang .. (includeTerms and "\001" or "\002") .. text
	local entries = getLexicon(lang).entries
	if extra and #extra > 0 then
		key = key .. "\003" .. table.concat(extra, "\003")
		local merged = {}
		for _, e in ipairs(extra) do
			local es = tostring(e)
			if es ~= "" then
				merged[#merged + 1] = {
					kind = "term",
					low = textColor.lower(es),
					len = #es,
					leftCased = isCasedBoundary(es, true),
					rightCased = isCasedBoundary(es, false),
				}
			end
		end
		for _, e in ipairs(entries) do
			merged[#merged + 1] = e
		end
		entries = merged
	end
	if segmentCache[key] then
		return segmentCache[key]
	end
	local lowered = textColor.lower(text)
	local segs = {}
	local pos = 1
	local plainStart = 1
	local n = #text
	while pos <= n do
		local match = nil
		for _, entry in ipairs(entries) do
			if (includeTerms or entry.kind ~= "term")
				and lowered:sub(pos, pos + entry.len - 1) == entry.low
				and (not entry.leftCased or not isCasedAt(text, pos - 1))
				and (not entry.rightCased or not isCasedAt(text, pos + entry.len)) then
				match = entry
				break
			end
		end
		if match and match.kind == "plain" then
			pos = pos + match.len
		elseif match then
			if plainStart < pos then
				segs[#segs + 1] = { kind = "plain", text = text:sub(plainStart, pos - 1) }
			end
			segs[#segs + 1] = { kind = match.kind, grade = match.grade, text = text:sub(pos, pos + match.len - 1) }
			pos = pos + match.len
			plainStart = pos
		else
			local b = text:byte(pos)
			local step = b >= 240 and 4 or b >= 224 and 3 or b >= 192 and 2 or 1
			pos = pos + step
		end
	end
	if plainStart <= n then
		segs[#segs + 1] = { kind = "plain", text = text:sub(plainStart) }
	end
	if segmentCacheCount > 2000 then
		segmentCache = {}
		segmentCacheCount = 0
	end
	segmentCache[key] = segs
	segmentCacheCount = segmentCacheCount + 1
	return segs
end

function textColor.drawTerms(text, termColors, baseColor, drawFn)
	if not termColors then
		drawFn(text, baseColor)
		return
	end
	local pos = 1
	while pos <= #text do
		local bestStart, bestEnd, bestColor = nil, nil, nil
		for term, color in pairs(termColors) do
			local s, e = text:find(term, pos, true)
			if s and (not bestStart or s < bestStart or (s == bestStart and e > bestEnd)) then
				bestStart, bestEnd, bestColor = s, e, color
			end
		end
		if not bestStart then
			drawFn(text:sub(pos), baseColor)
			break
		end
		if pos < bestStart then
			drawFn(text:sub(pos, bestStart - 1), baseColor)
		end
		drawFn(text:sub(bestStart, bestEnd), {
			bestColor[1],
			bestColor[2],
			bestColor[3],
			(bestColor[4] or 1) * (baseColor[4] or 1),
		})
		pos = bestEnd + 1
	end
end

textColor.TERM_COLOR = { 1, 0.86, 0.45, 1 }
textColor.GRADES = { "normal", "advanced", "special", "rare", "legendary", "prism" }
textColor.lower = lowerText
textColor.resetLexicons = function()
	lexicons = {}
end
textColor.segments = segmentsText

function textColor.drawRich(text, x, y, opts)
	opts = opts or {}
	local g = love.graphics
	local font = opts.font or g.getFont()
	local scale = opts.scale or 1
	local measure = opts.measure or function(s)
		return font:getWidth(s) * scale
	end
	local bodyColor = opts.color or { 1, 1, 1, 1 }
	local bodyAlpha = bodyColor[4] or 1
	local gradeColors = (require("src.data.constants").unitGrades or {}).colors or {}
	local rarityText = require("src.ui.effects").rarity_text
	local cursorX = x
	local savedFont = g.getFont()
	g.setFont(font)
	local function drawSeg(segText, color)
		g.setColor(color[1], color[2], color[3], (color[4] or 1) * (color == bodyColor and 1 or bodyAlpha))
		g.print(segText, math.floor(cursorX), math.floor(y), 0, scale, scale)
		cursorX = cursorX + measure(segText)
	end
	for _, seg in ipairs(textColor.segments(text, opts.lang, opts.terms, opts.extra)) do
		if seg.kind == "grade" then
			local color = gradeColors[seg.grade] or bodyColor
			g.setColor(color[1], color[2], color[3], bodyAlpha)
			if not rarityText.draw(seg.text, math.floor(cursorX), math.floor(y), seg.grade, bodyAlpha, scale, scale, { font = font }) then
				g.print(seg.text, math.floor(cursorX), math.floor(y), 0, scale, scale)
			end
			cursorX = cursorX + measure(seg.text)
		elseif seg.kind == "term" then
			drawSeg(seg.text, opts.termColor or textColor.TERM_COLOR)
		elseif opts.numberColor then
			local segText = seg.text
			local i = 1
			while i <= #segText do
				local s, e = segText:find("%d+", i)
				if not s then
					drawSeg(segText:sub(i), bodyColor)
					break
				end
				if i < s then
					drawSeg(segText:sub(i, s - 1), bodyColor)
				end
				drawSeg(segText:sub(s, e), opts.numberColor)
				i = e + 1
			end
		else
			drawSeg(seg.text, bodyColor)
		end
	end
	g.setFont(savedFont)
	return cursorX - x
end


local sweepShaderCache = nil

local function getSweepShader()
	if sweepShaderCache ~= nil then
		return sweepShaderCache or nil
	end
	local ok, shader = pcall(love.graphics.newShader, [[
    extern number u_time;
    extern number u_cycle;
    extern number u_alpha;
    extern number u_width;
    extern vec3 u_tint;

    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      float mask = Texel(tex, tc).a;
      if (mask <= 0.001) return vec4(0.0);
      float width = max(0.001, u_width);
      float diagonal = tc.x + tc.y * 0.35;
      float center = fract(u_time / max(0.001, u_cycle)) * (1.35 + 2.0 * width) - width;
      float distanceToBand = abs(diagonal - center);
      float band = 1.0 - smoothstep(width * 0.15, width, distanceToBand);
      return vec4(u_tint, mask * color.a * clamp(u_alpha, 0.0, 1.0) * band * band);
    }
  ]])
	sweepShaderCache = ok and shader or false
	return sweepShaderCache or nil
end

local glyphCache = setmetatable({}, { __mode = "k" })

local function glyphCanvas(font, text)
	if not glyphCache[font] then
		glyphCache[font] = {}
	end
	local cache = glyphCache[font]
	if cache[text] then
		return cache[text]
	end
	local ok, cv = pcall(love.graphics.newCanvas, math.max(1, math.ceil(font:getWidth(text)) + 2), math.max(1, math.ceil(font:getHeight()) + 2), { dpiscale = 1 })
	if not ok or not cv then
		return nil
	end
	cv:setFilter("nearest", "nearest")
	local g = love.graphics
	g.push("all")
	g.origin()
	g.setCanvas(cv)
	g.clear(0, 0, 0, 0)
	g.setScissor()
	g.setStencilTest()
	g.setShader()
	g.setBlendMode("alpha", "alphamultiply")
	g.setColor(1, 1, 1, 1)
	g.setFont(font)
	g.print(text, 0, 0)
	g.pop()
	cache[text] = cv
	return cv
end

local unitNameSweep = {}

function unitNameSweep.draw(text, x, y, sx, sy, grade, alpha, font, now)
	if grade ~= "legendary" and grade ~= "prism" then
		return false
	end
	if tostring(text or "") == "" or (alpha or 1) <= 0 then
		return false
	end
	font = font or love.graphics.getFont()
	if not font then
		return false
	end
	local shader = getSweepShader()
	if not shader then
		return false
	end
	local canvas = glyphCanvas(font, text)
	if not canvas then
		return false
	end
	local g = love.graphics
	g.push("all")
	g.setShader(shader)
	g.setBlendMode("alpha", "alphamultiply")
	g.setColor(1, 1, 1, 1)
	shader:send("u_time", now or (love.timer and love.timer.getTime and love.timer.getTime()) or 0)
	shader:send("u_cycle", grade == "prism" and 3.6 or 4.4)
	shader:send("u_alpha", (grade == "prism" and 0.11 or 0.18) * (alpha or 1))
	shader:send("u_width", 0.18)
	shader:send("u_tint", grade == "prism" and { 0.94, 0.93, 1 } or { 1, 0.91, 0.67 })
	g.draw(canvas, x, y, 0, sx or 1, sy or sx or 1)
	g.pop()
	return true
end

local itemPanelStyle = {
	palettes = {
		U = {
			{ 0.43137254901960786, 0.5411764705882353, 0.43529411764705883 },
			{ 0.24313725490196078, 0.35294117647058826, 0.24705882352941178 },
		},
		R = {
			{ 0.30196078431372547, 0.4823529411764706, 0.8196078431372549 },
			{ 0.17647058823529413, 0.2901960784313726, 0.5490196078431373 },
		},
		L = {
			{ 0.7764705882352941, 0.5333333333333333, 0.30980392156862746 },
			{ 0.5568627450980392, 0.3607843137254902, 0.1803921568627451 },
		},
		stone = {
			{ 0.333, 0.396, 0.333 },
			{ 0.173, 0.227, 0.173 },
		},
	},
	shadows = {},
}

function itemPanelStyle.loadShadows(loader)
	for key, name in pairs({ L = "legend", R = "rare" }) do
		local img = loader("src/sprites/background/button/itempanelshadow" .. name .. ".png")
		img:setFilter("nearest", "nearest")
		itemPanelStyle.shadows[key] = img
	end
end

function itemPanelStyle.apply(shader, key, stone)
	local palette = itemPanelStyle.palettes[stone and "stone" or key]
	if not shader or not palette then
		return false
	end
	shader:send("cIn1", { 0.3843137254901961, 0.3333333333333333, 0.396078431372549 })
	shader:send("cIn2", { 0.2235294117647059, 0.17254901960784313, 0.22745098039215686 })
	shader:send("cOut1", palette[1])
	shader:send("cOut2", palette[2])
	love.graphics.setShader(shader)
	return true
end

function itemPanelStyle.applyShadow(shader, key)
	if not shader or key ~= "L" then
		return false
	end
	shader:send("cIn1", { 0.20392156862745098, 0.21568627450980393, 0.30980392156862746 })
	shader:send("cIn2", { 0.20392156862745098, 0.21568627450980393, 0.30980392156862746 })
	shader:send("cOut1", { 0.4392156862745098, 0.27450980392156865, 0.13725490196078433 })
	shader:send("cOut2", { 0.4392156862745098, 0.27450980392156865, 0.13725490196078433 })
	love.graphics.setShader(shader)
	return true
end

local starMaskImage = nil
local starGlowImage = nil
local starSweepShader = nil
local starGlowPalette = {
	{ 0.31, 0.78, 0.72 },
	{ 0.26, 0.75, 0.71 },
	{ 0.22, 0.72, 0.7 },
	{ 0.2, 0.69, 0.68 },
	{ 0.18, 0.66, 0.66 },
	{ 0.17, 0.63, 0.64 },
	{ 0.16, 0.6, 0.62 },
}

local awakeningStar = {
	mask = {
		{ 0, 0, 0, 1, 0, 0, 0 },
		{ 0, 0, 1, 1, 1, 0, 0 },
		{ 1, 1, 1, 1, 1, 1, 1 },
		{ 0, 1, 1, 1, 1, 1, 0 },
		{ 0, 0, 1, 1, 1, 0, 0 },
		{ 0, 1, 1, 0, 1, 1, 0 },
		{ 0, 1, 0, 0, 0, 1, 0 },
	},
}

local function ensureStarAssets()
	if starMaskImage then
		return
	end
	local data = love.image.newImageData(7, 7)
	for rowIdx, row in ipairs(awakeningStar.mask) do
		for colIdx, cell in ipairs(row) do
			if cell == 1 then
				local color = starGlowPalette[rowIdx]
				data:setPixel(colIdx - 1, rowIdx - 1, color[1], color[2], color[3], 1)
			end
		end
	end
	starMaskImage = love.graphics.newImage(data)
	starMaskImage:setFilter("nearest", "nearest")
	data:release()
	local glowData = love.image.newImageData(44, 44)
	for py = 0, 43 do
		for px = 0, 43 do
			local u = (px + 0.5) / 4 - 2
			local v = (py + 0.5) / 4 - 2
			local d2 = math.huge
			for rowIdx, row in ipairs(awakeningStar.mask) do
				for colIdx, cell in ipairs(row) do
					if cell == 1 then
						local dx = math.max(colIdx - 1 - u, 0, u - colIdx)
						local dy = math.max(rowIdx - 1 - v, 0, v - rowIdx)
						d2 = math.min(d2, dx * dx + dy * dy)
					end
				end
			end
			glowData:setPixel(px, py, 1, 1, 1, d2 < 4 and math.exp(-d2 / 0.72) or 0)
		end
	end
	starGlowImage = love.graphics.newImage(glowData)
	starGlowImage:setFilter("linear", "linear")
	glowData:release()
	local ok, shader = pcall(love.graphics.newShader, [[
    extern number u_center;
    extern number u_lift;
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 pixel = Texel(tex, tc);
      float diagonal = tc.x + tc.y * 0.35;
      float band = 1.0 - smoothstep(0.07, 0.32, abs(diagonal - u_center));
      vec3 base = pixel.rgb + vec3(0.35, 0.60, 0.65) * u_lift;
      vec3 sheen = mix(base, vec3(0.62, 0.98, 0.90), band * 0.78);
      return vec4(sheen, pixel.a) * color;
    }
  ]])
	starSweepShader = ok and shader or false
end

function awakeningStar.draw(x, y, scale, filled, fancy, alpha, now, color) -- [?] 5th param name uncertain; selects the pre-rendered glow/mask image path when true
	scale = math.max(1, math.floor((tonumber(scale) or 1) + 0.5))
	alpha = math.max(0, math.min(1, tonumber(alpha) or 1))
	local effAlpha = filled and alpha or alpha * 0.22
	if effAlpha == 0 then
		return
	end
	local g = love.graphics
	if filled and fancy then
		ensureStarAssets()
		local t = tonumber(now) or (love.timer and love.timer.getTime and love.timer.getTime() or 0)
		local pulse = 0.5 + 0.5 * math.sin(t * 1.2)
		g.push("all")
		g.setShader()
		g.setBlendMode("alpha", "alphamultiply")
		g.setColor(0.1, 0.85, 0.75, effAlpha * (0.16 + pulse * 0.07))
		g.draw(starGlowImage, x - 2 * scale, y - 2 * scale, 0, scale / 4, scale / 4)
		if starSweepShader then
			g.setShader(starSweepShader)
			starSweepShader:send("u_center", -0.3 + ((t % 4.4) - 0.65) / 1.65 * 1.95)
			starSweepShader:send("u_lift", 0.01 + pulse * 0.018)
		end
		g.setColor(1, 1, 1, effAlpha)
		g.draw(starMaskImage, x, y, 0, scale, scale)
		g.pop()
		return
	end
	if not color then
		g.setColor(1, 1, 1, effAlpha)
	else
		g.setColor(color[1], color[2], color[3], effAlpha * (color[4] or 1))
	end
	for rowIdx, row in ipairs(awakeningStar.mask) do
		for colIdx, cell in ipairs(row) do
			if cell == 1 then
				g.rectangle("fill", x + (colIdx - 1) * scale, y + (rowIdx - 1) * scale, scale, scale)
			end
		end
	end
end

local panelHoverMotion = {}

function panelHoverMotion.step(value, target, dt, opts)
	opts = opts or {}
	local rate
	if value < target then
		rate = opts.hoverLerpIn or 28
	else
		rate = opts.hoverLerpOut or 20
	end
	return value + (target - value) * math.min(math.max(0, dt or 0) * rate, 1)
end

function panelHoverMotion.shift(amount, opts)
	return math.floor((opts and opts.hoverShiftLeftPx or 4) * amount + 0.5)
end

function panelHoverMotion.appear(state, key, now)
	local fc = rawget(_G, "frameCount")
	local reset
	if type(fc) ~= "number" then
		reset = not state.lastDraw or (now - state.lastDraw > 0.5)
	else
		reset = not state.lastFrame or (fc - state.lastFrame > 1)
	end
	if state.key ~= key or reset then
		state.t0 = now
		state.key = key
	end
	state.lastFrame = fc
	state.lastDraw = now
	local p = 1 - (1 - math.max(0, math.min(1, (now - (state.t0 or now)) / 0.14))) ^ 3
	return p, math.floor(6 * (1 - p) + 0.5)
end

local DENY_WINDOW = 0.45
local COUNTER_WINDOW = 0.7
local LABEL_WINDOW = 0.95

local function shopNow()
	return love.timer and love.timer.getTime and love.timer.getTime() or 0
end

local function heartColor(ctx)
	local color = ctx and ctx.heartNumber and ctx.heartNumber.color
	return color and color[1] or 1, color and color[2] or 0.5215686274509804, color and color[3] or 0.5215686274509804
end

local function denyInfo(ctx)
	local info = ctx and ctx._shopFundsDeny
	if not info then
		return nil
	end
	return shopNow() - (info.t0 or 0), info
end

local function denyFade(elapsed, dur)
	if not elapsed or elapsed < 0 or dur <= elapsed then
		return 0
	end
	if elapsed < 0.08 then
		return elapsed / 0.08
	end
	local v = 1 - (elapsed - 0.08) / (dur - 0.08)
	return v * v
end

local function findItemShopSlotRect(ctx, key)
	local renderMod = package.loaded["src.ui.render"]
	local rects = renderMod and renderMod.getItemShopSlotRects and renderMod.getItemShopSlotRects(ctx, rawget(_G, "loadedAssets")) or {}
	for _, rect in ipairs(rects) do
		if rect.kind .. rect.index == key then
			return rect
		end
	end
	return nil
end

local shopFunds = {}

function shopFunds.balance(ctx)
	local jungsu = rawget(_G, "jungsu")
	if type(jungsu) == "number" then
		return jungsu
	end
	return tonumber(ctx and (ctx.jungsuBalanceTarget or ctx.jungsuBalance)) or 0
end

function shopFunds.isShort(ctx, price)
	local p = tonumber(price)
	return p ~= nil and p > 0 and shopFunds.balance(ctx) < p
end

function shopFunds.deny(ctx, key)
	if not ctx then
		return
	end
	ctx._shopFundsDeny = { key = key, t0 = shopNow() }
end

function shopFunds.setPriceColor(ctx, key, price, baseColor)
	local g = love.graphics
	if not shopFunds.isShort(ctx, price) then
		g.setColor(baseColor[1] or 1, baseColor[2] or 1, baseColor[3] or 1, baseColor[4] or 1)
		return false
	end
	local r, gg, b = heartColor(ctx)
	local elapsed, info = denyInfo(ctx)
	local fade = info and info.key == key and denyFade(elapsed, DENY_WINDOW) or 0
	g.setColor(r + (1 - r) * fade, gg + (0.86 - gg) * fade, b + (0.8 - b) * fade, baseColor[4] or 1)
	return true
end

function shopFunds.counter(ctx, r, g, b)
	local elapsed = denyInfo(ctx)
	if not elapsed or COUNTER_WINDOW <= elapsed then
		return r, g, b, 0
	end
	local fade = denyFade(elapsed, COUNTER_WINDOW)
	local hr, hg, hb = heartColor(ctx)
	local shake = 0
	if elapsed < 0.3 then
		shake = math.floor(math.sin(elapsed * 13 * math.pi * 2) * 2 * (1 - elapsed / 0.3) + 0.5)
	end
	return r + (hr - r) * fade, g + (hg - g) * fade, b + (hb - b) * fade, shake
end

function shopFunds.drawLabel(ctx)
	local elapsed, info = denyInfo(ctx)
	if not elapsed or not info or LABEL_WINDOW <= elapsed or not ctx or not ctx._shopMode then
		return
	end
	local rect = findItemShopSlotRect(ctx, info.key)
	if not rect then
		return
	end
	local font = (ctx.itemShop and ctx.itemShop.itemLayout or {}).nameFont
	local text = require("src.data.language").getText("shop_not_enough_essence", rawget(_G, "currentGameLang") or "ko")
	local alpha = 1
	if elapsed < 0.1 then
		alpha = elapsed / 0.1
	elseif elapsed > LABEL_WINDOW - 0.3 then
		alpha = (LABEL_WINDOW - elapsed) / 0.3
	end
	local rise = math.min(1, elapsed / 0.5)
	local lift = math.floor(6 * (1 - (1 - rise) * (1 - rise) * (1 - rise)) + 0.5)
	local g = love.graphics
	local savedFont = g.getFont()
	if font then
		g.setFont(font)
	end
	local curFont = g.getFont()
	local textW = curFont:getWidth(text)
	local vw = ctx and ctx.virtual and ctx.virtual.W or 640
	local x = math.max(2, math.min(vw - textW - 2, math.floor(rect.x + rect.w / 2 - textW / 2 + 0.5)))
	local y = math.floor(rect.y - curFont:getHeight() - 1 - lift + 0.5)
	g.setColor(0.10980392156862745, 0.0784313725490196, 0.12156862745098039, alpha)
	for dy = -1, 1 do
		for dx = -1, 1 do
			if dx ~= 0 or dy ~= 0 then
				g.print(text, x + dx, y + dy)
			end
		end
	end
	local hr, hg, hb = heartColor(ctx)
	g.setColor(hr, hg, hb, alpha)
	g.print(text, x, y)
	g.setColor(1, 1, 1, 1)
	if savedFont then
		g.setFont(savedFont)
	end
end


local textFit = {}
local fitCache = setmetatable({}, { __mode = "k" })
local softHyphen = "\194\173"

local function stripSoftHyphens(s)
	local stripped = s:gsub(softHyphen, "")
	return stripped
end

local function isCJK(lang)
	if lang == "ja" then
		return true
	end
	return require("src.data.font_resolver").isChinese(lang)
end

local smallFontCache = {}

local function smallFont(lang, baseFont)
	lang = lang or _G.currentGameLang or "ko"
	local resolver = require("src.data.font_resolver")
	local shadow = baseFont and resolver.styleOf(baseFont) == "shadow"
	local key = lang .. (shadow and ":ws" or ":w")
	local entry = smallFontCache[key]
	if entry == nil then
		entry = false
		if not resolver.isChinese(lang) then
			local path = resolver.resolve(shadow and "src/data/font/Galmuri7WS.fnt" or "src/data/font/Galmuri7W.fnt", lang)
			local ok, font = pcall(love.graphics.newFont, path)
			if ok and font then
				font:setFilter("nearest", "nearest")
				resolver.attachFallbacks(font, path)
				entry = { font = font, scale = font:getHeight() >= 12 and 0.5 or 1 }
			end
		end
		smallFontCache[key] = entry
	end
	if not entry then
		return nil
	end
	return entry.font, entry.scale
end

textFit.smallFont = smallFont

local function splitTitleLines(text, maxW, measure, lang)
	if isCJK(lang) then
		local lines = textWrap.wrap(stripSoftHyphens(text), maxW, measure)
		if #lines > 2 then
			return nil
		end
		return lines
	end
	local words = {}
	for word in text:gmatch("%S+") do
		words[#words + 1] = word
	end
	local function pairScore(a, b)
		local wa = measure(a)
		local wb = measure(b)
		if wa > maxW or wb > maxW then
			return nil
		end
		return math.max(wa, wb)
	end
	local bestScore, bestPair, slashPair = nil, nil, nil
	for i = 1, #words - 1 do
		local left = stripSoftHyphens(table.concat(words, " ", 1, i))
		local right = stripSoftHyphens(table.concat(words, " ", i + 1))
		local score = pairScore(left, right)
		if score then
			if words[i]:sub(-1) == "/" and not slashPair then
				slashPair = { left, right }
			end
			if not bestScore or score < bestScore then
				bestPair = { left, right }
				bestScore = score
			end
		end
	end
	if slashPair or bestPair then
		return slashPair or bestPair
	end
	for wi, word in ipairs(words) do
		local pos = 1
		while true do
			local s, e = word:find(softHyphen, pos, true)
			if not s then
				break
			end
			local left = table.concat(words, " ", 1, wi - 1)
			local right = table.concat(words, " ", wi + 1)
			local candLeft = stripSoftHyphens((left == "" and "" or left .. " ") .. word:sub(1, s - 1)) .. "-"
			local candRight = stripSoftHyphens(word:sub(e + 1) .. (right == "" and "" or " " .. right))
			local score = pairScore(candLeft, candRight)
			if score and (not bestScore or score < bestScore) then
				bestPair = { candLeft, candRight }
				bestScore = score
			end
			pos = e + 1
		end
	end
	return bestPair
end

local function fitWrap(text, maxW, font, scale, maxLines, lang)
	local function measure(s)
		return math.ceil(font:getWidth(s) * scale)
	end
	local stripped = stripSoftHyphens(text)
	if measure(stripped) <= maxW then
		return { stripped }
	end
	if maxLines < 2 then
		return nil
	end
	return splitTitleLines(text, maxW, measure, lang)
end

function textFit.fit(text, maxW, font, opts)
	opts = opts or {}
	text = tostring(text or "")
	maxW = math.max(1, math.floor(tonumber(maxW) or 1))
	local maxLines = opts.maxLines or 1
	local lang = opts.lang or _G.currentGameLang or "ko"
	local baseScale = tonumber(opts.scale) or 1
	local steps = opts.steps
	local maxH = tonumber(opts.maxH)
	local allowSmall = opts.allowSmall ~= false
	if not fitCache[font] then
		fitCache[font] = {}
	end
	local cache = fitCache[font]
	local key = text .. "\000" .. maxW .. "\000" .. maxLines .. "\000" .. lang .. "\000" .. baseScale .. "\000" .. (steps and table.concat(steps, ",") or "") .. "\000" .. tostring(maxH) .. (allowSmall and "" or "\000nosmall")
	local result = cache[key]
	if result then
		return result
	end
	local scales = { baseScale }
	for _, s in ipairs(steps or {}) do
		scales[#scales + 1] = s
	end
	local function heightFits(f, sc, lineCount)
		if not maxH then
			return true
		end
		return math.ceil(f:getHeight() * sc) * lineCount + (lineCount - 1) * 2 <= maxH
	end
	for lineCount = 1, math.min(2, maxLines) do
		for _, sc in ipairs(scales) do
			local lines = nil
			if heightFits(font, sc, lineCount) then
				lines = fitWrap(text, maxW, font, sc, lineCount, lang)
			end
			if lines and heightFits(font, sc, #lines) then
				result = { font = font, scale = sc, lines = lines }
				break
			end
		end
		if result then
			break
		end
	end
	if not result and allowSmall then
		local sf, ss = textFit.smallFont(lang, font)
		local lines = nil
		if sf and sf ~= font then
			lines = fitWrap(text, maxW, sf, ss, maxLines, lang)
		end
		if lines then
			result = { small = true, font = sf, scale = ss, lines = lines }
		end
	end
	result = result or { scroll = true, scale = 1, font = font, lines = { stripSoftHyphens(text) } }
	local w = 0
	for _, line in ipairs(result.lines) do
		w = math.max(w, math.ceil(result.font:getWidth(line) * result.scale))
	end
	result.width = math.min(w, maxW)
	result.maxW = maxW
	cache[key] = result
	return result
end

function textFit.titleLines(text, maxW, measure, opts)
	opts = opts or {}
	local tailW = tonumber(opts.tailW) or 0
	local lang = opts.lang or _G.currentGameLang or "ko"
	text = tostring(text or "")
	local stripped = stripSoftHyphens(text)
	local function finish(lines)
		local w = 0
		for i, line in ipairs(lines) do
			w = math.max(w, measure(line) + (i == #lines and tailW or 0))
		end
		return lines, math.ceil(w)
	end
	if measure(stripped) + tailW <= maxW then
		return finish({ stripped })
	end
	local cjk = isCJK(lang)
	local words = {}
	for word in text:gmatch("%S+") do
		words[#words + 1] = word
	end
	if not cjk then
		local bestScore, bestPair = nil, nil
		for i = 1, #words - 1 do
			local left = stripSoftHyphens(table.concat(words, " ", 1, i))
			local right = stripSoftHyphens(table.concat(words, " ", i + 1))
			local wLeft = measure(left)
			local wRight = measure(right) + tailW
			if wLeft <= maxW and wRight <= maxW then
				if words[i]:sub(-1) == "/" then
					return finish({ left, right })
				end
				local score = math.max(wLeft, wRight) + (stripSoftHyphens(words[i]):match("^[%z\001-\127\194-\244][\128-\191]*$") ~= nil and 100000 or 0)
				if not bestScore or score < bestScore then
					bestPair = { left, right }
					bestScore = score
				end
			end
		end
		if bestPair then
			return finish(bestPair)
		end
	end
	local effW = maxW
	if not cjk then
		for _, word in ipairs(words) do
			effW = math.max(effW, measure(stripSoftHyphens(word)))
		end
	end
	local lines = textWrap.wrap(stripped, effW, measure)
	local last = lines[#lines]
	if tailW > 0 and last and effW < measure(last) + tailW then
		local head, tail = last:match("^(.*%S)%s+(%S+)$")
		if head then
			lines[#lines] = head
			lines[#lines + 1] = tail
		end
	end
	return finish(lines)
end

function textFit.draw(fit, x, y, w, h, opts)
	opts = opts or {}
	local g = love.graphics
	local savedFont = g.getFont()
	local font = fit.font
	local scale = fit.scale or 1
	g.setFont(font)
	local lineH = math.ceil(font:getHeight() * scale)
	local step = lineH + (opts.lineGap or 2)
	local totalH = lineH + (#fit.lines - 1) * step
	local topY = y + math.floor((h - totalH) * 0.5 + 0.5) + (opts.dy or 0)
	if fit.small then
		topY = topY + 1
	end
	if fit.scroll then
		local inset = opts.scrollInset or 0
		fit.scrollState = scrollingText.drawHorizontal(fit.scrollState, opts.key or fit.lines[1], fit.lines[1], x + inset, topY, w - inset * 2, lineH * 2, {
			font = font,
			inkTop = math.ceil(lineH * 0.75),
		})
	else
		for i, line in ipairs(fit.lines) do
			local lw = math.ceil(font:getWidth(line) * scale)
			local lx = x
			if opts.align == "center" then
				lx = x + math.floor((w - lw) * 0.5 + 0.5)
			elseif opts.align == "right" then
				lx = x + w - lw
			end
			g.print(line, lx, topY + (i - 1) * step, 0, scale, scale)
		end
	end
	if savedFont then
		g.setFont(savedFont)
	end
end

function textFit.fitBlock(text, maxW, maxH, font, opts)
	opts = opts or {}
	text = stripSoftHyphens(tostring(text or ""))
	maxW = math.max(1, math.floor(maxW))
	maxH = math.max(1, math.floor(maxH))
	local lang = opts.lang or _G.currentGameLang or "ko"
	local baseLineH = font:getHeight()
	local lineH = opts.lineH or baseLineH + 2
	local inkBottom = math.max(0, tonumber(opts.inkBottomPx) or 0)
	if not fitCache[font] then
		fitCache[font] = {}
	end
	local cache = fitCache[font]
	local key = "block\000" .. text .. "\000" .. maxW .. "\000" .. maxH .. "\000" .. lineH .. "\000" .. lang .. "\000" .. tostring(opts.wrap) .. "\000" .. tostring(opts.allowSmall ~= false) .. "\000" .. tostring(opts.inkBottomPx)
	local result = cache[key]
	if result then
		return result
	end
	local function wrapWith(f, sc)
		if opts.wrap then
			return opts.wrap(text, maxW, { font = f, scale = sc })
		end
		return textWrap.wrap(text, maxW, function(s)
			return math.ceil(f:getWidth(s) * sc)
		end)
	end
	local lines = wrapWith(font, 1)
	if (#lines - 1) * lineH + baseLineH + inkBottom <= maxH then
		result = { scale = 1, font = font, lines = lines, lineH = lineH }
	elseif opts.allowSmall ~= false then
		local sf, ss = textFit.smallFont(lang, font)
		if sf and sf ~= font then
			local smallLineH = math.ceil(sf:getHeight() * ss)
			local smallStep = smallLineH + math.max(1, lineH - baseLineH)
			local smallLines = wrapWith(sf, ss)
			if (#smallLines - 1) * smallStep + smallLineH + inkBottom * ss + 1 <= maxH then
				result = { small = true, font = sf, scale = ss, lines = smallLines, lineH = smallStep }
			end
		end
	end
	result = result or { scroll = true, scale = 1, font = font, lines = lines, lineH = lineH, text = text }
	result.wrap = opts.wrap
	if opts.inkBottomPx ~= nil then
		result.inkBottomPx = inkBottom
	end
	cache[key] = result
	return result
end

function textFit.drawBlock(fit, x, y, w, h, opts)
	opts = opts or {}
	local g = love.graphics
	local savedFont = g.getFont()
	local result = nil
	g.setFont(fit.font)
	if fit.scroll then
		local fontH = fit.font:getHeight()
		local cr, cg, cb, ca = g.getColor()
		local state = fit.scrollState
		if opts.manual then
			state = opts.scrollState
		end
		result = scrollingText.draw(state, opts.key or fit.text, fit.text, x, y, w, h, {
			font = fit.font,
			lineGapPx = fit.lineH - fontH,
			width = w,
			manual = opts.manual,
			wholeLines = opts.wholeLines,
			offset = opts.offset,
			speedPxPerSec = opts.speedPxPerSec,
			topHoldSec = opts.topHoldSec,
			bottomHoldSec = opts.bottomHoldSec,
			bodyColor = { cr, cg, cb, ca },
			inkBottomPx = opts.inkBottomPx or fit.inkBottomPx or 1,
			wrap = fit.wrap or function(text2, width)
				return textWrap.wrap(text2, width, function(s)
					return fit.font:getWidth(s)
				end)
			end,
			draw = opts.draw or function(text2, lx, ly, drawOpts)
				local c = drawOpts.bodyColor
				g.setColor(c[1], c[2], c[3], c[4])
				g.print(text2, lx, ly)
			end,
		})
		if not opts.manual then
			fit.scrollState = result
		end
		g.setColor(cr, cg, cb, ca)
	else
		local topY = y + (fit.small and 1 or 0)
		for i, line in ipairs(fit.lines) do
			if opts.draw then
				local cr, cg, cb, ca = g.getColor()
				opts.draw(line, x, topY + (i - 1) * fit.lineH, {
					font = fit.font,
					scale = fit.scale,
					width = w,
					bodyColor = { cr, cg, cb, ca },
				})
				g.setColor(cr, cg, cb, ca)
			else
				g.print(line, x, topY + (i - 1) * fit.lineH, 0, fit.scale, fit.scale)
			end
		end
	end
	if savedFont then
		g.setFont(savedFont)
	end
	return result
end

local function codepointUpper(cp)
	if cp >= 97 and cp <= 122 then
		return cp - 32
	end
	if cp >= 224 and cp <= 254 and cp ~= 247 then
		return cp - 32
	end
	if cp == 255 then
		return 376
	end
	if cp == 305 then
		return 73
	end
	if cp == 383 then
		return 83
	end
	if cp >= 256 and cp <= 382 then
		local lowerEven = (cp >= 313 and cp <= 328) or cp >= 377
		if cp == 312 or cp == 329 then
			return cp
		end
		if lowerEven then
			return cp % 2 == 0 and cp - 1 or cp
		end
		return cp % 2 == 1 and cp - 1 or cp
	end
	if cp >= 1072 and cp <= 1103 then
		return cp - 32
	end
	if cp >= 1104 and cp <= 1119 then
		return cp - 80
	end
	return cp
end

local function utf8Encode(cp)
	if cp < 128 then
		return string.char(cp)
	end
	if cp < 2048 then
		return string.char(192 + math.floor(cp / 64), 128 + cp % 64)
	end
	return string.char(224 + math.floor(cp / 4096), 128 + math.floor(cp / 64) % 64, 128 + cp % 64)
end

local function upperUnit(unit)
	local b1, b2, b3 = unit:byte(1, 3)
	local cp = b1
	if b1 >= 128 and b1 < 224 and b2 then
		cp = (b1 - 192) * 64 + (b2 - 128)
	elseif b1 >= 224 and b1 < 240 and b3 then
		cp = ((b1 - 224) * 64 + (b2 - 128)) * 64 + (b3 - 128)
	elseif b1 >= 128 then
		return unit
	end
	if cp == 223 then
		return "SS"
	end
	local up = codepointUpper(cp)
	if up ~= cp then
		return utf8Encode(up)
	end
	return unit
end

local upperCache = {}
local upperCacheTr = {}

function textFit.upper(text, lang)
	text = tostring(text or "")
	lang = lang or rawget(_G, "currentGameLang")
	local turkish = lang == "tr"
	local cache = turkish and upperCacheTr or upperCache
	local cached = cache[text]
	if cached then
		return cached
	end
	local s = text
	if turkish then
		s = text:gsub("i", "İ")
	end
	s = s:gsub(unitPattern, upperUnit)
	cache[text] = s
	return s
end


local CB_SEG = 21
local CB_TILE_X = 15
local CB_TILE = 6
local CB_EXTRA_BASE = 31
local coreButtonQuadCache = setmetatable({}, { __mode = "k" })

local coreButton = {}

function coreButton.draw(img, x, y, scale, extra)
	extra = extra or 0
	if extra <= 0 then
		love.graphics.draw(img, x, y, 0, scale, scale)
		return
	end
	local iw, ih = img:getDimensions()
	if not coreButtonQuadCache[img] then
		coreButtonQuadCache[img] = {}
	end
	local cache = coreButtonQuadCache[img]
	local function quadFor(qx, qw)
		local key = qx * 100 + qw
		if not cache[key] then
			cache[key] = love.graphics.newQuad(qx, 0, qw, ih, iw, ih)
		end
		return cache[key]
	end
	local g = love.graphics
	g.draw(img, quadFor(0, CB_SEG), x, y, 0, scale, scale)
	local cx = x + CB_SEG * scale
	local remaining = extra
	while remaining > 0 do
		local chunk = math.min(CB_TILE, remaining)
		g.draw(img, quadFor(CB_TILE_X, chunk), cx, y, 0, scale, scale)
		remaining = remaining - chunk
		cx = cx + chunk * scale
	end
	g.draw(img, quadFor(CB_SEG, iw - CB_SEG), cx, y, 0, scale, scale)
end

function coreButton.sourceX(x, extra)
	extra = extra or 0
	if extra <= 0 or x < CB_SEG then
		return x
	end
	if x < CB_SEG + extra then
		return CB_TILE_X + (x - CB_SEG) % CB_TILE
	end
	return x - extra
end

function coreButton.extraFor(w, scale)
	scale = scale or 1
	return math.max(0, math.ceil((w + 16 - CB_EXTRA_BASE * scale) / scale))
end

local plaqueCache = setmetatable({}, { __mode = "k" })
local plaqueQuadCache = setmetatable({}, { __mode = "k" })

local titlePlaque = {}
titlePlaque.PAPER_W = 84
titlePlaque.PAPER_X = 19

function titlePlaque.fit(text, font, lang)
	text = tostring(text or "")
	lang = lang or _G.currentGameLang or "ko"
	if not plaqueCache[font] then
		plaqueCache[font] = {}
	end
	local cache = plaqueCache[font]
	local key = lang .. "\000" .. text
	local entry = cache[key]
	if entry then
		return entry[1], entry[2], entry[3]
	end
	local usedFont = font
	local usedScale = 1
	local textW = font:getWidth(text)
	if 120 < textW + 8 * 2 - 84 then
		local sf, ss = textFit.smallFont(lang, font)
		if sf and sf ~= font then
			textW = math.ceil(sf:getWidth(text) * ss)
			usedScale = ss
			usedFont = sf
		end
	end
	local width = math.max(0, textW + 8 * 2 - 84)
	width = width + width % 2
	local record = { width, usedFont, usedScale }
	cache[key] = record
	return width, usedFont, usedScale
end

function titlePlaque.draw(img, quad, rect, sx, sy, extra)
	extra = extra or 0
	local g = love.graphics
	if extra <= 0 then
		g.draw(img, quad, rect.x * sx, rect.y * sy, 0, sx, sy)
		return
	end
	local midX = rect.x + 60
	local entry = plaqueQuadCache[img]
	local key = rect.x .. ":" .. rect.y .. ":" .. rect.w .. ":" .. rect.h
	if not entry or entry.key ~= key then
		entry = {
			key = key,
			left = g.newQuad(rect.x, rect.y, 60, rect.h, rect.iw, rect.ih),
			mid = g.newQuad(midX, rect.y, 1, rect.h, rect.iw, rect.ih),
			right = g.newQuad(midX + 1, rect.y, rect.x + rect.w - midX - 1, rect.h, rect.iw, rect.ih),
		}
		plaqueQuadCache[img] = entry
	end
	local half = extra / 2
	local topY = rect.y * sy
	g.draw(img, entry.left, rect.x * sx - half, topY, 0, sx, sy)
	g.draw(img, entry.mid, midX * sx - half, topY, 0, sx + extra, sy)
	g.draw(img, entry.right, (midX + 1) * sx + half, topY, 0, sx, sy)
end

local ropeButton = {}

function ropeButton.bounds(img, x, y, scale, padPx, anim)
	scale = scale or 1
	local amp = 0
	if anim and anim.enabled ~= false and (tonumber(anim.periodSec) or 0) > 0 then
		amp = math.ceil(math.abs(tonumber(anim.amplitudePx) or 0))
	end
	local pad = math.ceil(math.max(0, tonumber(padPx) or 6))
	return x, y - amp, img:getWidth() * scale, img:getHeight() * scale + amp * 2 + pad, amp, pad
end

function ropeButton.hit(img, idata, mx, my, x, y, scale, padPx, anim)
	if not img then
		return false
	end
	scale = scale or 1
	if scale <= 0 then
		return false
	end
	local bx, by, bw, bh, amp, pad = ropeButton.bounds(img, x, y, scale, padPx, anim)
	if mx < bx or mx >= bx + bw or my < by or my >= by + bh then
		return false
	end
	if not idata then
		return true
	end
	local px = math.floor((mx - x) / scale)
	local rowTop = math.max(0, math.floor((my - y - amp - pad) / scale))
	local rowBot = math.min(idata:getHeight() - 1, math.floor((my - y + amp) / scale))
	if idata:getWidth() <= px then
		return false
	end
	for row = rowTop, rowBot do
		local _, _, _, a = idata:getPixel(px, row)
		if (a or 0) > 0.05 then
			return true
		end
	end
	return false
end

local origNewShader = nil
local shaderCollecting = false
local shaderQueue = {}
local warmedSet = {}
local idleCooldown = 0

local function processShaderQueue(queue)
	if not (love and love.graphics and love.graphics.newCanvas and love.graphics.push) or #queue == 0 then
		return 0
	end
	local g = love.graphics
	local count = 0
	pcall(function()
		local canvas = g.newCanvas(8, 8)
		local data = love.image.newImageData(1, 1)
		data:setPixel(0, 0, 1, 1, 1, 1)
		local img = g.newImage(data)
		g.push("all")
		g.setCanvas(canvas)
		g.origin()
		g.setScissor()
		for _, shader in ipairs(queue) do
			if pcall(g.setShader, shader) and pcall(g.draw, img, 0, 0, 0, 8, 8) then
				count = count + 1
			end
		end
		pcall(g.setShader)
		g.pop()
	end)
	return count
end

local function tryWarm(name, warmFn, ...)
	if warmedSet[name] then
		return false
	end
	if type(warmFn) ~= "function" then
		return false
	end
	warmedSet[name] = true
	local collected = {}
	local g = love.graphics
	local orig = g.newShader
	g.newShader = function(...)
		local shader = orig(...)
		if shader then
			collected[#collected + 1] = shader
		end
		return shader
	end
	pcall(warmFn, ...)
	g.newShader = orig
	processShaderQueue(collected)
	idleCooldown = 12
	return true
end

local shaderWarmup = {}

function shaderWarmup.begin()
	if origNewShader or not love or not love.graphics or not love.graphics.newShader then
		return false
	end
	origNewShader = love.graphics.newShader
	shaderQueue = {}
	shaderCollecting = true
	love.graphics.newShader = function(...)
		local shader = origNewShader(...)
		if shaderCollecting and shader then
			shaderQueue[#shaderQueue + 1] = shader
		end
		return shader
	end
	return true
end

function shaderWarmup.finish(extraFns)
	for _, fn in ipairs(extraFns or {}) do
		if type(fn) == "function" then
			pcall(fn)
		end
	end
	shaderCollecting = false
	local queue = shaderQueue
	shaderQueue = {}
	return processShaderQueue(queue)
end

function shaderWarmup.idle(ctx)
	if type(ctx) ~= "table" or ctx.mode == "battle" or ctx.gameOver or not love or not love.graphics or not love.graphics.newShader then
		return false
	end
	if idleCooldown > 0 then
		idleCooldown = idleCooldown - 1
		return false
	end
	local effects = package.loaded["src.ui.effects"]
	if type(effects) ~= "table" then
		return false
	end
	if tryWarm("wave banner", effects.wave_banner and effects.wave_banner.warm) then
		return true
	end
	local hasQuake, hasLife, hasAngel = false, false, false
	local angelBasic = type(package.loaded["src.game.unit_abilities"]) == "table" and package.loaded["src.game.unit_abilities"].angel_basic or nil
	for _, unit in ipairs(ctx.rosterUnits or {}) do
		if type(unit) == "table" then
			for _, imp in pairs(type(unit.imprints) == "table" and unit.imprints or {}) do
				if type(imp) == "table" then
					if imp.id == "earthquake" then
						hasQuake = true
					elseif imp.id == "lifesteal" then
						hasLife = true
					end
				end
			end
			if angelBasic and angelBasic.matches(unit) and not angelBasic.limit(unit) then
				hasAngel = true
			end
		end
	end
	local stage = tonumber(ctx.stage or ctx.currentStage or ctx.selectedStage) or 1
	if hasQuake and tryWarm("earthquake " .. tostring(stage), effects.earthquake and effects.earthquake.warm, ctx) then
		return true
	end
	if hasLife and tryWarm("lifesteal", effects.lifesteal and effects.lifesteal.warm) then
		return true
	end
	if hasAngel and tryWarm("heavens judgment", effects.heavens_judgment and effects.heavens_judgment.warm) then
		return true
	end
	local endlessLook = effects.endless_look
	if type(endlessLook) == "table" and type(ctx.endless) == "table" then
		if endlessLook.prepare and endlessLook.prepare(ctx) then
			idleCooldown = 2
			return true
		end
		if (tonumber(ctx.wave and ctx.wave.id) or 0) >= 89 and tryWarm("endless bosses", endlessLook.warm) then
			return true
		end
	end
	return false
end

local inkCache = setmetatable({}, { __mode = "k" })

local function inkMeasure(key1, key2, w, h, drawFn)
	if not inkCache[key1] then
		inkCache[key1] = {}
	end
	local cache = inkCache[key1]
	local entry = cache[key2]
	if entry ~= nil then
		return entry or nil
	end
	local g = love.graphics
	local ok, cv = pcall(g.newCanvas, math.max(1, w), math.max(1, h))
	local result = nil
	if ok and cv then
		g.push("all")
		g.setCanvas(cv)
		g.clear(0, 0, 0, 0)
		g.origin()
		g.setColor(1, 1, 1, 1)
		pcall(drawFn)
		g.setCanvas()
		g.pop()
		local ok2, data = pcall(cv.newImageData, cv)
		if ok2 and data then
			local l, t, r, b = nil, nil, nil, nil
			local bl, bt, br, bb = nil, nil, nil, nil
			for py = 0, data:getHeight() - 1 do
				for px = 0, data:getWidth() - 1 do
					local pr, pg, pb, pa = data:getPixel(px, py)
					if pa > 0 then
						l = l and math.min(l, px) or px
						r = r and math.max(r, px) or px
						if not t then
							t = py
						end
						b = py
						if math.max(pr, pg, pb) * pa > 0.6 then
							bl = bl and math.min(bl, px) or px
							br = br and math.max(br, px) or px
							if not bt then
								bt = py
							end
							bb = py
						end
					end
				end
			end
			if l then
				result = { l = l, t = t, r = r, b = b }
				local bright = nil
				if bl then
					bright = { l = bl, t = bt, r = br, b = bb }
				end
				result.bright = bright or result
			end
			data:release()
		end
		cv:release()
	end
	cache[key2] = result
	return result or nil
end

local ink = {}

function ink.text(font, text)
	if not font then
		return nil
	end
	text = tostring(text or "")
	if text == "" then
		return nil
	end
	return inkMeasure(font, text, math.ceil(font:getWidth(text)) + 4, math.ceil(font:getHeight()) * 2 + 4, function()
		love.graphics.setFont(font)
		love.graphics.print(text, 0, 0)
	end)
end

function ink.image(img)
	if not img then
		return nil
	end
	return inkMeasure(img, "image", img:getWidth(), img:getHeight(), function()
		love.graphics.draw(img, 0, 0)
	end)
end

function ink.centreX(entry, x, w)
	return math.floor(x + (w - 1) / 2 - (entry.l + entry.r) / 2 + 0.5)
end

return {
	shadow = shadow,
	progress_bar = progressBar,
	count_impact = countImpact,
	popup_text = popupText,
	core_inventory_hit = coreInvHit,
	fps_counter = fpsCounter,
	sprite_anchor = spriteAnchor,
	core_rim = coreRim,
	faction_badge = factionBadge,
	smooth_scroll = smoothScroll,
	scrolling_text = scrollingText,
	item_target_badge = itemTargetBadge,
	vertical_gradient = verticalGradient,
	text_wrap = textWrap,
	text_color = textColor,
	unit_name_sweep = unitNameSweep,
	item_panel_style = itemPanelStyle,
	awakening_star = awakeningStar,
	panel_hover_motion = panelHoverMotion,
	shop_funds = shopFunds,
	text_fit = textFit,
	core_button = coreButton,
	title_plaque = titlePlaque,
	rope_button = ropeButton,
	shader_warmup = shaderWarmup,
	ink = ink,
}
