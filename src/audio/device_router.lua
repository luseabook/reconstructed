-- src/audio/device_router.lua (LuaJIT 2.1, stripped, GC64 — reconstructed)
-- 模块作用: Windows 下的音频输出跟随器。主线程部分维护状态、经 love.thread
--           通道与工作线程通信; 工作线程 (M._worker) 用 FFI/COM 枚举默认
--           音频端点, 设备变化时通过 OpenAL ALC_SOFT_reopen_device 让游戏
--           的音频输出跟随系统默认设备切换 (带节流/退避/预算限制)。

local CONFIG = {
	budgetWindow = 60,
	budgetCount = 6,
	cooldown = 2,
	settle = 0.6,
	poll = 1
}

-- 主 chunk 里的两个独立数字 local (清单中与 CONFIG 分开出现):
local UPDATE_INTERVAL = 1 -- [?] update() 的累积计时阈值, 与 CONFIG.poll 同为 1
local STOP_TIMEOUT = 2 -- shutdown() 等待工作线程退出的秒数

local CMD_CHANNEL = "slotbound.audio_route.cmd"
local EVT_CHANNEL = "slotbound.audio_route.evt"

local ffi = nil
local cmdChannel = nil
local evtChannel = nil
local workerThread = nil
local gateState = true
local updateElapsed = 0
local shutdownDone = false

local M = {
	supported = false,
	initialized = false,
	routingDisabled = false,
	throttled = false,
	failureCount = 0,
	eventCount = 0,
	reopenCount = 0,
	pending = false,
}

local function isWindows()
	return love and love.system and love.system.getOS and love.system.getOS() == "Windows"
end

local function fail(err)
	M.initialized = true
	M.supported = false
	M.lastError = err

	return false
end

local function note(msg)
	if RuntimeDiagnostics and RuntimeDiagnostics.note then
		pcall(RuntimeDiagnostics.note, msg)
	end
end

local function handleEvent(event)
	if event.kind == "changed" then
		M.eventCount = M.eventCount + 1
		M.pending = true
	elseif event.kind == "reopened" then
		M.reopenCount = M.reopenCount + 1
		M.lastReopenSeconds = tonumber(event.detail)
		M.pending = false
		M.throttled = false
		M.lastError = nil

		note(("audio output followed the Windows default (reopen %d, %.0f ms)"):format(M.reopenCount, (M.lastReopenSeconds or 0) * 1000))
	elseif event.kind == "failed" then
		M.failureCount = M.failureCount + 1
		M.lastError = event.detail

		note("audio output reopen failed: " .. tostring(event.detail))

		if event.detail == "reopen_gave_up" then
			M.pending = false
		end
	elseif event.kind == "throttled" then
		M.throttled = true
		M.lastError = "reopen_throttled"

		note("audio output reopen throttled")
	elseif event.kind == "unsupported" then
		M.supported = false
		M.pending = false
		M.lastError = event.detail
	end
end

local function drainEvents()
	if not evtChannel then
		return
	end

	local event = evtChannel:pop()

	while event ~= nil do
		if type(event) == "table" then
			handleEvent(event)
		end

		event = evtChannel:pop()
	end

	if workerThread and not workerThread:isRunning() then
		local err = workerThread:getError()

		if err and M.supported then
			M.lastError = "worker_error: " .. tostring(err)
		end

		M.supported = false
	end
end

