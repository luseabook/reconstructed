-- presentation_pacer.lua (reconstructed from LuaJIT bytecode, stripped/GC64)
-- Original: Slotbound-iOS/src/presentation_pacer.lua
-- Replaces love.run with a presentation pacer: probes the monitor refresh
-- rate, tracks focus/hidden/vsync state, picks a target presentation rate
-- (foreground refresh, background/hidden rates from env, optional frame
-- cap) and sleeps the frame remainder -- either with the legacy
-- elapsed-based sleep or with a capped schedule anchored at capDueAt.
-- The full-featured run loop is installed on Windows; other platforms get
-- the legacy loop (vsync-paced, 1ms idle sleep, frame cap via the capped
-- schedule).

local DEFAULT_HZ = 60
local MIN_HZ = 30
local MAX_HZ = 1000
local MIN_SLEEP = 0.001
local FRAME_CAPS = { 60, 120, 144, 240 }
local FRAME_CAP_MARGIN = 2 -- a cap only counts if it is at least 2 Hz clear of the compared rate

local state = {
	vsync = true,
	hidden = false,
	focused = true,
	presentSuppressed = false,
	lastSleepSeconds = 0,
	refreshKnown = false,
	installed = false,
	lastPresentSeconds = 0,
	lastDrawSeconds = 0,
	lastUpdateSeconds = 0,
	lastEventSeconds = 0,
	refreshHz = DEFAULT_HZ,
	lastTargetHz = DEFAULT_HZ,
}

local M = {}

