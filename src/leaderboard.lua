-- src/leaderboard.lua
-- 排行榜模块：把无尽/战役成绩报告写入 outbox 并提交到排行榜服务
-- （优先 Steam/stove 客户端，失败时走 HTTP 主机轮换），同时负责
-- 赛季信息同步与各类榜单视图（全球/周边/我/上赛季/国家/好友）拉取缓存。

local M = {}

M.HOSTS = {
	"https://lb.slotboundgame.org",
	"https://slotbound-lb.slotbound-lb.workers.dev",
}
M.URL = M.HOSTS[1] .. "/v1/submit"
M.DIR = "endless_reports/outbox"
M.START_DELAY = 2
M.MAX_OUTBOX = 20
M.MAX_AGE = 2592000
M.MAX_TRIES = 5
M.WAITS = { 15, 60, 300, 900 }
M.SLOW_DOWN_WAIT = 65
M.MAX_BODY = 6283264

-- 服务端认可的提交结果状态
local ACCEPTED = {
	pending = true,
	ranked = true,
	not_ranked = true,
	review = true,
}

local state = {
	enabled = false,
	began = false,
	nextTry = 0,
	clock = 0,
	queue = {},
	tries = {},
}
local statuses = {}
local hostState = { down = false, at = 1 }

-- 当前平台客户端：测试钩子 _steam 优先；stove 在场时本模块自身即客户端，
-- 否则用 Steam 客户端模块。
local function client()
	if M._steam then
		return M._steam
	end

	return require("src.stove_client").present() and M or require("src.steam_client")
end

local function fs()
	return M._fs or love and love.filesystem
end

local function now()
	return M._now and M._now() or state.clock
end

local function trim(value)
	return tostring(value or ""):lower():match("^%s*(.-)%s*$")
end

-- 是否允许发送成绩：完整版（release.flag 内容为 "full"）才允许，
-- 构建版标记存在则禁止，开发环境变量 SLOTBOUND_LB_DEV=1 可放行。
local function sendsAllowed()
	if M._sends ~= nil then
		return M._sends
	end

	local filesystem = fs()

	if not filesystem or not filesystem.getInfo then
		return false
	end

	if filesystem.getInfo("release.flag", "file") then
		local ok, content = pcall(filesystem.read, "release.flag")

		return ok and trim(content) == "full"
	end

	if filesystem.getInfo("build_release.flag", "file") then
		return false
	end

	return os and os.getenv and os.getenv("SLOTBOUND_LB_DEV") == "1" or false
end

local function outboxPath(runId)
	return M.DIR .. "/" .. runId .. ".json"
end

local function isRunId(value)
	return type(value) == "string" and value:match("^%x+$") and #value == 32
end

local function readOutbox(runId)
	local filesystem = fs()

	if not filesystem or not filesystem.getInfo or not filesystem.getInfo(outboxPath(runId), "file") then
		return nil
	end

	local ok, content = pcall(filesystem.read, outboxPath(runId))

	return ok and type(content) == "string" and content or nil
end

local function dropOutbox(runId)
	local filesystem = fs()

	if filesystem and filesystem.remove then
		pcall(filesystem.remove, outboxPath(runId))
	end

	for i = #state.queue, 1, -1 do
		if state.queue[i] == runId then
			table.remove(state.queue, i)
		end
	end

	state.tries[runId] = nil
end

local function setStatus(runId, status)
	statuses[runId] = status
end

local function endedOf(content)
	return tonumber(content and content:match("\"ended\":(%d+)")) or 0
end

