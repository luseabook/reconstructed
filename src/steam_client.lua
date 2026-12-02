-- steam_client.lua (由 LuaJIT 字节码反编译 + 对照反汇编手工修正)
-- 原文件: Slotbound-iOS/src/steam_client.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: Steam 客户端封装 (经 ffi 调 Steamworks Flat API, 手动分发回调)。
-- 提供: Web 认证票据、HTTP 请求、排行榜查找/下载、好友昵称、成就/统计、
--       覆盖层 (overlay) 状态。所有异步操作都以回调 + poll() 队列方式完成。

-- Steam 回调 ID (k_iCallback)
local CB_WEB_TICKET = 168 -- GetAuthTicketForWebApi 的应答 (经 SbSteam 垫片转发)
local CB_CALL_COMPLETED = 703 -- SteamAPICallCompleted_t
local CB_HTTP_COMPLETED = 2101 -- HTTPRequestCompleted_t
local CB_OVERLAY_ACTIVATED = 331 -- GameOverlayActivated_t
local CB_STATS_RECEIVED = 1101 -- UserStatsReceived_t
local CB_FIND_RESULT = 1104 -- LeaderboardFindResult_t
local CB_SCORES_DOWNLOADED = 1105 -- LeaderboardScoresDownloaded_t
local RESULT_OK = 1 -- EResult k_EResultOK
local HTTP_METHOD_GET = 1 -- EHTTPMethod k_EHTTPMethodGET
local HTTP_METHOD_POST = 3 -- EHTTPMethod k_EHTTPMethodPOST

local CDEF_MAIN = [[
typedef struct SbSteamCallbackMsg { int32_t user; int callback; uint8_t *param; int size; } SbSteamCallbackMsg;
typedef struct SbSteamCallCompleted { uint64_t call; int callback; uint32_t size; } SbSteamCallCompleted;
typedef struct SbSteamWebTicket { uint32_t ticket; int result; int size; uint8_t bytes[2560]; } SbSteamWebTicket;
typedef struct SbSteamHttpDone { uint32_t request; uint64_t context; bool ok; int status; uint32_t size; } SbSteamHttpDone;
int SteamAPI_InitFlat(char *error);
bool SteamAPI_Init(void);
void SteamAPI_Shutdown(void);
void SteamAPI_ManualDispatch_Init(void);
int32_t SteamAPI_GetHSteamPipe(void);
void SteamAPI_ManualDispatch_RunFrame(int32_t pipe);
bool SteamAPI_ManualDispatch_GetNextCallback(int32_t pipe, SbSteamCallbackMsg *msg);
void SteamAPI_ManualDispatch_FreeLastCallback(int32_t pipe);
bool SteamAPI_ManualDispatch_GetAPICallResult(int32_t pipe, uint64_t call, void *out, int size, int expected, bool *failed);
void *SteamAPI_SteamUser_v023(void);
uint32_t SteamAPI_ISteamUser_GetAuthTicketForWebApi(void *user, const char *identity);
void SteamAPI_ISteamUser_CancelAuthTicket(void *user, uint32_t ticket);
uint64_t SteamAPI_ISteamUser_GetSteamID(void *user);
void *SteamAPI_SteamHTTP_v003(void);
uint32_t SteamAPI_ISteamHTTP_CreateHTTPRequest(void *http, int method, const char *url);
bool SteamAPI_ISteamHTTP_SetHTTPRequestNetworkActivityTimeout(void *http, uint32_t request, uint32_t seconds);
bool SteamAPI_ISteamHTTP_SetHTTPRequestRawPostBody(void *http, uint32_t request, const char *type, const char *body, uint32_t size);
bool SteamAPI_ISteamHTTP_SendHTTPRequest(void *http, uint32_t request, uint64_t *call);
bool SteamAPI_ISteamHTTP_GetHTTPResponseBodySize(void *http, uint32_t request, uint32_t *size);
bool SteamAPI_ISteamHTTP_GetHTTPResponseBodyData(void *http, uint32_t request, uint8_t *data, uint32_t size);
bool SteamAPI_ISteamHTTP_ReleaseHTTPRequest(void *http, uint32_t request);
]]
local CDEF_SETENV_WINDOWS = "int SetEnvironmentVariableA(const char *name, const char *value);"
local CDEF_SETENV_POSIX = "int setenv(const char *name, const char *value, int overwrite);"
local CDEF_LEADERBOARD = [[
typedef struct SbSteamFindBoard { uint64_t board; uint8_t found; } SbSteamFindBoard;
typedef struct SbSteamScores { uint64_t board; uint64_t entries; int count; } SbSteamScores;
typedef struct SbSteamEntry { uint64_t user; int32_t rank; int32_t score; int32_t details; uint64_t ugc; } SbSteamEntry;
typedef struct SbSteamStatsReceived { uint64_t game; int result; uint64_t user; } SbSteamStatsReceived;
void *SteamAPI_SteamUserStats_v012(void);
void *SteamAPI_SteamUserStats_v013(void);
uint64_t SteamAPI_ISteamUserStats_FindLeaderboard(void *stats, const char *name);
int SteamAPI_ISteamUserStats_GetLeaderboardEntryCount(void *stats, uint64_t board);
uint64_t SteamAPI_ISteamUserStats_DownloadLeaderboardEntries(void *stats, uint64_t board, int request, int from, int to);
uint64_t SteamAPI_ISteamUserStats_DownloadLeaderboardEntriesForUsers(void *stats, uint64_t board, uint64_t *users, int count);
bool SteamAPI_ISteamUserStats_GetDownloadedLeaderboardEntry(void *stats, uint64_t entries, int index, SbSteamEntry *entry, int32_t *details, int max);
void *SteamAPI_SteamFriends_v017(void);
void *SteamAPI_SteamFriends_v018(void);
const char *SteamAPI_ISteamFriends_GetFriendPersonaName(void *friends, uint64_t id);
bool SteamAPI_ISteamFriends_RequestUserInformation(void *friends, uint64_t id, bool nameOnly);
void *SteamAPI_SteamUtils_v010(void);
void *SteamAPI_SteamUtils_v011(void);
const char *SteamAPI_ISteamUtils_GetIPCountry(void *utils);
]]
local CDEF_ACHIEVEMENTS = [[
bool SteamAPI_ISteamUserStats_RequestCurrentStats(void *stats);
bool SteamAPI_ISteamUserStats_SetAchievement(void *stats, const char *name);
bool SteamAPI_ISteamUserStats_StoreStats(void *stats);
]]

