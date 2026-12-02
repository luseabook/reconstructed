-- release_package.lua (还原)
-- 原文件: Slotbound-iOS/src/release_package.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 受保护游戏包 (SBPKG001) 的解密与可信启动。boot() 校验运行环境后,
--           用 Windows BCrypt (AES-256-GCM) 解密 .sbpack, 挂载为虚拟文件系统,
--           并安装一个只允许从该加密包加载 main/src 模块的 package loader。
--           decrypt() 单独导出供 boot 调用 (经模块表动态查找)。

local MAGIC = "SBPKG001"
local HEADER_SIZE = 36
local MAX_PACKAGE_SIZE = 536870912 + 36

local M = {}

local function fail(detail)
	error("SlotBound could not open its protected game package. " .. "Please reinstall an official copy. (" .. detail .. ")", 0)
end

local function isWindowsX64()
	return jit and jit.os == "Windows" and jit.arch == "x64"
end

-- 把 ASCII 字符串逐字节写入 uint16_t 缓冲 (UTF-16LE 宽字符串, 尾部留 0)
local function toWideBuffer(ffi, text)
	local buffer = ffi.new("uint16_t[?]", #text + 1)

	for i = 1, #text do
		buffer[i - 1] = text:byte(i)
	end

	return buffer
end

-- 加载 bcrypt.dll 并解析所需的 BCrypt 函数, 返回 ffi 与函数表
local function loadCrypto()
	if not isWindowsX64() then
		fail("Windows x64 is required")
	end

	local ok, ffi = pcall(require, "ffi")

	if not ok then
		fail("Windows cryptography is unavailable")
	end

	if not pcall(ffi.typeof, "SBP_AUTH_INFO") then
		ffi.cdef([[
      typedef struct {
        uint32_t cbSize;
        uint32_t dwInfoVersion;
        unsigned char *pbNonce;
        uint32_t cbNonce;
        unsigned char *pbAuthData;
        uint32_t cbAuthData;
        unsigned char *pbTag;
        uint32_t cbTag;
        unsigned char *pbMacContext;
        uint32_t cbMacContext;
        uint32_t cbAAD;
        uint64_t cbData;
        uint32_t dwFlags;
      } SBP_AUTH_INFO;
      int32_t BCryptOpenAlgorithmProvider(void **algorithm,
        const uint16_t *identifier, const uint16_t *implementation,
        uint32_t flags);
      int32_t BCryptSetProperty(void *object, const uint16_t *property,
        unsigned char *input, uint32_t inputSize, uint32_t flags);
      int32_t BCryptGetProperty(void *object, const uint16_t *property,
        unsigned char *output, uint32_t outputSize, uint32_t *resultSize,
        uint32_t flags);
      int32_t BCryptGenerateSymmetricKey(void *algorithm, void **key,
        unsigned char *keyObject, uint32_t keyObjectSize,
        unsigned char *secret, uint32_t secretSize, uint32_t flags);
      int32_t BCryptDecrypt(void *key, unsigned char *input,
        uint32_t inputSize, void *paddingInfo, unsigned char *iv,
        uint32_t ivSize, unsigned char *output, uint32_t outputSize,
        uint32_t *resultSize, uint32_t flags);
      int32_t BCryptDestroyKey(void *key);
      int32_t BCryptCloseAlgorithmProvider(void *algorithm, uint32_t flags);
      uint32_t __stdcall GetSystemDirectoryW(uint16_t *buffer, uint32_t size);
      void * __stdcall LoadLibraryExW(const uint16_t *name,
        void *reserved, uint32_t flags);
      void * __stdcall GetProcAddress(void *library, const char *name);
      int __stdcall FreeLibrary(void *library);
    ]])
	end

	if ffi.sizeof("SBP_AUTH_INFO") ~= 88 then
		fail("unsupported cryptography ABI")
	end

	local okLoad, kernel32 = pcall(ffi.load, "kernel32")

	if not okLoad then
		fail("Windows library loading is unavailable")
	end

	local dirBuffer = ffi.new("uint16_t[32768]")
	local dirLength = tonumber(kernel32.GetSystemDirectoryW(dirBuffer, 32768))
	local suffix = "\\bcrypt.dll"

	if dirLength < 1 or dirLength + #suffix >= 32768 then
		fail("Windows system directory is unavailable")
	end

	for i = 1, #suffix do
		dirBuffer[dirLength + i - 1] = suffix:byte(i)
	end

	dirBuffer[dirLength + #suffix] = 0

	local library = kernel32.LoadLibraryExW(dirBuffer, nil, 2048)

	if library == nil then
		fail("system cryptography is unavailable")
	end

	local crypto = {
		_library = ffi.gc(library, kernel32.FreeLibrary)
	}

	for name, signature in pairs({
		BCryptOpenAlgorithmProvider = "int32_t (*)(void **, const uint16_t *, const uint16_t *, uint32_t)",
		BCryptDecrypt = "int32_t (*)(void *, unsigned char *, uint32_t, void *, unsigned char *, uint32_t, unsigned char *, uint32_t, uint32_t *, uint32_t)",
		BCryptGenerateSymmetricKey = "int32_t (*)(void *, void **, unsigned char *, uint32_t, unsigned char *, uint32_t, uint32_t)",
		BCryptDestroyKey = "int32_t (*)(void *)",
		BCryptGetProperty = "int32_t (*)(void *, const uint16_t *, unsigned char *, uint32_t, uint32_t *, uint32_t)",
		BCryptCloseAlgorithmProvider = "int32_t (*)(void *, uint32_t)",
		BCryptSetProperty = "int32_t (*)(void *, const uint16_t *, unsigned char *, uint32_t, uint32_t)"
	}) do
		local address = kernel32.GetProcAddress(library, name)

		if address == nil then
			fail("required system cryptography is unavailable")
		end

		crypto[name] = ffi.cast(signature, address)
	end

	return ffi, crypto
end

-- 包格式校验: 32 字节密钥, 长度大于包头且不超过上限, 魔数 SBPKG001
local function validatePackage(data, key)
	if type(key) ~= "string" or #key ~= 32 then
		fail("invalid package key")
	end

	if type(data) ~= "string" or #data <= HEADER_SIZE then
		fail("truncated package")
	end

	if MAX_PACKAGE_SIZE < #data then
		fail("package exceeds size limit")
	end

	if data:sub(1, #MAGIC) ~= MAGIC then
		fail("unsupported package format")
	end
end

-- 包头布局 (36 字节): [0..8) AAD, [8..20) nonce, [20..36) GCM tag, 其后为密文
local function decrypt(data, key)
	validatePackage(data, key)

	local ffi, crypto = loadCrypto()
	local algHandle = ffi.new("void *[1]")
	local keyHandle = ffi.new("void *[1]")
	local keyCopy = ffi.new("unsigned char[32]")
	local plaintext = nil
	local keyObject = nil
	local cipherLength = #data - HEADER_SIZE

	ffi.copy(keyCopy, key, 32)

	key = nil

	local function checkStatus(status, message)
		if status ~= 0 then
			fail(message)
		end
	end

	local function cleanup()
		if keyHandle[0] ~= nil then
			crypto.BCryptDestroyKey(keyHandle[0])

			keyHandle[0] = nil
		end

		if keyObject then
			ffi.fill(keyObject, ffi.sizeof(keyObject), 0)
		end

		ffi.fill(keyCopy, ffi.sizeof(keyCopy), 0)

		if plaintext then
			ffi.fill(plaintext, cipherLength, 0)
		end

		if algHandle[0] ~= nil then
			crypto.BCryptCloseAlgorithmProvider(algHandle[0], 0)

			algHandle[0] = nil
		end
	end

	local ok, result = pcall(function ()
		checkStatus(crypto.BCryptOpenAlgorithmProvider(algHandle, toWideBuffer(ffi, "AES"), nil, 0), "AES provider is unavailable")

		local mode = toWideBuffer(ffi, "ChainingModeGCM")

		checkStatus(crypto.BCryptSetProperty(algHandle[0], toWideBuffer(ffi, "ChainingMode"), ffi.cast("unsigned char *", mode), ffi.sizeof(mode), 0), "AES-GCM is unavailable")

		local objLength = ffi.new("uint32_t[1]")
		local resultSize = ffi.new("uint32_t[1]")

		checkStatus(crypto.BCryptGetProperty(algHandle[0], toWideBuffer(ffi, "ObjectLength"), ffi.cast("unsigned char *", objLength), ffi.sizeof(objLength), resultSize, 0), "invalid AES provider")

		if resultSize[0] ~= ffi.sizeof(objLength) or objLength[0] < 1 or objLength[0] > 1048576 then
			fail("invalid AES key allocation")
		end

		keyObject = ffi.new("unsigned char[?]", objLength[0])

		checkStatus(crypto.BCryptGenerateSymmetricKey(algHandle[0], keyHandle, keyObject, objLength[0], keyCopy, 32, 0), "AES key setup failed")
		ffi.fill(keyCopy, ffi.sizeof(keyCopy), 0)

		local nonce = ffi.new("unsigned char[12]")
		local tag = ffi.new("unsigned char[16]")
		local aad = ffi.new("unsigned char[8]")
		local dataPtr = ffi.cast("const unsigned char *", data)

		ffi.copy(nonce, dataPtr + 8, 12)
		ffi.copy(tag, dataPtr + 20, 16)
		ffi.copy(aad, dataPtr, 8)

		local auth = ffi.new("SBP_AUTH_INFO[1]")

		auth[0].cbSize = ffi.sizeof("SBP_AUTH_INFO")
		auth[0].dwInfoVersion = 1
		auth[0].cbNonce = 12
		auth[0].pbNonce = nonce
		auth[0].cbAuthData = 8
		auth[0].pbAuthData = aad
		auth[0].cbTag = 16
		auth[0].pbTag = tag

		plaintext = ffi.new("unsigned char[?]", cipherLength)

		checkStatus(crypto.BCryptDecrypt(keyHandle[0], ffi.cast("unsigned char *", dataPtr + HEADER_SIZE), cipherLength, auth, nil, 0, plaintext, cipherLength, resultSize, 0), "package authentication failed")

		if resultSize[0] ~= cipherLength then
			fail("invalid decrypted length")
		end

		return ffi.string(plaintext, cipherLength)
	end)

	cleanup()

	if not ok then
		error(result, 0)
	end

	return result
end

M.decrypt = decrypt

-- 合法包文件名: 单个路径组件, 不含 ".."
local function isValidPackageName(name)
	return type(name) == "string" and name:match("^[%w_-][%w_.-]*$") and not name:find("..", 1, true)
end

-- 路径比较: 反斜杠转斜杠, 去尾部斜杠, 转小写
local function pathsEqual(a, b)
	if type(a) ~= "string" or type(b) ~= "string" then
		return false
	end

	local function normalize(path)
		return path:gsub("\\", "/"):gsub("/+$", ""):lower()
	end

	return normalize(a) == normalize(b)
end

-- 校验文件的真实来源 (PhysFS real dir) 等于期望来源, 否则报错
local function assertTrustedFile(fs, name, expectedSource)
	if not pathsEqual(fs.getRealDirectory(name), expectedSource) then
		fail("untrusted or missing package file: " .. name)
	end
end

-- 安装受限 loader: 只允许 main 与 src.* 模块, 且文件必须来自期望来源
-- (挂载后的加密包)。返回一个卸载函数, 调用后把 loader 从链中移除。
local function installLoader(fs, expectedSource)
	local loaders = package.loaders or package.searchers

	if type(loaders) ~= "table" then
		fail("Lua module loading is unavailable")
	end

	local getInfo = fs.getInfo
	local getRealDirectory = fs.getRealDirectory
	local loadFile = fs.load

	local function loader(name)
		if type(name) ~= "string" then
			return nil
		end

		local isSrc = name == "src" or name:match("^src[./\\]")

		if name ~= "main" and not isSrc then
			return nil
		end

		if name:find("[^%w_%.]") or name:find("..", 1, true) or name:sub(-1) == "." then
			fail("invalid project module name")
		end

		local base = name:gsub("%.", "/")

		for _, candidate in ipairs({
			base .. ".lua",
			base .. "/init.lua"
		}) do
			if getInfo(candidate, "file") then
				if not pathsEqual(getRealDirectory(candidate), expectedSource) then
					fail("untrusted project module: " .. name)
				end

				local chunk = loadFile(candidate)

				if type(chunk) ~= "function" then
					fail("invalid project module: " .. name)
				end

				return chunk
			end
		end

		fail("missing protected module: " .. name)
	end

	table.insert(loaders, 1, loader)

	local function removeLoader()
		for i = #loaders, 1, -1 do
			if loaders[i] == loader then
				table.remove(loaders, i)
			end
		end
	end

	return removeLoader
end

local function boot(config)
	if type(config) ~= "table" then
		fail("missing package configuration")
	end

	if not isWindowsX64() then
		fail("Windows x64 is required")
	end

	local fs = love and love.filesystem

	if not fs then
		require("love.filesystem")

		fs = love and love.filesystem
	end

	if not fs or not fs.isFused or not fs.getSource or not fs.getRealDirectory or not fs.getInfo or not fs.read or not fs.newFileData or not fs.mount or not fs.setIdentity or not fs.load then
		fail("required filesystem support is unavailable")
	end

	if not fs.isFused() and config.allowUnfused ~= true then
		fail("run the official Slotbound executable")
	end

	local payloadName = config.payload or "content.sbpack"
	local archiveName = config.archiveName or "slotbound-protected.zip"

	if not isValidPackageName(payloadName) or not isValidPackageName(archiveName) or payloadName == archiveName then
		fail("invalid package filename")
	end

	fs.setIdentity("slotbound", true)
	assertTrustedFile(fs, payloadName, fs.getSource())

	local info = fs.getInfo(payloadName, "file")

	if not info or type(info.size) ~= "number" or info.size <= HEADER_SIZE or MAX_PACKAGE_SIZE < info.size then
		fail("invalid package size")
	end

	local data = fs.read(payloadName)

	if type(data) ~= "string" or #data ~= info.size then
		fail("could not read the complete package")
	end

	local key = config.key

	config.key = nil

	local decrypted = M.decrypt(data, key)

	key = nil
	data = nil

	local fileData = fs.newFileData(decrypted, archiveName)

	decrypted = nil

	if not fs.mount(fileData, "", false) then
		fail("invalid protected archive")
	end

	local removeLoader = nil
	local ok, result = pcall(function ()
		assertTrustedFile(fs, "conf.lua", archiveName)
		assertTrustedFile(fs, "main.lua", archiveName)
		assertTrustedFile(fs, "release.flag", archiveName)

		removeLoader = installLoader(fs, archiveName)

		local confChunk = fs.load("conf.lua")

		if type(confChunk) ~= "function" then
			fail("invalid protected configuration")
		end

		confChunk()

		return true
	end)

	if not ok then
		if removeLoader then
			removeLoader()
		end

		if fs.unmount then
			pcall(fs.unmount, fileData)
		end

		error(result, 0)
	end

	return result
end

M.boot = boot

return M