-- 扫描 outbox 目录：过期的报告丢弃，其余按结束时间排序入队。
local function scanOutbox()
	local filesystem = fs()

	if not filesystem or not filesystem.getDirectoryItems then
		return
	end

	local ok, items = pcall(filesystem.getDirectoryItems, M.DIR)

	if not ok or type(items) ~= "table" then
		return
	end

	local found = {}
	local nowSec = os.time()

	for _, name in ipairs(items) do
		local runId = name:match("^(%x+)%.json$")

		if isRunId(runId) then
			local content = readOutbox(runId)
			local ended = endedOf(content)

			if not content or (ended > 0 and M.MAX_AGE < nowSec - ended) then
				dropOutbox(runId)
			else
				found[#found + 1] = { runId = runId, ended = ended }
			end
		end
	end

	table.sort(found, function(a, b)
		if a.ended ~= b.ended then
			return a.ended < b.ended
		end

		return a.runId < b.runId
	end)

	for _, entry in ipairs(found) do
		local queued = false

		for _, queuedId in ipairs(state.queue) do
			if queuedId == entry.runId then
				queued = true
			end
		end

		if not queued then
			state.queue[#state.queue + 1] = entry.runId
		end

		if not statuses[entry.runId] then
			setStatus(entry.runId, { state = "queued" })
		end
	end

	while M.MAX_OUTBOX < #state.queue do
		local runId = state.queue[1]

		dropOutbox(runId)
		setStatus(runId, { state = "failed" })
	end
end

local function begin()
	if state.began then
		return state.enabled
	end

	state.began = true

	if not sendsAllowed() then
		return false
	end

	local cl = client()

	state.enabled = cl.start() == true

	if state.enabled then
		scanOutbox()

		if cl.ipCountry and cl.ipCountry() == "CN" then
			hostState.down = true
		end
	end

	return state.enabled
end

function M.enabled()
	return state.began and state.enabled
end

-- 安排下一次重试时间：countIt 为真时计入尝试次数并按 WAITS 递增等待，
-- 否则（如 429 限流）使用固定的 SLOW_DOWN_WAIT。
local function scheduleRetry(runId, countIt)
	local tries = state.tries[runId] or 0

	if countIt then
		tries = tries + 1
		state.tries[runId] = tries
	end

	state.nextTry = now() + (countIt and (M.WAITS[math.min(tries, #M.WAITS)] or M.WAITS[#M.WAITS]) or M.SLOW_DOWN_WAIT)

	setStatus(runId, { state = "queued" })
end

local function jsonField(body, key, pattern)
	return type(body) == "string" and body:match("\"" .. key .. "\"%s*:%s*" .. pattern) or nil
end

local function onSubmitResult(runId, code, body)
	state.sending = nil

	local status = jsonField(body, "status", "\"([%w_]+)\"")

	if code == 200 and ACCEPTED[status] then
		dropOutbox(runId)
		setStatus(runId, {
			state = status,
			rank = tonumber(jsonField(body, "rank", "(%d+)")),
			previousRank = tonumber(jsonField(body, "previousRank", "(%d+)")),
			best = jsonField(body, "best", "(true)") == "true",
		})

		if status == "ranked" and state.sendingStage then
			M.invalidate(state.sendingStage)
		end

		if status == "ranked" then
			require("src.game.achievements").onRanked(state.sendingMode)
		end

		local season = tonumber(jsonField(body, "season", "(%d+)"))

		if season and season ~= M.seasonId() then
			M.askSeason()
		end

		state.nextTry = now() + 1
	elseif code == 400 or code == 413 then
		dropOutbox(runId)
		setStatus(runId, { state = "failed" })

		state.nextTry = now() + 1
	elseif code == 429 then
		scheduleRetry(runId, false)
	else
		scheduleRetry(runId, true)
	end
end

-- 取得提交凭证：客户端有 credential 直接用，否则走 webTicket 换票。
local function withCredential(cl, callback)
	if cl.credential then
		return cl.credential(callback)
	end

	cl.webTicket(function(ticket, ticketId)
		if not ticket then
			callback(nil)

			return
		end

		callback("\"ticket\":\"" .. ticket .. "\"", ticketId)
	end)
end

-- 带主机轮换的请求：从 hostState.at 开始依次尝试各主机，
-- 全部无响应（code 为 nil）时标记主机不可用并顺带催问赛季。
local function request(path, body, done)
	local cl = client()
	local hosts = M.HOSTS
	local count = #hosts
	local startIdx = hostState.at >= 1 and hostState.at <= count and hostState.at or 1

	local function attempt(idx)
		local hostIdx = (startIdx + idx - 2) % count + 1

		local function onDone(code, respBody, extra)
			if code == nil and idx < count then
				return attempt(idx + 1)
			end

			if code ~= nil then
				hostState.down = false
				hostState.at = startIdx
			else
				if not hostState.down and M.askSeasonSoon then
					M.askSeasonSoon()
				end

				hostState.down = true
			end

			done(code, respBody, extra)
		end

		if body then
			cl.post(hosts[hostIdx] .. path, body, "application/json", onDone)
		else
			cl.get(hosts[hostIdx] .. path, onDone)
		end
	end

	attempt(1)
end

local function trySendNext()
	local runId = nil

	for _, queuedId in ipairs(state.queue) do
		if (state.tries[queuedId] or 0) < M.MAX_TRIES then
			runId = queuedId

			break
		end
	end

	if not runId then
		return
	end

	local content = readOutbox(runId)

	if not content then
		dropOutbox(runId)

		return
	end

	if M.MAX_BODY < #content then
		dropOutbox(runId)
		setStatus(runId, { state = "failed" })

		return
	end

	state.sending = runId
	state.sendingStage = tonumber(content:match("\"stage\":(%d+)"))
	state.sendingMode = "endless"

	if content:find("\"mode\":\"campaign\"", 1, true) then
		state.sendingStage = M.campaignKey(state.sendingStage, tonumber(content:match("\"difficulty\":(%d+)")))
		state.sendingMode = "campaign"
	end

	setStatus(runId, { state = "sending" })

	local cl = client()

	withCredential(cl, function(credJson, ticket)
		if not credJson then
			onSubmitResult(runId, nil, nil)

			return
		end

		request("/v1/submit", "{" .. credJson .. ",\"report\":" .. content .. "}", function(code, respBody)
			cl.cancelTicket(ticket)
			onSubmitResult(runId, code, respBody)
		end)
	end)
end

function M.submit(report)
	if type(report) ~= "table" or type(report.result) ~= "table" or not isRunId(report.runId) then
		return false
	end

	if not begin() then
		return false
	end

	if report.partial or report.truncated then
		setStatus(report.runId, { state = "unsent" })

		return false
	end

	local filesystem = fs()

	if not filesystem or not filesystem.write then
		return false
	end

	if filesystem.createDirectory then
		pcall(filesystem.createDirectory, M.DIR)
	end

	local ok, wrote = pcall(filesystem.write, outboxPath(report.runId), require("src.game.run_report").json(report))

	if not ok or not wrote then
		return false
	end

	local queued = false

	for _, queuedId in ipairs(state.queue) do
		if queuedId == report.runId then
			queued = true
		end
	end

	if not queued then
		state.queue[#state.queue + 1] = report.runId
	end

	state.tries[report.runId] = nil
	setStatus(report.runId, { state = "queued" })

	for key in pairs(state.tries) do
		state.tries[key] = 0
	end

	state.nextTry = 0

	while M.MAX_OUTBOX < #state.queue do
		local runId = state.queue[1]

		dropOutbox(runId)
		setStatus(runId, { state = "failed" })
	end

	return true
end

function M.update(dt)
	state.clock = state.clock + (tonumber(dt) or 0)

	if not state.began then
		if state.clock < M.START_DELAY then
			return
		end

		begin()
	end

	if not state.enabled then
		return
	end

	local cl = client()

	cl.poll()

	if cl.takeNotice then
		local notice = cl.takeNotice()

		if notice then
			require("src.ui.flow").stove_notice.show(notice)
		end
	end

	if not state.sending and #state.queue > 0 and state.nextTry <= now() then
		trySendNext()
	end

	M.seasonUpdate()
end

function M.noFriends()
	return client().noFriends == true
end

function M.status(runId)
	return runId and statuses[runId] or nil
end

function M.pending()
	return #state.queue
end

function M.shutdown()
	if state.enabled then
		client().shutdown()
	end

	state.enabled = false
end

M.READ_TTL = 60
M.VIEWS = {
	global = { view = "global" },
	around = { view = "around" },
	me = { view = "me" },
	previous = { view = "global", previous = true },
	previousMe = { view = "me", previous = true },
	country = { country = true },
	friends = { friends = true },
}

local views = {}
local boards = {}

M.SEASON_URL = M.HOSTS[1] .. "/v1/season"
M.BOARD_URL = M.HOSTS[1] .. "/v1/board"
M.SEASON_FILE = "endless_reports/season.txt"
M.SEASON_TTL = 3600
M.SEASON_ENDED_TTL = 300
M.SEASON_RETRY = 60

local ENDLESS_PATTERN = "^endless_stage{stage}_s%d+$"
local CAMPAIGN_PATTERN = "^campaign_stage{stage}_d{difficulty}_s%d+$"

local function makeCampaignBoards(id)
	return "campaign_stage{stage}_d{difficulty}_s" .. tostring(id)
end

local season = {
	loaded = false,
	asking = false,
	nextAsk = 0,
	boards = "endless_stage{stage}_s1",
	id = 1,
	campaign = makeCampaignBoards(1),
}

-- 解析赛季信息：支持 JSON 与 key=value 两种格式，榜单模板需通过
-- 对应模式校验才采信。
local function parseSeason(text, isJson)
	if type(text) ~= "string" then
		return nil
	end

	local function strField(key, pattern)
		local value = isJson and text:match("\"" .. key .. "\"%s*:%s*\"([^\"]*)\"") or text:match("\n?" .. key .. "=([^\n]*)")

		return value and value:match(pattern or ENDLESS_PATTERN) and value or nil
	end

	local function numField(key)
		return tonumber(isJson and text:match("\"" .. key .. "\"%s*:%s*(%d+)") or text:match("\n?" .. key .. "=(%d+)"))
	end

	local boardsTemplate = strField("boards")
	local id = numField("id")

	if not id or id < 1 or not boardsTemplate then
		return nil
	end

	local result = {
		id = id,
		boards = boardsTemplate,
		started = numField("started"),
		ends = numField("ends"),
		previousId = numField("previousId"),
		previousBoards = strField("previousBoards"),
		campaign = strField("campaignBoards", CAMPAIGN_PATTERN) or makeCampaignBoards(id),
	}

	if not result.previousId or not result.previousBoards then
		result.previousBoards = nil
		result.previousId = nil
	end

	if result.previousId then
		result.previousCampaign = strField("previousCampaignBoards", CAMPAIGN_PATTERN) or makeCampaignBoards(result.previousId)
	end

	local nowMs = numField("now")

	result.skew = nowMs and nowMs / 1000 - os.time() or 0

	return result
end

local function applySeason(parsed)
	if parsed.id ~= season.id or parsed.started ~= season.started then
		views = {}
		boards = {}
	end

	parsed.asking = season.asking
	parsed.nextAsk = season.nextAsk
	parsed.loaded = true
	season = parsed
end

local function loadSeasonCache()
	if season.loaded then
		return
	end

	season.loaded = true

	local filesystem = fs()

	if not filesystem or not filesystem.getInfo or not filesystem.getInfo(M.SEASON_FILE, "file") then
		return
	end

	local ok, content = pcall(filesystem.read, M.SEASON_FILE)

	if ok then
		local parsed = parseSeason("\n" .. tostring(content), false)

		if parsed then
			applySeason(parsed)
		end
	end
end

local function saveSeasonCache()
	local filesystem = fs()

	if not filesystem or not filesystem.write then
		return
	end

	if filesystem.createDirectory then
		pcall(filesystem.createDirectory, "endless_reports")
	end

	local lines = {
		"id=" .. season.id,
		"boards=" .. season.boards,
		"campaignBoards=" .. season.campaign,
	}

	if season.started then
		lines[#lines + 1] = "started=" .. season.started
	end

	if season.ends then
		lines[#lines + 1] = "ends=" .. season.ends
	end

	if season.previousId then
		lines[#lines + 1] = "previousId=" .. season.previousId
		lines[#lines + 1] = "previousBoards=" .. season.previousBoards
		lines[#lines + 1] = "previousCampaignBoards=" .. season.previousCampaign
	end

	pcall(filesystem.write, M.SEASON_FILE, table.concat(lines, "\n") .. "\n")
end

local function seasonSecondsLeft()
	if not season.ends then
		return nil
	end

	return season.ends / 1000 - (os.time() + (season.skew or 0))
end

function M.askSeason()
	season.nextAsk = 0
end

function M.askSeasonSoon()
	season.nextAsk = math.min(season.nextAsk, now() + M.SEASON_RETRY)
end

function M.seasonUpdate()
	loadSeasonCache()

	local cl = client()

	if season.asking or not cl.get or now() < season.nextAsk then
		return
	end

	season.asking = true

	request("/v1/season", nil, function(code, body)
		season.asking = false

		local parsed = code == 200 and parseSeason(body, true) or nil

		if not parsed then
			season.nextAsk = now() + M.SEASON_RETRY
		else
			applySeason(parsed)
			saveSeasonCache()

			local left = seasonSecondsLeft()

			season.nextAsk = now() + (left and left <= 0 and M.SEASON_ENDED_TTL or M.SEASON_TTL)
		end
	end)
end

function M.seasonId()
	loadSeasonCache()

	return season.id
end

function M.season()
	loadSeasonCache()

	return {
		id = season.id,
		secondsLeft = seasonSecondsLeft(),
		previousId = season.previousId,
	}
end

function M.campaignKey(stage, difficulty)
	return ("c%dd%d"):format(math.max(1, math.floor(tonumber(stage) or 1)), math.max(1, math.min(3, math.floor(tonumber(difficulty) or 1))))
end

function M.boardName(key, previous)
	loadSeasonCache()

	local stageStr, diffStr = tostring(key):match("^c(%d+)d(%d+)$")
	local template = nil

	if previous then
		if stageStr then
			template = season.previousCampaign
		else
			template = season.previousBoards
		end
	else
		if stageStr then
			template = season.campaign or season.boards
		else
			template = season.boards
		end
	end

	if not template then
		return nil
	end

	local name = template:gsub("{stage}", stageStr or tostring(math.max(1, math.floor(tonumber(key) or 1)))):gsub("{difficulty}", diffStr or "1")

	return name
end

-- 按榜名解析 Steam 排行榜句柄，同一榜的并发请求合并等待。
local function resolveBoard(name, callback)
	if not name then
		return callback(nil, "missing")
	end

	local entry = boards[name]

	if entry and entry.handle then
		return callback(entry.handle)
	end

	if entry and entry.waiting then
		entry.waiting[#entry.waiting + 1] = callback

		return
	end

	entry = { waiting = { callback } }
	boards[name] = entry

	client().findLeaderboard(name, function(handle, err)
		local waiting = entry.waiting

		entry.waiting = nil

		if handle then
			entry.handle = handle
		elseif boards[name] == entry then
			boards[name] = nil
		end

		for _, waiter in ipairs(waiting) do
			waiter(handle, err)
		end
	end)
end

-- 解析服务端返回的文本榜单：首行 ok<TAB>总数<TAB>名次<TAB>国家，
-- 其后每行 名次<TAB>id<TAB>分数<TAB>名字。
local function parseBoardText(text)
	if type(text) ~= "string" then
		return nil
	end

	local total, place, country, rest = text:match("^ok\t(%d+)\t([^\t\n]*)\t([^\t\n]*)\n(.*)$")

	if not total then
		return nil
	end

	local rows = {}

	for rank, id, score, name in rest:gmatch("(%d+)\t([^\t\n]+)\t(%-?%d+)\t([^\n]*)\n") do
		rows[#rows + 1] = {
			id = id,
			rank = tonumber(rank),
			score = tonumber(score),
			name = name ~= "" and name or nil,
		}
	end

	return {
		total = tonumber(total),
		place = tonumber(place),
		country = country:match("^%u%u$"),
		rows = rows,
	}
end

local function applyBoardResult(entry, result)
	entry.at = now()
	entry.loading = false

	if result then
		entry.status = "ready"
		entry.country = result.country
		entry.myRank = result.place
		entry.total = result.total
		entry.rows = result.rows
		entry.source = result.source or "checker"
	elseif entry.status ~= "ready" then
		entry.status = "error"
	end
end

local RANGES = {
	global = { 1, 100 },
	around = { -4, 3 },
	me = { 0, 0 },
}

local function fetchSteamBoard(name, entry, spec)
	local cl = client()

	if not cl.findLeaderboard or not cl.downloadEntries or not cl.REQUEST then
		applyBoardResult(entry, nil)

		return
	end

	resolveBoard(name, function(handle, err)
		if not handle then
			applyBoardResult(entry, nil)

			if err == "missing" and entry.status ~= "ready" then
				entry.status = "missing"
			end

			return
		end

		local range = RANGES[spec.view] or RANGES.global

		cl.downloadEntries(handle, spec.view == "global" and cl.REQUEST.global or cl.REQUEST.around, range[1], range[2], function(entries)
			if not entries then
				applyBoardResult(entry, nil)

				return
			end

			table.sort(entries, function(a, b)
				return (tonumber(a.rank) or 0) < (tonumber(b.rank) or 0)
			end)

			local myId = M.myId()
			local myRank = nil

			for _, e in ipairs(entries) do
				if myId and e.id == myId then
					myRank = tonumber(e.rank)
				end
			end

			if spec.view == "me" then
				local mine = {}

				for _, e in ipairs(entries) do
					if myId and e.id == myId then
						mine[1] = e
					end
				end

				entries = mine
			elseif spec.view ~= "global" and not myRank then
				entries = {}
			end

			local count = cl.leaderboardEntryCount and tonumber(cl.leaderboardEntryCount(handle)) or nil

			applyBoardResult(entry, {
				source = "steam",
				rows = entries,
				total = count and count > 0 and count or #entries,
				place = myRank,
			})
		end)
	end)
end

local function fetchHttpBoard(key, entry, spec)
	local name = M.boardName(key, spec.previous)

	if not name then
		entry.status = "missing"
		entry.at = now()
		entry.loading = false

		return
	end

	local query = "?board=" .. name .. "&view=" .. spec.view

	if spec.view ~= "global" then
		local myId = M.myId()

		if not myId then
			applyBoardResult(entry, nil)

			return
		end

		query = query .. "&player=" .. myId
	end

	if hostState.down then
		return fetchSteamBoard(name, entry, spec)
	end

	request("/v1/board" .. query, nil, function(code, body)
		if code == nil then
			return fetchHttpBoard(key, entry, spec)
		end

		applyBoardResult(entry, code == 200 and parseBoardText(body) or nil)
	end)
end

-- 国家视图：带凭证 POST 榜名到服务端，由返回文本解析出国家代码等信息。
local function fetchCountryBoard(key, entry)
	local cl = client()
	local name = M.boardName(key)

	if not name or (not cl.credential and not cl.webTicket) or not cl.post then
		applyBoardResult(entry, nil)

		return
	end

	withCredential(cl, function(credJson, ticket)
		if not credJson then
			applyBoardResult(entry, nil)

			return
		end

		request("/v1/board", "{" .. credJson .. ",\"board\":\"" .. name .. "\"}", function(code, body)
			cl.cancelTicket(ticket)
			applyBoardResult(entry, code == 200 and parseBoardText(body) or nil)
		end)
	end)
end

local function fetchFriendsBoard(key, entry)
	resolveBoard(M.boardName(key), function(handle, err)
		if not handle then
			entry.at = now()
			entry.loading = false
			entry.status = err == "missing" and "missing" or "error"

			return
		end

		local cl = client()

		cl.downloadEntries(handle, cl.REQUEST.friends, 0, 0, function(entries)
			entry.at = now()
			entry.loading = false

			if entries then
				table.sort(entries, function(a, b)
					return (tonumber(a.rank) or 0) < (tonumber(b.rank) or 0)
				end)

				for i, e in ipairs(entries) do
					e.rank = i
				end

				entry.status = "ready"
				entry.rows = entries
			elseif entry.status ~= "ready" then
				entry.status = "error"
			end
		end)
	end)
end

function M.view(stage, viewName)
	if not begin() or not state.enabled then
		return { status = "unavailable", rows = {} }
	end

	local key = tostring(stage) .. ":" .. tostring(viewName)
	local entry = views[key]
	local t = now()

	if entry and (entry.loading or (entry.at and t - entry.at < M.READ_TTL and not entry.stale)) then
		return entry
	end

	entry = entry or { status = "loading", rows = {} }
	views[key] = entry
	entry.at = t
	entry.stale = nil
	entry.loading = true

	local spec = M.VIEWS[viewName] or M.VIEWS.global

	if spec.country then
		fetchCountryBoard(stage, entry)
	elseif spec.friends then
		fetchFriendsBoard(stage, entry)
	else
		fetchHttpBoard(stage, entry, spec)
	end

	return entry
end

function M.invalidate(stage)
	local prefix = tostring(stage) .. ":"

	for key, entry in pairs(views) do
		if key:sub(1, #prefix) == prefix then
			entry.stale = true
		end
	end
end

function M.countryCode(stage)
	local entry = views[tostring(stage) .. ":country"]

	if entry and entry.country then
		return entry.country
	end

	if not state.began or not state.enabled then
		return nil
	end

	local cl = client()

	return cl.ipCountry and cl.ipCountry() or nil
end

function M.myId()
	if not state.began or not state.enabled then
		return nil
	end

	return client().steamId()
end

function M.nameOf(row)
	if not row or not state.enabled then
		return nil
	end

	return client().personaName(row.user or row.id)
end

function M._setView(stage, viewName, entry)
	views[tostring(stage) .. ":" .. tostring(viewName)] = entry
end

function M._setStatus(runId, status)
	statuses[runId] = status
end

function M._reset()
	state = {
		enabled = false,
		began = false,
		nextTry = 0,
		clock = 0,
		queue = {},
		tries = {},
	}
	statuses = {}
	views = {}
	boards = {}
	season = {
		loaded = false,
		asking = false,
		nextAsk = 0,
		boards = "endless_stage{stage}_s1",
		id = 1,
		campaign = makeCampaignBoards(1),
	}
	hostState = { down = false, at = 1 }
end

function M._down()
	return hostState.down
end

function M._at()
	return hostState.at
end

return M
