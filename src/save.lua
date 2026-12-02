-- save.lua (reconstructed from LuaJIT bytecode, stripped/GC64)
-- Original: Slotbound-iOS/src/save.lua
-- Module: persistent save-game storage. Serializes the save table to a
--   Lua literal (via a local serializer + src.data.safe_lua_table for
--   parsing/validation) and stores it redundantly: through the LOVE
--   filesystem (fallback files) and, on desktop, in the user's Documents
--   folder (native file IO, with a Windows FFI fast path). Handles the
--   legacy %APPDATA% migration and the review-build save unlock.

local safeTable = require("src.data.safe_lua_table")

local M = {}

local SAVE_FILE = "save.dat"
local SAVE_BACKUP = "save.bak"
local SAVE_TMP = "save.tmp"
local FALLBACK_FILE = "save_fallback.dat"
local FALLBACK_BACKUP = "save_fallback.bak"
local FALLBACK_TMP = "save_fallback.tmp"
local MAX_SAVE_BYTES = 50331648
local MIGRATED_KEY = "legacy_appdata_migrated_v1"

local cachedFullEdition = nil
local lastSavedContent = nil

function M.isFullEdition()
	if cachedFullEdition == nil then
		local full = false

		if love and love.filesystem and love.filesystem.getInfo and love.filesystem.read and love.filesystem.getInfo("release.flag", "file") then
			local ok, content = pcall(love.filesystem.read, "release.flag")

			full = ok and type(content) == "string" and content:lower():match("^%s*(.-)%s*$") == "full"
		end

		cachedFullEdition = full
	end

	return cachedFullEdition
end

function M.isReviewBuild()
	return M.isFullEdition() and rawget(_G, "SlotboundReviewBuild") == true
end

function M.identity()
	if M.isReviewBuild() then
		return "slotbound_review"
	end

	return M.isFullEdition() and "slotbound_full" or "slotbound"
end

-- Display name of the current edition, used as the per-app folder name
-- inside the user's Documents directory.
local function appName()
	if M.isReviewBuild() then
		return "SlotBound Review"
	end

	return M.isFullEdition() and "SlotBound Full" or "SlotBound"
end

M.REVIEW_ORIGINITE = 99999
M.REVIEW_DIFFICULTIES = 3
M.REVIEW_STAGES = 6

-- Review builds get every stage/difficulty unlocked and a floor of
-- REVIEW_ORIGINITE originite, applied to a (possibly partial) save.
function M.reviewPrepare(data)
	if not M.isReviewBuild() then
		return data
	end

	data = type(data) == "table" and data or {}
	data.unlockedStages = type(data.unlockedStages) == "table" and data.unlockedStages or {}
	data.clearedDifficulties = type(data.clearedDifficulties) == "table" and data.clearedDifficulties or {}
	data.unlockedDifficulties = type(data.unlockedDifficulties) == "table" and data.unlockedDifficulties or {}

	for stage = 1, M.REVIEW_STAGES do
		data.unlockedStages[stage] = true

		local cleared = type(data.clearedDifficulties[stage]) == "table" and data.clearedDifficulties[stage] or {}
		local unlocked = type(data.unlockedDifficulties[stage]) == "table" and data.unlockedDifficulties[stage] or {}

		for difficulty = 1, M.REVIEW_DIFFICULTIES do
			cleared[difficulty] = true
			unlocked[difficulty] = true
		end

		data.unlockedDifficulties[stage] = unlocked
		data.clearedDifficulties[stage] = cleared
	end

	data.newStages = {}
	data.originite = math.max(tonumber(data.originite) or 0, M.REVIEW_ORIGINITE)

	return data
end

local function nowSeconds()
	if love and love.timer and love.timer.getTime then
		local ok, value = pcall(love.timer.getTime)

		if ok and tonumber(value) then
			return tonumber(value)
		end
	end

	return os.clock()
end

