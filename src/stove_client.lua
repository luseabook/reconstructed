-- stove_client.lua (reconstructed from LuaJIT bytecode, stripped/GC64)
-- Original: Slotbound-iOS/src/stove_client.lua
-- STOVE platform client: detects the native SbStove bridge via FFI, polls
-- notices, resolves the STOVE user, and serves GET/POST requests through a
-- love.thread worker that speaks WinHTTP (Windows-only HTTPS off the main
-- thread). Mirrors the steam_client interface (noFriends, credential, ...).

local IN_CHANNEL = "slotbound_stove_http_in"
local OUT_CHANNEL = "slotbound_stove_http_out"

local ffi = nil
local presentCache = nil
local started = false
local httpThread = nil
local inChannel = nil
local outChannel = nil
local nextRequestId = 0
local callbacks = {}
local notices = {}
local userCache = nil
local noticeKindBuf = nil
local noticeValueBuf = nil
local noticeSecondsBuf = nil
local noticeTextBuf = nil

-- Thread worker body. It is string.dump'ed and run inside love.thread, so it
-- may only use its parameters and globals (love, require, ...).
local function httpWorker(inName, outName, maxResponse)
	require("love.thread")

	local ffi = require("ffi")
	local inChannel = love.thread.getChannel(inName)
	local outChannel = love.thread.getChannel(outName)

	ffi.cdef([[
    void *WinHttpOpen(const uint16_t *agent, uint32_t access, const uint16_t *proxy, const uint16_t *bypass, uint32_t flags);
    void *WinHttpConnect(void *session, const uint16_t *host, uint16_t port, uint32_t reserved);
    void *WinHttpOpenRequest(void *connect, const uint16_t *verb, const uint16_t *path, const uint16_t *version,
      const uint16_t *referrer, const uint16_t **accept, uint32_t flags);
    int WinHttpSetTimeouts(void *request, int resolve, int connect, int send, int receive);
    int WinHttpSendRequest(void *request, const uint16_t *headers, uint32_t headersLength, const void *optional,
      uint32_t optionalLength, uint32_t totalLength, uintptr_t context);
    int WinHttpReceiveResponse(void *request, void *reserved);
    int WinHttpQueryHeaders(void *request, uint32_t info, const uint16_t *name, void *buffer, uint32_t *length, uint32_t *index);
    int WinHttpQueryDataAvailable(void *request, uint32_t *available);
    int WinHttpReadData(void *request, void *buffer, uint32_t toRead, uint32_t *read);
    int WinHttpCloseHandle(void *handle);
  ]])

	local winhttp = ffi.load("winhttp")

	-- ASCII string -> NUL-terminated uint16_t array (WinHTTP wide strings).
	local function toWide(text)
		local wide = ffi.new("uint16_t[?]", #text + 1)

		for i = 1, #text do
			wide[i - 1] = text:byte(i)
		end

		return wide
	end

	local OPEN_REQUEST_FLAGS = 8388608 -- WINHTTP_FLAG_SECURE
	local QUERY_STATUS_CODE_NUMBER = 536870931 -- WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER

	local session = winhttp.WinHttpOpen(toWide("Slotbound"), 4, nil, nil, 0)

	if session == nil then
		session = winhttp.WinHttpOpen(toWide("Slotbound"), 0, nil, nil, 0)
	end

	local function readBody(request)
		local chunks = {}
		local total = 0
		local available = ffi.new("uint32_t[1]")
		local read = ffi.new("uint32_t[1]")

		while total <= maxResponse do
			if winhttp.WinHttpQueryDataAvailable(request, available) == 0 then
				return nil
			end

			if available[0] == 0 then
				break
			end

			local chunkSize = math.min(tonumber(available[0]), 65536)
			local buffer = ffi.new("uint8_t[?]", chunkSize)

			if winhttp.WinHttpReadData(request, buffer, chunkSize, read) == 0 then
				return nil
			end

			if read[0] == 0 then
				break
			end

			chunks[#chunks + 1] = ffi.string(buffer, read[0])
			total = total + tonumber(read[0])
		end

		if maxResponse < total then
			return nil
		end

		return table.concat(chunks)
	end

	local function doRequest(request)
		local host, path = request.url:match("^https://([^/]+)(/.*)$")

		if not host or session == nil then
			return nil
		end

		local connect = winhttp.WinHttpConnect(session, toWide(host), 443, 0)

		if connect == nil then
			return nil
		end

		local status, body = nil, nil
		local handle = winhttp.WinHttpOpenRequest(connect, toWide(request.method), toWide(path), nil, nil, nil, OPEN_REQUEST_FLAGS)

		if handle ~= nil then
			winhttp.WinHttpSetTimeouts(handle, 10000, 10000, 20000, 20000)

			local headers = nil

			if request.contentType ~= "" then
				headers = toWide("Content-Type: " .. request.contentType)
			end

			local bodyLength = #request.body

			if winhttp.WinHttpSendRequest(handle, headers, headers and 4294967295 or 0, bodyLength > 0 and request.body or nil, bodyLength, bodyLength, 0) ~= 0 and winhttp.WinHttpReceiveResponse(handle, nil) ~= 0 then
				local statusBuffer = ffi.new("uint32_t[1]")
				local statusLength = ffi.new("uint32_t[1]", 4)

				if winhttp.WinHttpQueryHeaders(handle, QUERY_STATUS_CODE_NUMBER, nil, statusBuffer, statusLength, nil) ~= 0 then
					status = tonumber(statusBuffer[0])
					body = readBody(handle)
				end
			end

			winhttp.WinHttpCloseHandle(handle)
		end

		winhttp.WinHttpCloseHandle(connect)

		return status, body
	end

	while true do
		local message = inChannel:demand()

		if type(message) ~= "table" then
			break
		end

		local ok, status, body = pcall(doRequest, message)

		outChannel:push({
			id = message.id,
			status = ok and status or nil,
			body = ok and body or nil,
		})
	end

	if session ~= nil then
		winhttp.WinHttpCloseHandle(session)
	end
end

local M = {
	noFriends = true,
	MAX_RESPONSE = 65536,
}

local function drainHttp()
	if not outChannel then
		return
	end

	while true do
		local message = outChannel:pop()

		if type(message) ~= "table" then
			break
		end

		local callback = callbacks[message.id]

		callbacks[message.id] = nil

		if callback then
			callback(message.status, message.body)
		end
	end
end

function M._drainHttp()
	drainHttp()
end

function M._startHttp()
	if httpThread then
		return true
	end

	inChannel = love.thread.getChannel(IN_CHANNEL)
	outChannel = love.thread.getChannel(OUT_CHANNEL)
	httpThread = love.thread.newThread(love.filesystem.newFileData(string.dump(httpWorker), "stove_http_worker.lua"))
	httpThread:start(IN_CHANNEL, OUT_CHANNEL, M.MAX_RESPONSE)

	return true
end

local function request(method, url, body, contentType, callback)
	if not httpThread or not httpThread:isRunning() then
		callback(nil, nil, "no STOVE")

		return
	end

	nextRequestId = nextRequestId + 1
	callbacks[nextRequestId] = callback
	inChannel:push({
		id = nextRequestId,
		method = method,
		url = url,
		body = body or "",
		contentType = contentType or "",
	})
end

function M.present()
	if presentCache ~= nil then
		return presentCache
	end

	presentCache = false

	local ok, ffiModule = pcall(require, "ffi")

	if not ok then
		return false
	end

	ffi = ffiModule

	pcall(ffi.cdef, [[
    int SbStoveAbi(void);
    void SbStovePoll(void);
    int SbStoveToken(char *out, int capacity);
    int SbStoveUser(char *id, int idCapacity, char *name, int nameCapacity);
    int SbStoveNotice(int *kind, int *value, int *seconds, char *text, int capacity);
  ]])

	presentCache = pcall(function()
		return ffi.C.SbStoveAbi
	end) and ffi.C.SbStoveAbi() == 1

	return presentCache
end

function M.start()
	if not M.present() then
		return false
	end

	if not started then
		started = true

		M._startHttp()

		noticeKindBuf = ffi.new("int[1]")
		noticeValueBuf = ffi.new("int[1]")
		noticeSecondsBuf = ffi.new("int[1]")
		noticeTextBuf = ffi.new("char[1024]")
	end

	return true
end

function M.available()
	return started
end

function M.poll()
	if not started then
		return
	end

	ffi.C.SbStovePoll()

	while ffi.C.SbStoveNotice(noticeKindBuf, noticeValueBuf, noticeSecondsBuf, noticeTextBuf, 1024) == 1 do
		notices[#notices + 1] = {
			kind = noticeKindBuf[0],
			value = noticeValueBuf[0],
			seconds = noticeSecondsBuf[0],
			text = ffi.string(noticeTextBuf),
		}
	end

	drainHttp()
end

function M.takeNotice()
	return table.remove(notices, 1)
end

function M.get(url, callback)
	return request("GET", url, nil, nil, callback)
end

function M.post(url, body, contentType, callback)
	return request("POST", url, body, contentType, callback)
end

local function getUser()
	if userCache then
		return userCache
	end

	if not ffi then
		return nil
	end

	local idBuffer = ffi.new("char[32]")
	local nameBuffer = ffi.new("char[256]")

	if ffi.C.SbStoveUser(idBuffer, 32, nameBuffer, 256) ~= 1 then
		return nil
	end

	local id = ffi.string(idBuffer)

	if id == "" or id == "0" then
		return nil
	end

	userCache = {
		key = "stove:" .. id,
		id = id,
		name = ffi.string(nameBuffer),
	}

	return userCache
end

local function escapeJson(value)
	local text = tostring(value)

	return text:gsub("[%c\"\\]", function(char)
		if char == "\"" then
			return "\\\""
		end

		if char == "\\" then
			return "\\\\"
		end

		return string.format("\\u%04x", char:byte())
	end)
end

function M.credential(callback)
	local user = getUser()

	if not user then
		callback(nil)

		return
	end

	local tokenBuffer = ffi.new("char[8192]")
	local token = ffi.C.SbStoveToken(tokenBuffer, 8192) == 1 and ffi.string(tokenBuffer) or ""

	callback("\"stove\":{\"id\":\"" .. user.id .. "\",\"name\":\"" .. escapeJson(user.name) .. "\",\"token\":\"" .. escapeJson(token) .. "\"}", nil)
end

function M.cancelTicket()
end

function M.steamId()
	local user = getUser()

	return user and user.key or nil
end

function M.personaName(id)
	local user = getUser()

	if user and id == user.key then
		return user.name
	end

	return ""
end

function M.shutdown()
	if inChannel then
		inChannel:push("quit")
	end

	started = false
end

return M