-- 工作线程主体: 线程启动时以 string.dump 形式被打包进 newFileData,
-- 在线程内以 _worker(devicePtr, poll, settle, cooldown, budgetCount,
-- budgetWindow, idFile) 的参数顺序被调用。
local function audioRouteWorker(devicePtr, poll, settle, cooldown, budgetCount, budgetWindow, idFile)
	require("love.timer")
	require("love.thread")

	local ffi = require("ffi")
	local cmdChannel = love.thread.getChannel(CMD_CHANNEL)
	local evtChannel = love.thread.getChannel(EVT_CHANNEL)

	local function emit(kind, detail)
		evtChannel:push({
			kind = kind,
			detail = detail
		})
	end

	local comInitialized = false
	local ole32 = nil
	local enumerator = nil
	local openal = nil
	local reopenProc = nil
	local device = nil
	local deviceOut = nil
	local idOut = nil

	local function failCleanup(reason)
		emit("unsupported", reason)

		if enumerator ~= nil then
			enumerator.vtbl.Release(enumerator)
		end

		if comInitialized then
			ole32.CoUninitialize()
		end
	end

	local setupOk, setupErr = pcall(function ()
		ffi.cdef([[
      typedef struct {
        uint32_t d1; uint16_t d2; uint16_t d3; uint8_t d4[8];
      } SbAudioGuid;
      typedef struct SbAudioDevice SbAudioDevice;
      typedef struct SbAudioDeviceVtbl {
        void *QueryInterface; void *AddRef;
        uint32_t (__stdcall *Release)(SbAudioDevice *self);
        void *Activate; void *OpenPropertyStore;
        int32_t (__stdcall *GetId)(SbAudioDevice *self, uint16_t **id);
        void *GetState;
      } SbAudioDeviceVtbl;
      struct SbAudioDevice { const SbAudioDeviceVtbl *vtbl; };
      typedef struct SbAudioEnumerator SbAudioEnumerator;
      typedef struct SbAudioEnumeratorVtbl {
        void *QueryInterface; void *AddRef;
        uint32_t (__stdcall *Release)(SbAudioEnumerator *self);
        void *EnumAudioEndpoints;
        int32_t (__stdcall *GetDefaultAudioEndpoint)(
          SbAudioEnumerator *self, int32_t flow, int32_t role,
          SbAudioDevice **device);
        void *GetDevice; void *RegisterEndpointNotificationCallback;
        void *UnregisterEndpointNotificationCallback;
      } SbAudioEnumeratorVtbl;
      struct SbAudioEnumerator { const SbAudioEnumeratorVtbl *vtbl; };
      int32_t __stdcall CoInitializeEx(void *reserved, uint32_t flags);
      void __stdcall CoUninitialize(void);
      int32_t __stdcall CoCreateInstance(const SbAudioGuid *clsid,
        void *outer, uint32_t context, const SbAudioGuid *iid, void **object);
      void __stdcall CoTaskMemFree(void *memory);
      char alcIsExtensionPresent(void *device, const char *name);
      void *alcGetProcAddress(void *device, const char *name);
      void alcGetIntegerv(void *device, int32_t param, int32_t size,
        int32_t *values);
      typedef char (*SbAlcReopenProc)(void *device, const char *name,
        const int32_t *attributes);
    ]])

		ole32 = ffi.load("ole32")
		openal = ffi.load("OpenAL32")
		device = ffi.cast("void *", ffi.cast("uintptr_t", devicePtr))

		if openal.alcIsExtensionPresent(device, "ALC_SOFT_reopen_device") == 0 then
			error("reopen_extension_unavailable")
		end

		local procAddress = openal.alcGetProcAddress(device, "alcReopenDeviceSOFT")

		if procAddress == nil then
			error("reopen_function_unavailable")
		end

		reopenProc = ffi.cast("SbAlcReopenProc", procAddress)

		-- [?] 清单中此处读一个 upvalue 为真则直接返回, 跳过 COM 初始化;
		-- 该 upvalue 在 setup 内从未被赋值, 按参数顺序推断为 idFile
		-- (文件模式下设备 ID 直接读文件, 不需要 COM 枚举器)。
		if idFile then
			return
		end

		if ole32.CoInitializeEx(nil, 0) < 0 then
			error("com_init_failed")
		end

		comInitialized = true

		local clsid = ffi.new("SbAudioGuid", {
			3168666517.0,
			58671,
			18044,
			{
				142,
				61,
				196,
				87,
				146,
				145,
				105,
				46
			}
		})
		local iid = ffi.new("SbAudioGuid", {
			2841011410.0,
			38420,
			20277,
			{
				167,
				70,
				222,
				141,
				182,
				54,
				23,
				230
			}
		})
		local objectOut = ffi.new("void *[1]")

		if ole32.CoCreateInstance(clsid, nil, 23, iid, objectOut) < 0 or objectOut[0] == nil then
			error("com_enumerator_failed")
		end

		enumerator = ffi.cast("SbAudioEnumerator *", objectOut[0])
		deviceOut = ffi.new("SbAudioDevice *[1]")
		idOut = ffi.new("uint16_t *[1]")
	end)

	if not setupOk then
		return failCleanup(tostring(setupErr):gsub("^.-:%d+:%s*", ""))
	end

	local scratch = ffi.new("int32_t[1]")

	local function deviceLost()
		scratch[0] = 1

		openal.alcGetIntegerv(device, 787, 1, scratch)

		return scratch[0] == 0
	end

	local function readCurrentId()
		if idFile then
			local file = io.open(idFile, "rb")

			if not file then
				return ""
			end

			local data = file:read("*a")

			file:close()

			return data
		end

		deviceOut[0] = nil

		if enumerator.vtbl.GetDefaultAudioEndpoint(enumerator, 0, 1, deviceOut) < 0 or deviceOut[0] == nil then
			return ""
		end

		local audioDevice = deviceOut[0]
		local id = ""

		idOut[0] = nil

		if audioDevice.vtbl.GetId(audioDevice, idOut) >= 0 and idOut[0] ~= nil then
			local length = 0

			while length < 256 and idOut[0][length] ~= 0 do
				length = length + 1
			end

			id = ffi.string(idOut[0], length * 2)

			ole32.CoTaskMemFree(idOut[0])
		end

		audioDevice.vtbl.Release(audioDevice)

		return id
	end

	local baselineId = readCurrentId()

	emit("ready")

	local lastSeenId = baselineId
	local lastChangeTime = love.timer.getTime()
	local gateEnabled = true
	local recentReopens = {}
	local nextAllowedTime = 0
	local backoffUntil = 0
	local failCount = 0
	local gaveUpForId = nil
	local throttledFlag = false
	local running = true

	while running do
		local message = cmdChannel:demand(poll)

		while message ~= nil do
			if message == "stop" then
				running = false
			elseif message == "gate:1" then
				gateEnabled = true
			elseif message == "gate:0" then
				gateEnabled = false
			elseif message == "force" then
				baselineId = ""
			end

			message = cmdChannel:pop()
		end

		if not running then
			break
		end

		local pollOk, currentId, lost = pcall(function ()
			return readCurrentId(), deviceLost()
		end)

		if pollOk then
			local now = love.timer.getTime()
			local combinedId = currentId .. (lost and "|lost" or "")

			if combinedId ~= lastSeenId then
				lastChangeTime = now
				lastSeenId = combinedId
				failCount = 0
				gaveUpForId = nil

				if currentId ~= baselineId or lost then
					emit("changed")
				end
			end

			local wantReopen

			if currentId == "" then
				wantReopen = false
			elseif currentId ~= baselineId then
				wantReopen = true
			else
				wantReopen = lost
			end

			if wantReopen and gateEnabled and gaveUpForId ~= lastSeenId and now - lastChangeTime >= settle and nextAllowedTime <= now and backoffUntil <= now then
				local filtered = {}

				for _, ts in ipairs(recentReopens) do
					if now - ts < budgetWindow then
						filtered[#filtered + 1] = ts
					end
				end

				recentReopens = filtered

				if #recentReopens < budgetCount then
					throttledFlag = false

					local attemptStart = love.timer.getTime()
					local reopenOk, reopenResult = pcall(reopenProc, device, nil, nil)

					now = love.timer.getTime()
					recentReopens[#recentReopens + 1] = now
					nextAllowedTime = now + cooldown

					if reopenOk and reopenResult ~= 0 then
						gaveUpForId = nil
						failCount = 0
						baselineId = currentId
						lastChangeTime = now
						lastSeenId = currentId

						emit("reopened", now - attemptStart)
					elseif failCount + 1 >= 3 then
						failCount = 0
						gaveUpForId = lastSeenId

						emit("failed", "reopen_gave_up")
					else
						failCount = failCount + 1
						backoffUntil = now + 2 ^ (failCount - 1)

						emit("failed", "reopen_failed")
					end
				else
					if not throttledFlag then
						throttledFlag = true

						emit("throttled")
					end

					nextAllowedTime = recentReopens[1] + budgetWindow
				end
			end
		end
	end

	if enumerator ~= nil then
		enumerator.vtbl.Release(enumerator)
	end

	if comInitialized then
		ole32.CoUninitialize()
	end

	emit("stopped")
end

local function createWorkerThread()
	return love.thread.newThread(love.filesystem.newFileData(string.dump(audioRouteWorker), "audio_route_worker.lua"))
end

function M.initialize()
	if M.initialized then
		return M.supported
	end

	if not isWindows() then
		M.initialized = true
		M.lastError = "not_windows"

		return false
	end

	if os.getenv("SLOTBOUND_AUDIO_FOLLOW") == "0" then
		M.routingDisabled = true

		return fail("disabled_by_environment")
	end

	if not love.thread or not love.filesystem or not love.audio then
		return fail("love_modules_unavailable")
	end

	local ffiOk
	ffiOk, ffi = pcall(require, "ffi")

	if not ffiOk or not ffi then
		return fail("ffi_unavailable")
	end

	if not pcall(ffi.cdef, [[
    void *alcGetCurrentContext(void);
    void *alcGetContextsDevice(void *context);
    char alcIsExtensionPresent(void *device, const char *name);
  ]]) then
		return fail("ffi_cdef_failed")
	end

	local loadOk, openal = pcall(ffi.load, "OpenAL32")

	if not loadOk or not openal then
		return fail("openal_load_failed")
	end

	local context = openal.alcGetCurrentContext()

	if context == nil then
		return fail("no_audio_context")
	end

	local device = openal.alcGetContextsDevice(context)

	if device == nil then
		return fail("no_audio_device")
	end

	if openal.alcIsExtensionPresent(device, "ALC_SOFT_reopen_device") == 0 then
		return fail("reopen_extension_unavailable")
	end

	local threadOk, thread = pcall(createWorkerThread)

	if not threadOk or not thread then
		return fail("worker_create_failed")
	end

	cmdChannel = love.thread.getChannel(CMD_CHANNEL)
	evtChannel = love.thread.getChannel(EVT_CHANNEL)

	cmdChannel:clear()
	evtChannel:clear()

	if not pcall(thread.start, thread, tonumber(ffi.cast("uintptr_t", device)), CONFIG.poll, CONFIG.settle, CONFIG.cooldown, CONFIG.budgetCount, CONFIG.budgetWindow, CONFIG.idFile) then
		return fail("worker_start_failed")
	end

	workerThread = thread
	M.initialized = true
	M.supported = true
	M.lastError = nil

	return true
end

function M.update(dt, gate)
	if not evtChannel or not M.initialized or not workerThread then
		return false
	end

	local gateBool = gate ~= false

	if gateBool ~= gateState then
		gateState = gateBool

		cmdChannel:push(gateBool and "gate:1" or "gate:0")
	end

	updateElapsed = updateElapsed + (tonumber(dt) or 0)

	if updateElapsed < UPDATE_INTERVAL then
		return false
	end

	updateElapsed = 0

	drainEvents()

	return false
end

function M.onFocusGained()
	return false
end

function M.shutdown()
	if shutdownDone then
		return true
	end

	shutdownDone = true

	if workerThread then
		cmdChannel:push("stop")

		local deadline = love.timer.getTime() + STOP_TIMEOUT

		while workerThread:isRunning() and love.timer.getTime() < deadline do
			love.timer.sleep(0.01)
		end

		if not workerThread:isRunning() then
			drainEvents()
		else
			M.lastError = "worker_stop_timeout"
		end
	end

	M.supported = false

	return true
end

function M.signalForRegression()
	if not M.supported or not cmdChannel then
		return false
	end

	cmdChannel:push("force")

	return true
end

function M.getStatus()
	-- 清单中此处读 shutdown 用的同一个标志 local: 未 shutdown 时
	-- 先把待处理事件泵一遍再报告状态 (行为测试已验证)。
	if not shutdownDone then
		drainEvents()
	end

	return {
		initialized = M.initialized,
		supported = M.supported,
		pending = M.pending,
		eventCount = M.eventCount,
		reopenCount = M.reopenCount,
		failureCount = M.failureCount,
		lastReopenSeconds = M.lastReopenSeconds,
		throttled = M.throttled,
		routingDisabled = M.routingDisabled,
		lastError = M.lastError
	}
end

M._worker = audioRouteWorker

function M._configureForTest(overrides)
	for key, value in pairs(overrides) do
		CONFIG[key] = value
	end
end

return M
