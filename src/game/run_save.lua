-- run_save.lua (reconstructed from LuaJIT bytecode, stripped/GC64)
-- Original: Slotbound-iOS/src/game/run_save.lua
-- Module: builds and normalizes per-run save snapshots. Provides a
--   serializable deep-copy (drops runtime-only fields, non-finite numbers
--   and cycles, renames one legacy subclass), integer clamping, and
--   item-shop offer capture/restore helpers.

if jit then
	jit.off(true, true)
end

-- Legacy subclass name rewritten wherever it appears as a string
-- value or table key during the copy.
local STRING_RENAME = {
	["오딘"] = "템플러",
}

-- Subclass names that, on a "W" symbol, trigger the MiniSwordMan
-- sprite/name fix-up at the end of the copy.
local SWORD_SUBCLASSES = {
	["스카우트"] = true,
	["스펙터"] = true,
	["크루세이더"] = true,
	["라이스"] = true,
	["베일"] = true,
}

-- Runtime-only fields that must not be persisted.
local DROP_KEYS = {
	spawnHold = true,
	spawnVFX = true,
	customImage = true,
	allyRef = true,
	awakeningModal = true,
	_awakeningDamage = true,
	_awakeningBattle = true,
	_awakening = true,
	_laneMemo = true,
	_groundMemo = true,
	_assetMemo = true,
	area = true,
	target = true,
	attackTarget = true,
	_held = true,
	lift = true,
	promoteVis = true,
	firstSpawnSheetFx = true,
}

local M = {
	VERSION = 1,
}

-- Deep-copy a value keeping only save-safe data. Strings are passed
-- through STRING_RENAME, nil/booleans are kept, non-finite numbers and
-- unsupported types become nil, tables are copied recursively (depth
-- limit 24, cycles dropped). Keys that are neither number nor string
-- are dropped, as are DROP_KEYS entries and any string key starting
-- with "_ui". A renamed key never overwrites an existing field.
local function copyValue(value, seen, depth)
	local valueType = type(value)

	if valueType == "string" then
		return STRING_RENAME[value] or value
	end

	if valueType == "nil" or valueType == "boolean" then
		return value
	end

	if valueType == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			return nil
		end

		return value
	end

	if valueType ~= "table" or depth > 24 then
		return nil
	end

	if seen[value] then
		return nil
	end

	seen[value] = true

	local out = {}

	for key, fieldValue in pairs(value) do
		local keyType = type(key)
		local drop = keyType ~= "number" and keyType ~= "string"

		if keyType == "string" then
			drop = DROP_KEYS[key] == true or key:match("^_ui") ~= nil
		end

		if not drop then
			local copied = copyValue(fieldValue, seen, depth + 1)
			local newKey = STRING_RENAME[key] or key

			if copied ~= nil and (newKey == key or value[newKey] == nil) then
				out[newKey] = copied
			end
		end
	end

	seen[value] = nil

	if out.sym == "W" and (SWORD_SUBCLASSES[out.subclass] or SWORD_SUBCLASSES[out.subclassName] or SWORD_SUBCLASSES[out.subclassKey]) then
		local rank = tonumber(out.rank or out.star or 1) or 1
		local sword = rank >= 3 and "MiniSwordMan03" or rank >= 2 and "MiniSwordMan02" or "MiniSwordMan"

		out.subclassKey = sword
		out.subclass = sword
		out.subclassName = rank >= 3 and "기사" or rank >= 2 and "병사" or "전사"
	end

	if (out.subclass == "CrownRevenant" or out.subclassKey == "CrownRevenant") and (out.subclassName == "레버넌트" or out.subclassName == "Revenant" or out.subclassName == "레버넌트 (Revenant)") then
		out.subclassName = "타이탄"
	end

	return out
end

-- Coerce value to an integer clamped to [minValue, maxValue] (either
-- bound may be nil); returns fallback when value is not a number.
local function clampInt(value, minValue, maxValue, fallback)
	local number = tonumber(value)

	if not number then
		return fallback
	end

	number = math.floor(number)

	if minValue then
		number = math.max(minValue, number)
	end

	if maxValue then
		number = math.min(maxValue, number)
	end

	return number
end

function M.copySerializable(value)
	return copyValue(value, {}, 0)
end

-- Snapshot the item shop offers of a run state as plain ids.
function M.captureItemShop(state)
	if not state or type(state._itemOffers) ~= "table" then
		return nil
	end

	local offers = {}

	for index, offer in pairs(state._itemOffers) do
		if type(index) == "number" and type(offer) == "table" then
			offers[index] = offer.id or offer.key
		end
	end

	return {
		offers = offers,
		cycleId = state._itemOfferCycleId,
		rerollCost = state._itemRerollCost,
	}
end

-- Restore item shop offers saved by captureItemShop back into a state.
function M.restoreItemShop(state, data)
	state._itemRerollCost = nil
	state._itemOfferCycleId = nil
	state._itemOffers = nil

	if type(data) ~= "table" or type(data.offers) ~= "table" then
		return
	end

	local item = require("src.game.item")
	local offers = {}

	for index, id in pairs(data.offers) do
		if type(index) == "number" and index >= 1 and index <= 3 and index == math.floor(index) then
			offers[index] = item.getById(id)
		end
	end

	state._itemOffers = offers

	local cycleId = tonumber(data.cycleId)
	local rerollCost = tonumber(data.rerollCost)

	state._itemOfferCycleId = cycleId and math.max(0, math.floor(cycleId)) or nil
	state._itemRerollCost = rerollCost and math.max(0, math.floor(rerollCost)) or nil
end

-- Build a fresh snapshot; returns nil when stage is not a valid number.
function M.make(stage, difficulty, wave, state)
	local stageValue = clampInt(stage, 1, nil, nil)

	if not stageValue then
		return nil
	end

	return {
		version = M.VERSION,
		stage = stageValue,
		difficulty = clampInt(difficulty, 1, 3, 1),
		wave = clampInt(wave, 1, nil, 1),
		savedAt = os and os.time and os.time() or 0,
		state = M.copySerializable(state or {}),
	}
end

-- Validate and normalize a snapshot table; expectedStage, when given,
-- must agree with the snapshot's own stage.
function M.normalizeSnapshot(snapshot, expectedStage)
	if type(snapshot) ~= "table" then
		return nil
	end

	local stageValue = clampInt(snapshot.stage or expectedStage, 1, nil, nil)

	if not stageValue then
		return nil
	end

	if expectedStage and stageValue ~= clampInt(expectedStage, 1, nil, stageValue) then
		return nil
	end

	local stateCopy = M.copySerializable(snapshot.state or {})

	if type(stateCopy) ~= "table" then
		return nil
	end

	return {
		version = clampInt(snapshot.version, 1, M.VERSION, M.VERSION),
		stage = stageValue,
		difficulty = clampInt(snapshot.difficulty, 1, 3, 1),
		wave = clampInt(snapshot.wave, 1, nil, 1),
		savedAt = clampInt(snapshot.savedAt, 0, nil, 0),
		state = stateCopy,
	}
end

-- Normalize a map of slot key -> snapshot, keyed by validated stage.
function M.normalizeSlots(slots)
	local result = {}

	if type(slots) ~= "table" then
		return result
	end

	for key, snapshot in pairs(slots) do
		local stageValue = clampInt(key, 1, nil, nil)

		if stageValue then
			local normalized = M.normalizeSnapshot(snapshot, stageValue)

			if normalized then
				result[stageValue] = normalized
			end
		end
	end

	return result
end

return M