local ffi = nil
local lib = nil
local pipe = nil
local userIface = nil
local httpIface = nil
local statsIface = nil
local friendsIface = nil
local utilsIface = nil
local callbackMsg = nil
local state = {
	started = false,
	owned = false,
	tried = false,
}
local pendingTickets = {}
local pendingCalls = {}
local requestedNames = {}

local M = {}

M.APP_ID = 4459590
M.IDENTITY = "slotbound-lb"
M.TICKET_TIMEOUT = 15
M.HTTP_TIMEOUT = 20
M.MAX_RESPONSE = 65536
M.STATS_WAIT = 30
M.REQUEST = {
	friends = 2,
	around = 1,
	global = 0,
}

local function now()
	if love and love.timer and love.timer.getTime then
		return love.timer.getTime()
	end

	return os.clock()
end

function M.toHex(text)
	return (text:gsub(".", function (char)
		return ("%02x"):format(char:byte())
	end))
end

-- 非 Windows 平台结构体需 4 字节打包, 否则与原生布局对不上
local function packCdef(text)
	if ffi.os == "Windows" then
		return text
	end

	return "#pragma pack(push, 4)\n" .. text .. "\n#pragma pack(pop)\n"
end

function M.declare()
	ffi = ffi or require("ffi")

	pcall(ffi.cdef, packCdef(CDEF_MAIN))
	pcall(ffi.cdef, ffi.os == "Windows" and CDEF_SETENV_WINDOWS or CDEF_SETENV_POSIX)
	pcall(ffi.cdef, packCdef(CDEF_LEADERBOARD))
	pcall(ffi.cdef, CDEF_ACHIEVEMENTS)

	return ffi
end

-- 发行包里带 release.flag 时, 认为 Steam 已由宿主 (LiveContainer/启动器) 初始化
local function hasReleaseFlag()
	local fs = love and love.filesystem

	return fs and fs.getInfo and fs.getInfo("release.flag", "file") ~= nil or false
end

