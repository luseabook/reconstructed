-- runtime_diagnostics.lua 还原（由 LuaJIT 字节码反编译 + 对照反汇编手工修正）
-- 原文件: Slotbound-iOS/src/runtime_diagnostics.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 运行时诊断日志。把带上下文的日志行追加写入 errorlog.txt；
--           周期性采样运行环境（机器信息/已加载模块/驱动）；用共享内存
--           脉冲 + 监视线程检测主线程卡死（hang watch）；统计帧时间，
--           报告卡顿、低帧率与帧时间退化。

local M = {}

-- 帧统计与日志的运行状态（logPath/logFile/lastNote 等字段按需动态添加）
local state = {
	lastHitchRateLog = -100,
	hitchWorstUpdate = 0,
	hitchWorstPresent = 0,
	hitchWorstDraw = 0,
	hitchWorstSeconds = 0,
	hitchCount = 0,
	lastRegressionRatio = 0,
	lastRegressionLog = -100,
	lastSlowPresentLog = -100,
	lastSlowDrawLog = -100,
	lastSlowUpdateLog = -100,
	lastLowFpsLog = -100,
	lastStallLog = -100,
	slowSeconds = 0,
	lastPresentSeconds = 0,
	lastDrawSeconds = 0,
	lastUpdateSeconds = 0,
	sessionWritten = false,
	earlyHandlerInstalled = false,
	installed = false
}

-- 调优常量
local REGRESSION_WARMUP = 20
local REGRESSION_WARMUP_EXTRA = 10
local REGRESSION_RATIO = 2
local REGRESSION_MIN_FRAME = 1 / 70
local REGRESSION_SUSTAIN = 5
local REGRESSION_LOG_INTERVAL = 60
local HITCH_FACTOR = 2.5
local HITCH_MIN_FRAME = 1 / 60
local HITCH_WINDOW = 60
local HITCH_MIN_COUNT = 6
local HITCH_LOG_INTERVAL = 300

local function now()
	if love and love.timer and love.timer.getTime then
		local ok, value = pcall(love.timer.getTime)

		if ok and tonumber(value) then
			return tonumber(value)
		end
	end

	return os.clock()
end

local function timestampText()
	local ok, text = pcall(os.date, "%Y-%m-%d %H:%M:%S")

	return ok and text or "unknown-time"
end

local function joinPath(dir, name)
	local base = tostring(dir or "")

	if base == "" then
		return name
	end

	if base:sub(-1) == "/" or base:sub(-1) == "\\" then
		return base .. name
	end

	return base .. (base:find("\\", 1, true) and "\\" or "/") .. name
end

local function isGameDirectory(dir)
	if type(dir) ~= "string" or dir == "" then
		return false
	end

	if not io or not io.open then
		return false
	end

	local file = io.open(joinPath(dir, "main.lua"), "r")

	if not file then
		return false
	end

	file:close()

	return true
end

-- 推断日志文件位置：融合包（OSX）用存档目录，其次源码目录/根目录，最后退到 arg 与当前目录
local function resolveLogPath()
	local fs = love and love.filesystem
	local fused = false

	if fs and fs.isFused then
		local ok, value = pcall(fs.isFused)
		fused = ok and value == true
	end

	if fused and jit and jit.os == "OSX" and fs and fs.getSaveDirectory then
		local ok, dir = pcall(fs.getSaveDirectory)

		if ok and type(dir) == "string" and dir:sub(1, 1) == "/" then
			if fs.createDirectory then
				pcall(fs.createDirectory, "")
			end

			return joinPath(dir, "errorlog.txt")
		end
	end

	if fs and not fused and fs.getSource then
		local ok, source = pcall(fs.getSource)

		if ok and isGameDirectory(source) then
			return joinPath(source, "errorlog.txt")
		end
	end

	if fs and fs.getSourceBaseDirectory then
		local ok, base = pcall(fs.getSourceBaseDirectory)

		if ok and type(base) == "string" and base ~= "" then
			return joinPath(base, "errorlog.txt")
		end
	end

	if type(arg) == "table" then
		for _, argIndex in ipairs({
			-2,
			-1,
			0
		}) do
			local entry = arg[argIndex]

			if type(entry) == "string" and entry ~= "" then
				local dir = entry:match("^(.*)[/\\][^/\\]+$")

				if dir and dir ~= "" then
					return joinPath(dir, "errorlog.txt")
				end
			end
		end
	end

	return joinPath(".", "errorlog.txt")
end

local function closeLogFile(flushFirst)
	local file = state.logFile
	state.logFile = nil

	if not file then
		return
	end

	if flushFirst then
		pcall(file.flush, file)
	end

	pcall(file.close, file)
end

-- 追加一行日志（惰性打开文件）；写入失败时关闭文件以便下次重开
local function appendLogText(text, flush)
	local line = tostring(text or "")

	if line == "" then
		return true
	end

	if not state.logPath then
		state.logPath = resolveLogPath()
	end

	local file = state.logFile

	if not file and io and io.open then
		file = io.open(state.logPath, "ab")

		if file then
			pcall(file.setvbuf, file, "full", 65536)
			state.logFile = file
		end
	end

	if file then
		if pcall(function ()
			assert(file:write(line))

			if flush then
				assert(file:flush())
			end
		end) then
			return true
		end

		closeLogFile(false)
	end

	return false
end

local function tableCount(value)
	return type(value) == "table" and #value or 0
end

