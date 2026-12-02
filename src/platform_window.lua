-- platform_window.lua (reconstructed from LuaJIT bytecode, stripped/GC64)
-- Original: src/platform_window.lua
-- Platform/window helpers shared by conf.lua and the game: display-mode
-- classification (fullscreen / borderless / windowed), window scale
-- fitting against the usable desktop area, the Windows work area via
-- FFI (for borderless sizing), a 2-second cache for the usable area,
-- and a check for an interactive Windows desktop session.

local function isMacPlatform()
	if jit and jit.os == "OSX" then
		return true
	end

	if love and love.system and love.system.getOS and love.system.getOS() == "OS X" then
		return true
	end

	return false
end

local M = {}

function M.isFullscreenMode(mode)
	if mode == "fullscreen" then
		return true
	end

	if mode ~= "borderless" then
		return false
	end

	return isMacPlatform()
end

function M.isBorderlessWindowMode(mode)
	if mode ~= "borderless" then
		return false
	end

	return not isMacPlatform()
end

function M.fullscreenTypeForMode(mode)
	return "desktop"
end

function M.isWindowsPlatform()
	if jit and jit.os == "Windows" then
		return true
	end

	if love and love.system and love.system.getOS and love.system.getOS() == "Windows" then
		return true
	end

	return false
end

function M.vsyncForMode(mode, vsyncEnabled)
	if vsyncEnabled == false then
		return 0
	end

	return 1
end

function M.getPrimaryDesktopArea()
	local okFfi, ffi = pcall(require, "ffi")

	if not okFfi or not ffi then
		return nil
	end

	if not pcall(ffi.cdef, "    int GetSystemMetrics(int nIndex);\n  ") then
		return nil
	end

	local okUser32, user32 = pcall(ffi.load, "user32")

	if not okUser32 or not user32 then
		return nil
	end

	local width = tonumber(user32.GetSystemMetrics(0))
	local height = tonumber(user32.GetSystemMetrics(1))

	if width and height and width > 0 and height > 0 then
		return 0, 0, width, height
	end

	return nil
end

function M.getBorderlessWindowBounds(x, y, width, height)
	x = tonumber(x) or 0
	y = tonumber(y) or 0
	width = tonumber(width)
	height = tonumber(height)

	if not width or not height or width <= 0 or height <= 0 then
		return x, y, width, height
	end

	return x, y, width, height
end

M.WINDOW_BASE_W = 640
M.WINDOW_BASE_H = 360
M.WINDOW_SCALE_DEFAULT = 2
M.WINDOW_SCALE_MAX = 12

function M.windowSizeForScale(scale)
	scale = math.floor(tonumber(scale) or M.WINDOW_SCALE_DEFAULT)

	return M.WINDOW_BASE_W * scale, M.WINDOW_BASE_H * scale
end

-- Windows work area (desktop minus taskbar) shrunk by the vertical frame
-- thickness of a window with the game's style, via user32 FFI.
-- Returns width, height, or nil when unavailable. The loaded library is
-- cached in windowsLib: nil = not tried yet, false = tried and failed.
local windowsLib = nil

local function windowsWorkArea()
	if windowsLib == false then
		return nil
	end

	if not windowsLib then
		windowsLib = false

		local okFfi, ffi = pcall(require, "ffi")

		if not okFfi or not ffi then
			return nil
		end

		if not pcall(ffi.typeof, "SbWindowRect") and not pcall(ffi.cdef, "typedef struct SbWindowRect { int32_t left, top, right, bottom; } SbWindowRect;") then
			return nil
		end

		if not pcall(ffi.cdef, [[
      int32_t SystemParametersInfoW(uint32_t action, uint32_t param, void *value, uint32_t flags);
      int32_t AdjustWindowRectEx(SbWindowRect *rect, uint32_t style, int32_t menu, uint32_t exStyle);
      int32_t AdjustWindowRectExForDpi(SbWindowRect *rect, uint32_t style, int32_t menu,
        uint32_t exStyle, uint32_t dpi);
      uint32_t GetDpiForSystem(void);
    ]]) then
			return nil
		end

		local okUser32, user32 = pcall(ffi.load, "user32")

		if not okUser32 or not user32 then
			return nil
		end

		windowsLib = {
			ffi = ffi,
			user32 = user32
		}
	end

	local ffi = windowsLib.ffi
	local user32 = windowsLib.user32
	local style = 13238272
	local workRect = ffi.new("SbWindowRect")

	if user32.SystemParametersInfoW(48, 0, workRect, 0) == 0 then
		return nil
	end

	local frameRect = ffi.new("SbWindowRect")
	local okAdjust, adjustResult = pcall(function ()
		return user32.AdjustWindowRectExForDpi(frameRect, style, 0, 0, user32.GetDpiForSystem())
	end)

	if not okAdjust or adjustResult == 0 then
		frameRect.bottom = 0
		frameRect.right = 0
		frameRect.top = 0
		frameRect.left = 0

		if user32.AdjustWindowRectEx(frameRect, style, 0, 0) == 0 then
			return nil
		end
	end

	local width = workRect.right - workRect.left
	local height = workRect.bottom - workRect.top - (frameRect.bottom - frameRect.top)

	if width > 0 and height > 0 then
		return width, height
	end

	return nil
