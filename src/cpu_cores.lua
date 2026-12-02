-- cpu_cores.lua (reconstructed from LuaJIT bytecode; listing is ground truth)
-- Original: Slotbound-iOS/src/cpu_cores.lua (LuaJIT 2.1, stripped, GC64)
-- Module: Windows-only CPU topology probe. Via FFI it reads the process
--         affinity mask and per-core EfficiencyClass, works out the
--         performance/efficient core masks for known Intel hybrid models,
--         and can pin the process to one mask (state shared via the
--         module-level `state` table; exports at the bottom).

local state = {
	affected = false,
	applied = false,
	enabled = false,
	classes = 0,
	efficientCount = 0,
	performance = 0,
	probed = false,
}

local ffiLib = nil
local kernel32 = nil

-- Load the FFI library once and cache ffi.C in `kernel32`.
-- Returns the cached handle, or nil when unavailable (non-Windows,
-- require/cdef failure). A failed first probe is cached as `false`.
local function loadFFI()
	if kernel32 ~= nil then
		return kernel32 or nil
	end

	kernel32 = false

	if not jit or jit.os ~= "Windows" then
		return nil
	end

	local ok, ffiModule = pcall(require, "ffi")

	if not ok then
		return nil
	end

	ffiLib = ffiModule

	if not pcall(ffiLib.cdef, [[
    typedef struct { uint64_t Mask; uint16_t Group; uint16_t Reserved[3]; } SbCoreGroupAffinity;
    typedef struct {
      uint32_t Relationship; uint32_t Size;
      uint8_t Flags; uint8_t EfficiencyClass; uint8_t Reserved[20]; uint16_t GroupCount;
      SbCoreGroupAffinity GroupMask[1];
    } SbCoreInfo;
    int GetLogicalProcessorInformationEx(int relationship, void* buffer, uint32_t* length);
    void* GetCurrentProcess(void);
    int GetProcessAffinityMask(void* process, uint64_t* processMask, uint64_t* systemMask);
    int SetProcessAffinityMask(void* process, uint64_t mask);
  ]]) then
		return nil
	end

	kernel32 = ffiLib.C

	return kernel32
end

local function envOrNil(name)
	return os and os.getenv and os.getenv(name) or nil
end

local function popcount(value)
	local count = 0

	while value > 0 do
		if value % 2 >= 1 then
			count = count + 1
		end

		value = math.floor(value / 2)
	end

	return count
end

local M = {
	MODELS = {
		[191] = true,
		[183] = true,
		[186] = true,
	},
	MIN_PROCESSORS = 4,
}

-- Extract the CPU model number from a PROCESSOR_IDENTIFIER string,
-- e.g. "Intel64 Family 6 Model 183 Stepping ..." -> 183.
-- Only GenuineIntel family 6 is recognised; anything else -> nil.
function M.modelOf(identifier)
	if type(identifier) ~= "string" or not identifier:find("GenuineIntel", 1, true) then
		return nil
	end

	local family, model = identifier:match("Family (%d+) Model (%d+)")

	if tonumber(family) ~= 6 then
		return nil
	end

	return tonumber(model)
end

-- Split `allMask` by efficiency class of the probed core entries:
-- entries below the maximum class accumulate into the first return value
-- (the mask stored as state.efficient), entries at the maximum class into
-- the "performance" group. Returns:
--   efficientMask, classCount, performanceCount, efficientCount
-- or nil + counts when there is only one class, or when the efficient
-- group has fewer than MIN_PROCESSORS bits set.
function M.efficientMask(entries, allMask)
	local maxClass = nil
	local classesSeen = {}

	for _, entry in ipairs(entries or {}) do
		if maxClass == nil or maxClass < entry.class then
			maxClass = entry.class
		end

		classesSeen[entry.class] = true
	end

	local classCount = 0

	for _ in pairs(classesSeen) do
		classCount = classCount + 1
	end

	if classCount < 2 then
		return nil, classCount, 0, 0
	end

	local efficientMask = 0
	local performanceMask = 0

	for _, entry in ipairs(entries) do
		local overlap = 0
		local bitValue = 1
		local entryMask = entry.mask
		local remainingMask = allMask

		while entryMask > 0 do
			if entryMask % 2 >= 1 and remainingMask % 2 >= 1 then
				overlap = overlap + bitValue
			end

			bitValue = bitValue * 2
			remainingMask = math.floor(remainingMask / 2)
			entryMask = math.floor(entryMask / 2)
		end

		if entry.class >= maxClass then
			performanceMask = performanceMask + overlap
		else
			efficientMask = efficientMask + overlap
		end
	end

	if popcount(efficientMask) < M.MIN_PROCESSORS then
		return nil, classCount, popcount(performanceMask), popcount(efficientMask)
	end

	return efficientMask, classCount, popcount(performanceMask), popcount(efficientMask)