-- 安全调用：失败返回 nil，成功返回前四个结果
local function safeCall(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end

	local ok, a, b, c, d = pcall(fn, ...)

	if ok then
		return a, b, c, d
	end

	return nil
end

-- 拼装一行现场上下文（阶段/战场/窗口/演示节奏状态）
local function contextString(includeGraphics)
	local bf = rawget(_G, "battlefield")
	local ui = rawget(_G, "ui")
	local phase = rawget(_G, "phase")
	local wave = bf and bf.wave or nil
	local paused = ui and ui.pauseOverlayState and ui.pauseOverlayState.active == true
	local coreModal = ui and ui._coreSelect and ui._coreSelect.active == true
	local classModal = bf and bf.classSelect ~= nil
	local parts = {
		"phase=" .. tostring(phase or "unknown"),
		"battleMode=" .. tostring(bf and bf.mode or "none"),
		"wave=" .. tostring(wave and wave.id or 0),
		"waveActive=" .. tostring(wave and wave.active == true or false),
		"fastForward=" .. tostring(bf and bf.battleFastForward == true or false),
		"paused=" .. tostring(paused),
		"coreModal=" .. tostring(coreModal),
		"classModal=" .. tostring(classModal),
		"roster=" .. tostring(tableCount(bf and bf.rosterUnits)),
		"allies=" .. tostring(tableCount(bf and bf.allies)),
		"enemies=" .. tostring(tableCount(bf and bf.enemies)),
		"projectiles=" .. tostring(tableCount(bf and bf.projectiles)),
		"meteors=" .. tostring(tableCount(bf and bf.meteors)),
		"vfx=" .. tostring(tableCount(bf and bf.vfx)),
		"vfxQueued=" .. tostring(tableCount(bf and bf.vfxList)),
		"effects=" .. tostring(tableCount(bf and bf.effects)),
		string.format("luaMemoryMB=%.1f", (collectgarbage("count") or 0) / 1024)
	}

	if state.lastNote and state.lastNote ~= "" then
		parts[#parts + 1] = "lastNote=" .. state.lastNote
	end

	if love and love.audio and love.audio.getActiveSourceCount then
		local activeSources = safeCall(love.audio.getActiveSourceCount)

		if activeSources then
			parts[#parts + 1] = "activeAudioSources=" .. tostring(activeSources)
		end
	end

	if includeGraphics and love and love.graphics then
		local width, height = safeCall(love.graphics.getDimensions)

		if width and height then
			parts[#parts + 1] = ("window=%sx%s"):format(width, height)
		end

		local stats = safeCall(love.graphics.getStats)

		if type(stats) == "table" then
			parts[#parts + 1] = "drawCalls=" .. tostring(stats.drawcalls or 0)
			parts[#parts + 1] = "canvases=" .. tostring(stats.canvases or 0)
			parts[#parts + 1] = string.format("textureMemoryMB=%.1f", (tonumber(stats.texturememory) or 0) / 1048576)
		end

		if love.window then
			local focused = nil

			if love.window.hasFocus then
				focused = safeCall(love.window.hasFocus)
			end

			local visible = nil

			if love.window.isVisible then
				visible = safeCall(love.window.isVisible)
			end

			local minimized = nil

			if love.window.isMinimized then
				minimized = safeCall(love.window.isMinimized)
			end

			local fullscreen, fullscreenType = nil, nil

			if love.window.getFullscreen then
				fullscreen, fullscreenType = safeCall(love.window.getFullscreen)
			end

			local modeFlags = nil

			if love.window.getMode then
				local _, _, flags = safeCall(love.window.getMode)
				modeFlags = flags
			end

			local vsync = nil

			if love.window.getVSync then
				vsync = safeCall(love.window.getVSync)
			end

			if focused ~= nil then
				parts[#parts + 1] = "focused=" .. tostring(focused == true)
			end

			if visible ~= nil then
				parts[#parts + 1] = "visible=" .. tostring(visible == true)
			end

			if minimized ~= nil then
				parts[#parts + 1] = "minimized=" .. tostring(minimized == true)
			end

			if fullscreen ~= nil then
				parts[#parts + 1] = "fullscreen=" .. tostring(fullscreen == true)

				if fullscreenType then
					parts[#parts + 1] = "fullscreenType=" .. tostring(fullscreenType)
				end
			end

			if type(modeFlags) == "table" then
				parts[#parts + 1] = "borderless=" .. tostring(modeFlags.borderless == true)
			end

			if vsync ~= nil then
				parts[#parts + 1] = "vsync=" .. tostring(vsync)
			end
		end

		local pacer = rawget(_G, "PresentationPacer")

		if pacer and pacer.getStatus then
			local status = safeCall(pacer.getStatus)

			if type(status) == "table" then
				parts[#parts + 1] = "presentationPacing=" .. tostring(status.active == true)

				if tonumber(status.refreshHz) then
					parts[#parts + 1] = string.format("presentationHz=%.3f", tonumber(status.refreshHz))
				end

				if status.presentSuppressed ~= nil then
					parts[#parts + 1] = "presentationSuppressed=" .. tostring(status.presentSuppressed == true)
				end

				if status.fallbackActivated then
					parts[#parts + 1] = "presentationFallback=" .. tostring(status.fallbackReason or true)
				end
			end
		end
	end

	return table.concat(parts, ", ")
end

local ENV_FIRST_DELAY = 5
local ENV_INTERVAL = 15
local GROUP_TEXT_LIMIT = 6000

-- 环境采样状态（同时缓存原生 API 句柄与驱动枚举缓冲：api/driverBuffer 字段）
local env = {
	stopped = false,
	samples = 0,
	later = {}
}

-- 把 uint16 数组解码成 UTF-8 字符串（含代理对处理）
local function utf16Decode(arr, count)
	local out = {}
	local i = 0

	while i < count do
		local codepoint = tonumber(arr[i])
		local value = codepoint

		if codepoint >= 55296 and codepoint <= 56319 and i + 1 < count then
			local low = tonumber(arr[i + 1])

			if low >= 56320 and low <= 57343 then
				value = 65536 + (codepoint - 55296) * 1024 + low - 56320
				i = i + 1
			end
		end

		if value < 128 then
			out[#out + 1] = string.char(value)
		elseif value < 2048 then
			out[#out + 1] = string.char(192 + math.floor(value / 64), 128 + value % 64)
		elseif value < 65536 then
			out[#out + 1] = string.char(224 + math.floor(value / 4096), 128 + math.floor(value / 64) % 64, 128 + value % 64)
		else
			out[#out + 1] = string.char(240 + math.floor(value / 262144), 128 + math.floor(value / 4096) % 64, 128 + math.floor(value / 64) % 64, 128 + value % 64)
		end

		i = i + 1
	end

	return table.concat(out)
end

-- 惰性加载 Windows 原生诊断 API（结果缓存到 env.api）
local function loadNativeApi()
	if env.api ~= nil then
		return env.api or nil
	end

	env.api = false

	if not jit or jit.os ~= "Windows" then
		return nil
	end

	local ok, ffi = pcall(require, "ffi")

	if not ok or not ffi then
		return nil
	end

	for _, decl in ipairs({
		"void* SbDiagCurrentProcess(void) __asm__(\"GetCurrentProcess\");",
		"int SbDiagEnumModules(void* process, void** modules, uint32_t bytes, uint32_t* needed) __asm__(\"K32EnumProcessModules\");",
		"uint32_t SbDiagModuleFileName(void* module, uint16_t* name, uint32_t size) __asm__(\"GetModuleFileNameW\");",
		"uint32_t SbDiagWindowsDirectory(uint16_t* buffer, uint32_t size) __asm__(\"GetWindowsDirectoryW\");",
		"typedef struct { uint32_t length, load; uint64_t totalPhysical, availablePhysical, totalPage, availablePage, " .. "totalVirtual, availableVirtual, availableExtended; } SbDiagMemoryStatus;",
		"int SbDiagGlobalMemoryStatus(SbDiagMemoryStatus* status) __asm__(\"GlobalMemoryStatusEx\");",
		"int SbDiagRegGetValue(void* key, const char* subkey, const char* value, uint32_t flags, uint32_t* kind, " .. "void* data, uint32_t* size) __asm__(\"RegGetValueA\");",
		"int32_t SbDiagQuerySystemInformation(int32_t class, void* data, uint32_t size, uint32_t* needed) " .. "__asm__(\"NtQuerySystemInformation\");"
	}) do
		pcall(ffi.cdef, decl)
	end

	local okAdv, advapi32 = pcall(ffi.load, "advapi32")
	local okNt, ntdll = pcall(ffi.load, "ntdll")
	env.api = {
		ffi = ffi,
		C = ffi.C,
		advapi32 = okAdv and advapi32 or nil,
		ntdll = okNt and ntdll or nil
	}

	return env.api
end

local function regGetValue(api, subkey, valueName, flags, size)
	if not api.advapi32 then
		return nil
	end

	local ffi = api.ffi
	local buffer = ffi.new("uint8_t[?]", size)
	local sizeOut = ffi.new("uint32_t[1]", size)
	local ok, status = pcall(function ()
		return api.advapi32.SbDiagRegGetValue(ffi.cast("void*", ffi.cast("intptr_t", -2147483646)), subkey, valueName, flags, nil, buffer, sizeOut)
	end)

	if not ok or status ~= 0 then
		return nil
	end

	return buffer, tonumber(sizeOut[0]) or 0
end

local function regGetString(api, subkey, valueName)
	local buffer, size = regGetValue(api, subkey, valueName, 2, 512)

	if not buffer or size <= 1 then
		return nil
	end

	local text = api.ffi.string(buffer, size - 1):gsub("%z.*$", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")

	return text ~= "" and text or nil
end

-- 机器信息：CPU 名称/微码/逻辑处理器数、Windows 构建号
local function machineParts(api)
	local parts = {}
	local cpuParts = {}
	local cpuKey = "HARDWARE\\DESCRIPTION\\System\\CentralProcessor\\0"

	if api then
		cpuParts[#cpuParts + 1] = regGetString(api, cpuKey, "ProcessorNameString")
	end

	if os.getenv then
		local identifier = os.getenv("PROCESSOR_IDENTIFIER")

		if identifier and identifier ~= "" then
			cpuParts[#cpuParts + 1] = identifier
		end
	end

	if api then
		local buffer, size = regGetValue(api, cpuKey, "Update Revision", 8, 8)

		if buffer and (size == 4 or size == 8) then
			local lowDword = buffer[0] + buffer[1] * 256 + buffer[2] * 65536 + buffer[3] * 16777216
			local highDword = 0

			if size == 8 then
				highDword = buffer[4] + buffer[5] * 256 + buffer[6] * 65536 + buffer[7] * 16777216
			end

			cpuParts[#cpuParts + 1] = ("microcode 0x%X"):format(highDword ~= 0 and highDword or lowDword)
		end
	end

	local processorCount = love and love.system and love.system.getProcessorCount and safeCall(love.system.getProcessorCount)

	if tonumber(processorCount) then
		cpuParts[#cpuParts + 1] = ("%d logical processors"):format(processorCount)
	end

	if #cpuParts > 0 then
		parts[#parts + 1] = "cpu=" .. table.concat(cpuParts, " | ")
	end

	if api then
		local windowsKey = "SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion"
		local build = regGetString(api, windowsKey, "CurrentBuildNumber")

		if build then
			local ubrBuffer = regGetValue(api, windowsKey, "UBR", 16, 4)
			local ubr = ubrBuffer and ubrBuffer[0] + ubrBuffer[1] * 256 + ubrBuffer[2] * 65536 + ubrBuffer[3] * 16777216
			local displayVersion = regGetString(api, windowsKey, "DisplayVersion")
			parts[#parts + 1] = ("windows=build %s%s%s"):format(build, ubr and "." .. ubr or "", displayVersion and " " .. displayVersion or "")
		end
	end

	return parts
end

local function memoryText(api)
	local ffi = api.ffi
	local status = ffi.new("SbDiagMemoryStatus")
	status.length = ffi.sizeof("SbDiagMemoryStatus")

	if api.C.SbDiagGlobalMemoryStatus(status) == 0 then
		return nil
	end

	return ("memory=%d MB total, %d MB available"):format(tonumber(status.totalPhysical) / 1048576, tonumber(status.availablePhysical) / 1048576)
end

-- 枚举已加载模块并按来源分组（game/windows/other），路径做隐私归一化
local function enumModules(api)
	local ffi = api.ffi
	local C = api.C
	local capacity = 2048
	local modules = ffi.new("void*[?]", capacity)
	local needed = ffi.new("uint32_t[1]")

	if C.SbDiagEnumModules(C.SbDiagCurrentProcess(), modules, capacity * ffi.sizeof("void*"), needed) == 0 then
		return nil
	end

	local count = math.min(capacity, math.floor(tonumber(needed[0]) / ffi.sizeof("void*")))
	local nameBuffer = ffi.new("uint16_t[?]", 1024)
	local paths = {}

	for i = 0, count - 1 do
		local nameLength = tonumber(C.SbDiagModuleFileName(modules[i], nameBuffer, 1024)) or 0

		if nameLength > 0 then
			paths[#paths + 1] = utf16Decode(nameBuffer, math.min(nameLength, 1023))
		end
	end

	if #paths == 0 then
		return nil
	end

	local function normalizePath(path)
		return path:gsub("/", "\\"):lower()
	end

	local function isPathUnder(path, dir)
		if dir == nil or dir == "" then
			return false
		end

		return normalizePath(path):sub(1, #dir + 1) == normalizePath(dir) .. "\\"
	end

	local gameDir = paths[1]:match("^(.*)[/\\][^/\\]+$")
	local windowsDir = nil
	local winLength = tonumber(C.SbDiagWindowsDirectory(nameBuffer, 1024)) or 0

	if winLength > 0 then
		windowsDir = utf16Decode(nameBuffer, math.min(winLength, 1023))
	end

	local userProfile = os.getenv and os.getenv("USERPROFILE")
	local entries = {}

	for _, path in ipairs(paths) do
		local group, name = nil, nil

		if isPathUnder(path, gameDir) then
			group = "game"
			name = path:sub(#gameDir + 2)
		elseif isPathUnder(path, windowsDir) then
			group = "windows"
			name = path:sub(#windowsDir + 2):match("^[Ss][Yy][Ss][Tt][Ee][Mm]32[/\\]([^/\\]+)$") or path:sub(#windowsDir + 2)
		else
			group = "other"
			name = path

			if isPathUnder(path, userProfile) then
				name = "%USERPROFILE%" .. path:sub(#userProfile + 1)
			end
		end

		entries[#entries + 1] = {
			group = group,
			name = name,
			key = group .. ":" .. normalizePath(name)
		}
	end

	return entries
end

local DRIVER_ENTRY_SIZE = 296

-- 枚举已加载驱动（SystemModuleInformation），路径做同样的归一化
local function enumDrivers(api)
	if not api.ntdll then
		return nil, "no ntdll"
	end

	local ffi = api.ffi
	local bufferSize = 1048576
	env.driverBuffer = env.driverBuffer or ffi.new("uint8_t[?]", bufferSize)

	local needed = ffi.new("uint32_t[1]")
	local status = api.ntdll.SbDiagQuerySystemInformation(11, env.driverBuffer, bufferSize, needed)

	if status ~= 0 then
		return nil, ("status 0x%08X"):format(status % 4294967296.0)
	end

	local count = math.min(tonumber(ffi.cast("uint32_t*", env.driverBuffer)[0]) or 0, math.floor((bufferSize - 8) / DRIVER_ENTRY_SIZE))
	local userProfile = os.getenv and os.getenv("USERPROFILE")
	local entries = {}

	for i = 0, count - 1 do
		local entryBase = env.driverBuffer + 8 + i * DRIVER_ENTRY_SIZE
		local nameLength = tonumber(ffi.cast("uint16_t*", entryBase + 38)[0]) or 0
		local rawName = ffi.string(entryBase + 40, 256):gsub("%z.*$", "")
		local name = rawName

		if rawName:sub(1, 12):lower() == "\\systemroot\\" then
			name = rawName:sub(math.min(#rawName, nameLength) + 1)
		else
			name = rawName:gsub("^\\%?%?\\", "")

			if userProfile and userProfile ~= "" and name:sub(1, #userProfile):lower() == userProfile:lower() then
				name = "%USERPROFILE%" .. name:sub(#userProfile + 1)
			end
		end

		if name ~= "" then
			entries[#entries + 1] = {
				group = "driver",
				name = name,
				key = "driver:" .. rawName:lower()
			}
		end
	end

	return entries
end

-- 汇总某分组的条目名（超长截断），返回条数与文本
local function summarizeGroup(entries, group)
	local names = {}

	for _, entry in ipairs(entries) do
		if entry.group == group then
			names[#names + 1] = entry.name
		end
	end

	local text = table.concat(names, "; ")

	if #text > GROUP_TEXT_LIMIT then
		text = text:sub(1, GROUP_TEXT_LIMIT) .. " ... (cut)"
	end

	return #names, text
end

local logLine
local pushSessionHeader

-- 卡死监视状态（pulse/worker/ffi/channel 等字段在启动后动态添加）
local hangWatchState = {
	contextAt = -100,
	started = false
}

local STAGE = {
	off = 0,
	update = 1,
	draw = 2,
	present = 3,
	events = 4
}

-- 采集一次环境信息，返回本次新出现的模块/驱动条目
local function collectEnvironment(nowValue)
	local api = loadNativeApi()

	if not env.machine then
		env.machine = machineParts(api)
	end

	local lines = {}

	for _, line in ipairs(env.machine) do
		lines[#lines + 1] = line
	end

	if not api then
		env.stopped = true
		env.text = #lines > 0 and table.concat(lines, "\n") or nil

		return
	end

	lines[#lines + 1] = memoryText(api)

	local firstCollect = env.known == nil
	env.known = env.known or {}

	local newEntries = {}

	local function addNew(entries)
		for _, entry in ipairs(entries) do
			if not env.known[entry.key] then
				env.known[entry.key] = true

				if not firstCollect then
					newEntries[#newEntries + 1] = entry
					env.later[#env.later + 1] = ("+%ds %s:%s"):format(math.max(0, math.floor(nowValue - (env.startedAt or nowValue))), entry.group, entry.name)
				end
			end
		end
	end

	local modules = enumModules(api)

	if modules then
		addNew(modules)

		local gameCount, gameText = summarizeGroup(modules, "game")
		local winCount, winText = summarizeGroup(modules, "windows")
		local otherCount, otherText = summarizeGroup(modules, "other")
		lines[#lines + 1] = ("modules=%d loaded: game %d, windows %d, other %d"):format(#modules, gameCount, winCount, otherCount)
		lines[#lines + 1] = "modules.other=" .. (otherCount > 0 and otherText or "none")
		lines[#lines + 1] = "modules.game=" .. gameText
		lines[#lines + 1] = "modules.windows=" .. winText
	end

	local ok, drivers, err = pcall(enumDrivers, api)

	if ok and drivers then
		addNew(drivers)

		local drvCount, drvText = summarizeGroup(drivers, "driver")
		lines[#lines + 1] = ("drivers=%d loaded"):format(drvCount)
		lines[#lines + 1] = "drivers.list=" .. drvText
	else
		lines[#lines + 1] = "drivers=unavailable (" .. tostring(ok and err or drivers):sub(1, 80) .. ")"
	end

	if #env.later > 0 then
		lines[#lines + 1] = "later=" .. table.concat(env.later, "; ")
	end

	env.text = table.concat(lines, "\n")

	return newEntries
end

local function sampleTick(nowValue)
	if env.stopped then
		return
	end

	if env.nextAt and nowValue < env.nextAt then
		return
	end

	env.startedAt = env.startedAt or nowValue
	env.nextAt = nowValue + (env.samples == 0 and ENV_FIRST_DELAY or ENV_INTERVAL)
	env.samples = env.samples + 1

	local ok, newEntries = pcall(collectEnvironment, nowValue)

	if not ok then
		env.stopped = true
		env.text = env.text or ("environment=unavailable: " .. tostring(newEntries):sub(1, 160))

		return
	end

	if state.sessionWritten and type(newEntries) == "table" and #newEntries > 0 then
		local names = {}

		for _, entry in ipairs(newEntries) do
			names[#names + 1] = entry.group .. ":" .. entry.name
		end

		pcall(logLine, "MODULES", "loaded after the session header: " .. table.concat(names, "; "), false, true)
	end

	if pushSessionHeader then
		pcall(pushSessionHeader)
	end
end

local function environmentReportText()
	local lines = {
		"time=" .. timestampText(),
		"logPath=" .. tostring(state.logPath or resolveLogPath())
	}

	if love and love.getVersion then
		local major, minor, revision, codename = safeCall(love.getVersion)

		if major then
			lines[#lines + 1] = ("love=%s.%s.%s %s"):format(tostring(major), tostring(minor), tostring(revision), tostring(codename or ""))
		end
	end

	if love and love.system and love.system.getOS then
		lines[#lines + 1] = "os=" .. tostring(safeCall(love.system.getOS) or "unknown")
	end

	if love and love.graphics and love.graphics.getRendererInfo then
		local name, version, vendor, device = safeCall(love.graphics.getRendererInfo)

		if name then
			lines[#lines + 1] = ("renderer=%s | %s | %s | %s"):format(tostring(name), tostring(version), tostring(vendor), tostring(device))
		end
	end

	lines[#lines + 1] = env.text or "environment=not sampled yet"

	return table.concat(lines, "\n")
end

local function ensureSessionHeader()
	if state.sessionWritten then
		return
	end

	if hangWatchState.pulse and hangWatchState.pulse.headerWritten ~= 0 then
		state.sessionWritten = true

		return
	end

	if not state.logPath then
		state.logPath = resolveLogPath()
	end

	state.sessionWritten = appendLogText(([[

===== SlotBound diagnostic session =====
%s
%s
]]):format(environmentReportText(), contextString(true)))

	if state.sessionWritten and hangWatchState.pulse then
		hangWatchState.pulse.headerWritten = 1
	end
end

logLine = function (tag, message, includeContext, flush)
	ensureSessionHeader()
	appendLogText(("[%s] [%s] %s\n%s\n"):format(timestampText(), tostring(tag or "INFO"), tostring(message or ""), contextString(includeContext == true)), flush == true)
end

function M.getLogPath()
	if not state.logPath then
		state.logPath = resolveLogPath()
	end

	return state.logPath
end

local HANG_WATCH_DEFAULT_SECONDS = 5
local HANG_WATCH_DEFAULT_POLL = 0.25
local HEADER_CHANNEL = "slotbound.diagnostics.header"
local PULSE_CDEF = [[
  typedef struct {
    uint32_t beat, stage, frame, quit, headerWritten, inCall, callSeq, markSeq, contextSeq;
    double stageAt, callAt, markAt;
    char call[200];
    char mark[200];
    char context[800];
  } SbDiagPulse;
]]

-- 带序号校验地写共享脉冲字符串（序号翻倍表示写入中）
local function pulseWriteString(field, seqField, value)
	local pulse = hangWatchState.pulse
	local ffi = hangWatchState.ffi

	if not pulse then
		return
	end

	local text = tostring(value or "")
	local capacity = ffi.sizeof(pulse[field]) - 1

	if #text > capacity then
		text = text:sub(1, capacity)
	end

	pulse[seqField] = (pulse[seqField] + 1) % 4294967296.0
	ffi.copy(pulse[field], text, #text)
	pulse[field][#text] = 0
	pulse[seqField] = (pulse[seqField] + 1) % 4294967296.0
end

local function pulseBeat(stage, nowValue)
	local pulse = hangWatchState.pulse

	if not pulse then
		return
	end

	if stage == STAGE.update then
		pulse.inCall = 0
	end

	pulse.stage = stage
	pulse.stageAt = nowValue
	pulse.beat = (pulse.beat + 1) % 4294967296.0
end

-- 卡死监视线程主体（会被 string.dump 后交给 love.thread 运行）
local function hangWatchWorker(cdefText, pulseAddress, logPath, firstDelay, pollSeconds, mainThreadId, channelName)
	require("love.timer")
	require("love.thread")

	local ffi = require("ffi")
	ffi.cdef(cdefText)

	local pulse = ffi.cast("SbDiagPulse *", ffi.cast("uintptr_t", pulseAddress))
	local channel = love.thread.getChannel(channelName)
	local getTime = love.timer.getTime
	local sleep = love.timer.sleep
	local stageNames = {
		[0] = "off",
		"update",
		"draw",
		"present",
		"the events between frames"
	}

	local guiThreadBusy = function ()
		return false
	end

	if ffi.os == "Windows" and (tonumber(mainThreadId) or 0) > 0 then
		local okCdef = pcall(ffi.cdef, "      typedef struct { uint32_t size, flags; void *active, *focus, *capture, *menuOwner, *moveSize, *caret; int32_t rect[4]; } SbDiagGuiThread;\n      int SbDiagGuiThreadInfo(uint32_t thread, SbDiagGuiThread *info) __asm__(\"GetGUIThreadInfo\");\n    ")
		local okLoad, user32 = pcall(ffi.load, "user32")

		if okCdef and okLoad and user32 then
			local info = ffi.new("SbDiagGuiThread")

			guiThreadBusy = function ()
				info.size = ffi.sizeof(info)

				local ok, result = pcall(function ()
					return user32.SbDiagGuiThreadInfo(mainThreadId, info)
				end)

				return ok and result ~= 0 and math.floor(info.flags / 2) % 16 > 0
			end
		end
	end

	local function readPulseString(field, seqField)
		for _ = 1, 4 do
			local seq = pulse[seqField]
			local text = ffi.string(pulse[field])

			if seq % 2 == 0 and pulse[seqField] == seq then
				return text
			end
		end

		return ffi.string(pulse[field])
	end

	local function appendToLog(text)
		local file = io.open(logPath, "ab")

		if not file then
			return false
		end

		if pulse.headerWritten == 0 then
			local header = channel:peek()

			if type(header) == "string" then
				pulse.headerWritten = 2
				file:write(header)
			end
		end

		file:write(text)
		file:close()

		return true
	end

	local function hangDescription(nowValue)
		local parts = {
			("in %s for %.1f s (frame %d)"):format(stageNames[tonumber(pulse.stage)] or tostring(pulse.stage), nowValue - pulse.stageAt, pulse.frame)
		}
		local callText = readPulseString("call", "callSeq")

		if callText ~= "" then
			parts[#parts + 1] = pulse.inCall ~= 0 and ("inside %s for %.1f s"):format(callText, nowValue - pulse.callAt) or ("last resource call %s, done %.1f s ago"):format(callText, nowValue - pulse.callAt)
		end

		local markText = readPulseString("mark", "markSeq")

		if markText ~= "" then
			parts[#parts + 1] = ("last note \"%s\", %.1f s ago"):format(markText, nowValue - pulse.markAt)
		end

		return table.concat(parts, "; ") .. "\n" .. readPulseString("context", "contextSeq")
	end

	local thresholds = {
		firstDelay,
		15,
		60
	}
	local lastBeat = pulse.beat
	local lastBeatAt = getTime()
	local prevNow = getTime()
	local hangStart = nil
	local thresholdIndex = 1

	while pulse.quit == 0 do
		sleep(pollSeconds)

		local nowValue = getTime()

		if nowValue - prevNow > pollSeconds + 2 then
			lastBeatAt = nowValue
		end

		prevNow = nowValue

		if pulse.beat == lastBeat and pulse.stage ~= 0 then
			local threshold = thresholds[thresholdIndex]

			if threshold and nowValue - lastBeatAt >= threshold then
				if not guiThreadBusy() then
					hangStart = hangStart or lastBeatAt
					thresholdIndex = thresholdIndex + 1
					appendToLog(("[%s] [HANG] the game has not answered for %.1f s: %s\n"):format(os.date("%Y-%m-%d %H:%M:%S"), nowValue - lastBeatAt, hangDescription(nowValue)))
				else
					lastBeatAt = nowValue
				end
			end
		else
			if hangStart then
				appendToLog(("[%s] [HANG] the game answered again after %.1f s\n"):format(os.date("%Y-%m-%d %H:%M:%S"), nowValue - hangStart))
			end

			thresholdIndex = 1
			hangStart = nil
			lastBeatAt = nowValue
			lastBeat = pulse.beat
		end
	end
end

pushSessionHeader = function ()
	if not hangWatchState.channel then
		return
	end

	local ok, header = pcall(function ()
		return ([[

===== SlotBound diagnostic session =====
%s
]]):format(environmentReportText())
	end)

	if not ok then
		return
	end

	hangWatchState.channel:clear()
	hangWatchState.channel:push(header)
end

local function startHangWatch(opts)
	if hangWatchState.started and not opts then
		return hangWatchState.worker ~= nil
	end

	hangWatchState.started = true

	if not opts and os.getenv("SLOTBOUND_HANG_WATCH") == "0" then
		return false
	end

	if not love or not love.thread or not love.filesystem or not love.timer then
		return false
	end

	local okFfi, ffi = pcall(require, "ffi")

	if not okFfi or not ffi then
		return false
	end

	pcall(ffi.cdef, PULSE_CDEF)
	pcall(ffi.cdef, "void *SbDiagAlloc(size_t count, size_t size) __asm__(\"calloc\");")

	local okAlloc, pulsePtr = pcall(function ()
		return ffi.C.SbDiagAlloc(1, ffi.sizeof("SbDiagPulse"))
	end)

	if not okAlloc or pulsePtr == nil then
		return false
	end

	local mainThreadId = 0

	if jit and jit.os == "Windows" then
		pcall(ffi.cdef, "uint32_t SbDiagCurrentThreadId(void) __asm__(\"GetCurrentThreadId\");")

		local okId, idValue = pcall(function ()
			return ffi.C.SbDiagCurrentThreadId()
		end)

		if okId then
			mainThreadId = tonumber(idValue) or 0
		end
	end

	local okThread, worker = pcall(function ()
		return love.thread.newThread(love.filesystem.newFileData(string.dump(hangWatchWorker), "hang_watch_worker.lua"))
	end)

	if not okThread or not worker then
		return false
	end

	opts = opts or {}

	if hangWatchState.pulse then
		hangWatchState.pulse.quit = 1
	end

	hangWatchState.ffi = ffi
	hangWatchState.pulse = ffi.cast("SbDiagPulse *", pulsePtr)
	hangWatchState.channel = love.thread.getChannel(HEADER_CHANNEL)
	hangWatchState.contextAt = -100
	pushSessionHeader()

	if not pcall(worker.start, worker, PULSE_CDEF, tonumber(ffi.cast("uintptr_t", pulsePtr)), opts.logPath or M.getLogPath(), opts.seconds or HANG_WATCH_DEFAULT_SECONDS, opts.poll or HANG_WATCH_DEFAULT_POLL, mainThreadId, HEADER_CHANNEL) then
		hangWatchState.worker = nil
		hangWatchState.pulse = nil

		return false
	end

	hangWatchState.worker = worker

	return true
end

-- 把被监视调用的参数值描述成短文本（供脉冲里的 call 字段）
local function describeValue(value)
	local valueType = type(value)

	if valueType == "string" then
		return "\"" .. value:sub(1, 120):gsub("%s+", " ") .. "\""
	end

	if valueType == "number" or valueType == "boolean" or valueType == "nil" then
		return tostring(value)
	end

	if valueType == "userdata" and value.typeOf then
		local okName, filename = pcall(function ()
			return value.getFilename and value:getFilename() or nil
		end)
		local okType, typeName = pcall(function ()
			return value:type()
		end)

		return (okType and tostring(typeName) or "object") .. (okName and filename and " \"" .. tostring(filename):sub(1, 100) .. "\"" or "")
	end

	return valueType
end

-- 包裹某个方法：调用期间在脉冲里标记 inCall，结束后记录耗时位置
local function hangWatchCall(obj, methodName, label)
	if type(obj and obj[methodName]) ~= "function" then
		return false
	end

	local original = obj[methodName]

	local function finishCall(...)
		if hangWatchState.pulse then
			hangWatchState.pulse.inCall = 0
			hangWatchState.pulse.callAt = now()
		end

		return ...
	end

	obj[methodName] = function (...)
		if hangWatchState.pulse then
			local ok, described = pcall(describeValue, ...)
			pulseWriteString("call", "callSeq", label .. " " .. (ok and described or "?"))
			hangWatchState.pulse.callAt = now()
			hangWatchState.pulse.inCall = 1
		end

		return finishCall(original(...))
	end

	return true
end

M.hangWatch = {
	seconds = HANG_WATCH_DEFAULT_SECONDS,
	stage = STAGE,
	start = function (opts)
		return startHangWatch(opts or {})
	end,
	stop = function ()
		if hangWatchState.pulse then
			hangWatchState.pulse.quit = 1
		end
	end,
	beat = function (stage)
		pulseBeat(stage or STAGE.update, now())
	end,
	call = hangWatchCall,
	pulse = function ()
		return hangWatchState.pulse
	end,
	worker = function ()
		return hangWatchState.worker
	end,
	running = function ()
		return hangWatchState.worker ~= nil and hangWatchState.worker:isRunning()
	end
}

function M.note(text)
	state.lastNote = tostring(text or "")

	if hangWatchState.pulse then
		pulseWriteString("mark", "markSeq", state.lastNote)
		hangWatchState.pulse.markAt = now()
	end
end

function M.recordOperation(name, seconds, detail)
	seconds = tonumber(seconds) or 0

	if seconds < 0.25 then
		return
	end

	logLine("SLOW_OPERATION", ("%s took %.1f ms%s"):format(tostring(name or "operation"), seconds * 1000, detail and "; " .. tostring(detail) or ""), seconds >= 0.25)
end

function M.recordEvent(tag, message)
	logLine(tostring(tag or "EVENT"), message, false, true)
end

function M.recordFatal(err, traceback, context)
	if hangWatchState.pulse then
		hangWatchState.pulse.stage = STAGE.off
	end

	local text = tostring(err or "unknown error")

	if context and context ~= "" then
		text = text .. "\nContext: " .. tostring(context)
	end

	if traceback and traceback ~= "" then
		text = text .. "\nTraceback:\n" .. tostring(traceback)
	end

	logLine("FATAL_ERROR", text, true, true)
end

function M.installEarlyErrorHandler()
	if state.earlyHandlerInstalled or not love then
		return
	end

	state.earlyHandlerInstalled = true

	local previous = love.errorhandler

	love.errorhandler = function (err)
		local tracebackText = debug and debug.traceback and debug.traceback("", 2) or ""
		pcall(M.recordFatal, err, tracebackText, "startup=true")

		if previous then
			return previous(err)
		end

		return function ()
			return 1
		end
	end
end

-- 资源快照（用于增长对比）
local function snapshotResources()
	local snap = {
		images = 0,
		canvases = 0,
		textureMiB = 0,
		fonts = 0,
		luaKiB = collectgarbage("count") or 0
	}

	if love and love.graphics and love.graphics.getStats then
		local stats = safeCall(love.graphics.getStats)

		if type(stats) == "table" then
			snap.images = tonumber(stats.images) or 0
			snap.canvases = tonumber(stats.canvases) or 0
			snap.fonts = tonumber(stats.fonts) or 0
			snap.textureMiB = (tonumber(stats.texturememory) or 0) / 1048576
		end
	end

	if love and love.audio and love.audio.getActiveSourceCount then
		snap.audioSources = tonumber(safeCall(love.audio.getActiveSourceCount)) or 0
	end

	return snap
end

local function growthSummary(before, after)
	if type(before) ~= "table" or type(after) ~= "table" then
		return "unavailable"
	end

	return ("luaMB %.1f->%.1f, images %d->%d, canvases %d->%d, fonts %d->%d, " .. "textureMiB %.1f->%.1f, audioSources %s->%s"):format((before.luaKiB or 0) / 1024, (after.luaKiB or 0) / 1024, before.images or 0, after.images or 0, before.canvases or 0, after.canvases or 0, before.fonts or 0, after.fonts or 0, before.textureMiB or 0, after.textureMiB or 0, tostring(before.audioSources or "?"), tostring(after.audioSources or "?"))
end

-- 帧时间退化检测：会话基线确定后，EMA 持续高于基线数倍则报告
local function checkFrameRegression(nowValue)
	local ema = state.emaFrameSeconds

	if not ema then
		return
	end

	state.sessionStartedAt = state.sessionStartedAt or nowValue

	local elapsed = nowValue - state.sessionStartedAt

	if not state.baselineFrameSeconds then
		if elapsed >= REGRESSION_WARMUP + REGRESSION_WARMUP_EXTRA then
			state.baselineFrameSeconds = ema
			state.baselineSnapshot = snapshotResources()
		end

		return
	end

	local ratio = ema / math.max(1e-06, state.baselineFrameSeconds)

	if not (REGRESSION_RATIO <= ratio and REGRESSION_MIN_FRAME <= ema) then
		state.regressionSince = nil

		return
	end

	state.regressionSince = state.regressionSince or nowValue

	if nowValue - state.regressionSince < REGRESSION_SUSTAIN then
		return
	end

	local jumped = ratio >= state.lastRegressionRatio * 1.5

	if nowValue - state.lastRegressionLog < REGRESSION_LOG_INTERVAL and not jumped then
		return
	end

	state.lastRegressionLog = nowValue
	state.lastRegressionRatio = ratio

	logLine("FRAME_TIME_REGRESSION", ("frame time %.1f ms (%.1f FPS) is %.1fx the session baseline %.1f ms " .. "(%.1f FPS) after %.1f min; growth: %s"):format(ema * 1000, 1 / math.max(1e-06, ema), ratio, state.baselineFrameSeconds * 1000, 1 / math.max(1e-06, state.baselineFrameSeconds), elapsed / 60, growthSummary(state.baselineSnapshot, snapshotResources())), true, true)
end

-- 长帧率检测：窗口内长帧过多则报告最差一帧的构成
local function checkHitchRate(nowValue, frameSeconds)
	local baseline = state.baselineFrameSeconds

	if not baseline then
		return
	end

	state.hitchWindowStartedAt = state.hitchWindowStartedAt or nowValue

	if frameSeconds >= math.max(baseline * HITCH_FACTOR, HITCH_MIN_FRAME) then
		state.hitchCount = state.hitchCount + 1

		if frameSeconds > state.hitchWorstSeconds then
			state.hitchWorstSeconds = frameSeconds
			state.hitchWorstUpdate = state.lastUpdateSeconds
			state.hitchWorstDraw = state.lastDrawSeconds
			state.hitchWorstPresent = state.lastPresentSeconds
		end
	end

	if nowValue - state.hitchWindowStartedAt < HITCH_WINDOW then
		return
	end

	local windowElapsed = nowValue - state.hitchWindowStartedAt
	local count = state.hitchCount
	local worst = state.hitchWorstSeconds
	local worstUpdate = state.hitchWorstUpdate
	local worstDraw = state.hitchWorstDraw
	local worstPresent = state.hitchWorstPresent
	state.hitchWindowStartedAt = nowValue
	state.hitchCount = 0
	state.hitchWorstSeconds = 0
	state.hitchWorstPresent = 0
	state.hitchWorstDraw = 0
	state.hitchWorstUpdate = 0

	if count < HITCH_MIN_COUNT then
		return
	end

	if nowValue - state.lastHitchRateLog < HITCH_LOG_INTERVAL then
		return
	end

	state.lastHitchRateLog = nowValue

	logLine("HITCH_RATE", ("%d long frames in %.0f s (baseline %.1f ms); worst %.1f ms " .. "= update %.1f + draw %.1f + present %.1f; session %.1f min; growth: %s"):format(count, windowElapsed, (baseline or 0) * 1000, worst * 1000, worstUpdate * 1000, worstDraw * 1000, worstPresent * 1000, (nowValue - (state.sessionStartedAt or nowValue)) / 60, growthSummary(state.baselineSnapshot, snapshotResources())), true, true)
end

-- 每帧调用：更新脉冲、上下文与帧时间统计
local function onFrame(dt)
	local nowValue = now()
	local frameSeconds = tonumber(dt) or 0

	if frameSeconds ~= frameSeconds or frameSeconds < 0 or frameSeconds == math.huge then
		frameSeconds = 0
	end

	sampleTick(nowValue)

	if hangWatchState.pulse then
		hangWatchState.pulse.frame = (hangWatchState.pulse.frame + 1) % 4294967296.0
		pulseBeat(STAGE.update, nowValue)

		if nowValue - hangWatchState.contextAt >= 1 then
			hangWatchState.contextAt = nowValue

			local ok, context = pcall(contextString, false)

			if ok then
				pulseWriteString("context", "contextSeq", context)
			end
		end
	end

	local focused = true
	local visible = true

	if love and love.window then
		if love.window.hasFocus then
			focused = safeCall(love.window.hasFocus) ~= false
		end

		if love.window.isVisible then
			visible = safeCall(love.window.isVisible) ~= false
		end
	end

	if not focused or not visible then
		state.emaFrameSeconds = nil
		state.slowSeconds = 0

		return
	end

	local clamped = math.min(frameSeconds, 0.5)
	state.emaFrameSeconds = state.emaFrameSeconds and state.emaFrameSeconds * 0.9 + clamped * 0.1 or clamped

	checkFrameRegression(nowValue)
	checkHitchRate(nowValue, clamped)

	if frameSeconds >= 0.25 and nowValue - state.lastStallLog >= 2 then
		state.lastStallLog = nowValue
		logLine("FRAME_STALL", ("frame interval %.1f ms; previous update %.1f ms; previous draw %.1f ms; previous present %.1f ms"):format(frameSeconds * 1000, state.lastUpdateSeconds * 1000, state.lastDrawSeconds * 1000, state.lastPresentSeconds * 1000), true)
	end

	if (state.emaFrameSeconds or 0) >= 0.06666666666666667 then
		state.slowSeconds = state.slowSeconds + math.min(frameSeconds, 0.25)

		if state.slowSeconds >= 1 and nowValue - state.lastLowFpsLog >= 15 then
			state.lastLowFpsLog = nowValue
			logLine("LOW_FPS", ("estimated FPS %.1f; update %.1f ms; draw %.1f ms; present %.1f ms"):format(1 / math.max(0.001, state.emaFrameSeconds), state.lastUpdateSeconds * 1000, state.lastDrawSeconds * 1000, state.lastPresentSeconds * 1000), true)
		end
	else
		state.slowSeconds = math.max(0, state.slowSeconds - frameSeconds * 2)
	end
end

local slowUpdateCheck = function (startedAt)
	local duration = math.max(0, now() - startedAt)
	state.lastUpdateSeconds = duration

	local nowValue = now()

	if duration >= 0.25 and nowValue - state.lastSlowUpdateLog >= 2 then
		state.lastSlowUpdateLog = nowValue
		logLine("SLOW_UPDATE", ("game update took %.1f ms"):format(duration * 1000), true)
	end
end

local slowDrawCheck = function (startedAt)
	local duration = math.max(0, now() - startedAt)
	state.lastDrawSeconds = duration

	local nowValue = now()

	if duration >= 0.25 and nowValue - state.lastSlowDrawLog >= 2 then
		state.lastSlowDrawLog = nowValue
		logLine("SLOW_DRAW", ("render submission took %.1f ms"):format(duration * 1000), true)
	end
end

local slowPresentCheck = function (startedAt)
	local duration = math.max(0, now() - startedAt)
	state.lastPresentSeconds = duration

	local nowValue = now()

	if duration >= 0.25 and nowValue - state.lastSlowPresentLog >= 2 then
		state.lastSlowPresentLog = nowValue
		logLine("SLOW_PRESENT", ("buffer presentation took %.1f ms"):format(duration * 1000), true)
	end
end

function M.shutdown()
	if hangWatchState.pulse then
		hangWatchState.pulse.quit = 1
	end

	closeLogFile(true)
end

function M.environmentReport()
	return env.text
end

function M.environmentSamples()
	return env.samples
end

function M.sampleEnvironment()
	env.nextAt = nil
	sampleTick(now())

	return env.text
end

-- 安装帧钩子并启动卡死监视与资源调用插桩
function M.install()
	if state.installed or not love then
		return
	end

	state.installed = true
	sampleTick(now())

	if love.update then
		local originalUpdate = love.update

		love.update = function (dt)
			local startedAt = now()
			onFrame(dt)

			local result = originalUpdate(dt)
			slowUpdateCheck(startedAt)

			return result
		end
	end

	if love.draw then
		local originalDraw = love.draw

		love.draw = function ()
			local startedAt = now()
			pulseBeat(STAGE.draw, startedAt)

			local result = originalDraw()
			slowDrawCheck(startedAt)

			return result
		end
	end

	if love.graphics and love.graphics.present then
		local originalPresent = love.graphics.present

		love.graphics.present = function (...)
			local startedAt = now()
			pulseBeat(STAGE.present, startedAt)

			local result = originalPresent(...)
			slowPresentCheck(startedAt)
			pulseBeat(STAGE.events, now())

			return result
		end
	end

	pcall(function ()
		if not startHangWatch() then
			return
		end

		for _, target in ipairs({
			{
				love.graphics,
				"newImage"
			},
			{
				love.graphics,
				"newFont"
			},
			{
				love.graphics,
				"newImageFont"
			},
			{
				love.graphics,
				"newShader"
			},
			{
				love.graphics,
				"newCanvas"
			},
			{
				love.graphics,
				"newVideo"
			},
			{
				love.audio,
				"newSource"
			},
			{
				love.sound,
				"newSoundData"
			},
			{
				love.image,
				"newImageData"
			},
			{
				love.window,
				"setMode"
			},
			{
				love.window,
				"updateMode"
			},
			{
				love.window,
				"setFullscreen"
			}
		}) do
			hangWatchCall(target[1], target[2], target[2])
		end
	end)

	local originalQuit = love.quit

	love.quit = function (...)
		local result = originalQuit and originalQuit(...) or nil

		if result == true then
			return true
		end

		M.shutdown()

		return result
	end
end

return M
