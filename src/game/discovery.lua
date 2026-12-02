-- discovery.lua (reconstructed from LuaJIT bytecode, stripped/GC64; listing is ground truth)
-- Original: Slotbound-iOS/src/game/discovery.lua
-- Module: discovery/codex tracker. Records which units, enemies, items and cores the
-- player has encountered, supports codex visibility flags, and can serialize/load
-- that state. observe(dt) periodically scans the global battlefield/ui state.

if jit then
	jit.off(true, true)
end

local M = {}

local categories = {
	"units",
	"enemies",
	"items",
	"cores",
}

-- Symbols that count as real (discoverable) units.
local baseSymbols = {
	S = true,
	A = true,
	W = true,
	Joker = true,
	J = true,
	H = true,
	D = true,
	M = true,
}

local OBSERVE_INTERVAL = 0.25

local seen = {}
local elapsed = 0
local visibility = {}

function M.reset()
	visibility = {}
	seen = {}

	for _, category in ipairs(categories) do
		seen[category] = {}
	end

	elapsed = 0
end

M.reset()

local function mark(category, key)
	if key == nil or key == "" then
		return
	end

	seen[category][tostring(key)] = true
end

function M.seen(category, key)
	if category == "enemies" then
		key = M.enemyKey(key)
	end

	return key ~= nil and seen[category] ~= nil and seen[category][tostring(key)] == true
end

function M.size(category)
	local count = 0

	for _ in pairs(seen[category] or {}) do
		count = count + 1
	end

	return count
end

function M.unitKey(sym, grade, rank, subclass)
	if sym == "Joker" then
		sym = "J"
	end

	if (tonumber(rank) or 1) <= 1 then
		if sym == "J" then
			return "R1:J"
		end

		return "R1:" .. tostring(sym) .. ":" .. tostring(grade or "normal")
	end

	return subclass ~= nil and "S:" .. tostring(subclass) or nil
end

-- Enemy display names that map onto a different canonical key.
local enemyAliases = {
	Orc_War_Chief = "Orc War Chief",
	MiniWolfRider = "Goblin Rider",
	["Twin Star Lords 2"] = "Twin Star Lords",
	MiniOrc = "Orc",
	MiniGoblinThief = "GoblinThief",
	DeceiverForm2 = "Deceiver",
	MiniGoblin = "Goblin",
	["Goblin Thief"] = "GoblinThief",
	["Deceiver Form2"] = "Deceiver",
	GoblinTheif = "GoblinThief",
}

function M.enemyKey(name)
	if type(name) ~= "string" then
		return nil
	end

	local key = (name:match("%(([^()]+)%)%s*$") or name:match("^%b()%s+([%w%s]+)$") or name):match("^%s*(.-)%s*$")

	if key == "" then
		return nil
	end

	if enemyAliases[key] then
		return enemyAliases[key]
	end

	for _, aliasKey in ipairs(require("src.data.language").enemyNameAliasKeys[key] or {}) do
		-- Pattern bytes are [\128-\255] in the original (non-ASCII check).
		if not aliasKey:find("[\128-\255]") then
			return enemyAliases[aliasKey] or aliasKey
		end
	end

	return key
end

function M.unit(unit)
	if type(unit) ~= "table" or unit.isSummon or unit.isShadowMinion or unit.isUndyingSoul or not baseSymbols[unit.sym] then
		return
	end

	mark("units", M.unitKey(unit.sym, unit.grade, unit.rank, unit.subclass))
end

function M.enemy(name)
	mark("enemies", M.enemyKey(name))
end

function M.enemySpawn(battlefield, enemy)
	if type(battlefield) ~= "table" or battlefield.sandboxMode or type(enemy) ~= "table" then
		return false
	end

	local key = M.enemyKey(enemy.kind or enemy.skin)

	if not key then
		return false
	end

	mark("enemies", key)

	if visibility["enemy:" .. key] == false then
		visibility["enemy:" .. key] = nil
	end

	return true
end

function M.item(item)
	if type(item) == "table" then
		mark("items", item.id or type(item.def) == "table" and item.def.id or nil)
	elseif type(item) == "string" then
		mark("items", item)
	end
end

function M.core(core)
	if type(core) ~= "table" then
		return
	end

	local def = type(core.def) == "table" and core.def or core

	mark("cores", core.key or def.key)
	mark("cores", core.id or def.id)
