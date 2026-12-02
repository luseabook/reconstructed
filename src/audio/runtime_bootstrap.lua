-- runtime_bootstrap.lua (reconstructed from LuaJIT bytecode, stripped/GC64)
-- Original: src/audio/runtime_bootstrap.lua
-- Windows-only escape hatch: if the game was started with the wrong LOVE
-- runtime, relaunch it before the window opens using the bundled
-- love/love.exe next to the source, passing a marker flag so the new
-- process does not relaunch itself again.

local RELAUNCH_FLAG = "--slotbound-audio-runtime"
local CP_UTF8 = 65001
local SW_SHOWNORMAL = 1

local function hasRelaunchFlag()
	for _, value in pairs(_G and _G.arg or {}) do
		if value == RELAUNCH_FLAG then
			return true
		end
	end

	return false
end

local function fileExists(path)
	local file = io.open(path, "rb")

	if not file then
		return false
	end

	file:close()

	return true
end

local M = {}

function M.relaunchBundledWindowsRuntimeBeforeWindow()
	local osName = (love and love.system and love.system.getOS and love.system.getOS()) or (jit and jit.os) or nil

	if osName ~= "Windows" or hasRelaunchFlag() then
		return false
	end

	if not (love and love.filesystem and love.filesystem.getSource) then
		return false
	end

	local source = love.filesystem.getSource()

	if not source or source == "" then
		return false
	end

	local exePath = source .. "/love/love.exe"

	if not fileExists(exePath) then
		return false
	end

	local okFfi, ffi = pcall(require, "ffi")

	if not okFfi or not ffi then
		return false
	end

	if not pcall(ffi.cdef, [[
    int32_t __stdcall MultiByteToWideChar(uint32_t codePage,
      uint32_t flags, const char *input, int32_t inputLength,
      uint16_t *output, int32_t outputLength);
    void * __stdcall ShellExecuteW(void *window, const uint16_t *operation,
      const uint16_t *file, const uint16_t *parameters,
      const uint16_t *directory, int32_t showCommand);
  ]]) then
		return false
	end

	local okKernel, kernel32 = pcall(ffi.load, "kernel32")
	local okShell, shell32 = pcall(ffi.load, "shell32")

	if not okKernel or not kernel32 or not okShell or not shell32 then
		return false
	end

	-- Convert a Lua string to a NUL-terminated UTF-16 (wide) buffer.
	local function toWide(text)
		text = tostring(text or "")

		local length = kernel32.MultiByteToWideChar(CP_UTF8, 0, text, #text, nil, 0)

		if length <= 0 then
			return nil
		end

		local buffer = ffi.new("uint16_t[?]", length + 1)

		if kernel32.MultiByteToWideChar(CP_UTF8, 0, text, #text, buffer, length) <= 0 then
			return nil
		end

		buffer[length] = 0

		return buffer
	end

	local operation = toWide("open")
	local file = toWide(exePath)
	local parameters = toWide("\"" .. source .. "\" " .. RELAUNCH_FLAG)
	local directory = toWide(source)

	if not operation or not file or not parameters or not directory then
		return false
	end

	return (tonumber(ffi.cast("intptr_t", shell32.ShellExecuteW(nil, operation, file, parameters, directory, SW_SHOWNORMAL))) or 0) > 32
end

return M