end

-- [?] The Windows FFI path (loadFFI success branch, readCoreEntries,
-- the probe() pcall body and the SetProcessAffinityMask call in set())
-- cannot execute on this Linux toolchain (jit.os ~= "Windows"), so it is
-- reconstructed statement-by-statement from the listing and verified by
-- syntax/constants checks only, not by a runtime behavior test.

-- Query GetLogicalProcessorInformationEx (relationship 0 = processor core)
-- and return a list of { class = ..., mask = ... } for group 0 cores,
-- or nil on any inconsistency.
local function readCoreEntries(kernel)
	local length = ffiLib.new("uint32_t[1]", 0)

	kernel.GetLogicalProcessorInformationEx(0, nil, length)

	if length[0] == 0 or length[0] > 1048576 then
		return nil
	end

	local buffer = ffiLib.new("uint8_t[?]", length[0])

	if kernel.GetLogicalProcessorInformationEx(0, buffer, length) == 0 then
		return nil
	end

	local entries = {}
	local offset = 0

	while offset + 8 <= length[0] do
		local info = ffiLib.cast("SbCoreInfo*", buffer + offset)

		if info.Size == 0 then
			break
		end

		if info.Relationship == 0 then
			if info.GroupCount ~= 1 or info.GroupMask[0].Group ~= 0 then
				return nil
			end

			entries[#entries + 1] = {
				class = tonumber(info.EfficiencyClass),
				mask = tonumber(info.GroupMask[0].Mask),
			}
		end

		offset = offset + info.Size
	end

	return entries
end

-- One-time probe: honour the SLOTBOUND_CPU_STABILITY override
-- ("1" forces on, "0" forces off), read the current affinity mask and
-- core topology, and decide whether this CPU model is affected.
local function probe()
	if state.probed then
		return
	end

	state.probed = true

	local stability = envOrNil("SLOTBOUND_CPU_STABILITY")

	if stability == "1" then
		state.forced = true
	elseif stability == "0" then
		state.forced = false
	end

	if not loadFFI() then
		return
	end

	if not pcall(function()
		local processMask = ffiLib.new("uint64_t[1]")
		local systemMask = ffiLib.new("uint64_t[1]")

		if kernel32.GetProcessAffinityMask(kernel32.GetCurrentProcess(), processMask, systemMask) == 0 then
			return
		end

		local maskValue = tonumber(processMask[0])

		if maskValue <= 0 or maskValue >= 9007199254740992.0 then
			return
		end

		local entries = readCoreEntries(kernel32)

		if not entries then
			return
		end

		state.all = maskValue
		state.efficient, state.classes, state.performance, state.efficientCount = M.efficientMask(entries, maskValue)
	end) then
		state.efficient = nil
		state.all = nil
	end

	local model = M.modelOf(envOrNil("PROCESSOR_IDENTIFIER"))

	state.affected = (model ~= nil and M.MODELS[model] == true) or state.forced == true
end

function M.available()
	probe()

	return state.efficient ~= nil and state.affected == true
end

local function noteText()
	if not state.efficient then
		return "all"
	end

	if state.applied then
		return "efficient:" .. state.efficientCount
	end

	return "all:" .. state.performance .. "+" .. state.efficientCount
end

-- Enable (true) pins the process to the efficient mask, disable (false)
-- restores the full mask; a forced probe result overrides the argument.
-- Publishes the note string as _G.__slotCpuCoresNote and returns
-- state.applied.
function M.set(enable)
	probe()

	if state.forced ~= nil then
		enable = state.forced
	end

	state.enabled = enable == true and M.available()

	if loadFFI() and state.all and state.efficient then
		local mask = enable and state.efficient or state.all
		local ok, result = pcall(function()
			return kernel32.SetProcessAffinityMask(kernel32.GetCurrentProcess(), ffiLib.new("uint64_t", mask)) ~= 0
		end)

		state.applied = enable and ok and result == true
	else
		state.applied = false
	end

	rawset(_G, "__slotCpuCoresNote", noteText())

	return state.applied
end

function M.enabled()
	return state.enabled == true
end

function M.status()
	probe()

	return {
		available = M.available(),
		enabled = state.enabled,
		applied = state.applied,
		performance = state.performance,
		efficient = state.efficientCount,
		classes = state.classes,
		affected = state.affected,
		forced = state.forced,
		note = noteText(),
	}
end

return M
