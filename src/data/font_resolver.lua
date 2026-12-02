-- font_resolver.lua (reconstructed from LuaJIT bytecode, stripped/GC64)
-- Original: Slotbound-iOS/src/data/font_resolver.lua
-- Module: resolves bitmap-font (.fnt) paths per game language, swapping
--   in Latin/Russian/Other/Japanese/Chinese variants when the localized
--   file exists, tracks which path each live font was created from
--   (via a love.graphics.newFont hook), and attaches Latin fallbacks
--   to Russian fonts.

local M = {}

local function currentLang()
	return _G.currentGameLang or "ko"
end

function M.isChinese(lang)
	lang = lang or currentLang()

	return lang == "zh" or lang == "zh-Hant"
end

local existsCache = {}
local cachedGetInfo = nil

-- Cached love.filesystem.getInfo existence check. The cache is reset
-- whenever the getInfo function identity changes.
local function fileExists(path)
	if type(path) ~= "string" or path == "" then
		return false
	end

	local getInfo = love and love.filesystem and love.filesystem.getInfo

	if not getInfo then
		-- Bytecode returns the falsey chain value itself (nil/false).
		return getInfo
	end

	if cachedGetInfo ~= getInfo then
		cachedGetInfo = getInfo
		existsCache = {}
	end

	if existsCache[path] == nil then
		existsCache[path] = getInfo(path) ~= nil
	end

	return existsCache[path]
end

-- Base font key -> Russian variant font name.
local RUSSIAN_NAMES = {
	galmuri7ws = "PizelWS_Ru",
	galmuri9w = "Galmuri9W_Ru",
	galmuri7w = "Pizel7W_Ru",
	galmuri9wsline = "Galmuri9WSLine_Ru",
	galmuri9ws = "Galmuri9WS_Ru",
}

-- Russian variant name (lowercased) -> base font key.
local russianBaseByLowerName = {}

for baseKey, russianName in pairs(RUSSIAN_NAMES) do
	russianBaseByLowerName[russianName:lower()] = baseKey
end

-- Base font key -> original .fnt path.
local BASE_FONT_PATHS = {
	galmuri7ws = "src/data/font/Galmuri7WS.fnt",
	galmuri9w = "src/data/font/Galmuri9W.fnt",
	galmuri7w = "src/data/font/Galmuri7W.fnt",
	galmuri9wsline = "src/data/font/Galmuri9WSLine.fnt",
	galmuri9ws = "src/data/font/Galmuri9WS.fnt",
}

-- Map a .fnt path to the localized variant for lang (defaults to the
-- current game language); returns the path unchanged when no variant
-- applies or exists. Coin-font paths are never rewritten.
function M.resolve(path, lang)
	if type(path) ~= "string" or path == "" then
		return path
	end

	if path:find("/coinfont/", 1, true) or path:find("\\coinfont\\", 1, true) then
		return path
	end

	lang = lang or currentLang()

	local dir, filename = path:gsub("\\", "/"):match("^(.-)([^/]+)$")

	if not filename then
		return path
	end

	local stem, ext = filename:match("^(.*)(%.[^%.]+)$")

	if not stem or ext:lower() ~= ".fnt" then
		return path
	end

	if (lang == "ko" or lang == "en") and stem:lower():find("sline", 1, true) then
		local ttfPath = dir .. stem .. ".ttf"

		if fileExists(ttfPath) then
			return ttfPath
		end

		local otfPath = dir .. stem .. ".otf"

		if fileExists(otfPath) then
			return otfPath
		end
	end

	if lang == "fr" or lang == "it" or lang == "de" or lang == "es" or lang == "tr" then
		local latinPath = "src/data/font/Latin/" .. stem .. "_La" .. ext

		if fileExists(latinPath) then
			return latinPath
		end
	end

	if lang == "ru" then
		local russianName = RUSSIAN_NAMES[stem:lower()]
		local russianPath = russianName and "src/data/font/Russian/" .. russianName .. ext

		if russianPath and fileExists(russianPath) then
			return russianPath
		end

		return path
	end

	if lang == "pl" or lang == "pt" then
		local otherPath = "src/data/font/Other/" .. stem .. "_L" .. ext

		if fileExists(otherPath) then
			return otherPath
		end
	end

	if lang ~= "ja" and not M.isChinese(lang) then
		return path
	end

	if lang == "ja" then
		local japanesePath = "src/data/font/Japanese/" .. stem .. "_J" .. ext

		if fileExists(japanesePath) then
			return japanesePath
		end
	elseif M.isChinese(lang) then
		if fileExists("src/data/font/Chinese/arkpixel10.ttf") then
			return "src/data/font/Chinese/arkpixel10.ttf"
		end

		local chinesePath = "src/data/font/Chinese/" .. stem .. "_Zh" .. ext

		if fileExists(chinesePath) then
			return chinesePath
		end
	end

	return path
