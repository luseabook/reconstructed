-- safe_lua_table.lua (reconstructed from LuaJIT bytecode; listing is ground truth)
-- Original: Slotbound-iOS/src/data/safe_lua_table.lua (LuaJIT 2.1, stripped, GC64)
-- Module: a deliberately tiny, safe parser for save data. decode() accepts
--         only the literal subset of Lua ("return { ... }" with number /
--         string / boolean / nil literals and nested tables) under strict
--         size, depth and entry limits, so a save file can never smuggle
--         in code or blow up memory. validate() checks an in-memory table
--         against the same limits. No loadstring anywhere.

local DEFAULT_LIMITS = {
	maxTotalStringBytes = 50331648,
	maxStringBytes = 4194304,
	maxEntries = 1000000,
	maxDepth = 64,
	maxSourceBytes = 50331648,
}

local function isFinite(value)
	return value == value and value ~= math.huge and value ~= -math.huge
end

-- Merge caller options over DEFAULT_LIMITS: each known limit must be a
-- finite number >= 1 (it is floored); anything else falls back to the
-- default for that key.
local function resolveLimits(options)
	local limits = {}

	for key, default in pairs(DEFAULT_LIMITS) do
		local value = type(options) == "table" and tonumber(options[key]) or nil

		limits[key] = value and isFinite(value) and value >= 1 and math.floor(value) or default
	end

	return limits
end

