-- conf.lua (reconstructed from LuaJIT bytecode, stripped/GC64)
-- Original: conf.lua (the LOVE config file; in this build it is bytecode)
-- Runs before the game: DPI awareness + Windows renderer env setup,
-- identity (save folder) resolution, early error handler, bundled-runtime
-- relaunch check, and love.conf itself (window size/mode from saved settings).

-- 1. Ask Windows for per-monitor DPI awareness (best effort, any platform:
--    everything is pcall-wrapped and silently skipped when unavailable).
do
	local okFfi, ffi = pcall(require, "ffi")

	if okFfi and ffi then
		if pcall(function ()
			ffi.cdef(" int SetProcessDpiAwarenessContext(void* value); ")
		end) then
			local okUser32, user32 = pcall(ffi.load, "user32")

			if okUser32 and user32 then
				pcall(function ()
					return user32.SetProcessDpiAwarenessContext(ffi.cast("void*", -4))
				end)
			end
		end

		if pcall(function ()
			ffi.cdef(" int SetProcessDPIAware(void); ")
		end) then
			local okUser32, user32 = pcall(ffi.load, "user32")

			if okUser32 and user32 then
				pcall(function ()
					return user32.SetProcessDPIAware()
				end)
			end
		end
	end
end

-- 2. On Windows, force the OpenGL ES renderer path via SDL env vars.
if jit and jit.os == "Windows" then
	local okFfi, ffi = pcall(require, "ffi")

	if not okFfi or not ffi then
		error("SlotBound requires LuaJIT FFI to select its Windows D3D11 renderer")
	end

	pcall(ffi.cdef, "      int SDL_setenv(const char *name, const char *value, int overwrite);\n    ")

	local okSdl, sdl = pcall(ffi.load, "SDL2")

	if not okSdl or not sdl then
		error("SlotBound could not load SDL2 for its Windows renderer setup")
	end

	local function setRendererEnv(name, value)
		local ok, result = pcall(sdl.SDL_setenv, name, value, 1)

		if not ok or result ~= 0 then
			error(("SlotBound could not set Windows renderer value %s"):format(name))
		end
	end

	setRendererEnv("LOVE_GRAPHICS_USE_OPENGLES", "1")
	setRendererEnv("SDL_OPENGL_ES_DRIVER", "1")
	setRendererEnv("LOVE_GRAPHICS_VSYNC_DWM", "0")
end

-- Build-time switch (false in this build), also published as a global.
-- The review identity below only triggers when this is true.
local reviewBuild = false

SlotboundReviewBuild = reviewBuild

-- Which identity (save directory name) to use: a release.flag file whose
-- trimmed content is "full" means the full build (or the review build,
-- when the build-time switch above is on).
local function computeIdentity()
	local filesystem = love and love.filesystem

	local ok, isFull = pcall(function ()
		return filesystem.getInfo("release.flag", "file") ~= nil and filesystem.read("release.flag"):lower():match("^%s*(.-)%s*$") == "full"
	end)

	if ok and isFull and reviewBuild then
		return "slotbound_review"
	end

	return ok and isFull and "slotbound_full" or "slotbound"
end

if love and love.filesystem and love.filesystem.setIdentity then
	pcall(love.filesystem.setIdentity, "slotbound", true)

	local identity = computeIdentity()

	if identity ~= "slotbound" then
		pcall(love.filesystem.setIdentity, identity, true)
	end
end

RuntimeDiagnostics = RuntimeDiagnostics or require("src.runtime_diagnostics")

RuntimeDiagnostics.installEarlyErrorHandler()

if require("src.audio.runtime_bootstrap").relaunchBundledWindowsRuntimeBeforeWindow() then
	os.exit(0)
end

local platformWindow = require("src.platform_window")

function love.conf(t)
	t.gammacorrect = false

	local displayMode, vsyncEnabled, windowScale = nil, nil, nil

	local okSave, saveModule = pcall(require, "src.save")
	local saved = okSave and saveModule and saveModule.load and saveModule.load() or nil

	displayMode = saved and saved.settings and saved.settings.displayMode or nil

	if saved and saved.settings then
		vsyncEnabled = saved.settings.vsyncEnabled
		windowScale = saved.settings.windowScale
	end

	if displayMode ~= "windowed" and displayMode ~= "fullscreen" and displayMode ~= "borderless" then
		displayMode = "borderless"
	end

	local borderless = platformWindow.isBorderlessWindowMode(displayMode)

	local x, y, width, height = nil, nil, nil, nil

	if borderless and platformWindow.getPrimaryDesktopArea then
		x, y, width, height = platformWindow.getPrimaryDesktopArea()

		if width and height and platformWindow.getBorderlessWindowBounds then
			x, y, width, height = platformWindow.getBorderlessWindowBounds(x, y, width, height)
		end
	end

	t.window.title = "Slotbound"
	t.window.icon = "icon.png"

	local scaledWidth, scaledHeight = platformWindow.windowSizeForScale(platformWindow.clampWindowScale(windowScale, platformWindow.windowUsableArea()))

	t.window.width = borderless and (width or 0) or scaledWidth
	t.window.height = borderless and (height or 0) or scaledHeight
	t.window.highdpi = true
	t.window.usedpiscale = false
	t.window.msaa = 0
	t.window.stencil = false
	t.window.vsync = platformWindow.vsyncForMode(displayMode, vsyncEnabled)
	t.window.resizable = false
	t.window.fullscreen = platformWindow.isFullscreenMode(displayMode)
	t.window.fullscreentype = platformWindow.fullscreenTypeForMode(displayMode)
	t.window.borderless = borderless
	t.window.centered = not borderless

	if borderless then
		t.window.x = x or 0
		t.window.y = y or 0
	end

	t.window.visible = true
	t.identity = computeIdentity()
	t.appendidentity = true
end