local function safeCall(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end

	local ok, a, b, c = pcall(fn, ...)

	if ok then
		return a, b, c
	end

	return nil
end

local function isWindows(api)
	if jit and jit.os == "Windows" then
		return true
	end

	local system = api and api.system

	return system and system.getOS and safeCall(system.getOS) == "Windows"
end

local function now(api)
	local timer = api and api.timer

	return timer and timer.getTime and safeCall(timer.getTime) or os.clock()
end

function M.refresh()
	local api = state.loveApi or love

	if not api or not api.window or not api.window.getMode then
		return
	end

	local _, _, flags = safeCall(api.window.getMode)
	local hz = type(flags) == "table" and tonumber(flags.refreshrate) or nil

	if hz and MIN_HZ <= hz and hz <= MAX_HZ then
		state.refreshHz = hz
		state.refreshKnown = true
	end

	local vsync = type(flags) == "table" and flags.vsync or nil

	if vsync == nil and api.window.getVSync then
		vsync = safeCall(api.window.getVSync)
	end

	if vsync ~= nil then
		if type(vsync) ~= "boolean" then
			state.vsync = (tonumber(vsync) or 0) ~= 0
		else
			state.vsync = vsync
		end
	end
end

function M.monitorHz()
	return state.refreshKnown and state.refreshHz or nil
end

function M.frameCaps(cap)
	cap = tonumber(cap)

	local result = {}

	for _, hz in ipairs(FRAME_CAPS) do
		if not cap or cap > hz + FRAME_CAP_MARGIN then
			result[#result + 1] = hz
		end
	end

	return result
end

function M.frameCapValue(cap)
	cap = tonumber(cap)

	for _, hz in ipairs(FRAME_CAPS) do
		if cap == hz then
			return hz
		end
	end

	return nil
end

function M.setFrameCap(cap)
	state.frameCap = M.frameCapValue(cap)
	state.capDueAt = nil

	return state.frameCap
end

function M.getFrameCap()
	return state.frameCap
end

-- The frame cap if it actually binds (below the known refresh rate).
local function effectiveFrameCap()
	if not state.frameCap then
		return nil
	end

	if state.refreshKnown and state.refreshHz <= state.frameCap + FRAME_CAP_MARGIN then
		return nil
	end

	return state.frameCap
end

local function parseEnvHz(name, default)
	local raw = os and os.getenv and os.getenv(name)
	local value = tonumber(raw or "")

	if value and value > 0 then
		return value
	end

	if raw == "0" then
		return nil
	end

	return default
end

local legacySleep = os and os.getenv and os.getenv("SLOTBOUND_PACER_LEGACY_SLEEP") == "1" or false
local backgroundHz = parseEnvHz("SLOTBOUND_PACER_BG_HZ", nil)
local hiddenHz = parseEnvHz("SLOTBOUND_PACER_HIDDEN_HZ", 20)

local function windowState(api)
	if not (api and api.window) then
		return true, false, false
	end

	local window = api.window
	local focused = true

	if window.hasFocus then
		local ok, result = pcall(window.hasFocus)

		if ok then
			focused = result == true
		end
	end

	local hidden = false

	if window.isMinimized then
		local ok, result = pcall(window.isMinimized)

		if ok and result == true then
			hidden = true
		end
	end

	if not hidden and window.isVisible then
		local ok, result = pcall(window.isVisible)

		if ok and result == false then
			hidden = true
		end
	end

	return focused, hidden, state.vsync ~= false
end

-- Returns targetHz, sleepFlag, useCappedSchedule (third value only set when
-- the frame-cap schedule applies).
local function chooseTarget(api)
	local focused, hidden, vsync = windowState(api)

	state.focused, state.hidden, state.vsync = focused, hidden, vsync

	local foregroundHz = math.max(MIN_HZ, tonumber(state.refreshHz) or DEFAULT_HZ)
	-- [?] the called upvalue is identified as effectiveFrameCap by semantics
	-- (same helper the legacy loop and getStatus use); the listing only
	-- shows a 0-arg call returning a Hz value or nil.
	local cap = (not hidden and effectiveFrameCap()) or nil

	if cap and (focused or not backgroundHz or cap < backgroundHz) then
		return cap, true, true
	end

	if focused then
		return foregroundHz, not vsync
	end

	local idleHz = (hidden and hiddenHz) or backgroundHz

	if not idleHz then
		return foregroundHz, not vsync
	end

	return idleHz, true
end

local function sleepLegacy(api, frameStart, targetHz, presented)
	if not api or not api.timer or not api.timer.sleep then
		state.lastSleepSeconds = 0

		return
	end

	local budget = 1 / math.max(1, tonumber(targetHz) or DEFAULT_HZ)
	local elapsed = math.max(0, now(api) - frameStart)
	local remaining = budget - elapsed

	if remaining > 0 or legacySleep then
		local sleepSeconds = remaining

		if sleepSeconds < MIN_SLEEP then
			sleepSeconds = MIN_SLEEP
		end

		state.lastSleepSeconds = sleepSeconds
		api.timer.sleep(sleepSeconds)

		return
	end

	if presented then
		state.lastSleepSeconds = 0

		return
	end

	state.lastSleepSeconds = MIN_SLEEP
	api.timer.sleep(MIN_SLEEP)
end

local function sleepCapped(api, frameStart, targetHz, presented)
	if not api or not api.timer or not api.timer.sleep then
		state.lastSleepSeconds = 0

		return
	end

	local period = 1 / targetHz
	local currentTime = now(api)
	local due = (state.capDueAt or frameStart) + period

	if currentTime - due > period then
		due = currentTime
	end

	if due - currentTime > 2 * period then
		due = currentTime + period
	end

	state.capDueAt = due

	local sleepSeconds = due - currentTime

	if sleepSeconds > 0 then
		state.lastSleepSeconds = sleepSeconds
		api.timer.sleep(sleepSeconds)
	elseif presented then
		state.lastSleepSeconds = 0
	else
		state.lastSleepSeconds = MIN_SLEEP
		api.timer.sleep(MIN_SLEEP)
	end
end

local function installNewRun(api)
	api.run = function()
		if api.load then
			api.load(api.arg.parseGameArguments(arg), arg)
		end

		if api.timer then
			api.timer.step()
		end

		local dt = 0

		return function()
			local frameStart = now(api)
			local targetHz, sleepFlag, useCapped = chooseTarget(api)
			local wasHidden = state.hidden

			if api.event then
				api.event.pump()

				for name, a1, a2, a3, a4, a5, a6 in api.event.poll() do
					if name == "quit" and (not api.quit or not api.quit()) then
						return a1 or 0
					end

					api.handlers[name](a1, a2, a3, a4, a5, a6)
				end
			end

			local eventTime = now(api)

			if api.timer then
				dt = api.timer.step()
			end

			if api.update then
				api.update(dt)
			end

			local updateTime = now(api)

			state.presentSuppressed = false

			local drawTime = updateTime
			local presented = false

			if wasHidden then
				state.presentSuppressed = true
			elseif api.graphics and api.graphics.isActive() then
				api.graphics.origin()
				api.graphics.clear(api.graphics.getBackgroundColor())

				if api.draw then
					api.draw()
				end

				drawTime = now(api)

				api.graphics.present()

				presented = true
			else
				state.presentSuppressed = true
			end

			local endTime = now(api)

			state.lastEventSeconds = eventTime - frameStart
			state.lastUpdateSeconds = updateTime - eventTime
			state.lastDrawSeconds = drawTime - updateTime
			state.lastPresentSeconds = endTime - drawTime
			state.lastTargetHz = targetHz

			if not useCapped then
				state.capDueAt = nil

				if sleepFlag or not presented then
					sleepLegacy(api, frameStart, targetHz, presented)
				else
					state.lastSleepSeconds = 0
				end
			else
				sleepCapped(api, frameStart, targetHz, presented)
			end
		end
	end
end

local function installLegacyRun(api)
	api.run = function()
		if api.load then
			api.load(api.arg.parseGameArguments(arg), arg)
		end

		if api.timer then
			api.timer.step()
		end

		local dt = 0

		return function()
			local frameStart = now(api)

			if api.event then
				api.event.pump()

				for name, a1, a2, a3, a4, a5, a6 in api.event.poll() do
					if name == "quit" and (not api.quit or not api.quit()) then
						return a1 or 0
					end

					api.handlers[name](a1, a2, a3, a4, a5, a6)
				end
			end

			if api.timer then
				dt = api.timer.step()
			end

			if api.update then
				api.update(dt)
			end

			local presented = false

			if api.graphics and api.graphics.isActive() then
				api.graphics.origin()
				api.graphics.clear(api.graphics.getBackgroundColor())

				if api.draw then
					api.draw()
				end

				api.graphics.present()

				presented = true
			end

			local cap = effectiveFrameCap()

			if not cap then
				state.capDueAt = nil

				if api.timer then
					api.timer.sleep(MIN_SLEEP)
				end
			else
				sleepCapped(api, frameStart, cap, presented)
			end
		end
	end
end

function M.getStatus()
	local status = {
		knownBlockedRenderer = false,
		fallbackActivated = false,
	}

	status.installed = state.installed
	status.active = state.installed and isWindows(state.loveApi or love)
	status.refreshHz = state.refreshHz
	status.frameCap = state.frameCap
	status.frameCapActive = effectiveFrameCap() ~= nil
	status.lastSleepSeconds = state.lastSleepSeconds
	status.presentSuppressed = state.presentSuppressed
	status.foregroundRefreshHz = state.refreshHz
	status.focused = state.focused
	status.hidden = state.hidden
	status.vsync = state.vsync
	status.targetHz = state.lastTargetHz
	status.eventSeconds = state.lastEventSeconds
	status.updateSeconds = state.lastUpdateSeconds
	status.drawSeconds = state.lastDrawSeconds
	status.presentSeconds = state.lastPresentSeconds

	return status
end

function M.getBackgroundRefreshHz()
	return backgroundHz
end

function M.getHiddenRefreshHz()
	return hiddenHz
end

function M.adjustVSyncForMode(api, mode)
	return mode
end

function M.install(api)
	if state.installed then
		return true
	end

	state.loveApi = api or love

	if not state.loveApi then
		return false
	end

	state.installed = true

	M.refresh()

	if isWindows(state.loveApi) then
		installNewRun(state.loveApi)
	else
		installLegacyRun(state.loveApi)
	end

	return true
end

return M
