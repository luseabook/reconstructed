-- src/ui/config.lua
-- Reconstructed from LuaJIT bytecode (iOS build).
--
-- Central UI configuration module. Requiring it installs (once) the
-- Chinese mixed-font print/printf wrappers: love.graphics.print and
-- love.graphics.printf are wrapped so that, when a registered font has a
-- Latin fallback font, text is drawn run-by-run with the proper font per
-- run, optionally with a shadow / stroke text effect style.
-- config.init() builds and returns the big configuration table.

if jit then
	jit.off(true, true)
end

local constants = require("src.data.constants")
local fontResolver = require("src.data.font_resolver")

local config = {}

local CHINESE_FONT_PATH = "src/data/font/Chinese/arkpixel10.ttf"
local HINTING = "normal"

;(function()
	if _G.__slotboundChineseFontShadowInstalled then
		return
	end

	_G.__slotboundChineseFontShadowInstalled = true

	local styleRegistry = setmetatable({}, { __mode = "k" })
	local latinFallbacks = setmetatable({}, { __mode = "k" })
	local widthCache = setmetatable({}, { __mode = "k" })
	local wrapCache = setmetatable({}, { __mode = "k" })

	_G.__slotboundChineseShadowFonts = styleRegistry
	_G.__slotboundChineseLatinFallbackFonts = latinFallbacks

	local defaultShadowStyle = {
		alpha = 0.62,
		largeAlpha = 0.7,
		largeAtScale = 1.3,
		langs = {
			zh = true,
			["zh-Hant"] = true
		},
		offsets = {
			{ 0, 1 }
		},
		largeOffsets = {
			{ 0, 1 }
		}
	}
	local defaultEffectStyle = {
		strokeAlpha = 1,
		shadowIncludesStroke = true,
		shadowAlpha = 1,
		uniformAlpha = true,
		langs = {
			zh = true,
			["zh-Hant"] = true
		},
		shadowOffsets = {
			{ 0, 1 }
		},
		strokeOffsets = {
			{ -1, -1 },
			{ 0, -1 },
			{ 1, -1 },
			{ -1, 0 },
			{ 1, 0 },
			{ -1, 1 },
			{ 0, 1 },
			{ 1, 1 }
		}
	}

	function _G.registerChineseShadowFont(font, style)
		if font then
			styleRegistry[font] = style or defaultShadowStyle
		end

		return font
	end

	function _G.registerTextEffectFont(font, style)
		if font and style then
			styleRegistry[font] = style
		end

		return font
	end

	function _G.registerChineseLatinFallbackFont(font, fallbackFont)
		if font and fallbackFont then
			latinFallbacks[font] = fallbackFont
		end

		return font
	end

	function _G.resolveChineseLatinFallbackPath(path)
		return path
	end

	function _G.registerSLineTtfTextEffect(font)
		if font and fontResolver.isChinese() then
			styleRegistry[font] = defaultEffectStyle
		end

		return font
	end

	function _G.maybeRegisterSLineTtfTextEffect(font, path, resolvedPath, lang)
		if not font then
			return font
		end

		if not fontResolver.isChinese(lang or _G.currentGameLang or "ko") then
			return font
		end

		if not tostring(path or ""):lower():find("sline", 1, true) then
			return font
		end

		styleRegistry[font] = defaultEffectStyle

		return font
	end

	function _G.clearChineseShadowFonts()
		styleRegistry = setmetatable({}, { __mode = "k" })
		latinFallbacks = setmetatable({}, { __mode = "k" })
		widthCache = setmetatable({}, { __mode = "k" })
		wrapCache = setmetatable({}, { __mode = "k" })
		_G.__slotboundChineseShadowFonts = styleRegistry
		_G.__slotboundChineseLatinFallbackFonts = latinFallbacks
	end

	local origPrint = love.graphics.print
	local origPrintf = love.graphics.printf
	local renderingShadow = false
	local shadowCanvas = nil

	local function toTextValue(value)
		local valueType = type(value)

		if valueType == "string" or valueType == "number" or valueType == "table" or valueType == "userdata" then
			return value
		end

		if value == nil or valueType == "function" or valueType == "thread" then
			return ""
		end

		return tostring(value)
	end

	local function isAsciiChar(ch)
		return type(ch) == "string" and #ch == 1 and ch:byte() <= 127
	end

	local function charClass(ch)
		if not isAsciiChar(ch) then
			return "nonAscii"
		end

		if ch:match("%s") then
			return "space"
		end

		if ch:match("%a") then
			return "letter"
		end

		if ch:match("%d") or ch == "+" or ch == "-" or ch == "%" then
			return "number"
		end

		return "punct"
	end

	local function isMeaningfulClass(cls)
		return cls ~= nil and cls ~= "nonAscii"
	end

	local function utf8Chars(s)
		return tostring(s or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*")
	end

	local function cacheBucket(cache, font, fallbackFont)
		local bucket = cache[font]

		if not bucket then
			bucket = setmetatable({}, { __mode = "k" })
			cache[font] = bucket
		end

		local entry = bucket[fallbackFont]

		if not entry then
			entry = {
				count = 0,
				values = {}
			}
			bucket[fallbackFont] = entry
		end

		return entry
	end

	local function cachePut(entry, key, value, limit)
		if limit <= entry.count then
			entry.count = 0
			entry.values = {}
		end

		if entry.values[key] == nil then
			entry.count = entry.count + 1
		end

		entry.values[key] = value

		return value
	end

	local function hasNonAscii(text)
		for ch in utf8Chars(text) do
			if not isAsciiChar(ch) then
				return true
			end
		end

		return false
	end

	local function currentFallbackFont()
		if not fontResolver.isChinese() then
			return nil
		end

		local font = love.graphics.getFont and love.graphics.getFont() or nil

		return font and latinFallbacks[font] or nil
	end

	local function splitRuns(text, font, altFont)
		local result = {
			width = 0,
			runs = {}
		}
		local currentClass = nil
		local previousClass = nil
		local chars = {}

		local function flushRun()
			if #chars == 0 then
				return
			end

			local runText = table.concat(chars)
			local runFont = isMeaningfulClass(currentClass) and altFont or font
			local transition = false

			if previousClass ~= nil and previousClass ~= currentClass and isMeaningfulClass(previousClass) ~= isMeaningfulClass(currentClass) then
				transition = true
				result.width = result.width + 2
			end

			local runWidth = runFont and runFont:getWidth(runText) or 0

			result.runs[#result.runs + 1] = {
				text = runText,
				font = runFont,
				ascii = isMeaningfulClass(currentClass),
				transition = transition,
				width = runWidth
			}
			result.width = result.width + runWidth
			previousClass = currentClass
			chars = {}
		end

		for ch in utf8Chars(text) do
			local cls = charClass(ch)

			if currentClass == nil then
				currentClass = cls
			elseif cls ~= currentClass then
				flushRun()

				currentClass = cls
			end

			chars[#chars + 1] = ch
		end

		flushRun()

		return result
	end

	local function measureCached(text, font, fallbackFont)
		local key = tostring(text or "")
		local entry = cacheBucket(widthCache, font, fallbackFont)
		local cached = entry.values[key]

		if cached then
			return cached
		end

		return cachePut(entry, key, splitRuns(key, font, fallbackFont), 1024)
	end

	local function textWidth(text, font, fallbackFont)
		return splitRuns(text, font, fallbackFont).width
	end

	function _G.measureChineseMixedTextWidth(text, font)
		if not fontResolver.isChinese() then
			return nil
		end

		font = font or love.graphics.getFont and love.graphics.getFont() or nil

		local fallbackFont = font and latinFallbacks[font] or nil

		if not font or not fallbackFont then
			return nil
		end

		return measureCached(text, font, fallbackFont).width
	end

	function _G.getChineseLatinFallbackFont(font)
		if not fontResolver.isChinese() then
			return nil
		end

		font = font or love.graphics.getFont and love.graphics.getFont() or nil

		return font and latinFallbacks[font] or nil
	end

	local function printMixed(text, x, y, mode, ...)
		local font = love.graphics.getFont and love.graphics.getFont() or nil
		local fallbackFont = currentFallbackFont()

		if not font or not fallbackFont then
			return origPrint(text, x, y, ...)
		end

		local args = { ... }
		local sx = math.abs(tonumber(args[2]) or 1)
		local gap = 2 * sx

		text = tostring(text or "")

		local curX = x or 0
		local layout = measureCached(text, font, fallbackFont)

		for _, run in ipairs(layout.runs) do
			if run.transition then
				curX = curX + gap
			end

			if mode ~= "nonAsciiOnly" or not run.ascii then
				love.graphics.setFont(run.font)
				origPrint(run.text, curX, y, unpack(args))
			end

			curX = curX + run.width * sx
		end

		love.graphics.setFont(font)
	end

	local function printAll(text, x, y, ...)
		return printMixed(text, x, y, "all", ...)
	end

	local function printNonAsciiOnly(text, x, y, ...)
		return printMixed(text, x, y, "nonAsciiOnly", ...)
	end

	local function printfMixed(text, x, y, limit, mode, ...)
		local font = love.graphics.getFont and love.graphics.getFont() or nil
		local fallbackFont = currentFallbackFont()

		if not font or not fallbackFont then
			return origPrintf(text, x, y, limit, ...)
		end

		local align = "left"
		local r, sx, sy, ox, oy, kx, ky

		if type((...)) == "string" then
			align = (...)
			r, sx, sy, ox, oy, kx, ky = select(2, ...)
		else
			r, sx, sy, ox, oy, kx, ky = ...
		end

		r = r or 0
		sx = sx or 1
		sy = sy or sx
		ox = ox or 0
		oy = oy or 0
		kx = kx or 0
		ky = ky or 0

		text = tostring(text or "")

		local numericLimit = tonumber(limit) or 0
		local bucket = cacheBucket(wrapCache, font, fallbackFont)
		local key = tostring(numericLimit) .. "\0" .. text
		local entry = bucket.values[key]

		if not entry then
			local lines = {}

			local function pushLine(line)
				lines[#lines + 1] = line
			end

			local function wrapLine(line, wrapLimit)
				line = tostring(line or "")
				wrapLimit = tonumber(wrapLimit) or 0

				if wrapLimit <= 0 or textWidth(line, font, fallbackFont) <= wrapLimit then
					pushLine(line)

					return
				end

				local current = ""

				for ch in utf8Chars(line) do
					local candidate = current .. ch

					if current ~= "" and textWidth(candidate, font, fallbackFont) > wrapLimit then
						pushLine(current)

						current = ch
					else
						current = candidate
					end
				end

				if current ~= "" then
					pushLine(current)
				end
			end

			for para in (text .. "\n"):gmatch("(.-)\n") do
				wrapLine(para, numericLimit)
			end

			if #lines == 0 then
				lines[1] = text
			end

			entry = cachePut(bucket, key, {
				lines = lines,
				hasNonAscii = hasNonAscii(text)
			}, 512)
		end

		local lineHeight = entry.hasNonAscii and font:getHeight() or fallbackFont:getHeight()

		for i, line in ipairs(entry.lines) do
			local lineWidth = measureCached(line, font, fallbackFont).width
			local lineX = x or 0

			if align == "center" then
				lineX = lineX + math.floor(((limit or 0) - lineWidth) * sx * 0.5 + 0.5)
			elseif align == "right" then
				lineX = lineX + math.floor(((limit or 0) - lineWidth) * sx + 0.5)
			end

			printMixed(line, lineX, (y or 0) + (i - 1) * lineHeight * sy, mode, r, sx, sy, ox, oy, kx, ky)
		end

		love.graphics.setFont(font)
	end

	local function printfAll(text, x, y, limit, ...)
		return printfMixed(text, x, y, limit, "all", ...)
	end

	local function printfNonAsciiOnly(text, x, y, limit, ...)
		return printfMixed(text, x, y, limit, "nonAsciiOnly", ...)
	end

	local function getActiveStyle()
		if renderingShadow then
			return nil
		end

		local font = love.graphics.getFont and love.graphics.getFont() or nil
		local style = font and styleRegistry[font] or nil

		if style == true then
			style = defaultShadowStyle
		end

		if not style then
			return nil
		end

		local lang = _G.currentGameLang or "ko"

		if style.lang and style.lang ~= lang then
			return nil
		end

		if style.langs and not style.langs[lang] then
			return nil
		end

		return style
	end

	local function shadowColor(alpha)
		local _, _, _, colorAlpha = love.graphics.getColor()

		return 0, 0, 0, (colorAlpha or 1) * (alpha or 1)
	end

	local function styleOffsets(style, scale)
		if not style then
			return nil, nil
		end

		if style.shadowOffsets or style.strokeOffsets then
			return style.shadowOffsets or style.offsets, style.shadowAlpha or style.alpha or 1, style.strokeOffsets, style.strokeAlpha or 1
		end

		if (style.largeAtScale or math.huge) <= (tonumber(scale or 1) or 1) then
			return style.largeOffsets or style.offsets or defaultShadowStyle.offsets, style.largeAlpha or style.alpha or defaultShadowStyle.alpha
		end

		return style.offsets or defaultShadowStyle.offsets, style.alpha or defaultShadowStyle.alpha
	end

	local function printScale(...)
		local _, sx, sy = ...

		sx = tonumber(sx) or 1

		return math.max(math.abs(sx), math.abs(tonumber(sy) or sx))
	end

	local function printfScale(...)
		local a, b, c, d = ...
		local sx = 1
		local sy = 1

		if type(a) == "string" then
			sx = tonumber(b) or 1
			sy = tonumber(c) or sx
		else
			sx = tonumber(c) or 1
			sy = tonumber(d) or sx
		end

		return math.max(math.abs(sx), math.abs(sy))
	end

	local function canvasSize()
		local w, h = nil, nil

		if love.graphics.getCanvas then
			local canvas = love.graphics.getCanvas()

			if type(canvas) == "table" then
				canvas = canvas[1] or canvas.canvas
			end

			if canvas and canvas.getDimensions then
				w, h = canvas:getDimensions()
			end
		end

		if not w or not h then
			w, h = love.graphics.getDimensions()
		end

		return math.max(1, math.ceil(tonumber(w) or 1)), math.max(1, math.ceil(tonumber(h) or 1))
	end

	local function getShadowCanvas()
		if not love.graphics.newCanvas or not love.graphics.getDimensions then
			return nil
		end

		local w, h = canvasSize()

		if not shadowCanvas or shadowCanvas:getWidth() < w or shadowCanvas:getHeight() < h then
			local ok, canvas = pcall(love.graphics.newCanvas, w, h)

			if not ok or not canvas then
				return nil
			end

			canvas:setFilter("nearest", "nearest")

			if shadowCanvas then
				shadowCanvas:release()
			end

			shadowCanvas = canvas
		end

		return shadowCanvas, w, h
	end

	local function drawShadowPrint(style, text, x, y, alpha, offsets, strokeOffsets, ...)
		love.graphics.setColor(shadowColor(alpha))

		offsets = offsets or defaultShadowStyle.offsets

		for _, offset in ipairs(offsets) do
			printNonAsciiOnly(text, (x or 0) + (offset[1] or 0), (y or 0) + (offset[2] or 0), ...)

			if style and style.shadowIncludesStroke then
				for _, strokeOffset in ipairs(strokeOffsets or {}) do
					printNonAsciiOnly(text, (x or 0) + (offset[1] or 0) + (strokeOffset[1] or 0), (y or 0) + (offset[2] or 0) + (strokeOffset[2] or 0), ...)
				end
			end
		end
	end

	local function drawShadowPrintf(style, text, x, y, limit, alpha, offsets, strokeOffsets, ...)
		love.graphics.setColor(shadowColor(alpha))

		offsets = offsets or defaultShadowStyle.offsets

		for _, offset in ipairs(offsets) do
			printfNonAsciiOnly(text, (x or 0) + (offset[1] or 0), (y or 0) + (offset[2] or 0), limit, ...)

			if style and style.shadowIncludesStroke then
				for _, strokeOffset in ipairs(strokeOffsets or {}) do
					printfNonAsciiOnly(text, (x or 0) + (offset[1] or 0) + (strokeOffset[1] or 0), (y or 0) + (offset[2] or 0) + (strokeOffset[2] or 0), limit, ...)
				end
			end
		end
	end

	local function uniformPrint(style, text, x, y, alpha, offsets, mainAlpha, strokeOffsets, strokeAlpha, ...)
		if not style or not style.uniformAlpha or (alpha or 1) >= 0.999 then
			return false
		end

		local canvas = getShadowCanvas()

		if not canvas then
			return false
		end

		local r, g, b = love.graphics.getColor()

		love.graphics.push("all")
		love.graphics.setCanvas(canvas)
		love.graphics.clear(0, 0, 0, 0)

		renderingShadow = true

		drawShadowPrint(style, text, x, y, mainAlpha, offsets, strokeOffsets, ...)

		for _, offset in ipairs(strokeOffsets or {}) do
			love.graphics.setColor(0, 0, 0, strokeAlpha or 1)
			printNonAsciiOnly(text, (x or 0) + (offset[1] or 0), (y or 0) + (offset[2] or 0), ...)
		end

		love.graphics.setColor(r, g, b, 1)
		printAll(text, x, y, ...)

		renderingShadow = false

		love.graphics.pop()
		love.graphics.push("all")
		love.graphics.origin()
		love.graphics.setColor(1, 1, 1, alpha or 1)
		love.graphics.draw(canvas, 0, 0, 0, 1, 1, 0, 0, 0, 0)
		love.graphics.pop()

		return true
	end

	local function uniformPrintf(style, text, x, y, limit, alpha, offsets, mainAlpha, strokeOffsets, strokeAlpha, ...)
		if not style or not style.uniformAlpha or (alpha or 1) >= 0.999 then
			return false
		end

		local canvas = getShadowCanvas()

		if not canvas then
			return false
		end

		local r, g, b = love.graphics.getColor()

		love.graphics.push("all")
		love.graphics.setCanvas(canvas)
		love.graphics.clear(0, 0, 0, 0)

		renderingShadow = true

		drawShadowPrintf(style, text, x, y, limit, mainAlpha, offsets, strokeOffsets, ...)

		for _, offset in ipairs(strokeOffsets or {}) do
			love.graphics.setColor(0, 0, 0, strokeAlpha or 1)
			printfNonAsciiOnly(text, (x or 0) + (offset[1] or 0), (y or 0) + (offset[2] or 0), limit, ...)
		end

		love.graphics.setColor(r, g, b, 1)
		printfAll(text, x, y, limit, ...)

		renderingShadow = false

		love.graphics.pop()
		love.graphics.push("all")
		love.graphics.origin()
		love.graphics.setColor(1, 1, 1, alpha or 1)
		love.graphics.draw(canvas, 0, 0, 0, 1, 1, 0, 0, 0, 0)
		love.graphics.pop()

		return true
	end

	love.graphics.print = function(text, x, y, ...)
		text = toTextValue(text)

		local style = getActiveStyle()

		if style then
			local r, g, b, a = love.graphics.getColor()
			local offsets, shadowAlpha, strokeOffsets, strokeAlpha = styleOffsets(style, printScale(...))

			if uniformPrint(style, text, x, y, a, offsets, shadowAlpha, strokeOffsets, strokeAlpha, ...) then
				return
			end

			renderingShadow = true

			drawShadowPrint(style, text, x, y, shadowAlpha, offsets, strokeOffsets, ...)

			for _, offset in ipairs(strokeOffsets or {}) do
				love.graphics.setColor(shadowColor(strokeAlpha))
				printNonAsciiOnly(text, (x or 0) + (offset[1] or 0), (y or 0) + (offset[2] or 0), ...)
			end

			love.graphics.setColor(r, g, b, a)

			renderingShadow = false
		end

		return printAll(text, x, y, ...)
	end

	love.graphics.printf = function(text, x, y, limit, ...)
		text = toTextValue(text)

		local style = getActiveStyle()

		if style then
			local r, g, b, a = love.graphics.getColor()
			local offsets, shadowAlpha, strokeOffsets, strokeAlpha = styleOffsets(style, printfScale(...))

			if uniformPrintf(style, text, x, y, limit, a, offsets, shadowAlpha, strokeOffsets, strokeAlpha, ...) then
				return
			end

			renderingShadow = true

			drawShadowPrintf(style, text, x, y, limit, shadowAlpha, offsets, strokeOffsets, ...)

			for _, offset in ipairs(strokeOffsets or {}) do
				love.graphics.setColor(shadowColor(strokeAlpha))
				printfNonAsciiOnly(text, (x or 0) + (offset[1] or 0), (y or 0) + (offset[2] or 0), limit, ...)
			end

			love.graphics.setColor(r, g, b, a)

			renderingShadow = false
		end

		return printfAll(text, x, y, limit, ...)
	end
end)()

function config.init()
	local cfg = {
		scale = 0.8,
		language = "ko",
		windowIntegerScale = true,
		nudgeButtons = {
			pressAnimDurSec = 0.15,
			reelAnimDurSec = 0.18,
			gapAboveSpin = 3,
			offsetY = 12,
			offsetX = 0,
			disabledDimMul = 0.72,
			enabledPulse = {
				enabled = true,
				freqHz = 1.15,
				alphaMax = 0.2,
				alphaMin = 0.06,
				color = {
					1,
					1,
					1
				}
			}
		},
		tutorial = {
			contentOffsetY = -9,
			contentOffsetX = 2,
			numberColor = {
				0.96,
				0.78,
				0.32
			},
			unitNameColor = {
				1,
				0.82,
				0.36
			},
			absorbColor = {
				0.78,
				0.63,
				0.9
			},
			traitColor = {
				0.62,
				0.86,
				0.66
			},
			unitFocus = {
				padY = 6,
				padX = 8
			},
			readyFocus = {
				padY = 6,
				padX = 6
			},
			firemanFocus = {
				offsetY = 5,
				pad = 6
			},
			titleImage = {
				offsetX = 0,
				scale = 1,
				offsetY = -10
			},
			bodyLines = {
				{
					offsetX = 0,
					offsetY = 37
				},
				{
					offsetX = 0,
					offsetY = 61
				},
				{
					offsetX = 0,
					offsetY = 77
				}
			},
			startPrompt = {
				offsetX = 0,
				offsetY = 102
			},
			welcomeSkip = {
				counterGapY = 2,
				counterScale = 1,
				lockedAlpha = 0.35,
				counterAlpha = 1
			},
			slotFocus = {
				offsetX = -20,
				extraW = 64,
				extraH = 54,
				offsetY = -24
			},
			slotTip = {
				lineGap = 14,
				iconOffsetY = 2,
				offsetY = 24,
				iconScale = 1,
				textOffsetY = -1,
				textOffsetX = 0,
				gapX = -24,
				minH = 0,
				minW = 0,
				autoSize = true,
				padY = 8,
				padX = 8
			},
			goldFocus = {
				w = 52,
				y = 4,
				x = 242,
				h = 22
			},
			goldTip = {
				offsetX = 0,
				gapY = 4,
				offsetY = 0
			},
			coreCounterFocus = {
				y = -18,
				h = 44,
				x = 164,
				w = 48,
				pad = 3
			},
			coreCounterTip = {
				offsetX = 68,
				gapY = 8,
				offsetY = 0
			},
			coreSelectTip = {
				offsetX = 0,
				y = 8,
				offsetY = 0
			},
			winTip = {
				offsetY = 48,
				lineGap = 14,
				offsetX = 42,
				textOffsetY = -1,
				unitOffsetY = 0,
				unitOffsetX = 0,
				unitGap = 8,
				padY = 8,
				padX = 8
			},
			continuePrompt = {
				offsetX = 0,
				offsetY = 0,
				gapY = 7
			},
			readyTip = {
				padY = 8,
				lineGap = 14,
				textOffsetY = -1,
				offsetY = 0,
				offsetX = 0,
				padX = 8,
				gapY = 8
			},
			positionTip = {
				offsetX = 0,
				padY = 8,
				lineGap = 14,
				offsetY = 0,
				topY = 12,
				padX = 8,
				textOffsetY = -1
			}
		},
		imprintPanel = {
			slotY = 96,
			slotX = 15,
			slotW = 180,
			slotGap = -1,
			slotH = 320,
			slotBg = {
				offsetX = 4,
				offsetY = 11
			},
			emptyText = {
				offsetX = 70,
				offsetY = 7
			},
			lockedText = {
				offsetX = 70,
				offsetY = 7
			},
			iconOffset = {
				x = 11,
				y = 14
			},
			imprintName = {
				offsetX = 24,
				offsetY = 26
			},
			imprintDesc = {
				offsetX = 18,
				gapY = 8
			},
			text = {
				name = {
					x = 24,
					y = 26
				},
				absorbLv = {
					dyFromName = 2,
					y = 65,
					x = 26
				},
				faction = {
					outline = true,
					dy = 3,
					dx = 0,
					gap = 8,
					scale = 1,
					hoverBrightAlpha = 0.22,
					hoverPad = 2
				},
				infoIcon = {
					scale = 1,
					dy = 3,
					dx = 68,
					hoverBrightAlpha = 0.4
				},
				absorbLockIcon = {
					scale = 1,
					dy = 0,
					dx = 0,
					gap = 4,
					hoverBrightAlpha = 0.25
				}
			},
			randomOption = {
				tooltipOffsetY = 14,
				y = 393,
				x = 34,
				gap = 0,
				maxSlots = 5,
				size = 32,
				outlineColor = {
					0.08235294117647059,
					0.08235294117647059,
					0.10980392156862745,
					1
				}
			},
			skillFrame = {
				offsetY = 0,
				offsetX = 0,
				iconOffsetX = -2,
				iconInsetPx = 4,
				topOffsetPx = 24,
				rightInsetPx = 432,
				iconOffsetY = -1,
				tooltipOffsetY = 2,
				scale = 1,
				enabled = true
			},
			promotionBar = {
				textScale = 0.8,
				textOffsetX = 2,
				starOffsetY = 0.5,
				starOffsetX = 0,
				previewWhiteMixMax = 1,
				previewPulseHz = 1.6,
				previewAlphaMax = 0.95,
				previewAlphaMin = 0,
				height = 14,
				textOffsetY = 12,
				offsetY = 12,
				offsetX = 10,
				fillColor = {
					0.2,
					0.88,
					0.35,
					1
				},
				previewColor = {
					0.35,
					1,
					0.45,
					1
				},
				gridColor = {
					0.02,
					0.12,
					0.05,
					0.55
				},
				bgColor = {
					0.03,
					0.16,
					0.08,
					0.85
				},
				borderColor = {
					0.6,
					0.6,
					0.6,
					0.8
				},
				accentColor = {
					1,
					1,
					1,
					0.15
				},
				stoneQuestCards = {
					{
						icon = {
							x = 2,
							y = 27
						},
						name = {
							x = 2,
							y = -14
						},
						desc = {
							x = 0,
							y = 7
						},
						bar = {
							x = 3,
							y = 3
						},
						progText = {
							x = 3,
							y = 18
						},
						grade = {
							x = 4,
							y = -5
						},
						infoIcon = {
							x = 100,
							y = 60
						},
						status = {
							x = 3,
							y = 85
						},
						slotText = {
							x = 0,
							y = 11
						}
					},
					{
						icon = {
							x = 2,
							y = 27
						},
						name = {
							x = 2,
							y = -14
						},
						desc = {
							x = 0,
							y = 7
						},
						bar = {
							x = 3,
							y = 3
						},
						progText = {
							x = 3,
							y = 18
						},
						grade = {
							x = 4,
							y = -5
						},
						infoIcon = {
							x = 10,
							y = 12
						},
						status = {
							x = 3,
							y = 85
						},
						slotText = {
							x = 0,
							y = 11
						}
					},
					{
						icon = {
							x = 2,
							y = 27
						},
						name = {
							x = 2,
							y = -14
						},
						desc = {
							x = 0,
							y = 7
						},
						bar = {
							x = 3,
							y = 3
						},
						progText = {
							x = 3,
							y = 18
						},
						grade = {
							x = 4,
							y = -5
						},
						infoIcon = {
							x = 10,
							y = 12
						},
						status = {
							x = 3,
							y = 85
						},
						slotText = {
							x = 0,
							y = 11
						}
					},
					barH = 3,
					barW = 100,
					gapMul = 0.2,
					cardH = 320,
					cardW = 180,
					lineSpacing = 7,
					progTextScale = 1,
					descW = 105,
					descColor = {
						0.325,
						0.275,
						0.216,
						1
					},
					descNumberColor = {
						0.66,
						0.33,
						0.04,
						1
					},
					descTermColor = {
						0.58,
						0.18,
						0.14,
						1
					},
					failedColor = {
						0.55,
						0.22,
						0.18,
						1
					},
					completeColor = {
						0.15,
						0.55,
						0.25,
						1
					},
					incompleteColor = {
						0.58,
						0.4,
						0.12,
						1
					},
					barBgColor = {
						0.62,
						0.58,
						0.45,
						0.65
					},
					grade = {
						scale = 2,
						y = 12,
						x = -10
					},
					infoIcon = {
						scale = 2,
						y = 12,
						x = 10
					},
					slotText = {
						scale = 1,
						y = 11,
						x = 0,
						letterSpacing = 4,
						color = {
							1,
							1,
							1,
							1
						}
					},
					hover = {
						liftPx = 6
					}
				},
				bloom = {
					layers = 18,
					expand = 10,
					pulseHz = 0,
					pulseAmp = 0,
					alpha = 0.06,
					enabled = true,
					softness = 2.8,
					color = {
						0.35,
						1,
						0.45,
						1
					}
				},
				textColor = {
					1,
					1,
					1,
					1
				}
			},
			preview = {
				offsetY = -5,
				offsetX = -125,
				gainBg = {
					offsetX = 0,
					offsetY = -10
				},
				gainLabel = {
					offsetX = -42,
					offsetY = 8
				},
				cancelBtn = {
					offsetX = 10,
					offsetY = 16
				},
				cancelBtnWhenConvert = {
					extraDown = 27
				},
				convertBtn = {
					offsetX = 0,
					offsetY = 36
				},
				convertLabel = {
					offsetX = 0,
					offsetY = -5
				},
				cancelLabel = {
					offsetX = 0,
					offsetY = 5.5
				}
			}
		},
		cursor = {
			hotspotX = 4,
			hotspotY = 0
		},
	}

	local function scanFonts()
		local fastPath = fontResolver.resolve("src/data/font/Galmuri9W.fnt")

		if love.filesystem.getInfo(fastPath) then
			local ext = tostring(fastPath):match("(%.%a+)$")

			return {
				priority = 0,
				path = fastPath,
				kind = (ext and ext:lower() == ".fnt") and "bmfont" or "vector"
			}
		end

		local extKinds = {
			[".fnt"] = {
				kind = "bmfont",
				priority = 1
			},
			[".FNT"] = {
				kind = "bmfont",
				priority = 1
			},
			[".ttf"] = {
				kind = "vector",
				priority = 2
			},
			[".TTF"] = {
				kind = "vector",
				priority = 2
			},
			[".otf"] = {
				kind = "vector",
				priority = 3
			},
			[".OTF"] = {
				kind = "vector",
				priority = 3
			}
		}
		local visited = {}
		local best = nil

		local function consider(path, info)
			if not info then
				return
			end

			if not best or info.priority < best.priority or (info.priority == best.priority and path < best.path) then
				best = {
					path = path,
					kind = info.kind,
					priority = info.priority
				}
			end
		end

		local function scanDir(dir)
			if visited[dir] then
				return
			end

			visited[dir] = true

			if not love.filesystem.getInfo(dir, "directory") then
				return
			end

			local items = love.filesystem.getDirectoryItems(dir)

			table.sort(items)

			for _, name in ipairs(items) do
				local info = love.filesystem.getInfo(dir .. "/" .. name)

				if info then
					if info.type == "file" then
						consider(dir .. "/" .. name, extKinds[name:match("(%.%a+)$")])
					elseif info.type == "directory" then
						scanDir(dir .. "/" .. name)
					end
				end
			end
		end

		for _, dir in ipairs({
			"src/data/font",
			"data/font",
			"src/font",
			"font"
		}) do
			scanDir(dir)

			if best and best.priority == 1 then
				break
			end
		end

		return best
	end

	local function loadFontFile(path)
		if type(path) ~= "string" or path == "" then
			return nil, "missing font path"
		end

		if path:lower():match("%.ttf$") or path:lower():match("%.otf$") then
			local font = love.graphics.newFont(path, 10, HINTING)

			font:setFilter("nearest", "nearest")

			return font
		end

		local data, err = love.filesystem.read(path)

		if not data then
			return nil, err
		end

		local lines = {}

		for line in data:gmatch("([^\r\n]+)") do
			if not line:match("^%s*#") then
				table.insert(lines, line)
			end
		end

		local joined = table.concat(lines, "\n")

		if joined == "" then
			return nil, "empty font data"
		end

		if not joined:match("\n$") then
			joined = joined .. "\n"
		end

		local font = love.graphics.newFont(love.filesystem.newFileData(joined, path))

		font:setFilter("nearest", "nearest")

		return fontResolver.attachFallbacks(font, path)
	end

	local function loadChineseFont(size, register)
		if not love.filesystem.getInfo(CHINESE_FONT_PATH) then
			return nil, "missing Chinese font"
		end

		local ok, font = pcall(love.graphics.newFont, CHINESE_FONT_PATH, size or 10, HINTING)

		if not ok or not font then
			return nil, tostring(font or "Chinese font load failed")
		end

		font:setFilter("nearest", "nearest")

		if register and _G.registerChineseShadowFont then
			_G.registerChineseShadowFont(font)
		end

		return font
	end

	local fontInfo = scanFonts()

	cfg.fontInfo = fontInfo
	cfg.fontPath = fontInfo and fontInfo.path or nil
	cfg.fontKind = fontInfo and fontInfo.kind or "builtin"
	cfg.fontScale = 1
	cfg.fontTitleScale = 1

	local fontPx = math.max(1, math.floor(18 * cfg.scale))
	local titlePx = math.max(1, math.floor(28 * cfg.scale))

	cfg.gameOver = {
		buttonGap = 14,
		buttonYOffset = -95,
		rewardYOffset = 30,
		rewardY = 320,
		rewardBlockOffsetX = -2,
		rewardIconOffsetY = -3,
		rewardIconOffsetX = 0,
		spriteOffsetY = -10,
		spriteOffsetX = 0,
		unitNameY = 237,
		sharedInfoY = 241,
		endlessCaptionY = 25,
		endlessTitleLift = 5,
		playTimeValueY = 205,
		playTimeLabelY = 185,
		bestUnitLabelY = 150,
		waveY = 148,
		rightColRatio = 0.58,
		leftColRatio = 0.425,
		titleY = 105,
		windowOffsetY = -20
	}

	if fontInfo and fontInfo.kind == "bmfont" then
		local ok, font, err = pcall(loadFontFile, fontInfo.path)

		if not ok then
			font = nil
			err = tostring(font or "bitmap font load failure")
		end

		if not font or type(font) == "function" or not font.getHeight then
			cfg.fontKind = "vector"
			cfg.fontError = err or "unknown bitmap font load failure"
		else
			cfg.font = font
			cfg.fontTitle = font

			local baseH = math.max(1, font:getHeight())

			local function fontScaleDiv(px)
				if px <= 0 then
					return 1
				end

				return math.max(1, math.floor(px / baseH + 0.5))
			end

			cfg.fontScale = fontScaleDiv(fontPx)
			cfg.fontTitleScale = fontScaleDiv(titlePx)
			cfg.fontBaseLineHeight = baseH
		end
	end

	if not cfg.font or not cfg.fontTitle then
		local function makeVectorFont(size)
			local result = nil

			if fontInfo and fontInfo.path then
				local ok, font = pcall(love.graphics.newFont, fontInfo.path, size, (tostring(fontInfo.path):lower():find("arkpixel10%.ttf", 1) ~= nil) and HINTING or "normal")

				if ok and font and type(font) ~= "function" and font.setFilter then
					result = font
				end
			end

			result = result or love.graphics.newFont(size)

			if not fontInfo or not fontInfo.path or not tostring(fontInfo.path):lower():find("arkpixel10%.ttf", 1) then
				result:setFilter("linear", "linear")
			else
				result:setFilter("nearest", "nearest")
			end

			return result
		end

		cfg.fontTitle = makeVectorFont(titlePx)
		cfg.font = makeVectorFont(fontPx)
	end

	cfg.fontBattlefieldTitle = nil

	local battlefieldPath = fontResolver.resolve("src/data/font/Galmuri9W.fnt")

	if love.filesystem.getInfo(battlefieldPath) then
		local ok, font = pcall(loadFontFile, battlefieldPath)

		if ok and font then
			cfg.fontBattlefieldTitle = font
		end
	end

	cfg.fontPauseTitle = cfg.fontBattlefieldTitle or cfg.fontTitle
	cfg.fontStageSelectTitle = nil

	local stageSelectPath = fontResolver.resolve("src/data/font/Galmuri9W.fnt")

	if love.filesystem.getInfo(stageSelectPath) then
		local ok, font = pcall(loadFontFile, stageSelectPath)

		if ok and font then
			cfg.fontStageSelectTitle = font
		end
	end

	cfg.fontStageSelectTitle = cfg.fontStageSelectTitle or cfg.fontTitle
	cfg.fontClassCard = nil

	local classCardPath = fontResolver.resolve("src/data/font/Galmuri9W.fnt")

	if love.filesystem.getInfo(classCardPath) then
		local ok, font = pcall(loadFontFile, classCardPath)

		if ok and font then
			cfg.fontClassCard = font
		end
	end

	cfg.fontClassCard = cfg.fontClassCard or cfg.font
	cfg.fontGameOver = nil

	local gameOverPath = fontResolver.resolve("src/data/font/Galmuri9WS.fnt")

	if love.filesystem.getInfo(gameOverPath) then
		local ok, font = pcall(love.graphics.newFont, gameOverPath)

		if ok and font then
			font:setFilter("nearest", "nearest")
			fontResolver.attachFallbacks(font, gameOverPath)

			cfg.fontGameOver = font
		else
			local ok2, font2 = pcall(loadFontFile, gameOverPath)

			if ok2 and font2 then
				cfg.fontGameOver = font2
			end
		end
	end

	cfg.fontGameOver = cfg.fontGameOver or cfg.font
	cfg.fontAwakeningCard = cfg.fontGameOver
	cfg.mainMenuLogo = cfg.mainMenuLogo or {
		offsetX = 0,
		targetY = 16,
		scale = 2.3,
		offsetY = -10
	}
	cfg.mainMenuUpgradeButton = cfg.mainMenuUpgradeButton or {
		paddingBottom = 40,
		offsetX = -318,
		labelOffsetX = 0,
		offsetY = 2,
		iconScale = 1.5,
		paddingRight = 40,
		labelGapPx = 3,
		labelScale = 1.1
	}
	cfg.mainMenuDiscordButton = cfg.mainMenuDiscordButton or {
		paddingBottom = 40,
		paddingLeft = 26,
		offsetX = 0,
		offsetY = 2,
		iconScale = 1.5,
		labelOffsetX = 0,
		labelGapPx = 3,
		labelScale = 1.1
	}
	cfg.mainMenuCollectionButton = cfg.mainMenuCollectionButton or {
		labelOffsetX = 0,
		offsetX = 142,
		offsetY = 0,
		iconScale = 1.5,
		labelGapPx = 3,
		labelScale = 1.1,
		lockedHintTextOffsetY = -1,
		lockedHintPadPx = 6,
		lockedHintScale = 0.95,
		lockedHintGapPx = 8,
		gapFromUpgradePx = 28
	}
	cfg.mainMenuAchievementButton = cfg.mainMenuAchievementButton or {
		labelOffsetX = 0,
		offsetX = -14,
		offsetY = 0,
		iconScale = 1.5,
		labelGapPx = 3,
		labelScale = 1.1,
		gapFromCollectionPx = 28,
		lockedHintTextOffsetY = -2,
		lockedHintPadPx = 6,
		lockedHintScale = 0.95,
		lockedHintGapPx = 8
	}
	cfg.mainMenuBackground = cfg.mainMenuBackground or {
		mainlayers2ScrollSpeed = 10,
		mainlayers1ScrollSpeed = 5,
		goblinsFrameDur = 0.15,
		unitsFrameDur = 0.26
	}
	cfg.stageSelectOverlay = cfg.stageSelectOverlay or {
		title = {
			yFrac = 0.18,
			spriteScale = 1.15,
			offsetY = -37,
			offsetX = 0,
			enabled = true
		}
	}
	cfg.stageSelectOverlay.stageCards = cfg.stageSelectOverlay.stageCards or {
		offsetX = 0,
		enabled = true,
		gapPx = 12,
		offsetY = -63
	}
	cfg.stageSelectOverlay.stage1Title = cfg.stageSelectOverlay.stage1Title or {
		yPx = 194,
		scale = 1.15,
		offsetY = -4,
		offsetX = 0,
		enabled = true,
		text = "menu_stage_1_title"
	}
	cfg.stageSelectOverlay.stage2Title = cfg.stageSelectOverlay.stage2Title or {
		yPx = 194,
		scale = 1.15,
		offsetY = -4,
		offsetX = 0,
		enabled = true,
		text = "menu_stage_name_2"
	}
	cfg.stageSelectOverlay.stage3Title = cfg.stageSelectOverlay.stage3Title or {
		yPx = 194,
		scale = 1.15,
		offsetY = -4,
		offsetX = 0,
		enabled = true,
		text = "menu_stage_name_3"
	}
	cfg.stageSelectOverlay.stage4Title = cfg.stageSelectOverlay.stage4Title or {
		yPx = 194,
		scale = 1.15,
		offsetY = -4,
		offsetX = 0,
		enabled = true,
		text = "menu_stage_name_4"
	}
	cfg.stageSelectOverlay.stageNames = {
		"STAGE 1",
		"Deep Cave",
		"Wasteland",
		"Lost Ruins",
		"Crimson Hell",
		"Split Space"
	}
	cfg.stageSelectOverlay.difficultyTitle = cfg.stageSelectOverlay.difficultyTitle or {
		overshoot = 5,
		targetY = 25,
		outDur = 0.48,
		totalDur = 0.72,
		startY = -80
	}
	cfg.stageSelectOverlay.difficultySelect = cfg.stageSelectOverlay.difficultySelect or {
		scale = 1,
		offsetY = -60,
		offsetX = 0,
		enabled = true,
		gapPx = 35
	}
	cfg.stageSelectOverlay.runSaveSlot = cfg.stageSelectOverlay.runSaveSlot or {
		offsetX = 0,
		offsetY = 0,
		subtitleCenterYFrac = 0.67,
		titleCenterYFrac = 0.31,
		textRightFrac = 0.945,
		textLeftFrac = 0.245,
		appearSpeed = 1.6,
		appearAfterHardProgress = 0.18,
		waveTextOffsetX = -2,
		stageTextOffsetX = -11,
		infoTextOffsetY = -10,
		infoTextScale = 1.15,
		titleSpriteOffsetY = -12,
		titleSpriteOffsetX = 30,
		titleSpriteScale = 1.5,
		bottomMargin = 42,
		scale = 2.3,
		difficultyTextColors = {
			easy = {
				0.5607843137254902,
				0.8117647058823529,
				0.5294117647058824,
				1
			},
			normal = {
				0.9098039215686274,
				0.7843137254901961,
				0.4588235294117647,
				1
			},
			hard = {
				0.9098039215686274,
				0.47058823529411764,
				0.47058823529411764,
				1
			}
		}
	}

	cfg.fontCoin = nil
	cfg.fontCoinScale = 1

	local coinPath = fontResolver.resolve("src/data/font/Galmuri7W.fnt")

	if love.filesystem.getInfo(coinPath) then
		local ok, font = pcall(loadFontFile, coinPath)

		if ok and font then
			cfg.fontCoin = font
			cfg.fontCoinScale = 8 / math.max(1, font:getHeight())
		end
	end

	cfg.fontJackpot = nil
	cfg.fontJackpotScale = 1

	local jackpotPath = fontResolver.resolve("src/data/font/Galmuri7W.fnt")

	if love.filesystem.getInfo(jackpotPath) then
		local ok, font = pcall(loadFontFile, jackpotPath)

		if ok and font then
			cfg.fontJackpot = font
			cfg.fontJackpotScale = math.max(1, math.floor(math.max(8, math.floor(14 * cfg.scale)) / math.max(1, font:getHeight()) + 0.5))
		end
	end

	cfg.fontShopTitle = nil
	cfg.fontShopTitleScale = 1

	local shopTitleFound = nil

	for _, path in ipairs({
		fontResolver.resolve("src/data/font/Galmuri7WS.fnt"),
		fontResolver.resolve("src/data/font/Galmuri7W.fnt")
	}) do
		if love.filesystem.getInfo(path) then
			local ok, font = pcall(loadFontFile, path)

			if ok and font then
				cfg.fontShopTitle = font
				cfg.fontShopTitleScale = math.max(1, math.floor(math.max(8, math.floor(12 * cfg.scale)) / math.max(1, font:getHeight()) + 0.5))
				shopTitleFound = true

				break
			end
		end
	end

	if not shopTitleFound then
		cfg.fontShopTitle = cfg.fontTitle or cfg.font
		cfg.fontShopTitleScale = 1
	end

	cfg.jackpotBanner = {
		offsetY = -25,
		holdSec = 4,
		fadeInSec = 0.2,
		offsetX = -20,
		fadeOutSec = 0.5,
		shadow = {
			dy = 1,
			dx = 1,
			color = {
				0,
				0,
				0,
				0.55
			}
		},
		outline = {
			radiusPx = 2,
			color = {
				0.20392156862745098,
				0.15294117647058825,
				0.18823529411764706,
				1
			}
		},
		color = {
			1,
			1,
			1,
			1
		},
		wave = {
			ampPx = 8,
			phaseShift = 0.45,
			freqHz = 4,
			restDurSec = 0,
			bounceDurSec = 0.26,
			perCharDelaySec = 0.08
		},
		shake = {
			ampPx = 1.5,
			pixelStep = 1,
			quantize = true,
			freqHz = 2.2,
			enabled = false
		},
		scalePulse = {
			phase = 0,
			minMul = 1.5,
			duty = 1.58,
			step = 3,
			freqHz = 1,
			enabled = true,
			amp = 0.8,
			smooth = true
		},
		machineShake = {
			ampPx = 3,
			pixelStep = 1,
			quantize = true,
			freqHz = 2.8,
			enabled = true
		},
		foil = {
			scale = 1.6,
			mixBP = 0.85,
			saturation = 2,
			colorGain = 1,
			fresnelPow = 2,
			specular = 0.1,
			alpha = 0.6,
			angleDeg = 12,
			cycleSec = 4,
			grain = {
				scale = 85,
				amp = 0.12
			},
			film = {
				amp = 0.1,
				freq = 0.8
			}
		}
	}
	cfg.margin = math.floor(16 * cfg.scale)
	cfg.slot = {
		winOutlinePixelMul = 2,
		bgAnimX = 0,
		bgAnimY = 0,
		title = "slots",
		ropeOffsetY = -32,
		stickyOffsetY = 14,
		bgOffsetY = -14,
		bgOffsetX = -21,
		rightmostColOffsetPx = -1,
		lockSpin = true,
		gutter = 0,
		cellSize = 0,
		rows = 3,
		cols = 3,
		scale = 0.58,
		panelPad = math.floor(10 * cfg.scale),
		spinShake = {
			ampPx = 4,
			phaseB = 0.8,
			mixA = 0.7,
			freqB = 1.6,
			freqA = 1
		},
		spinImpact = {
			ampPx = 3.6,
			dur = 0.18
		},
		winPulse = {
			amp = 0.12
		},
		winSymbolWobble = {
			ampPx = 3,
			quantize = true,
			decay = true,
			freq = 5
		},
		lineHitSquash = {
			anchorOffsetY = 0,
			dur = 0.4,
			anchorOffsetX = 0,
			startIndex = 1,
			amp = 0.04,
			ampByLine = {
				0.55,
				0.75,
				1,
				1.5,
				2
			},
			shake = {
				axis = "xy",
				ampPx = 2,
				dur = 0.4,
				freq = 5,
				byLine = {
					0.55,
					0.75,
					1,
					1.4,
					1.8
				}
			},
			screenShake = {
				axis = "xy",
				ampPx = 0.7,
				dur = 0.3,
				freq = 22,
				byLine = {
					0.5,
					0.7,
					1,
					1.25,
					1.5
				}
			}
		},
		spinPressFX = {
			emulateLineIndex = 3,
			squash = {
				durMul = 1,
				ampMul = 0.6
			},
			jitter = {
				durMul = 0.8,
				ampMul = 0.8,
				freqMul = 1
			},
			screenShake = {
				durMul = 1,
				ampMul = 1.3,
				freqMul = 1
			}
		}
	}
	cfg.slot.cellSize = math.floor(96 * cfg.scale * cfg.slot.scale)
	cfg.slot.gutter = math.floor(6 * cfg.scale * cfg.slot.scale)
	cfg.colors = constants.colors
	cfg.virtual = constants.virtual
	cfg.virtualBase = {
		W = cfg.virtual.W,
		H = cfg.virtual.H
	}
	cfg.coreBackground = {
		startPhase = "drop",
		riseDur = 1,
		startU = 0.5
	}
	cfg.coreBackgroundNumber = {
		slideDur = 0.7,
		startDelay = 0.9,
		fromX = -32,
		startAfter = "rise"
	}
	cfg.coreCountDisplay = {
		scale = 1,
		y = 330,
		x = 179,
		align = "left",
		max = 8,
		color = {
			1,
			1,
			1,
			1
		}
	}
	cfg.monster = {
		headLaugh = {
			ampPx = 3,
			dur = 1.2,
			freq = 2
		},
		headIdle = {
			ampPx = 1,
			freq = 0.5
		},
		oddsAttention = {
			glowAlpha = 0.18,
			outlineRadiusPx = 3,
			fadeOut = 0.45,
			fadeIn = 0.12,
			duration = 2.8,
			pulseHz = 2.4,
			alphaThreshold = 0.01,
			bounceDecay = 2.2,
			bounceHz = 3.6,
			bouncePx = 3,
			outlineColor = {
				1,
				0.78,
				0.28,
				1
			},
			glowColor = {
				1,
				0.68,
				0.18
			}
		},
		eyesShine = {
			scaleTo = 1.6,
			scaleFrom = 0.1,
			dur = 0.45,
			enabled = true,
			fadeIn = 0.25,
			left = {
				x = 101,
				y = 24
			},
			right = {
				x = 78,
				y = 24
			},
			pulse = {
				minScale = 1.1,
				maxScale = 1.6,
				amp = 0.32,
				freq = 1.8
			}
		}
	}
	cfg.judgementSky = {
		mixKeep = 0.15,
		strengthMul = 0.85,
		enabled = true,
		previewAlways = false,
		blueCut = 0.45,
		dark = {
			0.32,
			0.1,
			0.12
		},
		mid = {
			0.6,
			0.22,
			0.24
		},
		light = {
			0.85,
			0.45,
			0.45
		}
	}
	cfg.battle = {
		glowRadiusOutSec = 0.5,
		glowRadiusInSec = 0.5,
		glowFadeOutSec = 0.5,
		glowFadeInSec = 0.5,
		glowPulseHz = 1.2,
		enemyDetectXFrac = 0.8,
		suddenDeathWipeoutDelay = 2.5,
		judgementEnemySpawnDelay = 0,
		enemySpawnDelay = 1,
		hpbarGap = 5,
		gradeGlazeAlpha = 0,
		hitFlashMaxAlpha = 0.85,
		hitFlashDur = 0.16,
		rangeEllipseYScale = 0.4,
		allySize32 = 64,
		enemyScale = 2,
		unitScale = 2,
		rosterScale = 1.8,
		stage6PlanetIdle = {
			amplitudePx = 1,
			phase = -0.25,
			cycleSec = 8
		},
		hitShake = {
			ampPx = 4,
			dur = 0.18
		},
		hitSquash = {
			dur = 0.18,
			amt = 0.08
		},
		animDesync = {
			attackOffsetMax = 0.12
		},
		shadow = {
			cavalryOffsetXPx = -2,
			dyingStrength = 0.35,
			strength = 0.9,
			yOffsetPx = 4,
			maxHeightPx = 10,
			minHeightPx = 6,
			heightRatio = 0.3,
			maxWidthPx = 30,
			minWidthPx = 11,
			widthMul = 0.78
		},
		aura = {
			yScaleMul = 1.3,
			xScaleMul = 2.2,
			alpha = 0.45,
			enabled = false,
			color = {
				0.55,
				0.8,
				1
			}
		},
		darkHarvestColor = {
			0.7,
			0.4,
			1
		},
		primeStrengthBeam = {
			debugWidth = false,
			widthEdgePadPx = 10,
			preciseAlphaThresh = 0.15,
			preciseWidth = true,
			sparkDirection = "up",
			sparkCount = 4,
			enableSparks = true,
			additiveBlend = true,
			minOpaqueRunY = 6,
			opaqueAlphaThresh = 0.2,
			useOpaqueWidth = true,
			widthPaddingPx = 0,
			widthScale = 1,
			lengthFactor = 0.65,
			alphaTop = 0,
			alphaBottom = 0.65,
			color = {
				1,
				0.45,
				0.2
			},
			sparkColor = {
				1,
				0.55,
				0.25
			}
		},
		jackpotRainbow = {
			alpha = 0.18,
			speed = 1.45,
			scale = 2,
			angleDeg = 30
		},
		jackpotFoil = {
			scale = 3,
			mixBP = 0.72,
			saturation = 2.8,
			colorGain = 1.1,
			fresnelPow = 2,
			specular = 0.15,
			alpha = 0.22,
			angleDeg = 20,
			cycleSec = 1.6,
			grain = {
				scale = 2.2,
				amp = 0.08
			},
			film = {
				amp = 0.06,
				freq = 2
			}
		},
		legendaryFoil = {
			scale = 2.5,
			mixBP = 0.55,
			saturation = 0.9,
			colorGain = 1,
			fresnelPow = 2.5,
			specular = 0.35,
			alpha = 0.15,
			angleDeg = 20,
			cycleSec = 2,
			grain = {
				scale = 3,
				amp = 0.2
			},
			film = {
				amp = 0.25,
				freq = 2
			},
			pulse = {
				minMul = 0.6,
				sharpness = 0.3,
				hz = 0.3,
				amp = 0.05
			}
		},
		moonRise = {
			strengthEase = "linear",
			riseSpanPx = 80,
			extraStartPx = -10,
			finalLiftPx = 10,
			sunDropPx = 120
		},
		readyIcon = {
			anchor = "bottom-right",
			dpsWindowGap = 0,
			padY = 30,
			padX = 8,
			cooldown = 0.6
		},
		heartIcon = {
			padY = 30,
			padX = 30,
			anchor = "top-left",
			hpScaleSub = 1
		},
		absorbJitter = {
			flashAmpPx = 0,
			peakThreshold = 0.94,
			axis = "x",
			ampPx = 1,
			flashTriThreshold = 0.9,
			flashWindow = {
				0.4,
				0.6
			}
		},
		absorb = {
			glowAlpha = 0.9,
			outlineAlphaThreshold = 0.01,
			innerTintAlpha = 0.25,
			glowFalloff = 1,
			glowMaxRadiusPx = 15,
			glowPulseHz = 0.6,
			borderColor = {
				0.525,
				0.294,
				0.757,
				1
			}
		},
		enemyOffscreenSpawn = {
			offsetPx = 30,
			enabled = true,
			variancePx = 24
		},
		warlordEffectOffset = {
			x = 0,
			y = 15
		}
	}
	cfg.tooltip = cfg.tooltip or {}
	cfg.tooltip.iconFoil = {
		scale = 0.5,
		mixBP = 0.72,
		saturation = 1.35,
		colorGain = 1.35,
		fresnelPow = 2,
		specular = 0.04,
		alpha = 0.7,
		angleDeg = 20,
		cycleSec = 3.2,
		grain = {
			scale = 2,
			amp = 0.04
		},
		film = {
			amp = 0.1,
			freq = 2
		}
	}
	cfg.tooltipCfg = {
		iconFoil = cfg.tooltip.iconFoil
	}
	cfg.tooltip.cornerRadiusPx = cfg.tooltip.cornerRadiusPx or 6
	cfg.suddenDeathAlert = cfg.suddenDeathAlert or {}
	cfg.suddenDeathAlert.enabled = cfg.suddenDeathAlert.enabled ~= false
	cfg.suddenDeathAlert.spring = cfg.suddenDeathAlert.spring or cfg.infoOverlay and cfg.infoOverlay.spring or {
		damping = 14,
		k = 90,
		maxVel = 2000
	}
	cfg.suddenDeathAlert.visibleY = cfg.suddenDeathAlert.visibleY ~= nil and cfg.suddenDeathAlert.visibleY or cfg.infoOverlay and cfg.infoOverlay.visibleY or 0
	cfg.suddenDeathAlert.hiddenY = cfg.suddenDeathAlert.hiddenY ~= nil and cfg.suddenDeathAlert.hiddenY or cfg.infoOverlay and cfg.infoOverlay.hiddenY or -(cfg.virtual and cfg.virtual.H or 128)
	cfg.suddenDeathAlert.holdSec = cfg.suddenDeathAlert.holdSec or 4
	cfg.suddenDeathAlert.ropeEnabled = cfg.suddenDeathAlert.ropeEnabled ~= false
	cfg.suddenDeathAlert.ropeYOffsetPx = cfg.suddenDeathAlert.ropeYOffsetPx ~= nil and cfg.suddenDeathAlert.ropeYOffsetPx or (cfg.infoOverlay and cfg.infoOverlay.ropeYOffsetPx or 0) - 10
	cfg.suddenDeathAlert.text = cfg.suddenDeathAlert.text or {}
	cfg.suddenDeathAlert.text.scale = cfg.suddenDeathAlert.text.scale or 1
	cfg.suddenDeathAlert.text.integerScale = cfg.suddenDeathAlert.text.integerScale ~= false
	cfg.suddenDeathAlert.text.titleX = cfg.suddenDeathAlert.text.titleX or 474
	cfg.suddenDeathAlert.text.titleY = cfg.suddenDeathAlert.text.titleY or 68
	cfg.suddenDeathAlert.text.colors = cfg.suddenDeathAlert.text.colors or {
		base = {
			0.95,
			0.95,
			0.97,
			1
		},
		judge = {
			0.98,
			0.84,
			0.55,
			1
		},
		boss = {
			0.96,
			0.58,
			0.64,
			1
		},
		numberBlink = {
			0.95,
			0.22,
			0.26,
			1
		},
		powerGap = {
			0.62,
			0.88,
			0.8,
			1
		}
	}
	cfg.suddenDeathAlert.text.titleNumberBlink = cfg.suddenDeathAlert.text.titleNumberBlink or {
		freqHz = 3,
		enabled = true,
		square = true
	}
	cfg.suddenDeathAlert.text.dangerX = cfg.suddenDeathAlert.text.dangerX or 474
	cfg.suddenDeathAlert.text.dangerY = cfg.suddenDeathAlert.text.dangerY or 92
	cfg.suddenDeathAlert.text.dangerLabelYOffsetPx = cfg.suddenDeathAlert.text.dangerLabelYOffsetPx or -2
	cfg.suddenDeathAlert.text.titleXOffsetEn = cfg.suddenDeathAlert.text.titleXOffsetEn or -2
	cfg.suddenDeathAlert.text.dangerXOffsetEn = cfg.suddenDeathAlert.text.dangerXOffsetEn or -4
	cfg.suddenDeathAlert.text.iconStartGapPx = cfg.suddenDeathAlert.text.iconStartGapPx or 4
	cfg.suddenDeathAlert.text.iconScale = cfg.suddenDeathAlert.text.iconScale or 1
	cfg.suddenDeathAlert.text.iconGapPx = cfg.suddenDeathAlert.text.iconGapPx or 2
	cfg.judgementCountdownText = cfg.judgementCountdownText or cfg.judgementWavesLeftHud or {}
	cfg.judgementCountdownText.enabled = cfg.judgementCountdownText.enabled ~= false
	cfg.judgementCountdownText.x = cfg.judgementCountdownText.x ~= nil and cfg.judgementCountdownText.x or 472
	cfg.judgementCountdownText.y = cfg.judgementCountdownText.y ~= nil and cfg.judgementCountdownText.y or 10
	cfg.judgementCountdownText.maxW = cfg.judgementCountdownText.maxW or 76
	cfg.judgementCountdownText.scale = cfg.judgementCountdownText.scale or 1
	cfg.judgementCountdownText.integerScale = cfg.judgementCountdownText.integerScale ~= false
	cfg.judgementCountdownText.iconScale = cfg.judgementCountdownText.iconScale or 1
	cfg.judgementCountdownText.iconGapPx = cfg.judgementCountdownText.iconGapPx ~= nil and cfg.judgementCountdownText.iconGapPx or 2
	cfg.judgementCountdownText.inWaveIconGapPx = cfg.judgementCountdownText.inWaveIconGapPx ~= nil and cfg.judgementCountdownText.inWaveIconGapPx or 6
	cfg.judgementCountdownText.colors = cfg.judgementCountdownText.colors or {
		base = {
			0.95,
			0.95,
			0.97,
			1
		},
		judge = {
			0.98,
			0.84,
			0.55,
			1
		},
		numberBlink = {
			0.95,
			0.22,
			0.26,
			1
		}
	}
	cfg.judgementCountdownText.blink = cfg.judgementCountdownText.blink or {
		max = 2,
		min = 1,
		square = true,
		freqHz = 3,
		enabled = true
	}
	cfg.tooltip.padPx = cfg.tooltip.padPx or math.floor(6 * cfg.scale)
	cfg.unitSpawnBanner = cfg.unitSpawnBanner or {
		text2Scale = 0.9,
		y = 16,
		x = 16,
		offsetY = 60,
		offsetX = 0,
		textOffsetY = 1,
		textOffsetX = 0,
		fadeInSec = 0.2,
		anchor = "battlefield_top",
		fadeOutSec = 0.9,
		scale = 1,
		durationSec = 4.4,
		singleLine = false,
		gapPx = 6,
		text1Scale = 1
	}
	cfg.victorySprite = cfg.victorySprite or {
		offsetX = 0,
		dur = 3,
		scale = 2,
		offsetY = 100
	}
	cfg.defeatSprite = cfg.defeatSprite or {
		offsetX = 0,
		dur = 3,
		scale = 2,
		offsetY = 100
	}
	cfg.upgrade = cfg.upgrade or {}
	cfg.upgrade.tooltip = {
		nameOffsetY = 0,
		costTextOffsetY = -1,
		costOffsetY = 0,
		statOffsetY = 0.7,
		descOffsetY = 0
	}
	cfg.classCard = {
		descLineSpacing = 1.45,
		iconOffsetY = -40,
		gapMul = 0.2,
		statOffsetX = 3,
		rightCardNudgeX = 3,
		randomOptionIconOffsetX = -55,
		randomOptionIconOffsetY = 158,
		randomOptionTooltipOffsetY = 2.5,
		titleOffsetY = 6,
		titleOffsetX = 8,
		descTextOffsetX = 5,
		descSidePadPx = -2,
		randomOptionIconSizePx = 32,
		middleCardNudgeX = 2,
		leftCardNudgeX = 2,
		statOffsetY = 13,
		descOffsetY = 14,
		nameOffsetY = -11.5,
		randomOptionTooltipWidth = 120,
		classSkillTooltipOffsetY = 8,
		classSkillTooltipWidth = 160,
		font = cfg.fontClassCard,
		appear = {
			offsetPx = 24,
			delay = 0.4,
			dur = 0.4
		},
		overlayMask = {
			padPx = 0,
			holeFracH = 0.075,
			holeFracW = 0.053
		},
		hover = {
			insetEnterPx = 6,
			liftPx = 6,
			leaveExpandPx = 2
		},
		press = {
			scale = 0.94,
			dur = 0.12
		},
		resolve = {
			slamMaxScale = 1.3,
			slamMinScale = 0.75,
			preScaleAdd = 0.28,
			moveDur = 0.35,
			outTotalMul = 0.45,
			outDurMul = 0.45,
			targetOffsetY = 0,
			targetOffsetX = 0,
			settleScale = 0.95
		},
		tooltip = {
			followOffsetX = 9,
			followOffsetY = -4,
			gap = 6
		},
		statLabelColor = {
			0.33,
			0.28,
			0.22,
			1
		},
		statValueColor = {
			0.1,
			0.1,
			0.1,
			1
		},
		statDeltaColor = {
			0.08,
			0.55,
			0.22,
			1
		},
		skillFrame = {
			topOffsetPx = 20,
			hoverLerpOut = 20,
			iconOffsetX = -2,
			offsetY = 0,
			offsetX = 0,
			rightInsetPx = -40,
			iconInsetPx = 4,
			iconOffsetY = -1,
			scale = 1,
			hoverLerpIn = 28,
			hoverShiftLeftPx = 4,
			enabled = true
		}
	}
	cfg.classTitleText = {
		maxWidthPadPx = 8,
		baselineShiftPx = 0,
		offsetY = -6.5,
		offsetX = 0,
		text = "클래스 전직",
		insetPx = 0,
		align = "center",
		color = {
			1,
			1,
			1,
			1
		},
		outline = {
			diagonal = false,
			passes = 4,
			thicknessPx = 1,
			color = {
				0,
				0,
				0,
				1
			}
		}
	}
	cfg.heartNumber = {
		integerScale = true,
		offsetY = -69,
		offsetX = -258,
		align = "center",
		useFont = true,
		targetH = 8,
		x = math.floor(cfg.virtual.W * 0.9),
		y = math.floor(cfg.virtual.H * 0.22),
		color = {
			1,
			0.5215686275,
			0.5215686275,
			1
		}
	}
	cfg.heartShake = {
		ampPx = 2,
		dur = 0.22,
		freq = 20
	}
	cfg.heartIdle = {
		ampPx = 2,
		freq = 0.6
	}
	cfg.heartOverlay = {
		yOffsetPx = -14,
		xOffsetPx = 0
	}
	cfg.moneyDisplay = {
		offsetX = -50,
		enabled = false,
		align = "right",
		offsetY = -24
	}
	cfg.goldDisplay = {
		scale = 1,
		y = 10,
		x = 288,
		align = "right",
		enabled = true,
		integerScale = true,
		color = {
			0.8431372549,
			0.7058823529,
			0.4156862745,
			1
		}
	}
	cfg.itemInventory = {
		panel = {
			offsetY = -55,
			offsetX = 5,
			shadowOffsetY = 4,
			hoverOutRate = 10,
			hoverInRate = 12,
			hoverUpOnCooldownPx = 4,
			hoverDownPx = 3,
			gapX = 0,
			dropDur = 0.7,
			dropEndOffsetPx = 0,
			dropStartOffsetPx = -50,
			cooltimeOffsetY = 13,
			shadowOffsetX = 0,
			anchor = "battlefield-bottom-left",
			scale = 1,
			clickPop = {
				upDurSec = 0.16,
				upPx = 10,
				downDurSec = 0.16
			},
			cooldown = {
				progressAlpha = 0.35,
				durSec = 3,
				alpha = 0.45,
				color = {
					0,
					0,
					0,
					1
				},
				progressColor = {
					0,
					0,
					0,
					1
				}
			},
			shadow = {
				greyoutBrightness = 0.7
			}
		},
		icon = {
			offsetX = 0,
			center = true,
			scale = 1,
			offsetY = 13
		}
	}
	cfg.spinCountDisplay = {
		offsetX = 28,
		align = "right",
		targetH = 8,
		offsetY = -24
	}
	cfg.spinPriceDisplay = {
		offsetX = -21,
		align = "center",
		targetH = 8,
		offsetY = -191
	}
	cfg.slotBookIcon = {
		tooltipOffsetX = 0,
		outlineRadiusPx = 3,
		offsetY = -2,
		offsetX = -61,
		tooltipOffsetY = -5,
		scale = 1,
		enabled = true,
		tooltipPadTopPx = math.floor(3 * cfg.scale),
		tooltipPadBottomPx = math.floor(3 * cfg.scale),
		tooltipPadLeftPx = math.floor(3 * cfg.scale),
		tooltipPadRightPx = math.floor(3 * cfg.scale),
		tooltipGapPx = math.floor(6 * cfg.scale),
		tooltipRowGapPx = math.floor(6 * cfg.scale),
		tooltipIconGapPx = math.floor(8 * cfg.scale)
	}
	cfg.spinstick = {
		offsetX = -40,
		animSpeedSecPerFrame = 0.08,
		hitOffsetY = -15,
		offsetY = 6,
		hitExpandY = -26,
		hitOffsetX = -3,
		hitExpandPx = 2
	}
	cfg.sandboxNextLines = {
		offsetX = 0,
		offsetY = 160,
		labelDY = math.floor(6 * cfg.scale)
	}
	cfg.sandboxJungsu = {
		offsetX = 10,
		offsetY = -70
	}
	cfg.sandboxCoreEquip = {
		offsetY = 8,
		offsetX = 0,
		btnW = math.floor(14 * cfg.scale),
		btnH = math.floor(10 * cfg.scale),
		gap = math.floor(4 * cfg.scale),
		equipW = math.floor(40 * cfg.scale),
		equipH = math.floor(12 * cfg.scale),
		labelDY = math.floor(6 * cfg.scale)
	}
	cfg.fireman = {
		anchor = "battlefield-bottom-left",
		scaleStep = 2,
		offsetX = 16,
		offsetY = -200
	}
	cfg.dpsButton = {
		panelLeftX = 493,
		attachToWindow = true,
		pressDur = 0.12,
		offsetY = 0,
		offsetX = 6.5,
		scaleStep = 1,
		shadowOffsetX = 0,
		hover = true,
		shadowOffsetY = 0,
		outlineRadiusPx = 2,
		outlineThreshold = 0.5,
		followFiremanY = true,
		alignRight = true,
		outlineColor = {
			0.9294117647058824,
			0.9019607843137255,
			0.9529411764705882,
			1
		}
	}
	cfg.synergyButton = {
		panelLeftX = 493,
		attachToWindow = true,
		pressDur = 0.12,
		offsetY = -6,
		offsetX = 6.5,
		scaleStep = 1,
		hover = true,
		outlineRadiusPx = 2,
		outlineThreshold = 0.5,
		followFiremanY = true,
		alignRight = true,
		gapY = 4,
		outlineColor = {
			0.9294117647058824,
			0.9019607843137255,
			0.9529411764705882,
			1
		}
	}
	cfg.fastForwardButton = {
		offsetX = -8,
		pressDur = 0.1,
		offsetY = 18
	}
	cfg.dpsWindow = {
		alpha = 1,
		slideDur = 0.52,
		offsetY = 0,
		offsetX = 0,
		ease = "outCubic",
		title = {
			barH = 24,
			y = 19,
			highRes = true,
			barY = 16,
			textKey = "dps_window_title",
			text = "지난 전투 피해량",
			x = 510,
			scale = 1.5,
			color = {
				1,
				0.9,
				0.5,
				1
			}
		},
		emptyText = {
			textKey = "dps_window_empty",
			y = 126,
			x = 573,
			highRes = true,
			text = "전투 기록 없음"
		},
		tabs = {
			x = 512,
			w = 28,
			gap = 2
		},
		slotList = {
			countUpDur = 0.65,
			scrollbarH = 172,
			scrollbarW = 2,
			gap = -2,
			scrollbarX = 634,
			portraitScale = 2,
			portraitY = 6,
			portraitX = 6,
			damageTextOffsetY = 12,
			damageTextOffsetX = 0,
			damageBarShadowLeftPx = 2.3,
			damageBarShadowBottomPx = 2.3,
			damageBarOffsetY = 15,
			damageBarH = 6,
			damageBarW = 88,
			damageBarX = 32,
			wheelW = 131,
			scrollSpeed = 18,
			viewH = 172,
			scrollbarY = 48,
			x = 507,
			y = 48,
			scale = 2,
			orderFollowSpeed = 8,
			barFollowSpeed = 9,
			gradePalette = {
				threshold = 0.05,
				enabled = true,
				source = {
					{
						0.3843137254901961,
						0.3333333333333333,
						0.396078431372549
					},
					{
						0.1803921568627451,
						0.13333333333333333,
						0.1843137254901961
					},
					{
						0.24313725490196078,
						0.20784313725490197,
						0.27450980392156865
					}
				},
				special = {
					swaps = {
						{
							to = {
								0.6509803921568628,
								0.37254901960784315,
								0.6039215686274509
							}
						},
						{
							to = {
								0.25882352941176473,
								0.13333333333333333,
								0.23529411764705882
							}
						},
						{
							to = {
								0.44313725490196076,
								0.20392156862745098,
								0.3843137254901961
							}
						}
					}
				},
				advanced = {
					swaps = {
						{
							to = {
								0.41568627450980394,
								0.5490196078431373,
								0.4470588235294118
							}
						},
						{
							to = {
								0.17647058823529413,
								0.23921568627450981,
								0.19215686274509805
							}
						},
						{
							to = {
								0.25882352941176473,
								0.3607843137254902,
								0.28627450980392155
							}
						}
					}
				},
				rare = {
					swaps = {
						{
							to = {
								0.3607843137254902,
								0.4549019607843137,
								0.5725490196078431
							}
						},
						{
							to = {
								0.13725490196078433,
								0.17647058823529413,
								0.23921568627450981
							}
						},
						{
							to = {
								0.20784313725490197,
								0.29411764705882354,
								0.4196078431372549
							}
						}
					}
				},
				legendary = {
					swaps = {
						{
							to = {
								0.6274509803921569,
								0.5294117647058824,
								0.35294117647058826
							}
						},
						{
							to = {
								0.21568627450980393,
								0.16470588235294117,
								0.11764705882352941
							}
						},
						{
							to = {
								0.43137254901960786,
								0.3333333333333333,
								0.19607843137254902
							}
						}
					}
				},
				prism = {
					foil = true
				},
				normal = {
					enabled = false
				}
			},
			skillDamageColor = {
				0.2901960784313726,
				0.5607843137254902,
				0.9058823529411765,
				1
			},
			scrollbarTrackColor = {
				0.1843137254901961,
				0.1607843137254902,
				0.2196078431372549,
				0.9
			},
			scrollbarColor = {
				0.45098039215686275,
				0.40784313725490196,
				0.4980392156862745,
				0.95
			}
		}
	}
	cfg.synergyWindow = {
		alpha = 1,
		slideDur = 0.52,
		offsetY = 0,
		offsetX = 0,
		ease = "outCubic",
		title = {
			barH = 24,
			y = 19,
			highRes = true,
			barY = 16,
			textKey = "synergy_window_title",
			text = "진영 시너지",
			x = 510,
			scale = 1.5,
			color = {
				1,
				0.9,
				0.5,
				1
			}
		},
		emptyText = {
			text = "진영 시너지 없음",
			y = 110,
			textKey = "synergy_window_empty",
			highRes = true
		},
		tooltip = {
			fadeTime = 0.15,
			hoverDelay = 0.12,
			effectDescriptionGap = 6,
			descriptionLineGap = 3,
			headerSeparatorGap = 5,
			risePx = 2,
			factionTextColors = {
				empire = {
					0.55,
					0.78,
					1,
					1
				},
				outlaw = {
					1,
					0.52,
					0.42,
					1
				},
				forest = {
					0.48,
					0.88,
					0.54,
					1
				},
				tribe = {
					1,
					0.68,
					0.32,
					1
				},
				abyss = {
					0.74,
					0.54,
					1,
					1
				},
				celestial = {
					1,
					0.88,
					0.42,
					1
				},
				arcane = {
					0.52,
					0.82,
					1,
					1
				},
				undead = {
					0.52,
					0.92,
					0.82,
					1
				},
				holy = {
					1,
					0.94,
					0.7,
					1
				},
				engineer = {
					0.9,
					0.78,
					0.6,
					1
				}
			}
		},
		factionList = {
			iconOutlineThreshold = 0.05,
			viewH = 143,
			iconX = 513,
			wheelX = 498,
			bottomAir = 6,
			rowH = 16,
			viewTop = 46,
			rowGap = 22,
			scrollSpeed = 18,
			countX = 538,
			iconHoverBrightAlpha = 0.22,
			iconScale = 1,
			scrollbarH = 139,
			iconOffsetY = 1,
			y = 56,
			x = -3,
			scale = 1,
			barH = 4,
			barW = 72,
			scrollbarW = 2,
			scrollbarY = 48,
			scrollbarX = 634,
			barOffsetY = 2,
			barX = 560,
			iconHoverPad = 2,
			iconOutlineRadiusPx = 1.15,
			highRes = true,
			iconOutline = true,
			iconOutlineColor = {
				0.08235294117647059,
				0.08235294117647059,
				0.10980392156862745,
				1
			},
			countColor = {
				1,
				1,
				1,
				1
			},
			fillColor = {
				0.89,
				0.776,
				0.353,
				1
			},
			previewColor = {
				0.89,
				0.776,
				0.353,
				1
			},
			bgColor = {
				0.16,
				0.12,
				0.03,
				0.85
			},
			gridColor = {
				0.08,
				0.045,
				0.01,
				0.95
			},
			bloom = {
				color = {
					0.89,
					0.776,
					0.353,
					1
				}
			}
		}
	}

	local fs = love and love.filesystem

	if not (fs and fs.getInfo and (fs.getInfo("release.flag", "file") or fs.getInfo("build_release.flag", "file"))) and fs and fs.getInfo and fs.load and fs.getInfo("dps_scroll_tuning.lua") then
		local ok, chunk = pcall(fs.load, "dps_scroll_tuning.lua")

		if ok and chunk then
			local ok2, data = pcall(chunk)

			if ok2 and type(data) == "table" and type(data.slotList) == "table" then
				local targetList = cfg.dpsWindow.slotList
				local sourceList = data.slotList

				for _, key in ipairs({
					"x",
					"y",
					"viewH",
					"wheelW",
					"scrollbarX",
					"scrollbarY",
					"scrollbarH"
				}) do
					if type(sourceList[key]) == "number" then
						targetList[key] = sourceList[key]
					end
				end
			end
		end
	end

	local function loadCreditsTuning()
		local cfs = love and love.filesystem

		if cfs and cfs.getInfo and (cfs.getInfo("release.flag", "file") or cfs.getInfo("build_release.flag", "file")) then
			return nil
		end

		if cfs and cfs.getInfo and cfs.load and cfs.getInfo("credits_scroll_tuning.lua") then
			local ok, chunk = pcall(cfs.load, "credits_scroll_tuning.lua")

			if ok and chunk then
				return chunk
			end
		end

		local paths = {}
		local appData = os and os.getenv and os.getenv("APPDATA") or nil

		if appData and appData ~= "" then
			paths[#paths + 1] = appData .. "\\LOVE\\slotbound\\credits_scroll_tuning.lua"
			paths[#paths + 1] = appData .. "\\LOVE\\SlotBound\\credits_scroll_tuning.lua"
		end

		local userProfile = os and os.getenv and os.getenv("USERPROFILE") or nil

		if userProfile and userProfile ~= "" then
			paths[#paths + 1] = userProfile .. "\\Documents\\SlotBound\\credits_scroll_tuning.lua"
			paths[#paths + 1] = userProfile .. "\\문서\\SlotBound\\credits_scroll_tuning.lua"
		end

		for _, path in ipairs(paths) do
			local file = io and io.open and io.open(path, "rb") or nil

			if file then
				local content = file:read("*all")

				file:close()

				if content and content ~= "" then
					local chunk = loadstring(content)

					if chunk then
						return chunk
					end
				end
			end
		end

		return nil
	end

	local function applyCreditsTuning(target)
		if not target then
			return
		end

		local chunk = loadCreditsTuning()

		if not chunk then
			return
		end

		local ok, data = pcall(chunk)

		if not ok or type(data) ~= "table" then
			return
		end

		local src = data.creditsText or data

		if type(src) ~= "table" then
			return
		end

		if type(src.scrollArea) == "table" then
			target.scrollArea = target.scrollArea or {}

			for _, key in ipairs({
				"x",
				"y",
				"w",
				"h"
			}) do
				if type(src.scrollArea[key]) == "number" then
					target.scrollArea[key] = src.scrollArea[key]
				end
			end
		end
	end

	cfg.pauseOverlay = {
		forfeitNoteShiftX = -27,
		snapEps = 0.5,
		settingsDelaySec = 0.35,
		ropeYOffsetPx = -8,
		topbarYOffsetPx = 0,
		visibleY = 0,
		hiddenY = -cfg.virtual.H,
		spring = {
			damping = 14,
			k = 90,
			maxVel = 2000
		},
		pauseTitle = {
			yFrac = 0.22,
			offsetX = 106,
			scale = 1,
			offsetY = 15,
			enabled = true,
			text = "menu_pause",
			align = "center",
			color = {
				0.1803921568627451,
				0.13333333333333333,
				0.1843137254901961,
				1
			}
		},
		pauseBackground = {
			offsetX = -20,
			enabled = true,
			scale = 1,
			offsetY = 0
		},
		playtimeBackground = {
			offsetX = 0,
			enabled = true,
			scale = 1,
			offsetY = 0
		},
		optionPaperBackground = {
			scale = 1,
			offsetY = 0,
			offsetX = 0,
			enabled = true,
			content = {
				padY = 48,
				widthAlign = "left",
				widthPx = -260,
				extraTop = 16,
				offsetX = 135,
				padX = 72,
				offsetY = 90
			}
		},
		creditsBackground = {
			offsetX = 0,
			enabled = true,
			scale = 1,
			offsetY = 0
		},
		creditsText = {
			titleScale = 1,
			titlePl = "TWÓRCY",
			titleOffsetX = 0,
			bodyScale = 1,
			titleKo = "크레딧",
			textScaleWithBackground = true,
			titleTr = "YAPIMCILAR",
			titlePt = "CRÉDITOS",
			titleRu = "АВТОРЫ",
			titleEs = "CRÉDITOS",
			titleDe = "MITWIRKENDE",
			titleIt = "RICONOSCIMENTI",
			titleFr = "CRÉDITS",
			titleZhHant = "製作團隊",
			titleZh = "制作人员",
			titleJa = "クレジット",
			titleEn = "CREDITS",
			blankLineGapPx = 10,
			lineGapPx = 3,
			enabled = true,
			titleOffsetY = 44,
			resetGapPx = 40,
			speedPxPerSec = 13,
			bodyTopGapPx = 12,
			align = "center",
			scaleWithBackground = true,
			syncWithBackground = true,
			scrollArea = {
				w = 124,
				y = 178,
				x = 319,
				h = 83
			},
			title = {
				w = 126,
				y = 116,
				x = 318
			},
			titleColor = {
				0.38,
				0.25,
				0.14,
				1
			},
			bodyColor = {
				0.29,
				0.24,
				0.17,
				1
			},
			palette = {
				heading = {
					0.38,
					0.25,
					0.14,
					1
				},
				name = {
					0.27,
					0.3,
					0.37,
					1
				},
				footer = {
					0.39,
					0.34,
					0.24,
					1
				},
				brand = {
					0.38,
					0.25,
					0.14,
					1
				},
				label = {
					0.38,
					0.25,
					0.14,
					1
				},
				credit = {
					0.27,
					0.3,
					0.37,
					1
				},
				music = {
					0.38,
					0.25,
					0.14,
					1
				},
				thanks = {
					0.39,
					0.34,
					0.24,
					1
				},
				copyright = {
					0.39,
					0.34,
					0.24,
					1
				}
			},
			bodyPt = {
				"Slotbound",
				"",
				"Criação",
				"Min Kim / Optima Arch",
				"",
				"Música das áreas",
				"Tsiya",
				"",
				"Agradecimentos especiais",
				"Hyeongjun Lyu",
				"Axin",
				"cchhuumm",
				"XMehrooz",
				"Son Hye Seong",
				"Capybara kid",
				"",
				"Obrigado por jogar!",
				"",
				"© 2026 Optima Arch"
			},
			bodyPl = {
				"Slotbound",
				"",
				"Twórca",
				"Min Kim / Optima Arch",
				"",
				"Muzyka obszarów",
				"Tsiya",
				"",
				"Specjalne podziękowania",
				"Hyeongjun Lyu",
				"Axin",
				"cchhuumm",
				"XMehrooz",
				"Son Hye Seong",
				"Capybara kid",
				"",
				"Dziękujemy za grę!",
				"",
				"© 2026 Optima Arch"
			},
			bodyRu = {
				"Slotbound",
				"",
				"Разработка",
				"Min Kim / Optima Arch",
				"",
				"Музыка зон",
				"Tsiya",
				"",
				"Особая благодарность",
				"Hyeongjun Lyu",
				"Axin",
				"cchhuumm",
				"XMehrooz",
				"Son Hye Seong",
				"Capybara kid",
				"",
				"Спасибо за игру!",
				"",
				"© 2026 Optima Arch"
			},
			bodyTr = {
				"Slotbound",
				"",
				"Yapımcı",
				"Min Kim / Optima Arch",
				"",
				"Bölüm Müzikleri",
				"Tsiya",
				"",
				"Özel Teşekkürler",
				"Hyeongjun Lyu",
				"Axin",
				"cchhuumm",
				"XMehrooz",
				"Son Hye Seong",
				"Capybara kid",
				"",
				"Oynadığın için teşekkürler!",
				"",
				"© 2026 Optima Arch"
			},
			bodyEs = {
				"Slotbound",
				"",
				"Creado por",
				"Min Kim / Optima Arch",
				"",
				"Música de las zonas",
				"Tsiya",
				"",
				"Agradecimientos especiales",
				"Hyeongjun Lyu",
				"Axin",
				"cchhuumm",
				"XMehrooz",
				"Son Hye Seong",
				"Capybara kid",
				"",
				"¡Gracias por jugar!",
				"",
				"© 2026 Optima Arch"
			},
			bodyDe = {
				"Slotbound",
				"",
				"Entwickelt von",
				"Min Kim / Optima Arch",
				"",
				"Gebietsmusik",
				"Tsiya",
				"",
				"Besonderer Dank",
				"Hyeongjun Lyu",
				"Axin",
				"cchhuumm",
				"XMehrooz",
				"Son Hye Seong",
				"Capybara kid",
				"",
				"Danke fürs Spielen!",
				"",
				"© 2026 Optima Arch"
			},
			bodyIt = {
				"Slotbound",
				"",
				"Creato da",
				"Min Kim / Optima Arch",
				"",
				"Musica delle aree",
				"Tsiya",
				"",
				"Ringraziamenti speciali",
				"Hyeongjun Lyu",
				"Axin",
				"cchhuumm",
				"XMehrooz",
				"Son Hye Seong",
				"Capybara kid",
				"",
				"Grazie per aver giocato!",
				"",
				"© 2026 Optima Arch"
			},
			bodyFr = {
				"Slotbound",
				"",
				"Création",
				"Min Kim / Optima Arch",
				"",
				"Musique des zones",
				"Tsiya",
				"",
				"Remerciements",
				"Hyeongjun Lyu",
				"Axin",
				"cchhuumm",
				"XMehrooz",
				"Son Hye Seong",
				"Capybara kid",
				"",
				"Merci d'avoir joué !",
				"",
				"© 2026 Optima Arch"
			},
			bodyKo = {
				"Slotbound",
				"",
				"제작",
				"김민 / Optima Arch",
				"",
				"스테이지 음악",
				"Tsiya",
				"",
				"Special Thanks",
				"류형준",
				"Axin",
				"cchhuumm",
				"XMehrooz",
				"손혜성",
				"Capybara kid",
				"",
				"플레이해주셔서",
				"감사합니다.",
				"",
				"© 2026 Optima Arch"
			},
			bodyEn = {
				"Slotbound",
				"",
				"Created by",
				"Min Kim / Optima Arch",
				"",
				"Stage Music",
				"Tsiya",
				"",
				"Special Thanks",
				"Hyeongjun Lyu",
				"Axin",
				"cchhuumm",
				"XMehrooz",
				"Son Hye Seong",
				"Capybara kid",
				"",
				"Thank you for playing.",
				"",
				"© 2026 Optima Arch"
			},
			bodyJa = {
				"Slotbound",
				"",
				"制作",
				"ミン・キム / Optima Arch",
				"",
				"ステージ音楽",
				"Tsiya",
				"",
				"Special Thanks",
				"リュ・ヒョンジュン",
				"Axin",
				"cchhuumm",
				"XMehrooz",
				"ソン・ヘソン",
				"Capybara kid",
				"",
				"遊んでいただき",
				"ありがとうございます。",
				"",
				"© 2026 Optima Arch"
			},
			bodyZhHant = {
				"Slotbound",
				"",
				"製作",
				"Min Kim / Optima Arch",
				"",
				"關卡音樂",
				"Tsiya",
				"",
				"特別感謝",
				"Hyeongjun Lyu",
				"Axin",
				"cchhuumm",
				"XMehrooz",
				"Son Hye Seong",
				"Capybara kid",
				"",
				"感謝遊玩。",
				"",
				"© 2026 Optima Arch"
			},
			bodyZh = {
				"Slotbound",
				"",
				"制作",
				"Min Kim / Optima Arch",
				"",
				"关卡音乐",
				"Tsiya",
				"",
				"特别鸣谢",
				"Hyeongjun Lyu",
				"Axin",
				"cchhuumm",
				"XMehrooz",
				"Son Hye Seong",
				"Capybara kid",
				"",
				"感谢游玩。",
				"",
				"© 2026 Optima Arch"
			}
		},
		playtimeText = {
			align = "center",
			title = "플레이 시간",
			titleOffsetY = 92,
			offsetX = -81,
			time = "00:00:00",
			timeOffsetY = 50,
			yFracTime = 0.35,
			yFracTitle = 0.18,
			titleMaxW = 71,
			timeScale = 1,
			enabled = true,
			titleScale = 1,
			titleColor = {
				0.1803921568627451,
				0.13333333333333333,
				0.1843137254901961,
				1
			},
			timeColor = {
				0.1803921568627451,
				0.13333333333333333,
				0.1843137254901961,
				1
			}
		},
		buttonRopes = {
			scale = 1,
			offsetY = -3,
			offsetX = 8,
			enabled = true,
			motion = {
				amplitudePx = 2,
				phaseStep = 0.8,
				periodSec = 4,
				basePhase = 0,
				enabled = true
			},
			positions = {
				{
					x = 133,
					y = 50
				},
				{
					x = 181,
					y = 45
				},
				{
					x = 229,
					y = 48
				},
				{
					x = 277,
					y = 53
				},
				{
					x = 422,
					y = 47
				}
			}
		},
		playButtonDark = {
			alignCenterX = true,
			hoverDropPx = 6,
			scale = 1,
			offsetY = 20,
			offsetX = 22,
			enabled = true
		},
		replayButtonDark = {
			alignCenterX = true,
			hoverDropPx = 6,
			scale = 1,
			offsetY = 20,
			offsetX = 22,
			enabled = true
		},
		forfeitButtonDark = {
			alignCenterX = true,
			hoverDropPx = 6,
			scale = 1,
			offsetY = 20,
			offsetX = 22,
			enabled = true
		},
		optionButtonDark = {
			alignCenterX = true,
			hoverDropPx = 6,
			scale = 1,
			offsetY = 20,
			offsetX = 22,
			enabled = true
		},
		toMainMenuButtonDark = {
			alignCenterX = true,
			hoverDropPx = 6,
			scale = 1,
			offsetY = 20,
			offsetX = 22,
			enabled = true
		},
		buttons = {
			centerX = true,
			scale = 1,
			startY = 210,
			gapPx = 12,
			order = {
				"option",
				"play",
				"replay",
				"tomainmenu"
			},
			positions = {},
			hover = {
				alphaThreshold = 0.01,
				liftPx = 4,
				outlineRadiusPx = 0,
				outlineColor = {
					0.22745098039215686,
					0.1607843137254902,
					0.2235294117647059,
					1
				}
			},
			labels = {
				offsetX = 10,
				offsetY = -1,
				perButton = {
					optionButton = {
						dx = 0,
						dy = 0
					},
					playButton = {
						dx = 0,
						dy = 0
					},
					replayButton = {
						dx = 0,
						dy = 0
					},
					toMainMenuButton = {
						dx = 0,
						dy = 0
					}
				}
			}
		}
	}
	cfg.restartConfirm = {
		boardOffsetY = 120,
		boardOffsetX = 0,
		centerFracY = 0.5,
		centerFracX = 0.5,
		bottomPadMinPx = 10,
		sidePadMinPx = 10,
		shadow = {
			offsetX = 4,
			enabled = false,
			offsetY = 4,
			color = {
				0,
				0,
				0,
				0.8
			}
		},
		prompt = {
			yFrac = 0.24,
			offsetY = 0,
			topPadMinPx = 16,
			offsetX = 0,
			align = "center",
			color = {
				0.898,
				0.886,
				0.941,
				1
			}
		},
		yes = {
			yFracFromBottom = 0.1,
			xFrac = 0.06,
			offsetY = -10,
			offsetX = 70,
			color = {
				0.949,
				0.902,
				0.788,
				1
			}
		},
		no = {
			yFracFromBottom = 0.1,
			xFrac = 0.06,
			offsetY = -10,
			offsetX = -70,
			color = {
				0.949,
				0.902,
				0.788,
				1
			}
		},
		hitPad = {
			x = 12,
			y = 6
		},
		spring = {
			damping = 12,
			k = 90,
			maxVel = 2000
		},
		hoverUnderline = {
			retractDurSec = 0.1,
			drawDurSec = 0.2,
			thicknessSourcePx = 1,
			padX = 0,
			enabled = true,
			gapPx = 8,
			color = {
				0.9490196078431372,
				0.6509803921568628,
				0.3686274509803922,
				1
			}
		}
	}
	cfg.infoOverlay = {
		snapEps = 0.5,
		ropeYOffsetPx = -10,
		visibleY = 0,
		hiddenY = -cfg.virtual.H,
		spring = {
			damping = 14,
			k = 90,
			maxVel = 2000
		},
		bob = {
			ampPx = 4,
			pixelStep = 1,
			quantize = true,
			freqHz = 0.18,
			enabled = true
		},
		text = {
			titleOffsetY = -11,
			lineSpacingMul = 1.45,
			descOffsetY = 18,
			xOffsetPx = 300,
			lineGapPx = 1,
			bodyScale = 1,
			titleScale = 1,
			x = math.floor(cfg.virtual.W * 0.28),
			y = math.floor(cfg.virtual.H * 0.22),
			w = math.floor(cfg.virtual.W * 0.54),
			descWrapWidthPx = math.floor(cfg.virtual.W * 0.15),
			titleColor = {
				0.949,
				0.902,
				0.788,
				1
			},
			bodyColor = {
				0.898,
				0.886,
				0.941,
				1
			},
			numberColor = {
				1,
				0.839,
				0.353,
				1
			}
		},
		targetLabel = {
			y = 68,
			x = 527,
			align = "center",
			bottomPadPx = 22,
			tier3YOffsetPx = -158,
			scale = 1,
			color = {
				0.949,
				0.902,
				0.788,
				1
			},
			outline = {
				enabled = false,
				basePx = 1,
				scaleWith = true,
				color = {
					0.22745098039215686,
					0.1607843137254902,
					0.2235294117647059,
					1
				}
			}
		}
	}
	cfg.itemInfoOverlay = {
		snapEps = 0.5,
		ropeYOffsetPx = -10,
		visibleY = 0,
		hiddenY = -cfg.virtual.H,
		spring = {
			damping = 14,
			k = 90,
			maxVel = 2000
		},
		text = {
			y = 93,
			x = 478,
			lineSpacingMul = 1.45,
			lineGapPx = 1,
			bodyScale = 1,
			titleScale = 1,
			w = math.floor(cfg.virtual.W * 0.54),
			titleColor = {
				0.949,
				0.902,
				0.788,
				1
			},
			bodyColor = {
				0.898,
				0.886,
				0.941,
				1
			},
			numberColor = {
				1,
				0.839,
				0.353,
				1
			},
			descWrapWidthPx = math.floor(cfg.virtual.W * 0.54)
		}
	}


		local infoFontPath = fontResolver.resolve("src/data/font/Galmuri9WS.fnt")

		if love.filesystem.getInfo(infoFontPath) and cfg.infoOverlay and cfg.infoOverlay.text then
			local ok, font = pcall(loadFontFile, infoFontPath)

			if ok and font then
				cfg.infoOverlay.text.titleFont = font
				cfg.infoOverlay.text.bodyFont = font
			end
		end

	cfg.coreMessage = {
		yOffsetPx = -115,
		xOffsetPx = 73,
		align = "left",
		typeCharsPerSec = 14,
		appearOffsetPx = -10,
		showSprite = false,
		showText = false,
		leaveDur = 0.2,
		hold = 10000,
		appearDur = 0.25,
		everyWave = 3,
		scale = 1,
		color = {
			0.898,
			0.886,
			0.941,
			1
		},
		float = {
			ampPx = 0.8,
			enabled = false,
			speedHz = 0.8,
			phasePerChar = 0
		},
		jitter = {
			ampPx = 0.53,
			minAmpPx = 0.53,
			speedHz = 4,
			axis = "xy",
			pixelStep = 1,
			quantize = true,
			enabled = true,
			freqJitter = 0.1,
			ampJitter = 0.15
		},
		scrollJitter = {
			axis = "xy",
			pixelStep = 1,
			speedHz = 6.5,
			quantize = true,
			ampPx = 2,
			enabled = true
		}
	}

	applyCreditsTuning(cfg.pauseOverlay.creditsText)

	cfg.shopOverlay = {
		snapEps = 0.5,
		offsetX = -4,
		visibleY = 0,
		hiddenY = -cfg.virtual.H,
		spring = {
			damping = 12,
			k = 64,
			maxVel = 1500
		},
		bob = {
			ampPx = 3,
			pixelStep = 1,
			quantize = false,
			freqHz = 0.45,
			enabled = true
		},
		text = {
			y = 82,
			value = "SHOP",
			x = 385,
			color = {
				1,
				1,
				1,
				1
			},
			piano = {
				ampPx = 3,
				pixelStep = 1,
				quantize = true,
				restDurSec = 0,
				enabled = true,
				bounceDurSec = 0.26,
				perCharDelaySec = 0.35
			}
		}
	}
	cfg.shopKeeper = cfg.shopKeeper or {
		holdFrame = 1,
		pauseDur = 1.4,
		x = 247,
		drawScale = 2,
		frameCount = 4,
		frameH = 68,
		frameW = 63,
		frameDur = 0.5,
		y = 54,
		offsetX = 0,
		offsetY = 0
	}
	cfg.itemShop = {
		typeCharsPerSec = 70,
		slots = {
			rerollGapPx = 6,
			countReroll = 1,
			countDelete = 1,
			countSell = 3,
			scale = 1,
			deleteGapPx = 30,
			spacingPx = 6,
			baseY = 185,
			baseX = 254,
			hover = {
				liftPx = 4,
				outlineRadiusPx = 2,
				outlineThreshold = 0.5,
				useUnitPixelThickness = true,
				outlineColor = {
					0.9294117647058824,
					0.9019607843137255,
					0.9529411764705882,
					1
				}
			}
		},
			itemLayout = (function()
				local layout = {
					centerIcon = true,
					iconOffsetX = 0,
					iconOffsetY = 7,
					iconScale = 1,
					priceOffsetX = 10,
					priceOffsetY = 54,
					priceScale = 1,
					priceColor = {
						0.615686274509804,
						0.792156862745098,
						0.9411764705882353,
						1
					}
				}
				local galmuriPath = fontResolver.resolve("src/data/font/Galmuri9WS.fnt")

				if love.filesystem.getInfo(galmuriPath) then
					local ok, font = pcall(function()
						return fontResolver._loader and fontResolver._loader(galmuriPath)
					end)

					if font then
						layout.priceFont = font
						layout.nameFont = layout.nameFont or font
						layout.effectFont = layout.effectFont or font
					else
						local fallbackFont = loadFontFile(galmuriPath)

						if fallbackFont then
							fontResolver.attachFallbacks(fallbackFont, galmuriPath)

							layout.priceFont = fallbackFont
							layout.nameFont = layout.nameFont or fallbackFont
							layout.effectFont = layout.effectFont or fallbackFont
						end
					end
				end

				layout.nameOffsetX = 217
				layout.nameOffsetY = -134
				layout.nameScale = 1
				layout.nameColor = {
					1,
					1,
					1,
					1
				}
				layout.nameRarityColors = {
					U = {
						0.5568627450980392,
						0.8509803921568627,
						0.6274509803921569,
						1
					},
					R = {
						0.5529411764705883,
						0.7333333333333333,
						1,
						1
					},
					L = {
						0.9647058823529412,
						0.7411764705882353,
						0.40784313725490196,
						1
					}
				}
				layout.stripEnglishParen = true
				layout.effectOffsetX = 216
				layout.effectOffsetY = -109
				layout.effectScale = 1
				layout.effectColor = {
					0.82,
					0.84,
					0.86,
					1
				}
				layout.descMaxWidth = 95
				layout.descLineGapPx = 5
				layout.descViewportHeightPx = 80
				layout.cooldown = {
					absolute = false,
					scale = 1,
					offsetY = -130,
					offsetX = 216,
					gapPx = 25,
					fixedLines = 3,
					color = {
						1,
						0.839,
						0.353,
						1
					}
				}

				return layout
			end)()
	}
	cfg.waveCounter = {
		offsetY = -5,
		offsetX = -8,
		centerNeighborGapPx = 0,
		visibleSlots = 5,
		easing = "easeOutCubic",
		scaleOther = 1,
		scaleCurrent = 2,
		slideDuration = 0.3,
		waveGapPx = 5,
		spacing = 1,
		colorCurrent = {
			0.9,
			0.92,
			0.95,
			1
		},
		colorOther = {
			0.6,
			0.62,
			0.66,
			0.85
		},
		outline = {
			enabled = true,
			basePx = 1,
			scaleWith = true,
			color = {
				0.22745098039215686,
				0.1607843137254902,
				0.2235294117647059,
				1
			}
		},
		outlineOther = {
			enabled = true,
			basePx = 1,
			scaleWith = true,
			color = {
				0.1568627450980392,
				0.1411764705882353,
				0.1803921568627451,
				0.85
			}
		}
	}
	cfg.waveLabel = {
		hideAfterSec = 2.5,
		integerScale = true,
		offsetY = 0,
		offsetX = 0,
		textOffsetY = -1,
		textOffsetX = 0,
		cornerRadiusPx = 4,
		scale = 1,
		bgOffsetY = 0,
		bgOffsetX = 0
	}
	cfg.waveBanner = {
		style = "omen"
	}
	cfg.maxUnit = {
		iconOffsetX = 88,
		y = 10,
		x = 369,
		iconOffsetY = 0,
		max = 10,
		scale = 1,
		align = "right",
		enabled = true,
		color = {
			1,
			1,
			1,
			1
		},
		overColor = {
			1,
			0.4196078431,
			0.368627451,
			1
		},
		iconFilter = {
			alpha = 0.75,
			blend = "alpha"
		},
		waveText = {
			y = 10,
			scale = 1,
			align = "center",
			enabled = true,
			x = 445,
			color = {
				1,
				1,
				1,
				1
			},
			difficultyMaxWaves = {
				10,
				20,
				30
			}
		}
	}
	cfg.jungsuDisplay = {
		scale = 1,
		y = 10,
		x = 400,
		align = "center",
		enabled = true,
		integerScale = true,
		color = {
			0.615686274509804,
			0.792156862745098,
			0.9411764705882353,
			1
		}
	}
	cfg.slotBlink = {
		enabled = true,
		maxAlpha = 0.15,
		speedHz = 0.4,
		waveShape = "abs-sin",
		minAlpha = 0.01,
		color = {
			1,
			0.4196078431,
			0.368627451,
			1
		},
		shake = {
			ampPx = 1,
			enabled = true,
			axis = "xy",
			freq = 6
		}
	}


	local waveFontPath = fontResolver.resolve("src/data/font/Galmuri9WS.fnt")

	if love.filesystem.getInfo(waveFontPath) then
		local ok, font = pcall(loadFontFile, waveFontPath)

		if ok and font then
			cfg.coreMessage.font = font

			if cfg.waveLabel then
				cfg.waveLabel.font = font
			end

			if cfg.coreCountDisplay then
				cfg.coreCountDisplay.font = font
			end

			if cfg.jungsuDisplay and not cfg.jungsuDisplay.font then
				cfg.jungsuDisplay.font = font
			end
		end
	end

	if not cfg.coreMessage.font and cfg.infoOverlay and cfg.infoOverlay.text then
		cfg.coreMessage.font = cfg.infoOverlay.text.titleFont or cfg.fontTitle
	end

	if cfg.coreCountDisplay and not cfg.coreCountDisplay.font then
		cfg.coreCountDisplay.font = cfg.coreMessage.font or cfg.infoOverlay and cfg.infoOverlay.text and cfg.infoOverlay.text.titleFont or cfg.fontTitle or cfg.font
	end

	cfg.coreSelect = {
		animationFrameSec = 0.07,
		yOffsetPx = -30,
		hover = {
			insetEnterPx = 6,
			liftPx = 10,
			outlineRadiusPx = 2,
			leaveExpandPx = 2
		},
		content = (function ()
			contentScale = (cfg.coreSelect or {}).scale or 2

			return {
				padPx = 8 * contentScale,
				icon = {
					y = 50,
					x = 0,
					sizePx = 16 * contentScale
				},
				name = {
					y = 25,
					x = contentScale,
					color = {
						0.4235294118,
						0.2980392157,
						0.168627451,
						1
					}
				},
				rarity = {
					y = 110,
					x = 0,
					gapPx = 2 * contentScale,
					color = {
						0.1803921569,
						0.1647058824,
						0.1411764706,
						1
					}
				},
				desc = {
					wrapW = 110,
					y = 120,
					x = 28,
					maxLines = 5,
					lineGapPx = 2 * contentScale,
					color = {
						0.1803921569,
						0.1647058824,
						0.1411764706,
						1
					},
					numberColor = {
						0.4392156863,
						0.2980392157,
						0.7058823529,
						1
					},
					symbolColor = {
						0.027450980392156862,
						0.37254901960784315,
						0.47843137254901963,
						1
					}
				},
				duration = {
					y = 220,
					x = 2,
					bottomPadPx = 6 * contentScale,
					labelColor = {
						0.5411764706,
						0.4784313725,
						0.3725490196,
						1
					},
					valueColor = {
						0.3098039216,
						0.2705882353,
						0.2156862745,
						1
					}
				}
			}
		end)(),
		buttons = {
			gapPx = 20,
			scale = 2,
			yOffsetPx = 20,
			labelYOffsetPx = -2,
			hover = {
				liftPx = 4
			}
		}
	}
	cfg.postfx = {
		enabled = true,
		toneMap = {
			exposure = 1.1,
			enabled = true,
			gamma = 2
		},
		bloom = {
			radius = 1.25,
			knee = 0.2,
			enabled = true,
			threshold = 0.85,
			strength = 0.8,
			temporal = {
				hold = 0.85,
				enabled = true
			}
		},
		vignette = {
			strength = 0.12,
			enabled = true,
			roundness = 0.55
		},
		grainSharpen = {
			sharpen = 0.1,
			enabled = true,
			grain = 0.018
		}
	}
	cfg.bossBar = {
		nameGapPx = 10,
		yOffsetPx = -60,
		color = {
			0.6980392156862745,
			0.2,
			0.23921568627450981,
			1
		}
	}
	cfg.battlefieldSections = {
		alpha = 1,
		enabled = true,
		battlefield = {
			anchor = "battlefield-top-left",
			y = 230,
			x = 376,
			scale = 1
		},
		shop = {
			anchor = "battlefield-top-left",
			y = 194,
			x = 382,
			scale = 1
		},
		stone = {
			anchor = "battlefield-top-left",
			y = 158,
			x = 382,
			scale = 1
		},
		codex = {
			anchor = "battlefield-top-left",
			y = 122,
			x = 382,
			scale = 1
		},
		hover = {
			liftPx = 4,
			radiusPx = 2,
			shiftLeftPx = 4,
			alphaThreshold = 0.05,
			outlineColor = {
				0.9294117647058824,
				0.9019607843137255,
				0.9529411764705882,
				1
			}
		}
	}
	cfg.sandboxPostFX = {
		offsetY = 190,
		offsetX = 0,
		gapX = math.floor(6 * cfg.scale),
		btnW = math.floor(26 * cfg.scale),
		btnH = math.floor(10 * cfg.scale)
	}
	cfg.coreEquipped = {
		rowGapPx = 4,
		wrapCols = 4,
		gapPx = 4,
		y = 290,
		x = 21,
		anchor = "below",
		align = "left",
		sizePx = 16,
		coinSackAmount = {
			offsetX = 0,
			scale = 1,
			offsetY = 0,
			color = {
				1,
				0.78,
				0.2,
				1
			},
			shadowColor = {
				0.18,
				0.1,
				0.02,
				0.72
			}
		},
		mercContractUses = {
			offsetX = -1,
			scale = 1,
			offsetY = -6,
			color = {
				0.88,
				0.82,
				0.73,
				0.95
			}
		},
		banStamp = {
			dropPx = 10,
			impactDurSec = 0.24,
			selectedAlpha = 1,
			hoverAlpha = 0.52,
			markSizeMul = 0.72,
			shake = {
				stampFreqHz = 28,
				stampAmpPx = 2,
				landingRatio = 0.52,
				screenFreqHz = 28,
				screenDurSec = 0.14,
				screenAmpPx = 0.55
			}
		},
		crookedFang = {
			swapDurSec = 0.3
		},
		tricksterCube = {
			turnDurSec = 0.5
		},
		greedyTailSparkPositions = {
			{
				x = 0.18,
				y = 1
			},
			{
				x = 0.82,
				y = 1
			}
		},
		manualTarget = {
			hoverAlpha = 1,
			pulseHz = 1.2,
			padSpritePx = 2,
			alphaMax = 0.95,
			alphaMin = 0.52,
			armSpritePx = 7,
			color = {
				1,
				0.82,
				0.3
			},
			hoverColor = {
				1,
				0.95,
				0.72
			}
		},
		manualReady = {
			pressDurSec = 0.24,
			radiusPx = 3,
			pulseHz = 1.25,
			pressDropPx = 3,
			alphaMax = 0.68,
			alphaMin = 0.12,
			pressScaleDepth = 0.14,
			color = {
				1,
				0.72,
				0.18,
				1
			}
		},
		fx = {
			scale = {
				speedHz = 2,
				enabled = true,
				amp = 0.08
			},
			spawn = {
				mul = 1,
				dur = {
					0.6,
					0.5,
					0.4
				}
			}
		},
		preSpin = {
			moveSec = 0.25,
			holdSec = 0.3,
			enabled = true,
			returnSec = 0.25,
			exclude = {
				"Triggerchest",
				"EchoMirror",
				"Resonoscope",
				"StellarBlessing",
				"JokerSeed",
				"Wildcard"
			},
			dest = {
				offsetX = 20,
				anchor = "slot-bottom-center",
				offsetY = -42
			},
			shake = {
				freqHz = 9,
				pixelStep = 1,
				quantize = true,
				ampPx = 2
			}
		}
	}
	cfg.cloudScroll = {
		tileW = 190,
		speedPx = 6,
		scale = 2,
		tileH = 130
	}
	cfg.scrollIntroAnim = {
		y = -16,
		slideFromY = -30,
		x = 167,
		scale = 2,
		slideDur = 0.4,
		label = {
			maxCount = 5,
			offsetY = 2,
			offsetX = 0,
			completeOffsetX = -1,
			letterSpacing = 1,
			scale = 1,
			pulseAmp = 0.22,
			pulseCount = 3,
			pulseFreq = 1.6,
			urgentThreshold = 2,
			outlineStep = 1,
			color = {
				0.4235294118,
				0.2980392157,
				0.168627451,
				1
			},
			outlineColor = {
				0.22745098039215686,
				0.1607843137254902,
				0.2235294117647059,
				1
			},
			urgentColor = {
				0.8,
				0.52,
				0.18,
				1
			},
			completeColor = {
				0.8,
				0.52,
				0.18,
				1
			}
		},
		returnPrompt = {
			scaleAmp = 0.08,
			outlineRadiusPx = 2,
			pulseHz = 0.6,
			minAlpha = 0.9,
			outlineColor = {
				1,
				0.68,
				0.22,
				1
			}
		}
	}


	if not cfg.coreSelect or not cfg.coreSelect.font then
		if not cfg.coreMessage or not cfg.coreMessage.font then
			local coreSelectPath = fontResolver.resolve("src/data/font/Galmuri9WS.fnt")

			if love.filesystem.getInfo(coreSelectPath) then
				local ok, font = pcall(loadFontFile, coreSelectPath)

				if ok and font then
					cfg.coreSelect.font = font
				end
			end

			if not cfg.coreSelect.font and cfg.infoOverlay and cfg.infoOverlay.text then
				cfg.coreSelect.font = cfg.infoOverlay.text.titleFont or cfg.fontTitle
			end
		else
			cfg.coreSelect.font = cfg.coreMessage.font
		end
	end

	if cfg.heartNumber then
		local heartLoaded = false
		local heartPath = fontResolver.resolve("src/data/font/Galmuri9WS.fnt")

		if love.filesystem.getInfo(heartPath) then
			local ok, font = pcall(loadFontFile, heartPath)

			if ok and font then
				cfg.heartNumber.font = font
				heartLoaded = true
			end
		end

		if not heartLoaded then
			local heartPath2 = fontResolver.resolve("src/data/font/Galmuri9W.fnt")

			if love.filesystem.getInfo(heartPath2) then
				local ok, font = pcall(loadFontFile, heartPath2)

				if ok and font then
					cfg.heartNumber.font = font
				end
			end
		end
	end

	config.reloadLanguageFonts = function(cfgArg)
		local imprint = package.loaded and package.loaded["src.ui.imprint"]

		if imprint and imprint.reloadLanguageFonts then
			imprint.reloadLanguageFonts()
		end

		cfgArg = cfgArg or cfg

		if not cfgArg then
			return
		end

		local function loadReloadFont(path, size)
			local resolved = fontResolver.resolve(path)

			if type(resolved) ~= "string" or resolved == "" or not love.filesystem.getInfo(resolved) then
				return nil, resolved
			end

			local lower = tostring(resolved):lower()
			local ok, font

			if lower:match("%.ttf$") == nil and lower:match("%.otf$") == nil then
				ok, font = pcall(loadFontFile, resolved)
			else
				ok, font = pcall(love.graphics.newFont, resolved, size or 10, HINTING)

				if ok and font and font.setFilter then
					font:setFilter("nearest", "nearest")
				end
			end

			if not ok or not font then
				return nil, resolved
			end

			if _G.maybeRegisterSLineTtfTextEffect then
				_G.maybeRegisterSLineTtfTextEffect(font, path, resolved, _G.currentGameLang or "ko")
			end

			return font, resolved
		end

		local function loadExistingFont(path)
			if type(path) ~= "string" or path == "" then
				return nil
			end

			if not love.filesystem.getInfo(path) then
				return nil
			end

			local ok, font = pcall(loadFontFile, path)

			if ok and font then
				return font
			end

			return nil
		end

		local function loadFontByPath(path, size)
			if type(path) ~= "string" or path == "" or not love.filesystem.getInfo(path) then
				return nil
			end

			local lower = tostring(path):lower()
			local ok, font

			if lower:match("%.ttf$") or lower:match("%.otf$") then
				ok, font = pcall(love.graphics.newFont, path, size or 10, HINTING)
			else
				ok, font = pcall(loadFontFile, path)
			end

			if ok and font then
				font:setFilter("nearest", "nearest")

				return font
			end

			return nil
		end

		local function registerLatinFallback(font, path, size)
			if font and _G.registerChineseLatinFallbackFont then
				local resolvedPath = path

				if _G.resolveChineseLatinFallbackPath then
					resolvedPath = _G.resolveChineseLatinFallbackPath(path) or path
				end

				_G.registerChineseLatinFallbackFont(font, loadFontByPath(resolvedPath, size))
			end

			return font
		end

		local function applyFallbacks(font, fallbackFont)
			if font and fallbackFont and font.setFallbacks then
				pcall(font.setFallbacks, font, fallbackFont)
			end

			return font
		end

		if fontResolver.isChinese() then
			if _G.clearChineseShadowFonts then
				_G.clearChineseShadowFonts()
			end

			local chineseFont = registerLatinFallback(loadChineseFont(10, false), "src/data/font/Galmuri9W.fnt", 10)
			local chineseTitleFont = registerLatinFallback(loadChineseFont(10, false), "src/data/font/Galmuri9W.fnt", 10)
			local chineseFontS = registerLatinFallback(loadChineseFont(10, true), "src/data/font/Galmuri9WS.fnt", 10)
			local chineseFont7 = registerLatinFallback(loadChineseFont(10, false), "src/data/font/Galmuri7W.fnt", 10)
			local chineseFontS2 = registerLatinFallback(loadChineseFont(10, true), "src/data/font/Galmuri9WS.fnt", 10)
			local shopTitleFont = loadFontByPath("src/data/font/Galmuri7WS.fnt", 10)
			local galmuri9Font = loadFontByPath("src/data/font/Galmuri9W.fnt", 10)
			local galmuri9SFont = loadFontByPath("src/data/font/Galmuri9WS.fnt", 10)
			local galmuri7Font = loadFontByPath("src/data/font/Galmuri7W.fnt", 10)
			local altFont = galmuri9SFont or galmuri9Font
			local combatFont = galmuri9Font or galmuri9SFont

			if chineseFont then
				cfgArg.fontInfo = {
					priority = 0,
					kind = "vector",
					path = CHINESE_FONT_PATH
				}
				cfgArg.fontPath = CHINESE_FONT_PATH
				cfgArg.fontKind = "vector"
				cfgArg.fontScale = 1
				cfgArg.fontTitleScale = 1
				cfgArg.font = chineseFont
				cfgArg.fontTitle = chineseTitleFont or chineseFont
				cfgArg.fontBattlefieldTitle = chineseTitleFont or chineseFont
				cfgArg.fontPauseTitle = chineseTitleFont or chineseFont
				cfgArg.fontStageSelectTitle = chineseTitleFont or chineseFont
				cfgArg.fontClassCard = chineseFont
				cfgArg.fontGameOver = chineseFontS or chineseFont
				cfgArg.fontCoin = galmuri7Font or chineseFont7 or chineseFont
				cfgArg.fontCoinScale = 1
				cfgArg.fontJackpot = galmuri7Font or chineseFont7 or chineseFont
				cfgArg.fontJackpotScale = 1
				cfgArg.fontShopTitle = shopTitleFont or chineseFontS2 or chineseFont
				cfgArg.fontShopTitleScale = 1

				if combatFont then
					cfgArg.combatNumberFont = combatFont
				end

				if cfgArg.classCard then
					cfgArg.classCard.font = chineseFont
				end

				if cfgArg.infoOverlay and cfgArg.infoOverlay.text then
					cfgArg.infoOverlay.text.titleFont = chineseFontS or chineseTitleFont or chineseFont
					cfgArg.infoOverlay.text.bodyFont = chineseFontS or chineseFont
				end

				if cfgArg.itemShop and cfgArg.itemShop.itemLayout then
					cfgArg.itemShop.itemLayout.priceFont = chineseFontS2 or chineseFont
					cfgArg.itemShop.itemLayout.nameFont = chineseFontS or chineseFont
					cfgArg.itemShop.itemLayout.effectFont = chineseFontS or chineseFont
				end

				if cfgArg.coreMessage then
					cfgArg.coreMessage.font = chineseFontS or chineseFont
				end

				if cfgArg.waveLabel then
					cfgArg.waveLabel.font = chineseFontS or chineseFont
				end

				if cfgArg.coreCountDisplay then
					cfgArg.coreCountDisplay.font = chineseFontS or chineseFont
				end

				if altFont and cfgArg.goldDisplay then
					cfgArg.goldDisplay.font = altFont
				end

				if altFont and cfgArg.jungsuDisplay then
					cfgArg.jungsuDisplay.font = altFont
				end

				if cfgArg.maxUnit then
					cfgArg.maxUnit.font = chineseFontS or chineseFont

					if cfgArg.maxUnit.waveText then
						cfgArg.maxUnit.waveText.font = chineseFontS or chineseFont
					end
				end

				if cfgArg.coreSelect then
					cfgArg.coreSelect.font = chineseFontS or chineseFont
				end

				if altFont and cfgArg.heartNumber then
					cfgArg.heartNumber.font = altFont
					cfgArg.heartNumber.popupFont = altFont
				end
			end

			return
		end

		if _G.clearChineseShadowFonts then
			_G.clearChineseShadowFonts()
		end

		local isJa = (_G.currentGameLang or "ko") == "ja"
		local jaFont9 = isJa and loadExistingFont("src/data/font/Galmuri9W.fnt") or nil
		local jaFont9S = isJa and loadExistingFont("src/data/font/Galmuri9WS.fnt") or nil
		local jaFont7 = isJa and loadExistingFont("src/data/font/Galmuri7W.fnt") or nil
		local jaFont7S = isJa and loadExistingFont("src/data/font/Galmuri7WS.fnt") or nil
		local mainFont, mainPath = loadReloadFont("src/data/font/Galmuri9W.fnt")

		if mainFont then
			applyFallbacks(mainFont, jaFont9)

			local lower = tostring(mainPath):lower()
			local kind = (lower:match("%.ttf$") or lower:match("%.otf$")) and "vector" or "bmfont"

			cfgArg.fontInfo = {
				priority = 0,
				path = mainPath,
				kind = kind
			}
			cfgArg.fontPath = mainPath
			cfgArg.fontKind = kind
			cfgArg.font = mainFont
			cfgArg.fontTitle = mainFont
			cfgArg.fontBattlefieldTitle = mainFont
			cfgArg.fontPauseTitle = mainFont
			cfgArg.fontStageSelectTitle = mainFont
			cfgArg.fontClassCard = mainFont

			if cfgArg.classCard then
				cfgArg.classCard.font = mainFont
			end
		end

		local sFont = loadReloadFont("src/data/font/Galmuri9WS.fnt")

		if sFont then
			applyFallbacks(sFont, jaFont9S or jaFont9)

			cfgArg.fontGameOver = sFont

			if cfgArg.infoOverlay and cfgArg.infoOverlay.text then
				cfgArg.infoOverlay.text.titleFont = sFont
				cfgArg.infoOverlay.text.bodyFont = sFont
			end

			if cfgArg.itemShop and cfgArg.itemShop.itemLayout then
				cfgArg.itemShop.itemLayout.priceFont = sFont
				cfgArg.itemShop.itemLayout.nameFont = sFont
				cfgArg.itemShop.itemLayout.effectFont = sFont
			end

			if cfgArg.coreMessage then
				cfgArg.coreMessage.font = sFont
			end

			if cfgArg.waveLabel then
				cfgArg.waveLabel.font = sFont
			end

			if cfgArg.coreCountDisplay then
				cfgArg.coreCountDisplay.font = sFont
			end

			if cfgArg.jungsuDisplay then
				cfgArg.jungsuDisplay.font = sFont
			end

			if cfgArg.coreSelect then
				cfgArg.coreSelect.font = sFont
			end

			if cfgArg.heartNumber then
				cfgArg.heartNumber.font = sFont
			end
		end

		local bestFont = sFont or mainFont

		if cfgArg.maxUnit and bestFont then
			cfgArg.maxUnit.font = bestFont

			if cfgArg.maxUnit.waveText then
				cfgArg.maxUnit.waveText.font = bestFont
			end
		end

		local coinFont = loadReloadFont("src/data/font/Galmuri7W.fnt")

		if coinFont then
			applyFallbacks(coinFont, jaFont7 or jaFont9)

			cfgArg.fontCoin = coinFont
			cfgArg.fontCoinScale = 8 / math.max(1, coinFont:getHeight())
			cfgArg.fontJackpot = coinFont
		end

		local shopFont = loadReloadFont("src/data/font/Galmuri7WS.fnt")

		if not shopFont then
			shopFont = coinFont
		end

		if shopFont then
			applyFallbacks(shopFont, jaFont7S or jaFont7 or jaFont9)

			cfgArg.fontShopTitle = shopFont
		end
	end

	return cfg
end

return config