local function init(opts)
	M.declare()

	local isWindows64 = ffi.os == "Windows" and ffi.arch == "x64"
	local isMac64 = ffi.os == "OSX" and (ffi.arch == "arm64" or ffi.arch == "x64")

	if not isWindows64 and not isMac64 then
		error("Steam needs 64-bit Windows or macOS", 0)
	end

	if hasReleaseFlag() and not opts.dllPath then
		lib = isWindows64 and ffi.load("steam_api64") or ffi.C
		pipe = lib.SteamAPI_GetHSteamPipe()

		if pipe == 0 then
			error("Steam is not initialized", 0)
		end
	else
		local path = opts.dllPath or (love and love.filesystem and love.filesystem.getSource and love.filesystem.getSource() or ".") .. (isWindows64 and "/love/steam_api64.dll" or "/love/macos/libsteam_api.dylib")
		local file = io.open(path, "rb")

		if not file then
			error("no Steam runtime at " .. tostring(path), 0)
		end

		file:close()

		lib = ffi.load(path)

		if not isWindows64 then
			ffi.C.setenv("SteamAppId", tostring(M.APP_ID), 1)
		else
			ffi.load("kernel32").SetEnvironmentVariableA("SteamAppId", tostring(M.APP_ID))
		end

		local okFlat, initFlat = pcall(function ()
			return lib.SteamAPI_InitFlat
		end)

		if okFlat and initFlat ~= nil then
			local errbuf = ffi.new("char[1024]")

			if initFlat(errbuf) ~= 0 then
				error("Steam did not start: " .. ffi.string(errbuf), 0)
			end
		elseif not lib.SteamAPI_Init() then
			error("Steam did not start", 0)
		end

		state.owned = true

		lib.SteamAPI_ManualDispatch_Init()

		pipe = lib.SteamAPI_GetHSteamPipe()
	end

	-- 按版本名列表依次尝试取接口 (新旧 SDK 接口名不同), 返回接口与命中的名字
	local function pickInterface(names)
		for _, name in ipairs(names) do
			local ok, getter = pcall(function ()
				return lib[name]
			end)

			if ok and getter ~= nil then
				return getter(), name
			end
		end

		return nil
	end

	userIface = pickInterface({
		"SteamAPI_SteamUser_v023",
	})
	httpIface = pickInterface({
		"SteamAPI_SteamHTTP_v003",
	})

	local statsName

	statsIface, statsName = pickInterface({
		"SteamAPI_SteamUserStats_v012",
		"SteamAPI_SteamUserStats_v013",
	})
	friendsIface = pickInterface({
		"SteamAPI_SteamFriends_v017",
		"SteamAPI_SteamFriends_v018",
	})
	utilsIface = pickInterface({
		"SteamAPI_SteamUtils_v010",
		"SteamAPI_SteamUtils_v011",
	})

	if userIface == nil or httpIface == nil then
		error("Steam interfaces are missing", 0)
	end

	callbackMsg = ffi.new("SbSteamCallbackMsg")
	state.statsRetry = nil
	state.statsReady = true
	state.statsAsked = nil

	-- v012 接口需要主动请求一次统计, 之后等 UserStatsReceived 回调才算就绪
	if statsIface ~= nil and statsName == "SteamAPI_SteamUserStats_v012" then
		local ok, result = pcall(function ()
			return lib.SteamAPI_ISteamUserStats_RequestCurrentStats(statsIface)
		end)

		if ok and result then
			state.statsReady = false
			state.statsAsked = now()
		end
	end
end

function M.start(opts)
	if state.started then
		return true
	end

	if state.tried then
		return false, state.reason
	end

	state.tried = true

	local ok, err = pcall(init, opts or {})

	if not ok then
		if state.owned and lib then
			pcall(lib.SteamAPI_Shutdown)
		end

		state.owned = false
		lib = nil
		userIface = nil
		httpIface = nil
		pipe = nil
		state.reason = tostring(err)

		return false, state.reason
	end

	state.started = true

	return true
end

function M.available()
	return state.started
end

function M.reason()
	return state.reason
end

function M.steamId()
	if not state.started then
		return nil
	end

	return (tostring(lib.SteamAPI_ISteamUser_GetSteamID(userIface)):gsub("ULL$", ""))
end

-- 申请 Web 认证票据; 结果经 poll() 以 done(hex, ticket) / done(nil, ticket, err) 回调
function M.webTicket(callback)
	if not state.started then
		callback(nil, nil, "no Steam")

		return
	end

	local ticket = lib.SteamAPI_ISteamUser_GetAuthTicketForWebApi(userIface, M.IDENTITY)

	if ticket == 0 then
		callback(nil, nil, "no ticket")

		return
	end

	pendingTickets[tonumber(ticket)] = {
		done = callback,
		at = now(),
	}
end

function M.cancelTicket(ticket)
	if state.started and ticket then
		lib.SteamAPI_ISteamUser_CancelAuthTicket(userIface, ticket)
	end