-- Parse `source` (already size-checked by decode) with resolved `limits`.
-- Grammar: [BOM] "return" <table literal> and nothing else.
local function parse(source, limits)
	local pos = 1
	local length = #source
	local totalStringBytes = 0
	local entryCount = 0

	local function fail(message)
		error(message, 0)
	end

	local function skipWhitespace()
		local byte = source:byte(pos)

		if byte ~= 32 and byte ~= 9 and byte ~= 10 and byte ~= 13 and byte ~= 11 and byte ~= 12 then
			return
		end

		local _, endPos = source:find("^[ \t\r\n\011\012]*", pos)

		pos = (endPos or pos - 1) + 1
	end

	local function expect(text)
		skipWhitespace()

		if source:sub(pos, pos + #text - 1) ~= text then
			fail("expected " .. text)
		end

		pos = pos + #text
	end

	-- Account a decoded string against the per-string and total budgets.
	local function trackString(text)
		totalStringBytes = totalStringBytes + #text

		if limits.maxStringBytes < #text or limits.maxTotalStringBytes < totalStringBytes then
			fail("string limit exceeded")
		end

		return text
	end

	local ESCAPES = {
		f = "\f",
		v = "\v",
		b = "\b",
		a = "\a",
		n = "\n",
		["'"] = "'",
		['"'] = '"',
		["\\"] = "\\",
		r = "\r",
		t = "\t",
	}

	local parseString
	local parseTable
	local parseValue

	-- Parse a quoted string starting at pos (pos points at the quote).
	parseString = function(quote)
		local pattern = source:sub(pos, pos) == '"' and '["\\\r\n]' or "['\\\r\n]"
		local closePos = source:find(pattern, pos + 1)

		-- Fast path: no escapes or line breaks before the closing quote.
		if closePos and source:sub(closePos, closePos) == quote then
			local result = trackString(source:sub(pos + 1, closePos - 1))

			pos = closePos + 1

			return result
		end

		local parts = {}
		local decodedLength = 0

		pos = pos + 1

		while pos <= length do
			local startPos = pos
			local nextPos = source:find(pattern, pos) or length + 1

			pos = nextPos

			local chunk = source:sub(startPos, nextPos - 1)

			decodedLength = decodedLength + #chunk

			if limits.maxStringBytes < decodedLength then
				fail("string limit exceeded")
			end

			parts[#parts + 1] = chunk

			local char = source:sub(pos, pos)

			if char == quote then
				pos = pos + 1

				return trackString(table.concat(parts))
			end

			if char ~= "\\" then
				fail("unterminated string")
			end

			pos = pos + 1

			local esc = source:sub(pos, pos)
			local decoded

			if ESCAPES[esc] then
				pos = pos + 1
				decoded = ESCAPES[esc]
			elseif esc:match("%d") then
				local digits = source:match("^(%d%d?%d?)", pos)
				local code = tonumber(digits)

				if code > 255 then
					fail("invalid decimal escape")
				end

				decoded = string.char(code)
				pos = pos + #digits
			elseif esc == "x" then
				local hex = source:sub(pos + 1, pos + 2)

				if not hex:match("^%x%x$") then
					fail("invalid hexadecimal escape")
				end

				decoded = string.char(tonumber(hex, 16))
				pos = pos + 3
			elseif esc == "z" then
				pos = pos + 1
				skipWhitespace()
				decoded = ""
			elseif esc == "\r" or esc == "\n" then
				pos = pos + 1

				local following = source:sub(pos, pos)

				if (following == "\r" or following == "\n") and following ~= esc then
					pos = pos + 1
				end

				decoded = "\n"
			else
				fail("invalid string escape")
			end

			decodedLength = decodedLength + #decoded

			if limits.maxStringBytes < decodedLength then
				fail("string limit exceeded")
			end

			parts[#parts + 1] = decoded
		end

		fail("unterminated string")
	end

	parseTable = function(depth)
		if limits.maxDepth < depth then
			fail("table depth limit exceeded")
		end

		expect("{")

		local result = {}
		local arrayIndex = 1

		skipWhitespace()

		while source:sub(pos, pos) ~= "}" do
			entryCount = entryCount + 1

			if limits.maxEntries < entryCount then
				fail("table entry limit exceeded")
			end

			local key, value

			if source:sub(pos, pos) ~= "[" then
				key = arrayIndex
				arrayIndex = arrayIndex + 1
				value = parseValue(depth + 1)
			else
				pos = pos + 1
				key = parseValue(depth + 1)

				if type(key) ~= "number" and type(key) ~= "string" and type(key) ~= "boolean" then
					fail("invalid table key")
				end

				expect("]")
				expect("=")
				value = parseValue(depth + 1)
			end

			result[key] = value

			skipWhitespace()

			if source:sub(pos, pos) == "," then
				pos = pos + 1
				skipWhitespace()
			elseif source:sub(pos, pos) ~= "}" then
				fail("expected table separator")
			end
		end

		pos = pos + 1

		return result
	end

	parseValue = function(depth)
		skipWhitespace()

		local first = source:sub(pos, pos)

		if first == "{" then
			return parseTable(depth)
		end

		if first == '"' or first == "'" then
			return parseString(first)
		end

		if source:sub(pos, pos + 3) == "true" then
			pos = pos + 4

			return true
		end

		if source:sub(pos, pos + 4) == "false" then
			pos = pos + 5

			return false
		end

		if source:sub(pos, pos + 2) == "nil" then
			pos = pos + 3

			return nil
		end

		local text = source:match("^%-?%d+%.?%d*[eE][%+%-]?%d+", pos) or source:match("^%-?%d+%.?%d*", pos)

		if not text then
			fail("non-literal value is not allowed")
		end

		local number = tonumber(text)

		if not number or not isFinite(number) then
			fail("invalid or non-finite number")
		end

		pos = pos + #text

		return number
	end

	if source:sub(1, 3) == "﻿" then
		pos = 4
	end

	expect("return")

	if source:sub(pos, pos):match("[%w_]") then
		fail("invalid return token")
	end

	local result = parseValue(1)

	if type(result) ~= "table" then
		fail("save root must be a table")
	end

	skipWhitespace()

	if pos <= length then
		fail("trailing save data")
	end

	return result
end

local M = {}

function M.decode(data, options)
	if type(data) ~= "string" or data == "" then
		return nil, "empty save data"
	end

	local limits = resolveLimits(options)

	if limits.maxSourceBytes < #data then
		return nil, "save source limit exceeded"
	end

	if data:byte(1) == 27 then
		return nil, "Lua bytecode is not allowed"
	end

	local ok, result = pcall(parse, data, limits)

	if not ok then
		return nil, tostring(result)
	end

	return result
end

function M.validate(value, options)
	if type(value) ~= "table" then
		return false, "save root must be a table"
	end

	local limits = resolveLimits(options)
	local seen = {}
	local totalStringBytes = 0
	local entryCount = 0

	local function check(item, depth)
		local itemType = type(item)

		if itemType == "number" then
			return isFinite(item)
		end

		if itemType == "string" then
			totalStringBytes = totalStringBytes + #item

			return #item <= limits.maxStringBytes and totalStringBytes <= limits.maxTotalStringBytes
		end

		if itemType == "boolean" or itemType == "nil" then
			return true
		end

		if itemType ~= "table" or limits.maxDepth < depth or seen[item] or getmetatable(item) ~= nil then
			return false
		end

		seen[item] = true

		for key, subValue in next, item do
			entryCount = entryCount + 1

			local keyType = type(key)

			if limits.maxEntries < entryCount or (keyType ~= "number" and keyType ~= "string" and keyType ~= "boolean") or not check(key, depth + 1) or not check(subValue, depth + 1) then
				return false
			end
		end

		seen[item] = nil

		return true
	end

	if not check(value, 1) then
		return false, "invalid save value or data limit exceeded"
	end

	return true
end

return M