end

function M.observe(dt)
	elapsed = elapsed + (tonumber(dt) or 0)

	if elapsed < OBSERVE_INTERVAL then
		return
	end

	elapsed = 0

	if rawget(_G, "phase") == "menu" then
		return
	end

	local battlefield = rawget(_G, "battlefield")

	if type(battlefield) == "table" then
		if battlefield.sandboxMode then
			return
		end

		for _, unit in ipairs(battlefield.rosterUnits or {}) do
			M.unit(unit)
		end

		for _, unit in ipairs(battlefield.allies or {}) do
			M.unit(unit)
		end

		local classSelect = battlefield.classSelect

		if type(classSelect) == "table" and type(classSelect.options) == "table" then
			local ru = type(classSelect.ru) == "table" and classSelect.ru or {}
			local targetRank = tonumber(classSelect.targetRank) or 2

			for _, option in ipairs(classSelect.options) do
				if type(option) == "table" then
					if targetRank <= 1 then
						M.unit({
							sym = option.sym or ru.sym,
							grade = option.grade or ru.grade,
							rank = 1,
						})
					elseif option.id ~= nil then
						mark("units", M.unitKey(ru.sym, ru.grade, targetRank, option.id))
					end
				end
			end
		end

		for _, enemy in ipairs(battlefield.enemies or {}) do
			M.enemySpawn(battlefield, enemy)
		end
	end

	local ui = rawget(_G, "ui")

	if type(ui) == "table" then
		for _, offer in pairs(type(ui._itemOffers) == "table" and ui._itemOffers or {}) do
			M.item(offer)
		end

		for key, value in pairs(type(ui._itemPurchased) == "table" and ui._itemPurchased or {}) do
			if type(key) == "string" then
				M.item(key)
			end

			M.item(value)
		end

		local coreSelect = ui._coreSelect

		if type(coreSelect) == "table" and coreSelect.active then
			for _, offer in pairs(type(coreSelect.offers) == "table" and coreSelect.offers or {}) do
				M.core(offer)
			end
		end
	end

	local coresModule = package.loaded["src.game.cores"]

	if coresModule and coresModule.getActive then
		local ok, active = pcall(coresModule.getActive)

		for _, core in ipairs(ok and active or {}) do
			M.core(core)
		end
	end
end

local function codexKey(entry)
	if type(entry) ~= "table" or entry.id == nil then
		return nil
	end

	if entry.kind == "unit" then
		return "unit:" .. M.unitKey(entry.sym, entry.grade, entry.rank, entry.id)
	elseif entry.kind == "enemy" or entry.kind == "item" or entry.kind == "core" or entry.kind == "stone" or entry.kind == "option" then
		return entry.kind .. ":" .. tostring(entry.id)
	end
end

function M.codexVisibility(entry)
	local key = codexKey(entry)

	return key and visibility[key]
end

function M.setCodexVisibility(entry, value)
	local key = codexKey(entry)

	if not key or type(value) ~= "boolean" then
		return false
	end

	visibility[key] = value

	return true
end

function M.serialize()
	local out = {
		codexVisibility = {},
	}

	for key, value in pairs(visibility) do
		out.codexVisibility[key] = value
	end

	for _, category in ipairs(categories) do
		local entries = {}

		for key in pairs(seen[category]) do
			entries[key] = true
		end

		out[category] = entries
	end

	return out
end

function M.load(data)
	M.reset()

	if type(data) ~= "table" then
		return
	end

	for key, value in pairs(type(data.codexVisibility) == "table" and data.codexVisibility or {}) do
		if type(key) == "string" and type(value) == "boolean" then
			local prefix, rest = key:match("^(%a+):(.+)$")

			if rest and (prefix == "unit" or prefix == "enemy" or prefix == "item" or prefix == "core" or prefix == "stone" or prefix == "option") then
				if prefix == "enemy" then
					key = prefix .. ":" .. (M.enemyKey(rest) or rest)
				end

				visibility[key] = value
			end
		end
	end

	for _, category in ipairs(categories) do
		for key, value in pairs(type(data[category]) == "table" and data[category] or {}) do
			if type(key) == "string" and value == true then
				local resolved = category == "enemies" and M.enemyKey(key) or key

				if resolved then
					seen[category][resolved] = true
				end
			end
		end
	end
end

return M