end

-- body 为 nil 时发 GET, 否则 POST (contentType 默认 application/json);
-- 结果经 poll() 以 done(status, body) / done(nil, nil, err) 回调
function M.post(url, body, contentType, callback)
	if not state.started then
		callback(nil, nil, "no Steam")

		return
	end

	local request = lib.SteamAPI_ISteamHTTP_CreateHTTPRequest(httpIface, body and HTTP_METHOD_POST or HTTP_METHOD_GET, url)

	if request == 0 then
		callback(nil, nil, "no request")

		return
	end

	local callOut = ffi.new("uint64_t[1]")

	if not lib.SteamAPI_ISteamHTTP_SetHTTPRequestNetworkActivityTimeout(httpIface, request, M.HTTP_TIMEOUT) or (body and not lib.SteamAPI_ISteamHTTP_SetHTTPRequestRawPostBody(httpIface, request, contentType or "application/json", body, #body)) or not lib.SteamAPI_ISteamHTTP_SendHTTPRequest(httpIface, request, callOut) then
		lib.SteamAPI_ISteamHTTP_ReleaseHTTPRequest(httpIface, request)
		callback(nil, nil, "not sent")

		return
	end

	pendingCalls[tostring(callOut[0])] = {
		kind = "http",
		request = request,
		done = callback,
		at = now(),
	}
end

function M.get(url, callback)
	return M.post(url, nil, nil, callback)
end

M.MAX_ENTRIES = 200

function M.findLeaderboard(name, callback)
	if not state.started or statsIface == nil then
		callback(nil, "no Steam")

		return
	end

	local call = lib.SteamAPI_ISteamUserStats_FindLeaderboard(statsIface, name)

	if call == 0 then
		callback(nil, "not sent")

		return
	end

	pendingCalls[tostring(call)] = {
		kind = "find",
		done = callback,
		at = now(),
	}
end

function M.downloadEntries(board, request, from, to, callback)
	if not state.started or statsIface == nil or not board then
		callback(nil, "no Steam")

		return
	end

	local call = lib.SteamAPI_ISteamUserStats_DownloadLeaderboardEntries(statsIface, board, request, from, to)

	if call == 0 then
		callback(nil, "not sent")

		return
	end

	pendingCalls[tostring(call)] = {
		kind = "scores",
		done = callback,
		at = now(),
	}
end

M.MAX_USERS = 100

function M.downloadEntriesForUsers(board, users, callback)
	if not state.started or statsIface == nil or not board then
		callback(nil, "no Steam")

		return
	end

	local count = math.min(#users, M.MAX_USERS)

	if count == 0 then
		callback({})

		return
	end

	local ids = ffi.new("uint64_t[?]", count)

	for i = 1, count do
		local id = ffi.new("uint64_t", 0)

		for digit in tostring(users[i]):gmatch("%d") do
			id = id * 10 + tonumber(digit)
		end

		ids[i - 1] = id
	end

	local call = lib.SteamAPI_ISteamUserStats_DownloadLeaderboardEntriesForUsers(statsIface, board, ids, count)

	if call == 0 then
		callback(nil, "not sent")

		return
	end

	pendingCalls[tostring(call)] = {
		kind = "scores",
		done = callback,
		at = now(),
	}
end

function M.ipCountry()
	if not state.started or utilsIface == nil then
		return nil
	end

	local country = lib.SteamAPI_ISteamUtils_GetIPCountry(utilsIface)
	local text = country ~= nil and ffi.string(country) or ""

	return text:match("^%a%a$") and text:upper() or nil
end

function M.leaderboardEntryCount(board)
	if not state.started or statsIface == nil or not board then
		return 0
	end

	return tonumber(lib.SteamAPI_ISteamUserStats_GetLeaderboardEntryCount(statsIface, board)) or 0
end

function M.personaName(id)
	if not state.started or friendsIface == nil or not id then
		return nil
	end

	if type(id) == "string" then
		local numeric = ffi.new("uint64_t", 0)

		for digit in id:gmatch("%d") do
			numeric = numeric * 10 + tonumber(digit)
		end

		id = numeric
	end

	if not requestedNames[tostring(id)] then
		requestedNames[tostring(id)] = true

		lib.SteamAPI_ISteamFriends_RequestUserInformation(friendsIface, id, true)
	end

	local name = lib.SteamAPI_ISteamFriends_GetFriendPersonaName(friendsIface, id)
	local text = name ~= nil and ffi.string(name) or ""

	if text == "" or text == "[unknown]" then
		return nil
	end

	return text
end

function M.statsReady()
	if not state.started or statsIface == nil then
		return false
	end

	if state.statsReady then
		return true
	end

	return state.statsAsked == nil or now() - state.statsAsked >= M.STATS_WAIT
end

function M.setAchievement(name)
	if not state.started or statsIface == nil or type(name) ~= "string" then
		return false
	end

	return lib.SteamAPI_ISteamUserStats_SetAchievement(statsIface, name) == true
end

function M.storeStats()
	if not state.started or statsIface == nil then
		return false
	end

	return lib.SteamAPI_ISteamUserStats_StoreStats(statsIface) == true
end

-- HTTP 完成后的收尾: 取响应体 (限长), 释放请求, 再回调
local function finishHttp(entry, ok, status)
	if not state.started then
		entry.done(nil, nil, "no Steam")

		return
	end

	local body = nil

	if ok then
		local size = ffi.new("uint32_t[1]")

		if lib.SteamAPI_ISteamHTTP_GetHTTPResponseBodySize(httpIface, entry.request, size) and size[0] > 0 and size[0] <= M.MAX_RESPONSE then
			local data = ffi.new("uint8_t[?]", size[0])

			if lib.SteamAPI_ISteamHTTP_GetHTTPResponseBodyData(httpIface, entry.request, data, size[0]) then
				body = ffi.string(data, size[0])
			end
		end
	end

	lib.SteamAPI_ISteamHTTP_ReleaseHTTPRequest(httpIface, entry.request)

	if ok then
		entry.done(status, body)
	else
		entry.done(nil, nil, status)
	end
end

-- 排行榜条目下载完成后的收尾: 把原生条目转成 Lua 表再回调
local function finishEntries(entry, entries, count)
	if not state.started then
		entry.done(nil, "no Steam")

		return
	end

	local out = {}
	local item = ffi.new("SbSteamEntry")
	local limit = math.min(count, M.MAX_ENTRIES)

	for i = 0, limit - 1 do
		if lib.SteamAPI_ISteamUserStats_GetDownloadedLeaderboardEntry(statsIface, entries, i, item, nil, 0) then
			out[#out + 1] = {
				user = ffi.new("uint64_t", item.user),
				id = tostring(item.user):gsub("ULL$", ""),
				rank = tonumber(item.rank),
				score = tonumber(item.score),
			}
		end
	end

	entry.done(out)
end

-- 处理 SteamAPICallCompleted: find / scores 两类 (http 在 onCallCompleted 里分流)
local function handleCallCompleted(entry, completed, queue)
	local failed = ffi.new("bool[1]")

	if entry.kind == "find" then
		local out = ffi.new("SbSteamFindBoard")
		local ok = completed.callback == CB_FIND_RESULT and lib.SteamAPI_ManualDispatch_GetAPICallResult(pipe, completed.call, out, ffi.sizeof(out), CB_FIND_RESULT, failed)
		local board = nil

		if ok and not failed[0] and out.found ~= 0 and out.board ~= 0 then
			board = ffi.new("uint64_t", out.board)
		end

		local err = nil

		if not ok or failed[0] then
			err = "call failed"
		elseif board == nil then
			err = "missing"
		end

		queue[#queue + 1] = function ()
			entry.done(board, err)
		end

		return
	end

	local out = ffi.new("SbSteamScores")

	if completed.callback == CB_SCORES_DOWNLOADED and lib.SteamAPI_ManualDispatch_GetAPICallResult(pipe, completed.call, out, ffi.sizeof(out), CB_SCORES_DOWNLOADED, failed) and not failed[0] then
		local entries = ffi.new("uint64_t", out.entries)
		local count = tonumber(out.count)

		queue[#queue + 1] = function ()
			finishEntries(entry, entries, count)
		end
	else
		queue[#queue + 1] = function ()
			entry.done(nil, "call failed")
		end
	end
end

local function onCallCompleted(completed, queue)
	local key = tostring(completed.call)
	local entry = pendingCalls[key]

	if not entry then
		return
	end

	pendingCalls[key] = nil

	if entry.kind ~= "http" then
		return handleCallCompleted(entry, completed, queue)
	end

	local out = ffi.new("SbSteamHttpDone")
	local failed = ffi.new("bool[1]")
	local ok = false
	local status = "call failed"

	if completed.callback == CB_HTTP_COMPLETED and lib.SteamAPI_ManualDispatch_GetAPICallResult(pipe, completed.call, out, ffi.sizeof(out), CB_HTTP_COMPLETED, failed) and not failed[0] then
		if not out.ok then
			status = "network"
		else
			ok = true
			status = tonumber(out.status)
		end
	end

	queue[#queue + 1] = function ()
		finishHttp(entry, ok, status)
	end
end

local function onTicket(msg, queue)
	local ticket = tonumber(msg.ticket)
	local entry = pendingTickets[ticket]

	if not entry then
		return
	end

	pendingTickets[ticket] = nil

	local hex = nil

	if msg.result == RESULT_OK and msg.size > 0 and msg.size <= 2560 then
		hex = M.toHex(ffi.string(msg.bytes, msg.size))
	end

	queue[#queue + 1] = function ()
		if not hex then
			entry.done(nil, ticket, "ticket refused")
		else
			entry.done(hex, ticket)
		end
	end
end

-- 清理超时未完成的票据/调用 (http 宽限 5 秒, 与 HTTP_TIMEOUT 叠加)
local function sweepTimeouts()
	local t = now()
	local queue = {}

	for ticket, entry in pairs(pendingTickets) do
		if t - entry.at > M.TICKET_TIMEOUT then
			pendingTickets[ticket] = nil

			M.cancelTicket(ticket)

			queue[#queue + 1] = function ()
				entry.done(nil, ticket, "timeout")
			end
		end
	end

	for key, entry in pairs(pendingCalls) do
		if t - entry.at > M.HTTP_TIMEOUT + 5 then
			pendingCalls[key] = nil

			if entry.kind ~= "http" then
				queue[#queue + 1] = function ()
					entry.done(nil, "timeout")
				end
			else
				lib.SteamAPI_ISteamHTTP_ReleaseHTTPRequest(httpIface, entry.request)

				queue[#queue + 1] = function ()
					entry.done(nil, nil, "timeout")
				end
			end
		end
	end

	for i = 1, #queue do
		queue[i]()
	end
end

function M.poll()
	if not state.started then
		return
	end

	lib.SteamAPI_ManualDispatch_RunFrame(pipe)

	local queue = {}

	while lib.SteamAPI_ManualDispatch_GetNextCallback(pipe, callbackMsg) do
		local cb = callbackMsg.callback

		local function dispatch()
			if cb == CB_WEB_TICKET then
				onTicket(ffi.cast("SbSteamWebTicket *", callbackMsg.param), queue)
			elseif cb == CB_CALL_COMPLETED then
				onCallCompleted(ffi.cast("SbSteamCallCompleted *", callbackMsg.param), queue)
			elseif cb == CB_STATS_RECEIVED then
				if callbackMsg.param ~= nil and ffi.cast("SbSteamStatsReceived *", callbackMsg.param).result == RESULT_OK then
					state.statsRetry = nil
					state.statsReady = true
				elseif not state.statsReady then
					state.statsRetry = now() + M.STATS_WAIT
				end
			elseif cb == CB_OVERLAY_ACTIVATED then
				local overlay = callbackMsg.param ~= nil and ffi.cast("uint8_t *", callbackMsg.param)[0] ~= 0

				state.overlay = overlay

				local handler = rawget(_G, "__slotSteamOverlay")

				if handler then
					queue[#queue + 1] = function ()
						handler(overlay)
					end
				end
			end
		end

		local ok, err = pcall(dispatch)

		lib.SteamAPI_ManualDispatch_FreeLastCallback(pipe)

		if not ok then
			print("[steam] callback " .. cb .. " failed: " .. tostring(err))
		end
	end

	if state.statsRetry and statsIface ~= nil and state.statsRetry <= now() then
		state.statsRetry = nil

		pcall(function ()
			return lib.SteamAPI_ISteamUserStats_RequestCurrentStats(statsIface)
		end)
	end

	for i = 1, #queue do
		queue[i]()
	end

	if state.started then
		sweepTimeouts()
	end
end

function M.busy()
	return next(pendingTickets) ~= nil or next(pendingCalls) ~= nil
end

function M.shutdown()
	if state.started and state.owned then
		lib.SteamAPI_Shutdown()
	end

	state.owned = false
	state.started = false
	lib = nil
	userIface = nil
	httpIface = nil
	pipe = nil
	statsIface = nil
	friendsIface = nil
	utilsIface = nil
	pendingTickets = {}
	pendingCalls = {}
	requestedNames = {}
end

return M
