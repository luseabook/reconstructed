-- controller.lua (reconstructed from LuaJIT bytecode)
-- Original: Slotbound-iOS/src/ui/controller.lua (LuaJIT 2.1, stripped, GC64)
-- Module role: unified input controller. Owns key/pad bindings (with
-- rebind + persistence), gamepad device tracking and vibration, a virtual
-- cursor for pad navigation, on-screen glyphs for keys/buttons, input
-- "marks" for UI hit-testing, a navigation bridge that turns pad input
-- into synthetic mouse events, plus hint strips and rumble patterns.

if jit then
	jit.off(true, true)
end

----------------------------------------------------------------------
-- bindings: action definitions and the live key/pad assignment maps
----------------------------------------------------------------------

local bindings = {}

bindings.PAD_BUTTONS = {
	"a", "b", "x", "y",
	"leftshoulder", "rightshoulder",
	"triggerleft", "triggerright",
	"back", "start", "leftstick", "rightstick",
}

local PAD_BINDABLE = {}
for _, button in ipairs(bindings.PAD_BUTTONS) do
	PAD_BINDABLE[button] = true
end
bindings.PAD_BINDABLE = PAD_BINDABLE

bindings.ACTIONS = {
	{ id = "confirm", label = "controls_action_confirm", pad = "a" },
	{ id = "back", label = "controls_action_back", pad = "b" },
	{ id = "inspect", label = "controls_action_inspect", pad = "y" },
	{ id = "spin", label = "controls_action_spin", pad = "x", keys = { "space", "s" } },
	{ id = "absorb", label = "controls_action_absorb", pad = "leftshoulder", keys = { "a" } },
	{ id = "battle", label = "controls_action_battle", pad = "rightshoulder", keys = { "return" } },
	{ id = "shop", label = "controls_action_shop", pad = "triggerleft", keys = { "tab" } },
	{ id = "stone", label = "controls_action_stone", keys = { "q" } },
	{ id = "reroll", label = "upgrade_shopreroll_name", keys = { "r" } },
	{ id = "nudge1", label = "controls_action_nudge1", keys = { "1" } },
	{ id = "nudge2", label = "controls_action_nudge2", keys = { "2" } },
	{ id = "nudge3", label = "controls_action_nudge3", keys = { "3" } },
	{ id = "fastforward", label = "controls_action_fastforward", padLabel = "controls_action_fastforward_pad", pad = "triggerright", keys = { "f" } },
	{ id = "synergy", label = "controls_action_synergy", pad = "rightstick", keys = { "e" } },
	{ id = "dps", label = "controls_action_dps", pad = "leftstick", keys = { "d" } },
	{ id = "codex", label = "upgrade_codex_name", pad = "back", keys = { "c" } },
	{ id = "pause", label = "controls_action_pause", pad = "start", keys = { "escape" }, keyFixed = true },
	{ id = "collection_edit", label = "controls_action_collection_edit", keys = { "f2" }, keyFixed = true, developmentOnly = true },
}

local BY_ID = {}
for _, action in ipairs(bindings.ACTIONS) do
	BY_ID[action.id] = action
end
bindings.BY_ID = BY_ID

-- keys that can never be rebound: system keys plus f1..f24
local RESERVED_KEYS = {
	unknown = true, pause = true, escape = true, scrolllock = true,
	numlock = true, application = true, menu = true, printscreen = true,
	rgui = true, lgui = true,
}
for i = 1, 24 do
	RESERVED_KEYS["f" .. i] = true
end

local padMap = {} -- action id -> pad button (live assignments)
local keyMap = {} -- action id -> array of keys (live assignments)

local function copyArray(t)
	local out = {}
	for k, v in ipairs(t or {}) do
		out[k] = v
	end
	return out
end

function bindings.resetPad()
	for _, action in ipairs(bindings.ACTIONS) do
		padMap[action.id] = action.pad
	end
end

function bindings.resetKeys()
	for _, action in ipairs(bindings.ACTIONS) do
		if action.keys then
			keyMap[action.id] = copyArray(action.keys)
		end
	end
end

function bindings.reset()
	bindings.resetPad()
	bindings.resetKeys()
end

function bindings.isKeyReserved(key)
	if type(key) ~= "string" or key == "" then
		return true
	end
	return RESERVED_KEYS[key] == true
end

function bindings.padButton(id)
	return padMap[id]
end

function bindings.keyList(id)
	return keyMap[id]
end

-- developmentOnly actions only exist in dev builds: a release flag file
-- in the game directory hides them.
function bindings.available(id)
	local action = BY_ID[id]
	if not action then
		return false
	end
	if not action.developmentOnly then
		return true
	end
	local fs = love and love.filesystem
	if not fs then
		return false
	end
	if not fs.getInfo then
		return false
	end
	if fs.getInfo("release.flag", "file") then
		return false
	end
	if not fs.getInfo("build_release.flag", "file") then
		return true
	end
	return false
end

function bindings.actionForPad(button)
	for _, action in ipairs(bindings.ACTIONS) do
		if padMap[action.id] == button then
			if bindings.available(action.id) then
				return action.id
			end
		end
	end
	return nil
end

function bindings.actionForKey(key)
	if key == nil then
		return nil
	end
	for _, action in ipairs(bindings.ACTIONS) do
		local keys = keyMap[action.id]
		if keys then
			if bindings.available(action.id) then
				for _, k in ipairs(keys) do
					if k == key then
						return action.id
					end
				end
			end
		end
	end
	return nil
end