end

function M.pagePath(path)
	return M.resolve(path)
end

-- Weak-key map of font object -> path it was created from.
local pathCache = setmetatable({}, {
	__mode = "k",
})

function M.rememberPath(font, path)
	if font and type(path) == "string" then
		pathCache[font] = path
	end

	return font
end

function M.pathOf(font)
	return font and pathCache[font] or nil
end

function M.styleOf(font)
	local path = M.pathOf(font)

	if not path then
		return nil
	end

	local filename = path:gsub("\\", "/"):match("([^/]+)$") or path

	if filename:lower():find("ws", 1, true) then
		return "shadow"
	end

	return "plain"
end

-- Hook newFont once so every created font remembers its source path.
if love and love.graphics and love.graphics.newFont and not M._newFontHooked then
	M._newFontHooked = true

	local originalNewFont = love.graphics.newFont

	love.graphics.newFont = function(firstArg, ...)
		local font = originalNewFont(firstArg, ...)

		if font then
			if type(firstArg) == "string" then
				pathCache[font] = firstArg
			elseif type(firstArg) == "userdata" and firstArg.typeOf and firstArg:typeOf("FileData") then
				pathCache[font] = firstArg:getFilename()
			end
		end

		return font
	end
end

local fontCache = {}

-- [?] The gate upvalue is identified as fileExists from the main
-- chunk's local layout; it is the only boolean path predicate in the
-- module, and gating on resolve() (which returns a truthy string for
-- almost every input) would make the early return unreachable.
local function loadFont(path)
	if not fileExists(path) then
		return nil
	end

	if fontCache[path] == nil then
		local ok, font = pcall(love.graphics.newFont, path)

		font = ok and font or false

		if font then
			font:setFilter("nearest", "nearest")
		end

		fontCache[path] = font
	end

	return fontCache[path] or nil
end

-- Remember the font's path and, for Russian fonts, attach the Latin
-- variant and the base font as fallbacks.
function M.attachFallbacks(font, path)
	M.rememberPath(font, path)

	if not font or not font.setFallbacks or type(path) ~= "string" then
		return font
	end

	local matched = path:gsub("\\", "/"):match("/Russian/([^/]+)%.fnt$")
	local baseKey = matched and russianBaseByLowerName[matched:lower()]
	local basePath = baseKey and BASE_FONT_PATHS[baseKey]

	if not basePath then
		return font
	end

	local fallbacks = {}

	fallbacks[#fallbacks + 1] = loadFont(basePath:gsub("^src/data/font/(.+)%.fnt$", "src/data/font/Latin/%1_La.fnt"))
	fallbacks[#fallbacks + 1] = loadFont(basePath)

	if #fallbacks > 0 then
		pcall(font.setFallbacks, font, unpack(fallbacks))
	end

	return font
end

-- Lazily created shared developer font (Galmuri9W, nearest filter).
function M.developerFont(fallback)
	if not M._developerFont and love and love.graphics and love.graphics.newFont then
		M._developerFont = love.graphics.newFont("src/data/font/Galmuri9W.fnt")

		M._developerFont:setFilter("nearest", "nearest")
	end

	return M._developerFont or fallback
end

return M