local function recordDiag(operation, startedAt, detail)
	local diag = rawget(_G, "RuntimeDiagnostics")

	if not diag or not diag.recordOperation then
		return
	end

	pcall(diag.recordOperation, operation, nowSeconds() - startedAt, detail)
end

local function isWindows()
	-- NOTE: like the original, this indexes love.system without a nil check
	-- on love itself; it assumes the love global exists.
	return jit and jit.os == "Windows" or love.system and love.system.getOS and love.system.getOS() == "Windows"
end

local function isMac()
	return jit and jit.os == "OSX" or love.system and love.system.getOS and love.system.getOS() == "OS X"
end

local function joinWin(dir, name)
	if not dir or dir == "" then
		return name
	end

	if not name or name == "" then
		return dir
	end

	if dir:sub(-1) == "\\" then
		return dir .. name
	end

	return dir .. "\\" .. name
end

local function joinPosix(dir, name)
	if not dir or dir == "" then
		return name
	end

	if not name or name == "" then
		return dir
	end

	if dir:sub(-1) == "/" then
		return dir .. name
	end

	return dir .. "/" .. name
end

-- Encodes a UTF-8 string as a NUL-terminated WCHAR array (UTF-16),
-- for the Windows wide-string APIs.
local function utf8ToWide(ffi, text)
	local str = tostring(text or "")
	local codepoints = {}
	local i = 1
	local length = #str

	while i <= length do
		local byte = str:byte(i)
		local cp = nil

		if byte < 128 then
			cp = byte
			i = i + 1
		elseif byte < 224 then
			local byte2 = str:byte(i + 1)

			if not byte2 then
				break
			end

			cp = byte % 32 * 64 + byte2 % 64
			i = i + 2
		elseif byte < 240 then
			local byte2 = str:byte(i + 1)
			local byte3 = str:byte(i + 2)

			if not byte2 or not byte3 then
				break
			end

			cp = byte % 16 * 4096 + byte2 % 64 * 64 + byte3 % 64
			i = i + 3
		else
			local byte2 = str:byte(i + 1)
			local byte3 = str:byte(i + 2)
			local byte4 = str:byte(i + 3)

			if not byte2 or not byte3 or not byte4 then
				break
			end

			cp = byte % 8 * 262144 + byte2 % 64 * 4096 + byte3 % 64 * 64 + byte4 % 64
			i = i + 4
		end

		if cp <= 65535 then
			codepoints[#codepoints + 1] = cp
		else
			cp = cp - 65536
			codepoints[#codepoints + 1] = 55296 + math.floor(cp / 1024)
			codepoints[#codepoints + 1] = 56320 + cp % 1024
		end
	end

	local wide = ffi.new("WCHAR[?]", #codepoints + 1)

	for j = 1, #codepoints do
		wide[j - 1] = codepoints[j]
	end

	wide[#codepoints] = 0

	return wide
end

-- On Windows, resolves the user's Documents folder through
-- SHGetKnownFolderPath and, on success, installs fast native
-- _ensureDir/_readFile/_writeFile implementations on M (FFI based).
-- The result (possibly nil) is cached on M._documentsDir.
local function getDocumentsDir()
	if M._documentsDir ~= nil then
		return M._documentsDir
	end

	local dir = nil

	if isWindows() then
		local ok, ffi = pcall(require, "ffi")

		if ok and ffi then
			pcall(function ()
				ffi.cdef([[
                    typedef unsigned long DWORD;
                    typedef unsigned short WCHAR;
                    typedef const WCHAR* LPCWSTR;
                    typedef void* HANDLE;
                    typedef void* HWND;
                    typedef struct _GUID {
                        unsigned long  Data1;
                        unsigned short Data2;
                        unsigned short Data3;
                        unsigned char  Data4[8];
                    } GUID;
                    long SHGetKnownFolderPath(const GUID* rfid, DWORD dwFlags, HANDLE hToken, WCHAR** ppszPath);
                    void CoTaskMemFree(void* pv);
                    int SHCreateDirectoryExW(HWND hwnd, LPCWSTR pszPath, void* psa);

                    typedef struct _iobuf FILE;
                    FILE* _wfopen(LPCWSTR filename, LPCWSTR mode);
                    size_t fwrite(const void* ptr, size_t size, size_t nmemb, FILE* stream);
                    size_t fread(void* ptr, size_t size, size_t nmemb, FILE* stream);
                    int fseek(FILE* stream, long offset, int origin);
                    long ftell(FILE* stream);
                    int fclose(FILE* stream);
                ]])
			end)

			local shell32 = ffi.load("shell32")
			local ole32 = ffi.load("ole32")
			local msvcrt = ffi.load("msvcrt")

			local guid = ffi.new("GUID", {
				Data1 = 4258503376.0,
				Data2 = 9103,
				Data3 = 18095,
				Data4 = {
					173,
					180,
					108,
					133,
					72,
					3,
					105,
					199
				}
			})

			local function codepointToUtf8(cp)
				if cp <= 127 then
					return string.char(cp)
				elseif cp <= 2047 then
					return string.char(192 + math.floor(cp / 64), 128 + cp % 64)
				elseif cp <= 65535 then
					return string.char(224 + math.floor(cp / 4096), 128 + math.floor(cp / 64) % 64, 128 + cp % 64)
				else
					return string.char(240 + math.floor(cp / 262144), 128 + math.floor(cp / 4096) % 64, 128 + math.floor(cp / 64) % 64, 128 + cp % 64)
				end
			end

			local function wideToUtf8(wide)
				if wide == nil then
					return nil
				end

				local parts = {}
				local index = 0

				while wide[index] ~= 0 do
					local cp = tonumber(wide[index])
					local out = cp

					if cp >= 55296 and cp <= 56319 then
						local low = tonumber(wide[index + 1])

						if low and low >= 56320 and low <= 57343 then
							out = 65536 + (cp - 55296) * 1024 + (low - 56320)
							index = index + 1
						end
					end

					parts[#parts + 1] = codepointToUtf8(out)
					index = index + 1
				end

				return table.concat(parts)
			end

			local function winEnsureDir(path)
				if not path or path == "" then
					return false
				end

				local result = shell32.SHCreateDirectoryExW(nil, utf8ToWide(ffi, path), nil)

				return result == 0 or result == 183
			end

			local function winReadFile(path)
				local file = msvcrt._wfopen(utf8ToWide(ffi, path), utf8ToWide(ffi, "rb"))

				if file == nil then
					return nil
				end

				msvcrt.fseek(file, 0, 2)

				local size = tonumber(msvcrt.ftell(file)) or 0

				msvcrt.fseek(file, 0, 0)

				if size < 0 or MAX_SAVE_BYTES < size then
					msvcrt.fclose(file)

					return nil
				end

				if size == 0 then
					msvcrt.fclose(file)

					return ""
				end

				local buffer = ffi.new("uint8_t[?]", size)
				local readCount = tonumber(msvcrt.fread(buffer, 1, size, file)) or 0

				msvcrt.fclose(file)

				if readCount <= 0 then
					return nil
				end

				return ffi.string(buffer, readCount)
			end

			local function winWriteFile(path, content)
				local file = msvcrt._wfopen(utf8ToWide(ffi, path), utf8ToWide(ffi, "wb"))

				if file == nil then
					return false
				end

				local data = tostring(content or "")
				local length = #data

				if length > 0 then
					local written = tonumber(msvcrt.fwrite(data, 1, length, file)) or 0
					local closeResult = msvcrt.fclose(file)

					return written == length and closeResult == 0
				end

				return msvcrt.fclose(file) == 0
			end

			local pathPtr = ffi.new("WCHAR*[1]")

			if shell32.SHGetKnownFolderPath(guid, 0, nil, pathPtr) == 0 and pathPtr[0] ~= nil then
				dir = wideToUtf8(pathPtr[0])

				ole32.CoTaskMemFree(pathPtr[0])

				if dir and dir ~= "" then
					M._ensureDir = function (path)
						return winEnsureDir(path)
					end

					M._readFile = function (path)
						return winReadFile(path)
					end

					M._writeFile = function (path, content)
						return winWriteFile(path, content)
					end
				end
			end
		end
	end

	M._documentsDir = dir

	return dir
end

local function addCandidate(list, value, seen)
	if not value or value == "" then
		return
	end

	if seen[value] then
		return
	end

	seen[value] = true

	table.insert(list, value)
end

local function ensureDirPosix(path)
	if not path or path == "" then
		return false
	end

	local result = os.execute("mkdir -p '" .. path:gsub("'", "'\\''") .. "'")

	return result == 0 or result == true
end

-- Candidate Documents roots for the native save location. On Windows
-- these are the Known Folder Documents path plus any OneDrive /
-- USERPROFILE roots (with both "Documents" and the Korean "문서"
-- folder names); elsewhere just ~/Documents.
local function candidateDirs()
	local result = {}
	local seen = {}

	if not isWindows() then
		if isMac() and M.isFullEdition() then
			return result
		end

		local home = os.getenv("HOME") or ""

		if home ~= "" then
			addCandidate(result, joinPosix(home, "Documents"), seen)
		end

		if not M._ensureDir then
			M._ensureDir = ensureDirPosix
		end

		return result
	end

	local documentsDir = getDocumentsDir()

	if documentsDir and documentsDir ~= "" then
		addCandidate(result, documentsDir, seen)
	end

	local bases = {}
	local baseSeen = {}

	addCandidate(bases, os.getenv("OneDrive"), baseSeen)
	addCandidate(bases, os.getenv("OneDriveConsumer"), baseSeen)
	addCandidate(bases, os.getenv("OneDriveCommercial"), baseSeen)
	addCandidate(bases, os.getenv("USERPROFILE"), baseSeen)

	for _, base in ipairs(bases) do
		addCandidate(result, base .. "\\Documents", seen)
		addCandidate(result, base .. "\\문서", seen)
	end

	return result
end

local function readFileNative(path)
	if M._readFile then
		return M._readFile(path)
	end

	local file = io.open(path, "rb")

	if not file then
		return nil
	end

	local data = file:read(MAX_SAVE_BYTES + 1)

	file:close()

	if data and MAX_SAVE_BYTES < #data then
		return nil
	end

	return data
end

local function writeFileNative(path, content)
	if M._writeFile then
		return M._writeFile(path, content)
	end

	local file = io.open(path, "wb")

	if not file then
		return false
	end

	return pcall(function ()
		assert(file:write(content))
		assert(file:flush())
	end) and pcall(function ()
		assert(file:close())
	end)
end

local function joinPath(dir, name)
	if not isWindows() then
		return joinPosix(dir, name)
	end

	return joinWin(dir, name)
end

-- Structural validation of a decoded save table. Also sanitizes a few
-- settings fields in place (drops them when they have the wrong type).
local function validate(data)
	if type(data) ~= "table" then
		return false
	end

	for _, key in ipairs({
		"upgrades",
		"unlockedStages",
		"unlockedDifficulties",
		"clearedDifficulties",
		"newStages",
		"originiteFirstReachedGates",
		"runSaves",
		"settings"
	}) do
		if data[key] ~= nil and type(data[key]) ~= "table" then
			return false
		end
	end

	if data.originite ~= nil and (type(data.originite) ~= "number" or data.originite < 0) then
		return false
	end

	if data.settings then
		local settings = data.settings

		for _, key in ipairs({
			"masterVolume",
			"sfxVolume",
			"battleSfxVolume",
			"bgmVolume"
		}) do
			if settings[key] ~= nil and (type(settings[key]) ~= "number" or settings[key] < 0 or settings[key] > 1) then
				return false
			end
		end

		for _, key in ipairs({
			"displayMode",
			"language"
		}) do
			if settings[key] ~= nil and type(settings[key]) ~= "string" then
				return false
			end
		end

		for _, key in ipairs({
			"tutorialEnabled",
			"vsyncEnabled",
			"screenShake"
		}) do
			if settings[key] ~= nil and type(settings[key]) ~= "boolean" then
				return false
			end
		end

		if settings.windowScale ~= nil and type(settings.windowScale) ~= "number" then
			settings.windowScale = nil
		end

		if settings.fpsCap ~= nil and type(settings.fpsCap) ~= "number" then
			settings.fpsCap = nil
		end

		if settings.cpuStability ~= nil and type(settings.cpuStability) ~= "boolean" then
			settings.cpuStability = nil
		end

		if settings.controls ~= nil and type(settings.controls) ~= "table" then
			settings.controls = nil
		end
	end

	for _, key in ipairs({
		"unlockedDifficulties",
		"clearedDifficulties"
	}) do
		for _, value in pairs(data[key] or {}) do
			if type(value) ~= "table" then
				return false
			end
		end
	end

	return true
end

local function parseSaveText(text)
	if type(text) ~= "string" or text == "" then
		return nil
	end

	local data = safeTable.decode(text)

	if not validate(data) then
		return nil
	end

	return data
end

local function countFlags(value)
	if type(value) ~= "table" then
		return 0
	end

	local count = 0

	for _, item in pairs(value) do
		if item == true then
			count = count + 1
		elseif type(item) == "table" then
			count = count + countFlags(item)
		end
	end

	return count
end

-- Rough "progress score" used to decide whether a legacy save is worth
-- migrating over the current one.
local function saveScore(data)
	if type(data) ~= "table" then
		return -1
	end

	return math.max(0, tonumber(data.originite or 0) or 0)
		+ countFlags(data.upgrades) * 10000
		+ countFlags(data.clearedDifficulties) * 5000
		+ countFlags(data.unlockedStages) * 1000
		+ countFlags(data.unlockedDifficulties) * 500
end

-- Looks for a pre-existing save in the legacy %APPDATA%\slotbound
-- folder (fallback file names), returning the best-scoring valid one.
local function findLegacySave()
	if not isWindows() or M.isFullEdition() then
		return nil
	end

	local appdata = os.getenv("APPDATA")

	if not appdata or appdata == "" then
		return nil
	end

	local dir = joinWin(appdata, "slotbound")
	local best = nil
	local bestScore = -1

	for _, name in ipairs({
		FALLBACK_FILE,
		FALLBACK_BACKUP
	}) do
		local data = parseSaveText(readFileNative(joinWin(dir, name)))
		local score = saveScore(data)

		if bestScore < score then
			bestScore = score
			best = data
		end
	end

	return best
end

-- Writes content to path and reads it back to prove the write landed.
local function writeAndVerify(path, content)
	if not writeFileNative(path, content) then
		return false
	end

	return readFileNative(path) == content
end

local nativeReplace = nil

local function loadNativeReplace()
	local ffi = require("ffi")

	pcall(ffi.cdef, "typedef unsigned short WCHAR;")
	pcall(ffi.cdef, "int MoveFileExW(const unsigned short* from, const unsigned short* to, unsigned long flags);")
	pcall(ffi.cdef, "int ReplaceFileW(const unsigned short* current, const unsigned short* replacement,\n                const unsigned short* backup, unsigned long flags, void* exclude, void* reserved);")

	local kernel32 = ffi.load("kernel32")

	return function (from, to, backup)
		if backup then
			return kernel32.ReplaceFileW(utf8ToWide(ffi, to), utf8ToWide(ffi, from), utf8ToWide(ffi, backup), 0, nil, nil) ~= 0
		end

		return kernel32.MoveFileExW(utf8ToWide(ffi, from), utf8ToWide(ffi, to), 1) ~= 0
	end
end

-- Atomically replaces `to` with `from` (optionally keeping `backup`),
-- using ReplaceFileW/MoveFileExW on Windows and os.rename elsewhere.
local function replaceFile(from, to, backup)
	if M._replaceFile then
		return M._replaceFile(from, to, backup)
	end

	if not isWindows() then
		return os.rename(from, to) ~= nil
	end

	if nativeReplace == nil then
		local ok, impl = pcall(loadNativeReplace)

		nativeReplace = ok and impl or false
	end

	return nativeReplace and nativeReplace(from, to, backup) or false
end

local function loveFsReady()
	if not love or not love.filesystem or not love.filesystem.read or not love.filesystem.write then
		return false
	end

	if love.filesystem.setIdentity then
		pcall(love.filesystem.setIdentity, M.identity(), true)
	end

	return true
end

local function readLoveSave(name)
	if not loveFsReady() then
		return nil
	end

	local ok, data = pcall(love.filesystem.read, name, MAX_SAVE_BYTES + 1)

	if ok and type(data) == "string" and #data <= MAX_SAVE_BYTES then
		return data
	end

	return nil
end

-- Writes the serialized save through the LOVE filesystem: stages it in
-- FALLBACK_TMP, verifies it, backs up the previous FALLBACK_FILE (when
-- it is still meaningful), then moves the tmp file into place inside
-- the LOVE save directory.
local function writeFallback(content)
	if not loveFsReady() then
		return false
	end

	local loveFs = love.filesystem

	if not loveFs.getSaveDirectory then
		return false
	end

	local saveDir = loveFs.getSaveDirectory()

	if type(saveDir) ~= "string" or saveDir == "" then
		return false
	end

	-- Writes `name` through the LOVE filesystem and, once verified,
	-- moves it over `target` inside the save directory.
	local function writeVerified(target, name, data)
		local ok, result = pcall(loveFs.write, name, data)

		if not ok or not result or readLoveSave(name) ~= data then
			return false
		end

		return replaceFile(joinPath(saveDir, name), joinPath(saveDir, target))
	end

	local ok, result = pcall(loveFs.write, FALLBACK_TMP, content)

	if not ok or not result or readLoveSave(FALLBACK_TMP) ~= content then
		return false
	end

	local existing = readLoveSave(FALLBACK_FILE)
	local backupOk = existing and (existing == lastSavedContent or parseSaveText(existing))
	local backupPath = isWindows() and backupOk and joinPath(saveDir, FALLBACK_BACKUP) or nil

	if backupOk and not backupPath then
		if not writeVerified(FALLBACK_BACKUP, FALLBACK_BACKUP .. ".tmp", existing) then
			return false
		end
	end

	if not replaceFile(joinPath(saveDir, FALLBACK_TMP), joinPath(saveDir, FALLBACK_FILE), backupPath) then
		if backupPath and loveFs.getInfo and not loveFs.getInfo(FALLBACK_FILE, "file") and readLoveSave(FALLBACK_BACKUP) == existing then
			replaceFile(backupPath, joinPath(saveDir, FALLBACK_FILE))
		end

		return false
	end

	if readLoveSave(FALLBACK_FILE) ~= content then
		return false
	end

	M._lastSavePath = FALLBACK_FILE
	M._usingFallback = true

	return true
end

-- Writes the serialized save into each candidate Documents folder:
-- stage to .tmp (verified), roll the previous .dat into .bak (via a
-- verified .bak.tmp), then move .tmp over .dat.
local function writeToDirs(content)
	for _, dir in ipairs(candidateDirs()) do
		local dirPath = joinPath(dir, appName())

		if M._ensureDir then
			M._ensureDir(dirPath)
		end

		local datPath = joinPath(dirPath, SAVE_FILE)
		local tmpPath = joinPath(dirPath, SAVE_TMP)
		local bakPath = joinPath(dirPath, SAVE_BACKUP)

		if writeAndVerify(tmpPath, content) then
			local existing = readFileNative(datPath)
			local ok = true

			if existing and parseSaveText(existing) then
				ok = writeAndVerify(bakPath .. ".tmp", existing) and replaceFile(bakPath .. ".tmp", bakPath)
			end

			if ok and replaceFile(tmpPath, datPath) then
				M._lastSavePath = datPath
				M._usingFallback = false

				return true
			end
		end
	end

	return false
end

function M.save(data)
	local startedAt = nowSeconds()

	if not validate(data) or not safeTable.validate(data) then
		return false
	end

	local text = "return " .. M.serialize(data)

	if MAX_SAVE_BYTES < #text then
		return false
	end

	if isWindows() and text == lastSavedContent and love and love.filesystem and love.filesystem.getInfo and love.filesystem.getInfo(FALLBACK_FILE, "file") then
		return true
	end

	local okAppdata = writeFallback(text)
	local okDocuments = false

	if not isWindows() or not okAppdata then
		okDocuments = writeToDirs(text)
	end

	if okAppdata or okDocuments then
		if isWindows() and okAppdata then
			lastSavedContent = text
		end

		recordDiag("save", startedAt, ("bytes=%d, storage=%s"):format(#text, okAppdata and "appdata" or "documents"))

		return true
	end

	M._lastSavePath = nil

	recordDiag("save-failed", startedAt, ("bytes=%d"):format(#text))

	return false
end

function M.load()
	local startedAt = nowSeconds()
	local data = parseSaveText(readLoveSave(FALLBACK_FILE)) or parseSaveText(readLoveSave(FALLBACK_BACKUP))
	local path = data and FALLBACK_FILE or nil
	local fromFallback = data ~= nil

	if not data then
		for _, dir in ipairs(candidateDirs()) do
			local dirPath = joinPath(dir, appName())
			local datData = parseSaveText(readFileNative(joinPath(dirPath, SAVE_FILE)))

			if datData then
				if not data then
					data = datData
					path = joinPath(dirPath, SAVE_FILE)
					fromFallback = false
				end
			else
				local bakData = parseSaveText(readFileNative(joinPath(dirPath, SAVE_BACKUP)))

				if bakData and not data then
					data = bakData
					path = joinPath(dirPath, SAVE_BACKUP)
					fromFallback = false
				end
			end

			if data then
				break
			end
		end
	end

	if readLoveSave(MIGRATED_KEY) ~= "1" then
		local legacy = findLegacySave()

		if legacy and saveScore(data) < saveScore(legacy) then
			if M.save(legacy) then
				pcall(love.filesystem.write, MIGRATED_KEY, "1")
			end

			recordDiag("load-and-migrate-save", startedAt, "legacy save selected")

			return legacy
		end

		pcall(love.filesystem.write, MIGRATED_KEY, "1")
	end

	if data and isWindows() and not fromFallback and M.save(data) then
		path = FALLBACK_FILE
		fromFallback = true
	end

	M._lastSavePath = path
	M._usingFallback = fromFallback

	recordDiag("load-save", startedAt, path and "path=" .. tostring(path) or "no save found")

	return data
end

local function serializeValue(out, value)
	local valueType = type(value)

	if valueType == "number" or valueType == "boolean" then
		out[#out + 1] = tostring(value)
	elseif valueType == "string" then
		out[#out + 1] = string.format("%q", value)
	elseif valueType == "table" then
		out[#out + 1] = "{"

		for key, item in pairs(value) do
			out[#out + 1] = "["

			serializeValue(out, key)

			out[#out + 1] = "]="

			serializeValue(out, item)

			out[#out + 1] = ","
		end

		out[#out + 1] = "}"
	else
		out[#out + 1] = "nil"
	end
end

function M.serialize(data)
	local out = {}

	serializeValue(out, data)

	return table.concat(out)
end

return M