end

local usableAreaCache = {}

function M.windowUsableArea()
	local now = (love and love.timer and love.timer.getTime and love.timer.getTime()) or nil

	if now and usableAreaCache.at and now - usableAreaCache.at < 2 then
		return usableAreaCache.w, usableAreaCache.h
	end

	local width, height = nil, nil

	if M.isWindowsPlatform() then
		local ok, areaWidth, areaHeight = pcall(windowsWorkArea)

		if ok then
			width = areaWidth
			height = areaHeight
		end
	elseif love and love.window and love.window.getDesktopDimensions then
		local ok, desktopWidth, desktopHeight = pcall(love.window.getDesktopDimensions, 1)

		if ok and desktopWidth and desktopHeight and desktopWidth > 0 and desktopHeight > 0 then
			height = desktopHeight - math.max(96, math.floor(desktopHeight * 0.08))
			width = desktopWidth
		end
	end

	if now then
		usableAreaCache.at = now
		usableAreaCache.w = width
		usableAreaCache.h = height
	end

	return width, height
end

local function fitsScale(scale, width, height)
	return width >= M.WINDOW_BASE_W * scale and height >= M.WINDOW_BASE_H * scale
end

function M.clampWindowScale(scale, width, height)
	scale = tonumber(scale)

	if not scale or scale ~= scale then
		scale = M.WINDOW_SCALE_DEFAULT
	end

	scale = math.max(M.WINDOW_SCALE_DEFAULT, math.min(M.WINDOW_SCALE_MAX, math.floor(scale)))
	width = tonumber(width)
	height = tonumber(height)

	if width and height then
		while M.WINDOW_SCALE_DEFAULT < scale and not fitsScale(scale, width, height) do
			scale = scale - 1
		end
	end

	return scale
end

function M.windowScales(width, height)
	local scales = { M.WINDOW_SCALE_DEFAULT }

	width = tonumber(width)
	height = tonumber(height)

	if width and height then
		for scale = M.WINDOW_SCALE_DEFAULT + 1, M.WINDOW_SCALE_MAX do
			if not fitsScale(scale, width, height) then
				break
			end

			scales[#scales + 1] = scale
		end
	end

	return scales
end

-- user32 desktop-session library for isInteractiveDesktopAvailable.
-- desktopLib/desktopLibTried cache the load attempt (success or failure).
local desktopLib = nil
local desktopLibTried = false

local function loadDesktopLib()
	if desktopLibTried then
		return desktopLib
	end

	desktopLibTried = true

	local okFfi, ffi = pcall(require, "ffi")

	if not okFfi or not ffi then
		return nil
	end

	if not pcall(ffi.cdef, [[
    void * __stdcall OpenInputDesktop(uint32_t flags, int32_t inherit,
      uint32_t desiredAccess);
    int32_t __stdcall GetUserObjectInformationW(void *object, int32_t index,
      void *info, uint32_t infoLength, uint32_t *needed);
    int32_t __stdcall CloseDesktop(void *desktop);
  ]]) then
		return nil
	end

	local okUser32, user32 = pcall(ffi.load, "user32")

	if not okUser32 or not user32 then
		return nil
	end

	desktopLib = {
		ffi = ffi,
		user32 = user32
	}

	return desktopLib
end

function M.isInteractiveDesktopAvailable(osName)
	if osName ~= "Windows" then
		return nil
	end

	local lib = loadDesktopLib()

	if not lib then
		return nil
	end

	local ffi = lib.ffi
	local user32 = lib.user32
	local desiredAccess = 1
	local infoIndex = 2
	local desktop = user32.OpenInputDesktop(0, 0, desiredAccess)

	if desktop == nil or desktop == ffi.NULL then
		return false
	end

	local needed = ffi.new("uint32_t[1]")

	user32.GetUserObjectInformationW(desktop, infoIndex, nil, 0, needed)

	local name = nil
	local neededBytes = tonumber(needed[0]) or 0

	if neededBytes >= 2 and neededBytes <= 1024 then
		local buffer = ffi.new("uint16_t[?]", math.floor(neededBytes / 2) + 1)

		if user32.GetUserObjectInformationW(desktop, infoIndex, buffer, neededBytes, needed) ~= 0 then
			local chars = {}

			for i = 0, math.floor(neededBytes / 2) do
				local code = tonumber(buffer[i]) or 0

				if code == 0 then
					break
				end

				if code < 128 then
					chars[#chars + 1] = string.char(code)
				end
			end

			name = table.concat(chars)
		end
	end

	user32.CloseDesktop(desktop)

	if not name or name == "" then
		return nil
	end

	return name:lower() == "default"
end

return M