-- returns ok, and the action that previously owned the button (its old
-- button is swapped to this action's previous button)
function bindings.setPad(id, button)
	if not BY_ID[id] then
		return false
	end
	if not PAD_BINDABLE[button] then
		return false
	end
	local old = padMap[id]
	if old == button then
		return true, nil
	end
	local prev = bindings.actionForPad(button)
	padMap[id] = button
	if prev and prev ~= id then
		padMap[prev] = old
	end
	return true, prev
end

-- returns ok, and the action the key was stolen from (if any)
function bindings.setKey(id, key)
	local action = BY_ID[id]
	if not action then
		return false
	end
	if not action.keys then
		return false
	end
	if action.keyFixed then
		return false
	end
	if bindings.isKeyReserved(key) then
		return false
	end
	local list = keyMap[id] or {}
	local other = bindings.actionForKey(key)
	keyMap[id] = { key }
	if other and other ~= id then
		local otherAction = BY_ID[other]
		if otherAction and otherAction.keyFixed then
			-- cannot steal from a fixed binding: roll back
			keyMap[id] = list
			return false
		end
		local kept = {}
		for _, k in ipairs(keyMap[other] or {}) do
			if k ~= key then
				kept[#kept + 1] = k
			end
		end
		if #kept == 0 and list[1] and list[1] ~= key then
			kept[1] = list[1]
		end
		keyMap[other] = kept
	end
	return true, other
end

function bindings.serialize()
	local pad = {}
	local keys = {}
	for _, action in ipairs(bindings.ACTIONS) do
		pad[action.id] = padMap[action.id]
		if action.keys and not action.keyFixed then
			keys[action.id] = copyArray(keyMap[action.id])
		end
	end
	return pad, keys
end

-- detects saves written when synergy/dps sat on the swapped stick
-- defaults; returns a migrated copy, or the input unchanged
function bindings.movedDefaults(saved)
	if saved.synergy ~= "back" then
		return saved
	end
	if saved.dps ~= "rightstick" then
		return saved
	end
	local out = {}
	for k, v in pairs(saved) do
		if v ~= "leftstick" or k == "collection_edit" then
			out[k] = v
		else
			return saved
		end
	end
	out.dps = "leftstick"
	out.synergy = "rightstick"
	return out
end

function bindings.load(padData, keyData)
	bindings.reset()
	if type(padData) == "table" then
		padData = bindings.movedDefaults(padData)
		local used = {}
		local ok = true
		local accepted = {}
		local deferred = {}
		for _, action in ipairs(bindings.ACTIONS) do
			if action.pad then
				local savedPad = padData[action.id]
				if savedPad == nil then
					deferred[#deferred + 1] = action
				elseif type(savedPad) ~= "string" or not PAD_BINDABLE[savedPad] or used[savedPad] then
					ok = false
					break
				else
					used[savedPad] = true
					accepted[action.id] = savedPad
				end
			end
		end
		if ok then
			for _, action in ipairs(deferred) do
				local button = action.pad
				if used[button] then
					button = nil
					for _, candidate in ipairs(bindings.PAD_BUTTONS) do
						if not used[candidate] then
							button = candidate
							break
						end
					end
				end
				if not button then
					ok = false
					break
				end
				used[button] = true
				accepted[action.id] = button
			end
		end
		if ok then
			for id, button in pairs(accepted) do
				padMap[id] = button
			end
		end
	end
	if type(keyData) == "table" then
		local used = {}
		local ok = true
		local accepted = {}
		local deferred = {}
		for _, action in ipairs(bindings.ACTIONS) do
			if action.keys then
				local savedList
				if action.keyFixed and action.keys then
					savedList = action.keys
				else
					savedList = keyData[action.id]
				end
				if savedList == nil then
					deferred[#deferred + 1] = action
				elseif type(savedList) ~= "table" then
					ok = false
					break
				else
					local newList = {}
					for _, k in ipairs(savedList) do
						if type(k) ~= "string" or used[k] then
							ok = false
							break
						end
						if not action.keyFixed and bindings.isKeyReserved(k) then
							ok = false
							break
						end
						used[k] = true
						newList[#newList + 1] = k
					end
					if ok then
						accepted[action.id] = newList
					else
						break
					end
				end
			end
		end
		if ok then
			for _, action in ipairs(deferred) do
				local newList = {}
				for _, k in ipairs(action.keys) do
					if not used[k] then
						used[k] = true
						newList[#newList + 1] = k
					end
				end
				accepted[action.id] = newList
			end
			for id, list in pairs(accepted) do
				keyMap[id] = list
			end
		end
	end
end

bindings.reset()

--=============================================================================
-- glyphs: procedural pixel-art glyphs for pad buttons and keyboard keys.
--=============================================================================

local glyphs = {}

local function parseColor(hex, alpha)
	return {
		tonumber(hex:sub(1, 2), 16) / 255,
		tonumber(hex:sub(3, 4), 16) / 255,
		tonumber(hex:sub(5, 6), 16) / 255,
		alpha or 1,
	}
end

local colorDark = parseColor("1c141f")
local paletteClassic = {
	fill = parseColor("4b3f57"),
	hi = parseColor("67597a"),
	lo = parseColor("33293c"),
	out = colorDark,
}
local buttonSets = {
	a = {
		fill = parseColor("5b9e4f"),
		hi = parseColor("80bf6c"),
		lo = parseColor("3e7537"),
		out = colorDark,
		side = parseColor("2c5428"),
	},
	b = {
		fill = parseColor("bf4f49"),
		hi = parseColor("dc7569"),
		lo = parseColor("8b3536"),
		out = colorDark,
		side = parseColor("652628"),
	},
	x = {
		fill = parseColor("4a73bf"),
		hi = parseColor("7097dc"),
		lo = parseColor("33518d"),
		out = colorDark,
		side = parseColor("253b67"),
	},
	y = {
		fill = parseColor("cda13a"),
		hi = parseColor("e8c562"),
		lo = parseColor("967427"),
		out = colorDark,
		side = parseColor("6d541c"),
	},
}
local palettePaper = {
	fill = parseColor("eee9c3"),
	hi = parseColor("fbf7e2"),
	lo = parseColor("bbb799"),
	out = parseColor("3e3546"),
}
local colorCream = parseColor("f7f1e0")
local colorPaperInk = parseColor("ede6d0")
local colorDarkText = parseColor("2e222f")
local pastel = {
	a = parseColor("9cc3f5"),
	b = parseColor("f09a95"),
	x = parseColor("e7a9e6"),
	y = parseColor("79d3b6"),
}

glyphs.SKINS = { "classic", "raised", "paper", "ink" }
local skinSet = {}
for _, name in ipairs(glyphs.SKINS) do
	skinSet[name] = true
end
local currentSkin = "classic"

local colorsClassic = {
	a = parseColor("3d7a33"),
	b = parseColor("a53a35"),
	x = parseColor("34599f"),
	y = parseColor("94701c"),
}
local colorsAlt = {
	a = parseColor("3f74b8"),
	b = parseColor("bb4b45"),
	x = parseColor("a2509f"),
	y = parseColor("2f8e70"),
}
local paletteInk = {
	fill = parseColor("2b2131"),
	hi = parseColor("2b2131"),
	lo = parseColor("2b2131"),
	out = colorDark,
}
local colorEdge = parseColor("8e819b")

local function withSide(palette, side)
	return {
		depth = 2,
		fill = palette.fill,
		hi = palette.hi,
		lo = palette.lo,
		out = palette.out,
		side = side,
	}
end

local function withEdge(palette, edge)
	return {
		fill = palette.fill,
		hi = palette.hi,
		lo = palette.lo,
		out = palette.out,
		edge = edge,
	}
end

local function facePalette(skin)
	if skin == "raised" then
		return withSide(paletteClassic, parseColor("2a2131")), colorPaperInk, paletteClassic.lo
	elseif skin == "paper" then
		return palettePaper, colorDarkText, nil
	elseif skin == "ink" then
		return withEdge(paletteInk, colorEdge), colorPaperInk, nil
	end
	return paletteClassic, colorPaperInk, paletteClassic.lo
end

local function keyPalette(skin)
	if skin == "raised" then
		return withSide(palettePaper, parseColor("8f8a6f")), colorDarkText
	elseif skin == "ink" then
		return withEdge(paletteInk, colorEdge), colorPaperInk
	end
	return palettePaper, colorDarkText
end

function glyphs.textWidth(text)
	if #text == 0 then
		return 0
	end
	return #text * 4 - 1
end

local CIRCLE_FACE = { "...#####...", "..#######..", ".#########.", "###########", "###########", "###########", "###########", "###########", ".#########.", "..#######..", "...#####..." }
local CIRCLE_STICK = { "....#####....", "..#########..", ".###########.", ".###########.", "#############", "#############", "#############", "#############", "#############", ".###########.", ".###########.", "..#########..", "....#####...." }
local BAR_TEMPLATE = { "..###########..", ".#############.", "###############", "###############", "###############", "###############", "###############", ".#############.", "..###########.." }
local CIRCLE_WIDE = { "...#########...", ".#############.", "###############", "###############", "###############", "###############", "###############", "###############", "###############", "###############", ".#############." }
local PLUS_ROWS = { "....###....", "....###....", "....###....", "....###....", "###########", "###########", "###########", "....###....", "....###....", "....###....", "....###...." }
local FACE_GLYPHS = {
  A = { ".###.", "#...#", "#####", "#...#", "#...#" },
  B = { "####.", "#...#", "####.", "#...#", "####." },
  X = { "#...#", ".#.#.", "..#..", ".#.#.", "#...#" },
  Y = { "#...#", ".#.#.", "..#..", "..#..", "..#.." },
}
local PAD_GLYPHS = {
  a = { "#...#", ".#.#.", "..#..", ".#.#.", "#...#" },
  b = { ".###.", "#...#", "#...#", "#...#", ".###." },
  x = { "#####", "#...#", "#...#", "#...#", "#####" },
  y = { "...#...", "..#.#..", ".#...#.", "#.....#", "#######" },
}
local PAD_ICONS = {
  menu = { "#####", ".....", "#####", ".....", "#####" },
  view = { "#####..", "#...###", "#####.#", "..#...#", "..#####" },
  plus = { "..#..", "..#..", "#####", "..#..", "..#.." },
  minus = { ".....", ".....", "#####", ".....", "....." },
  share = { "..#..", ".###.", "#.#.#", "..#..", "..#.." },
  up = { "..#..", ".###.", "#####", "..#..", "..#.." },
  down = { "..#..", "..#..", "#####", ".###.", "..#.." },
  left = { "..#..", ".##..", "#####", ".##..", "..#.." },
  right = { "..#..", "..##.", "#####", "..##.", "..#.." },
}
local SQUARE_ROWS = { ".#####.", "#.....#", "#.....#", "#.....#", "#.....#", "#.....#", ".#####." }
local FONT = {
  ["A"] = { ".#.", "#.#", "###", "#.#", "#.#" },
  ["B"] = { "##.", "#.#", "##.", "#.#", "##." },
  ["C"] = { ".##", "#..", "#..", "#..", ".##" },
  ["D"] = { "##.", "#.#", "#.#", "#.#", "##." },
  ["E"] = { "###", "#..", "##.", "#..", "###" },
  ["F"] = { "###", "#..", "##.", "#..", "#.." },
  ["G"] = { ".##", "#..", "#.#", "#.#", ".##" },
  ["H"] = { "#.#", "#.#", "###", "#.#", "#.#" },
  ["I"] = { "###", ".#.", ".#.", ".#.", "###" },
  ["J"] = { "..#", "..#", "..#", "#.#", ".#." },
  ["K"] = { "#.#", "#.#", "##.", "#.#", "#.#" },
  ["L"] = { "#..", "#..", "#..", "#..", "###" },
  ["M"] = { "#.#", "###", "###", "#.#", "#.#" },
  ["N"] = { "##.", "#.#", "#.#", "#.#", "#.#" },
  ["O"] = { ".#.", "#.#", "#.#", "#.#", ".#." },
  ["P"] = { "##.", "#.#", "##.", "#..", "#.." },
  ["Q"] = { ".#.", "#.#", "#.#", "##.", ".##" },
  ["R"] = { "##.", "#.#", "##.", "#.#", "#.#" },
  ["S"] = { ".##", "#..", ".#.", "..#", "##." },
  ["T"] = { "###", ".#.", ".#.", ".#.", ".#." },
  ["U"] = { "#.#", "#.#", "#.#", "#.#", "###" },
  ["V"] = { "#.#", "#.#", "#.#", "#.#", ".#." },
  ["W"] = { "#.#", "#.#", "###", "###", "#.#" },
  ["X"] = { "#.#", "#.#", ".#.", "#.#", "#.#" },
  ["Y"] = { "#.#", "#.#", ".#.", ".#.", ".#." },
  ["Z"] = { "###", "..#", ".#.", "#..", "###" },
  ["0"] = { "###", "#.#", "#.#", "#.#", "###" },
  ["1"] = { ".#.", "##.", ".#.", ".#.", "###" },
  ["2"] = { "##.", "..#", ".#.", "#..", "###" },
  ["3"] = { "##.", "..#", ".#.", "..#", "##." },
  ["4"] = { "#.#", "#.#", "###", "..#", "..#" },
  ["5"] = { "###", "#..", "##.", "..#", "##." },
  ["6"] = { ".##", "#..", "###", "#.#", "###" },
  ["7"] = { "###", "..#", ".#.", ".#.", ".#." },
  ["8"] = { "###", "#.#", "###", "#.#", "###" },
  ["9"] = { "###", "#.#", "###", "..#", "##." },
  ["-"] = { "...", "...", "###", "...", "..." },
  ["+"] = { "...", ".#.", "###", ".#.", "..." },
  ["."] = { "...", "...", "...", "...", ".#." },
  [","] = { "...", "...", "...", ".#.", "#.." },
  ["/"] = { "..#", "..#", ".#.", "#..", "#.." },
  ["="] = { "...", "###", "...", "###", "..." },
  ["["] = { "##.", "#..", "#..", "#..", "##." },
  ["]"] = { ".##", "..#", "..#", "..#", ".##" },
  [";"] = { "...", ".#.", "...", ".#.", "#.." },
  ["\'"] = { ".#.", ".#.", "...", "...", "..." },
  ["`"] = { "#..", ".#.", "...", "...", "..." },
  ["\\"] = { "#..", "#..", ".#.", "..#", "..#" },
}
local PAD_LABELS = {
  xbox = { rightstick = "RS", leftstick = "LS", triggerright = "RT", triggerleft = "LT", rightshoulder = "RB", leftshoulder = "LB" },
  playstation = { rightstick = "R3", leftstick = "L3", triggerright = "R2", triggerleft = "L2", rightshoulder = "R1", leftshoulder = "L1" },
  nintendo = { rightstick = "RS", leftstick = "LS", triggerright = "ZR", triggerleft = "ZL", rightshoulder = "R", leftshoulder = "L" },
}
local KEY_LABELS = { rctrl = "CTRL", lshift = "SHIFT", backspace = "BKSP", rshift = "SHIFT", kpenter = "ENTER", lctrl = "CTRL", ["return"] = "ENTER", pagedown = "PGDN", pageup = "PGUP", tab = "TAB", home = "HOME", insert = "INS", delete = "DEL", escape = "ESC", capslock = "CAPS", ralt = "ALT", lalt = "ALT", ["end"] = "END", space = "SPACE" }
local MAC_LABELS = { backspace = "DELETE", rgui = "CMD", ralt = "OPTION", lalt = "OPTION", ["return"] = "RETURN", lgui = "CMD" }
local PAD_OUTLINE = { "...#########...", ".#############.", "###############", "###############", "###############", "#####.....#####", "####.......####", ".##.........##." }
local DPAD_CROSS = { ".#.", "###", ".#." }
local DPAD_RING = { ".#.", "#.#", ".#." }

local function renderGlyph(rows, palette, extras)
	local h = #rows
	local w = #rows[1]
	local depth = palette.depth or 0
	local W = w + 2
	local H = h + 2 + depth
	local img = love.image.newImageData(W, H)

	local function filled(x, y)
		if y < 1 then return false end
		if h < y then return false end
		if x < 1 then return false end
		if w < x then return false end
		return rows[y]:sub(x, x) == "#"
	end

	local function shadowed(x, y)
		if depth <= 0 then return false end
		if filled(x, y) then return false end
		for i = 1, depth do
			if filled(x, y - i) then return true end
		end
		return false
	end

	local function solid(x, y)
		return filled(x, y) or shadowed(x, y)
	end

	local function setPx(x, y, color)
		if 0 > x then return end
		if 0 > y then return end
		if x >= W then return end
		if y >= H then return end
		img:setPixel(x, y, color[1], color[2], color[3], color[4] or 1)
	end

	for py = 0, H - 1 do
		for px = 0, W - 1 do
			if filled(px, py) then
				local color = palette.fill
				local border = not (filled(px - 1, py) and filled(px + 1, py)
					and filled(px, py - 1) and filled(px, py + 1))
				if palette.edge and border then
					color = palette.edge
				elseif not filled(px, py - 1) then
					color = palette.hi
				elseif not filled(px, py + 1) then
					color = palette.lo
				end
				setPx(px, py, color)
			elseif shadowed(px, py) then
				setPx(px, py, palette.side)
			elseif solid(px - 1, py) or solid(px + 1, py) or solid(px, py - 1) or solid(px, py + 1) then
				setPx(px, py, palette.out)
			end
		end
	end

	for _, e in ipairs(extras or {}) do
		local ox = e.x or 1
		local oy = e.y or 1
		if e.shadow then
			for cy, row in ipairs(e.rows) do
				for cx = 1, #row do
					if row:sub(cx, cx) == "#" then
						local covered = e.rows[cy + 1] and e.rows[cy + 1]:sub(cx, cx) == "#"
						local X = ox + cx - 1
						local Y = oy + cy
						if not covered and filled(X, Y) then
							setPx(X, Y, e.shadow)
						end
					end
				end
			end
		end
		for cy, row in ipairs(e.rows) do
			for cx = 1, #row do
				if row:sub(cx, cx) == "#" then
					setPx(ox + cx - 1, oy + cy - 1, e.color)
				end
			end
		end
	end

	return img
end

local function textRows(text)
	local out = { "", "", "", "", "" }
	for i = 1, #text do
		local glyph = FONT[text:sub(i, i)] or FONT["-"]
		for r = 1, 5 do
			out[r] = out[r] .. glyph[r] .. (i < #text and "." or "")
		end
	end
	return out
end

local function barRows(minWidth)
	local w = math.max(15, minWidth)
	local out = {}
	for idx, row in ipairs(BAR_TEMPLATE) do
		local lead = row:find("#") - 1
		out[idx] = string.rep(".", lead) .. string.rep("#", w - 2 * lead) .. string.rep(".", lead)
	end
	return out
end

local function centerOffset(a, b, c, d)
	return math.floor((a - c) / 2) + 1, math.floor((b - d) / 2) + 1
end

local function faceButtonImageData(style, button, skin)
	local faceRows = FACE_GLYPHS[button:upper()]
	if style == "playstation" then
		local padRows = PAD_GLYPHS[button]
		local ox, oy = 4, 4
		if button == "y" then
			ox, oy = 3, 3
		end
		if skin == "paper" then
			return renderGlyph(CIRCLE_FACE, palettePaper, {
				{ rows = padRows, color = colorsAlt[button], x = ox, y = oy },
			})
		elseif skin == "ink" then
			return renderGlyph(CIRCLE_FACE, withEdge(paletteInk, pastel[button]), {
				{ rows = padRows, color = pastel[button], x = ox, y = oy },
			})
		end
		return renderGlyph(CIRCLE_FACE, (facePalette(skin)), {
			{ rows = padRows, color = pastel[button], x = ox, y = oy },
		})
	elseif style == "nintendo" then
		local pal, ink, lo = facePalette(skin)
		return renderGlyph(CIRCLE_FACE, pal, {
			{ rows = faceRows, color = ink, shadow = lo, x = 4, y = 4 },
		})
	end
	local set = buttonSets[button]
	if skin == "raised" then
		return renderGlyph(CIRCLE_FACE, withSide(set, set.side), {
			{ rows = faceRows, color = colorCream, shadow = set.lo, x = 4, y = 4 },
		})
	elseif skin == "paper" then
		return renderGlyph(CIRCLE_FACE, palettePaper, {
			{ rows = faceRows, color = colorsClassic[button], x = 4, y = 4 },
		})
	elseif skin == "ink" then
		return renderGlyph(CIRCLE_FACE, withEdge(paletteInk, set.fill), {
			{ rows = faceRows, color = set.hi, x = 4, y = 4 },
		})
	end
	return renderGlyph(CIRCLE_FACE, set, {
		{ rows = faceRows, color = colorCream, shadow = set.lo, x = 4, y = 4 },
	})
end

local function dpadRows(dir)
	local rows = {}
	for i = 1, 11 do
		rows[i] = string.rep(".", 11)
	end
	local function stretch(x0, y0, x1, y1)
		for y = y0, y1 do
			rows[y] = rows[y]:sub(1, x0 - 1) .. string.rep("#", x1 - x0 + 1) .. rows[y]:sub(x1 + 1)
		end
	end
	if dir == "up" then
		stretch(5, 1, 7, 3)
	elseif dir == "down" then
		stretch(5, 9, 7, 11)
	elseif dir == "left" then
		stretch(1, 5, 3, 7)
	elseif dir == "right" then
		stretch(9, 5, 11, 7)
	end
	return rows
end

local function padButtonImageData(style, button, skin)
	if button == "a" or button == "b" or button == "x" or button == "y" then
		return faceButtonImageData(style, button, skin)
	end
	local palette, ink, lo = facePalette(skin)
	local labels = PAD_LABELS[style] or PAD_LABELS.xbox
	if button == "leftshoulder" or button == "rightshoulder" then
		local rows = textRows(labels[button])
		local bar = barRows(glyphs.textWidth(labels[button]) + 8)
		local ox, oy = centerOffset(#bar[1], #bar, #rows[1], 5)
		return renderGlyph(bar, palette, {
			{ rows = rows, color = ink, x = ox, y = oy, shadow = lo },
		})
	elseif button == "triggerleft" or button == "triggerright" then
		local rows = textRows(labels[button])
		local ox = centerOffset(#CIRCLE_WIDE[1], #CIRCLE_WIDE, #rows[1], 5)
		return renderGlyph(CIRCLE_WIDE, palette, {
			{ rows = rows, color = ink, x = ox, y = 4, shadow = lo },
		})
	elseif button == "start" or button == "back" then
		if style == "playstation" then
			local glyph = button == "start" and PAD_ICONS.menu or PAD_ICONS.share
			return renderGlyph(BAR_TEMPLATE, palette, {
				{ rows = glyph, color = ink, shadow = lo, x = 6, y = 3 },
			})
		elseif style == "nintendo" then
			local glyph = button == "start" and PAD_ICONS.plus or PAD_ICONS.minus
			return renderGlyph(CIRCLE_FACE, palette, {
				{ rows = glyph, color = ink, shadow = lo, x = 4, y = 4 },
			})
		elseif button == "back" then
			return renderGlyph(CIRCLE_FACE, palette, {
				{ rows = PAD_ICONS.view, color = ink, shadow = lo, x = 3, y = 4 },
			})
		end
		return renderGlyph(CIRCLE_FACE, palette, {
			{ rows = PAD_ICONS.menu, color = ink, shadow = lo, x = 4, y = 4 },
		})
	elseif button == "leftstick" or button == "rightstick" then
		local rows = textRows(labels[button])
		local ox, oy = centerOffset(#CIRCLE_STICK[1], #CIRCLE_STICK, #rows[1], 5)
		return renderGlyph(CIRCLE_STICK, palette, {
			{ rows = rows, color = ink, x = ox, y = oy, shadow = lo },
		})
	elseif button == "lstick" or button == "rstick" then
		local letter = button == "lstick" and "L" or "R"
		local letterColor = paletteClassic.hi
		if skin == "paper" and palettePaper.lo then
			letterColor = palettePaper.lo
		elseif skin == "ink" and colorEdge then
			letterColor = colorEdge
		end
		return renderGlyph(CIRCLE_FACE, palette, {
			{ rows = SQUARE_ROWS, color = letterColor, x = 3, y = 3 },
			{ rows = FONT[letter], color = ink, shadow = lo, x = 5, y = 4 },
		})
	elseif button == "pad" then
		return renderGlyph(PAD_OUTLINE, palette, {
			{ rows = DPAD_CROSS, color = ink, x = 3, y = 2 },
			{ rows = DPAD_RING, color = ink, x = 11, y = 2 },
		})
	end
	local prefix4 = button:sub(1, 4)
	if prefix4 == "dpad" or button:sub(1, 2) == "dp" then
		local filter = {}
		if button == "dpad" then
			filter = {}
		elseif button == "dpad_ud" then
			filter = { up = true, down = true }
		elseif button == "dpad_lr" then
			filter = { left = true, right = true }
		else
			filter[button:sub(3)] = true
		end
		local extras = {}
		for dir in pairs(filter) do
			extras[#extras + 1] = { rows = dpadRows(dir), color = ink, x = 1, y = 1 }
		end
		return renderGlyph(PLUS_ROWS, palette, extras)
	end
	return renderGlyph(CIRCLE_FACE, palette, {
		{ rows = FONT["-"] or { "###" }, color = ink, x = 5, y = 4 },
	})
end


local function isMac()
	local platform = glyphs.platform
	if platform == nil then
		if love.system and love.system.getOS then
			local ok, os = pcall(love.system.getOS)
			if ok then
				platform = os or nil
			else
				platform = nil
			end
		end
	end
	return platform == "OS X"
end

function glyphs.keyLabel(key)
	key = tostring(key or "")
	local mac = MAC_LABELS[key]
	if mac and isMac() then
		return mac
	end
	local label = KEY_LABELS[key]
	if label then
		return label
	end
	local digit = key:match("^kp(.)$")
	if digit then
		return "N" .. digit:upper()
	end
	local upper = key:upper()
	local out = ""
	for i = 1, #upper do
		local ch = upper:sub(i, i)
		if FONT[ch] then
			out = out .. ch
		end
		if #out >= 5 then
			break
		end
	end
	if out == "" then
		out = "?"
	end
	return out
end

local function keyImageDataRaw(name, skin)
	local palette, color = keyPalette(skin)
	local glyph = PAD_ICONS[name]
	if name == "up" or name == "down" or name == "left" or name == "right" then
		local rows = barRows(13)
		for i = 1, #rows do
			rows[i] = rows[i]:gsub("^%.%.", ".#"):gsub("%.%.$", "#.")
		end
		return renderGlyph(rows, palette, {
			{ rows = glyph, color = color, x = 5, y = 3 },
		})
	end
	local label = glyphs.keyLabel(name)
	local rows = textRows(label)
	local w = math.max(9, glyphs.textWidth(label) + 6)
	local bar = {}
	for r = 1, 9 do
		if r == 1 or r == 9 then
			bar[r] = "." .. string.rep("#", w - 2) .. "."
		else
			bar[r] = string.rep("#", w)
		end
	end
	local ox = centerOffset(w, 9, #rows[1], 5)
	return renderGlyph(bar, palette, {
		{ rows = rows, color = color, x = ox, y = 3 },
	})
end

local HUD_STYLE = {
	padX = 3,
	padY = 2,
	radius = 2,
	face = parseColor("120c14", 0.74),
	ink = parseColor("f2efe6"),
}

local function insideRounded(x, y, w, h, r)
	if x < 0 or y < 0 or w <= x or h <= y then
		return false
	end
	if r <= 0 then
		return true
	end
	local dx
	if x < r then
		dx = r - x - 0.5
	elseif x < w - r then
		dx = nil
	else
		dx = x + 0.5 - (w - r)
	end
	local dy
	if y < r then
		dy = r - y - 0.5
	elseif y < h - r then
		dy = nil
	else
		dy = y + 0.5 - (h - r)
	end
	if not dx or not dy then
		return true
	end
	if r == 1 then
		return false
	end
	if r == 2 then
		return dx < 1 and dy < 1
	end
	return dx * dx + dy * dy <= r * r
end

local fontCache = nil

local function measureText(text)
	if fontCache == nil then
		local ok, f = pcall(love.graphics.newFont, "src/data/font/Galmuri9W.fnt")
		fontCache = ok and f or false
		if fontCache then
			fontCache:setFilter("nearest", "nearest")
		end
	end
	if not fontCache then
		return nil
	end
	local w = fontCache:getWidth(text) + 4
	local h = fontCache:getHeight() + 4
	local ok, canvas = pcall(love.graphics.newCanvas, w, h)
	if not ok or not canvas then
		return nil
	end
	local g = love.graphics
	g.push("all")
	g.setCanvas(canvas)
	g.origin()
	g.setShader()
	g.setScissor()
	g.clear(0, 0, 0, 0)
	g.setBlendMode("alpha")
	g.setColor(1, 1, 1, 1)
	g.setFont(fontCache)
	g.print(text, 2, 2)
	g.pop()
	local okData, data = pcall(canvas.newImageData, canvas)
	canvas:release()
	if not okData or not data then
		return nil
	end
	local minX, minY = math.huge, math.huge
	local maxX, maxY = -1, -1
	local grid = {}
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local _, _, _, a = data:getPixel(x, y)
			if a > 0.5 then
				grid[y] = grid[y] or {}
				grid[y][x] = true
				if x < minX then minX = x end
				if maxX < x then maxX = x end
				if y < minY then minY = y end
				if maxY < y then maxY = y end
			end
		end
	end
	data:release()
	if maxX < 0 then
		return nil
	end
	local rows = {}
	for ry = minY, maxY do
		local row = {}
		rows[ry - minY] = row
		for rx = minX, maxX do
			if grid[ry] and grid[ry][rx] then
				row[rx - minX] = true
			end
		end
	end
	return { w = maxX - minX + 1, h = maxY - minY + 1, rows = rows }
end

local function hudKeyImageDataImpl(text, parity)
	local bitmap = measureText(glyphs.keyLabel(text))
	if not bitmap then
		return nil
	end
	local function bitmapFilled(x, y)
		if bitmap.rows[y] == nil then
			return false
		end
		return bitmap.rows[y][x] == true
	end
	local W = bitmap.w + HUD_STYLE.padX * 2
	local H = bitmap.h + HUD_STYLE.padY * 2
	if W < H then
		W = H
		if (W - bitmap.w) % 2 == 1 then
			W = W + 1
		end
	end
	if parity == "even" then
		if W % 2 == 1 then
			W = W + 1
		end
	elseif parity == "odd" then
		if W % 2 == 0 then
			W = W + 1
		end
	end
	local ox = math.ceil((W - bitmap.w) / 2)
	local img = love.image.newImageData(W, H)
	local face = HUD_STYLE.face
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			if insideRounded(x, y, W, H, HUD_STYLE.radius) then
				img:setPixel(x, y, face[1], face[2], face[3], face[4])
			end
		end
	end
	local ink = HUD_STYLE.ink
	for by = 0, bitmap.h - 1 do
		for bx = 0, bitmap.w - 1 do
			if bitmapFilled(bx, by) then
				img:setPixel(ox + bx, HUD_STYLE.padY + by, ink[1], ink[2], ink[3], 1)
			end
		end
	end
	return img
end

local imageCache = {}

local function toImage(data)
	if not data then
		return false
	end
	if not (love and love.graphics and love.graphics.newImage) then
		return false
	end
	local ok, img = pcall(love.graphics.newImage, data)
	if not ok then
		return false
	end
	if not img then
		return false
	end
	img:setFilter("nearest", "nearest")
	return img
end

function glyphs.skin()
	return currentSkin
end

function glyphs.setSkin(name)
	if not skinSet[name] then
		return false
	end
	if name == currentSkin then
		return false
	end
	currentSkin = name
	glyphs.clearCache()
	return true
end

function glyphs.imageData(style, button, skin)
	local ok, res = pcall(padButtonImageData, style or "xbox", tostring(button or ""), skin or currentSkin)
	if ok then
		return res or nil
	end
	return nil
end

function glyphs.keyImageData(name, skin)
	local ok, res = pcall(keyImageDataRaw, tostring(name or ""), skin or currentSkin)
	if ok then
		return res or nil
	end
	return nil
end

function glyphs.image(style, button)
	local key = "pad:" .. currentSkin .. ":" .. tostring(style) .. ":" .. tostring(button)
	local img = imageCache[key]
	if img == nil then
		img = toImage(glyphs.imageData(style, button))
		imageCache[key] = img
	end
	if img then
		return img
	end
	return nil
end

function glyphs.keyImage(name)
	local key = "key:" .. currentSkin .. ":" .. tostring(name)
	local img = imageCache[key]
	if img == nil then
		img = toImage(glyphs.keyImageData(name))
		imageCache[key] = img
	end
	if img then
		return img
	end
	return nil
end

function glyphs.size(style, button)
	local img = glyphs.image(style, button)
	if not img then
		return 0, 0
	end
	return img:getWidth(), img:getHeight()
end

function glyphs.draw(style, button, x, y, alpha)
	local img = glyphs.image(style, button)
	if not img then
		return 0, 0
	end
	love.graphics.setColor(1, 1, 1, alpha or 1)
	love.graphics.draw(img, math.floor(x + 0.5), math.floor(y + 0.5))
	return img:getWidth(), img:getHeight()
end

glyphs.HUD_KEY_INK = HUD_STYLE.ink

function glyphs.hudKeyImageData(text, parity)
	local ok, res = pcall(hudKeyImageDataImpl, tostring(text or ""), parity)
	if ok then
		return res or nil
	end
	return nil
end

function glyphs.hudKeyImage(text, parity)
	local key = "hudkey:" .. tostring(parity or "") .. ":" .. tostring(text)
	local img = imageCache[key]
	if img == nil then
		img = toImage(glyphs.hudKeyImageData(text, parity))
		imageCache[key] = img
	end
	if img then
		return img
	end
	return nil
end

function glyphs.keySize(name)
	local img = glyphs.keyImage(name)
	if not img then
		return 0, 0
	end
	return img:getWidth(), img:getHeight()
end

function glyphs.drawKey(name, x, y, alpha)
	local img = glyphs.keyImage(name)
	if not img then
		return 0, 0
	end
	love.graphics.setColor(1, 1, 1, alpha or 1)
	love.graphics.draw(img, math.floor(x + 0.5), math.floor(y + 0.5))
	return img:getWidth(), img:getHeight()
end

function glyphs.keysWidth(keys)
	local total = 0
	for i, key in ipairs(keys or {}) do
		local w = glyphs.keySize(key)
		total = total + w + (i > 1 and 3 or 0)
	end
	return total
end

function glyphs.drawKeys(keys, x, y, alpha)
	local cx = x
	for i, key in ipairs(keys or {}) do
		if i > 1 then
			cx = cx + 3
		end
		local w = glyphs.drawKey(key, cx, y, alpha)
		cx = cx + w
	end
	return cx - x
end

function glyphs.clearCache()
	for key, img in pairs(imageCache) do
		if img and img.release then
			pcall(img.release, img)
		end
		imageCache[key] = nil
	end
end


--=============================================================================
-- device: gamepad tracking, style detection and vibration.
--=============================================================================

local device = {}
local deviceList = {}
local activeJoystick = nil
local ID_STYLE_MAP = { [1118] = "xbox", [1356] = "playstation", [1406] = "nintendo" }

local function isGamepad(js)
	if not js then
		return false
	end
	local ok, res = pcall(js.isGamepad, js)
	return ok and res == true
end

device.styleSetting = "auto"
device.vibration = true

function device.detectStyle(js)
	if not js then
		return "xbox"
	end
	if js.getDeviceInfo then
		local ok, info = pcall(js.getDeviceInfo, js)
		if ok and info then
			local style = ID_STYLE_MAP[info]
			if style then
				return style
			end
		end
	end
	local name = ""
	local ok, n = pcall(js.getName, js)
	if ok then
		name = tostring(n or ""):lower() or ""
	end
	if name:find("dualsense") or name:find("dualshock") or name:find("playstation")
		or name:find("ps4") or name:find("ps5") or name:find("ps3") then
		return "playstation"
	end
	if name:find("nintendo") or name:find("switch") or name:find("joy%-con")
		or name:find("pro controller") then
		return "nintendo"
	end
	return "xbox"
end

function device.added(js)
	if not isGamepad(js) then
		return false
	end
	for _, j in ipairs(deviceList) do
		if j == js then
			return false
		end
	end
	deviceList[#deviceList + 1] = js
	if not activeJoystick then
		activeJoystick = js
	end
	return true
end

function device.removed(js)
	for i = #deviceList, 1, -1 do
		if deviceList[i] == js then
			table.remove(deviceList, i)
		end
	end
	if activeJoystick == js then
		activeJoystick = deviceList[1]
	end
end

function device.touch(js)
	if not js then
		return
	end
	if not isGamepad(js) then
		return
	end
	if activeJoystick ~= js then
		device.added(js)
	end
	activeJoystick = js
end

function device.active()
	return activeJoystick
end

function device.count()
	return #deviceList
end

function device.scan()
	if not (love.joystick and love.joystick.getJoysticks) then
		return
	end
	local ok, list = pcall(love.joystick.getJoysticks)
	if not ok then
		return
	end
	if type(list) ~= "table" then
		return
	end
	for _, js in ipairs(list) do
		device.added(js)
	end
end

function device.name()
	if not activeJoystick then
		return nil
	end
	local ok, n = pcall(activeJoystick.getName, activeJoystick)
	if ok and n then
		return n
	end
	return nil
end

function device.style()
	local s = device.styleSetting
	if s == "xbox" or s == "playstation" or s == "nintendo" then
		return s
	end
	return device.detectStyle(activeJoystick)
end

function device.vibrate(left, right, duration)
	if not device.vibration or not activeJoystick then
		return false
	end
	if activeJoystick.isVibrationSupported then
		local ok, supported = pcall(activeJoystick.isVibrationSupported, activeJoystick)
		if ok and not supported then
			return false
		end
	end
	return pcall(activeJoystick.setVibration, activeJoystick, left or 0, right or 0, duration or 0.1)
end

function device.stopVibration()
	for _, js in ipairs(deviceList) do
		pcall(js.setVibration, js) -- [?] bytecode passes no strength arguments
	end
end


--=============================================================================
-- cursor: virtual cursor with glide, warp echo detection and stick movement.
--=============================================================================

local cursor = {}
local cursorX = 320
local cursorY = 180
local glide = nil
local stillTime = 0
local lastWarpX = nil
local lastWarpY = nil
local warpEchoes = {}

local function virtualSize()
	local ui = rawget(_G, "ui")
	local virtual = ui and ui.virtual
	local w = virtual and virtual.W or 640
	local h = virtual and virtual.H or 360
	return w, h
end

local function screenScale()
	local s = rawget(_G, "screenScale") or 1
	local sx = rawget(_G, "screenScaleX") or s
	local sy = rawget(_G, "screenScaleY") or s
	return sx, sy
end

cursor.speed = 0.5

function cursor.toScreen(x, y)
	local sx, sy = screenScale()
	return x * sx + (rawget(_G, "screenOffsetX") or 0),
		y * sy + (rawget(_G, "screenOffsetY") or 0)
end

function cursor.toVirtual(x, y)
	local sx, sy = screenScale()
	return (x - (rawget(_G, "screenOffsetX") or 0)) / math.max(0.0001, sx),
		(y - (rawget(_G, "screenOffsetY") or 0)) / math.max(0.0001, sy)
end

cursor.stamp = 0

local function clampCursor()
	local vw, vh = virtualSize()
	if cursorX < 0 then
		cursorX = 0
	elseif vw - 2 < cursorX then
		cursorX = vw - 2
	end
	if cursorY < 0 then
		cursorY = 0
	elseif vh - 1 < cursorY then
		cursorY = vh - 1
	end
	cursor.stamp = cursor.stamp + 1
end

function cursor.get()
	return cursorX, cursorY
end

function cursor.screen()
	local sx, sy = cursor.toScreen(cursorX, cursorY)
	return math.floor(sx + 0.5), math.floor(sy + 0.5)
end

function cursor.syncFrom(sx, sy)
	cursorX, cursorY = cursor.toVirtual(sx, sy)
	clampCursor()
	glide = nil
end

function cursor.warp(fn)
	if not fn then
		return
	end
	if love.window and love.window.hasFocus and not love.window.hasFocus() then
		return
	end
	local sx, sy = cursor.screen()
	if sx == lastWarpX and sy == lastWarpY then
		return
	end
	lastWarpX, lastWarpY = sx, sy
	warpEchoes[#warpEchoes + 1] = { sx, sy, love.timer.getTime() }
	if #warpEchoes > 16 then
		table.remove(warpEchoes, 1)
	end
	pcall(fn, sx, sy)
end

function cursor.isWarpEcho(x, y)
	local now = love.timer.getTime()
	for i = #warpEchoes, 1, -1 do
		local e = warpEchoes[i]
		if now - e[3] > 0.5 then
			break
		end
		if math.abs(x - e[1]) <= 2 and math.abs(y - e[2]) <= 2 then
			return true
		end
	end
	return false
end

function cursor.set(x, y)
	cursorX, cursorY = x, y
	clampCursor()
	glide = nil
end

function cursor.glideTo(tx, ty, dur)
	local vw, vh = virtualSize()
	tx = math.max(0, math.min(vw - 2, tx))
	ty = math.max(0, math.min(vh - 1, ty))
	glide = { t = 0, fx = cursorX, fy = cursorY, tx = tx, ty = ty, dur = dur or 0.085 }
end

function cursor.isGliding()
	return glide ~= nil
end

function cursor.finishGlide()
	if glide then
		cursorX, cursorY = glide.tx, glide.ty
		glide = nil
		clampCursor()
	end
end

function cursor.follow(x, y)
	if glide then
		glide.ty = y
		glide.tx = x
	else
		cursorX, cursorY = x, y
		clampCursor()
	end
end

function cursor.glideTarget()
	if glide then
		return glide.tx, glide.ty
	end
	return cursorX, cursorY
end

function cursor.speedMultiplier()
	local s = tonumber(cursor.speed) or 0.5
	if s < 0 then
		s = 0
	elseif s > 1 then
		s = 1
	end
	return s * 1.2 + 0.55
end

function cursor.update(dt, dx, dy, boost)
	local moved = false
	local dist = math.sqrt(dx * dx + dy * dy)
	if glide then
		if dist > 0.45 then
			glide = nil
		else
			glide.t = glide.t + dt
			local k = math.min(1, glide.t / math.max(0.001, glide.dur))
			local e = 1 - (1 - k) * (1 - k) * (1 - k)
			cursorX = glide.fx + (glide.tx - glide.fx) * e
			cursorY = glide.fy + (glide.ty - glide.fy) * e
			if k >= 1 then
				glide = nil
			end
			moved = true
		end
	end
	if not glide and dist > 0.2 then
		local ratio = math.min(1, (dist - 0.2) / (1 - 0.2))
		local curve = ratio * ratio * (ratio * 0.65 + 0.35)
		if ratio > 0.92 then
			stillTime = stillTime + dt
		else
			stillTime = 0
		end
		local ramp = 1 + math.min(0.55, math.max(0, stillTime - 0.25) * 1.1)
		local boostFactor = 1
		if curve < 0.7 then
			boostFactor = boost or 1
		end
		local step = cursor.speedMultiplier() * 400 * curve * ramp * boostFactor
		cursorX = cursorX + (dx / dist) * step * dt
		cursorY = cursorY + (dy / dist) * step * dt
		moved = true
	else
		if dist <= 0.2 then
			stillTime = 0
		end
	end
	if moved then
		clampCursor()
	end
	return moved
end


--=============================================================================
-- marks: per-frame registry of interactive screen regions.
--=============================================================================

local marks = {}
local marksCurrent = {}
local marksPrevious = {}

function marks.beginFrame()
	marksPrevious = marksCurrent
	marksCurrent = {}
end

function marks.add(group, id, x, y, w, h, extra)
	if not x or not y or not w or not h then
		return
	end
	if w <= 0 or h <= 0 then
		return
	end
	local entry = { group = group, id = id, x = x, y = y, w = w, h = h }
	if extra then
		for k, v in pairs(extra) do
			entry[k] = v
		end
	end
	marksCurrent[#marksCurrent + 1] = entry
end

function marks.list()
	if #marksCurrent == 0 then
		return marksPrevious
	end
	return marksCurrent
end

function marks.group(name, out)
	out = out or {}
	for _, m in ipairs(marks.list()) do
		if m.group == name then
			out[#out + 1] = m
		end
	end
	return out
end

function marks.find(id)
	for _, m in ipairs(marks.list()) do
		if m.id == id then
			return m
		end
	end
	return nil
end

--=============================================================================
-- capture: timed key/button rebinding capture state.
--=============================================================================

local capture = { active = nil }
local CAPTURE_DURATION = 5

function capture.start(action, deviceName)
	capture.active = {
		armed = false,
		waitRelease = true,
		t = 0,
		action = action,
		device = deviceName,
	}
end

function capture.cancel()
	capture.active = nil
end

function capture.remaining()
	if not capture.active then
		return 0
	end
	return math.max(0, CAPTURE_DURATION - capture.active.t)
end

function capture.update(dt, anyDown)
	local active = capture.active
	if not active then
		return
	end
	active.t = active.t + dt
	if active.waitRelease then
		if not anyDown and active.t >= 0.08 then
			active.waitRelease = false
		end
	end
	if active.t >= 0.18 and not active.waitRelease then
		active.armed = true
	end
	if active.t >= CAPTURE_DURATION then
		capture.active = nil
	end
end


--=============================================================================
-- M: the unified controller facade (mode, hints, actions, event handlers).
--=============================================================================

local M = {}
M.bindings = bindings
M.glyphs = glyphs
M.device = device
M.cursor = cursor
M.marks = marks
M.capture = capture
M.ACTIONS = bindings.ACTIONS
M.mode = "mouse"
M.hintAlpha = 0
M.keyHints = false
M.keyHintAlpha = 0
M.rightClickPin = true
M.dirty = false

function M.macTrackpad()
	if jit and jit.os == "OSX" then
		return true
	end
	if love and love.system and love.system.getOS then
		return love.system.getOS() == "OS X"
	end
	return false
end

function M.macControlClick()
	if not (jit and jit.os == "OSX") then
		return false
	end
	local ok, ffi = pcall(require, "ffi")
	if not ok or not ffi then
		return false
	end
	pcall(ffi.cdef, "int SDL_SetHint(const char *name, const char *value);")
	local ok2, res = pcall(function()
		return ffi.C.SDL_SetHint("SDL_MAC_CTRL_CLICK_EMULATE_RIGHT_CLICK", "1")
	end)
	return ok2 and res ~= 0
end

local state = {
	lastPadInputT = -1,
	dirtyT = 0,
	scrollT = 0,
	repeatT = 0,
	mouseTravel = 0,
	down = {},
	virtualDown = {},
	pressedAction = {},
	ctxCursor = {},
}
local mouseOverride = {}

local function now()
	if love.timer and love.timer.getTime then
		return love.timer.getTime() or 0
	end
	return 0
end

local function globalGet(name)
	return rawget(_G, name)
end

local function languageModule()
	return package.loaded["src.data.language"] or require("src.data.language")
end

function M.text(key)
	local lang = globalGet("currentGameLang") or "ko"
	local ui = globalGet("ui")
	if ui and ui.menuSettings and ui.menuSettings.language then
		lang = ui.menuSettings.language
	end
	local langMod = languageModule()
	return langMod.getText(key, lang)
end

local function playClickSound()
	local fn = globalGet("playButtonClickSound")
	if fn then
		pcall(fn)
	end
end

local function playHoverSound()
	local fn = globalGet("playButtonHoverSound")
	if fn then
		pcall(fn)
	end
end

function M.isPad()
	return M.mode == "pad"
end

function M.muteHover()
	if M.mode ~= "pad" then
		return false
	end
	if state.pendingFocus then
		return true
	end
	local untilT = state.swallowHoverUntil
	if not untilT then
		return false
	end
	state.swallowHoverUntil = nil
	return now() < untilT
end

function M.padStyle()
	return device.style()
end

function M.actionGlyphImage(action)
	local button = bindings.padButton(action)
	if not button then
		return nil
	end
	return glyphs.image(device.style(), button)
end

local function resolveRowItem(item)
	if type(item) == "string" and item:sub(1, 1) == "@" then
		return bindings.padButton(item:sub(2))
	end
	return item
end

function M.glyphRowSize(items)
	local style = device.style()
	local totalW, maxH = 0, 0
	for i, item in ipairs(items or {}) do
		local w, h = glyphs.size(style, resolveRowItem(item))
		totalW = totalW + w + (i > 1 and 1 or 0)
		if h > maxH then
			maxH = h
		end
	end
	return totalW, maxH
end

function M.drawGlyphRow(items, x, y, alpha)
	local style = device.style()
	local cx = x
	for i, item in ipairs(items or {}) do
		if i > 1 then
			cx = cx + 1
		end
		local w = glyphs.draw(style, resolveRowItem(item), cx, y, alpha or 1)
		cx = cx + w
	end
	return cx - x
end

local function installMouseOverride()
	if mouseOverride.installed or not love.mouse then
		return
	end
	mouseOverride.installed = true
	mouseOverride.getPosition = love.mouse.getPosition
	mouseOverride.getX = love.mouse.getX
	mouseOverride.getY = love.mouse.getY
	mouseOverride.setPosition = love.mouse.setPosition
	mouseOverride.isDown = love.mouse.isDown
	local parked = -100000
	love.mouse.getPosition = function()
		if M.mode ~= "pad" then
			return mouseOverride.getPosition()
		end
		if state.parked then
			return parked, parked
		end
		return cursor.screen()
	end
	love.mouse.getX = function()
		if M.mode ~= "pad" then
			return mouseOverride.getX()
		end
		if state.parked then
			return parked
		end
		return (cursor.screen())
	end
	love.mouse.getY = function()
		if M.mode ~= "pad" then
			return mouseOverride.getY()
		end
		if state.parked then
			return parked
		end
		local _, sy = cursor.screen()
		return sy
	end
	love.mouse.setPosition = function(x, y)
		cursor.syncFrom(x, y)
		return mouseOverride.setPosition(x, y)
	end
	love.mouse.isDown = function(...)
		for i = 1, select("#", ...) do
			if state.virtualDown[select(i, ...)] then
				return true
			end
		end
		return mouseOverride.isDown(...)
	end
end

function M.realMousePosition()
	if mouseOverride.getPosition then
		return mouseOverride.getPosition()
	end
	return love.mouse.getPosition()
end


function M.setMode(mode)
	if M.mode == mode then
		return
	end
	if mode == "pad" then
		local rx, ry = M.realMousePosition()
		cursor.syncFrom(rx, ry)
		state.realX = rx
		state.realY = ry
		state.mouseTravel = 0
		state.padWoke = true
		state.settingsFocus = nil
	else
		state.parked = false
		for k in pairs(state.virtualDown) do
			state.virtualDown[k] = nil
		end
	end
	M.mode = mode
end

function M.serialize()
	local pad, keys = bindings.serialize()
	local out = {}
	out.pad = pad
	out.keys = keys
	out.vibration = device.vibration ~= false
	out.cursorSpeed = cursor.speed
	out.glyphs = device.styleSetting
	out.keyHints = M.keyHints == true
	out.rightClickPin = M.rightClickPin ~= false
	return out
end

function M.load(data)
	M.resetToDefaults()
	if type(data) ~= "table" then
		return
	end
	bindings.load(data.pad, data.keys)
	device.vibration = data.vibration ~= false
	local speed = tonumber(data.cursorSpeed)
	if speed and speed == speed then
		cursor.speed = math.max(0, math.min(1, speed))
	end
	local g = data.glyphs
	if g == "auto" or g == "xbox" or g == "playstation" or g == "nintendo" then
		device.styleSetting = g
	end
	M.keyHints = data.keyHints == true
	M.rightClickPin = data.rightClickPin ~= false
end

function M.resetToDefaults()
	bindings.reset()
	device.vibration = true
	cursor.speed = 0.5
	device.styleSetting = "auto"
	M.keyHints = false
	M.rightClickPin = true
end

function M.markDirty()
	M.dirty = true
	state.dirtyT = 0
end

local RUMBLE = {
	spin = { 0.16, 0.08, 0.07 },
	win = { 0.22, 0.32, 0.14 },
	jackpot = { 0.5, 0.6, 0.32 },
	damage = { 0.45, 0.28, 0.2 },
	victory = { 0.3, 0.42, 0.42 },
	defeat = { 0.65, 0.5, 0.55 },
	drop = { 0.1, 0, 0.05 },
	absorb = { 0.28, 0.3, 0.16 },
	nudge = { 0.12, 0.12, 0.06 },
	deny = { 0.1, 0.16, 0.07 },
	test = { 0.35, 0.35, 0.2 },
}

function M.rumble(name)
	if M.mode ~= "pad" then
		return false
	end
	local spec = RUMBLE[name]
	if not spec then
		return false
	end
	return device.vibrate(spec[1], spec[2], spec[3])
end

local watchState = {}

local function watchRumble()
	local slot = globalGet("slot")
	local bf = globalGet("battlefield")
	local drag = globalGet("drag")
	local spinning = false
	if slot and slot.spin and slot.spin.active == true then
		spinning = true
	end
	local winning = false
	if slot and slot.result and slot.result.winSeq and slot.result.winSeq.active == true then
		winning = true
	end
	local nudging = false
	for _, reel in ipairs(slot and slot.reels or {}) do
		if reel and reel.nudge and reel.nudge.active then
			nudging = true
		end
	end
	local dragging = false
	if drag and drag.active == true then
		dragging = true
	end
	local hp = nil
	if bf then
		hp = tonumber(bf.baseHP) or nil
	end
	local over = false
	if bf and bf.gameOver == true then
		over = true
	end
	local denyT = nil
	local ui = globalGet("ui")
	if ui and ui._shopFundsDeny then
		denyT = ui._shopFundsDeny.t0 or nil
	end
	if watchState.init and M.mode == "pad" then
		if denyT and denyT ~= watchState.denyT then
			M.rumble("deny")
		end
		if spinning and not watchState.spinning then
			M.rumble("spin")
		end
		if winning and not watchState.winning then
			M.rumble("win")
		end
		if nudging and not watchState.nudging then
			M.rumble("nudge")
		end
		if watchState.dragging and not dragging then
			M.rumble("drop")
		end
		if hp and watchState.hp and hp < watchState.hp and bf == watchState.bf then
			M.rumble("damage")
		end
		if over and not watchState.over and bf == watchState.bf then
			M.rumble(bf.gameClear and "victory" or "defeat")
		end
	end
	watchState.init = true
	watchState.dragging = dragging
	watchState.nudging = nudging
	watchState.winning = winning
	watchState.spinning = spinning
	watchState.bf = bf
	watchState.over = over
	watchState.hp = hp
	watchState.denyT = denyT
end

local function withSynth(fn, ...)
	state.synth = (state.synth or 0) + 1
	local ok, err = pcall(fn, ...)
	state.synth = state.synth - 1
	if not ok then
		error(err, 0)
	end
end

function M.isSynthesizing()
	return (state.synth or 0) > 0
end

state.frame = 0
state.mouseQueue = {}


local function synthPress(button)
	cursor.finishGlide()
	cursor.warp(mouseOverride.setPosition)
	local sx, sy = cursor.screen()
	state.virtualDown[button] = true
	if love.mousepressed then
		withSynth(love.mousepressed, sx, sy, button, false, 1)
	end
end

local function synthRelease(button)
	if not state.virtualDown[button] then
		return
	end
	local sx, sy = cursor.screen()
	state.virtualDown[button] = nil
	if love.mousereleased then
		withSynth(love.mousereleased, sx, sy, button, false, 1)
	end
end

local function queueMouse(kind, button)
	state.mouseQueue[#state.mouseQueue + 1] = {
		kind = kind,
		button = button,
		frame = state.frame,
	}
end

local function pressButton(button)
	if cursor.isGliding() or cursor.stamp ~= state.seenStamp then
		cursor.finishGlide()
		cursor.warp(mouseOverride.setPosition)
		queueMouse("press", button)
	elseif #state.mouseQueue == 0 then
		synthPress(button)
	else
		queueMouse("press", button)
	end
end

local function releaseButton(button)
	if #state.mouseQueue == 0 then
		synthRelease(button)
	else
		queueMouse("release", button)
	end
end

local function flushMouseQueue()
	while #state.mouseQueue > 0 do
		local entry = state.mouseQueue[1]
		if state.frame < entry.frame + 2 then
			return
		end
		table.remove(state.mouseQueue, 1)
		if entry.kind == "press" then
			synthPress(entry.button)
		else
			synthRelease(entry.button)
		end
	end
end

function M.clickAt(x, y)
	local sx, sy = cursor.toScreen(x, y)
	sx = math.floor(sx + 0.5)
	sy = math.floor(sy + 0.5)
	local tooltip = globalGet("tooltip")
	if tooltip then
		tooltip.candidate = nil
	end
	if love.mousepressed then
		withSynth(love.mousepressed, sx, sy, 1, false, 1)
	end
	if love.mousereleased then
		withSynth(love.mousereleased, sx, sy, 1, false, 1)
	end
end


--=============================================================================
-- bridge: maps high-level UI contexts to focusable targets for pad/keyboard
-- navigation.
--=============================================================================

local function markCenter(m)
	return m.x + m.w * 0.5, m.y + m.h * 0.5
end

local function markContains(m, px, py)
	return m and px >= m.x and px <= m.x + m.w and py >= m.y and py <= m.y + m.h
end

local bridge = {}
M.bridge = bridge

local function mainMenuModule()
	return package.loaded["src.ui.mainmenu"]
end

local function upgradeModule()
	return package.loaded["src.ui.upgrade"]
end

function bridge.settingsState()
	local ui = globalGet("ui")
	if not ui then
		return nil
	end
	if globalGet("phase") == "menu" then
		local st = ui.menuSettingsOverlayState
		if st and st.open == true then
			return st, "menu"
		end
		return nil
	end
	local st = ui.pauseOverlayState
	if st and st.active == true and st.settingsMode == true then
		return st, "pause"
	end
	return nil
end

function bridge.detect()
	local ui = globalGet("ui")
	local phase = globalGet("phase")
	local splash = globalGet("StartupSplash")
	if splash and splash.isActive and splash.isActive() then
		return "splash"
	end
	if not ui then
		return "none"
	end
	if phase == "menu" then
		local mm = mainMenuModule()
		if mm and mm.exitConfirm and mm.exitConfirm.active then
			return "confirm"
		end
		if bridge.settingsState() then
			return "settings"
		end
		local ranking = package.loaded["src.ui.ranking"]
		if ranking and ranking.isOpen and ranking.isOpen() then
			return "ranking"
		end
		local ach = package.loaded["src.ui.achievements"]
		if ach and ach.isOpen and ach.isOpen() then
			return "achievements"
		end
		if mm and mm.isCollectionOpen and mm.isCollectionOpen() then
			return "collection"
		end
		if mm and mm.stageSelect and mm.stageSelect.active then
			return "stage"
		end
		if mm and mm.isModeSelectOpen and mm.isModeSelectOpen() then
			return "mode"
		end
		return "menu"
	elseif phase == "upgrade" then
		return "upgrade"
	end
	local mm = mainMenuModule()
	if mm and mm.isCollectionOpen and mm.isCollectionOpen() then
		return "collection"
	end
	if ui._restartConfirm and ui._restartConfirm.active then
		return "confirm"
	end
	if bridge.settingsState() then
		return "settings"
	end
	if ui.pauseOverlayState and ui.pauseOverlayState.active then
		return "pause"
	end
	local bf = globalGet("battlefield")
	local ranking = package.loaded["src.ui.ranking"]
	if ranking and ranking.isOpen and ranking.isOpen() then
		return "ranking"
	end
	if bf and bf.gameOver then
		return "gameover"
	end
	local tut = globalGet("Tutorial")
	if tut and tut.isActive and tut.isActive() then
		return "tutorial"
	end
	if ui._coreSelect and ui._coreSelect.active then
		return "core"
	end
	if bf and (bf.classSelect or bf.awakeningModal or (bf.imprintModal and bf.imprintModal.active)) then
		return "modal"
	end
	return "game"
end

local function addTarget(out, rect, id, extra)
	if not rect then
		return
	end
	if not rect.x or not rect.y or not rect.w or not rect.h then
		return
	end
	if rect.w <= 0 or rect.h <= 0 then
		return
	end
	local entry = {}
	entry.x = rect.x
	entry.y = rect.y
	entry.w = rect.w
	entry.h = rect.h
	entry.id = id
	if extra then
		for k, v in pairs(extra) do
			entry[k] = v
		end
	end
	out[#out + 1] = entry
end

local function collectGroup(out, group)
	for _, m in ipairs(marks.list()) do
		if m.group == group and not m.noFocus then
			out[#out + 1] = m
		end
	end
end

local function collectStageTargets(out)
	local mm = mainMenuModule()
	local ss = mm and mm.stageSelect
	if not ss then
		return
	end
	if ss.machineActive then
		local flow = require("src.ui.flow")
		flow.machine_select.padTargets(function(item)
			out[#out + 1] = item
		end)
	elseif ss.diffActive then
		for i, rect in ipairs(ss.diffRects or {}) do
			if not rect.hidden then
				addTarget(out, rect, "diff" .. i, { order = i })
			end
		end
		if mm.getRunSave and mm.getRunSave(ss.selectedStage) then
			addTarget(out, ss.saveSlotRect, "save", { order = 0 })
		end
	else
		for i, rect in ipairs(ss.stageRects or {}) do
			addTarget(out, rect, "stage" .. i, { order = i })
		end
	end
	if ss.back then
		addTarget(out, ss.back.rect, "back")
	end
end

function bridge.settingsRows()
	local view = globalGet("__slotPadSettingsView")
	if view then
		view = globalGet("__slotPadSettingsView")()
	end
	if not view then
		return nil
	end
	local rows = {}
	local rowH = view.rowH or 26
	for i, item in ipairs(view.items or {}) do
		local y = view.cy + (i - 1) * rowH - (view.scrollY or 0)
		local fx = view.cx + view.cw * 0.5
		local fy = y + rowH * 0.5
		local anchor = globalGet("__slotSettingsRowAnchor")
		if anchor then
			local ax, ay = anchor(item, view.cx, view.cw, y, view.hasScrollbar, view.items)
			if ax then
				fx = ax
				fy = ay
			end
		end
		rows[i] = {
			item = item,
			index = i,
			x = view.cx,
			y = y,
			w = view.cw,
			h = rowH,
			fx = fx,
			fy = fy,
		}
	end
	view.rows = rows
	return view
end


function bridge.targets(ctx)
	local out = {}
	local ui = globalGet("ui")
	if ctx == "menu" then
		local mm = mainMenuModule()
		if mm then
			for i, b in ipairs(mm.buttons or {}) do
				addTarget(out, b.rect, "menu" .. i, { order = i })
			end
			addTarget(out, mm.upgradeRect, "upgrade", { order = 10 })
			addTarget(out, mm.collectionRect, "collection", { order = 11 })
			addTarget(out, mm.achievementRect, "achievement", { order = 12 })
			addTarget(out, mm.discordRect, "discord", { order = 13 })
		end
	elseif ctx == "stage" then
		collectStageTargets(out)
		collectGroup(out, "stage")
	elseif ctx == "mode" then
		local mm = mainMenuModule()
		if mm and mm.modePadTargets then
			mm.modePadTargets(function(item)
				out[#out + 1] = item
			end)
		end
	elseif ctx == "collection" then
		collectGroup(out, "collection")
	elseif ctx == "confirm" then
		local mm = mainMenuModule()
		local c = nil
		if globalGet("phase") == "menu" and mm then
			c = mm.exitConfirm
		end
		if not c then
			c = ui and ui._restartConfirm
		end
		if c then
			addTarget(out, c.rectYes, "yes", { order = 1 })
			addTarget(out, c.rectNo, "no", { order = 2, default = true })
		end
	elseif ctx == "pause" then
		collectGroup(out, "pause")
	elseif ctx == "gameover" then
		local gb = ui and ui.gameOverButtons
		if gb then
			addTarget(out, gb.replay, "replay", { order = 1 })
			addTarget(out, gb.upgrade, "upgrade", { order = 2 })
			addTarget(out, gb.main, "main", { order = 3 })
			addTarget(out, gb.rank, "rank", { order = 4 })
			addTarget(out, gb.rankLine, "rankLine", { order = 5 })
		end
		local extra = globalGet("__slotPadResultTargets")
		if extra then
			extra(out)
		end
	elseif ctx == "ranking" then
		collectGroup(out, "ranking")
	elseif ctx == "achievements" then
		collectGroup(out, "achievements")
	elseif ctx == "tutorial" then
		local tut = globalGet("Tutorial")
		if tut and tut.padTargets then
			for _, t in ipairs(tut.padTargets()) do
				out[#out + 1] = t
			end
		end
	elseif ctx == "modal" or ctx == "core" then
		collectGroup(out, "modal")
		local extra = globalGet("__slotPadModalTargets")
		if extra then
			extra(out)
		end
	elseif ctx == "upgrade" then
		local up = upgradeModule()
		if up and up.getPadTargets then
			local vw = ui and ui.virtual and ui.virtual.W or 640
			local vh = ui and ui.virtual and ui.virtual.H or 360
			local best, bestDist = nil, math.huge
			for _, t in ipairs(up.getPadTargets() or {}) do
				out[#out + 1] = t
				if t.id ~= "back" and t.id ~= "sandbox_unlock_all" then
					local dx = (t.x + t.w * 0.5) - vw * 0.5
					local dy = (t.y + t.h * 0.5) - vh * 0.5
					local d = dx ^ 2 + dy ^ 2
					if d < bestDist then
						bestDist = d
						best = t
					end
				end
			end
			if best then
				best.default = true
			end
		end
	elseif ctx == "game" then
		if not (ui and ui._stoneActivated and ui._stoneActivated.active) then
			collectGroup(out, "hud")
		end
		local extra = globalGet("__slotPadGameTargets")
		if extra then
			extra(out)
		end
	end
	return out
end

local function targetPoint(t)
	if t.fx and t.fy then
		return t.fx, t.fy
	end
	return markCenter(t)
end

function bridge.pick(list, x, y, dirX, dirY, exclude)
	local best = nil
	local bestScore = math.huge
	local ui = globalGet("ui")
	local vw = ui and ui.virtual and ui.virtual.W or 640
	local vh = ui and ui.virtual and ui.virtual.H or 360
	for _, t in ipairs(list) do
		local tx, ty = targetPoint(t)
		if t ~= exclude and tx >= 0 and ty >= 0 and tx < vw and ty < vh then
			local clampX = math.max(t.x, math.min(x, t.x + t.w))
			local clampY = math.max(t.y, math.min(y, t.y + t.h))
			local cx = tx - x
			local cy = ty - y
			local centerDot = cx * dirX + cy * dirY
			if centerDot > 3 then
				local edgeDot = (clampX - x) * dirX + (clampY - y) * dirY
				local along = math.max(edgeDot, centerDot * 0.35)
				local perp = math.abs(cx * dirY - cy * dirX)
				local inside
				if dirX == 0 then
					inside = t.x <= x and x <= t.x + t.w
				else
					inside = t.y <= y and y <= t.y + t.h
				end
				local score = along + perp * (inside and 0.6 or 2)
				if centerDot * 3 < perp then
					score = score + 1000
				end
				if score < bestScore then
					bestScore = score
					best = t
				end
			end
		end
	end
	return best
end


function bridge.at(list, x, y)
	for i = #list, 1, -1 do
		local t = list[i]
		if markContains(t, x, y) then
			return t
		end
	end
	return nil
end

function bridge.defaultTarget(list)
	local best = nil
	for _, t in ipairs(list) do
		if t.default then
			return t
		end
		if not best or (t.order or 99) < (best.order or 99) then
			best = t
		end
	end
	return best
end

local function parkCursor(hold)
	if M.mode ~= "pad" then
		return
	end
	state.parked = true
	state.parkHoldUntil = math.max(state.parkHoldUntil or 0, now() + (hold or 1.2))
end

-- Spiral of probe offsets around a focus point, nearest first.
local focusOffsets = {}
for dy = -16, 16, 2 do
	for dx = -14, 14, 2 do
		focusOffsets[#focusOffsets + 1] = { dx, dy, dx * dx + dy * dy }
	end
end
table.sort(focusOffsets, function(a, b)
	return a[3] < b[3]
end)

local function probeSameUnit(unit, x, y)
	local tooltip = globalGet("tooltip")
	local bf = globalGet("battlefield")
	if not tooltip or not tooltip.probeUnit or not bf then
		return nil
	end
	local res = tooltip:probeUnit(bf, x, y)
	if res == nil then
		return false
	end
	return res.ref == unit
end

-- Find a point near the target's focus point that probes the same unit with
-- some margin (all four neighbours 3px away probe it too).
local function stableFocusPoint(target)
	local fx, fy = targetPoint(target)
	if probeSameUnit(target.id, fx, fy) ~= nil then
		return fx, fy
	end
	local best = nil
	for _, off in ipairs(focusOffsets) do
		local nx = fx + off[1]
		local ny = fy + off[2]
		if probeSameUnit(target.id, nx, ny) then
			if not best then
				best = { nx, ny }
			end
			if probeSameUnit(target.id, nx - 3, ny) and probeSameUnit(target.id, nx + 3, ny)
				and probeSameUnit(target.id, nx, ny - 3) and probeSameUnit(target.id, nx, ny + 3) then
				return nx, ny
			end
		end
	end
	if best then
		return best[1], best[2]
	end
	return fx, fy
end

local function focusTarget(target, ctx) -- [?] second parameter unused in the bytecode
	if not target then
		return false
	end
	state.parkHoldUntil = nil
	local fx, fy = targetPoint(target)
	state.focusUnit = nil
	if target.group == "unit" then
		fx, fy = stableFocusPoint(target)
		local cx, cy = targetPoint(target)
		state.focusUnit = target.id
		state.focusUnitOffset = { fx - cx, fy - cy }
	end
	state.focusAnchor = { fx, fy }
	cursor.set(fx, fy)
	state.parked = false
	state.focusId = target.id
	return true
end

-- Contexts whose focus target is re-applied when it moves or reappears.
local stickyContexts = {
	core = true,
	pause = true,
	tutorial = true,
	collection = true,
	settings = true,
	gameover = true,
	stage = true,
	menu = true,
	confirm = true,
	mode = true,
}

local modalContexts = { modal = true, upgrade = true }
local listContexts = { achievements = true, ranking = true }

local function refocus(ctx)
	if not state.focusId then
		return
	end
	if ctx == "settings" then
		return
	end
	if not stickyContexts[ctx] then
		return
	end
	for _, t in ipairs(bridge.targets(ctx)) do
		if t.id == state.focusId then
			local fx, fy = targetPoint(t)
			local anchor = state.focusAnchor
			if not anchor then
				anchor = { fx, fy }
				state.focusAnchor = anchor
			end
			local dist = math.abs(fx - anchor[1]) + math.abs(fy - anchor[2])
			if dist > 20 then
				parkCursor(0.25)
			end
			local gx, gy = cursor.glideTarget()
			if math.abs(fx - gx) + math.abs(fy - gy) > 0.75 then
				cursor.set(fx, fy)
			end
			return
		end
	end
	if M.mode == "pad" then
		parkCursor(0.25)
	end
end


local function followFocusUnit(ctx)
	local unitId = state.focusUnit
	if not unitId then
		return
	end
	if ctx ~= "game" or state.alive == false or state.dying then
		state.focusUnit = nil
		return
	end
	local drag = globalGet("drag")
	if drag and drag.active then
		return
	end
	local found = nil
	for _, t in ipairs(bridge.targets("game")) do
		if t.id == unitId then
			found = t
			break
		end
	end
	if not found then
		state.focusUnit = nil
		return
	end
	local fx, fy = targetPoint(found)
	local off = state.focusUnitOffset or { 0, 0 }
	local px = fx + off[1]
	local py = fy + off[2]
	local gx, gy = cursor.get()
	if math.abs(px - gx) + math.abs(py - gy) > 0.5 then
		cursor.set(px, py)
	end
	if probeSameUnit(unitId, px, py) == false then
		local nx, ny = stableFocusPoint(found)
		state.focusUnitOffset = { nx - fx, ny - fy }
		cursor.set(nx, ny)
	end
end

local function settingsFocusIndex(view)
	if M.mode == "pad" and state.settingsFocus then
		for _, row in ipairs(view.rows) do
			if row.item.key == state.settingsFocus then
				return row.index
			end
		end
	end
	local gx, gy = cursor.glideTarget()
	for _, row in ipairs(view.rows) do
		if row.y <= gy and gy < row.y + row.h and row.x - 24 <= gx and gx <= row.x + row.w + 24 then
			return row.index
		end
	end
	return nil
end

local function scrollSettingsTo(view, index)
	local st = view.st
	if not st then
		return 0
	end
	local rowH = view.rowH or 26
	local top = (index - 1) * rowH
	local scrollY = st.settingsScrollY or 0
	local scrollMax = st.settingsScrollMax or 0
	local target = scrollY
	if top < scrollY then
		target = top
	elseif top + rowH > scrollY + view.ch then
		target = top + rowH - view.ch
	end
	local newY = math.max(0, math.min(scrollMax, target))
	st.settingsScrollY = newY
	require("src.ui.widgets").smooth_scroll.stop(st, "settingsScrollY")
	return newY - scrollY
end

local function focusSettingsRow(view, index)
	local row = view.rows[index]
	if not row then
		return false
	end
	local delta = scrollSettingsTo(view, index)
	state.settingsFocus = row.item.key
	cursor.set(row.fx, row.fy - delta)
	return true
end

local function settingsDropdownOpen(view)
	local st = view and view.st
	if not st then
		return st
	end
	return st.langDropdownOpen == true
end

local function ensureSettingsFocus()
	if not state.settingsFocus or capture.active then
		return
	end
	local view = bridge.settingsRows()
	if not view then
		return
	end
	if #view.rows == 0 then
		return
	end
	if settingsDropdownOpen(view) then
		return
	end
	local idx = settingsFocusIndex(view)
	if not idx then
		return
	end
	local top = view.cy
	local bottom = view.cy + view.ch
	local row = view.rows[idx]
	local centerY = row.y + row.h * 0.5
	if centerY < top or centerY >= bottom then
		local best, bestDist = nil, math.huge
		for _, r in ipairs(view.rows) do
			local cy2 = r.y + r.h * 0.5
			if top <= cy2 and cy2 <= bottom then
				local d = math.abs(r.index - idx)
				if d < bestDist then
					bestDist = d
					best = r
				end
			end
		end
		if not best then
			return
		end
		row = best
		state.settingsFocus = row.item.key
	end
	local gx, gy = cursor.glideTarget()
	if math.abs(row.fx - gx) + math.abs(row.fy - gy) > 0.5 then
		cursor.set(row.fx, row.fy)
	end
end


local function dropdownGeometry(view, row)
	local rowH = view.rowH or 26
	local n = #(row.item.options or {})
	local geo = globalGet("__slotSettingsDropdownGeometry")
	if geo then
		local w = view.cw
		if view.hasScrollbar then
			w = math.max(1, view.cw - 20)
		end
		local res = geo(view.cx, w, row.y, n, view.st)
		return res.listTop, res.optH, res.first, res.visible
	end
	return row.y + 4 + (rowH - 8), rowH, 0, n
end

local function focusDropdownOption(view, row, index, _unused) -- [?] fourth parameter unused in the bytecode
	local listTop, optH, first, visible = dropdownGeometry(view, row)
	local scroll = first
	if index < first + 1 then
		scroll = index - 1
	elseif index > first + visible then
		scroll = index - visible
	end
	if view.st then
		view.st.langDropdownScroll = scroll
	end
	local top2, optH2, first2 = dropdownGeometry(view, row)
	cursor.set(row.fx, top2 + (index - first2 - 0.5) * optH2)
end

local function adjustItem(item, dir)
	if not item then
		return false
	end
	if item.disabled then
		return false
	end
	if item.kind == "radio" and item.options and item.set then
		local cur = item.get and item.get()
		local idx = 1
		for i, opt in ipairs(item.options) do
			if opt.value == cur then
				idx = i
			end
		end
		idx = (idx - 1 + dir) % #item.options + 1
		item.set(item.options[idx].value)
		playClickSound()
		return true
	end
	if item.kind == "dropdown" and item.options and item.set then
		local cur = item.get and item.get()
		local idx = 1
		for i, opt in ipairs(item.options) do
			if opt.value == cur then
				idx = i
			end
		end
		idx = (idx - 1 + dir) % #item.options + 1
		item.set(item.options[idx].value)
		playClickSound()
		return true
	end
	if item.kind == "slider" and item.set and item.get then
		local cur = tonumber(item.get()) or 0
		local step = item.padStep or 0.05
		local lo = item.min or 0
		local hi = item.max or 1
		local value = math.max(lo, math.min(hi, cur + dir * step))
		value = math.floor(value / step + 0.5) * step
		item.set(value)
		if item.onPadAdjust then
			item.onPadAdjust(value)
		end
		playHoverSound()
		return true
	end
	if item.kind == "checkbox" and item.set then
		local cur = item.get and (item.get() == true)
		if (dir > 0) ~= cur then
			item.set(not cur)
			playClickSound()
		end
		return true
	end
	return false
end

local function settingsNavigate(dir)
	local view = bridge.settingsRows()
	if not view or #view.rows == 0 then
		return false
	end
	if settingsDropdownOpen(view) then
		local ddRow = nil
		for _, row in ipairs(view.rows) do
			if row.item.kind == "dropdown" then
				ddRow = row
			end
		end
		if not ddRow then
			return true
		end
		local options = ddRow.item.options or {}
		local gx, gy = cursor.glideTarget()
		local listTop, optH, first, visible = dropdownGeometry(view, ddRow)
		local idx = math.floor((gy - listTop) / optH) + 1
		local sel = 0
		if idx >= 1 and idx <= visible then
			sel = first + idx
		end
		if dir == "down" then
			sel = math.min(#options, sel + 1)
		elseif dir == "up" then
			sel = math.max(1, sel - 1)
		else
			return true
		end
		focusDropdownOption(view, ddRow, sel)
		return true
	end
	local idx = settingsFocusIndex(view)
	if dir == "left" or dir == "right" then
		if not idx then
			return focusSettingsRow(view, 1)
		end
		local item = view.rows[idx].item
		local ok = adjustItem(item, dir == "right" and 1 or -1)
		if ok and item.kind == "slider" then
			local view2 = bridge.settingsRows()
			if view2 and view2.rows[idx] then
				focusSettingsRow(view2, idx)
			end
		end
		return true
	end
	if not idx then
		return focusSettingsRow(view, 1)
	end
	local nidx = idx + (dir == "down" and 1 or -1)
	if nidx < 1 or nidx > #view.rows then
		return true
	end
	return focusSettingsRow(view, nidx)
end

local function hideLockedTooltip()
	local tooltip = globalGet("tooltip")
	if tooltip and tooltip.locked then
		tooltip.locked = false
		tooltip.target = nil
		tooltip.state = "PENDING_HIDE"
		tooltip.hideT = 0
		return true
	end
	return false
end

function bridge.back(ctx)
	local ui = globalGet("ui")
	if ctx == "settings" then
		local st, kind = bridge.settingsState()
		if st and st.langDropdownOpen then
			st.langDropdownOpen = false
			playClickSound()
			return true
		end
		if st and st.page == "controls" then
			local leave = globalGet("__slotSettingsLeaveControlsPage")
			if leave then
				leave(st)
			end
			return true
		end
		if kind == "menu" then
			local closeFn = globalGet("closeMenuSettingsOverlay")
			if closeFn then
				closeFn()
			end
			return true
		end
		if st then
			st.settingsMode = false
			st._settingsPending = false
			st._settingsT = 0
			st.langDropdownOpen = false
			return true
		end
		return false
	elseif ctx == "confirm" then
		local mm = mainMenuModule()
		if globalGet("phase") == "menu" and mm and mm.exitConfirm and mm.exitConfirm.active then
			mm.exitConfirm.leaving = true
			playClickSound()
			return true
		end
		local c = ui and ui._restartConfirm
		if c and c.rectNo then
			local cx, cy = markCenter(c.rectNo)
			M.clickAt(cx, cy)
			return true
		end
		return false
	elseif ctx == "ranking" then
		local m = package.loaded["src.ui.ranking"]
		if m and m.isOpen() then
			playClickSound()
			m.close()
			return true
		end
		return false
	elseif ctx == "achievements" then
		local m = package.loaded["src.ui.achievements"]
		if m and m.isOpen() then
			playClickSound()
			m.close()
			return true
		end
		return false
	elseif ctx == "collection" then
		local mm = mainMenuModule()
		if mm and mm.collectionKeypressed then
			return mm.collectionKeypressed("escape")
		end
		return false
	elseif ctx == "mode" then
		local mm = mainMenuModule()
		local res = mm and mm.closeModeSelect
		if res then
			res = mm.closeModeSelect()
		end
		return res == true
	elseif ctx == "stage" then
		local mm = mainMenuModule()
		local ss = mm and mm.stageSelect
		if ss and ss.back and ss.back.rect then
			local cx, cy = markCenter(ss.back.rect)
			M.clickAt(cx, cy)
			return true
		end
		return false
	elseif ctx == "pause" then
		if love.keypressed then
			love.keypressed("escape", "escape", false)
		end
		return true
	elseif ctx == "core" then
		for _, t in ipairs(bridge.targets("core")) do
			if t.id == "core_back" then
				local cx, cy = markCenter(t)
				M.clickAt(cx, cy)
				return true
			end
		end
		return false
	elseif ctx == "modal" then
		local bf = globalGet("battlefield")
		if bf and bf.imprintModal and bf.imprintModal.active then
			for _, t in ipairs(bridge.targets("modal")) do
				if t.id == "imprint_cancel" then
					local cx, cy = markCenter(t)
					M.clickAt(cx, cy)
					return true
				end
			end
		end
		return false
	elseif ctx == "upgrade" then
		if love.keypressed then
			love.keypressed("escape", "escape", false)
		end
		return true
	elseif ctx == "game" then
		if ui and ui._manualCoreTargetingKey then
			ui._manualCoreTargetingKey = nil
			hideLockedTooltip()
			return true
		end
		if ui and ui._blastAim then
			ui._blastAim = nil
			hideLockedTooltip()
			return true
		end
		if hideLockedTooltip() then
			return true
		end
		local bf = globalGet("battlefield")
		if bf and bf.absorbMode and bf.mode ~= "battle" then -- [?] bytecode skips the runAction call when bf.mode == "battle" (ISEQS branch)
			M.runAction("absorb")
			return true
		end
		if ui and (ui._shopMode or ui._stoneMode) then
			local m = marks.find("section_battlefield")
			if not m then
				return false
			end
			M.clickAt(m.x + m.w * 0.5, m.y + m.h * 0.5)
			return true
		end
		return false
	end
	return false
end


function M.runAction(action)
	if not love.keypressed then
		return
	end
	if action == "pause" then
		love.keypressed("escape", "escape", false)
	else
		love.keypressed("pad:" .. action, "pad:" .. action, false)
	end
end

function M.padHeld(action)
	local button = bindings.padButton(action)
	if button == nil then
		return false
	end
	return state.down[button] == true
end

function M.keyAction(key)
	if type(key) ~= "string" then
		return nil
	end
	local action = key:match("^pad:(.+)$")
	if action then
		return action
	end
	if key == "escape" then
		return "pause"
	end
	return bindings.actionForKey(key)
end

-- A finer-grained key identifying the current sub-context, used to remember
-- cursor positions and pending focus across context switches.
local function contextKey(ctx)
	local ui = globalGet("ui")
	if ctx == "settings" then
		local st, kind = bridge.settingsState()
		return "settings:" .. tostring(kind) .. ":" .. tostring(st and st.page or "main")
	elseif ctx == "stage" then
		local mm = mainMenuModule()
		local ss = mm and mm.stageSelect
		return "stage:" .. tostring(ss and (ss.machineActive and "machine" or (ss.diffActive and "diff" or "list")))
	elseif ctx == "mode" then
		return "mode:" .. tostring(require("src.ui.flow").mode_select.look())
	elseif ctx == "modal" then
		local bf = globalGet("battlefield")
		if bf and bf.classSelect then
			return "modal:class"
		end
		if bf and bf.imprintModal and bf.imprintModal.active then
			return "modal:imprint"
		end
		return "modal:other"
	elseif ctx == "confirm" then
		return "confirm:" .. tostring(globalGet("phase"))
	end
	return ctx
end

-- Contexts that may receive focus when leaving the game context.
local gameLeaveContexts = { core = true, settings = true, pause = true, modal = true, confirm = true }

local function switchContext(oldKey, newKey, newCtx, oldCtx)
	state.focusId = nil
	state.focusUnit = nil
	state.focusAnchor = nil
	if oldCtx == "settings" then
		state.settingsReturn = { key = oldKey, focus = state.settingsFocus }
	end
	state.settingsFocus = nil
	local gx, gy = cursor.get()
	if oldKey and oldCtx == "game" then
		state.ctxCursor[oldKey] = { gx, gy }
	end
	state.parked = false
	state.parkHoldUntil = nil
	if M.mode ~= "pad" then
		return
	end
	if newCtx == "game" and not gameLeaveContexts[oldCtx or ""] then
		return
	end
	state.pendingFocus = { t = 0, key = newKey, ctx = newCtx }
	state.parked = (stickyContexts[newCtx] == true and newCtx ~= "settings") or listContexts[newCtx] == true
	state.parkHoldUntil = nil
	local sr = state.settingsReturn
	if newCtx == "settings" and oldCtx == "confirm" and sr and sr.key == newKey then
		state.pendingFocus.wantKey = sr.focus
	end
end

local function contextReady(ctx, targets)
	if ctx == "stage" then
		local mm = mainMenuModule()
		local ss = mm and mm.stageSelect
		if ss and ss.diffActive and not ss.machineActive then
			if ss.saveSlotRect then
				-- fall through to the generic check
			elseif mm.getRunSave and mm.getRunSave(ss.selectedStage) then
				return false
			end
		end
	end
	if ctx == "gameover" then
		return #targets > 0
	end
	for _, t in ipairs(targets) do
		if (t.order or 99) <= 5 then
			return true
		end
	end
	return false
end

local function processPendingFocus(dt)
	local pf = state.pendingFocus
	if not pf then
		return
	end
	pf.t = pf.t + dt
	local ctx = pf.ctx
	if pf.t <= 1.5 then
		if ctx == "game" then
			local saved = state.ctxCursor[pf.key]
			if saved then
				cursor.glideTo(saved[1], saved[2], 0.12)
			end
			state.pendingFocus = nil
			return
		end
		if ctx == "settings" then
			local view = bridge.settingsRows()
			if not view or #view.rows == 0 then
				return
			end
			local idx = 1
			local wantKey = pf.wantKey
			if not wantKey then
				local st = view.st
				if st then
					wantKey = st._padFocusKey
				end
			end
			if view.st then
				view.st._padFocusKey = nil
			end
			if wantKey then
				for i, row in ipairs(view.rows) do
					if row.item.key == wantKey then
						idx = i
					end
				end
			end
			focusSettingsRow(view, idx)
			state.pendingFocus = nil
			return
		end
		if not stickyContexts[ctx] and not modalContexts[ctx] then
			state.pendingFocus = nil
			state.parked = listContexts[ctx] == true
			return
		end
		if ctx == "collection" then
			local mm = mainMenuModule()
			local coll = mm and mm.collection
			if coll and coll.isTurning and coll.isTurning() then
				return
			end
		end
		local targets = bridge.targets(ctx)
		if not contextReady(ctx, targets) then
			return
		end
		if ctx == "core" and pf.t < 1.2 then
			local hasDefault = false
			for _, t in ipairs(targets) do
				if t.default then
					hasDefault = true
				end
			end
			if not hasDefault then
				return
			end
		end
		local gx, gy = cursor.get()
		if pf.keepIfOnTarget and bridge.at(targets, gx, gy) then
			state.pendingFocus = nil
			state.parked = false
			return
		end
		local def = bridge.defaultTarget(targets)
		if def and (def.id == "back" or def.id == "core_back") and pf.t < 1.2 then
			return
		end
		-- [?] no nil guard on def in the bytecode: a nil default target errors
		-- inside targetPoint, exactly as in the original.
		local fx, fy = targetPoint(def)
		if pf.lastX then
			if math.abs(fx - pf.lastX) + math.abs(fy - pf.lastY) > 0.5 then
				focusTarget(def)
				state.pendingFocus = nil
				state.swallowHoverUntil = now() + 0.3
			else
				pf.lastY = fy
				pf.lastX = fx
			end
		else
			pf.lastY = fy
			pf.lastX = fx
		end
		return
	end
	-- pf.t > 1.5: stop waiting for readiness once the grace period expires.
	local targets = {}
	if stickyContexts[ctx] and ctx ~= "settings" then
		targets = bridge.targets(ctx) or {}
	end
	if not contextReady(ctx, targets) then
		if state.parked and stickyContexts[ctx] and ctx ~= "settings" and pf.t < 5 then
			return
		end
	end
	state.pendingFocus = nil
	if state.parked then
		if #targets > 0 then
			focusTarget(bridge.defaultTarget(targets))
			state.swallowHoverUntil = now() + 0.3
		else
			state.parked = false
		end
	end
end


local function stagePage(dir, current, flag)
	local mm = mainMenuModule()
	local ss = mm and mm.stageSelect
	if not ss or not ss.padStagePage or ss.diffActive then
		return false
	end
	local pages = {}
	for _, t in ipairs(bridge.targets("stage")) do
		local n = type(t.id) == "string" and tonumber(t.id:match("^stage(%d+)$")) or false
		if n then
			pages[n] = t
		end
	end
	if #pages == 0 then
		return false
	end
	local cur = current and (type(current.id) == "string" and tonumber(current.id:match("^stage(%d+)$")) or false)
	if not flag then
		if not cur then
			return false
		end
		if dir > 0 and cur < #pages then
			return false
		end
		if dir < 0 and cur > 1 then
			return false
		end
	end
	if not ss.padStagePage(dir) then
		return false
	end
	local idx
	if flag and cur then
		idx = cur
	elseif dir > 0 then
		idx = 1
	else
		idx = #pages
	end
	if idx then
		local target = pages[idx]
		if target then
			local fx, fy = targetPoint(target)
			cursor.set(fx, fy)
			state.focusId = "stage" .. idx
			state.focusAnchor = { fx, fy }
		end
	end
	state.swallowHoverUntil = now() + 1.6
	return true
end


local DIRS = {
	up = { 0, -1 },
	down = { 0, 1 },
	left = { -1, 0 },
	right = { 1, 0 },
}

function bridge.navigate(ctx, dir)
	if ctx == "settings" then
		return settingsNavigate(dir)
	end
	if ctx == "ranking" then
		local m = package.loaded["src.ui.ranking"]
		if not m then
			return false
		end
		if dir == "up" or dir == "down" then
			m.scrollBy(dir == "up" and -1 or 1)
		else
			m.switchView(dir == "left" and -1 or 1)
		end
		return true
	end
	if ctx == "achievements" then
		local m = package.loaded["src.ui.achievements"]
		if not m then
			return false
		end
		if dir == "up" or dir == "down" then
			local sel = m.state and m.state.sel
			m.step(dir == "up" and -1 or 1)
			if m.state and m.state.sel ~= sel then
				local fn = globalGet("playMenuHoverSound")
				if fn then
					pcall(fn)
				end
			end
		else
			m.switchCategory(dir == "left" and -1 or 1)
		end
		return true
	end
	local targets = bridge.targets(ctx)
	if #targets == 0 then
		local d = DIRS[dir]
		local gx, gy = cursor.get()
		cursor.glideTo(gx + d[1] * 24, gy + d[2] * 24, 0.06)
		return true
	end
	local gx, gy = cursor.glideTarget()
	local current = bridge.at(targets, gx, gy)
	if not current or state.parked then
		if stickyContexts[ctx] then
			state.pendingFocus = nil
			return focusTarget(bridge.defaultTarget(targets))
		end
	end
	if ctx == "stage" and (dir == "left" or dir == "right") then
		if stagePage(dir == "right" and 1 or -1, current) then
			return true
		end
	end
	local d = DIRS[dir]
	local next = bridge.pick(targets, gx, gy, d[1], d[2], current)
	if next then
		return focusTarget(next)
	end
	return false
end


local function handleButton(button, pressed)
	local ctx = state.ctx or bridge.detect()
	local action = bindings.actionForPad(button)
	if pressed then
		if capture.active then
			if capture.active.device == "keyboard" and action == "back" then
				capture.cancel()
				playClickSound()
				return
			end
			if capture.active.device == "pad" and capture.active.armed and bindings.PAD_BINDABLE[button] then
				local ok = bindings.setPad(capture.active.action, button)
				capture.cancel()
				if ok then
					playClickSound()
					M.markDirty()
				end
			end
			return
		end
		local dir = button:match("^dp(.+)$")
		if dir and DIRS[dir] then
			state.repeatDir = dir
			state.repeatT = 0
			state.repeatSource = "dpad"
			bridge.navigate(ctx, dir)
			return
		end
		if ctx == "stage" and (button == "leftshoulder" or button == "rightshoulder")
			and action ~= "confirm" and action ~= "back" then
			local gx, gy = cursor.glideTarget()
			stagePage(button == "rightshoulder" and 1 or -1, bridge.at(bridge.targets("stage"), gx, gy), true)
			return
		end
		local otherAction = action ~= "confirm" and action ~= "back"
		local pageDir = button == "leftshoulder" and -1 or (button == "rightshoulder" and 1 or nil)
		local tabDir = button == "triggerleft" and -1 or (button == "triggerright" and 1 or nil)
		if ctx == "collection" and otherAction and (pageDir or tabDir) then
			local mm = mainMenuModule()
			local coll = mm and mm.collection
			if coll and pageDir and coll.turnPage then
				coll.turnPage(pageDir)
			end
			if coll and tabDir and coll.turnTab then
				if coll.turnTab(tabDir) then
					state.pendingFocus = { t = 0, key = state.ctxKey, ctx = ctx }
					state.parked = true
				end
			end
			return
		end
		if ctx == "ranking" and otherAction and pageDir then
			local m = package.loaded["src.ui.ranking"]
			if m and m.switchDifficulty then
				m.switchDifficulty(pageDir)
			end
			return
		end
		if ctx == "achievements" and otherAction and pageDir then
			local m = package.loaded["src.ui.achievements"]
			if m and m.switchCategory then
				m.switchCategory(pageDir)
			end
			return
		end
		if ctx == "upgrade" and otherAction and pageDir then
			local up = upgradeModule()
			if up and up.wheelmoved then
				local gx, gy = cursor.get()
				up.wheelmoved(0, button == "rightshoulder" and 1 or -1, gx, gy)
			end
			return
		end
		if not action then
			return
		end
		if listContexts[ctx] and (action == "confirm" or action == "inspect") then
			return
		end
		if action == "confirm" and stickyContexts[ctx] then
			local gx, gy = cursor.glideTarget()
			if ctx == "settings" then
				local view = bridge.settingsRows()
				if view and #view.rows > 0 then
					local idx = settingsFocusIndex(view)
					if not idx and not settingsDropdownOpen(view) then
						focusSettingsRow(view, 1)
						state.pendingFocus = nil
						return
					end
				end
			else
				local targets = bridge.targets(ctx)
				if #targets > 0 and (state.parked or not bridge.at(targets, gx, gy)) then
					focusTarget(bridge.defaultTarget(targets), true)
					state.pendingFocus = nil
					return
				end
			end
		end
		state.pressedAction[button] = action
		if action == "confirm" then
			pressButton(1)
			return
		end
		if action == "inspect" then
			pressButton(2)
			return
		end
		if action == "back" then
			local sticky = stickyContexts[ctx] and ctx ~= "settings"
			if sticky then
				parkCursor(1.2)
			end
			if bridge.back(ctx) then
				return
			end
			if not sticky then
				return
			end
			state.parked = false
			state.parkHoldUntil = nil
			return
		end
		if action == "collection_edit" then
			if ctx ~= "collection" then
				return
			end
			M.runAction(action)
			return
		end
		if action == "codex" then
			if ctx == "collection" then
				bridge.back(ctx)
				return
			end
			if ctx == "game" or ctx == "modal" then
				M.runAction(action)
			end
			return
		end
		if action == "pause" then
			if ctx == "menu" then
				local fn = globalGet("openMenuSettingsOverlay")
				if fn then
					fn()
				end
				return
			end
			if ctx == "settings" or ctx == "stage" or ctx == "mode" then
				bridge.back(ctx)
				return
			end
			if ctx == "splash" then
				return
			end
			M.runAction("pause")
			return
		end
		local bf = globalGet("battlefield")
		if ctx == "game" or ctx == "tutorial" then
			M.runAction(action)
		elseif ctx == "modal" and (action == "absorb" or action == "spin") then
			if bf and bf.imprintModal and bf.imprintModal.active then
				M.runAction(action)
			end
		end
		return
	end
	-- released
	local dir = button:match("^dp(.+)$")
	if dir and state.repeatSource == "dpad" and state.repeatDir == dir then
		state.repeatDir = nil
		state.repeatSource = nil
	end
	local wasAction = state.pressedAction[button]
	state.pressedAction[button] = nil
	if wasAction == "confirm" then
		releaseButton(1)
	elseif wasAction == "inspect" then
		releaseButton(2)
	end
end

local function windowFocused()
	if love.window and love.window.hasFocus and not love.window.hasFocus() then
		return false
	end
	return true
end


function M.gamepadpressed(joystick, button)
	if not windowFocused() then
		return
	end
	device.touch(joystick)
	M.setMode("pad")
	state.lastPadInputT = now()
	state.down[button] = true
	handleButton(button, true)
end

function M.gamepadreleased(joystick, button)
	state.down[button] = nil
	handleButton(button, false)
end

function M.gamepadaxis(joystick, axis, value)
	if axis == "triggerleft" or axis == "triggerright" then
		local wasDown = state.down[axis] == true
		if not wasDown and value > 0.55 then
			if not windowFocused() then
				return
			end
			device.touch(joystick)
			M.setMode("pad")
			state.lastPadInputT = now()
			state.down[axis] = true
			handleButton(axis, true)
		elseif wasDown and value < 0.35 then
			state.down[axis] = nil
			handleButton(axis, false)
		end
		return
	end
	if math.abs(value) <= 0.35 then
		return
	end
	if not windowFocused() then
		return
	end
	device.touch(joystick)
	M.setMode("pad")
	state.lastPadInputT = now()
end

function M.joystickadded(joystick)
	if device.added(joystick) then
		state.notice = { key = "controls_connected", t0 = now() }
	end
end

function M.joystickremoved(joystick)
	local wasActive = M.mode == "pad" and device.active() == joystick
	device.removed(joystick)
	if wasActive then
		state.notice = { key = "controls_disconnected", t0 = now() }
		local ctx = state.ctx or bridge.detect()
		if ctx == "game" then
			M.runAction("pause")
		end
	end
	for button in pairs(state.down) do
		state.down[button] = nil
	end
	for button, action in pairs(state.pressedAction) do
		state.pressedAction[button] = nil
		if action == "confirm" then
			releaseButton(1)
		elseif action == "inspect" then
			releaseButton(2)
		end
	end
	if device.count() == 0 and M.mode == "pad" then
		M.setMode("mouse")
	end
end

-- Returns true when the keypress was consumed by binding capture.
function M.keypressed(key)
	if capture.active then
		if capture.active.device ~= "keyboard" then
			return true
		end
		if key == "escape" then
			capture.cancel()
			playClickSound()
			return true
		end
		if bindings.isKeyReserved(key) then
			return true
		end
		local ok = bindings.setKey(capture.active.action, key)
		capture.cancel()
		if ok then
			playClickSound()
			M.markDirty()
		end
		return true
	end
	return false
end

function M.mousemoved(x, y)
	if M.mode ~= "pad" or cursor.isWarpEcho(x, y) then
		state.realX = x
		state.realY = y
		return
	end
	local oldX = state.realX
	local oldY = state.realY
	state.realX = x
	state.realY = y
	if not oldX then
		return
	end
	local dist = math.abs(x - oldX) + math.abs(y - oldY)
	if dist <= 0 then
		return
	end
	local t = now()
	local lastT = state.mouseTravelT or -1
	if t - lastT > 0.25 then
		state.mouseTravel = 0
	end
	state.mouseTravelT = t
	state.mouseTravel = state.mouseTravel + dist
	if state.mouseTravel > 8 then
		state.mouseTravel = 0
		M.setMode("mouse")
	end
end

function M.mousepressed(x, y, button, istouch, presses, _extra) -- [?] sixth parameter unused in the bytecode
	if capture.active then
		capture.cancel()
		return true
	end
	return false
end

function M.realMouseUsed()
	if M.mode == "pad" then
		state.mouseTravel = 0
		M.setMode("mouse")
	end
end


local function readStick(js, axisX, axisY)
	if not js then
		return 0, 0
	end
	local okX, x = pcall(js.getGamepadAxis, js, axisX)
	local okY, y = pcall(js.getGamepadAxis, js, axisY)
	return (okX and x) or 0, (okY and y) or 0
end

local function hoverDelay(ctx, targets)
	local gx, gy = cursor.get()
	if targets and bridge.at(targets, gx, gy) then
		return 0.55
	end
	local tooltip = globalGet("tooltip")
	if ctx == "game" and tooltip and tooltip.candidate then
		return 0.6
	end
	return 1
end

local function stickDir(dx, dy)
	if math.sqrt(dx * dx + dy * dy) < 0.55 then
		return nil
	end
	if math.abs(dy) >= math.abs(dx) then
		return dy > 0 and "down" or "up"
	end
	return dx > 0 and "right" or "left"
end

local function updatePadPan(dx, dy)
	if (dx ~= 0 or dy ~= 0) and state.panning then
		return
	end
	local up = upgradeModule()
	if up and up.setPadPan then
		up.setPadPan(dx, dy)
	end
	state.panning = (dx ~= 0 or dy ~= 0)
end

local function updateImpl(dt)
	dt = math.min(dt or 0, 0.1)
	installMouseOverride()
	watchRumble()
	local ctx = bridge.detect()
	local oldCtx = state.ctx
	state.ctx = ctx
	local key = contextKey(ctx)
	if key ~= state.ctxKey then
		switchContext(state.ctxKey, key, ctx, oldCtx)
		state.ctxKey = key
	end
	if state.padWoke then
		state.padWoke = false
		if stickyContexts[ctx] and not state.pendingFocus then
			local gx, gy = cursor.get()
			local onTarget
			if ctx == "settings" then
				local view = bridge.settingsRows()
				local idx = view and settingsFocusIndex(view)
				if idx then
					state.settingsFocus = view.rows[idx].item.key
				end
				onTarget = idx ~= nil
			else
				onTarget = bridge.at(bridge.targets(ctx), gx, gy) ~= nil
			end
			if not onTarget then
				state.pendingFocus = { t = 0, keepIfOnTarget = true, key = key, ctx = ctx }
				state.parked = ctx ~= "settings"
			end
		end
	end
	if ctx == "upgrade" then
		updatePadPan(0, 0)
	end
	local settingsView = nil
	if ctx == "settings" and M.mode == "pad" then
		settingsView = bridge.settingsRows()
	end
	local dropdownOpen = settingsDropdownOpen(settingsView)
	if settingsView then
		local wasOpen = state.dropdownWasOpen == true
		if dropdownOpen ~= wasOpen then
			for i, row in ipairs(settingsView.rows) do
				if row.item.kind == "dropdown" then
					if dropdownOpen then
						local cur = row.item.get and row.item.get()
						local idx = 1
						for j, opt in ipairs(row.item.options or {}) do
							if opt.value == cur then
								idx = j
							end
						end
						focusDropdownOption(settingsView, row, idx)
					else
						focusSettingsRow(settingsView, i)
					end
				end
			end
		end
	end
	state.dropdownWasOpen = dropdownOpen
	local anyDown = false
	for _ in pairs(state.down) do
		anyDown = true
	end
	capture.update(dt, anyDown)
	if M.dirty then
		state.dirtyT = state.dirtyT + dt
		if state.dirtyT > 1 then
			M.dirty = false
			local fn = globalGet("saveCurrentProgressNow")
			if fn then
				pcall(fn, { captureRun = false })
			end
		end
	end
	local listParked = M.mode == "pad" and listContexts[ctx] == true
	if state.parked and not listParked then
		local hold = state.parkHoldUntil ~= nil and now() < state.parkHoldUntil
		local keep = false
		if M.mode == "pad" and stickyContexts[ctx] and ctx ~= "settings" then
			if state.pendingFocus or hold then
				keep = true
			end
		end
		if not keep then
			state.parked = false
			state.parkHoldUntil = nil
		end
	end
	if listParked then
		state.parked = true
	end
	local hintTarget = M.mode == "pad" and 1 or 0
	M.hintAlpha = M.hintAlpha + (hintTarget - M.hintAlpha) * math.min(1, dt * 10)
	if M.hintAlpha < 0.01 then
		M.hintAlpha = 0
	end
	local keyHintTarget = (M.keyHints == true and M.mode ~= "pad") and 1 or 0
	M.keyHintAlpha = M.keyHintAlpha + (keyHintTarget - M.keyHintAlpha) * math.min(1, dt * 10)
	if M.keyHintAlpha < 0.01 then
		M.keyHintAlpha = 0
	end
	local hideCursor = listParked
	if not hideCursor then
		if M.mode ~= "pad" or stickyContexts[ctx] ~= true then
			hideCursor = false
		elseif ctx == "settings" then
			hideCursor = true
		else
			hideCursor = #bridge.targets(ctx) > 0
		end
	end
	M.hideCursor = hideCursor
	local js = device.active()
	if M.mode ~= "pad" or not js or not windowFocused() then
		state.repeatDir = nil
		updatePadPan(0, 0)
		return
	end
	processPendingFocus(dt)
	refocus(ctx)
	followFocusUnit(ctx)
	if ctx == "settings" then
		ensureSettingsFocus()
	end
	if capture.active then
		return
	end
	local lx, ly = readStick(js, "leftx", "lefty")
	local rx, ry = readStick(js, "rightx", "righty")
	local navEnabled = listParked or (stickyContexts[ctx] and (ctx == "settings" or #bridge.targets(ctx) > 0))
	if navEnabled then
		local dir = stickDir(lx, ly)
		if dir then
			local skip = state.repeatSource == "dpad"
				or (state.repeatSource == "stick" and state.repeatDir == dir)
			if not skip then
				state.repeatDir = dir
				state.repeatT = 0
				state.repeatSource = "stick"
				bridge.navigate(ctx, dir)
			end
		elseif state.repeatSource == "stick" then
			state.repeatDir = nil
			state.repeatSource = nil
		end
		lx, ly = 0, 0
	end
	if state.repeatDir then
		state.repeatT = state.repeatT + dt
		local threshold = state.repeatSource == "stick" and 0.32 or 0.36
		if state.repeatT >= threshold then
			state.repeatT = threshold - 0.095
			bridge.navigate(ctx, state.repeatDir)
		end
	end
	if lx * lx + ly * ly > 0.04 then
		state.focusUnit = nil
	end
	local panTargets = nil
	if ctx == "game" or ctx == "upgrade" or ctx == "modal" then
		panTargets = bridge.targets(ctx)
	end
	local moved = cursor.update(dt, lx, ly, hoverDelay(ctx, panTargets))
	if moved then
		cursor.warp(mouseOverride.setPosition)
	end
	if ctx == "upgrade" then
		local scroll = math.abs(ry) > 0.3 and ry or 0
		if scroll == 0 then
			state.scrollT = 0
			return
		end
		state.scrollT = state.scrollT - dt
		if state.scrollT > 0 then
			return
		end
		local amt = (math.abs(scroll) - 0.3) / 0.7
		state.scrollT = 0.22 - amt * 0.16
		if love.wheelmoved then
			love.wheelmoved(0, scroll <= 0 and 1 or -1)
		end
		return
	end
	local dx, dy = 0, 0
	if math.sqrt(rx * rx + ry * ry) > 0.2 then
		dx = -rx
		dy = -ry
	end
	local cx, cy = cursor.get()
	local ui = globalGet("ui")
	local vw = ui and ui.virtual and ui.virtual.W or 640
	local vh = ui and ui.virtual and ui.virtual.H or 360
	if cx <= 1 then
		if lx < -0.3 then
			dx = -lx
		end
	elseif cx >= vw - 2 then
		if lx > 0.3 then
			dx = -lx
		end
	end
	if cy <= 1 then
		if ly < -0.3 then
			dy = -ly
		end
	elseif cy >= vh - 2 then
		if ly > 0.3 then
			dy = -ly
		end
	end
	updatePadPan(dx, dy)
end

function M.update(dt)
	state.frame = state.frame + 1
	flushMouseQueue()
	updateImpl(dt)
	state.seenStamp = cursor.stamp
end


--=============================================================================
-- Hint strip: context-sensitive button hints shown in pad mode.
--=============================================================================

local HINTS = {
	menu = {
		{ "confirm", "pad_hint_select" },
	},
	stage = {
		{ "shoulders", "pad_hint_page" },
		{ "confirm", "pad_hint_select" },
		{ "back", "pad_hint_back" },
	},
	mode = {
		{ "confirm", "pad_hint_select" },
		{ "back", "pad_hint_back" },
	},
	core = {
		{ "confirm", "pad_hint_select" },
		{ "back", "pad_hint_back" },
	},
	confirm = {
		{ "confirm", "pad_hint_select" },
		{ "back", "pad_hint_cancel" },
	},
	pause = {
		{ "confirm", "pad_hint_select" },
		{ "back", "pad_hint_resume" },
	},
	settings = {
		{ "dpad_lr", "pad_hint_change" },
		{ "confirm", "pad_hint_select" },
		{ "back", "pad_hint_back" },
	},
	gameover = {
		{ "confirm", "pad_hint_select" },
	},
	tutorial = {
		{ "confirm", "pad_hint_select" },
	},
	modal = {
		{ "confirm", "pad_hint_select" },
		{ "inspect", "pad_hint_inspect" },
	},
	ranking = {
		{ "dpad_ud", "pad_hint_scroll" },
		{ "dpad_lr", "pad_hint_view" },
		{ "shoulders", "difficulty_label" },
		{ "back", "pad_hint_back" },
	},
	achievements = {
		{ "dpad", "pad_hint_move" },
		{ "shoulders", "pad_hint_view" },
		{ "back", "pad_hint_back" },
	},
}

local function hintButtons(action)
	local style = device.style()
	if action == "dpad_lr" or action == "dpad_ud" or action == "dpad" or action == "rstick" or action == "lstick" then
		return { action }
	end
	if action == "shoulders" then
		return { "leftshoulder", "rightshoulder" }
	end
	if action == "triggers" then
		return { "triggerleft", "triggerright" }
	end
	local button = bindings.padButton(action)
	if button then
		return { button }
	end
	return {}
end

local function hintsFor(ctx)
	local hints = HINTS[ctx]
	if ctx == "stage" then
		local mm = mainMenuModule()
		local ss = mm and mm.stageSelect
		if ss and (ss.diffActive or ss.machineActive) then
			return { hints[2], hints[3] }
		end
	elseif ctx == "ranking" then
		local m = package.loaded["src.ui.ranking"]
		if not (m and m.isCampaign and m.isCampaign()) then
			return { hints[1], hints[2], hints[4] }
		end
	elseif ctx == "modal" then
		local bf = globalGet("battlefield")
		if bf and bf.imprintModal and bf.imprintModal.active then
			return {
				{ "dpad", "pad_hint_move" },
				{ "confirm", "pad_hint_select" },
				{ "back", "pad_hint_cancel" },
			}
		end
	elseif ctx == "settings" then
		local view = bridge.settingsRows()
		local st = view and view.st
		if capture.active then
			return {}
		end
		if view and st and st.langDropdownOpen then
			return {
				{ "dpad_ud", "pad_hint_move" },
				{ "confirm", "pad_hint_select" },
				{ "back", "pad_hint_back" },
			}
		end
		if view and (view.settled == false or state.pendingFocus) then
			return hints
		end
		if view then
			local idx = settingsFocusIndex(view)
			local row = idx and view.rows[idx]
			local item = row and row.item
			if item and item.kind == "binding" then
				return {
					{ "confirm", "pad_hint_rebind" },
					{ "back", "pad_hint_back" },
				}
			end
			if item and (item.kind == "button" or item.kind == "checkbox" or item.kind == "link") then
				return {
					{ "confirm", "pad_hint_select" },
					{ "back", "pad_hint_back" },
				}
			end
		end
	end
	return hints
end

-- The visible hint list rotates to a changed list only after the new list has
-- been stable for a short while, to avoid flicker between contexts.
local function visibleHints(ctx)
	local list = hintsFor(ctx) or {}
	local parts = { ctx }
	for _, h in ipairs(list) do
		parts[#parts + 1] = h[1] .. "=" .. h[2]
	end
	local sig = table.concat(parts, ";")
	local t = now()
	if state.hintCtx ~= ctx or not state.hintShown then
		state.hintShown = list
		state.hintKey = sig
		state.hintCtx = ctx
		state.hintNextKey = nil
	elseif state.hintKey ~= sig then
		if state.hintNextKey == sig then
			if t - state.hintNextT > 0.2 then
				state.hintNextKey = nil
				state.hintShown = list
				state.hintKey = sig
			end
		else
			state.hintNextT = t
			state.hintNextKey = sig
		end
	else
		state.hintNextKey = nil
	end
	return state.hintShown
end

local function drawPanel(x, y, w, h, alpha)
	love.graphics.setColor(0.1803921568627451, 0.13333333333333333, 0.1843137254901961, alpha * 0.9)
	love.graphics.rectangle("fill", x + 1, y, w - 2, h)
	love.graphics.rectangle("fill", x, y + 1, w, h - 2)
	love.graphics.setColor(0.3843137254901961, 0.3333333333333333, 0.396078431372549, alpha)
	love.graphics.rectangle("fill", x + 1, y, w - 2, 1)
	love.graphics.rectangle("fill", x + 1, y + h - 1, w - 2, 1)
	love.graphics.rectangle("fill", x, y + 1, 1, h - 2)
	love.graphics.rectangle("fill", x + w - 1, y + 1, 1, h - 2)
end


function M.drawHintStrip(ctx, alpha)
	local hints = visibleHints(ctx)
	if not hints or #hints == 0 then
		return
	end
	local ui = globalGet("ui")
	local font = (ui and ui.font) or love.graphics.getFont()
	local style = device.style()
	local entries = {}
	local totalW = 0
	for _, hint in ipairs(hints) do
		local glyphList = hintButtons(hint[1])
		if #glyphList > 0 then
			local text = M.text(hint[2])
			local gw = 0
			for j, b in ipairs(glyphList) do
				local w = glyphs.size(style, b)
				gw = gw + w + (j > 1 and 1 or 0)
			end
			local tw = font:getWidth(text)
			entries[#entries + 1] = { glyphs = glyphList, text = text, gw = gw, tw = tw }
			totalW = totalW + gw + 3 + tw
		end
	end
	if #entries == 0 then
		return
	end
	totalW = totalW + (#entries - 1) * 9
	local vw = ui and ui.virtual and ui.virtual.W or 640
	local vh = ui and ui.virtual and ui.virtual.H or 360
	local boxH = 17
	local boxW = totalW + 10
	local boxX = vw - boxW - 6
	local boxY = vh - boxH - 6
	local oldFont = love.graphics.getFont()
	love.graphics.setFont(font)
	drawPanel(boxX, boxY, boxW, boxH, alpha)
	local cx = boxX + 5
	local textH = font:getHeight()
	for i, e in ipairs(entries) do
		local gx = cx
		for _, b in ipairs(e.glyphs) do
			local w, h = glyphs.size(style, b)
			glyphs.draw(style, b, gx, boxY + math.floor((boxH - h) / 2), alpha)
			gx = gx + w + 1
		end
		local textX = cx + e.gw + 3
		love.graphics.setColor(0.9294117647058824, 0.9019607843137255, 0.8156862745098039, alpha)
		love.graphics.print(e.text, textX, boxY + math.floor((boxH - textH) / 2 + 0.5) - 2)
		cx = textX + e.tw + (i < #entries and 9 or 0)
	end
	love.graphics.setFont(oldFont)
	love.graphics.setColor(1, 1, 1, 1)
end

--=============================================================================
-- Opaque content box of an image (alpha > 0.3 bounding box), cached weakly
-- per source image. The extra [5]/[6] entries keep the horizontal extent as
-- of the first row that contained any content.
--=============================================================================

local opaqueCache = setmetatable({}, { __mode = "k" })

local function opaqueBox(img, quad)
	local entry = opaqueCache[img]
	if not entry then
		entry = {}
		opaqueCache[img] = entry
	end
	local x0, y0 = 0, 0
	local w = img:getWidth()
	local h = img:getHeight()
	if quad then
		x0, y0, w, h = quad:getViewport()
	end
	local key
	if quad then
		key = x0 .. "," .. y0 .. "," .. w .. "," .. h
	else
		key = "all"
	end
	local box = entry[key]
	if box then
		return box
	end
	box = { 0, 0, w, h }
	entry[key] = box
	local graphics = love.graphics
	local ok, canvas = pcall(graphics.newCanvas, math.max(1, math.ceil(w)), math.max(1, math.ceil(h)))
	if not ok or not canvas then
		return box
	end
	graphics.push("all")
	local drawOk = pcall(function()
		graphics.setCanvas(canvas)
		graphics.origin()
		graphics.setShader()
		graphics.setScissor()
		graphics.setStencilTest()
		graphics.clear(0, 0, 0, 0)
		graphics.setBlendMode("replace")
		graphics.setColor(1, 1, 1, 1)
		if quad then
			graphics.draw(img, quad, 0, 0)
		else
			graphics.draw(img, 0, 0)
		end
	end)
	graphics.pop()
	if drawOk then
		local okData, data = pcall(canvas.newImageData, canvas)
		if okData and data then
			local minX, minY = math.huge, math.huge
			local maxX, maxY = -1, -1
			local firstMinX, firstMaxX
			for y = 0, data:getHeight() - 1 do
				for x = 0, data:getWidth() - 1 do
					local r, g, b, a = data:getPixel(x, y)
					if a > 0.3 then
						if x < minX then minX = x end
						if maxX < x then maxX = x end
						if y < minY then minY = y end
						if maxY < y then maxY = y end
					end
				end
				if not firstMinX and maxX >= 0 then
					firstMaxX = maxX + 1
					firstMinX = minX
				end
			end
			if maxX >= 0 then
				box[1] = minX
				box[2] = minY
				box[3] = maxX + 1
				box[4] = maxY + 1
				box[5] = firstMinX
				box[6] = firstMaxX
			end
			data:release()
		end
	end
	canvas:release()
	return box
end

M._opaqueBox = opaqueBox


--=============================================================================
-- Badges: small pad/key glyphs anchored to a UI element's opaque box.
-- opts fields: ctx, quad, corner ("tr"), inset, ox, oy, keyCenter, dx, dy,
-- alpha, keyAction.
--=============================================================================

function M.badge(action, img, x, y, scale, scaleY, opts)
	local hintA = M.hintAlpha or 0
	local keyA = M.keyHintAlpha or 0
	if hintA <= 0 and keyA <= 0 then
		return
	end
	if not img or not action then
		return
	end
	opts = opts or {}
	local ctx = state.ctx or "none"
	local rectCtx = opts.ctx or "game"
	if ctx ~= rectCtx then
		return
	end
	local allows = globalGet("__slotTutorialAllowsAction")
	local button
	if hintA > 0 then
		button = bindings.padButton(action)
	end
	if button and allows and not allows(action) then
		button = nil
	end
	local keyAction = opts.keyAction
	if keyAction == nil then
		keyAction = action
	end
	local keys
	if keyA > 0 and keyAction then
		keys = bindings.keyList(keyAction)
	end
	local key = keys and keys[1]
	if key and allows and not allows(keyAction) then
		key = nil
	end
	if not button and not key then
		return
	end
	scale = scale or 1
	scaleY = scaleY or scale
	local quad = opaqueBox(img, opts.quad)
	local corner = opts.corner or "tr"
	local isLeft = corner:sub(2, 2) == "l"
	local isTop = corner:sub(1, 1) == "t"
	local inset = opts.inset or 3
	local bx = (isLeft and quad[1] or quad[3])
	bx = x + (bx - (opts.ox or 0)) * scale + (isLeft and inset or -inset)
	local by = (isTop and quad[2] or quad[4])
	by = y + (by - (opts.oy or 0)) * scaleY + (isTop and inset or -inset)
	local ui = globalGet("ui")
	local vw = ui and ui.virtual and ui.virtual.W or 640
	local vh = ui and ui.virtual and ui.virtual.H or 360
	local graphics = love.graphics
	graphics.push("all")
	graphics.setShader()
	graphics.setScissor()
	graphics.setStencilTest()
	graphics.setBlendMode("alpha")
	local keyImage, keyCx
	if key and opts.keyCenter and quad[5] then
		keyCx = x + ((quad[5] + quad[6]) / 2 - (opts.ox or 0)) * scale
	end
	for pass = 1, 2 do
		local w, h, alphaMul, style
		if pass == 1 then
			if button then
				style = device.style()
				w, h = glyphs.size(style, button)
				alphaMul = hintA
			end
		elseif key then
			local parity
			if keyCx then
				local frac = keyCx - math.floor(keyCx)
				parity = (frac < 0.25 or frac > 0.75) and "even" or "odd"
			end
			keyImage = glyphs.hudKeyImage(key, parity)
			if keyImage then
				w = keyImage:getWidth()
				h = keyImage:getHeight()
			end
			alphaMul = keyA
		end
		if w and w > 0 then
			local drawX = math.floor(bx - w / 2 + 0.5) + (opts.dx or 0)
			if pass == 2 then
				if keyCx then
					drawX = math.floor(keyCx - w / 2 + 0.5) + (opts.dx or 0)
				else
					drawX = math.floor(bx - 13 / 2 + 0.5) + (isLeft and 0 or 13 - w) + (opts.dx or 0)
				end
			end
			local drawY = math.floor(by - h / 2 + 0.5) + (opts.dy or 0)
			drawX = math.max(1, math.min(vw - w - 1, drawX))
			drawY = math.max(1, math.min(vh - h - 1, drawY))
			if pass == 1 then
				glyphs.draw(style, button, drawX, drawY, (opts.alpha or 1) * alphaMul)
			else
				graphics.setColor(1, 1, 1, (opts.alpha or 1) * alphaMul)
				graphics.draw(keyImage, drawX, drawY)
			end
		end
	end
	graphics.pop()
end

function M.padBadge(ctx, action, x, y, opts)
	local hintA = M.hintAlpha or 0
	if hintA <= 0 then
		return
	end
	if not action then
		return
	end
	if (state.ctx or "none") ~= ctx then
		return
	end
	if bindings.BY_ID[action] then
		action = bindings.padButton(action)
	end
	if not action then
		return
	end
	opts = opts or {}
	local style = device.style()
	local w, h = glyphs.size(style, action)
	local graphics = love.graphics
	graphics.push("all")
	graphics.setShader()
	graphics.setStencilTest()
	graphics.setBlendMode("alpha")
	glyphs.draw(style, action,
		math.floor(x - w / 2 + 0.5),
		math.floor(y - h / 2 + 0.5),
		(opts.alpha or 1) * hintA * (opts.dim and 0.45 or 1))
	graphics.pop()
end

-- Transient "controller connected / disconnected" toast.
local function drawNotice()
	local notice = state.notice
	if not notice then
		return
	end
	local age = now() - notice.t0
	if age > 2.6 then
		state.notice = nil
		return
	end
	local alpha = math.min(1, age / 0.18) * math.min(1, (2.6 - age) / 0.45)
	local ui = globalGet("ui")
	local font = (ui and ui.font) or love.graphics.getFont()
	local text = M.text(notice.key)
	local gw, gh = glyphs.size("xbox", "pad")
	local tw = font:getWidth(text)
	local boxW = gw + 4 + tw + 12
	local boxH = 17
	local vw = ui and ui.virtual and ui.virtual.W or 640
	local boxX = math.floor((vw - boxW) / 2)
	local boxY = math.floor((1 - math.min(1, age / 0.18)) * -4) + 6
	local oldFont = love.graphics.getFont()
	love.graphics.setFont(font)
	drawPanel(boxX, boxY, boxW, boxH, alpha)
	glyphs.draw("xbox", "pad", boxX + 6, boxY + math.floor((boxH - gh) / 2), alpha)
	love.graphics.setColor(0.9294117647058824, 0.9019607843137255, 0.8156862745098039, alpha)
	love.graphics.print(text, boxX + 6 + gw + 4, boxY + math.floor((boxH - font:getHeight()) / 2 + 0.5) - 2)
	love.graphics.setFont(oldFont)
	love.graphics.setColor(1, 1, 1, 1)
end


function M.drawOverlay()
	drawNotice()
	local hintA = M.hintAlpha or 0
	if hintA <= 0 then
		return
	end
	local ctx = state.ctx or bridge.detect()
	if ctx == "game" or ctx == "splash" or ctx == "none" then
		return
	end
	M.drawHintStrip(ctx, hintA)
end

function M.drawGameOverlay()
	local hintA = M.hintAlpha or 0
	if hintA <= 0 and not state.notice then
		return
	end
	local graphics = love.graphics
	graphics.push()
	graphics.origin()
	graphics.translate(globalGet("screenOffsetX") or 0, globalGet("screenOffsetY") or 0)
	local s = globalGet("screenScale") or 1
	graphics.scale(globalGet("screenScaleX") or s, globalGet("screenScaleY") or s)
	graphics.setShader()
	M.drawOverlay()
	graphics.pop()
end

function M.beginDraw()
	marks.beginFrame()
end

function M.mark(group, id, x, y, w, h, extra)
	marks.add(group, id, x, y, w, h, extra)
end


--=============================================================================
-- Settings-page support: input device naming and focus rendering.
--=============================================================================

local function autoSettingsDevice()
	if device.count() > 0 then
		return "pad"
	end
	return "keyboard"
end

local settingsDeviceOverride

function M.settingsDevice()
	if settingsDeviceOverride then
		return settingsDeviceOverride
	end
	return autoSettingsDevice()
end

function M.drawSettingsRowFocus(item, x, y, w, h, clipY, clipH)
	local capturing = capture.active and item
	if capturing then
		capturing = item.kind == "binding"
			and capture.active.action == item.action
			and capture.active.device == item.device
	end
	if M.mode ~= "pad" and not capturing then
		return
	end
	local st = bridge.settingsState()
	if st and st.langDropdownOpen == true and not capturing then
		return
	end
	local focused
	if state.settingsFocus then
		if item == nil then
			focused = false
		else
			focused = item.key == state.settingsFocus
		end
	else
		local gx, gy = cursor.glideTarget()
		focused = y <= gy and gy < y + h and x - 24 <= gx and gx <= x + w + 24
	end
	if not focused and not capturing then
		return
	end
	local alpha = capturing and 0.16 or 0.09 * (M.hintAlpha or 1)
	local top = y + 2
	local bottom = y + h - 2
	if clipY then
		top = math.max(top, clipY)
		bottom = math.min(bottom, clipY + (clipH or h))
	end
	if bottom - top < 3 then
		return
	end
	local graphics = love.graphics
	local oldTest, oldValue = graphics.getStencilTest()
	graphics.setStencilTest()
	local rx = x - 5
	local rw = w + 8
	graphics.setColor(0.24313725490196078, 0.20784313725490197, 0.27450980392156865, alpha)
	graphics.rectangle("fill", rx + 1, top, rw - 2, bottom - top)
	graphics.rectangle("fill", rx, top + 1, rw, bottom - top - 2)
	if oldTest and oldTest ~= "always" then
		graphics.setStencilTest(oldTest, oldValue)
	end
	graphics.setColor(1, 1, 1, 1)
end

function M.drawSettingsOptionFocus(x, y, w, h)
	if M.mode ~= "pad" then
		return
	end
	local gx, gy = cursor.glideTarget()
	if gx < x or x + w < gx or gy < y or y + h <= gy then
		return
	end
	local graphics = love.graphics
	graphics.setColor(0.24313725490196078, 0.20784313725490197, 0.27450980392156865, (M.hintAlpha or 1) * 0.14)
	graphics.rectangle("fill", x + 2, y + 2, w - 4, h - 4)
	graphics.setColor(1, 1, 1, 1)
end


function M.drawBindingValue(item, cx, cy, font, rightX)
	local graphics = love.graphics
	-- Center x for content of width v: rightX, when given, anchors the
	-- content's left edge at rightX + 10; otherwise cx is used as-is.
	local function snapX(v)
		if not rightX then
			return cx
		end
		if rightX - v / 2 >= rightX + 10 then
			return cx
		end
		return rightX + 10 + v / 2
	end
	if capture.active and capture.active.action == item.action and capture.active.device == item.device then
		local secs = math.ceil(capture.remaining())
		local text = M.text(item.device == "pad" and "controls_press_button" or "controls_press_key")
			.. " " .. tostring(secs)
		local pulse = math.sin(now() * 6) * 0.5 + 0.5
		pulse = pulse * 0.45 + 0.55
		graphics.setColor(0.6392156862745098, 0.22745098039215686, 0.22745098039215686, pulse)
		local textW = font:getWidth(text)
		graphics.print(text,
			math.floor(snapX(textW) - textW / 2 + 0.5),
			math.floor(cy - font:getHeight() / 2 + 0.5))
		graphics.setColor(1, 1, 1, 1)
		return
	end
	if item.device ~= "pad" then
		local list = bindings.keyList(item.action) or {}
		local totalW = glyphs.keysWidth(list)
		local _, kh = glyphs.keySize(list[1] or "a")
		if #list == 0 then
			graphics.setColor(0, 0, 0, 0.5)
			local text = M.text("controls_unbound")
			graphics.print(text,
				math.floor(cx - font:getWidth(text) / 2 + 0.5),
				math.floor(cy - font:getHeight() / 2 + 0.5))
		else
			local cx2 = snapX(totalW)
			glyphs.drawKeys(list,
				math.floor(cx2 - totalW / 2 + 0.5),
				math.floor(cy - kh / 2 + 0.5),
				item.fixed and 0.6 or 1)
		end
	else
		local button = bindings.padButton(item.action)
		local style = device.style()
		if button then
			local w, h = glyphs.size(style, button)
			local cx2 = snapX(w)
			glyphs.draw(style, button,
				math.floor(cx2 - w / 2 + 0.5),
				math.floor(cy - h / 2 + 0.5),
				1)
		end
	end
	graphics.setColor(1, 1, 1, 1)
end


function M.settingsItems()
	local items = {}
	local dev = M.settingsDevice()
	items[#items + 1] = {
		kind = "radio",
		key = "ctl_device",
		label = M.text("controls_device"),
		options = {
			{ value = "pad", label = M.text("controls_device_pad") },
			{ value = "keyboard", label = M.text("controls_device_keyboard") },
		},
		get = function()
			return M.settingsDevice()
		end,
		set = function(v)
			if v == "pad" or v == "keyboard" then
				settingsDeviceOverride = v
			end
			capture.cancel()
		end,
	}
	for _, act in ipairs(bindings.ACTIONS) do
		if bindings.available(act.id)
			and ((dev == "pad" and act.pad ~= nil) or (dev ~= "pad" and act.keys)) then
			items[#items + 1] = {
				kind = "binding",
				key = "ctl_" .. dev .. "_" .. act.id,
				label = M.text(dev == "pad" and act.padLabel or act.label),
				action = act.id,
				device = dev,
				fixed = dev == "keyboard" and act.keyFixed or nil,
				activate = function()
					if dev == "keyboard" and act.keyFixed then
						return false
					end
					if capture.active and capture.active.action == act.id then
						capture.cancel()
						return true
					end
					capture.start(act.id, dev)
					return true
				end,
			}
		end
	end
	if dev ~= "pad" then
		items[#items + 1] = {
			kind = "checkbox",
			key = "ctl_key_hints",
			label = M.text("controls_key_hints"),
			get = function()
				return M.keyHints == true
			end,
			set = function(v)
				M.keyHints = v == true
				M.markDirty()
			end,
		}
		if M.macTrackpad() then
			items[#items + 1] = {
				kind = "checkbox",
				key = "ctl_right_click_pin",
				label = M.text("controls_right_click_pin"),
				get = function()
					return M.rightClickPin ~= false
				end,
				set = function(v)
					M.rightClickPin = v == true
					M.markDirty()
				end,
			}
		end
	else
		items[#items + 1] = {
			kind = "checkbox",
			key = "ctl_vibration",
			label = M.text("controls_vibration"),
			get = function()
				return device.vibration ~= false
			end,
			set = function(v)
				device.vibration = v == true
				M.markDirty()
				if device.vibration then
					local spec = RUMBLE.test
					device.vibrate(spec[1], spec[2], spec[3])
				end
			end,
		}
		items[#items + 1] = {
			kind = "slider",
			key = "ctl_cursor_speed",
			label = M.text("controls_cursor_speed"),
			min = 0,
			max = 1,
			step = 0.01,
			padStep = 0.1,
			hidePercent = true,
			get = function()
				return cursor.speed
			end,
			set = function(v)
				cursor.speed = math.max(0, math.min(1, tonumber(v) or 0.5))
				M.markDirty()
			end,
		}
		items[#items + 1] = {
			kind = "radio",
			key = "ctl_glyphs",
			label = M.text("controls_glyphs"),
			options = {
				{ value = "auto", label = M.text("controls_glyphs_auto") },
				{ value = "xbox", label = "Xbox" },
				{ value = "playstation", label = "PlayStation" },
				{ value = "nintendo", label = "Nintendo" },
			},
			get = function()
				return device.styleSetting
			end,
			set = function(v)
				device.styleSetting = v
				M.markDirty()
			end,
		}
	end
	items[#items + 1] = {
		kind = "button",
		key = "ctl_reset",
		tone = "normal",
		label = M.text("controls_reset"),
		set = function()
			capture.cancel()
			if M.settingsDevice() == "pad" then
				bindings.resetPad()
				device.vibration = true
				cursor.speed = 0.5
				device.styleSetting = "auto"
			else
				bindings.resetKeys()
				M.keyHints = false
				M.rightClickPin = true
			end
			M.markDirty()
		end,
	}
	return items
end


function M.leaveSettingsPage()
	capture.cancel()
	settingsDeviceOverride = nil
end

function M.isCapturing()
	return capture.active ~= nil
end

function M.init(data)
	M.load(data)
	device.scan()
	installMouseOverride()
	M.macControlClick()
end

function M.shutdown()
	device.stopVibration()
end

function M._focusTarget(target)
	return focusTarget(target)
end

M._state = state
M._handleButton = handleButton

return M
