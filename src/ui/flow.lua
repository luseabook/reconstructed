-- src/ui/flow.lua
-- 游戏流程类 UI 子模块的集合: 核心选择(core_select)的挂起/恢复逻辑、版本提示
-- (edition_notice)、启动闪屏(startup_splash)、无尽深渊之门(abyss_doors)、
-- 觉醒面板(awakening)、爆裂辅助结算(blast_assist)、机器选择(machine_select)、
-- 模式选择(mode_select)、沙盒槽位(sandbox_slot)、回声外壳(echo_shell)与
-- Stove 公告条(stove_notice)。由主 chunk 组装成一张表返回。
-- (由 LuaJIT 字节码反编译 + 对照反汇编清单手工修正)

if jit then
	jit.off(true, true)
end

--=====================================================================
-- core_select: 核心选择面板的容量查询与挂起/恢复
--=====================================================================

local coreSelect

coreSelect = {
	getCapacity = function (ui, battlefield)
		local active = battlefield and battlefield.getActive and battlefield.getActive() or {}

		return type(active) == "table" and #active or 0, math.max(1, math.floor(tonumber(ui and ui.coreCountDisplay and ui.coreCountDisplay.max or 8) or 8))
	end,
	isFull = function (ui, battlefield)
		local count, capacity = coreSelect.getCapacity(ui, battlefield)

		return capacity <= count
	end,
	MANUAL_USE = {
		X2 = true,
		MercContract = true,
		OldCrown = true,
		CrookedFang = true,
		BanStamp = true
	},
	isManualUse = function (core)
		return core ~= nil and (core.manualUse == true or coreSelect.MANUAL_USE[core.key] == true)
	end,
	getButtonMode = function (ui, battlefield, mode)
		if mode == "detail" then
			return "detail"
		end

		if coreSelect.isFull(ui, battlefield) then
			return "capacity"
		end

		return "normal"
	end,
	hasPending = function (ui)
		if not ui then
			return false
		end

		local select = ui._coreSelect
		local deferred = ui._deferredCoreSelect

		return (select and select.active and select.mode ~= "detail") == true or deferred ~= nil and deferred.mode ~= "detail"
	end,
	defer = function (ui, now)
		if not ui or not ui._coreSelect or not ui._coreSelect.active then
			return false
		end

		local select = ui._coreSelect

		select.active = false
		select._returnPromptT0 = now or 0
		select._btnHoverState = nil
		select._hoverState = nil
		select._denyShake = nil
		select._discardConfirm = nil
		ui._deferredCoreSelect = select
		ui._coreSelect = nil

		return true
	end,
	resume = function (ui, now)
		if not ui or not ui._deferredCoreSelect then
			return false
		end

		if ui._coreSelect and ui._coreSelect.active then
			return false
		end

		local select = ui._deferredCoreSelect

		ui._deferredCoreSelect = nil
		select.active = true
		select.fromCountdown = true
		select.startT = now or 0
		select.left = nil
		select.mid = nil
		select.right = nil
		select._btnHoverState = nil
		select._hoverState = nil
		select._denyShake = nil
		ui._coreSelect = select

		return true
	end,
	clearDeferred = function (ui)
		if not ui then
			return
		end

		ui._deferredCoreSelect = nil
		ui._coreSelectReturnHover = nil
		ui._coreSelectDeniedAt = nil
	end,
	skipPending = function (ui)
		if not ui then
			return false
		end

		local select = ui._coreSelect
		local hasDeferred = ui._deferredCoreSelect ~= nil

		if not (select and select.active and select.mode ~= "detail") and not hasDeferred then
			return false
		end

		if select and select.active and select.mode ~= "detail" then
			ui._coreSelect.active = false
			ui._coreSelect = nil
		end

		coreSelect.clearDeferred(ui)

		return true
	end
}

--=====================================================================
-- edition_notice: 屏幕中央短暂显示当前版本(试玩/完整等)的提示条
--=====================================================================

local editionNotice = {
	duration = 2.05,
	t = 0,
	mode = "demo",
	active = false
}

local EDITION_TEXT = {
	ko = {
		full = "풀버전",
		semi_demo = "세미 데모 버전",
		prefix = "현재 버전: ",
		demo = "데모 버전"
	},
	en = {
		full = "Full Version",
		semi_demo = "Semi Demo Version",
		prefix = "Current version: ",
		demo = "Demo Version"
	},
	ja = {
		full = "製品版",
		semi_demo = "セミデモ版",
		prefix = "現在のバージョン: ",
		demo = "デモ版"
	},
	["zh-Hant"] = {
		full = "完整版",
		semi_demo = "部分試玩版",
		prefix = "目前版本：",
		demo = "試玩版"
	},
	zh = {
		full = "完整版",
		semi_demo = "半试玩版",
		prefix = "当前版本：",
		demo = "试玩版"
	},
	fr = {
		full = "Version complète",
		semi_demo = "Démo partielle",
		prefix = "Version actuelle : ",
		demo = "Démo"
	},
	it = {
		full = "Versione completa",
		semi_demo = "Demo parziale",
		prefix = "Versione attuale: ",
		demo = "Demo"
	},
	de = {
		full = "Vollversion",
		semi_demo = "Teildemo",
		prefix = "Aktuelle Version: ",
		demo = "Demo"
	},
	es = {
		full = "Versión completa",
		semi_demo = "Demo parcial",
		prefix = "Versión actual: ",
		demo = "Demo"
	},
	ru = {
		full = "Полная версия",
		semi_demo = "Частичная демоверсия",
		prefix = "Текущая версия: ",
		demo = "Демоверсия"
	},
	pl = {
		full = "Pełna wersja",
		semi_demo = "Częściowe demo",
		prefix = "Bieżąca wersja: ",
		demo = "Demo"
	},
	pt = {
		full = "Versão completa",
		semi_demo = "Demo parcial",
		prefix = "Versão atual: ",
		demo = "Demo parcial"
	},
	tr = {
		full = "Tam Sürüm",
		semi_demo = "Kısmi Demo",
		prefix = "Geçerli sürüm: ",
		demo = "Demo"
	}
}

local EDITION_COLORS = {
	demo = {
		0.95,
		0.7,
		0.3
	},
	full = {
		0.45,
		0.92,
		0.55
	},
	semi_demo = {
		0.48,
		0.78,
		1
	}
}

-- smoothstep 缓动(入参先 tonumber 归一化)
local function editionEase(x)
	local t = math.max(0, math.min(1, tonumber(x) or 0))

	return t * t * (3 - 2 * t)
end

-- 由全局语言设置推断版本文本的语言键
local function editionLangKey(ui)
	local lang = tostring(rawget(_G, "currentGameLang") or ui and ui.menuSettings and ui.menuSettings.language or "ko"):lower()

	if lang:match("^ja") then
		return "ja"
	end

	if lang == "zh-hant" then
		return "zh-Hant"
	end

	if lang:match("^zh") then
		return "zh"
	end

	if lang:match("^en") then
		return "en"
	end

	if lang:match("^fr") then
		return "fr"
	end

	if lang:match("^it") then
		return "it"
	end

	if lang:match("^de") then
		return "de"
	end

	if lang:match("^es") then
		return "es"
	end

	if lang:match("^ru") then
		return "ru"
	end

	if lang:match("^pl") then
		return "pl"
	end

	if lang:match("^pt") then
		return "pt"
	end

	if lang:match("^tr") then
		return "tr"
	end

	return "ko"
end

function editionNotice.show(mode)
	editionNotice.mode = EDITION_TEXT.ko[mode] and mode or "demo"
	editionNotice.t = 0
	editionNotice.active = true
end

function editionNotice.update(dt)
	if not editionNotice.active then
		return
	end

	editionNotice.t = editionNotice.t + math.max(0, tonumber(dt) or 0)

	if editionNotice.duration <= editionNotice.t then
		editionNotice.t = editionNotice.duration
		editionNotice.active = false
	end
end

function editionNotice.draw(ui, ox, oy, sx, sy)
	if not editionNotice.active or not love or not love.graphics then
		return
	end

	local fadeIn = 0.18
	local fadeOut = 0.48
	local alpha

	if editionNotice.t < fadeIn then
		alpha = editionEase(editionNotice.t / fadeIn)
	elseif editionNotice.t <= editionNotice.duration - fadeOut then
		alpha = 1
	else
		alpha = editionEase((editionNotice.duration - editionNotice.t) / fadeOut)
	end

	if alpha <= 0 then
		return
	end

	local texts = EDITION_TEXT[editionLangKey(ui)] or EDITION_TEXT.ko
	local text = texts.prefix .. (texts[editionNotice.mode] or EDITION_TEXT.ko[editionNotice.mode] or EDITION_TEXT.ko.demo)
	local font = ui and (ui.fontGameOver or ui.font) or love.graphics.getFont()
	local padX = 10
	local padY = 6
	local boxW = font:getWidth(text) + padX * 2
	local boxH = font:getHeight() + padY * 2
	local easeIn = editionEase(editionNotice.t / fadeIn)
	local easeOut = editionEase(math.max(0, editionNotice.t - (editionNotice.duration - fadeOut)) / fadeOut)
	local boxX = math.floor(((ui and ui.virtual and ui.virtual.W or 640) - boxW) * 0.5 + 0.5)
	local boxY = math.floor(18 + (1 - easeIn) * 4 - easeOut * 3 + 0.5)
	local color = EDITION_COLORS[editionNotice.mode] or EDITION_COLORS.demo

	love.graphics.push("all")
	love.graphics.origin()
	love.graphics.translate(tonumber(ox) or 0, tonumber(oy) or 0)
	love.graphics.scale(tonumber(sx) or 1, tonumber(sy) or tonumber(sx) or 1)
	love.graphics.setShader()
	love.graphics.setStencilTest()
	love.graphics.setScissor()
	love.graphics.setBlendMode("alpha", "alphamultiply")
	love.graphics.setFont(font)
	love.graphics.setColor(0.08, 0.07, 0.1, 0.86 * alpha)
	love.graphics.rectangle("fill", boxX, boxY, boxW, boxH, 5, 5)
	love.graphics.setColor(color[1], color[2], color[3], 0.92 * alpha)
	love.graphics.rectangle("fill", boxX, boxY + boxH - 2, boxW, 2, 2, 2)
	love.graphics.setColor(1, 1, 1, alpha)
	love.graphics.print(text, boxX + padX, boxY + padY)
	love.graphics.pop()
end

--=====================================================================
-- startup_splash: 启动时黑屏淡入/停留/淡出并揭开的作者 Logo 闪屏
--=====================================================================

local STARTUP_LOGO_PATH = "src/sprites/mainmenu/OptimaArchlogoblack.png"
local STARTUP_BG = 0.0392156862745098

local STARTUP_TIMING = {
	hold = 0.9,
	reveal = 0.65,
	fadeOut = 0.65,
	fadeIn = 0.7,
	leadIn = 0.15,
	blackHold = 0.12
}

local startupState = {
	elapsed = 0,
	active = false
}

local function startupSmooth(x)
	local t = math.max(0, math.min(1, x or 0))

	return t * t * (3 - 2 * t)
end

local function startupTotal()
	return STARTUP_TIMING.leadIn + STARTUP_TIMING.fadeIn + STARTUP_TIMING.hold + STARTUP_TIMING.fadeOut + STARTUP_TIMING.blackHold + STARTUP_TIMING.reveal
end

local startupSplash = {}

function startupSplash.load()
	startupState.elapsed = 0
	startupState.active = false

	local ok, img = pcall(love.graphics.newImage, STARTUP_LOGO_PATH)

	if not ok or not img then
		print("[startup] Could not load logo: " .. tostring(img))

		startupState.logo = nil

		return false
	end

	img:setFilter("linear", "linear")

	startupState.logo = img
	startupState.active = true

	return true
end

function startupSplash.isActive()
	return startupState.active == true
end

function startupSplash.isRevealing()
	return startupState.active == true and STARTUP_TIMING.leadIn + STARTUP_TIMING.fadeIn + STARTUP_TIMING.hold + STARTUP_TIMING.fadeOut + STARTUP_TIMING.blackHold <= startupState.elapsed
end

function startupSplash.update(dt)
	if not startupState.active then
		return
	end

	local step = tonumber(dt) or 0

	if step ~= step or step < 0 or step == math.huge then
		step = 0
	end

	startupState.elapsed = startupState.elapsed + math.min(step, 0.1)

	if startupTotal() <= startupState.elapsed then
		startupState.elapsed = startupTotal()
		startupState.active = false
	end
end

function startupSplash.draw()
	if not startupState.active or not startupState.logo then
		return
	end

	local t = startupState.elapsed
	local alpha = 0
	local bgAlpha = 1
	local leadIn = STARTUP_TIMING.leadIn

	if t < leadIn then
		alpha = 0
	elseif t < leadIn + STARTUP_TIMING.fadeIn then
		alpha = startupSmooth((t - leadIn) / STARTUP_TIMING.fadeIn)
	elseif t < leadIn + STARTUP_TIMING.fadeIn + STARTUP_TIMING.hold then
		alpha = 1
	elseif t < leadIn + STARTUP_TIMING.fadeIn + STARTUP_TIMING.hold + STARTUP_TIMING.fadeOut then
		alpha = 1 - startupSmooth((t - (leadIn + STARTUP_TIMING.fadeIn + STARTUP_TIMING.hold)) / STARTUP_TIMING.fadeOut)
	else
		alpha = 0

		if leadIn + STARTUP_TIMING.fadeIn + STARTUP_TIMING.hold + STARTUP_TIMING.fadeOut + STARTUP_TIMING.blackHold <= t then
			bgAlpha = 1 - startupSmooth((t - (leadIn + STARTUP_TIMING.fadeIn + STARTUP_TIMING.hold + STARTUP_TIMING.fadeOut + STARTUP_TIMING.blackHold)) / STARTUP_TIMING.reveal)
		end
	end

	love.graphics.push("all")
	love.graphics.origin()
	love.graphics.setShader()

	if love.graphics.setStencilTest then
		love.graphics.setStencilTest()
	end

	if love.graphics.setScissor then
		love.graphics.setScissor()
	end

	love.graphics.setBlendMode("alpha", "alphamultiply")

	local w, h = love.graphics.getDimensions()

	love.graphics.setColor(STARTUP_BG, STARTUP_BG, STARTUP_BG, bgAlpha)
	love.graphics.rectangle("fill", 0, 0, w, h)

	if alpha > 0 then
		local logoW, logoH = startupState.logo:getDimensions()
		local scale = math.min(w * 0.38, h * 0.48, logoW) / math.max(logoW, logoH)

		love.graphics.setColor(1, 1, 1, alpha)
		love.graphics.draw(startupState.logo, math.floor((w - logoW * scale) * 0.5 + 0.5), math.floor((h - logoH * scale) * 0.5 + 0.5), 0, scale, scale)
	end

	love.graphics.pop()
end

--=====================================================================
local abyssDoors

do
-- abyss_doors: 无尽模式"深渊之门"三选一面板(部族门)
--=====================================================================

local ABYSS_SCALE = 2

local ABYSS_INK_A = {
	0.20392156862745098,
	0.15294117647058825,
	0.18823529411764706
}
local ABYSS_INK_B = {
	0.4549019607843137,
	0.3607843137254902,
	0.34509803921568627
}
local ABYSS_INK_C = {
	0.5882352941176471,
	0.24313725490196078,
	0.1568627450980392
}
local ABYSS_INK_D = {
	0.7333333333333333,
	0.6784313725490196,
	0.5215686274509804
}

abyssDoors = {}

local function abyssLang(ui)
	return _G.currentGameLang or ui and ui.menuSettings and ui.menuSettings.language or "ko"
end

local function abyssText(ui, key)
	return require("src.data.language").getText(key, abyssLang(ui))
end

-- "rrggbb" 十六进制色 -> 0..1 三元组
local function hexToRgb(hex)
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

local function easeOutCubic(x)
	return 1 - (1 - math.max(0, math.min(1, x)))^3
end

local function abyssSmooth(x)
	local t = math.max(0, math.min(1, x))

	return t * t * (3 - 2 * t)
end

function abyssDoors.open(ui, battlefield)
	local offer = require("src.game.endless").doorOffer(battlefield, ui)

	if not offer or not offer.doors or #offer.doors <= 0 then
		return false
	end

	battlefield.awakeningModal = {
		hoveredIndex = 0,
		t = 0,
		doors = true,
		depth = offer.depth,
		options = offer.doors,
		hoverProg = {}
	}
	battlefield.absorbMode = false

	if _G.__slotSaveAwakeningChoices then
		__slotSaveAwakeningChoices()
	end

	return true
end

abyssDoors.MIN_W = 34
abyssDoors.MIN_H = 21

-- 九宫格卷轴底图的懒加载(图片与 3x3 切片)
local scrollImage = nil
local scrollQuads = nil

local function getScrollImage()
	if scrollImage == nil then
		local ok, img = pcall(love.graphics.newImage, "src/sprites/background/menu/abyssscroll.png")

		scrollImage = ok and img or false

		if scrollImage then
			scrollImage:setFilter("nearest", "nearest")

			local imgW, imgH = scrollImage:getDimensions()
			local cols = {
				{ 0, 17 },
				{ 17, 94 },
				{ 111, 17 }
			}
			local rows = {
				{ 0, 10 },
				{ 10, 22 },
				{ 32, 11 }
			}

			scrollQuads = {}

			for row = 1, 3 do
				for col = 1, 3 do
					scrollQuads[row * 3 + col] = love.graphics.newQuad(cols[col][1], rows[row][1], cols[col][2], rows[row][2], imgW, imgH)
				end
			end
		end
	end

	return scrollImage or nil
end

-- 以九宫格方式把卷轴底图拉伸绘制到 (x, y, w, h)
local function drawScrollPatch(x, y, w, h)
	local img = getScrollImage()

	if not img then
		return
	end

	local g = love.graphics
	local colW = { 17, math.max(0, w - 34), 17 }
	local rowH = { 10, math.max(0, h - 21), 11 }
	local cy = y

	for row = 1, 3 do
		local cx = x

		for col = 1, 3 do
			if colW[col] > 0 and rowH[row] > 0 then
				local quad = scrollQuads[row * 3 + col]
				local _, _, qw, qh = quad:getViewport()

				g.draw(img, quad, cx, cy, 0, ABYSS_SCALE * colW[col] / qw, ABYSS_SCALE * rowH[row] / qh)
			end

			cx = cx + colW[col] * ABYSS_SCALE
		end

		cy = cy + rowH[row] * ABYSS_SCALE
	end
end

abyssDoors.drawScroll = drawScrollPatch

local function innerRect(x, y, w, h)
	return x + 13 * ABYSS_SCALE, y + 8 * ABYSS_SCALE, (w - 26) * ABYSS_SCALE, (h - 17) * ABYSS_SCALE
end

abyssDoors.inner = innerRect

-- 硬边 alpha 着色器(懒加载): 让卷轴描边保持锐利
local hardAlphaShader = nil

local function getHardAlphaShader()
	if hardAlphaShader == nil then
		local ok, shader = pcall(love.graphics.newShader, "      vec4 effect(vec4 c, Image t, vec2 tc, vec2 sc) { return vec4(c.rgb, c.a * step(0.5, Texel(t, tc).a)); }\n    ")

		hardAlphaShader = ok and shader or false
	end

	return hardAlphaShader or nil
end

-- 用着色器给卷轴底图描一圈亮边
local function drawScrollOutlined(x, y, w, h, alpha)
	local shader = getHardAlphaShader()

	if not shader or alpha <= 0 then
		return
	end

	local g = love.graphics

	g.setShader(shader)
	g.setColor(0.9294117647058824, 0.9019607843137255, 0.9529411764705882, alpha)

	for _, off in ipairs({
		{ -1, 0 },
		{ 1, 0 },
		{ 0, -1 },
		{ 0, 1 }
	}) do
		drawScrollPatch(x + off[1] * ABYSS_SCALE, y + off[2] * ABYSS_SCALE, w, h)
	end

	g.setShader()
end

-- 把逻辑坐标的裁剪矩形换算到当前变换下并设置 scissor
local function setTransformedScissor(x, y, w, h)
	local g = love.graphics
	local x1, y1 = g.transformPoint(x, y)
	local x2, y2 = g.transformPoint(x + w, y + h)

	g.setScissor(math.floor(x1 + 0.5), math.floor(y1 + 0.5), math.max(0, math.floor(x2 - x1 + 0.5)), math.max(0, math.floor(y2 - y1 + 0.5)))
end

-- 面板布局基准: 返回可用区域、标题基线 Y 与底部 Y
local function layoutMetrics(ui, opts)
	local vw = ui.virtual and ui.virtual.W or love.graphics.getWidth()
	local vh = ui.virtual and ui.virtual.H or love.graphics.getHeight()
	local area = opts.area or {
		y = 0,
		x = 0,
		w = vw,
		h = vh
	}
	local scale = ui.scale or 1
	local topPad = math.floor(12 * scale)
	local topY = area.y + topPad + math.floor(28 * scale)
	local availH = area.h - topPad * 2 - math.floor(28 * scale)

	return area, math.max(topY, topY + math.floor(availH * 0.45 + 0.5) - 20), topY + math.floor(availH * 0.97 + 0.5)
end

-- 带统计图标的富文本宽度(宿主可注入实现, 否则退回普通测宽)
local function richTextWidth(text, font, scale)
	local fn = rawget(_G, "__slotRichTextWidthWithStatIcons")

	return fn and fn(text, {
		font = font,
		scale = scale
	}) or font:getWidth(text) * (scale or 1)
end

-- 带统计图标的富文本绘制(宿主可注入实现, 否则普通 print)
local function drawRichText(text, font, scale, x, y, bodyColor, numberColor)
	local fn = rawget(_G, "__slotDrawRichTextWithStatIcons")

	love.graphics.setFont(font)

	if fn then
		fn(text, x, y, {
			font = font,
			scale = scale or 1,
			bodyColor = bodyColor,
			numberColor = numberColor or bodyColor
		})
	else
		love.graphics.setColor(bodyColor)
		love.graphics.print(text, x, y, 0, scale or 1, scale or 1)
	end
end

-- 在 maxWidth 内能用原字体就用原字体, 否则换小字体
local function fitFont(text, font, maxWidth, lang)
	if richTextWidth(text, font, 1) <= maxWidth then
		return font, 1
	end

	local small, smallScale = require("src.ui.widgets").text_fit.smallFont(lang, font)

	if small then
		return small, smallScale
	end

	return font, 1
end

function abyssDoors.tribeName(ui, door)
	if door.body == door.gear then
		return abyssText(ui, "endless_tribe_" .. door.body .. "_name")
	end

	return abyssText(ui, "endless_alliance_fmt"):gsub("{a}", abyssText(ui, "endless_tribe_" .. door.body .. "_short")):gsub("{b}", abyssText(ui, "endless_tribe_" .. door.gear .. "_short"))
end

function abyssDoors.traits(ui, door)
	local traits = {
		abyssText(ui, "endless_tribe_" .. door.body .. "_trait")
	}

	if door.gear ~= door.body then
		traits[2] = abyssText(ui, "endless_tribe_" .. door.gear .. "_trait")
	end

	return traits
end

function abyssDoors.rewardText(ui, door)
	local endless = require("src.game.endless")
	local depth = door.depth or 1

	if door.reward == "gold" then
		return "{gold.png} " .. endless.doorGold(depth)
	end

	if door.reward == "essence" then
		return "{essence.png} " .. endless.doorEssence(depth)
	end

	if door.reward == "fate" then
		if type(door.cards) == "table" and #door.cards >= 2 then
			return abyssText(ui, "endless_door_fate_both")
		end

		return abyssText(ui, "endless_door_fate_line"):gsub("{card}", door.card == 3 and "A" or "B")
	end

	if endless.doorPicks(depth) >= 2 then
		return abyssText(ui, "endless_door_core_twice")
	end

	return abyssText(ui, "endless_door_core_line")
end

local TRIBE_COLORS = {
	deep = {
		0.20392156862745098,
		0.17254901960784313,
		0.4627450980392157
	},
	blood = {
		0.5882352941176471,
		0.10980392156862745,
		0.1568627450980392
	},
	frost = {
		0.1411764705882353,
		0.3607843137254902,
		0.5882352941176471
	},
	ash = {
		0.611764705882353,
		0.2823529411764706,
		0.10196078431372549
	},
	venom = {
		0.1803921568627451,
		0.4235294117647059,
		0.14901960784313725
	},
	royal = {
		0.6274509803921569,
		0.4,
		0.03137254901960784
	},
	shadow = {
		0.3607843137254902,
		0.25098039215686274,
		0.47058823529411764
	},
	sand = {
		0.5333333333333333,
		0.3764705882352941,
		0.1411764705882353
	}
}

-- 门的光环色: 取 endless_look.AURA 的十六进制色并压暗
local function auraColor(door, alpha)
	local r, g, b = hexToRgb((require("src.ui.endless_look").AURA[door.body] or {
		"",
		"58457a"
	})[2])

	return {
		r * 0.72,
		g * 0.72,
		b * 0.72,
		alpha
	}
end

local DOOR_PAD = 4
local DOOR_GAP = 3
local BANNER_PAD_X = 8
local BANNER_PAD_Y = 7

-- 一扇门的布局度量: 区域、标题基线 Y、单门宽度
local function doorMetrics(ui, opts)
	local area, midY = layoutMetrics(ui, opts)

	return area, midY, math.floor((area.w - DOOR_PAD * 2 - DOOR_GAP * 2) / 3)
end

-- 第 index 扇门的中心 X
local function doorCenterX(area, doorW, index)
	return math.floor(area.x + DOOR_PAD + doorW / 2 + (index - 1) * (doorW + DOOR_GAP) + 0.5)
end

local TEXT_OFFSETS = {
	{ -1, 0 },
	{ 1, 0 },
	{ 0, -1 },
	{ 0, 1 }
}

-- 带描边的居中文本: 先逐段画深色描边, 再用富文本画正文
local function drawTextOutlined(text, font, scale, centerX, y, color, numberColor)
	local g = love.graphics
	local x = math.floor(centerX - richTextWidth(text, font, scale) / 2 + 0.5)

	g.setFont(font)

	local pos = 1
	local prefix = ""

	while pos <= #text do
		local s, e = text:find("{[%w_%-]+%.png}", pos)
		local seg = text:sub(pos, (s or #text + 1) - 1)

		if prefix:find("%.png}$") then
			seg = seg:gsub("^[ \t]+", "")
		end

		if seg ~= "" then
			local segX = x + richTextWidth(prefix, font, scale)

			g.setColor(0.13, 0.1, 0.13, 0.8 * (color[4] or 1))

			for _, off in ipairs(TEXT_OFFSETS) do
				g.print(seg, segX + off[1], y + off[2], 0, scale, scale)
			end
		end

		if not s then
			break
		end

		prefix = text:sub(1, e)
		pos = e + 1
	end

	drawRichText(text, font, scale, x, y, color, numberColor)
end

-- 逐行绘制文本块(每行走描边居中绘制)
local function drawBlock(block, cx, y, color, numberColor)
	local lineH = math.ceil(block.font:getHeight() * (block.scale or 1)) + 2

	for i, line in ipairs(block.lines) do
		drawTextOutlined(line, block.font, block.scale or 1, cx, y + (i - 1) * lineH, color, numberColor)
	end
end

-- 文本块的像素高度(按行距 lh + 2 累加)
local function blockHeight(block)
	local lh = math.ceil(block.font:getHeight() * (block.scale or 1))

	return lh + (#block.lines - 1) * (lh + 2)
end

-- 把文本适配进 maxWidth: 优先 text_fit, 放不下时换小字体并按词换行
local function makeTextBlock(text, font, maxWidth, lang, forceSmall)
	local widgets = require("src.ui.widgets")

	if not forceSmall then
		local fit = widgets.text_fit.fit(text, maxWidth, font, {
			allowSmall = false,
			maxLines = 2,
			lang = lang
		})

		if not fit.scroll then
			return {
				font = fit.font,
				scale = fit.scale or 1,
				lines = fit.lines,
				lineH = math.ceil(fit.font:getHeight() * (fit.scale or 1)) + 2,
				width = fit.width or maxWidth
			}
		end
	end

	local small, smallScale = widgets.text_fit.smallFont(lang, font)

	small = small or font
	smallScale = smallScale or 1

	local function measure(str)
		return math.ceil(small:getWidth(str) * smallScale)
	end

	local words = {}

	for word in text:gmatch("%S+") do
		if measure(word) > maxWidth and word:find("-", 1, true) then
			local first = true

			for part in word:gmatch("[^%-]+%-?") do
				words[#words + 1] = {
					part,
					glue = not first
				}
				first = false
			end
		else
			words[#words + 1] = {
				word
			}
		end
	end

	local lines = {}
	local cur = ""

	for _, w in ipairs(words) do
		local cand = cur == "" and w[1] or cur .. (w.glue and "" or " ") .. w[1]

		if cur ~= "" and measure(cand) > maxWidth then
			lines[#lines + 1] = cur
			cur = w[1]
		else
			cur = cand
		end
	end

	if cur ~= "" then
		lines[#lines + 1] = cur
	end

	local widest = 0

	for _, line in ipairs(lines) do
		widest = math.max(widest, measure(line))
	end

	return {
		small = true,
		font = small,
		scale = smallScale,
		lines = lines,
		lineH = math.ceil(small:getHeight() * smallScale) + 2,
		width = math.min(maxWidth, widest)
	}
end

-- 文本块的像素高度(用块自带的 lineH)
local function blockPixelHeight(block)
	return math.ceil(block.font:getHeight() * block.scale) + (#block.lines - 1) * block.lineH
end

-- 单行文本的真实墨迹边界: 渲染到离屏画布后扫描 alpha(按字体弱缓存)
local textBoundsCache = setmetatable({}, {
	__mode = "k"
})

local function textBounds(font, scale, text)
	local cache = textBoundsCache[font]

	if not cache then
		cache = {}
		textBoundsCache[font] = cache
	end

	local key = tostring(scale) .. "\000" .. text
	local bounds = cache[key]

	if bounds then
		return bounds
	end

	local pad = 4
	local estW = math.ceil(richTextWidth(text, font, scale))

	bounds = {
		0,
		0,
		estW - 1,
		math.ceil(font:getHeight() * scale) - 1
	}

	local canvasW = math.max(1, estW + pad * 2 + 16)
	local canvasH = math.max(1, math.ceil(font:getHeight() * scale) + pad * 2 + 8)
	local ok, canvas = pcall(love.graphics.newCanvas, canvasW, canvasH)

	if ok and canvas then
		local g = love.graphics

		g.push("all")
		g.setCanvas(canvas)
		g.origin()
		g.setScissor()
		g.setShader()
		g.clear(0, 0, 0, 0)

		if not text:find("{", 1, true) then
			g.setFont(font)
			g.setColor(1, 1, 1, 1)
			g.print(text, pad, pad, 0, scale, scale)
		else
			drawRichText(text, font, scale, pad, pad, {
				1,
				1,
				1,
				1
			})
		end

		g.pop()

		local data = canvas:newImageData()
		local minX, minY = canvasW, canvasH
		local maxX, maxY = -1, -1

		for py = 0, canvasH - 1 do
			for px = 0, canvasW - 1 do
				local _, _, _, a = data:getPixel(px, py)

				if a > 0.05 then
					if px < minX then
						minX = px
					end

					if py < minY then
						minY = py
					end

					if px > maxX then
						maxX = px
					end

					if py > maxY then
						maxY = py
					end
				end
			end
		end

		if minX <= maxX then
			bounds = {
				minX - pad,
				minY - pad,
				maxX - pad,
				maxY - pad
			}
		end

		data:release()
		canvas:release()
	end

	cache[key] = bounds

	return bounds
end

-- 多行文本的整体墨迹: 返回每行边界、最小 Y 与墨迹总高
local function blockInk(font, scale, lines, lineStep)
	local bounds = {}
	local minY = math.huge
	local maxY = -math.huge

	for i, line in ipairs(lines) do
		local b = textBounds(font, scale, line)

		bounds[i] = b
		minY = math.min(minY, (i - 1) * lineStep + b[2])
		maxY = math.max(maxY, (i - 1) * lineStep + b[4])
	end

	if minY == math.huge then
		minY = 0
		maxY = 0
	end

	return bounds, minY, maxY - minY + 1
end

abyssDoors.blockInk = blockInk

-- 在 (centerX, topY, width, height) 区域内居中绘制多行文本
local function drawCentred(font, scale, lines, lineStep, centerX, topY, width, height, color, numberColor, inkColor)
	local bounds, minY, inkH = blockInk(font, scale, lines, lineStep)
	local firstY = topY + math.floor((height - inkH) / 2) - minY
	local g = love.graphics

	for i, line in ipairs(lines) do
		local b = bounds[i]
		local x = centerX + math.floor((width - (b[3] - b[1] + 1)) / 2) - b[1]
		local y = firstY + (i - 1) * lineStep

		if not inkColor and not line:find("{", 1, true) then
			g.setFont(font)

			if numberColor then
				g.setColor(numberColor)

				for _, off in ipairs(TEXT_OFFSETS) do
					g.print(line, x + off[1], y + off[2], 0, scale, scale)
				end
			end

			g.setColor(color)
			g.print(line, x, y, 0, scale, scale)
		else
			drawRichText(line, font, scale, x, y, color, inkColor or color)
		end
	end
end

abyssDoors.drawCentred = drawCentred

-- 门顶横幅的布局(按 modal 缓存): 统一三扇门的字体大小后量宽高
local function bannerLayout(ui, opts, modal, font, key)
	modal._banner = modal._banner or {}

	if modal._banner[key] then
		return modal._banner[key]
	end

	local _, _, doorW = doorMetrics(ui, opts)
	local availW = math.floor(doorW / ABYSS_SCALE)
	local textBudget = (availW - 26) * ABYSS_SCALE - BANNER_PAD_X * 2
	local fits = {}
	local anySmall = false

	for i, opt in ipairs(modal.options) do
		local fit = makeTextBlock(abyssDoors.tribeName(ui, opt), font, textBudget, key)

		fits[i] = fit

		if not anySmall then
			anySmall = fit.small == true
		end
	end

	local maxTextW = 0
	local maxInkH = 0

	for i, opt in ipairs(modal.options) do
		if anySmall and not fits[i].small then
			fits[i] = makeTextBlock(abyssDoors.tribeName(ui, opt), font, textBudget, key, true)
		end

		local _, _, inkH = blockInk(fits[i].font, fits[i].scale, fits[i].lines, fits[i].lineH)

		maxTextW = math.max(maxTextW, fits[i].width)
		maxInkH = math.max(maxInkH, inkH)
	end

	local result = {
		w = math.max(54, math.min(availW, math.ceil((maxTextW + BANNER_PAD_X * 2) / ABYSS_SCALE) + 26)),
		h = 17 + (maxInkH + BANNER_PAD_Y * 2) / ABYSS_SCALE,
		fits = fits
	}

	modal._banner[key] = result

	return result
end

-- 单扇门的完整布局矩形
local function doorLayout(ui, opts, index, banner)
	local area, midY, doorW = doorMetrics(ui, opts)
	local cx = doorCenterX(area, doorW, index)
	local topY = area.y + 66
	local rewardY = topY + banner.h * ABYSS_SCALE + 6

	return {
		x = math.floor(cx - banner.w * ABYSS_SCALE / 2 + 0.5),
		y = topY,
		w = banner.w,
		h = banner.h,
		cx = cx,
		feetY = math.max(midY + 38, rewardY + 60),
		rewardY = rewardY,
		colW = doorW,
		rect = {
			x = cx - math.floor(doorW / 2),
			y = topY - 2,
			w = doorW,
			h = rewardY + 18 - (topY - 2)
		}
	}
end

abyssDoors.layout = doorLayout

-- 门的入场进度(带结算淡出)
local function doorProgress(modal, i)
	local p = easeOutCubic(((modal.t or 0) - (i - 1) * 0.12) / 0.38)
	local res = modal.resolving

	if res then
		p = p * (1 - abyssSmooth((res.t - (res.chosenIndex == i and 0.25 or 0)) / 0.3))
	end

	return p
end

-- 门的入场进度(延迟版): 返回进度、结算淡出量、是否为未被选中的门
local function doorProgressB(modal, i)
	local p = easeOutCubic(((modal.t or 0) - 0.22 - (i - 1) * 0.12) / 0.45)
	local res = modal.resolving
	local fade = 0

	if res then
		fade = abyssSmooth((res.t - (res.chosenIndex == i and 0.25 or 0)) / 0.3)
	end

	return p, fade, res and res.chosenIndex ~= i
end

local function pointInRect(rect, x, y)
	return rect and rect.x <= x and x <= rect.x + rect.w and rect.y <= y and y <= rect.y + rect.h
end

function abyssDoors.update(ui, battlefield, modal, dt)
	local res = modal.resolving

	if res then
		res.t = res.t + dt
		modal.hoveredIndex = 0

		if res.t >= res.dur then
			local chosen = require("src.game.endless").chooseDoor(battlefield, res.chosenIndex)

			battlefield.awakeningModal = nil

			if chosen and _G.__slotEndlessDoorReward then
				__slotEndlessDoorReward(chosen)
			end

			if _G.__slotSaveAwakeningChoices then
				__slotSaveAwakeningChoices()
			end
		end

		return
	end

	local mx = ui.tooltip and ui.tooltip.mouseX or -1000
	local my = ui.tooltip and ui.tooltip.mouseY or -1000
	local hovered = 0

	for i = 1, #modal.options do
		if doorProgress(modal, i) > 0.9 and pointInRect(modal.rects and modal.rects[i], mx, my) then
			hovered = i

			break
		end
	end

	modal.hoveredIndex = hovered

	for i = 1, #modal.options do
		local p = modal.hoverProg[i] or 0

		modal.hoverProg[i] = hovered == i and math.min(1, p + dt * 6) or math.max(0, p - dt * 8)
	end
end

function abyssDoors.click(ui, battlefield, modal, x, y, button)
	if modal.resolving or button ~= 1 then
		return true
	end

	for i = 1, #modal.options do
		if doorProgress(modal, i) > 0.9 and pointInRect(modal.rects and modal.rects[i], x, y) then
			modal.resolving = {
				dur = 0.6,
				t = 0,
				chosenIndex = i
			}

			local snd = battlefield.assets and battlefield.assets.audio and battlefield.assets.audio.buttonClick

			if snd and snd.play then
				if snd.stop then
					snd:stop()
				end

				local vol = battlefield.ui and battlefield.ui.menuSettings and battlefield.ui.menuSettings.sfxVolume or 1
				local gain = battlefield.assets.audioBaseGain and battlefield.assets.audioBaseGain.buttonClick or 1

				if snd.setVolume then
					snd:setVolume(vol * gain * 0.5)
				end

				snd:play()
			end

			return true
		end
	end

	return true
end

local UNIT_ALIASES = {
	Orc = "MiniOrc"
}

-- 按门的阶段在单位图鉴里找精灵表: 返回精灵表与命中的键名
local function unitSprite(ctx)
	local endless = require("src.game.endless")
	local stage = math.max(1, math.min(endless.STAGES, math.floor(tonumber(ctx.stage or ctx.currentStage) or 1)))
	local sample = require("src.ui.endless_look").SAMPLE[stage]
	local units = ctx.assets and ctx.assets.units

	if not sample or not units then
		return nil
	end

	local name = (require("src.data.language").getEnemyName(sample, nil, "ko") or sample):gsub("%s*%b()%s*$", "")
	local candidates = {
		UNIT_ALIASES[sample] or sample,
		sample,
		name .. " (" .. sample .. ")",
		sample:gsub(" ", "_"),
		name
	}

	for _, cand in ipairs(candidates) do
		if units[cand] then
			return units[cand], cand
		end
	end

	return nil
end

-- 取门上单位当前帧: 返回图片、帧 quad 与精灵表
local function unitFrame(ctx, door, phase, timeOffset, moving)
	local sheet, key = unitSprite(ctx)
	local frames = sheet and sheet.quads and (moving and sheet.quads.walk or sheet.quads.idle)

	if not frames or not frames[1] then
		return nil
	end

	local img = require("src.ui.endless_look").image(key, phase, nil, {
		door.body,
		door.gear
	}) or sheet.image
	local anims = sheet.animations
	local animDef = anims and anims[(moving and sheet.quads.walk) and "walk" or "idle"]
	local speed = tonumber(animDef and animDef.speed) or 0.15
	local now = (love.timer and love.timer.getTime and love.timer.getTime()) or 0

	return img, frames[1 + math.floor((now + timeOffset) / math.max(0.03, speed)) % #frames] or frames[1], sheet
end

-- 通过宿主注入的函数画单位的地面影子(雪貂信使单位专用)
local function ferretShadow(ctx, quad, sheet, x, y, alpha, flip)
	local fn = rawget(_G, "__slotDrawFerretCourierUnitShadow")

	if not fn or alpha <= 0 then
		return
	end

	local _, _, vw, vh = quad:getViewport()
	local frameW = sheet.frameW or vw
	local frameH = sheet.frameH or vh
	local sx, sy = x, y
	local anchor = sheet.shadowFootAnchor

	if anchor then
		local ax = tonumber(anchor.x) or frameW * 0.5

		sx = sx + (ax - frameW * 0.5) * ABYSS_SCALE * (flip and 1 or -1)
		sy = math.floor(sy + ((tonumber(anchor.y) or frameH) - frameH) * ABYSS_SCALE + 0.5)
	end

	local battle = ctx.ui and ctx.ui.battle or {}

	fn(sheet, ABYSS_SCALE, sx, sy, alpha, battle.shadow or {})
end

-- 画单位精灵(可选硬边描边), 以 (cx, feetY) 为脚底中心定位
local function drawUnitSprite(img, quad, sheet, cx, feetY, alpha, outline, flip)
	local g = love.graphics
	local _, _, vw, vh = quad:getViewport()
	local sx = flip and ABYSS_SCALE or -ABYSS_SCALE
	local dx

	if flip then
		dx = math.floor(cx - vw * ABYSS_SCALE / 2 + 0.5)
	else
		dx = math.floor(cx + vw * ABYSS_SCALE / 2 + 0.5)
	end

	local dy = math.floor(feetY - vh * ABYSS_SCALE + 0.5)
	local shader = nil

	if alpha > 0 then
		shader = getHardAlphaShader()
	end

	if shader then
		g.setShader(shader)
		g.setColor(0.9294117647058824, 0.9019607843137255, 0.9529411764705882, alpha * outline)

		for _, off in ipairs(TEXT_OFFSETS) do
			g.draw(img, quad, dx + off[1] * ABYSS_SCALE, dy + off[2] * ABYSS_SCALE, 0, sx, ABYSS_SCALE)
		end

		g.setShader()
	end

	g.setColor(1, 1, 1, alpha)
	g.draw(img, quad, dx, dy, 0, sx, ABYSS_SCALE)
end

-- 全屏压暗(左上角留一个椭圆亮孔, 着色器柔边)
local holeMaskShader = nil

local function drawHoleMask(ui, area, alpha, hole)
	if alpha <= 0 then
		return
	end

	local g = love.graphics
	local mask = ui.classCard and ui.classCard.overlayMask or {}
	local holeW = math.max(0, math.min(area.w, math.floor(area.w * (mask.holeFracW or 0.14) + 0.5) + (mask.padPx or 0)))
	local holeH = math.max(0, math.min(area.h, math.floor(area.h * (mask.holeFracH or 0.18) + 0.5) + (mask.padPx or 0)))
	local shader = nil

	if hole and hole.k > 0 then
		if holeMaskShader == nil then
			local ok, sh = pcall(g.newShader, [[
        extern vec2 c;
        extern vec2 r;
        extern float k;
        vec4 effect(vec4 col, Image t, vec2 tc, vec2 sc) {
          float e = length((sc - c) / r);
          float hole = 1.0 - smoothstep(0.45, 1.0, e);
          return vec4(col.rgb, col.a * (1.0 - hole * k));
        }
      ]])

			holeMaskShader = ok and sh or false
		end

		shader = holeMaskShader or nil

		if shader then
			local cx, cy = g.transformPoint(hole.x, hole.y)
			local hx, hy = g.transformPoint(hole.x + hole.rx, hole.y + hole.ry)

			shader:send("c", {
				cx,
				cy
			})
			shader:send("r", {
				math.max(1, hx - cx),
				math.max(1, hy - cy)
			})
			shader:send("k", hole.k)
			g.setShader(shader)
		end
	end

	g.setColor(0, 0, 0, alpha * 0.65)
	g.rectangle("fill", area.x + holeW, area.y, area.w - holeW, holeH)
	g.rectangle("fill", area.x, area.y + holeH, area.w, area.h - holeH)

	if shader then
		g.setShader()
	end
end

-- 悬停时在门下方展开的详情面板(特质文本 + 深度波次)
local function drawDoorDetails(ui, battlefield, door, lay, appear, font, lang)
	local area = layoutMetrics(ui, battlefield)
	local textFit = require("src.ui.widgets").text_fit
	local wrapFn = rawget(_G, "__slotWrapRichTextWithStatIcons")
	local maxTextW = math.min(100, math.floor((lay.w - 16) / ABYSS_SCALE))
	local bodyW = (maxTextW - 26) * ABYSS_SCALE - BANNER_PAD_X * 2
	local depthText = nil

	if door.depth then
		local from, to = require("src.game.endless").depthWaves(door.depth)

		depthText = abyssText(ui, "endless_door_waves"):gsub("{from}", tostring(from)):gsub("{to}", tostring(to))
	end

	local traitsText = table.concat(abyssDoors.traits(ui, door), "\n")
	local block = textFit.fitBlock(traitsText, bodyW, 400, font, {
		lineH = font:getHeight() + 5,
		lang = lang,
		wrap = wrapFn and function(a, b, blk)
			return wrapFn(a, b, {
				font = blk.font,
				scale = blk.scale
			})
		end or nil
	})
	local blockScale = block.scale or 1
	local _, _, inkH = blockInk(block.font, blockScale, block.lines, block.lineH)
	local depthBound, depthMinY, depthInkH = nil, 0, 0

	if depthText then
		local db, dMinY, dInkH = blockInk(block.font, blockScale, {
			depthText
		}, block.lineH)

		depthBound, depthMinY, depthInkH = db[1], dMinY, dInkH
	end

	local totalH = inkH + (depthText and DOOR_GAP + 2 + depthInkH or 0)
	local panelH = 17 + (totalH + BANNER_PAD_Y * 2) / ABYSS_SCALE
	local textWPx = maxTextW * ABYSS_SCALE
	local px = math.max(area.x + 6, math.min(area.x + area.w - 6 - textWPx, math.floor(lay.cx - textWPx / 2 + 0.5)))
	local py = math.min(lay.feetY + 6, area.y + area.h - 4 - panelH * ABYSS_SCALE)
	local panelW = math.floor(abyssDoors.MIN_W + (maxTextW - abyssDoors.MIN_W) * appear + 0.5)
	local panelX = math.floor(px + (maxTextW - panelW) * ABYSS_SCALE / 2 + 0.5)
	local g = love.graphics

	g.setColor(1, 1, 1, math.min(1, appear * 4))
	drawScrollPatch(panelX, py, panelW, panelH)

	local fadeIn = math.max(0, math.min(1, (appear - 0.75) / 0.25))

	if fadeIn <= 0 then
		return
	end

	local ix, iy, iw, ih = innerRect(px, py, maxTextW, panelH)

	setTransformedScissor(innerRect(panelX, py, panelW, panelH))

	local textTopY = iy + math.floor((ih - totalH) / 2)

	drawCentred(block.font, blockScale, block.lines, block.lineH, ix, textTopY, iw, inkH, {
		ABYSS_INK_A[1],
		ABYSS_INK_A[2],
		ABYSS_INK_A[3],
		fadeIn
	}, {
		ABYSS_INK_C[1],
		ABYSS_INK_C[2],
		ABYSS_INK_C[3],
		fadeIn
	})

	if depthText and depthBound then
		g.setFont(block.font)
		g.setColor(ABYSS_INK_B[1], ABYSS_INK_B[2], ABYSS_INK_B[3], fadeIn)
		g.print(depthText, ix + math.floor((iw - (depthBound[3] - depthBound[1] + 1)) / 2) - depthBound[1], textTopY + inkH + DOOR_GAP + 2 - depthMinY, 0, blockScale, blockScale)
	end

	g.setScissor()
end

-- 顶部的职业标题牌匾图 + 标题文字
local function drawTitle(ui, battlefield, title, alpha)
	if alpha <= 0 then
		return
	end

	local g = love.graphics
	local vw = ui.virtual and ui.virtual.W or g.getWidth()
	local vh = ui.virtual and ui.virtual.H or g.getHeight()
	local assetsUi = battlefield.assets and battlefield.assets.ui
	local titleImg = assetsUi and assetsUi.classTitle
	local bounds = assetsUi and assetsUi.classTitleBounds
	local quad = assetsUi and assetsUi.classTitleQuad

	if not titleImg or not bounds or not quad then
		return
	end

	local lang = abyssLang(ui)
	local plaque = require("src.ui.widgets").title_plaque
	local font = ui.fontTitle or g.getFont()
	local fitScale, fitFont, fitScale2 = plaque.fit(title, font, lang)

	g.setColor(1, 1, 1, alpha)
	plaque.draw(titleImg, quad, bounds, vw / bounds.iw, vh / bounds.ih, fitScale)

	local textCfg = ui.classTitleText or {}
	local inset = textCfg.insetPx or 0
	local tx = bounds.x * vw / bounds.iw + inset
	local ty = bounds.y * vh / bounds.ih + inset
	local tw = bounds.w * vw / bounds.iw - inset * 2
	local th = bounds.h * vh / bounds.ih - inset * 2
	local scale = 1

	if fitFont and fitFont ~= font then
		scale = fitScale2 or 1
		font = fitFont
	end

	g.setFont(font)

	local px = math.floor(tx + (tw - font:getWidth(title) * scale) / 2 + (textCfg.offsetX or 0) + 0.5)
	local py = math.floor(ty + (th - font:getHeight() * scale) / 2 + (textCfg.offsetY or 0) + (textCfg.baselineShiftPx or 0) + 0.5)
	local outline = textCfg.outline
	local outlineColor = outline and outline.color or {
		0,
		0,
		0,
		1
	}
	local thickness = math.max(1, outline and outline.thicknessPx or 1)

	g.setColor(outlineColor[1], outlineColor[2], outlineColor[3], (outlineColor[4] or 1) * alpha)

	for _, off in ipairs({
		{ -thickness, 0 },
		{ thickness, 0 },
		{ 0, -thickness },
		{ 0, thickness }
	}) do
		g.print(title, px + off[1], py + off[2], 0, scale, scale)
	end

	local color = textCfg.color or {
		1,
		1,
		1,
		1
	}

	g.setColor(color[1], color[2], color[3], (color[4] or 1) * alpha)
	g.print(title, px, py, 0, scale, scale)
end

function abyssDoors.draw(ui, battlefield, modal)
	local g = love.graphics
	local lang = abyssLang(ui)
	local cardFont = ui.fontClassCard or ui.font or g.getFont()
	local font = ui.fontGameOver or ui.font or g.getFont()
	local res = modal.resolving
	local area = layoutMetrics(ui, battlefield)
	local textFit = require("src.ui.widgets").text_fit
	local banner = bannerLayout(ui, battlefield, modal, cardFont, lang)
	local fade = math.min(1, (modal.t or 0) / 0.3) * (res and math.max(0, 1 - res.t / res.dur) or 1)
	local hole = nil

	for i = 1, #modal.options do
		local appear = 0

		if res then
			if res.chosenIndex == i then
				appear = 1 - abyssSmooth((res.t - 0.25) / 0.3)
			end
		else
			appear = abyssSmooth(modal.hoverProg[i] or 0)
		end

		if appear > 0 then
			local lay = abyssDoors.layout(ui, battlefield, i, banner)

			hole = {
				rx = 70,
				ry = 42,
				x = lay.cx,
				y = lay.feetY - 14,
				k = appear * 0.85
			}
		end
	end

	drawHoleMask(ui, area, fade, hole)

	modal.rects = {}

	for i, door in ipairs(modal.options) do
		local lay = abyssDoors.layout(ui, battlefield, i, banner)

		modal.rects[i] = lay.rect

		local progress = doorProgress(modal, i)
		local chosen = res and res.chosenIndex == i
		local hover = math.max(modal.hoverProg[i] or 0, chosen and 1 or 0)
		local appear, fade2, isOther = doorProgressB(modal, i)
		local smoothHover = abyssSmooth(modal.hoverProg[i] or 0)

		if chosen then
			smoothHover = 1
		end

		local unitAlpha = smoothHover * (1 - fade2)

		if unitAlpha > 0 and not isOther then
			local moving = smoothHover >= 1
			local bobY = math.floor((1 - smoothHover) * 30 + 0.5)
			local sprites = {}

			for _, off in ipairs({
				{ -28, -6, 0.9 },
				{ 28, -4, 0.2 },
				{ 0, 0, 0.55 }
			}) do
				local img, quad, sheet = unitFrame(battlefield, door, modal.depth, i * 0.37 + off[3], moving)

				if img then
					sprites[#sprites + 1] = {
						img,
						quad,
						sheet,
						lay.cx + off[1] + bobY,
						lay.feetY + off[2]
					}
				end
			end

			for _, s in ipairs(sprites) do
				ferretShadow(battlefield, s[2], s[3], s[4], s[5], unitAlpha, false)
			end

			for _, s in ipairs(sprites) do
				drawUnitSprite(s[1], s[2], s[3], s[4], s[5], unitAlpha, 0.85, false)
			end
		end

		local rewardAlpha = math.max(0, math.min(1, ((modal.t or 0) - 0.45 - (i - 1) * 0.12) / 0.25)) * (1 - fade2)

		if rewardAlpha > 0 then
			local rtext = abyssDoors.rewardText(ui, door)
			local c1 = {
				1,
				0.95,
				0.84,
				rewardAlpha
			}
			local c2 = {
				1,
				0.86,
				0.45,
				rewardAlpha
			}

			if rtext:find("{", 1, true) then
				local f, s = fitFont(rtext, font, lay.colW - 8, lang)

				drawTextOutlined(rtext, f, s, lay.cx, lay.rewardY, c1, c2)
			else
				local fit = textFit.fit(rtext, lay.colW - 8, font, {
					maxLines = 2,
					lang = lang
				})

				drawBlock(fit, lay.cx, lay.rewardY, c1, c2)
			end
		end

		if progress > 0 then
			local fill = math.min(1, progress * 4)
			local panelW = math.floor(abyssDoors.MIN_W + (lay.w - abyssDoors.MIN_W) * progress + 0.5)
			local px = math.floor(lay.x + (lay.w - panelW) * ABYSS_SCALE / 2 + 0.5)
			local py = lay.y - math.floor((modal.hoverProg[i] or 0) * 2 + 0.5)

			drawScrollOutlined(px, py, panelW, lay.h, fill * hover)
			g.setColor(1, 1, 1, fill)
			drawScrollPatch(px, py, panelW, lay.h)

			local nameAlpha = math.max(0, math.min(1, (progress - 0.75) / 0.25))

			if nameAlpha > 0 then
				local ox, oy, ow, oh = innerRect(lay.x, py, lay.w, lay.h)

				setTransformedScissor(innerRect(px, py, panelW, lay.h))

				local fit = banner.fits[i]
				local tribeColor = TRIBE_COLORS[door.body] or ABYSS_INK_A

				drawCentred(fit.font, fit.scale, fit.lines, fit.lineH, ox, oy, ow, oh, {
					tribeColor[1],
					tribeColor[2],
					tribeColor[3],
					nameAlpha
				})
				g.setScissor()
			end
		end
	end

	for i = 1, #modal.options do
		local hp = modal.hoverProg[i] or 0

		if hp > 0 and not res then
			local lay = abyssDoors.layout(ui, battlefield, i, banner)

			drawDoorDetails(ui, battlefield, modal.options[i], lay, abyssSmooth(hp), font, lang)
		end
	end

	drawTitle(ui, battlefield, abyssText(ui, "endless_door_title"), fade)
end

--=====================================================================
end

local awakening

do
-- awakening: 觉醒三选一卡牌弹窗(+ 沙盒模式的单位选择器)
--=====================================================================

local GAME_AWAKENING = require("src.game.awakening")
local TOOLTIP_MODULE = require("src.ui.tooltip")

awakening = {
	language = function (ui)
		return _G.currentGameLang or ui and ui.menuSettings and ui.menuSettings.language or "ko"
	end,
	text = function (ui, key, ...)
		local s = require("src.data.language").getText(key, awakening.language(ui), ...)

		return select("#", ...) > 0 and string.format(s, ...) or s
	end,
	content = function (ui, catalog, entry, stage)
		local langMod = require("src.data.language")
		local lang = awakening.language(ui)

		return langMod.getAwakeningText(catalog, entry, "name", nil, lang), langMod.getAwakeningText(catalog, entry, "text", stage, lang), langMod.getAwakeningText(catalog, entry, "limit", stage, lang)
	end,
	titleColors = {
		["일반 패시브 / 아군 보호"] = {
			0.6313725490196078,
			0.8392156862745098,
			0.7450980392156863,
			1
		},
		["일반 패시브 / 상황 반응"] = {
			0.9372549019607843,
			0.6980392156862745,
			0.592156862745098,
			1
		},
		["일반 패시브 / 상시·배치"] = {
			0.615686274509804,
			0.792156862745098,
			0.9411764705882353,
			1
		},
		["고유 능력 연계 / 고유 능력 연계"] = {
			0.7764705882352941,
			0.6901960784313725,
			0.9372549019607843,
			1
		},
		["소환수 패시브 / 소환수 상태"] = {
			0.6313725490196078,
			0.8392156862745098,
			0.6666666666666666,
			1
		}
	},
	titlePalette = {
		{
			0.6313725490196078,
			0.8392156862745098,
			0.7450980392156863,
			1
		},
		{
			0.9372549019607843,
			0.6980392156862745,
			0.592156862745098,
			1
		},
		{
			0.615686274509804,
			0.792156862745098,
			0.9411764705882353,
			1
		},
		{
			0.7764705882352941,
			0.6901960784313725,
			0.9372549019607843,
			1
		},
		{
			0.9215686274509803,
			0.803921568627451,
			0.5333333333333333,
			1
		},
		{
			0.9058823529411765,
			0.6509803921568628,
			0.796078431372549,
			1
		},
		{
			0.6823529411764706,
			0.8470588235294118,
			0.5607843137254902,
			1
		},
		{
			0.5607843137254902,
			0.8549019607843137,
			0.8588235294117647,
			1
		}
	},
	titleColor = function (entry)
		if awakening.titleColors[entry.category] then
			return awakening.titleColors[entry.category]
		end

		local letter, digits = (entry.id or ""):match("^(%a)(%d+)$")

		return awakening.titlePalette[((tonumber(digits) or 1) - 1 + (({
			H = 1,
			W = 0,
			M = 6,
			A = 2,
			S = 4,
			J = 5,
			D = 3
		})[letter] or 0)) % #awakening.titlePalette + 1]
	end,
	open = function (battlefield, unit)
		if battlefield and (battlefield.gameOver or battlefield.mode == "battle" or battlefield.classSelect or battlefield.awakeningModal or battlefield.imprintModal and battlefield.imprintModal.active) then
			return false
		end

		if not GAME_AWAKENING.available(battlefield, unit) then
			return false
		end

		local options = GAME_AWAKENING.offer(unit)

		if not options or #options == 0 then
			return false
		end

		battlefield.awakeningModal = {
			t = 0,
			hoveredIndex = 0,
			unit = unit,
			options = options,
			stage = GAME_AWAKENING.stage(unit) + 1,
			hoverProg = {},
			resumeAbsorb = battlefield.absorbMode == true
		}
		battlefield.absorbMode = false

		if _G.__slotSaveAwakeningChoices then
			__slotSaveAwakeningChoices()
		end

		if battlefield.ui then
			battlefield.ui._awakeningInfo = nil

			local tt = battlefield.ui.tooltip

			if tt and tt.update then
				tt:update(0, tt.mouseX or -9999, tt.mouseY or -9999, battlefield)
			end
		end

		return true
	end
}

local ROMAN = {
	"I",
	"II",
	"III",
	"IV",
	"V"
}

-- 觉醒卡牌区布局: 返回区域、首卡位置、卡尺寸、间距与基准点
local function cardLayout(ui, battlefield)
	local vw = ui.virtual and ui.virtual.W or love.graphics.getWidth()
	local vh = ui.virtual and ui.virtual.H or love.graphics.getHeight()
	local area = battlefield.area or {
		y = 0,
		x = 0,
		w = vw,
		h = vh
	}
	local scale = ui.scale or 1
	local pad = math.floor(12 * scale)
	local x0 = area.x + pad
	local y0 = area.y + pad + math.floor(28 * scale)
	local availW = area.w - pad * 2
	local availH = area.h - pad * 2 - math.floor(28 * scale)
	local cardW = math.floor(math.min(180, availW * 0.28))
	local cardH = math.floor(math.min(320, availH * 0.8))
	local gap = math.floor(cardW * (ui.classCard and ui.classCard.gapMul or 0.2))
	local count = math.max(1, math.min(3, #(battlefield.awakeningModal.options or {})))

	return area, x0 + math.floor((availW - (cardW * count + gap * (count - 1))) / 2), y0 + math.floor((availH - cardH) / 2), cardW, cardH, gap, x0, y0, availW, availH
end

-- 播放战场音效(按 UI 音量与资源增益缩放)
local function playBattleSound(battlefield, name, volMul)
	local snd = battlefield.assets and battlefield.assets.audio and battlefield.assets.audio[name]

	if not snd then
		return
	end

	local vol = battlefield.ui and battlefield.ui.menuSettings and battlefield.ui.menuSettings.sfxVolume or 1
	local gain = battlefield.assets.audioBaseGain and battlefield.assets.audioBaseGain[name] or 1

	if snd.isPlaying and snd:isPlaying() then
		snd:stop()
	end

	if snd.setLooping then
		snd:setLooping(false)
	end

	if snd.setVolume then
		snd:setVolume(vol * gain * (volMul or 1))
	end

	if snd.setPitch then
		snd:setPitch(1)
	end

	if snd.play then
		snd:play()
	end
end

-- 关掉战斗侧边窗(渲染层提供时)
local function closeBattleSideWindows(ui)
	local render2 = require("src.ui.render2")

	if render2.closeBattleSideWindows then
		render2.closeBattleSideWindows(ui, false)
	end
end

-- 第 index 张卡的当前绘制位置与入场缓动值
local function cardPos(modal, appear, firstX, cardW, gap, firstY, hover, i)
	local ease = 1 - (1 - math.max(0, math.min(1, (modal.t - (i - 1) * (appear.delay or 0)) / math.max(0.001, appear.dur or 0.4))))^3
	local x = firstX + (i - 1) * (cardW + gap)
	local y = firstY + math.floor((appear.offsetPx or 24) * (1 - ease) + 0.5) - math.floor((hover.liftPx or 6) * (modal.hoverProg[i] or 0) + 0.5)

	return x, y, ease
end

function awakening.update(ui, battlefield, dt)
	if not battlefield then
		return
	end

	GAME_AWAKENING.bindRun(battlefield)
	require("src.ui.effects").awakening_burst.update(dt)

	local modal = battlefield.awakeningModal

	if not modal then
		if battlefield.mode == "battle" or battlefield.gameOver or battlefield.classSelect or battlefield.imprintModal and battlefield.imprintModal.active or ui and (ui._shopMode or ui._stoneMode or ui.pauseOverlayState and ui.pauseOverlayState.active) or GAME_AWAKENING.busy() then
			return
		end

		if not (ui and ui._coreSelect and ui._coreSelect.active) and abyssDoors.open(ui, battlefield) then
			closeBattleSideWindows(ui)

			return
		end

		for _, unit in ipairs(battlefield.rosterUnits or {}) do
			if GAME_AWAKENING.available(battlefield, unit) then
				awakening.open(battlefield, unit)
				closeBattleSideWindows(ui)

				break
			end
		end

		return
	end

	dt = math.max(0, math.min(0.1, tonumber(dt) or 0))
	modal.t = (modal.t or 0) + dt

	if modal.doors then
		return abyssDoors.update(ui, battlefield, modal, dt)
	end

	if modal.press then
		modal.press.t = modal.press.t + dt

		if modal.press.dur <= modal.press.t then
			modal.press = nil
		end
	end

	if modal.resolving then
		local res = modal.resolving

		res.t = res.t + dt
		modal.hoveredIndex = 0

		for i = 1, #modal.options do
			modal.hoverProg[i] = math.max(0, (modal.hoverProg[i] or 0) - 10 * dt)
		end

		if res.t >= res.dur then
			if GAME_AWAKENING.choose(modal.unit, modal.options[res.chosenIndex]) then
				GAME_AWAKENING.start(modal.unit, GAME_AWAKENING.stage(modal.unit))
				playBattleSound(battlefield, "awakenStar")

				if _G.__slotSaveAwakeningChoices then
					__slotSaveAwakeningChoices()
				end
			end

			battlefield.awakeningModal = nil

			if modal.resumeAbsorb and battlefield.mode ~= "battle" and not battlefield.gameOver and not battlefield.classSelect and (not battlefield.imprintModal or not battlefield.imprintModal.active) then
				battlefield.absorbMode = true
			end
		end

		return
	end

	local _, firstX, firstY, cardW, cardH, gap = cardLayout(ui, battlefield)
	local mx = ui.tooltip and ui.tooltip.mouseX or -1000
	local my = ui.tooltip and ui.tooltip.mouseY or -1000
	local appear = ui.classCard and ui.classCard.appear or {
		offsetPx = 24,
		delay = 0.4,
		dur = 0.4
	}
	local hover = ui.classCard and ui.classCard.hover or {}
	local hovered0 = modal.hoveredIndex or 0
	local hovered = 0

	if hovered0 >= 1 and hovered0 <= #modal.options then
		local x, y, ease = cardPos(modal, appear, firstX, cardW, gap, firstY, hover, hovered0)
		local expand = hover.leaveExpandPx or 2

		if ease > 0.05 and mx >= x - expand and mx <= x + cardW + expand and my >= y - expand and my <= y + cardH + expand then
			hovered = hovered0
		end
	end

	if hovered == 0 then
		for i = 1, #modal.options do
			local x, y, ease = cardPos(modal, appear, firstX, cardW, gap, firstY, hover, i)
			local inset = hover.insetEnterPx or 6

			if ease > 0.05 and mx >= x + inset and mx <= x + cardW - inset and my >= y + inset and my <= y + cardH - inset then
				hovered = i

				break
			end
		end
	end

	modal.hoveredIndex = hovered

	for i = 1, #modal.options do
		local p = modal.hoverProg[i] or 0

		modal.hoverProg[i] = hovered == i and math.min(1, p + 12 * dt) or math.max(0, p - 10 * dt)
	end
end

-- 罗马数字小字形: 由 "XXX"/".X." 行模式拼出
local function runePattern(w, h, gap)
	local rows = {}

	for r = 1, h do
		local cells = {}

		for c = 1, w do
			cells[c] = (r == 1 or r == h) and "XXX" or ".X."
		end

		rows[r] = table.concat(cells, ("."):rep(gap))
	end

	return rows
end

local numerals = {
	stone = {},
	tip = {}
}

for i = 1, 5 do
	numerals.stone[i] = runePattern(i, 5, 3)
	numerals.tip[i] = runePattern(i, 8, 2)
end

awakening.numerals = numerals

-- 按字形行模式画像素数字(先描边后填心)
local function drawGlyph(rows, x, y, color, outlineColor)
	local g = love.graphics

	if outlineColor then
		g.setColor(outlineColor)

		for r, row in ipairs(rows) do
			for c = 1, #row do
				if row:byte(c) == 88 then
					g.rectangle("fill", x + c - 2, y + r - 1, 3, 1)
					g.rectangle("fill", x + c - 1, y + r - 2, 1, 3)
				end
			end
		end
	end

	g.setColor(color)

	for r, row in ipairs(rows) do
		for c = 1, #row do
			if row:byte(c) == 88 then
				g.rectangle("fill", x + c - 1, y + r - 1, 1, 1)
			end
		end
	end
end

function awakening.drawRunes(ui, unit, rect, baseX, baseY, mx, my, dt, battlefield)
	if ui then
		ui._awakeningInfo = nil
		ui._awakeningPanelRect = nil
	end

	local upgrade = require("src.ui.upgrade")

	if (not battlefield or not battlefield.sandboxMode) and upgrade.getAwakeningUnlocked and not upgrade.getAwakeningUnlocked() then
		return
	end

	if not ui or not rect or not GAME_AWAKENING.identity(unit) then
		return
	end

	local g = love.graphics
	local capacity = GAME_AWAKENING.capacity(unit)
	local stage = GAME_AWAKENING.stage(unit)
	local available = GAME_AWAKENING.available(battlefield, unit)

	if capacity < 1 then
		return
	end

	local rightX = math.floor(rect.x + rect.w)
	local x2 = baseX + 35
	local rowStep = math.min(17, math.floor(54 / capacity))
	local stoneH = rowStep - 3

	if not ui._awakeningRunes or ui._awakeningRunes.unit ~= unit then
		ui._awakeningRunes = {
			unit = unit,
			off = {},
			motion = {}
		}
	end

	local runes = ui._awakeningRunes
	local pulse = 0.5 + 0.5 * math.sin((love.timer and love.timer.getTime() or 0) * 3.2)
	local result = {
		w = 0,
		x = rightX,
		y = baseY + 44,
		stones = {}
	}
	local stoneFx = require("src.ui.effects").awakening_stone
	local skillFrame = ui.imprintPanel and ui.imprintPanel.skillFrame

	g.push("all")
	g.setShader()

	for i = 1, capacity do
		local y = baseY + 44 + (i - 1) * rowStep
		local state = i <= stage and "awake" or i == stage + 1 and available and "ready" or "locked"
		local targetOff = state == "awake" and 0 or -stoneFx.inset
		local motion = runes.motion[i] or {
			vel = 0,
			off = targetOff
		}

		runes.motion[i] = motion

		local bounds = stoneFx.bounds(rightX - 10, y, x2 - rightX + 8, stoneH, targetOff, rightX)

		bounds.index = i
		bounds.unit = unit

		local hovered = stoneFx.hit(bounds, mx, my)

		if hovered then
			targetOff = targetOff - (skillFrame and skillFrame.hoverShiftLeftPx or stoneFx.hoverDepth)
		end

		local newOff = stoneFx.advance(motion, targetOff, dt, skillFrame)

		runes.off[i] = newOff

		local shownOff = stoneFx.displayOffset(newOff, skillFrame)
		local bounds2 = stoneFx.bounds(rightX - 10, y, x2 - rightX + 8, stoneH, shownOff, rightX)
		local glyph = numerals.stone[i] or numerals.stone[#numerals.stone]

		stoneFx.draw(i, rightX - 10, y, x2 - rightX + 8, stoneH, shownOff, state, hovered, pulse, glyph, drawGlyph, bounds2)
		g.setColor(0, 0, 0, 0.4745098039215686)
		g.rectangle("fill", baseX + 1, y, 5, stoneH)

		if hovered then
			ui._awakeningInfo = {
				unit = unit,
				index = i,
				state = state,
				x = x2 + 5,
				y = y - 3
			}
		end

		if state == "ready" then
			ui._awakeningPanelRect = bounds
		end

		result.stones[i] = bounds
		result.w = math.max(result.w, bounds.x + bounds.w - rightX)
		result.h = y + stoneH - result.y
	end

	g.pop()

	result.drawnAt = (love.timer and love.timer.getTime and love.timer.getTime()) or 0

	return result
end

function awakening.hitRunes(layout, x, y)
	local stoneFx = require("src.ui.effects").awakening_stone

	for _, stone in ipairs(layout and layout.stones or {}) do
		if stoneFx.hit(stone, x, y) then
			return true
		end
	end

	return false
end

function awakening.draw(ui, battlefield)
	if not ui or not battlefield then
		return
	end

	local g = love.graphics

	g.push("all")
	g.setShader()
	g.setScissor()

	if ui.font then
		g.setFont(ui.font)
	end

	local vw = ui.virtual and ui.virtual.W or g.getWidth()
	local vh = ui.virtual and ui.virtual.H or g.getHeight()
	local modal = battlefield.awakeningModal

	if modal and modal.doors then
		g.pop()

		return
	end

	if modal then
		awakening.card = awakening.card or g.newImage("src/sprites/background/button/awakeningcard.png")
		awakening.card:setFilter("nearest", "nearest")

		local area, firstX, firstY, cardW, cardH, gap = cardLayout(ui, battlefield)
		local classCard = ui.classCard or {}
		local appear = classCard.appear or {
			offsetPx = 24,
			delay = 0.4,
			dur = 0.4
		}
		local res = modal.resolving
		local mask = classCard.overlayMask or {}
		local holeW = math.max(0, math.min(area.w, math.floor(area.w * (mask.holeFracW or 0.14) + 0.5) + (mask.padPx or 0)))
		local holeH = math.max(0, math.min(area.h, math.floor(area.h * (mask.holeFracH or 0.18) + 0.5) + (mask.padPx or 0)))

		g.setColor(0, 0, 0, 0.65)
		g.rectangle("fill", area.x + holeW, area.y, area.w - holeW, holeH)
		g.rectangle("fill", area.x, area.y + holeH, area.w, area.h - holeH)

		modal.rects = {}

		local cardFont = ui.fontAwakeningCard or ui.fontGameOver or ui.font or g.getFont()
		local itemLayout = (ui.itemShop or {}).itemLayout or {}
		local nameFont = itemLayout.nameFont or cardFont
		local effectFont = itemLayout.effectFont or cardFont

		g.setFont(cardFont)

		for idx, optId in ipairs(modal.options) do
			local catalog = GAME_AWAKENING.catalog(modal.unit)
			local entry = catalog.candidates[optId]
			local name, text, limit = awakening.content(ui, catalog, entry, modal.stage)

			modal.rects[idx] = {
				x = firstX + (idx - 1) * (cardW + gap),
				y = firstY,
				w = cardW,
				h = cardH,
				id = optId
			}

			local ease = 1 - (1 - math.max(0, math.min(1, ((modal.t or 0) - (idx - 1) * (appear.delay or 0)) / math.max(0.001, appear.dur or 0.4))))^3
			local cardY = firstY + math.floor((appear.offsetPx or 24) * (1 - ease) + 0.5)
			local alpha = ease

			if res then
				alpha = idx == res.chosenIndex and 1 or math.max(0, 1 - res.t / res.dur)
			end

			cardY = cardY - math.floor((classCard.hover and classCard.hover.liftPx or 6) * (modal.hoverProg[idx] or 0) + 0.5)

			local press = modal.press
			local cardX = math.floor(firstX + (idx - 1) * (cardW + gap) + 0.5)

			cardY = math.floor(cardY + 0.5)

			local scale = 1.8
			local cardWpx = awakening.card:getWidth() * scale
			local cardHpx = awakening.card:getHeight() * scale
			local drawX = cardX + math.floor((cardW - cardWpx) / 2 + 0.5)
			local drawY = cardY + math.floor((cardH - cardHpx) / 2 + 0.5)

			g.push()

			local shader = nil

			if (modal.hoveredIndex == idx and not res) or (res and res.chosenIndex == idx) then
				shader = require("src.ui.render").getImageOutlineShader()
			end

			if shader then
				shader:send("texelStep", {
					1 / cardWpx,
					1 / cardHpx
				})
				shader:send("outlineColor", {
					0.93,
					0.9,
					0.95,
					alpha
				})
				shader:send("threshold", 0.01)
				shader:send("radiusPx", 2)
				g.setShader(shader)
				g.setColor(1, 1, 1, alpha)
				g.draw(awakening.card, drawX, drawY, 0, scale, scale)
				g.setShader()
			end

			local pressed = press and press.index == idx and press.t < press.dur

			g.setColor(pressed and 0.84 or 1, pressed and 0.84 or 1, pressed and 0.84 or 1, alpha)
			g.draw(awakening.card, drawX, drawY, 0, scale, scale)

			local titleColor = awakening.titleColor(entry)
			local effectColor = itemLayout.effectColor or {
				0.82,
				0.84,
				0.86,
				1
			}
			local numberColor = ((ui.infoOverlay or {}).text or {}).numberColor or {
				1,
				0.839,
				0.353,
				1
			}
			local textX = drawX + 14
			local textW = cardWpx - 28

			g.setFont(nameFont)
			g.setColor(titleColor[1], titleColor[2], titleColor[3], alpha * (titleColor[4] or 1))

			modal.titleScroll = modal.titleScroll or {}
			modal.titleScroll[idx] = require("src.ui.widgets").scrolling_text.drawHorizontal(modal.titleScroll[idx], optId .. ":" .. modal.stage .. ":" .. awakening.language(ui), name, textX, drawY + 44, textW, 13, {
				font = nameFont,
				now = math.max(0, (modal.t or 0) - (idx - 1) * (appear.delay or 0) - (appear.dur or 0.4))
			})

			g.setFont(effectFont)

			if limit ~= "" then
				text = text .. "\n" .. limit
			end

			if not _G.__slotWrapRichTextWithStatIcons then
				require("src.ui.render")
			end

			modal.descriptionScroll = modal.descriptionScroll or {}

			local descH = math.floor(85 * scale) - 4 - 66

			modal.descriptionScroll[idx] = require("src.ui.widgets").scrolling_text.draw(modal.descriptionScroll[idx], optId .. ":" .. modal.stage .. ":" .. awakening.language(ui), text, textX, drawY + 66, textW, descH, {
				scale = 1,
				font = effectFont,
				lineGapPx = itemLayout.descLineGapPx or 5,
				bodyColor = {
					effectColor[1],
					effectColor[2],
					effectColor[3],
					alpha * (effectColor[4] or 1)
				},
				numberColor = {
					numberColor[1],
					numberColor[2],
					numberColor[3],
					alpha * (numberColor[4] or 1)
				},
				assets = battlefield.assets,
				wrap = __slotWrapRichTextWithStatIcons,
				draw = __slotDrawRichTextWithStatIcons,
				now = modal.t or 0
			})

			g.pop()
		end

		local titleImg = battlefield.assets and battlefield.assets.ui and battlefield.assets.ui.classTitle

		if titleImg then
			local bounds = battlefield.assets.ui.classTitleBounds

			g.setColor(1, 1, 1, 1)

			if bounds and battlefield.assets.ui.classTitleQuad then
				local plaque = require("src.ui.widgets").title_plaque
				local fitScale = plaque.fit(awakening.text(ui, "awakening_select_title_fmt", ROMAN[modal.stage]), ui.fontTitle or g.getFont(), awakening.language(ui))

				plaque.draw(titleImg, battlefield.assets.ui.classTitleQuad, bounds, vw / bounds.iw, vh / bounds.ih, fitScale)
			else
				g.draw(titleImg, 0, 0, 0, vw / titleImg:getWidth(), vh / titleImg:getHeight())
			end
		end

		local titleFont = ui.fontTitle or g.getFont()

		g.setFont(titleFont)

		local title = awakening.text(ui, "awakening_select_title_fmt", ROMAN[modal.stage])
		local bounds = battlefield.assets and battlefield.assets.ui and battlefield.assets.ui.classTitleBounds
		local tx, ty, tw, th

		if not bounds then
			tx = firstX
			ty = math.max(0, firstY - 33)
			tw = cardW * #modal.options + gap * (#modal.options - 1)
			th = 24
		else
			tx = bounds.x * vw / bounds.iw
			ty = bounds.y * vh / bounds.ih
			tw = bounds.w * vw / bounds.iw
			th = bounds.h * vh / bounds.ih
		end

		local textCfg = ui.classTitleText or {}
		local inset = textCfg.insetPx or 0

		tx = tx + inset
		ty = ty + inset
		tw = tw - inset * 2
		th = th - inset * 2

		local maxPad = math.max(0, textCfg.maxWidthPadPx or 0)
		local titleScale = 1

		if textCfg.scaleOverride and textCfg.scaleOverride > 0 then
			titleScale = textCfg.scaleOverride
		else
			local _, fitFont, fitScale = require("src.ui.widgets").title_plaque.fit(title, titleFont, awakening.language(ui))

			if fitFont ~= titleFont then
				titleScale = fitScale
				titleFont = fitFont
				g.setFont(titleFont)
			end
		end

		local px = tx + (tw - titleFont:getWidth(title) * titleScale) / 2

		if textCfg.align == "left" then
			px = tx + maxPad / 2
		elseif textCfg.align == "right" then
			px = tx + tw - maxPad / 2 - titleFont:getWidth(title) * titleScale
		end

		px = math.floor(px + (textCfg.offsetX or 0) + 0.5)

		local py = math.floor(ty + (th - titleFont:getHeight() * titleScale) / 2 + (textCfg.offsetY or 0) + (textCfg.baselineShiftPx or 0) + 0.5)
		local outline = textCfg.outline or {}
		local thickness = math.max(1, outline.thicknessPx or 1)

		g.setColor(unpack(outline.color or {
			0,
			0,
			0,
			1
		}))
		g.print(title, px - thickness, py, 0, titleScale, titleScale)
		g.print(title, px + thickness, py, 0, titleScale, titleScale)
		g.print(title, px, py - thickness, 0, titleScale, titleScale)
		g.print(title, px, py + thickness, 0, titleScale, titleScale)

		if outline.diagonal then
			g.print(title, px - thickness, py - thickness, 0, titleScale, titleScale)
			g.print(title, px + thickness, py + thickness, 0, titleScale, titleScale)
			g.print(title, px - thickness, py + thickness, 0, titleScale, titleScale)
			g.print(title, px + thickness, py - thickness, 0, titleScale, titleScale)
		end

		g.setColor(unpack(textCfg.color or {
			1,
			1,
			1,
			1
		}))
		g.print(title, px, py, 0, titleScale, titleScale)
	end

	if battlefield.sandboxMode and battlefield.mode ~= "battle" and not modal and not battlefield.classSelect then
		local prevFont = g.getFont()

		g.setFont(require("src.data.font_resolver").developerFont(prevFont))

		local labels = {
			require("src.data.language").getText("awakening_sandbox_units", "ko"),
			"Lv.30",
			"Lv.60",
			"Lv.100"
		}

		awakening.sandboxRects = {}

		local startX = math.max(12, vw - 12 - (#labels * 84 - 4))

		for i, label in ipairs(labels) do
			local rect = {
				w = 80,
				h = 22,
				x = startX + (i - 1) * 84,
				y = vh - 30
			}

			awakening.sandboxRects[i] = rect

			g.setColor(0.24, 0.18, 0.26, 0.96)
			g.rectangle("fill", rect.x, rect.y, rect.w, rect.h)
			g.setColor(1, 0.86, 0.56, 1)
			g.printf(label, rect.x, rect.y + 3, rect.w, "center")
		end

		g.setFont(prevFont)
	end

	g.pop()
end

-- 沙盒觉醒选择器是否处于可用状态
local function awakeningPickerActive(battlefield)
	return battlefield and battlefield.sandboxMode and battlefield._awakeningPicker and (battlefield.mode == "battle" or battlefield.awakeningModal or battlefield.classSelect or not battlefield.imprintModal)
end

function awakening.drawPicker(ui, battlefield)
	if not ui or not awakeningPickerActive(battlefield) then
		return
	end

	local g = love.graphics

	g.push("all")
	g.setShader()
	g.setScissor()

	local vw = ui.virtual and ui.virtual.W or g.getWidth()
	local vh = ui.virtual and ui.virtual.H or g.getHeight()

	g.setFont(require("src.data.font_resolver").developerFont(ui.font or g.getFont()))

	battlefield._awakeningPickerRects = {}

	local ids = {}

	for id in pairs(GAME_AWAKENING.data.units) do
		ids[#ids + 1] = id
	end

	table.sort(ids)

	local panelW = math.min(vw - 24, 720)
	local cols = #ids > 42 and 8 or 6
	local colW = panelW / cols
	local rows = math.max(1, math.ceil(#ids / cols))
	local rowH = math.min(27, math.floor((vh - 30 - 4 - 40) / rows))
	local panelH = rows * rowH + 4
	local panelY = vh - 30 - 4 - panelH

	battlefield._awakeningPickerPanel = {
		x = 12,
		y = panelY,
		w = panelW,
		h = panelH
	}

	g.setColor(0.125, 0.09, 0.153, 0.98)
	g.rectangle("fill", 12, panelY, panelW, panelH)

	for i, id in ipairs(ids) do
		local rect = {
			x = 12 + (i - 1) % cols * colW,
			y = panelY + 2 + math.floor((i - 1) / cols) * rowH,
			w = colW - 2,
			h = rowH - 2,
			id = id
		}

		battlefield._awakeningPickerRects[i] = rect

		g.setColor(0.82, 0.73, 0.9, 1)
		g.printf(require("src.data.language").translateUnitName(GAME_AWAKENING.data.units[id].name, "ko"), rect.x, rect.y + 4, rect.w, "center")
	end

	g.pop()
end

function awakening.pickerClick(ui, battlefield, x, y, button)
	if button ~= 1 or not awakeningPickerActive(battlefield) then
		return false
	end

	local first = awakening.sandboxRects and awakening.sandboxRects[1]

	if first and pointInRect(first, x, y) then
		battlefield._awakeningPicker = false

		return true
	end

	for _, rect in ipairs(battlefield._awakeningPickerRects or {}) do
		if pointInRect(rect, x, y) then
			GAME_AWAKENING.sandboxSpawn(battlefield, rect.id)

			return true
		end
	end

	return battlefield._awakeningPickerPanel ~= nil and pointInRect(battlefield._awakeningPickerPanel, x, y)
end

local INFO_INK = {
	fill = { 0, 0, 0, 1 },
	title = { 1, 0.9, 0.5, 1 },
	text = { 0.9, 0.9, 0.9, 1 },
	label = { 0.55, 0.55, 0.55, 1 },
	number = { 0.6, 1, 0.6, 1 },
	divider = { 0.35, 0.35, 0.35, 0.8 },
	next = { 0.35, 0.85, 1, 1 },
	dim = { 0.72, 0.72, 0.72, 1 }
}

local function drawPanelBg(x, y, w, h)
	local g = love.graphics

	g.setColor(INFO_INK.fill)
	g.rectangle("fill", x + 2, y, w - 4, 1)
	g.rectangle("fill", x + 1, y + 1, w - 2, 1)
	g.rectangle("fill", x, y + 2, w, h - 4)
	g.rectangle("fill", x + 1, y + h - 2, w - 2, 1)
	g.rectangle("fill", x + 2, y + h - 1, w - 4, 1)
end

local function segmentsWidth(font, segments)
	local total = 0

	for _, seg in ipairs(segments) do
		if seg.numeral then
			total = total + #numerals.tip[seg.numeral][1] + 2
		else
			total = total + font:getWidth(seg[1])
		end
	end

	return total
end

local function drawSegments(font, segments, x, y, alphaMul)
	local fontH = font:getHeight()

	for _, seg in ipairs(segments) do
		local color = { seg[2][1], seg[2][2], seg[2][3], (seg[2][4] or 1) * (alphaMul or 1) }

		if not seg.numeral then
			love.graphics.setColor(color)
			love.graphics.print(seg[1], x, y)
			x = x + font:getWidth(seg[1])
		else
			local glyph = numerals.tip[seg.numeral]

			drawGlyph(glyph, x + 1, y + fontH - 6, color)
			x = x + #glyph[1] + 2
		end
	end
end

local function infoContent(battlefield, unit, index, state, ui)
	if state == "awake" then
		local selectedId = unit.awakening and unit.awakening.selected and unit.awakening.selected[index]
		local entry = selectedId and GAME_AWAKENING.catalog(unit).candidates[selectedId]
		local level = GAME_AWAKENING.level(unit, selectedId)
		local stageEntry = entry and entry.stages[level]

		if not stageEntry then
			return nil
		end

		local name, text, limit = awakening.content(ui, GAME_AWAKENING.catalog(unit), entry, level)
		local titleColor = awakening.titleColor(entry)

		return { { name .. " ", titleColor }, { numeral = level, [2] = titleColor } }, text, limit
	elseif state == "ready" then
		local controller = rawget(_G, "Controller")
		local padKey = controller and controller.isPad and controller.isPad() and "awakening_choose_hint_pad_fmt" or "awakening_choose_hint_fmt"
		local body

		if battlefield.mode == "battle" then
			body = awakening.text(ui, "awakening_after_battle")
		else
			body = awakening.text(ui, padKey, index)
		end

		local extra

		if GAME_AWAKENING.isV10(unit) then
			extra = {
				text = awakening.text(ui, "awakening_growth_prefix") .. ROMAN[index] .. awakening.text(ui, "awakening_growth_suffix")
			}
		else
			extra = {
				{ awakening.text(ui, "awakening_upgrade_prefix"), INFO_INK.label },
				{ numeral = index, [2] = INFO_INK.next },
				{ awakening.text(ui, "awakening_upgrade_suffix"), INFO_INK.label }
			}
		end

		return { { awakening.text(ui, "awakening_ready_title"), INFO_INK.title } }, body, "", extra
	end

	local milestone = GAME_AWAKENING.data.milestones[index]
	local rank = tonumber(unit.rank or unit.star) or 1
	local body = ""

	if milestone then
		if rank < milestone.rank then
			body = awakening.text(ui, "awakening_unlock_rank_fmt", milestone.level, milestone.rank)
		else
			body = awakening.text(ui, "awakening_unlock_level_fmt", milestone.level)
		end
	end

	return { { awakening.text(ui, "awakening_locked_title_fmt", index), INFO_INK.dim } }, body, ""
end

function awakening.drawInfo(ui, battlefield, tooltipArg)
	local info = ui and ui._awakeningInfo

	if not battlefield or not info or not info.unit or not info.index then
		return
	end

	if ui.pauseOverlayState and (ui.pauseOverlayState.active or ui.pauseOverlayState.settingsMode) then
		return
	end

	local titleSegs, bodyText, limitText, extra = infoContent(battlefield, info.unit, info.index, info.state, ui)

	if not titleSegs then
		return
	end

	ui._awakeningTipAnim = ui._awakeningTipAnim or {}

	local key = tostring(info.unit) .. "|" .. info.index .. "|" .. info.state .. "|" .. GAME_AWAKENING.stage(info.unit)
	local now = (love.timer and love.timer.getTime and love.timer.getTime()) or os.clock()
	local appear, appearYOff = require("src.ui.effects").awakening_stone.tooltipAppearance(ui._awakeningTipAnim, key, now)

	local function fadeColor(color)
		return { color[1], color[2], color[3], (color[4] or 1) * appear }
	end

	local g = love.graphics
	local vw = ui.virtual and ui.virtual.W or g.getWidth()
	local vh = ui.virtual and ui.virtual.H or g.getHeight()

	g.push("all")
	g.setShader()
	g.setScissor()

	local font = ui.font or g.getFont()

	g.setFont(font)

	local fontH = font:getHeight()
	local padX = 5
	local lineGap = 5
	local tailNumeral = titleSegs[2] and titleSegs[2].numeral
	local tailW = tailNumeral and font:getWidth(" ") + #numerals.tip[tailNumeral][1] + 2 or 0
	local titleLines, titleW = require("src.ui.widgets").text_fit.titleLines(tostring(titleSegs[1][1]):gsub("%s+$", ""), 160 - padX * 2, function(s)
		return font:getWidth(s)
	end, { tailW = tailW, lang = awakening.language(ui) })
	local contentW = math.max(titleW, extra and (extra.text and font:getWidth(extra.text) or segmentsWidth(font, extra)) or 0)

	for line in (bodyText .. "\n"):gmatch("(.-)\n") do
		contentW = math.max(contentW, font:getWidth(line))
	end

	local panelW = math.max(60, math.min(160, contentW + padX * 2 + 2), titleW + padX * 2)
	local innerW = panelW - padX * 2
	local extraBlock, extraBlockH = nil, nil

	if extra and extra.text then
		extraBlock = require("src.ui.widgets").text_fit.fitBlock(extra.text, innerW, fontH * 4 + lineGap * 3, font, {
			allowSmall = false,
			lineH = fontH + lineGap,
			lang = awakening.language(ui)
		})
		extraBlockH = (#extraBlock.lines - 1) * extraBlock.lineH + fontH
	end

	local bodyOpts = {
		lineGapPx = lineGap,
		numberColor = fadeColor(info.state == "ready" and INFO_INK.text or INFO_INK.number)
	}
	local limitOpts = {
		lineGapPx = lineGap,
		numberColor = fadeColor(INFO_INK.label)
	}

	local function layout(x, y, draw)
		local curY = y + padX

		for i, line in ipairs(titleLines) do
			if draw then
				local wrapped = { { line, titleSegs[1][2] } }

				if i == #titleLines and tailNumeral then
					wrapped[1][1] = line .. " "
					wrapped[2] = titleSegs[2]
				end

				drawSegments(font, wrapped, x + padX, curY, appear)
			end

			curY = curY + fontH + lineGap
		end

		curY = curY + 1

		if draw then
			g.setColor(fadeColor(INFO_INK.divider))
			g.rectangle("fill", x + padX, curY, innerW, 1)
		end

		curY = curY + lineGap
		curY = curY + TOOLTIP_MODULE.drawInlineText(battlefield.assets, bodyText, x + padX, curY, innerW, 1, fadeColor(INFO_INK.text), not draw, bodyOpts)

		if limitText ~= "" then
			curY = curY + TOOLTIP_MODULE.drawInlineText(battlefield.assets, limitText, x + padX, curY, innerW, 1, fadeColor(INFO_INK.label), not draw, limitOpts)
		end

		if extra then
			curY = curY + 1

			if draw then
				g.setColor(fadeColor(INFO_INK.divider))
				g.rectangle("fill", x + padX, curY, innerW, 1)
			end

			curY = curY + lineGap

			if extraBlock then
				if draw then
					g.setColor(fadeColor(INFO_INK.label))
					require("src.ui.widgets").text_fit.drawBlock(extraBlock, x + padX, curY, innerW, extraBlockH)
				end

				curY = curY + extraBlockH + lineGap
			else
				if draw then
					drawSegments(font, extra, x + padX, curY, appear)
				end

				curY = curY + fontH + lineGap
			end
		end

		return curY - lineGap - y + appearYOff -- [?] final term: tooltipAppearance's y offset (reg11 local); could be a header constant instead -- differential test should discriminate
	end

	local panelH = layout(0, 0, false)
	local panelX = math.floor(math.max(4, math.min(vw - panelW - 4, info.x - 4)))
	local panelY = math.floor(math.max(4, math.min(vh - panelH - 4, info.y))) + appearYOff
	local tt = tooltipArg or ui.tooltip

	if tt and tt.drawSkillStyleBox then
		tt:drawSkillStyleBox(panelX, panelY, panelW, panelH)
	else
		drawPanelBg(panelX, panelY, panelW, panelH)
	end

	layout(panelX, panelY, true)
	g.pop()
end

function awakening.click(ui, battlefield, x, y, button)
	if not battlefield then
		return false
	end

	if ui and ui.pauseOverlayState and ui.pauseOverlayState.active then
		return false
	end

	local modal = battlefield.awakeningModal

	if modal and modal.doors then
		return abyssDoors.click(ui, battlefield, modal, x, y, button)
	end

	if modal then
		if modal.resolving then
			return true
		end

		if button == 1 then
			local _, firstX, firstY, cardW, cardH, gap = cardLayout(ui, battlefield)
			local classCardCfg = ui.classCard or {}
			local opened = require("src.ui.effects").class_card_exit.opensAt(classCardCfg.appear or { dur = 0.4, delay = 0.4 }, #modal.options) <= (modal.t or 0)

			for i = 1, #modal.options do
				local rect = {
					x = firstX + (i - 1) * (cardW + gap),
					y = firstY,
					w = cardW,
					h = cardH
				}

				if opened and pointInRect(rect, x, y) then
					local pressCfg = classCardCfg.press or {}

					modal.press = {
						t = 0,
						index = i,
						dur = pressCfg.dur or 0.12,
						scale = pressCfg.scale or 0.94
					}
					modal.resolving = {
						dur = 0.18,
						t = 0,
						chosenIndex = i
					}

					playBattleSound(battlefield, "buttonClick", 0.5)

					return true
				end
			end
		end

		return true
	end

	if battlefield.mode == "battle" or battlefield.classSelect or battlefield.imprintModal then
		return false
	end

	if button == 1 and require("src.ui.effects").awakening_stone.hit(ui._awakeningPanelRect, x, y) then
		return awakening.open(battlefield, ui._awakeningPanelRect.unit)
	end

	if awakening.pickerClick(ui, battlefield, x, y, button) then
		return true
	end

	if battlefield.sandboxMode and button == 1 then
		for i, rect in ipairs(awakening.sandboxRects or {}) do
			if pointInRect(rect, x, y) then
				if i == 1 then
					battlefield._awakeningPicker = not battlefield._awakeningPicker
				else
					GAME_AWAKENING.sandboxLevel(battlefield, ({ 30, 60, 100 })[i - 1])
				end

				return true
			end
		end
	end

	return false
end

end

-- blast_assist: 爆破机器瞄准辅助(可选符号/行、锁定与额外目标)
local function blastSets(board, options)
	local symbols = {}
	local rows = nil

	if options and options.row then
		rows = {}

		for _, r in ipairs(require("src.game.machines").blastableRows(board)) do
			rows[r] = true
		end
	else
		for _, s in ipairs(require("src.game.machines").blastableSymbols(board, options)) do
			symbols[s] = true
		end
	end

	return symbols, rows
end

local blastAssist

blastAssist = {
	isAiming = function(battlefield)
		return battlefield ~= nil and battlefield._blastAim ~= nil and battlefield._blastAim.active == true
	end,
	disarm = function(battlefield)
		if battlefield then
			battlefield._blastAim = nil
		end
	end,
	arm = function(battlefield, board, options)
		local symbols, rows = blastSets(board, options)

		battlefield._blastAim = {
			t = 0,
			active = true,
			eligible = symbols,
			eligibleRows = rows,
			rowMode = rows ~= nil,
			options = options
		}

		return next(rows or symbols) ~= nil
	end,
	lock = function(battlefield, board, sym, row, origin)
		if not (battlefield and battlefield._blastAim) then
			return false
		end

		local aim = battlefield._blastAim

		aim.locked = {
			sym = sym,
			row = row,
			origin = origin,
			cells = require("src.game.machines").planBlast(board, sym, function()
				return "W"
			end, { row = row }).targetCells
		}
		aim.hoverExtra = nil
		aim.stage = "extra"

		return true
	end,
	unlock = function(battlefield)
		if battlefield and battlefield._blastAim then
			local aim = battlefield._blastAim

			aim.hoverExtra = nil
			aim.stage = nil
			aim.locked = nil
		end
	end,
	extraEligible = function(aim, board, row, col)
		return aim ~= nil and aim.stage == "extra" and aim.locked ~= nil and require("src.game.machines").BLAST_SYMBOLS[board and board[row] and board[row][col]] == true and not aim.locked.cells[row .. ":" .. col]
	end,
	selectable = function(aim, row, col, sym)
		if aim.stage == "extra" then
			return require("src.game.machines").BLAST_SYMBOLS[sym] == true
		end

		if aim.rowMode then
			return aim.eligibleRows[row] == true and require("src.game.machines").BLAST_SYMBOLS[sym] == true
		end

		return aim.eligible[sym] == true
	end,
	marked = function(aim, row, col)
		if not aim then
			return false
		end

		if aim.stage == "extra" then
			return aim.locked ~= nil and aim.locked.cells[row .. ":" .. col] == true
		end

		return aim.rowMode == true and aim.targetCells ~= nil and aim.targetCells[row .. ":" .. col] == true
	end,
	cellAt = function(rect, mx, my, rows, cols)
		if not rect or not mx or not my then
			return nil
		end

		cols = cols or 3
		rows = rows or 3

		local dx = mx - rect.x
		local dy = my - rect.y

		if dx < 0 or dy < 0 or rect.w <= dx or rect.h <= dy then
			return nil
		end

		return math.floor(dy / (rect.h / rows)) + 1, math.floor(dx / (rect.w / cols)) + 1
	end,
	update = function(battlefield, dt, board, grid, area, mx, my, options) -- [?] 第3/4参数: 原始签名中 board 与 grid 分开传入(blastSets/planBlast 用 grid, 空检查两者)
		if not battlefield or not battlefield._blastAim or not battlefield._blastAim.active then
			return
		end

		if not board or not grid then
			battlefield._blastAim = nil

			return
		end

		local aim = battlefield._blastAim

		aim.t = (aim.t or 0) + (dt or 0)
		options = options or aim.options or {}
		aim.options = options
		aim.eligible, aim.eligibleRows = blastSets(grid, options)

		local row, col = blastAssist.cellAt(area, mx, my)

		if aim.stage == "extra" then
			aim.hoverExtra = row and blastAssist.extraEligible(aim, grid, row, col) and { row = row, col = col } or nil

			return
		end

		if aim.rowMode then
			aim.protectedCell = nil
			aim.hoverCol = col
			aim.hoverSym = nil
			aim.hoverRow = row and aim.eligibleRows and aim.eligibleRows[row] and row or nil
			aim.targetCells = nil

			if aim.hoverRow then
				aim.targetCells = require("src.game.machines").planBlast(grid, nil, function()
					return "W"
				end, { row = aim.hoverRow }).targetCells
			end

			return
		end

		local sym = row and grid[row] and grid[row][col] or nil

		aim.hoverSym = sym and aim.eligible[sym] and sym or nil
		aim.hoverCol = col
		aim.hoverRow = row
		aim.protectedCell = nil
		aim.targetCells = nil

		if aim.hoverSym then
			local opts = {}

			for k, v in pairs(options) do
				opts[k] = v
			end

			if options.protectiveGlass or options.protect then
				opts.protect = { row = row, col = col }
			end

			local plan = require("src.game.machines").planBlast(grid, sym, function()
				return "W"
			end, opts)

			if plan.primaryRemoved <= 0 then
				aim.hoverSym = nil
			else
				aim.protectedCell = plan.protectedCell
				aim.targetCells = plan.targetCells
			end
		end
	end,
	padTargets = function(battlefield, board, area, emit)
		if not battlefield or not battlefield._blastAim or not battlefield._blastAim.active or not board or not area then
			return
		end

		local aim = battlefield._blastAim
		local cellW = area.w / 3
		local cellH = area.h / 3

		if aim.stage == "extra" then
			for row = 1, 3 do
				for col = 1, 3 do
					if require("src.game.machines").BLAST_SYMBOLS[board[row] and board[row][col]] then
						emit({
							id = "blastx" .. row .. col,
							x = math.floor(area.x + (col - 1) * cellW + 0.5),
							y = math.floor(area.y + (row - 1) * cellH + 0.5),
							w = math.floor(cellW),
							h = math.floor(cellH)
						})
					end
				end
			end

			return
		end

		if aim.rowMode then
			for row = 1, 3 do
				if aim.eligibleRows[row] then
					emit({
						id = "blastrow" .. row,
						x = math.floor(area.x + 0.5),
						y = math.floor(area.y + (row - 1) * cellH + 0.5),
						w = math.floor(area.w),
						h = math.floor(cellH)
					})
				end
			end

			return
		end

		for row = 1, 3 do
			for col = 1, 3 do
				if board[row] and board[row][col] and aim.eligible[board[row][col]] then
					emit({
						id = "blastcell" .. row .. col,
						x = math.floor(area.x + (col - 1) * cellW + 0.5),
						y = math.floor(area.y + (row - 1) * cellH + 0.5),
						w = math.floor(cellW),
						h = math.floor(cellH)
					})
				end
			end
		end
	end
}

-- sandbox_slot: 沙盒模式的作弊按钮(必胜小丑/石头选择器/稀有度选择器)
local sandboxSlot

sandboxSlot = {
	canQueueJokerWin = function(ui, battlefield, state)
		if not battlefield or not battlefield.sandboxMode or not state then
			return false
		end

		if not require("src.game.stone").canActivate(ui, battlefield, state) then
			return false
		end

		if state._witchTorchPending or state._copycapPending or state._coreOutcomePending or state._doubleLedgerCascade and state._doubleLedgerCascade.active or state._luckyNail and state._luckyNail.active or state.isNudging and state:isNudging() then
			return false
		end

		return true
	end,
	drawJokerWin = function(ui, battlefield, state, x, y, font)
		if not battlefield or not battlefield.sandboxMode or battlefield.mode == "battle" or not state then
			if state then
				state._sandboxJokerWinButton = nil
			end

			return
		end

		local textFit = require("src.ui.widgets").text_fit
		local label = require("src.data.language").getText("sandbox_joker_win", "ko")

		state._sandboxJokerWinButton = {
			x = x,
			y = y,
			w = font:getWidth(label) + 16,
			h = math.max(20, font:getHeight() + 8)
		}

		local btn = state._sandboxJokerWinButton
		local can = sandboxSlot.canQueueJokerWin(ui, battlefield, state)
		local mx, my = love.mouse.getPosition()

		if type(rawget(_G, "toVirtual")) == "function" then
			mx, my = toVirtual(mx, my)
		end

		local hover = can and x <= mx and mx <= x + btn.w and y <= my and my <= y + btn.h
		local queued = state.sandboxNextJokerWin == true
		local g = love.graphics

		g.push("all")
		g.setFont(font)
		g.setColor(queued and 0.18 or 0.08, hover and 0.38 or 0.16, 0.22, 0.95)
		g.rectangle("fill", x, y, btn.w, btn.h, 2, 2)
		g.setColor(1, queued and 0.85 or 1, queued and 0.4 or 1, can and (hover and 1 or 0.8) or 0.35)
		g.rectangle("line", x, y, btn.w, btn.h, 2, 2)
		textFit.draw(textFit.fit(label, btn.w - 16, font, {
			lang = "ko",
			maxLines = 1,
			maxH = btn.h
		}), x + 8, y, btn.w - 16, btn.h, { align = "center" })

		if can and Controller and Controller.mark then
			Controller.mark("hud", "sandbox_joker_win", x, y, btn.w, btn.h)
		end

		g.pop()
	end,
	drawStone = function(ui, battlefield, state, app, x, y, font)
		if not battlefield or not battlefield.sandboxMode or battlefield.mode == "battle" or not state then
			if state then
				state._sandboxStonePicker = nil
			end

			return
		end

		local stone = require("src.game.stone")
		local lang = require("src.data.language")
		local textFit = require("src.ui.widgets").text_fit
		local all = stone.getAll()
		local current = stone.get(state.sandboxStoneKey) or all[1]

		state.sandboxStoneKey = current.key

		local can = stone.canActivate(ui, battlefield, state)
		local rowH = math.max(20, font:getHeight() + 8)
		local gap = 4
		local btnW = 18
		local nameW = 0

		for _, def in ipairs(all) do
			nameW = math.max(nameW, font:getWidth("[" .. def.grade .. "] " .. lang.getStoneName(def.key, def.name, "ko")))
		end

		local labelText = lang.getText("sandbox_stone_label", "ko")
		local activateText = lang.getText("sandbox_stone_activate", "ko")
		local nameX = x + font:getWidth(labelText) + 8
		local nameBoxX = nameX + btnW + gap
		local nameBoxW = nameW + 32
		local nextX = nameX + btnW + gap + nameW + 32 + gap

		state._sandboxStonePicker = {
			prev = { x = nameX, y = y, w = btnW, h = rowH },
			next = { x = nextX, y = y, w = btnW, h = rowH },
			activate = { x = nextX + btnW + gap, y = y, w = font:getWidth(activateText) + 16, h = rowH }
		}

		local picker = state._sandboxStonePicker
		local g = love.graphics

		g.push("all")
		g.setFont(font)
		g.setColor(1, 1, 1, can and 0.9 or 0.4)
		textFit.draw(textFit.fit(labelText, nameX - x - 8, font, {
			lang = "ko",
			maxLines = 1,
			maxH = rowH
		}), x, y, nameX - x - 8, rowH)

		local mx, my = love.mouse.getPosition()

		if type(rawget(_G, "toVirtual")) == "function" then
			mx, my = toVirtual(mx, my)
		end

		for _, name in ipairs({ "prev", "next", "activate" }) do
			local rect = picker[name]
			local hover = can and rect.x <= mx and mx <= rect.x + rect.w and rect.y <= my and my <= rect.y + rect.h

			g.setColor(name == "activate" and 0.18 or 0.08, hover and 0.38 or 0.16, 0.22, 0.95)
			g.rectangle("fill", rect.x, rect.y, rect.w, rect.h, 2, 2)
			g.setColor(1, 1, 1, can and (hover and 1 or 0.8) or 0.35)
			g.rectangle("line", rect.x, rect.y, rect.w, rect.h, 2, 2)
			textFit.draw(textFit.fit(name == "activate" and activateText or name == "prev" and "<" or ">", rect.w - 8, font, {
				lang = "ko",
				maxLines = 1,
				maxH = rowH
			}), rect.x + 4, rect.y, rect.w - 8, rect.h, { align = "center" })

			if can and Controller and Controller.mark then
				Controller.mark("hud", "sandbox_stone_" .. name, rect.x, rect.y, rect.w, rect.h)
			end
		end

		g.setColor(0.04, 0.04, 0.06, 0.95)
		g.rectangle("fill", nameBoxX, y, nameBoxW, rowH, 2, 2)

		app.ui = app.ui or {}
		app.ui.stoneIcons = app.ui.stoneIcons or {}

		if app.ui.stoneIcons[current.key] == nil then
			local ok, img = pcall(g.newImage, current.icon)
			local icon = ok and img or false

			if icon then
				icon:setFilter("nearest", "nearest")
			end

			app.ui.stoneIcons[current.key] = icon
		end

		local icon = app.ui.stoneIcons[current.key]

		if icon then
			local scale = 1

			g.setColor(1, 1, 1, can and 1 or 0.4)
			g.draw(icon, nameBoxX + 4, y + math.floor((rowH - icon:getHeight() * scale) / 2), 0, scale, scale)
		end

		g.setColor(1, 0.9, 0.65, can and 1 or 0.4)
		textFit.draw(textFit.fit("[" .. current.grade .. "] " .. lang.getStoneName(current.key, current.name, "ko"), nameW, font, {
			lang = "ko",
			maxLines = 1,
			maxH = rowH
		}), nameBoxX + 24, y, nameW, rowH)
		g.pop()
	end,
	click = function(ui, battlefield, state, mx, my, button)
		if button ~= 1 or not battlefield or not battlefield.sandboxMode or not state or battlefield.mode == "battle" then
			return false
		end

		if battlefield.gameOver or battlefield.classSelect or battlefield.awakeningModal or battlefield.imprintModal and battlefield.imprintModal.active then
			return false
		end

		if ui and (ui.pauseOverlayState and ui.pauseOverlayState.active or ui._coreSelect and ui._coreSelect.active or ui._stoneActivated and ui._stoneActivated.active) then
			return false
		end

		local jokerBtn = state._sandboxJokerWinButton

		if jokerBtn and jokerBtn.x <= mx and mx <= jokerBtn.x + jokerBtn.w and jokerBtn.y <= my and my <= jokerBtn.y + jokerBtn.h then
			if sandboxSlot.canQueueJokerWin(ui, battlefield, state) then
				state.sandboxNextJokerWin = state.sandboxNextJokerWin ~= true or nil
				state.sandboxNextWinLines = state.sandboxNextJokerWin and 1 or nil

				if state.sandboxNextJokerWin then
					state.sandboxNextWinSymbol = nil
				end
			end

			return true
		end

		local picker = state._sandboxStonePicker

		if picker then
			local stone = require("src.game.stone")

			for _, name in ipairs({ "prev", "next", "activate" }) do
				local rect = picker[name]

				if rect.x <= mx and mx <= rect.x + rect.w and rect.y <= my and my <= rect.y + rect.h then
					if not stone.canActivate(ui, battlefield, state) then
						return true
					end

					if name ~= "activate" then
						local all = stone.getAll()
						local idx = 1

						for j, def in ipairs(all) do
							if def.key == state.sandboxStoneKey then
								idx = j
								break
							end
						end

						state.sandboxStoneKey = all[(idx - 1 + (name == "prev" and -1 or 1)) % #all + 1].key
					else
						stone.activateSandbox(state.sandboxStoneKey, ui, battlefield, state)
					end

					return true
				end
			end
		end

		local rarity = state._sandboxRarityPicker

		if not rarity or my < rarity.y or my > rarity.y + rarity.h then
			return false
		end

		if rarity.randX <= mx and mx <= rarity.randX + rarity.randW then
			state.sandboxNextWinGrade = nil

			return true
		end

		if mx < rarity.x or mx > rarity.x + rarity.w then
			return false
		end

		local idx = math.floor((mx - rarity.x) / (rarity.btnW + rarity.gap)) + 1
		local item = rarity.items[idx]

		if item and mx <= rarity.x + (idx - 1) * (rarity.btnW + rarity.gap) + rarity.btnW then
			state.sandboxNextWinGrade = item.key

			return true
		end

		return false
	end
}

-- stove_notice: 屏幕顶部居中的通知横幅队列(全局 StoveNoticeBlock)
local stoveQueue = {}
local stoveCurrent = nil

local stoveNotice

local function stoveAdvance(now)
	stoveCurrent = table.remove(stoveQueue, 1)

	if not stoveCurrent then
		_G.__slotStoveNotice = nil

		return
	end

	stoveCurrent.ends = now + math.max(stoveNotice.MIN_SECONDS, tonumber(stoveCurrent.seconds) or 0)
	stoveCurrent.at = now
	stoveCurrent.quits = stoveCurrent.kind == 2 and (tonumber(stoveCurrent.value) or 1) <= 0
end

stoveNotice = {
	WIDTH = 340,
	TOP = 8,
	PAD_X = 10,
	PAD_Y = 7,
	LINE = 12,
	FADE = 0.3,
	MIN_SECONDS = 10,
	show = function(notice)
		stoveQueue[#stoveQueue + 1] = notice
		_G.__slotStoveNotice = true
	end,
	_reset = function()
		stoveCurrent = nil
		stoveQueue = {}
		_G.__slotStoveNotice = nil
	end,
	draw = function()
		local g = love.graphics
		local now = love.timer.getTime()

		if not stoveCurrent then
			stoveAdvance(now)
		end

		if not stoveCurrent then
			return
		end

		if stoveCurrent.ends <= now then
			stoveAdvance(now)

			if stoveCurrent and stoveCurrent.quits then -- [?] 原始顺序为 advance 后直接读 quits(队列空时可能为 nil 索引),此处加了保护
				love.event.quit()
			end

			if not stoveCurrent then
				return
			end
		end

		local alpha = math.min(1, (now - stoveCurrent.at) / stoveNotice.FADE, (stoveCurrent.ends - now) / stoveNotice.FADE)
		local font = require("src.ui.ranking").koreanFace() or g.getFont()
		local canvas = rawget(_G, "masterCanvas")
		local screenW = canvas and canvas:getWidth() or g.getWidth()
		local scale = math.max(1, math.floor(math.min(screenW / 640, (canvas and canvas:getHeight() or g.getHeight()) / 360)))
		local _, lines = font:getWrap(stoveCurrent.text or "", stoveNotice.WIDTH - stoveNotice.PAD_X * 2)
		local boxH = #lines * stoveNotice.LINE + stoveNotice.PAD_Y * 2 - 1
		local boxX = math.floor((screenW / scale - stoveNotice.WIDTH) / 2)
		local boxY = stoveNotice.TOP
		local ui = rawget(_G, "ui")

		g.push("all")
		g.origin()
		g.setShader()
		g.setScissor()
		g.scale(scale)

		if not ui or not ui.tooltip or not ui.tooltip.drawPixelRoundedRect then
			g.setColor(0, 0, 0, 0.95 * alpha)
			g.rectangle("fill", boxX, boxY, stoveNotice.WIDTH, boxH)
		else
			ui.tooltip:drawPixelRoundedRect(boxX, boxY, stoveNotice.WIDTH, boxH, { 0, 0, 0, 0.95 * alpha }, nil)
		end

		g.setFont(font)
		g.setColor(1, 1, 1, alpha)

		for i, line in ipairs(lines) do
			local text = line:gsub("%s+$", "")

			g.print(text, boxX + math.floor((stoveNotice.WIDTH - (font:getWidth(text) - 1)) / 2 + 0.5), boxY + stoveNotice.PAD_Y + (i - 1) * stoveNotice.LINE)
		end

		g.pop()
	end
}

StoveNoticeBlock = stoveNotice

local machineSelect

do
-- machine_select: 机器选择界面(卡片/石头商店/核心收藏)
local machineState = { active = false, entries = {} }
local MACHINE_DIR = "src/sprites/mainmenu/machineselect/"

local function machinesModule()
	return require("src.game.machines")
end

local function clampNum(v, lo, hi)
	if v < lo then
		return lo
	elseif hi < v then
		return hi
	end

	return v
end

local function lerpNum(a, b, t)
	return a + (b - a) * clampNum(t, 0, 1)
end

local function machineSmooth(t)
	t = clampNum(t, 0, 1)

	return t * t * (3 - 2 * t)
end

local function loadImage(path, wantData)
	if not love.graphics or not love.graphics.newImage then
		return nil
	end

	local ok, img = pcall(love.graphics.newImage, path)

	if not ok or not img then
		return nil
	end

	img:setFilter("nearest", "nearest")

	local data = nil

	if wantData and love.image then
		local ok2, data2 = pcall(love.image.newImageData, path)

		if ok2 then
			data = data2
		end
	end

	return img, data
end

local function machineArt(key, path)
	machineState._art = machineState._art or {}

	if machineState._art[key] == nil then
		machineState._art[key] = loadImage(path) or false
	end

	return machineState._art[key] or nil
end

local CARD_W = 98
local CARD_H = 82
local MACHINE_SCALE = 2
local GOLD = { 1, 0.812, 0.227, 1 }
local STONE_W = 52
local STONE_H = 75
local SLOT_GAP = 6
local GROUP_GAP = 22
local ROW_BOTTOM = 26
local STONE_CX = 26
local STONE_CY = 27
local NAME_FADE_OUT = 0.15
local NAME_FADE_IN = 0.6
local DENY_TIME = 0.3 -- [?] 石头 deny 时长(条目用 0.28)
local DENY_DUR = 0.28
local DENY_AMP = 2.5
local LOCK_ICON = "src/sprites/icons/stoneicon/000lock.png"
local LOCK_POS = {
	blast = { 24, 37 }
}

local function offerEntry(i)
	return machineState.offer and machineState.offer[i] or nil
end

local function stonePrice(entry)
	return entry and require("src.game.stone").standPrice(entry, machineState.difficulty, machineState.endless) or 0
end

local function isCarried(i)
	return machineState.carried ~= nil and offerEntry(i) == machineState.carried
end

local function isReservedSlot(i)
	return (machineState.stand or "open") ~= "open" and not isCarried(i) -- [?] 原始为 not uv(slot0): 另一候选是 not offerEntry(i)
end

local function reservedEntry()
	return offerEntry(machineState.reserved) -- [?] 原始在索引外多套了一层函数调用
end

local PICK_PAGER_H = 30

local function upgradeModule()
	local up = package.loaded["src.ui.upgrade"]

	return type(up) == "table" and up or nil
end

local function machineLayout(ui)
	ui = ui or machineState.ui

	local overlay = ui and ui.stageSelectOverlay and ui.stageSelectOverlay.difficultySelect or {}
	local scale = ui and ui.scale or 1
	local marginX = math.floor(math.min(64 * scale, 76.8) + 0.5)
	local marginY = math.floor(math.min(220 * scale, 144) + 0.5)
	local count = #machineState.entries
	local gapPx = math.floor((overlay.gapPx or 18) * scale + 0.5)
	local firstX = math.floor(marginX + (640 - marginX * 2 - (count * CARD_W + (count - 1) * gapPx)) * 0.5 + math.floor(marginX * scale + 0.5) + 0.5)
	local firstY = math.floor(marginY + (360 - marginY - math.floor(math.min(70 * scale, 50.400000000000006) + 0.5) - CARD_H) * 0.5 + math.floor(marginY * scale + 0.5) + 0.5)
	local result = { cards = {} }

	for i = 1, count do
		local id = machineState.entries[i].id
		local w, h = CARD_W / MACHINE_SCALE, CARD_H / MACHINE_SCALE
		local img = machineArt("card_" .. id, MACHINE_DIR .. "card_" .. id .. ".png")

		if img then
			w, h = img:getDimensions()
		end

		local dw, dh = w * MACHINE_SCALE, h * MACHINE_SCALE

		result.cards[i] = {
			x = firstX + (i - 1) * (CARD_W + gapPx) + math.floor((CARD_W - dw) * 0.5 + 0.5),
			y = firstY + CARD_H - dh + 2,
			w = dw,
			h = dh
		}
	end

	local rowY = 360 - ROW_BOTTOM - STONE_H
	local offerCount = #(machineState.offer or {})
	local favCount = #(machineState.favs or {})
	local favGroupW = favCount > 0 and favCount * STONE_W + (favCount - 1) * SLOT_GAP or 0
	local between = favCount > 0 and offerCount > 0 and GROUP_GAP or 0
	local slotsW = offerCount > 0 and offerCount * STONE_W + (offerCount - 1) * SLOT_GAP or 0
	local favBaseX = math.floor(320 - (favGroupW + between + slotsW) / 2 + 0.5)
	local slotsX = favBaseX + favGroupW + between

	result.between = between
	result.favs = {}

	for i = 1, favCount do
		result.favs[i] = {
			x = favBaseX + (i - 1) * (STONE_W + SLOT_GAP),
			y = rowY,
			w = STONE_W,
			h = STONE_H
		}
	end

	result.favGroup = favCount > 0 and {
		x = favBaseX,
		y = rowY,
		w = favGroupW,
		h = STONE_H
	} or nil
	result.stones = {
		x = slotsX,
		y = rowY,
		w = slotsW,
		h = STONE_H
	}
	result.slots = {}

	for i = 1, offerCount do
		result.slots[i] = {
			x = slotsX + (i - 1) * (STONE_W + SLOT_GAP),
			y = rowY,
			w = STONE_W,
			h = STONE_H
		}
	end

	return result
end

local function pointInRectM(rect, x, y)
	return rect and rect.x <= x and x < rect.x + rect.w and rect.y <= y and y < rect.y + rect.h
end

local function cardAt(layout, x, y)
	for i, card in ipairs(layout.cards) do
		if pointInRectM(card, x, y) then
			return i
		end
	end

	return nil
end

local function stoneReady(i)
	local entry = machineState.stones and machineState.stones[i]

	return entry ~= nil and 1 <= (entry.pop or 0)
end

local showsStones

local function slotAt(layout, x, y)
	if not showsStones() then
		return nil
	end

	for i, rect in ipairs(layout.slots or {}) do
		if stoneReady(i) and rect.x <= x and x < rect.x + rect.w and rect.y <= y and y < rect.y + rect.h then
			return i
		end
	end

	return nil
end

local function coreFavorites()
	local up = upgradeModule()

	return up and up.getCoreFavorites and up.getCoreFavorites() or {}
end

local function favDefAt(i)
	local favs = coreFavorites()

	return favs[i] and require("src.game.cores").getById(favs[i]) or nil
end

local function favIsOn(key)
	local up = upgradeModule()

	return not up or not up.isCoreFavoriteOn or up.isCoreFavoriteOn(key)
end

local function favIndexOf(key)
	for i, k in ipairs(coreFavorites()) do
		if k == key then
			return i
		end
	end

	return nil
end

local function favCandidates()
	if not machineState.cands then
		machineState.cands = require("src.game.cores").favoriteCandidates()
	end

	return machineState.cands
end

local function favReady(i)
	local entry = machineState.favs and machineState.favs[i]

	return entry ~= nil and 1 <= (entry.pop or 0)
end

local function favAt(layout, x, y)
	for i, rect in ipairs(layout.favs or {}) do
		if favReady(i) and pointInRectM(rect, x, y) then
			return i
		end
	end

	return nil
end

local function hostOriginite()
	return machineState.host and machineState.host.originite and machineState.host.originite() or 0
end

local PICK_GRID = {
	per = 12,
	gap = 4,
	air = 8,
	wSrc = 296,
	cell = 40
}

local function collectionModule()
	return require("src.ui.collection")
end

local function textInk(font, text)
	local _, minY, inkH = abyssDoors.blockInk(font, 1, { text }, font:getHeight())

	return minY, inkH
end

local function pickPages()
	local pages = {}
	local page = nil

	for _, cand in ipairs(favCandidates()) do
		if not page or PICK_GRID.per <= #page then
			page = {}
			pages[#pages + 1] = page
		end

		page[#page + 1] = cand
	end

	if #pages == 0 then
		pages[1] = {}
	end

	return pages
end

local function titleFont(ui)
	return ui and (ui.fontTitle or ui.font) or love.graphics.getFont()
end

local function tooltipFont(ui)
	return ui and ui.tooltip and ui.tooltip.font or ui and ui.font or love.graphics.getFont()
end

local function pickLayout(ui)
	if not machineState.pick then
		return nil
	end

	local grid = PICK_GRID
	local pages = pickPages()
	local pick = machineState.pick

	pick.page = math.max(1, math.min(#pages, pick.page or 1))

	local _, titleH = textInk(titleFont(ui), require("src.data.language").getText("corefav_title", _G.currentGameLang or "ko"))
	local air = grid.air
	local hSrc = 17 + (air + titleH + air + grid.cell + air + (#pages > 1 and PICK_PAGER_H + air or 0)) / 2
	local ix, iy, iw, ih = abyssDoors.inner(math.floor(320 - grid.wSrc * 2 / 2 + 0.5), math.floor(180 - hSrc * 2 / 2 + 0.5), grid.wSrc, hSrc)
	local result = {
		cells = {},
		page = pick.page,
		pages = #pages,
		panel = {
			x = ix - 13 * MACHINE_SCALE, -- [?] panel 框由 inner 结果反推(ljd 丢失赋值)
			y = iy - 8 * MACHINE_SCALE,
			w = iw + 26 * MACHINE_SCALE,
			h = ih + 17 * MACHINE_SCALE,
			hSrc = hSrc
		},
		title = {
			x = ix,
			y = iy + air,
			w = iw,
			h = titleH
		}
	}
	local cellsX = math.floor(320 - (grid.per * (grid.cell + grid.gap) - grid.gap) / 2 + 0.5)
	local cellsY = iy + air + titleH + air

	for i, def in ipairs(pages[pick.page]) do
		result.cells[i] = {
			x = cellsX + (i - 1) * (grid.cell + grid.gap),
			y = cellsY,
			w = grid.cell,
			h = grid.cell,
			def = def
		}
	end

	if #pages > 1 then
		result.paperPager = {
			x = ix,
			y = cellsY + grid.cell + air,
			w = iw,
			h = PICK_PAGER_H + 4
		}
		result.prev, result.next = collectionModule().pagerBoxes(result.paperPager, pick.page, #pages, ui)
	end

	return result
end

local function cellAtPick(layout, x, y)
	for i, cell in ipairs(layout and layout.cells or {}) do
		if pointInRectM(cell, x, y) then
			return i
		end
	end

	return nil
end

local function openPicker(i)
	machineState.pick = {
		page = 1,
		t = 0,
		slot = i
	}

	local target = favCandidates()[i]

	if target then
		for pi, page in ipairs(pickPages()) do
			for _, cand in ipairs(page) do
				if cand.key == target.key then
					machineState.pick.page = pi
				end
			end
		end
	end
end

local function saveProgress()
	if rawget(_G, "saveCurrentProgressNow") then
		pcall(rawget(_G, "saveCurrentProgressNow"), { captureRun = false })
	end
end

local function setFav(i, key)
	local up = upgradeModule()

	if not up or not up.setCoreFavorite or not up.setCoreFavorite(i, key) then
		return false
	end

	saveProgress()

	return true
end

local function toggleFav(i)
	local up = upgradeModule()

	if not up or not up.setCoreFavoriteOn or not favDefAt(i) then
		return false
	end

	up.setCoreFavoriteOn(i, not favIsOn(i))
	saveProgress()

	return true
end

local function drawnCentre(path)
	machineState.drawnCentre = machineState.drawnCentre or {}

	if machineState.drawnCentre[path] ~= nil then
		return machineState.drawnCentre[path] or nil
	end

	local result = false

	if love.image and love.image.newImageData then
		local ok, data = pcall(love.image.newImageData, path)

		if ok and data then
			local minX = data:getWidth()
			local minY = data:getHeight()
			local maxX = -1
			local maxY = -1

			for y = 0, data:getHeight() - 1 do
				for x = 0, data:getWidth() - 1 do
					local _, _, _, a = data:getPixel(x, y)

					if a > 0 then
						if x < minX then
							minX = x
						end

						if maxX < x then
							maxX = x
						end

						if y < minY then
							minY = y
						end

						if maxY < y then
							maxY = y
						end
					end
				end
			end

			if minX <= maxX then
				result = {
					x = (minX + maxX + 1) / 2,
					y = (minY + maxY + 1) / 2,
					top = minY,
					bottom = maxY
				}
			end
		end
	end

	machineState.drawnCentre[path] = result

	return result or nil
end

local function denyOffset(entry)
	if not (entry and entry.deny) then
		return 0
	end

	return math.floor(math.sin(entry.deny * 13 * math.pi * 2) * 2 * (1 - entry.deny / DENY_DUR) + 0.5)
end

local function hoverStyle(ui)
	local hover = ui and ui.itemShop and ui.itemShop.slots and ui.itemShop.slots.hover or {}
	local radius = hover.outlineRadiusPx or 2

	if hover.useUnitPixelThickness then
		local battle = ui and ui.battle

		if battle and battle.allySize32 and battle.allySize32 > 0 then
			radius = math.max(1, math.floor(battle.allySize32 / 32 + 0.5))
		elseif battle and battle.unitScale then
			radius = math.max(1, math.floor(battle.unitScale + 0.5))
		end
	end

	return hover.liftPx or 4, radius, hover.outlineColor or {
		0.9294117647058824,
		0.9019607843137255,
		0.9529411764705882,
		1
	}, hover.outlineThreshold or 0.5
end

local PRICE_W = 32 -- [?] 价格文本宽度(两个价格绘制函数共用)

local function drawPriceTag(ui, x, y, price, color)
	local layout = ui and ui.itemShop and ui.itemShop.itemLayout or {}
	local up = require("src.ui.upgrade")
	local font = layout.priceFont or up.getTooltipFont and up.getTooltipFont() or love.graphics.getFont()
	local text = tostring(price)
	local g = love.graphics

	g.setFont(font)
	g.setColor(color[1], color[2], color[3], color[4] or 1)
	g.print(text, x + math.floor((PRICE_W - font:getWidth(text)) * 0.5 + (layout.priceOffsetX or 10) + 0.5), y + math.floor((layout.priceOffsetY or 54) + 0.5))
end

local function drawPriceFit(ui, x, y, text, color)
	local layout = ui and ui.itemShop and ui.itemShop.itemLayout or {}
	local up = require("src.ui.upgrade")
	local font = layout.priceFont or up.getTooltipFont and up.getTooltipFont() or love.graphics.getFont()
	local textFit = require("src.ui.widgets").text_fit
	local g = love.graphics

	g.setColor(color[1], color[2], color[3], color[4] or 1)
	textFit.draw(textFit.fit(text, 32, font, {
		lang = _G.currentGameLang or "ko"
	}), x + 10, y + math.floor((layout.priceOffsetY or 54) + 0.5), 32, math.ceil(font:getHeight()), { align = "center" })
end

local function priceColor(ui)
	return (ui and ui.itemShop and ui.itemShop.itemLayout or {}).priceColor or {
		0.615686274509804,
		0.792156862745098,
		0.9411764705882353,
		1
	}
end

local function heartColor(ui)
	local c = ui and ui.heartNumber and ui.heartNumber.color

	return {
		c and c[1] or 1,
		c and c[2] or 0.5215686275,
		c and c[3] or 0.5215686275,
		1
	}
end

local function drawStoneSlot(ui, i, x, y, hover, originite, highlighted)
	local entry = offerEntry(i)

	if not machineArt("stoneslot", MACHINE_DIR .. "stoneslot.png") then
		return
	end

	local img = machineArt("stoneslot", MACHINE_DIR .. "stoneslot.png")
	local g = love.graphics
	local reserved = isReservedSlot(i)
	local dimmed = isCarried(i) and 0.6 or 1

	g.setColor(dimmed, dimmed, dimmed, 1)
	g.draw(img, x, y)

	if (hover > 0.01 or highlighted) and not reserved then
		local ok, render = pcall(require, "src.ui.render")

		if ok and render.getImageOutlineShader and render.getImageOutlineShader() then
			local shader = render.getImageOutlineShader()
			local lift, radius, oColor, threshold = hoverStyle(ui)

		if highlighted then
				oColor = GOLD
			end

			g.setShader(shader)
			shader:send("texelStep", {
				1 / img:getWidth(),
				1 / img:getHeight()
			})
			shader:send("outlineColor", oColor)
			shader:send("threshold", threshold)
			shader:send("radiusPx", radius)
			g.draw(img, x, y)
			g.setShader()
		end
	end

	if not entry then
		return
	end

	if machineArt(entry.icon, entry.icon) then
		local icon = machineArt(entry.icon, entry.icon)
		local iw, ih = icon:getDimensions()
		local centre = drawnCentre(entry.icon) or { x = iw / 2, y = ih / 2 }
		local alpha = reserved and 0.55 or 1

		g.setColor(alpha, alpha, alpha, 1)
		g.draw(icon, x + math.floor(STONE_CX - centre.x * 2 + 0.5), y + math.floor(STONE_CY - centre.y * 2 + 0.5), 0, 2, 2)
	end

	local price = isCarried(i) and 0 or stonePrice(entry)
	local color = priceColor(ui)

	if highlighted then
		color = GOLD
	elseif reserved then
		color = {
			color[1] * 0.6,
			color[2] * 0.6,
			color[3] * 0.6,
			1
		}
	elseif price > (originite or 0) then
		color = heartColor(ui)
	end

	drawPriceTag(ui, x, y, price, color)
end

local function drawOriginite(amount, alpha)
	local up = require("src.ui.upgrade")
	local font = up.getOriginiteFont and up.getOriginiteFont()

	if not machineArt("originite", "src/sprites/icons/menu/originite.png") or not font or alpha <= 0.01 then
		return
	end

	local img = machineArt("originite", "src/sprites/icons/menu/originite.png")
	local w, h = img:getDimensions()
	local text = tostring(math.floor(amount or 0))
	local x = 620 - (w * 1.5 + 10 + font:getWidth(text) * 1.1)
	local g = love.graphics

	g.setColor(1, 1, 1, alpha)
	g.draw(img, math.floor(x), 20, 0, 1.5, 1.5)
	g.setFont(font)
	g.print(text, math.floor(x + w * 1.5 + 10), math.floor(20 + (h * 1.5 - font:getHeight() * 1.1) / 2), 0, 1.1, 1.1)
end

local function formatPct(v)
	local pct = v * 100

	if math.abs(pct - math.floor(pct + 0.5)) < 1e-06 then
		return string.format("%d%%", math.floor(pct + 0.5))
	end

	return string.format("%.1f%%", pct)
end

local function stoneTipLines(i, originite)
	local entry = offerEntry(i)

	if not entry then
		return nil
	end

	local langCode = _G.currentGameLang or "ko"
	local state = machineState.reserved == i and "taken" or (originite or 0) < stonePrice(entry) and "short" or "take"

	if isCarried(i) then
		state = "held"
	elseif machineState.stand == "carry" then
		state = "carryWait"
	elseif machineState.stand == "sold" then
		state = "sold"
	end

	local key = i .. ":" .. entry.key .. ":" .. langCode .. ":" .. state

	if machineState.tipLines and machineState.tipLines.key == key then
		return machineState.tipLines
	end

	local lang = require("src.data.language")
	local grades = require("src.data.constants").unitGrades or {}
	local lines = {
		{
			text = lang.getStoneName(entry.key, entry.name, langCode),
			color = { 1, 1, 1 }
		},
		key = key
	}
	local desc = lang.getStoneDesc(entry.key, entry.desc, langCode)

	if desc and desc ~= "" then
		for line in tostring(desc):gmatch("[^\n]+") do
			lines[#lines + 1] = {
				rich = true,
				text = line,
				color = { 1, 0.86, 0.45 }
			}
		end
	end

	local firstGap = true
	local stone = require("src.game.stone")
	local probs = stone.effectiveProbs(entry.probs) or {}
	local prismLocked = stone.isPrismLocked(entry.probs)

	for _, grade in ipairs(grades.order or {}) do
		local variants = { grade }

		if grade == "advanced" and (tonumber(entry.special) or 0) > 0 then
			variants[2] = "special"
		end

		for _, g2 in ipairs(variants) do
			local locked = g2 == "prism" and prismLocked
			local value = g2 == "special" and (tonumber(entry.special) or 0) or tonumber(probs[g2]) or 0

			if value > 0 or locked then
				local gc = (grades.colors or {})[g2] or { 1, 1, 1, 1 }
				local label = lang.getGradeLabel(g2, (grades.labels or {})[g2] or g2, langCode)
				local pct = locked and lang.getText("stone_prism_locked_hint", langCode) or formatPct(value)

				lines[#lines + 1] = {
					text = label .. " " .. pct,
					grade = g2,
					label = label,
					pct = pct,
					color = { gc[1], gc[2], gc[3] },
					gapBefore = firstGap,
					locked = locked or nil
				}
				firstGap = false
			end
		end
	end

	lines[#lines + 1] = {
		gapBefore = true,
		text = lang.getText(({
			held = "stone_stand_carried",
			take = "stone_stand_take",
			short = "stone_stand_short",
			taken = "stone_stand_taken",
			sold = "stone_stand_sold",
			carryWait = "stone_stand_carry_wait"
		})[state], langCode),
		color = ({
			take = { 0.75, 0.75, 0.75 },
			taken = GOLD,
			short = { 1, 0.52, 0.52 },
			sold = { 0.75, 0.75, 0.75 },
			held = GOLD,
			carryWait = { 0.75, 0.75, 0.75 }
		})[state]
	}
	machineState.tipLines = lines

	return lines
end

local function drawStoneTip(ui, rect, i, alpha, liftY, originite)
	local font = tooltipFont(ui)
	local lines = stoneTipLines(i, originite)

	if not lines then
		return
	end

	local g = love.graphics
	local richW = rawget(_G, "__slotRichTextWidthWithStatIcons")
	local richDraw = rawget(_G, "__slotDrawRichTextWithStatIcons")
	local rowGap = ui and ui.slotBookIcon and ui.slotBookIcon.tooltipRowGapPx or 4
	local fontH = font:getHeight()
	local lockImg = (require("src.data.assets").ui or {}).slotLock
	local lockW = lockImg and lockImg:getWidth() or 0
	local lockH = lockImg and lockImg:getHeight() or 0
	local padX = (ui and ui.tooltip and ui.tooltip.padPx or 4) + 2
	local width = 0
	local height = padX * 2

	for j, line in ipairs(lines) do
		local w = line.rich and richW and richW(line.text, { font = font }) or font:getWidth(line.text)

		if line.locked and lockImg then
			w = w + lockW + 3
		end

		width = math.max(width, w)
		height = height + fontH + (j > 1 and rowGap or 0) + (line.gapBefore and rowGap or 0)
	end

	width = width + padX * 2

	local x = math.max(2, math.min(638 - width, math.floor(rect.x + rect.w / 2 - width / 2 + 0.5)))
	local y = require("src.ui.effects").stone_tooltip.placeY(rect.y - 4 - (rect.lift or 0) - height, height, 360, liftY or 0)

	if ui and ui.tooltip and ui.tooltip.drawPixelRoundedRect then
		ui.tooltip:drawPixelRoundedRect(x, y, width, height, { 0, 0, 0, 0.95 * alpha }, nil)
	else
		g.setColor(0, 0, 0, 0.95 * alpha)
		g.rectangle("fill", x, y, width, height)
	end

	g.setFont(font)

	local cy = y + padX

	for j, line in ipairs(lines) do
		if j > 1 then
			cy = cy + rowGap
		end

		if line.gapBefore then
			cy = cy + rowGap
		end

		g.setColor(line.color[1], line.color[2], line.color[3], alpha)

		if line.rich and richDraw then
			richDraw(line.text, x + padX, cy - 1, {
				font = font,
				bodyColor = { line.color[1], line.color[2], line.color[3], alpha },
				numberColor = { 0.6, 1, 0.6, alpha }
			})
		elseif line.locked then
			if not require("src.ui.effects").rarity_text.draw(line.label, x + padX, cy - 1, line.grade, alpha) then
				g.print(line.label, x + padX, cy - 1)
			end

			local lx = x + padX + font:getWidth(line.label .. " ")

			if lockImg then
				g.setColor(1, 1, 1, alpha)
				g.draw(lockImg, lx, cy - 1 + math.floor((fontH - lockH) * 0.5 + 0.5))
				lx = lx + lockW + 3
			end

			g.setColor(0.75, 0.75, 0.75, alpha)
			g.print(line.pct, lx, cy - 1)
		elseif line.grade and require("src.ui.effects").rarity_text.draw(line.label, x + padX, cy - 1, line.grade, alpha) then
			g.setColor(line.color[1], line.color[2], line.color[3], alpha)
			g.print(" " .. line.pct, x + padX + font:getWidth(line.label), cy - 1)
		else
			g.print(line.text, x + padX, cy - 1)
		end

		cy = cy + fontH
	end
end

local function drawTitleImage(cx, y, alpha)
	if not machineArt("slottitle", "src/sprites/mainmenu/slottitle.png") then
		return
	end

	local img = machineArt("slottitle", "src/sprites/mainmenu/slottitle.png")
	local g = love.graphics

	g.setColor(1, 1, 1, alpha)
	g.draw(img, math.floor(cx - img:getWidth() / 2 + 0.5), math.floor(y + 0.5))
end

local function popEase(t)
	if t <= 0 then
		return 0
	end

	return 1 - math.exp(-6.5 * t) * math.cos(2.5 * math.pi * t)
end

local function outlineShader()
	local ok, render = pcall(require, "src.ui.render")

	return ok and render.getImageOutlineShader and render.getImageOutlineShader() or nil
end

local function drawCoreIcon(def, cx, cy, alpha, brightness)
	if not (def and require("src.game.cores").getIcon(def)) then
		return
	end

	local icon = require("src.game.cores").getIcon(def)
	local iw, ih = icon:getDimensions()
	local centre = drawnCentre(def.icon) or { x = iw / 2, y = ih / 2 }
	local ix = math.floor(cx - centre.x + 0.5)
	local iy = math.floor(cy - centre.y + 0.5)
	local _, rcolor = require("src.game.cores").getRarity(def)

	brightness = brightness or 1
	alpha = alpha or 1

	require("src.ui.widgets").core_rim.draw(def, ix, iy, 1, 1, 0, 0, {
		rcolor[1] * brightness,
		rcolor[2] * brightness,
		rcolor[3] * brightness,
		alpha
	}, 1)
	love.graphics.setColor(brightness, brightness, brightness, alpha)
	love.graphics.draw(icon, ix, iy)

	return ix, iy, iw, ih
end

local function drawPickupMark(x, y, w, alpha)
	if not machineArt("pickupmark", MACHINE_DIR .. "pickupmark.png") then
		return
	end

	local img = machineArt("pickupmark", MACHINE_DIR .. "pickupmark.png")

	love.graphics.setColor(1, 1, 1, alpha or 1)
	love.graphics.draw(img, x + w + 2 - img:getWidth(), y - 2)
end

local function wrapText(text, width, font)
	local richW = rawget(_G, "__slotRichTextWidthWithStatIcons")

	local function measure(s)
		return richW and richW(s, { font = font }) or font:getWidth(s)
	end

	local ok, wrapFn = pcall(function()
		return require("src.ui.widgets").text_wrap.wrap
	end)

	if ok and wrapFn then
		local ok2, lines = pcall(wrapFn, text, width, measure, true)

		if ok2 and type(lines) == "table" then
			return lines
		end
	end

	return { text }
end

local FAV_TIP_W = 200 -- [?] 收藏提示的换行宽度

local function padActive()
	local controller = rawget(_G, "Controller")

	return controller ~= nil and controller.isPad ~= nil and controller.isPad() and controller.glyphRowSize ~= nil
end

local function favTipLines(ui, def, mode)
	machineState.favTip = machineState.favTip or {}

	local langCode = _G.currentGameLang or "ko"
	local pad = padActive()
	local key = def.key .. ":" .. langCode .. ":" .. tostring(mode) .. ":" .. tostring(pad)

	if machineState.favTip.key == key then
		return machineState.favTip.lines
	end

	local font = titleFont(ui)
	local lang = require("src.data.language")
	local _, rcolor = require("src.game.cores").getRarity(def)
	local lines = {
		{
			text = lang.getCoreName(def.key, def.nameKo or def.name, langCode) or def.key,
			color = { rcolor[1], rcolor[2], rcolor[3] }
		}
	}
	local desc = lang.getCoreDesc(def.key, def.desc, langCode) or ""

	for _, line in ipairs(wrapText(desc, FAV_TIP_W, font)) do
		lines[#lines + 1] = {
			rich = true,
			text = line,
			color = { 1, 1, 1 }
		}
	end

	local machine = require("src.game.machines").coreMachine(def)

	if machine then
		lines[#lines + 1] = {
			gapBefore = true,
			text = lang.getText("collection_core_" .. machine .. "_only", langCode),
			color = { 0.75, 0.75, 0.75 }
		}
	end

	if mode ~= "on" and mode ~= "off" then
		lines[#lines + 1] = {
			gapBefore = true,
			text = lang.getText(({
				pick = "corefav_pick",
				here = "corefav_here",
				move = "corefav_move"
			})[mode], langCode),
			color = mode == "here" and GOLD or { 0.75, 0.75, 0.75 }
		}
	else
		local on = mode == "on"

		lines[#lines + 1] = {
			text = lang.getText(on and "corefav_effect" or "corefav_off", langCode),
			color = on and GOLD or { 0.75, 0.75, 0.75 },
			gapBefore = machine == nil
		}

		local switchKey = on and "corefav_switch_off" or "corefav_switch_on"

		lines[#lines + 1] = {
			gapBefore = true,
			rich = true,
			text = lang.getText(pad and switchKey .. "_pad" or switchKey, langCode),
			color = { 0.75, 0.75, 0.75 },
			glyph = pad and "@confirm" or nil
		}
		lines[#lines + 1] = {
			rich = true,
			text = lang.getText(pad and "corefav_change_pad" or "corefav_change", langCode),
			color = { 0.75, 0.75, 0.75 },
			glyph = pad and "@inspect" or nil
		}
	end

	machineState.favTip = {
		key = key,
		lines = lines
	}

	return lines
end

local function emptyFavTip()
	local langCode = _G.currentGameLang or "ko"
	local lang = require("src.data.language")

	return {
		{
			text = lang.getText("corefav_empty", langCode),
			color = { 1, 1, 1 }
		},
		{
			gapBefore = true,
			text = lang.getText("corefav_slot_hint", langCode),
			color = { 0.75, 0.75, 0.75 }
		}
	}
end

local function drawFavTip(ui, rect, lines, alpha, liftY, below)
	local richW = rawget(_G, "__slotRichTextWidthWithStatIcons")
	local richDraw = rawget(_G, "__slotDrawRichTextWithStatIcons")
	local rowGap = ui and ui.slotBookIcon and ui.slotBookIcon.tooltipRowGapPx or 4
	local font = titleFont(ui)
	local fontH = font:getHeight()
	local controller = rawget(_G, "Controller")

	local function glyphW(line)
		if not line.glyph or not controller or not controller.glyphRowSize then
			return 0
		end

		return controller.glyphRowSize({ line.glyph }) + 3
	end

	local padX = (ui and ui.tooltip and ui.tooltip.padPx or 4) + 2
	local width = 0
	local height = padX * 2

	for j, line in ipairs(lines) do
		width = math.max(width, glyphW(line) + (line.rich and richW and richW(line.text, { font = font }) or font:getWidth(line.text)))
		height = height + fontH + (j > 1 and rowGap or 0) + (line.gapBefore and rowGap or 0)
	end

	width = width + padX * 2

	local x = math.max(2, math.min(638 - width, math.floor(rect.x + rect.w / 2 - width / 2 + 0.5)))
	local y = (below or require("src.ui.effects").stone_tooltip.placeY(rect.y - 4 - (rect.lift or 0) - height, height, 360, liftY or 0)) and math.min(358 - height, rect.y + rect.h + 4)
	local g = love.graphics

	if ui and ui.tooltip and ui.tooltip.drawPixelRoundedRect then
		ui.tooltip:drawPixelRoundedRect(x, y, width, height, { 0, 0, 0, 0.95 * alpha }, nil)
	else
		g.setColor(0, 0, 0, 0.95 * alpha)
		g.rectangle("fill", x, y, width, height)
	end

	g.setFont(font)

	local cy = y + padX

	for j, line in ipairs(lines) do
		if j > 1 then
			cy = cy + rowGap
		end

		if line.gapBefore then
			cy = cy + rowGap
		end

		local tx = x + padX

		if glyphW(line) > 0 then
			local gw, gh = controller.glyphRowSize({ line.glyph })

			controller.drawGlyphRow({ line.glyph }, tx, cy + math.floor((fontH - gh) / 2 + 0.5), alpha)
			tx = tx + gw + 3
		end

		g.setColor(line.color[1], line.color[2], line.color[3], alpha)

		if line.rich and richDraw then
			richDraw(line.text, tx, cy - 1, {
				font = font,
				bodyColor = { line.color[1], line.color[2], line.color[3], alpha },
				numberColor = { 0.6, 1, 0.6, alpha }
			})
		else
			g.print(line.text, tx, cy - 1)
		end

		cy = cy + fontH
	end
end

local COLLECTION_BG = "src/sprites/background/menu/collection_"
local scrollQuadCache = setmetatable({}, { __mode = "k" })

local function drawScroll9(img, x, y, w, h, inset, scale)
	if not img then
		return
	end

	scale = scale or 2

	local iw, ih = img:getDimensions()

	if not scrollQuadCache[img] then
		scrollQuadCache[img] = {}
	end

	local byInset = scrollQuadCache[img]

	if not byInset[inset] then
		local xs = { 0, inset, iw - inset, iw }
		local ys = { 0, inset, ih - inset, ih }
		local quads = {}

		for r = 1, 3 do
			for c = 1, 3 do
				quads[(r - 1) * 3 + c] = love.graphics.newQuad(xs[c], ys[r], xs[c + 1] - xs[c], ys[r + 1] - ys[r], iw, ih)
			end
		end

		byInset[inset] = quads
	end

	local quads = byInset[inset]
	local unit = inset * scale
	local colW = { unit, w - 2 * unit, unit }
	local rowH = { unit, h - 2 * unit, unit }
	local srcColW = { inset, iw - 2 * inset, inset }
	local srcRowH = { inset, ih - 2 * inset, inset }
	local cy = y

	for r = 1, 3 do
		local cx = x

		for c = 1, 3 do
			if colW[c] > 0 and rowH[r] > 0 then
				love.graphics.draw(img, quads[(r - 1) * 3 + c], cx, cy, 0, colW[c] / srcColW[c], rowH[r] / srcRowH[r])
			end

			cx = cx + colW[c]
		end

		cy = cy + rowH[r]
	end
end

local CELL_TINT_SELECTED = { 52 / 255, 39 / 255, 48 / 255 }
local CELL_TINT_HOVER = { 0.68, 0.6, 0.58 }
local CELL_TINT = { 0.82, 0.76, 0.72 } -- [?] slot101,可能用于别处

local function drawCellBg(name, x, y, size)
	local tint = name == "slot_selected" and CELL_TINT_SELECTED or name == "slot_hover" and CELL_TINT_HOVER or { 1, 1, 1 }

	love.graphics.setColor(tint[1], tint[2], tint[3], 1)

	if machineArt("c" .. name, COLLECTION_BG .. name .. ".png") then
		drawScroll9(machineArt("c" .. name, COLLECTION_BG .. name .. ".png"), x, y, size, size, 6)
	end
end

local function drawFavSlot(ui, i, x, y, hover)
	local def = favDefAt(i)

	if not machineArt("favslot", MACHINE_DIR .. "favslot.png") then
		return
	end

	local img = machineArt("favslot", MACHINE_DIR .. "favslot.png")
	local g = love.graphics
	local on = def ~= nil and favIsOn(i)
	local brightness = def ~= nil and not on and 0.6 or 1

	g.setColor(brightness, brightness, brightness, 1)
	g.draw(img, x, y)

	local picking = machineState.pick and machineState.pick.slot == i

	if (hover > 0.01 or picking or on) and outlineShader() then
		local shader = outlineShader()
		local lift, radius, oColor, threshold = hoverStyle(ui)

		if picking or on then
			oColor = GOLD
		end

		g.setShader(shader)
		shader:send("texelStep", {
			1 / img:getWidth(),
			1 / img:getHeight()
		})
		shader:send("outlineColor", oColor)
		shader:send("threshold", threshold)
		shader:send("radiusPx", radius)
		g.draw(img, x, y)
		g.setShader()
	end

	if not def then
		return
	end

	local drawn = drawCoreIcon(def, x + STONE_CX, y + STONE_CY, 1, on and 0.55 or 1) -- [?] 亮度参数: 原始为 slot8 and 0.55 or 1
	local color = priceColor(ui)

	drawPriceFit(ui, x, y, require("src.data.language").getText(on and "corefav_state_on" or "corefav_state_off", _G.currentGameLang or "ko"), on and GOLD or {
		color[1] * 0.6,
		color[2] * 0.6,
		color[3] * 0.6,
		1
	})

	if on and drawn then
		drawPickupMark(x + STONE_CX - 16, y + STONE_CY - 16, 32)
	end
end

local function favMode(def)
	local idx = favIndexOf(def.key)

	if idx == (machineState.pick and machineState.pick.slot) then
		return "here"
	end

	if idx then
		return "move"
	end

	return "pick"
end

local function drawPicker(ui, layout, alpha)
	local pick = machineState.pick
	local g = love.graphics
	local font = titleFont(ui)

	g.setColor(0, 0, 0, 0.55 * alpha)
	g.rectangle("fill", 0, 0, 640, 360)

	local panel = layout.panel
	local title = layout.title

	g.setColor(1, 1, 1, 1)
	abyssDoors.drawScroll(panel.x, panel.y, PICK_GRID.wSrc, panel.hSrc)
	abyssDoors.drawCentred(font, 1, {
		require("src.data.language").getText("corefav_title", _G.currentGameLang or "ko")
	}, font:getHeight(), title.x, title.y, title.w, title.h, {
		GOLD[1],
		GOLD[2],
		GOLD[3],
		1
	})

	for i, cell in ipairs(layout.cells) do
		drawCellBg(favMode(cell.def) == "here" and "slot_selected" or pick.hover == i and "slot_hover" or "slot", cell.x, cell.y, cell.w)
		drawCoreIcon(cell.def, cell.x + cell.w / 2, cell.y + cell.h / 2)
	end

	if layout.paperPager then
		collectionModule().paperPager(layout.paperPager, layout.page, layout.pages, ui, pick.hoverArrow) -- [?] paperPager 为 collection 导出(与 pagerBoxes 并存)
	end

	if pick.hover and layout.cells[pick.hover] then
		local cell = layout.cells[pick.hover]
		local a, yOff = require("src.ui.effects").stone_tooltip.appear(machineState, "fav" .. cell.def.key, love.timer.getTime())

		drawFavTip(ui, cell, favTipLines(ui, cell.def, favMode(cell.def)), a or 1, yOff, true)
	end
end

local machineImages = {}

machineSelect = {
	state = machineState,
	PICK_HOLD = 0.62,
	adopt = function(key, imgSet)
		machineImages[machinesModule().normalize(key)] = imgSet
	end,
	images = function(key)
		if machineImages[machinesModule().normalize(key)] then
			return machineImages[key]
		end

		local paths = machinesModule().skinPaths(key)
		local head, headData = loadImage(paths.head, true)
		local laugh, laughData = loadImage(paths.laugh, true)
		local set = {
			slot = loadImage(paths.slot),
			left = loadImage(paths.left),
			body = loadImage(paths.body),
			headData = headData,
			head = head,
			laughData = laughData,
			laugh = laugh,
			shadow = loadImage(paths.shadow)
		}

		if paths.button then
			set.button, set.buttonData = loadImage(paths.button, true)

			if set.button then
				local bw, bh = set.button:getDimensions()

				set.buttonQuads = {
					love.graphics.newQuad(0, 0, 39, 28, bw, bh),
					love.graphics.newQuad(39, 0, 39, 28, bw, bh)
				}
			end
		end

		machineImages[key] = set

		return set
	end,
	isActive = function()
		return machineState.active == true
	end,
	isBusy = function()
		return machineState.active == true and machineState.phase ~= "idle"
	end,
	reset = function()
		machineState.active = false
		machineState.phase = "closed"
		machineState.entries = {}
		machineState.pressed = nil
		machineState.picked = nil
		machineState.result = nil
		machineState.onClosed = nil
		machineState.hoverCard = nil
		machineState.pressedStone = nil
		machineState.hoverStone = nil
		machineState.stones = {}
		machineState.reserved = nil
		machineState.offer = {}
		machineState.endless = false
		machineState.carried = nil
		machineState.stand = "open"
		machineState.cands = nil
		machineState.pick = nil
		machineState.pressedFav = nil
		machineState.hoverFav = nil
		machineState.favs = {}
	end,
	open = function(stage, difficulty, host)
		machineState.active = true
		machineState.phase = "enter"
		machineState.t = 0
		machineState.difficulty = difficulty
		machineState.stage = stage
		machineState.host = host or machineState.host or {}
		machineState.result = nil
		machineState.pickT = 0
		machineState.picked = nil
		machineState.pressed = nil
		machineState.hoverCard = nil
		machineState.entries = {}

		local up = upgradeModule()
		local blastUnlocked = up and up.isBlastMachineUnlocked and up.isBlastMachineUnlocked()
		local blastOffered = up and up.isBlastMachineUnlocked and not up.isBlastMachineUnlocked() and up.isBlastMachineOffered ~= nil and up.isBlastMachineOffered()

		for _, id in ipairs(machinesModule().ORDER) do
			if id ~= "blast" or blastUnlocked or blastOffered then
				machineState.entries[#machineState.entries + 1] = {
					hover = 0,
					pop = 0,
					press = 0,
					id = id,
					locked = id == "blast" and not blastUnlocked or nil
				}
			end
		end

		machineState.pressedStone = nil
		machineState.hoverStone = nil
		machineState.stones = {}
		machineState.reserved = nil

		local okStone, stoneMod = pcall(require, "src.game.stone")

		if okStone then
			stoneMod.setPurchase(nil)
		end

		machineState.offer = okStone and machineSelect.showsStones() and machineSelect.rollOffer() or {}
		machineState.endless = machineState.host.endless == true
		machineState.carried = nil
		machineState.stand = "open"

		if okStone and machineSelect.showsStones() then
			local standState, carried = stoneMod.standState()

			machineState.stand = standState
			machineState.carried = carried

			for gi, grade in ipairs(machineSelect.STONE_GRADES) do
				if machineState.carried and grade == machineState.carried.grade and machineState.offer[gi] ~= nil then
					machineState.offer[gi] = machineState.carried
				end
			end
		end

		for i = 1, #machineState.offer do
			machineState.stones[i] = {
				press = 0,
				shake = 0,
				pop = 0,
				hover = 0
			}
		end

		machineState.tipLines = nil
		machineState.favTip = nil
		machineState.cands = nil
		machineState.pick = nil
		machineState.pressedFav = nil
		machineState.hoverFav = nil
		machineState.favs = {}
		machineState.names = {
			stone = 0,
			fav = 0
		}

		if machineSelect.showsFavs() then
			for i = 1, package.loaded["src.ui.upgrade"].getCoreFavoriteSlots() do
				machineState.favs[i] = {
					press = 0,
					hover = 0,
					pop = 0
				}
			end
		end
	end,
	close = function(onClosed)
		if not machineState.active then
			return
		end

		machineState.phase = "leave"
		machineState.t = 0
		machineState.onClosed = onClosed
		machineState.pressed = nil
		machineState.pressedStone = nil

		for _, entry in ipairs(machineState.entries) do
			entry.pop = math.min(entry.pop or 0, 0.8)
		end

		for _, stone in ipairs(machineState.stones or {}) do
			stone.pop = math.min(stone.pop or 0, 0.8)
		end

		for _, fav in ipairs(machineState.favs or {}) do
			fav.pop = math.min(fav.pop or 0, 0.8)
		end

		machineState.pressedFav = nil
		machineState.pick = nil
	end,
	STONE_GRADES = {
		"C",
		"B",
		"A"
	},
	showsStones = function()
		if rawget(_G, "GameEditionMode") == "demo" then
			return false
		end

		local up = package.loaded["src.ui.upgrade"]

		return type(up) == "table" and up.isOwned ~= nil and up.isOwned("stoneshop") == true
	end,
	stonesOpen = function()
		return machineSelect.showsStones()
	end,
	rollOffer = function()
		local up = package.loaded["src.ui.upgrade"]

		return require("src.game.stone").standOffer(math.max(1, math.min(4, type(up) == "table" and up.getStoneStandSlots and up.getStoneStandSlots() or 3)), type(up) == "table" and up.getStandRoll and up.getStandRoll() or 0)
	end,
	offer = function()
		return machineState.offer or {}
	end,
	reserved = function()
		return machineState.reserved
	end,
	standState = function()
		return machineState.stand or "open"
	end,
	showsFavs = function()
		if rawget(_G, "GameEditionMode") == "demo" then
			return false
		end

		local up = upgradeModule()

		return up ~= nil and up.getCoreFavoriteSlots ~= nil and up.getCoreFavoriteSlots() > 0
	end,
	opens = function()
		local up = upgradeModule()

		if not up or not up.isBlastMachineUnlocked or up.isBlastMachineUnlocked() then
			return true
		end

		if up.isBlastMachineOffered and up.isBlastMachineOffered() then
			return true
		end

		return machineSelect.showsStones() or machineSelect.showsFavs()
	end,
	pickerOpen = function()
		return machineState.pick ~= nil
	end,
	layout = function()
		return machineLayout(machineState.ui)
	end,
	pickLayout = function()
		return pickLayout(machineState.ui)
	end,
	closePicker = function()
		if not machineState.pick then
			return false
		end

		machineState.pick = nil

		if machineState.host and machineState.host.click then
			machineState.host.click()
		end

		return true
	end,
	keypressed = function(key)
		if not machineState.active then
			return false
		end

		if key == "escape" and machineState.pick then
			return machineSelect.closePicker()
		end

		return false
	end
}

showsStones = machineSelect.showsStones

function machineSelect.update(dt, mx, my, ui)
	if not machineState.active then
		return nil
	end

	machineState.t = (machineState.t or 0) + dt
	machineState.ui = ui or machineState.ui

	local leaving = machineState.phase == "leave"
	local settled = leaving

	for i, entry in ipairs(machineState.entries) do
		if leaving then
			entry.pop = math.max(0, (entry.pop or 0) - dt * 3.5)

			if entry.pop > 0 then
				settled = false
			end
		elseif machineState.t >= (i - 1) * 0.22 then
			entry.pop = math.min(1.5, (entry.pop or 0) + dt * 1.6)
		end

		if entry.deny then
			entry.deny = entry.deny + dt

			if DENY_DUR <= entry.deny then
				entry.deny = nil
			end
		end
	end

	local favCount = #(machineState.favs or {})

	for i, fav in ipairs(machineState.favs or {}) do
		if leaving then
			fav.pop = math.max(0, (fav.pop or 0) - dt * 3.5)

			if fav.pop > 0 then
				settled = false
			end
		elseif machineState.t >= 0.34 + (i - 1) * 0.1 then
			fav.pop = math.min(1.5, (fav.pop or 0) + dt * 1.6)
		end
	end

	machineState.names = machineState.names or {
		stone = 0,
		fav = 0
	}

	for name, group in pairs({
		fav = machineState.favs,
		stone = machineState.stones
	}) do
		local ready = group ~= nil and group[1] ~= nil

		for _, item in ipairs(group or {}) do
			if (item.pop or 0) < 1 then
				ready = false
			end
		end

		if leaving then
			machineState.names[name] = math.max(0, (machineState.names[name] or 0) - dt / NAME_FADE_OUT)
		elseif ready then
			machineState.names[name] = math.min(1, (machineState.names[name] or 0) + dt / NAME_FADE_IN)
		end
	end

	for i, stone in ipairs(machineState.stones or {}) do
		if leaving then
			stone.pop = math.max(0, (stone.pop or 0) - dt * 3.5)

			if stone.pop > 0 then
				settled = false
			end
		elseif machineState.t >= 0.34 + (favCount + i - 1) * 0.1 then
			stone.pop = math.min(1.5, (stone.pop or 0) + dt * 1.6)
		end

		if stone.deny then
			stone.deny = stone.deny + dt

			if DENY_TIME <= stone.deny then
				stone.deny = nil
			end
		end
	end

	if machineState.phase == "enter" and machineState.t > 0.9 then
		machineState.phase = "idle"
	end

	if leaving then
		if machineState.onClosed and (machineState.t >= 0.2 or settled) then
			local cb = machineState.onClosed

			machineState.onClosed = nil
			cb()
		end

		if settled and machineState.t >= 0.25 then
			machineState.active = false
			machineState.phase = "closed"

			return nil
		end
	end

	local layout = machineLayout(ui)

	if machineState.pick then
		local pick = machineState.pick

		pick.t = (pick.t or 0) + dt

		local pLayout = pickLayout(ui)
		local hover = cellAtPick(pLayout, mx or -9999, my or -9999)
		local arrow = nil

		for _, box in ipairs({
			pLayout and pLayout.prev,
			pLayout and pLayout.next
		}) do
			if box and pointInRectM(box, mx or -9999, my or -9999) then
				arrow = box.dir
			end
		end

		if (hover and hover ~= pick.hover or arrow and arrow ~= pick.hoverArrow) and machineState.host and machineState.host.hover then
			machineState.host.hover()
		end

		pick.hoverArrow = arrow
		pick.hover = hover
		mx = -9999
		my = -9999
	end

	local hoverCard = nil

	if machineState.phase == "idle" or machineState.phase == "enter" then
		hoverCard = cardAt(layout, mx or -9999, my or -9999)
	end

	if hoverCard and hoverCard ~= machineState.hoverCard and machineState.host and machineState.host.hover then
		machineState.host.hover()
	end

	machineState.hoverCard = hoverCard

	for i, entry in ipairs(machineState.entries) do
		entry.hover = lerpNum(entry.hover, machineState.hoverCard == i and 1 or 0, dt * 14)
		entry.press = lerpNum(entry.press, (machineState.pressed == i or machineState.phase == "picked" and machineState.picked == i and machineState.pickT < 0.16) and 1 or 0, dt * 25)
	end

	local hoverFav = nil

	if not hoverCard and (machineState.phase == "idle" or machineState.phase == "enter") then
		hoverFav = favAt(layout, mx or -9999, my or -9999)
	end

	if hoverFav and hoverFav ~= machineState.hoverFav and machineState.host and machineState.host.hover then
		machineState.host.hover()
	end

	machineState.hoverFav = hoverFav

	for i, fav in ipairs(machineState.favs or {}) do
		fav.hover = lerpNum(fav.hover or 0, machineState.hoverFav == i and 1 or 0, 1 - math.pow(0.75, dt * 60))
	end

	local hoverStone = nil

	if not hoverCard and not hoverFav and (machineState.phase == "idle" or machineState.phase == "enter") then
		hoverStone = slotAt(layout, mx or -9999, my or -9999)
	end

	if hoverStone and hoverStone ~= machineState.hoverStone and machineState.host and machineState.host.hover then
		machineState.host.hover()
	end

	machineState.hoverStone = hoverStone

	for i, stone in ipairs(machineState.stones or {}) do
		stone.hover = lerpNum(stone.hover or 0, machineState.hoverStone == i and 1 or 0, 1 - math.pow(0.75, dt * 60))
		stone.press = lerpNum(stone.press or 0, machineState.pressedStone == i and 1 or 0, dt * 25)
	end

	if machineState.reserved and reservedEntry() and hostOriginite() < stonePrice(reservedEntry()) then -- [?] 原始为 uv13() < uv14() 两个无参数值函数的比较
		machineState.reserved = nil
	end

	if machineState.phase == "picked" then
		machineState.pickT = machineState.pickT + dt

		if machineSelect.PICK_HOLD <= machineState.pickT and not machineState.result then
			local entry = machineState.entries[machineState.picked]
			local reserved = machineState.reserved and reservedEntry() or nil
			local okStone, stoneMod = pcall(require, "src.game.stone")

			if okStone then
				stoneMod.setPurchase(reserved and reserved.key or nil, machineState.difficulty, machineState.endless)
			end

			local pickups = {}
			local favs = machineState.favs or {}

			for i = 1, #favs do
				if favReady(i) and favDefAt(i) then
					pickups[#pickups + 1] = coreFavorites()[i]
				end
			end

			require("src.game.cores").setPickups(pickups)

			machineState.result = {
				type = "play",
				stage = machineState.stage,
				difficulty = machineState.difficulty,
				machine = entry and entry.id,
				stone = reserved and reserved.key or nil
			}

			return machineState.result
		end
	end

	return nil
end

function machineSelect.mousepressed(x, y, button)
	if not machineState.active then
		return false
	end

	if machineState.pick then
		if button == 2 then
			machineSelect.closePicker()

			return true
		end

		if button ~= 1 then
			return true
		end

		local pLayout = pickLayout(machineState.ui)

		machineState.pick.pressed = cellAtPick(pLayout, x, y) or pLayout.prev and pointInRectM(pLayout.prev, x, y) and "prev" or pLayout.next and pointInRectM(pLayout.next, x, y) and "next" or pointInRectM(pLayout.panel, x, y) and "panel" or "outside"

		return true
	end

	if button == 2 and (machineState.phase == "idle" or machineState.phase == "enter") then
		local favIdx = favAt(machineLayout(machineState.ui), x, y)

		if favIdx then
			openPicker(favIdx)

			if machineState.host and machineState.host.click then
				machineState.host.click()
			end

			return true
		end
	end

	if button ~= 1 then
		return machineState.active
	end

	if machineState.phase ~= "idle" and machineState.phase ~= "enter" then
		return true
	end

	local layout = machineLayout(machineState.ui)
	local favIdx = favAt(layout, x, y)

	if favIdx then
		machineState.pressedFav = favIdx

		return true
	end

	local cardIdx = cardAt(layout, x, y)

	if cardIdx then
		machineState.pressed = cardIdx

		return true
	end

	local stoneIdx = slotAt(layout, x, y)

	if stoneIdx then
		machineState.pressedStone = stoneIdx

		return true
	end

	return false
end

function machineSelect.mousereleased(x, y, button)
	if not machineState.active or button ~= 1 then
		return false
	end

	if machineState.pick then
		local pick = machineState.pick
		local pressed = pick.pressed

		pick.pressed = nil

		local pLayout = pickLayout(machineState.ui)
		local cellIdx = cellAtPick(pLayout, x, y)

		if type(pressed) == "number" and cellIdx == pressed then
			local slotIdx = pick.slot
			local cellDef = pLayout.cells[cellIdx].def

			setFav(slotIdx, coreFavorites()[slotIdx] ~= cellDef.key and cellDef.key or nil)

			machineState.pick = nil

			if machineState.favs[slotIdx] then
				machineState.favs[slotIdx].pop = 0.75
			end

			if machineState.host and machineState.host.click then
				machineState.host.click()
			end
		elseif pressed == "prev" or pressed == "next" then
			local box = pressed == "prev" and pLayout.prev or pLayout.next

			if box and pointInRectM(box, x, y) and math.max(1, math.min(pLayout.pages, pick.page + box.dir)) ~= pick.page then
				pick.hover = nil
				pick.page = math.max(1, math.min(pLayout.pages, pick.page + box.dir))

				if machineState.host and machineState.host.click then
					machineState.host.click()
				end
			end
		elseif pressed == "outside" and not pointInRectM(pLayout.panel, x, y) then
			machineSelect.closePicker()
		end

		return true
	end

	local pressedFav = machineState.pressedFav

	machineState.pressedFav = nil

	if pressedFav then
		if (machineState.phase == "idle" or machineState.phase == "enter") and favAt(machineLayout(machineState.ui), x, y) == pressedFav then
			if not favDefAt(pressedFav) then
				openPicker(pressedFav)
			end

			if machineState.host and machineState.host.click then
				machineState.host.click()
			end
		end

		return true
	end

	local pressedStone = machineState.pressedStone

	machineState.pressedStone = nil

	if pressedStone then
		if (machineState.phase == "idle" or machineState.phase == "enter") and slotAt(machineLayout(machineState.ui), x, y) == pressedStone then
			local entry = offerEntry(pressedStone)
			local funds = hostOriginite()

			if isCarried(pressedStone) then
				-- Nothing
			elseif isReservedSlot(pressedStone) then
				machineState.stones[pressedStone].deny = 0

				if machineState.host and machineState.host.locked then
					machineState.host.locked()
				end
			elseif machineState.reserved == pressedStone then
				machineState.reserved = nil

				if machineState.host and machineState.host.click then
					machineState.host.click()
				end
			elseif entry and stonePrice(entry) <= funds then
				machineState.reserved = pressedStone

				if machineState.host and machineState.host.click then
					machineState.host.click()
				end
			else
				machineState.stones[pressedStone].deny = 0

				if machineState.host and machineState.host.locked then
					machineState.host.locked()
				end
			end
		end

		return true
	end

	local pressed = machineState.pressed

	machineState.pressed = nil

	if not pressed or machineState.phase ~= "idle" and machineState.phase ~= "enter" then
		return pressed ~= nil
	end

	if cardAt(machineLayout(machineState.ui), x, y) ~= pressed then
		return true
	end

	local entry = machineState.entries[pressed]

	if entry and entry.locked then
		entry.deny = 0

		if machineState.host and machineState.host.locked then
			machineState.host.locked()
		end

		return true
	end

	machineState.phase = "picked"
	machineState.picked = pressed
	machineState.pickT = 0

	if machineState.host and machineState.host.click then
		machineState.host.click()
	end

	return true
end

function machineSelect.padTargets(emit)
	if not machineState.active or machineState.phase == "leave" or machineState.phase == "picked" then
		return
	end

	if machineState.pick then
		local pLayout = pickLayout(machineState.ui)

		for i, cell in ipairs(pLayout.cells) do
			emit({
				id = "favcell" .. i,
				order = i,
				x = cell.x,
				y = cell.y,
				w = cell.w,
				h = cell.h,
				fx = cell.x + cell.w * 0.5,
				fy = cell.y + cell.h * 0.5
			})
		end

		for j, box in ipairs({
			pLayout.prev,
			pLayout.next
		}) do
			if box then
				emit({
					id = "favpage" .. j,
					order = #pLayout.cells + j,
					x = box.x,
					y = box.y,
					w = box.w,
					h = box.h,
					fx = box.x + box.w * 0.5,
					fy = box.y + box.h * 0.5
				})
			end
		end

		return
	end

	local layout = machineLayout(machineState.ui)

	for i, rect in ipairs(layout.favs or {}) do
		if favReady(i) then
			emit({
				id = "fav" .. i,
				order = #layout.cards + i,
				x = rect.x,
				y = rect.y,
				w = rect.w,
				h = rect.h,
				fx = rect.x + STONE_CX,
				fy = rect.y + STONE_CY
			})
		end
	end

	for i, rect in ipairs(layout.cards) do
		emit({
			id = "machine" .. i,
			order = i,
			x = rect.x,
			y = rect.y,
			w = rect.w,
			h = rect.h,
			fx = rect.x + rect.w * 0.5,
			fy = rect.y + rect.h * 0.5
		})
	end

	if machineSelect.showsStones() then
		for i, rect in ipairs(layout.slots) do
			if stoneReady(i) then
				emit({
					id = "stone" .. i,
					order = #layout.cards + #(layout.favs or {}) + i,
					x = rect.x,
					y = rect.y,
					w = rect.w,
					h = rect.h,
					fx = rect.x + STONE_CX,
					fy = rect.y + STONE_CY
				})
			end
		end
	end
end

function machineSelect.drawFavoriteMark(def, x, y, w)
	if not def or not def.key or not require("src.game.cores").isPickup(def.key) then
		return
	end

	if rawget(_G, "GameEditionMode") == "demo" then
		return
	end

	drawPickupMark(x, y, w)
end

function machineSelect.draw(ui, unused, tipUi)
	if not machineState.active then
		return
	end

	machineState.ui = ui or machineState.ui

	local tipFont = tipUi and tipUi.font
	local layout = machineLayout(ui)
	local g = love.graphics

	g.push("all")

	local appear = popEase((machineState.t or 0) / 0.3)

	if machineState.phase == "leave" then
		appear = 1 - popEase((machineState.t or 0) / 0.25)
	end

	drawTitleImage(320, 25 - (1 - appear) * 40, appear)

	local langCode = _G.currentGameLang or "ko"

	for i, card in ipairs(layout.cards) do
		local entry = machineState.entries[i]

		if popEase(entry.pop or 0) > 0.01 then
			local pop = entry.pop or 0
			local bounce = 1 + math.exp(-4 * pop) * 0.4 * math.sin(pop * 15)
			local hoverScale = (1 + 0.08 * (entry.hover or 0)) * (1 - 0.1 * (entry.press or 0))
			local sx = hoverScale * (2 - bounce) -- [?] 原始还有一个未绑定的基础缩放因子(疑为 1)
			local sy = hoverScale * bounce
			local cx = card.x + card.w * 0.5
			local cy = card.y + card.h * 0.5
			local shake = 0

			if entry.deny then
				shake = math.sin(entry.deny * 13 * math.pi * 2) * DENY_AMP * (1 - math.min(1, entry.deny / DENY_DUR))
			end

			g.push()
			g.translate(cx + shake, cy)
			g.scale(sx, sy)
			g.translate(-cx, -cy)

			local img = machineArt("card_" .. entry.id, MACHINE_DIR .. "card_" .. entry.id .. ".png")

			if entry.locked then
				g.setColor(0.6, 0.6, 0.6, 1)
			else
				g.setColor(1, 1, 1, 1)
			end

			if img then
				g.draw(img, card.x, card.y, 0, MACHINE_SCALE, MACHINE_SCALE)
			end

			if entry.locked and machineArt("lock", LOCK_ICON) then
				local lock = machineArt("lock", LOCK_ICON)
				local lw, lh = lock:getDimensions()
				local pos = LOCK_POS[entry.id] or {
					math.floor(card.w / MACHINE_SCALE / 2),
					math.floor(card.h / MACHINE_SCALE / 2)
				}

				g.setColor(1, 1, 1, 1)
				g.draw(lock, card.x + (pos[1] - lw / 2) * MACHINE_SCALE, card.y + (pos[2] - lh / 2) * MACHINE_SCALE, 0, MACHINE_SCALE, MACHINE_SCALE)
			end

			g.pop()

			local centre = entry.locked and drawnCentre(MACHINE_DIR .. "card_" .. entry.id .. ".png")
			local yScale = MACHINE_SCALE * math.abs(sy)
			local topOff = (centre and centre.top or 0) * yScale

			card.drawn = {
				x = cx + shake - card.w * math.abs(sx) * 0.5,
				y = cy - card.h * math.abs(sy) * 0.5 + topOff,
				w = card.w * math.abs(sx),
				h = (centre and centre.bottom and (centre.bottom + 1) * yScale or card.h * math.abs(sy)) - topOff
			}
		end
	end

	if machineSelect.showsStones() then
		drawOriginite(hostOriginite() - (machineState.reserved and stonePrice(reservedEntry()) or 0), appear)
	end

	if require("src.ui.upgrade").getOriginiteFont and require("src.ui.upgrade").getOriginiteFont() and layout.favGroup and machineSelect.showsStones() and #layout.slots > 0 then
		local font = require("src.ui.upgrade").getOriginiteFont()
		local stoneText = require("src.data.language").getText("upgrade_stoneshop_name", langCode)
		local groups = {
			{
				key = "fav",
				rect = layout.favGroup,
				text = require("src.data.language").getText("upgrade_corefav_name", langCode)
			},
			{
				key = "stone",
				rect = layout.stones,
				text = stoneText
			}
		}

		for _, group in ipairs(groups) do
			local nameA = machineSmooth(machineState.names and machineState.names[group.key] or 0)

			if nameA > 0.001 then
				local _, inkH = textInk(font, group.text)
				local rect = group.rect
				local w = math.max(rect.w, font:getWidth(group.text))

				abyssDoors.drawCentred(font, 1, {
					group.text
				}, font:getHeight(), rect.x + math.floor((rect.w - w) / 2 + 0.5), rect.y - STONE_H - inkH + math.floor((1 - nameA) * STONE_CY + 0.5), w, inkH, {
					1,
					1,
					1,
					appear * nameA
				})
			end
		end
	end

	if machineSelect.showsStones() then
		local funds = hostOriginite()
		local liftPx = hoverStyle(ui)
		local now = love.timer.getTime()

		for i, rect in ipairs(layout.slots) do
			local entry = machineState.stones[i]
			local highlighted = machineState.reserved == i or isReservedSlot(i)
			local hover = isCarried(i) and 0 or entry.hover or 0

			if popEase(entry and entry.pop or 0) > 0.01 then
				local lift = math.floor(liftPx * math.max(hover, highlighted and 1 or 0) + 0.5)
				local sx = rect.x + denyOffset(entry)
				local sy = rect.y - lift

				rect.lift = lift

				local pop = entry.pop or 0

				if pop >= 1.2 then
					drawStoneSlot(ui, i, sx, sy, hover, funds, highlighted)
				else
					local bounce = 1 + math.exp(-4 * pop) * 0.4 * math.sin(pop * 15)
					local cx = rect.x + rect.w * 0.5
					local cy = rect.y + rect.h * 0.5

					g.push()
					g.translate(cx, cy)
					g.scale(2 - bounce, bounce) -- [?] 原始含未绑定的基础缩放因子(疑为 1)
					g.translate(-cx, -cy)
					drawStoneSlot(ui, i, sx, sy, hover, funds, highlighted)
					g.pop()
				end
			end
		end
	end

	local liftPx = hoverStyle(ui)

	for i, rect in ipairs(layout.favs or {}) do
		local fav = machineState.favs[i]

		if popEase(fav and fav.pop or 0) > 0.01 then
			local lift = math.floor(liftPx * math.max(fav.hover or 0, machineState.pick and machineState.pick.slot == i and 1 or 0) + 0.5)

			rect.lift = lift

			local fx = rect.x
			local fy = rect.y - lift
			local pop = fav.pop or 0

			if pop < 1.2 then
				local bounce = 1 + math.exp(-4 * pop) * 0.4 * math.sin(pop * 15)
				local cx = rect.x + rect.w * 0.5
				local cy = rect.y + rect.h * 0.5

				g.push()
				g.translate(cx, cy)
				g.scale(2 - bounce, bounce) -- [?] 同上
				g.translate(-cx, -cy)
				drawFavSlot(ui, i, fx, fy, fav.hover or 0)
				g.pop()
			else
				drawFavSlot(ui, i, fx, fy, fav.hover or 0)
			end
		end
	end

	local now = love.timer.getTime()
	local hoverStone = machineState.hoverStone
	local hoverFav = machineState.hoverFav

	if machineState.pick then
		require("src.ui.effects").stone_tooltip.clear(machineState)
	elseif hoverFav and (machineState.phase == "idle" or machineState.phase == "enter") then
		local a, yOff = require("src.ui.effects").stone_tooltip.appear(machineState, "fav" .. hoverFav, now)
		local def = favDefAt(hoverFav)

		drawFavTip(ui, layout.favs[hoverFav], def and favTipLines(ui, def, favIsOn(hoverFav) and "on" or "off") or emptyFavTip(), a or 1, yOff)
	elseif hoverStone and offerEntry(hoverStone) and (machineState.phase == "idle" or machineState.phase == "enter") then
		local a, yOff = require("src.ui.effects").stone_tooltip.appear(machineState, "shop" .. hoverStone, now)

		drawStoneTip(ui, layout.slots[hoverStone], hoverStone, a or 1, yOff, hostOriginite())
	else
		require("src.ui.effects").stone_tooltip.clear(machineState)
	end

	if machineState.pick then
		local pLayout = pickLayout(ui)

		if pLayout then
			drawPicker(ui, pLayout, 1)
		end
	end

	local hoverEntry = machineState.hoverCard and machineState.entries[machineState.hoverCard]
	local hoverRect = machineState.hoverCard and layout.cards[machineState.hoverCard]

	if machineState.hoverCard and hoverRect and hoverEntry and hoverEntry.locked and hoverRect.drawn and tipUi and tipUi.lockedHint and not machineState.pick and (machineState.phase == "idle" or machineState.phase == "enter") then
		tipUi.lockedHint(ui, hoverRect.drawn, require("src.data.language").getText("machine_locked_upgrade_hint", langCode), appear, true)
	end

	g.pop()
end

end

-- mode_select: 模式选择界面(多种布局外观 A/I/J/K/L)
local modeSelect

do
local modeState = {
	phase = "closed",
	look = "A",
	active = false,
	entries = {}
}
local SWAP_IN = 0.56 -- [?] 旧行入场时长相关
local LOOK_B_DUR = 0.3 -- [?]
local BACK_Y = 60
local RETURN_DUR = 0.45
local OUT_DUR = 0.4
local MODE_DIR = "src/sprites/mainmenu/modeselect/"
local MENU_DIR = "src/sprites/mainmenu/"
local modeImages = {}

local function modeClamp(v, lo, hi)
	if v < lo then
		return lo
	elseif hi < v then
		return hi
	end

	return v
end

local function modeLerp(a, b, t)
	return a + (b - a) * modeClamp(t, 0, 1)
end

local function modeSmooth(t)
	t = modeClamp(t, 0, 1)

	return t * t * (3 - 2 * t)
end

local function modeEaseOutCubic(t)
	if modeClamp(t, 0, 1) < 0.5 then
		return 4 * t * t * t
	end

	local u = -2 * t + 2

	return 1 - u * u * u / 2
end

local function modeEaseOutBack(t)
	local c1 = 1.4
	local u = modeClamp(t, 0, 1) - 1

	return 1 + (c1 + 1) * u * u * u + c1 * u * u
end

local function pointInRect2(rect, x, y)
	return rect and rect.x <= x and x < rect.x + rect.w and rect.y <= y and y < rect.y + rect.h
end

local function modeLoadImage(path, wantData)
	if not love.graphics or not love.graphics.newImage then
		return nil
	end

	local ok, img = pcall(love.graphics.newImage, path)

	if not ok or not img then
		return nil
	end

	img:setFilter("nearest", "nearest")

	local data = nil

	if wantData and love.image then
		local ok2, data2 = pcall(love.image.newImageData, path)

		if ok2 then
			data = data2
		end
	end

	return img, data
end

local function modeArt(key, wantData)
	if modeImages[key] == nil then
		local img, data = modeLoadImage(key, wantData)

		modeImages[key] = img and {
			img = img,
			data = data
		} or false
	end

	local entry = modeImages[key]

	if not entry then
		return nil
	end

	return entry.img, entry.data
end

local function langText(key)
	return require("src.data.language").getText(key, _G.currentGameLang or "ko")
end

local WORD_PATHS = {
	campaign = MODE_DIR .. "word_campaign.png",
	endless = MODE_DIR .. "word_endless.png"
}

local function wordImage(id)
	return modeArt(WORD_PATHS[id])
end

local function hostFn()
	return modeState.host or {}
end

local function menuAlpha()
	local h = hostFn()

	return h.menuAlpha and h.menuAlpha() or 0
end

local function resetEntries()
	modeState.entries = {}

	for i, id in ipairs(modeSelect.ORDER) do
		modeState.entries[i] = {
			hover = 0,
			shake = 0,
			dropV = 0,
			press = 0,
			drop = -260,
			lift = 0,
			pop = 0,
			id = id
		}
	end
end

local function panelRowY(i)
	if not modeState.panel then
		return nil
	end

	local panel = modeState.panel

	return math.floor(panel.startY + (i - 0.5) * panel.gap + panel.layoutBH / 2 + (panel.offY or 0))
end

local WORD_W = {
	campaign = 62,
	endless = 56
}
local STAGE_GAP = 52

local function stageLayout(ui, offY)
	local overlay = ui and ui.stageSelectOverlay and ui.stageSelectOverlay.stageCards or {}
	local scale = ui and ui.scale or 1
	local cardW = 91
	local cardH = 220
	local marginX = math.floor(math.min(64 * scale, 640 * 0.12) + 0.5)

	return {
		x0 = math.floor(marginX + (640 - marginX * 2 - (2 * cardW + STAGE_GAP)) * 0.5 + (overlay.offsetX or 0) * scale + 0.5),
		y0 = math.floor((offY or 0) + (360 - math.floor(math.min(220 * scale, 360 * 0.4) + 0.5) - math.floor(math.min(70 * scale, 360 * 0.14) + 0.5) - cardH) * 0.5 + (overlay.offsetY or 0) * scale + 0.5), -- [?] 原始 y0 还有一个未绑定的附加偏移(疑为 0)
		cardW = cardW,
		cardH = cardH,
		travel = math.min(268.8, cardW * 1.65 + STAGE_GAP + 36 * scale)
	}
end

local C_XS = { 214, 426 }
local C_W = 106
local C_Y = 60
local C_H1 = 96 -- [?]
local C_H2 = 40 -- [?]
local D_XS = { 170, 534 }
local D_Y = 104

local panelHelpers

local function entryRect(i, ui)
	local look = modeState.look

	if panelHelpers.rect and panelHelpers.rect[look] then
		return panelHelpers.rect[look](i)
	end

	if look == "A" then
		local rowY = panelRowY(i)

		if not rowY or not modeState.panel then
			return nil
		end

		local w = WORD_W[modeSelect.ORDER[i]] * 2
		local h = 24

		return {
			x = modeState.panel.cx - w / 2 - 8,
			y = rowY - h / 2 - 5,
			w = w + 16,
			h = h + 10,
			fx = modeState.panel.cx,
			fy = rowY
		}
	elseif look == "B" then
		local lay = stageLayout(ui, 0)
		local x = lay.x0 + (i - 1) * (lay.cardW + STAGE_GAP)

		return {
			x = x + 2,
			y = lay.y0 + 2,
			w = lay.cardW - 4,
			h = lay.cardH - 4,
			fx = x + lay.cardW / 2,
			fy = lay.y0 + 90
		}
	elseif look == "C" then
		return {
			x = C_XS[i] - C_W / 2,
			y = C_Y,
			w = C_W,
			h = C_H1 + 4 + C_H2,
			fx = C_XS[i],
			fy = C_Y + C_H1 / 2
		}
	else
		local w, h = 87, 43

		return {
			x = D_XS[i] - w / 2,
			y = D_Y,
			w = w,
			h = h,
			fx = D_XS[i],
			fy = D_Y + h / 2
		}
	end
end

local function zoneD(x, y)
	if y < 92 then
		return nil
	end

	if x < 284 then
		return 1
	end

	if x > 356 then
		return 2
	end

	return nil
end

local function hitEntry(x, y, ui)
	for i = 1, #modeSelect.ORDER do
		if pointInRect2(entryRect(i, ui), x, y) then
			return i
		end
	end

	if modeState.look == "D" then
		return zoneD(x, y)
	end

	return nil
end

local BACK_CX = 60

local function backRect()
	local s = modeState.back and modeState.back.scale or 0.9
	local w = 44 * s
	local h = 48 * s

	return {
		x = BACK_CX - w / 2,
		y = BACK_Y - h / 2,
		w = w,
		h = h
	}
end

local function inputOpen()
	if not modeState.active then
		return false
	end

	if modeState.phase == "idle" then
		return true
	end

	if modeState.phase == "enter" then
		return modeState.t > 0.15
	end

	return false
end

local function springStep(pos, vel, target, stiffness, damping, dt)
	vel = modeClamp((vel + (target - pos) * stiffness * dt) * math.exp(-damping * dt), -2600, 2600)
	pos = pos + vel * dt

	if math.abs(target - pos) < 0.5 and math.abs(vel) < 10 then
		vel = 0
		pos = target
	end

	return pos, vel
end

local function drawLockedHint(ui, rect, alpha, font)
	if not modeState.hoverIdx or not modeSelect.isLocked(modeSelect.ORDER[modeState.hoverIdx]) then
		return
	end

	if not rect or not alpha or alpha <= 0.02 then
		return
	end

	local pad = 7
	local text = require("src.game.endless").isEditionLocked() and langText("menu_full_version_locked_hint") or langText("menu_mode_endless_locked_hint")

	font = font or love.graphics.getFont()

	local prevFont = love.graphics.getFont()
	local g = love.graphics

	g.setFont(font)
	local w = math.ceil(font:getWidth(text) + pad * 2)
	local h = math.ceil(font:getHeight() + pad * 2)
	local x = math.floor(rect.x + rect.w * 0.5 - w * 0.5 + 0.5)

	if x < 8 then
		x = 8
	end

	if x + w > 632 then
		x = 632 - w
	end

	local y = math.floor(rect.y + rect.h + 8 + 0.5)

	if y + h > 352 then
		y = math.floor(rect.y - h - 8 + 0.5)
	end

	local bg = {
		0.06,
		0.05,
		0.08,
		0.92 * math.min(1, alpha)
	}

	if ui and ui.tooltip and ui.tooltip.drawPixelRoundedRect then
		ui.tooltip:drawPixelRoundedRect(x, y, w, h, bg, bg)
	else
		g.setColor(bg)
		g.rectangle("fill", x, y, w, h)
	end

	g.setColor(0.95, 0.9, 0.78, alpha)
	g.print(text, x + pad, y + pad - 1)
	g.setFont(prevFont)
end

local function drawBackButton(back)
	local img = modeArt(MENU_DIR .. "backbutton.png")

	if not back or not img or (back.alpha or 0) < 0.002 then
		return
	end

	local s = back.drawScale or back.scale or 0.9
	local g = love.graphics

	g.setColor(1, 1, 1, modeClamp(back.alpha, 0, 1))
	g.draw(img, BACK_CX, BACK_Y, 0, s, s, img:getWidth() / 2, img:getHeight() / 2)
end

local function drawModeTitle(y, alpha)
	if not modeArt(MODE_DIR .. "modetitle.png") or alpha <= 0.002 then
		return
	end

	local img = modeArt(MODE_DIR .. "modetitle.png")
	local g = love.graphics

	g.setColor(1, 1, 1, alpha)
	g.draw(img, math.floor(320 - img:getWidth() / 2 + 0.5), math.floor(y + 0.5))
end

local function shakeOffset(entry)
	if (entry and entry.shake or 0) <= 0 then
		return 0
	end

	local t = 0.28 - entry.shake

	return math.sin(t * 58) * 2.5 * (1 - math.min(1, t / 0.28))
end

local function withScale(x, y, sx, sy, fn)
	local g = love.graphics

	g.push()
	g.translate(x, y)
	g.scale(sx, sy)
	g.translate(-x, -y)
	fn()
	g.pop()
end

local FIT_OUTLINE = {
	0.12941176470588237,
	0.10196078431372549,
	0.1411764705882353
}

local function drawFitText(fit, x, y, w, h, color, alpha)
	local textFit = require("src.ui.widgets").text_fit
	local scale = math.max(1, math.floor((fit.scale or 1) + 0.5))
	local g = love.graphics

	g.setColor(FIT_OUTLINE[1], FIT_OUTLINE[2], FIT_OUTLINE[3], alpha)

	for _, off in ipairs({
		{ -1, 0 },
		{ 1, 0 },
		{ 0, -1 },
		{ 0, 1 },
		{ 1, 1 }
	}) do
		textFit.draw(fit, x + off[1] * scale, y + off[2] * scale, w, h, { align = "center" })
	end

	g.setColor(color[1], color[2], color[3], alpha)
	textFit.draw(fit, x, y, w, h, { align = "center" })
end

local function drawLockIcon(x, y, alpha)
	if not modeArt("src/sprites/icons/stoneicon/000lock.png") then
		return
	end

	local img = modeArt("src/sprites/icons/stoneicon/000lock.png")

	love.graphics.setColor(1, 1, 1, alpha or 1)
	love.graphics.draw(img, math.floor(x + 0.5), math.floor(y + 0.5), 0, 2, 2)
end

local function oldRowVis(i)
	local v = modeClamp(((modeState.swap or 0) * 0.36 - 0.12 - (i - 1) * 0.05) / 0.14, 0, 1)

	if v <= 0 then
		return 0
	end

	return modeSmooth(v) -- [?] 原始为 uv2(值),另一候选是 modeEaseOutCubic
end

local function plateBands()
	if modeState.plateBands ~= nil then
		return modeState.plateBands or nil
	end

	local result = false

	if love.image and love.image.newImageData then
		local ok, data = pcall(love.image.newImageData, MENU_DIR .. "menubuttonbackground.png")

		if ok and data then
			local w = data:getWidth()
			local height = data:getHeight()

			local function rowsEqual(y1, y2)
				for x = 0, w - 1 do
					local r1, g1, b1, a1 = data:getPixel(x, y1)
					local r2, g2, b2, a2 = data:getPixel(x, y2)

					if r1 ~= r2 or g1 ~= g2 or b1 ~= b2 or a1 ~= a2 then
						return false
					end
				end

				return true
			end

			result = {
				cap = 0,
				h = height,
				runs = {}
			}

			local y = 0

			while y < height do
				local y2 = y

				while y2 + 1 < height and rowsEqual(y, y2 + 1) do
					y2 = y2 + 1
				end

				local cap = math.floor((y2 - y - 1) / 2) * 2

				if cap > 0 then
					result.runs[#result.runs + 1] = {
						a = y,
						b = y2,
						cap = cap
					}
					result.cap = result.cap + cap
				end

				y = y2 + 1
			end

			result.order = {}

			local taken = {}

			for i = 1, #result.runs do
				taken[i] = 0
			end

			for _ = 1, math.floor(result.cap / 2) do
				local best, bestScore = nil, nil

				for ri, run in ipairs(result.runs) do
					if taken[ri] * 2 < run.cap then
						local score = run.cap / (taken[ri] + 1)

						if not bestScore or bestScore < score then
							bestScore = score
							best = ri
						end
					end
				end

				taken[best] = taken[best] + 1
				result.order[#result.order + 1] = best
			end
		end
	end

	modeState.plateBands = result

	return result or nil
end

local function cardQuads(id, t)
	if not modeArt(MODE_DIR .. "card_" .. id .. ".png") then
		return nil
	end

	local img = modeArt(MODE_DIR .. "card_" .. id .. ".png")

	modeState.quads = modeState.quads or {}

	if not modeState.quads[id] then
		local quads = {}

		for f = 1, math.max(1, math.floor(img:getWidth() / 91)) do
			quads[f] = love.graphics.newQuad((f - 1) * 91, 0, 91, 220, img:getWidth(), img:getHeight())
		end

		modeState.quads[id] = quads
	end

	local quads = modeState.quads[id]

	return img, quads[math.floor(t / 0.17) % #quads + 1]
end

local function drawCardsB(ui, wy)
	local lay = stageLayout(ui, wy)
	local cardImg = modeArt(MENU_DIR .. "stagecard.png")
	local slideX, slideA, slideS = modeSelect.slideState()
	local font = hostFn().font and hostFn().font()
	local textFit = require("src.ui.widgets").text_fit
	local overlay = ui and ui.stageSelectOverlay and ui.stageSelectOverlay.stage1Title or {}
	local now = love.timer.getTime()
	local g = love.graphics

	for i, entry in ipairs(modeState.entries) do
		local locked = modeSelect.isLocked(entry.id)
		local scale = (1 + 0.08 * (entry.hover or 0)) * (1 - 0.1 * (entry.press or 0)) * slideS
		local cx = lay.x0 + (i - 1) * (lay.cardW + STAGE_GAP) + lay.cardW / 2 + slideX * lay.travel + shakeOffset(entry)
		local cy = lay.y0 + lay.cardH / 2
		local img, quad = cardQuads(entry.id, now)
		local shader = nil

		if img then
			if locked and hostFn().lockedShader and hostFn().lockedShader() then
				shader = hostFn().lockedShader()

				g.setShader(shader)
				pcall(shader.send, shader, "time", now % 10000)
				pcall(shader.send, shader, "tintColor", {
					0.38,
					0.22,
					0.55,
					1
				})
			end

			g.setColor(1, 1, 1, slideA)
			g.draw(img, quad, cx, cy, 0, scale, scale, 45.5, 110)

			if shader then
				g.setShader()
			end
		end

		if cardImg then
			g.setColor(1, 1, 1, slideA)
			g.draw(cardImg, cx, cy, 0, scale, scale, cardImg:getWidth() / 2, cardImg:getHeight() / 2)
		end

		if font then
			local titleScale = tonumber(overlay.scale or 1.15) or 1.15
			local fit = textFit.fit(langText("menu_mode_" .. entry.id), 69, font, { -- [?] 标题文本键
				maxLines = 2,
				maxH = 20,
				scale = titleScale,
				steps = { 1 }
			})
			local fitW = fit.width or 0 -- [?]
			local halfH = font:getHeight() * titleScale * 0.5

			g.push()
			g.translate(math.floor(cx + 0.5), math.floor(cy + ((tonumber(overlay.yPx) or 194) - lay.cardH * 0.5) * scale + 0.5))
			g.scale(scale, scale)

			if locked then
				g.setColor(0.72, 0.7, 0.76, slideA)
			else
				g.setColor(1, 1, 1, slideA)
			end

			textFit.draw(fit, -math.floor(fitW * 0.5 + 0.5), math.floor(halfH - 11 + 0.5), fitW, 22, {
				align = "center",
				lineGap = 2,
				key = "mode_card:" .. entry.id
			})
			g.pop()
		end
	end
end

local function drawWindowC(ui)
	local wy = math.floor((modeState.wy or 0) + 0.5)
	local winImg = modeArt(MODE_DIR .. "stagewindow.png")
	local ropeImg = modeArt(MODE_DIR .. "stagewindowrope.png")
	local g = love.graphics
	local stageOn = hostFn().stageActive and hostFn().stageActive()

	if not stageOn then
		g.setColor(0, 0, 0, 0.65 * (1 - menuAlpha()))
		g.rectangle("fill", 0, 0, 640, 360)
		drawBackButton(modeState.back)

		if winImg then
			g.setColor(1, 1, 1, 1)
			g.draw(winImg, 0, wy)
		end
	end

	drawCardsB(ui, wy)

	local overlay = ui and ui.stageSelectOverlay and ui.stageSelectOverlay.title or {}

	if modeArt(MENU_DIR .. "modetitle.png") then
		local img = modeArt(MENU_DIR .. "modetitle.png")
		local a = 1

		if modeState.phase == "out" then
			a = 1 - modeSmooth(modeState.t / 0.25)
		elseif modeState.phase == "return" then
			a = modeSmooth(modeState.t / 0.35)
		end

		local s = tonumber(overlay.spriteScale or overlay.scale or 1) or 1

		g.setColor(1, 1, 1, a)
		g.draw(img, math.floor(320 + (overlay.offsetX or 0) + 0.5), math.floor(wy + math.floor((overlay.yFrac or 0.18) * 360 + 0.5) + (overlay.offsetY or 0) + 0.5), 0, s, s, img:getWidth() * 0.5, 0)
	end

	if not stageOn and ropeImg then -- [?] 原始条件为未绑定的 slot1(疑为 stageActive 结果)
		g.setColor(1, 1, 1, 1)
		g.draw(ropeImg, 0, wy + math.floor((ui and ui.pauseOverlay and ui.pauseOverlay.ropeYOffsetPx or 0) + 0.5))
	end

	if modeState.hoverIdx and inputOpen() then
		drawLockedHint(ui, entryRect(modeState.hoverIdx, ui), modeState.hint, hostFn().font and hostFn().font())
	end
end

local SCENES = {
	campaign = {
		{
			path = "src/sprites/units/ArcherMan/01Normal/01NormalArcherMan.png",
			dy = 0,
			dx = -38
		},
		{
			path = "src/sprites/units/Mage/01Normal/01NormalMage.png",
			dy = 0,
			dx = 38
		},
		{
			path = "src/sprites/units/SwordMan/01Normal/01NormalSwordMan.png",
			dy = 3,
			dx = 0
		}
	},
	endless = {
		{
			path = "src/sprites/enemy/Orcs/MiniOrc.png",
			dy = -9,
			dx = -26,
			back = true
		},
		{
			path = "src/sprites/enemy/Orcs/MiniGoblinThief.png",
			dy = -10,
			dx = 14,
			back = true
		},
		{
			path = "src/sprites/enemy/Orcs/MiniGoblin.png",
			dy = -8,
			dx = 44,
			back = true
		},
		{
			path = "src/sprites/enemy/Orcs/MiniGoblin.png",
			dy = 2,
			dx = -42
		},
		{
			path = "src/sprites/enemy/Orcs/MiniGoblinThief.png",
			dy = 3,
			dx = -6
		},
		{
			path = "src/sprites/enemy/Orcs/MiniGoblin.png",
			dy = 2,
			dx = 30
		}
	}
}

local function unitSprite(path)
	modeState.units = modeState.units or {}

	if modeState.units[path] == nil then
		local result = nil
		local img, data = modeLoadImage(path, true)

		if img then
			result = {
				cx = 16,
				foot = 28,
				img = img,
				quads = {}
			}

			for f = 1, 4 do
				result.quads[f] = love.graphics.newQuad((f - 1) * 32, 0, 32, 32, img:getWidth(), img:getHeight())
			end

			if data then
				local footRow = nil
				local minX = 32
				local maxX = -1

				for y = 31, 0, -1 do
					for x = 0, 31 do
						if select(4, data:getPixel(x, y)) > 0.05 then
							if footRow == nil then
								footRow = y
							end

							if y >= footRow - 2 then
								minX = math.min(minX, x)
								maxX = math.max(maxX, x)
							end
						end
					end
				end

				if footRow then
					result.foot = footRow + 1
				end

				if minX <= maxX then
					result.cx = (minX + maxX + 1) / 2
				end
			end
		else
			result = false
		end

		modeState.units[path] = result
	end

	return modeState.units[path] or nil
end

local function renderOutlineShader()
	local render = require("src.ui.render")

	return render.getImageOutlineShader and render.getImageOutlineShader()
end

local function drawUnit(sprite, x, y, flip, color, t, frameOff, outline)
	local frame = frameOff or 0
	local g = love.graphics

	g.setColor(0, 0, 0, 0.28 * (color[4] or 1))

	local ix = math.floor(x + 0.5)
	local iy = math.floor(y + 0.5)

	g.rectangle("fill", ix - 8, iy - 2, 16, 2)
	g.rectangle("fill", ix - 12, iy, 24, 2)
	g.rectangle("fill", ix - 8, iy + 2, 16, 2)
	g.setColor(color[1], color[2], color[3], color[4] or 1)

	local quadIdx = math.floor(t / 0.15 + frame) % 4 + 1
	local sx = flip and -2 or 2

	g.draw(sprite.img, sprite.quads[quadIdx], ix, iy + 2, 0, sx, 2, sprite.cx, sprite.foot)

	if outline and renderOutlineShader() then
		local shader = renderOutlineShader()

		g.setShader(shader)
		shader:send("texelStep", {
			1 / sprite.img:getWidth(),
			1 / sprite.img:getHeight()
		})
		shader:send("outlineColor", {
			0.9294117647058824,
			0.9019607843137255,
			0.9529411764705882,
			color[4] or 1
		})
		shader:send("threshold", 0.01)
		shader:send("radiusPx", 1)
		g.setColor(1, 1, 1, color[4] or 1)
		g.draw(sprite.img, sprite.quads[quadIdx], ix, iy + 2, 0, sx, 2, sprite.cx, sprite.foot)
		g.setShader(love.graphics.getShader())
	end
end

local function drawScenePanel(id, x, y, w, h, brightness)
	local g = love.graphics

	g.setColor(0.3843137254901961, 0.3333333333333333, 0.396078431372549, 1)
	g.rectangle("fill", x + 4, y, w - 8, h)
	g.rectangle("fill", x, y + 4, w, h - 8)
	g.rectangle("fill", x + 2, y + 2, w - 4, h - 4)
	g.setColor(0.12941176470588237, 0.09803921568627451, 0.13333333333333333, 1)
	g.rectangle("fill", x + 4, y + 4, w - 8, h - 8)

	if modeArt(MODE_DIR .. "scene_" .. id .. ".png") then
		local img = modeArt(MODE_DIR .. "scene_" .. id .. ".png")

		g.setColor(brightness, brightness, brightness, 1)
		g.draw(img, x + 6, y + 6, 0, 2, 2)
	end
end

local function popEase2(t)
	if t <= 0 then
		return 0
	end

	return 1 - math.exp(-6.5 * t) * math.cos(2.5 * math.pi * t)
end

local A_XS = { 160, 480 }
local A_PANEL_W = 296 -- [?]
local A_CY = 176 -- [?]

local function drawCardsA(ui)
	local g = love.graphics

	g.setColor(0, 0, 0, 0.65 * (1 - menuAlpha()))
	g.rectangle("fill", 0, 0, 640, 360)
	drawBackButton(modeState.back)
	drawModeTitle(25 - (1 - (modeState.title or 0)) * 40, modeState.title or 0)

	local font = hostFn().font and hostFn().font()
	local textFit = require("src.ui.widgets").text_fit
	local langCode = _G.currentGameLang or "ko"
	local now = love.timer.getTime()

	for i, entry in ipairs(modeState.entries) do
		if popEase2(modeClamp((entry.pop or 0) / 0.8, 0, 1.5)) > 0.01 then
			local locked = modeSelect.isLocked(entry.id)
			local cx = A_XS[i] + shakeOffset(entry)
			local panelX = cx - A_PANEL_W / 2
			local panelY = A_CY - 148 -- [?] 面板高的一半(疑为 148)
			local scale = (1 + 0.05 * (entry.hover or 0)) * (1 - 0.06 * (entry.press or 0))

			withScale(cx, A_CY, scale, scale, function()
				drawScenePanel(entry.id, panelX, panelY, A_PANEL_W, 296, locked and 0.55 or 1)

				local baseY = panelY + 6 + 74
				local scene = SCENES[entry.id] or {}
				local isEndless = entry.id == "endless"

				for pass = 1, 2 do
					for _, unit in ipairs(scene) do
						if (pass == 1) == (unit.back == true) then
							local sprite = unitSprite(unit.path)

							if sprite then
								local bright = unit.back and 0.55 or 1

								if locked then
									bright = bright * 0.5
								end

								drawUnit(sprite, cx + unit.dx, baseY + unit.dy, isEndless, {
									bright,
									bright,
									bright,
									1
								}, now, i * 0.37, modeState.hoverIdx == i and not locked and modeState.phase ~= "picked")
							end
						end
					end
				end

				if locked then
					drawLockIcon(cx - 26, panelY + 296 - 28, 1)
				end

				if font then
					local fit = textFit.fit(langText("menu_mode_" .. entry.id), 164, font, { -- [?] 标题文本键
						allowSmall = false,
						maxLines = 2,
						scale = 2,
						maxH = 40, -- [?]
						lang = langCode
					})

					if fit.scroll then
						fit = textFit.fit(langText("menu_mode_" .. entry.id), 164, font, {
							scale = 2,
							maxLines = 2,
							steps = { 1 },
							maxH = 40, -- [?]
							lang = langCode
						})
					end

					local capH = #fit.lines > 1 and 40 or 26 -- [?] uv18(疑为 40)

					entry.capH = capH

					drawFitText(fit, cx - 82, panelY + 296 + 4, 164, capH, locked and {
						FIT_OUTLINE[1] * 0.7,
						FIT_OUTLINE[2] * 0.7,
						FIT_OUTLINE[3] * 0.7
					} or {
						0.7254901960784313,
						0.7529411764705882,
						0.803921568627451
					}, 1)
				end
			end)
		end
	end

	if modeState.hoverIdx and inputOpen() then
		local entry = modeState.entries[modeState.hoverIdx]
		local rect = entryRect(modeState.hoverIdx, ui)

		if rect and entry then
			rect.h = 296 + 4 + (entry.capH or 26) -- [?] 与原始 slot5.h 赋值对应
		end

		drawLockedHint(ui, rect, modeState.hint, font)
	end
end

local function drawRope(x, topY, botY, alpha)
	if not modeArt(MODE_DIR .. "stagewindowrope.png") then
		return
	end

	local img = modeArt(MODE_DIR .. "stagewindowrope.png")

	modeState.ropeQuad = modeState.ropeQuad or love.graphics.newQuad(172, 0, 4, 56, img:getWidth(), img:getHeight())

	local g = love.graphics

	g.setColor(1, 1, 1, alpha)

	local y = botY

	while topY < y do
		local seg = math.min(56, y - topY)
		local quad = modeState.ropeQuad

		if seg < 56 then
			quad = love.graphics.newQuad(172, 56 - seg, 4, seg, img:getWidth(), img:getHeight())
		end

		g.draw(img, quad, math.floor(x + 0.5), math.floor(y - seg + 0.5))
		y = y - 56
	end
end

local function drawDim(alpha)
	local left = (modeState.dimL or 0) * alpha
	local right = (modeState.dimR or 0) * alpha

	if left < 0.003 and right < 0.003 then
		return
	end

	modeState.dimMesh = modeState.dimMesh or love.graphics.newMesh(4, "fan", "stream")

	local mesh = modeState.dimMesh

	mesh:setVertices({
		{ 250, 0, 0, 0, 0, 0, 0, left },
		{ 390, 0, 0, 0, 0, 0, 0, right },
		{ 390, 360, 0, 0, 0, 0, 0, right },
		{ 250, 360, 0, 0, 0, 0, 0, left }
	})

	local g = love.graphics

	g.setColor(0, 0, 0, left)
	g.rectangle("fill", 0, 0, 250, 360)
	g.setColor(0, 0, 0, right)
	g.rectangle("fill", 390, 0, 250, 360)
	g.setColor(1, 1, 1, 1)
	g.draw(mesh)
end

local D_TOP = 140 -- [?]

local function drawSignsD(ui)
	drawDim(1 - menuAlpha())
	drawBackButton(modeState.back)
	drawModeTitle(25 - (1 - (modeState.title or 0)) * 40, modeState.title or 0)

	local signImg = modeArt(MODE_DIR .. "sign.png")
	local font = hostFn().font and hostFn().font()
	local textFit = require("src.ui.widgets").text_fit
	local langCode = _G.currentGameLang or "ko"
	local g = love.graphics

	for i, entry in ipairs(modeState.entries) do
		local locked = modeSelect.isLocked(entry.id)
		local signW = signImg and signImg:getWidth() or 87
		local signH = signImg and signImg:getHeight() or 43
		local cx = D_XS[i] + shakeOffset(entry)
		local topY = D_TOP + (entry.drop or 0) - 2 * (entry.lift or 0)
		local baseY = math.floor(topY + 0.5)

		if baseY + signH > -4 then
			local scale = (1 + 0.06 * (entry.hover or 0)) * (1 - 0.06 * (entry.press or 0))

			drawRope(cx - signW / 2 + 9, -8, baseY + 4, 1)
			drawRope(cx + signW / 2 - 13, -8, baseY + 4, 1)
			withScale(cx, baseY + signH / 2, scale, scale, function()
				if signImg then
					g.setColor(1, 1, 1, 1)
					g.draw(signImg, math.floor(cx - signW / 2 + 0.5), baseY)
				end

				if font then
					local fit = textFit.fit(langText("menu_mode_" .. entry.id), signW - 16, font, { -- [?] 标题文本键
						scale = 1.15,
						maxLines = 2,
						maxH = 24,
						steps = { 1 },
						lang = langCode
					})

					if not locked then
						g.setColor(1, 1, 1, 1)
					else
						g.setColor(0.72, 0.7, 0.76, 1)
					end

					textFit.draw(fit, math.floor(cx - signW / 2 + 8 + 0.5), baseY + 6, signW - 16, 26, {
						align = "center",
						lineGap = 2,
						key = "mode_sign:" .. entry.id
					})
				end

				if locked then
					drawLockIcon(cx + signW / 2 - 20, baseY + signH - 18, 1)
				end
			end)
		end
	end

	if modeState.hoverIdx and inputOpen() then
		drawLockedHint(ui, entryRect(modeState.hoverIdx, ui), modeState.hint, font)
	end
end

local I_Y = 318
local K_Y = 165 -- [?]
local BTN_W = 176
local BTN_H = 40
local B_XS = { 244, 396 }
local B_Y = 96
local K_XS = { 210, 430 }
local DIAMOND_DARK = {
	0.12941176470588237,
	0.10196078431372549,
	0.1411764705882353
}
local DIAMOND_MID = {
	0.39215686274509803,
	0.3333333333333333,
	0.5215686274509804
}
local DIAMOND_LIGHT = {
	0.7254901960784313,
	0.7529411764705882,
	0.803921568627451
}

local function lockedDim(id, alpha)
	return modeSelect.isLocked(id) and alpha * 0.55 or alpha
end

panelHelpers = {
	inPlace = function(look)
		return look == "A" or look == "I" or look == "K" or look == "L"
	end,
	fadePlate = function(img, cx, cy)
		local r, g, b, a = love.graphics.getColor()
		local fade = 1 - modeSmooth(modeState.swap or 0)

		if fade <= 0.002 then
			return
		end

		love.graphics.setColor(r, g, b, a * fade)
		love.graphics.draw(img, cx - math.floor(img:getWidth() / 2), cy - math.floor(img:getHeight() / 2))
		love.graphics.setColor(r, g, b, a)
	end,
	plateMid = function()
		if not modeState.panel then
			return nil
		end

		local panel = modeState.panel

		return panel.cx, math.floor((math.floor(panel.startY + panel.layoutBH / 2 + (panel.offY or 0)) + math.floor(panel.startY + 2 * panel.gap + panel.layoutBH / 2 + (panel.offY or 0))) / 2 + (panel.plateOffY or 0) + 0.5)
	end,
	word = function(id, cx, cy, entry, alpha, scaleMul)
		if not wordImage(id) then
			return 0
		end

		local img = wordImage(id)
		local w = img:getWidth()
		local h = img:getHeight()
		local sx = 2 * (1 + 0.1304347826086958 * (entry.hover or 0)) * (1 - 0.08695652173913038 * (entry.press or 0))

		love.graphics.setColor(1, 1, 1, alpha)
		love.graphics.draw(img, math.floor(cx + 0.5), math.floor(cy + 0.5), 0, sx, sx * (scaleMul or 1), math.floor(w / 2), math.floor(h / 2))

		return w * sx / 2
	end,
	markers = function(cx, cy, halfW, vis, alpha)
		if vis <= 0.02 then
			return
		end

		if not modeArt(MENU_DIR .. "playbutton.png") then
			return
		end

		local img = modeArt(MENU_DIR .. "playbutton.png")

		modeState.arrowQ = modeState.arrowQ or love.graphics.newQuad(0, 0, 9, 12, img:getWidth(), img:getHeight())

		local off = 8 + math.floor((1 - vis) * 8 + 0.5)
		local y = math.floor(cy - 12 + 0.5)
		local g = love.graphics

		g.setColor(1, 1, 1, alpha * vis)
		g.draw(img, modeState.arrowQ, math.floor(cx - halfW - off - 18 + 0.5), y, 0, 2, 2)
		g.draw(img, modeState.arrowQ, math.floor(cx + halfW + off + 18 + 0.5), y, 0, -2, 2)
	end,
	rectI = function(i)
		return {
			w = 220,
			h = 190,
			y = 150,
			x = A_XS[i] - 110,
			fx = A_XS[i],
			fy = 318 -- [?]
		}
	end,
	sideDim = function(alpha)
		local left = (modeState.dimL or 0) * alpha
		local right = (modeState.dimR or 0) * alpha

		if left < 0.003 and right < 0.003 then
			return
		end

		local xs = { 0, 250, 390, 640 }
		local ys = { 96, 150, 360 }
		local falls = { 0, 1, 1 }

		local function vertex(xi, yi)
			return {
				xs[xi],
				ys[yi],
				0,
				0,
				0,
				0,
				0,
				(xi <= 2 and left or right) * falls[yi]
			}
		end

		local verts = {}

		for xi = 1, 3 do
			for yi = 1, 2 do
				local v1 = vertex(xi, yi)
				local v2 = vertex(xi + 1, yi + 1)

				verts[#verts + 1] = v1
				verts[#verts + 1] = vertex(xi + 1, yi)
				verts[#verts + 1] = v2
				verts[#verts + 1] = v1
				verts[#verts + 1] = v2
				verts[#verts + 1] = vertex(xi, yi + 1)
			end
		end

		modeState.sideMesh = modeState.sideMesh or love.graphics.newMesh(36, "triangles", "stream")
		modeState.sideMesh:setVertices(verts)
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(modeState.sideMesh)
	end,
	drawI = function(alpha)
		panelHelpers.sideDim(alpha)

		for i, entry in ipairs(modeState.entries) do
			if oldRowVis(i) > 0.01 then
				local vis = oldRowVis(i)
				local cx = A_XS[i] + shakeOffset(entry)
				local halfW = panelHelpers.word(entry.id, cx, I_Y, entry, lockedDim(entry.id, alpha), vis)

				if not modeSelect.isLocked(entry.id) then
					panelHelpers.markers(cx, I_Y, halfW, entry.hover or 0, alpha * vis)
				end
			end
		end

		drawBackButton(modeState.back)

		if modeState.hoverIdx and inputOpen() then
			drawLockedHint(modeState.ui, {
				h = 28,
				w = 140,
				x = A_XS[modeState.hoverIdx] - 70,
				y = I_Y - 14
			}, modeState.hint * alpha, hostFn().font and hostFn().font())
		end
	end,
	rectJ = function(i)
		return {
			w = 91,
			h = 220,
			x = B_XS[i] - 45,
			y = B_Y,
			fx = B_XS[i],
			fy = B_Y + 90
		}
	end,
	drawJ = function(ui)
		local g = love.graphics

		g.setColor(0, 0, 0, 0.6 * (1 - menuAlpha()))
		g.rectangle("fill", 0, 0, 640, 360)
		drawBackButton(modeState.back)
		drawModeTitle(34 - (1 - (modeState.title or 0)) * 40, modeState.title or 0)

		local cardImg = modeArt(MENU_DIR .. "stagecard.png")
		local font = hostFn().font and hostFn().font()
		local textFit = require("src.ui.widgets").text_fit
		local overlay = ui and ui.stageSelectOverlay and ui.stageSelectOverlay.stage1Title or {}
		local now = love.timer.getTime()

		for i, entry in ipairs(modeState.entries) do
			local locked = modeSelect.isLocked(entry.id)
			local x = B_XS[i] - 45 + shakeOffset(entry)
			local y = math.floor(B_Y + (entry.drop or 0) - 4 * (entry.lift or 0) + 2 * (entry.press or 0) + 0.5)

			if y + 220 > -4 then
				local img, quad = cardQuads(entry.id, now)
				local shader = nil

				if (entry.hover or 0) > 0.02 and not locked and cardImg then
					shader = renderOutlineShader()
				end

				if shader then
					g.setShader(shader)
					shader:send("texelStep", {
						1 / cardImg:getWidth(),
						1 / cardImg:getHeight()
					})
					shader:send("outlineColor", {
						0.9294117647058824,
						0.9019607843137255,
						0.9529411764705882,
						entry.hover
					})
					shader:send("threshold", 0.01)
					shader:send("radiusPx", 1)
					g.setColor(1, 1, 1, entry.hover)
					g.draw(cardImg, x, y)
					g.setShader()
					shader = nil
				end

				if img then
					if locked and hostFn().lockedShader and hostFn().lockedShader() then
						shader = hostFn().lockedShader()

						g.setShader(shader)
						pcall(shader.send, shader, "time", now % 10000)
						pcall(shader.send, shader, "tintColor", {
							0.38,
							0.22,
							0.55,
							1
						})
					end

					g.setColor(1, 1, 1, 1)
					g.draw(img, quad, x, y)

					if shader then
						g.setShader()
					end
				end

				if cardImg then
					g.setColor(1, 1, 1, 1)
					g.draw(cardImg, x, y)
				end

				if locked then
					drawLockIcon(x + 45 - 16, y + 80, 1)
				end

				if font then
					local titleScale = tonumber(overlay.scale or 1.15) or 1.15
					local yPx = tonumber(overlay.yPx or 194) or 194
					local fit = textFit.fit(langText("menu_mode_" .. entry.id), 69, font, { -- [?] 标题文本键
						maxLines = 2,
						maxH = 20,
						scale = titleScale,
						steps = { 1 }
					})
					local fitW = 69
					local halfH = font:getHeight() * titleScale * 0.5

					if locked then
						g.setColor(0.72, 0.7, 0.76, 1)
					else
						g.setColor(1, 1, 1, 1)
					end

					textFit.draw(fit, math.floor(x + 45.5 - fitW * 0.5 + 0.5), math.floor(y + yPx + halfH - 11 + 0.5), fitW, 22, {
						align = "center",
						lineGap = 2,
						key = "mode_j:" .. entry.id
					})
				end
			end
		end

		if modeState.hoverIdx and inputOpen() then
			drawLockedHint(ui, panelHelpers.rectJ(modeState.hoverIdx), modeState.hint, font)
		end
	end,
	rectK = function(i)
		return {
			w = 148,
			h = 36,
			x = K_XS[i] - 74,
			y = K_Y - 18,
			fx = K_XS[i],
			fy = K_Y
		}
	end,
	band = function(cy, h, alpha)
		if alpha <= 0.002 then
			return
		end

		local xs = { 70, 190, 450, 570 }
		local ys = {
			cy - h / 2,
			cy - h / 2 + 10,
			cy + h / 2 - 10,
			cy + h / 2
		}
		local fall = { 0, 1, 1, 0 }
		local peak = 0.5 * alpha

		local function vertex(xi, yi)
			return {
				xs[xi],
				ys[yi],
				0,
				0,
				0,
				0,
				0,
				peak * fall[xi] * fall[yi]
			}
		end

		local verts = {}

		for xi = 1, 3 do
			for yi = 1, 3 do
				local v1 = vertex(xi, yi)
				local v2 = vertex(xi + 1, yi + 1)

				verts[#verts + 1] = v1
				verts[#verts + 1] = vertex(xi + 1, yi)
				verts[#verts + 1] = v2
				verts[#verts + 1] = v1
				verts[#verts + 1] = v2
				verts[#verts + 1] = vertex(xi, yi + 1)
			end
		end

		modeState.bandMesh = modeState.bandMesh or love.graphics.newMesh(54, "triangles", "stream")
		modeState.bandMesh:setVertices(verts)
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(modeState.bandMesh)
	end,
	diamond = function(cx, cy, alpha)
		local g = love.graphics

		local function layer(color, rows)
			g.setColor(color[1], color[2], color[3], alpha)

			for _, r in ipairs(rows) do
				g.rectangle("fill", cx + r[1], cy + r[2], r[3], r[4])
			end
		end

		layer(DIAMOND_DARK, { -- [?] 三层颜色的对应顺序
			{ -2, -6, 4, 2 },
			{ -4, -4, 8, 2 },
			{ -6, -2, 12, 4 },
			{ -4, 2, 8, 2 },
			{ -2, 4, 4, 2 }
		})
		layer(DIAMOND_LIGHT, {
			{ -2, -4, 4, 2 },
			{ -4, -2, 8, 2 },
			{ -2, 2, 4, 2 }
		})
		layer(DIAMOND_MID, {
			{ 0, 0, 4, 2 },
			{ -4, 0, 4, 2 }
		})
	end,
	drawK = function(alpha)
		local vis = alpha * math.min(oldRowVis(1), oldRowVis(2))

		panelHelpers.band(K_Y, 52, vis)

		for i, entry in ipairs(modeState.entries) do
			if oldRowVis(i) > 0.01 then
				local cx = K_XS[i] + shakeOffset(entry)
				local halfW = panelHelpers.word(entry.id, cx, K_Y, entry, lockedDim(entry.id, alpha), oldRowVis(i))

				if not modeSelect.isLocked(entry.id) then
					panelHelpers.markers(cx, K_Y, halfW, entry.hover or 0, alpha * oldRowVis(i))
				end
			end
		end

		if vis > 0.01 then
			panelHelpers.diamond(320, K_Y, vis)
		end

		drawBackButton(modeState.back)

		if modeState.hoverIdx and inputOpen() then
			drawLockedHint(modeState.ui, panelHelpers.rectK(modeState.hoverIdx), modeState.hint * alpha, hostFn().font and hostFn().font())
		end
	end,
	rectL = function(i)
		local cx, cy = panelHelpers.plateMid()

		if not cx then
			return nil
		end

		local y = cy - 24 + (i - 1) * 48

		return {
			x = cx - BTN_W / 2,
			y = y - BTN_H / 2,
			w = BTN_W,
			h = BTN_H,
			fx = cx,
			fy = y
		}
	end,
	button = function(x, y, w, alpha, glow)
		if not modeArt(MENU_DIR .. "menubutton.png") then
			return
		end

		local img = modeArt(MENU_DIR .. "menubutton.png")
		local iw, ih = img:getWidth(), img:getHeight()

		modeState.btnQ = modeState.btnQ or {
			l = love.graphics.newQuad(0, 0, 10, ih, iw, ih),
			m = love.graphics.newQuad(44, 0, 1, ih, iw, ih),
			r = love.graphics.newQuad(iw - 10, 0, 10, ih, iw, ih)
		}

		local q = modeState.btnQ
		local g = love.graphics

		local function drawRow()
			g.draw(img, q.l, x, y)
			g.draw(img, q.m, x + 10, y, 0, w - 20, 1)
			g.draw(img, q.r, x + w - 10, y)
		end

		g.setColor(1, 1, 1, alpha)
		drawRow()

		if glow > 0.01 then
			g.setBlendMode("add")
			g.setColor(0.1 * glow, 0.09 * glow, 0.11 * glow, alpha)
			drawRow()
			g.setBlendMode("alpha")
		end
	end,
	drawL = function(alpha)
		local g = love.graphics

		for i, entry in ipairs(modeState.entries) do
			local rect = panelHelpers.rectL(i)
			local vis = oldRowVis(i)

			if rect and vis > 0.01 then
				local locked = modeSelect.isLocked(entry.id)
				local lift = math.floor(2 * (entry.lift or 0) + 0.5) - math.floor(2 * (entry.press or 0) + 0.5)
				local cx = rect.fx + shakeOffset(entry)
				local cy = rect.fy

				g.push()
				g.translate(0, cy)
				g.scale(1, vis)
				g.translate(0, -cy)
				panelHelpers.button(math.floor(cx - BTN_W / 2 + 0.5), rect.y - lift, BTN_W, locked and alpha * 0.75 or alpha, locked and 0 or entry.hover or 0)
				panelHelpers.word(entry.id, cx, cy - 2 - lift, locked and {
					hover = 0,
					press = 0
				} or entry, lockedDim(entry.id, alpha))
				g.pop()
			end
		end

		drawBackButton(modeState.back)

		if modeState.hoverIdx and inputOpen() then
			drawLockedHint(modeState.ui, panelHelpers.rectL(modeState.hoverIdx), modeState.hint * alpha, hostFn().font and hostFn().font())
		end
	end
}

panelHelpers.rect = {
	I = panelHelpers.rectI,
	J = panelHelpers.rectJ,
	K = panelHelpers.rectK,
	L = panelHelpers.rectL
}
panelHelpers.drawIn = {
	I = panelHelpers.drawI,
	K = panelHelpers.drawK,
	L = panelHelpers.drawL
}

modeSelect = {
	state = modeState,
	LOOKS = { "A", "I", "J", "K", "L" },
	ORDER = { "campaign", "endless" },
	PICK_HOLD = 0.14,
	isLocked = function(id)
		return id == "endless" and not require("src.game.endless").isUnlocked()
	end,
	look = function()
		return modeState.look
	end,
	isActive = function()
		return modeState.active == true
	end,
	isParked = function()
		return modeState.active == true and modeState.phase == "parked"
	end,
	isOpen = function()
		return modeState.active == true and modeState.phase ~= "parked"
	end,
	hidesMenu = function()
		return modeState.active == true and not panelHelpers.inPlace(modeState.look)
	end,
	inPlace = function(look)
		return panelHelpers.inPlace(look or modeState.look)
	end,
	reset = function()
		modeState.active = false
		modeState.phase = "closed"
		modeState.t = 0
		modeState.hoverIdx = nil
		modeState.pressed = nil
		modeState.onClosed = nil
		modeState.swap = 0
		modeState.plateT = 0
		modeState.plateTo = 0
		modeState.plateFrom = 0
		modeState.plateE = 0
		resetEntries()
	end,
	setLook = function(look)
		for _, l in ipairs(modeSelect.LOOKS) do
			if l == look then
				modeState.look = look
			end
		end
	end,
	open = function(host)
		modeState.active = true
		modeState.phase = "enter"
		modeState.t = 0
		modeState.host = host or modeState.host or {}
		resetEntries()
		modeState.onClosed = nil
		modeState.pressed = nil
		modeState.hoverIdx = nil
		modeState.back = {
			scale = 0.9,
			alpha = 0,
			pressed = false
		}
		modeState.hint = 0
		modeState.swap = 0
		modeState.plateT = 0
		modeState.plateTo = 0
		modeState.plateFrom = 0
		modeState.plateE = 0
		modeState.wv = 0
		modeState.wy = -360
		modeState.dropSfx = modeState.look == "B" and 0.2 or nil
		modeState.slide = 0
		modeState.dimR = 0
		modeState.dimL = 0
		modeState.title = 0
	end,
	park = function()
		if modeState.active then
			modeState.phase = "parked"
			modeState.t = 0
			modeState.pressed = nil
			modeState.hoverIdx = nil
		end
	end,
	resume = function()
		if not modeState.active then
			return
		end

		modeState.t = 0
		modeState.pressed = nil
		modeState.hoverIdx = nil

		if panelHelpers.inPlace(modeState.look) then
			modeState.phase = "idle"
		elseif modeState.look == "B" then
			modeState.phase = "return"
			modeState.slide = -1
			modeState.wv = 0
			modeState.wy = 0

			if modeState.back then
				modeState.back.alpha = 1
			end
		else
			modeState.phase = "enter"

			for _, entry in ipairs(modeState.entries) do
				entry.pop = 0
				entry.drop = -260
				entry.dropV = 0
			end

			modeState.title = 0
		end
	end,
	close = function(cb)
		if not modeState.active or modeState.phase == "leave" or modeState.phase == "parked" then
			return false
		end

		modeState.phase = "leave"
		modeState.t = 0
		modeState.onClosed = cb
		modeState.pressed = nil
		modeState.hoverIdx = nil

		if modeState.look == "B" and hostFn().up then
			hostFn().up()
		end

		return true
	end,
	setPanel = function(panel)
		modeState.panel = panel
	end,
	update = function(dt, mx, my, ui)
		if not modeState.active then
			return nil
		end

		modeState.ui = ui
		modeState.t = (modeState.t or 0) + dt

		local phase = modeState.phase

		my = my or -9999
		mx = mx or -9999

		local look = modeState.look

		if panelHelpers.inPlace(look) then
			if phase == "leave" then
				modeState.swap = math.max(0, (modeState.swap or 0) - dt / 0.3)
			else
				modeState.swap = math.min(1, (modeState.swap or 0) + dt / 0.36)
			end

			local target = phase == "leave" and 0 or 1

			if target ~= modeState.plateTo then
				modeState.plateT = 0
				modeState.plateTo = target
				modeState.plateFrom = modeState.plateE or 0
			end

			modeState.plateT = (modeState.plateT or 0) + dt

			local x = 6 * math.min(1, modeState.plateT / (target > 0 and SWAP_IN or LOOK_B_DUR))

			modeState.plateE = modeState.plateFrom + (target - modeState.plateFrom) * (1 - (1 + x) * math.exp(-x)) / (1 - 7 * math.exp(-6))
		end

		if look == "B" and phase ~= "parked" then
			local k = 90
			local damp = 14

			if phase == "leave" then
				k = k * 1.35
			end

			local wyTarget = (phase == "leave" or phase == "out") and -360 or 0 -- [?] 目标判据

			modeState.wy, modeState.wv = springStep(modeState.wy or 0, modeState.wv or 0, wyTarget, k, damp, dt)

			if modeState.dropSfx then
				modeState.dropSfx = modeState.dropSfx - dt

				if modeState.dropSfx <= 0 then
					modeState.dropSfx = nil

					if hostFn().drop then
						hostFn().drop()
					end
				end
			end
		end

		for i, entry in ipairs(modeState.entries) do
			if phase == "leave" or phase == "out" or phase == "parked" then
				entry.pop = math.max(0, (entry.pop or 0) - dt * 3.5)
			elseif modeState.t >= (i - 1) * 0.22 then
				entry.pop = math.min(1.5, (entry.pop or 0) + dt * 1.6)
			end

			local dropping = phase == "leave" or phase == "out" or phase == "parked"
			local dropTarget = dropping and -260 or 0

			if dropping or modeState.t >= (i - 1) * 0.12 then
				entry.drop, entry.dropV = springStep(entry.drop or -260, entry.dropV or 0, dropTarget, dropping and 120 or 80, dropping and 15 or 11, dt)
			end

			entry.shake = math.max(0, (entry.shake or 0) - dt)
		end

		local titleTarget = (phase == "leave" or phase == "out" or phase == "parked") and 0 or 1

		modeState.title = modeLerp(modeState.title or 0, titleTarget, dt * (titleTarget > 0 and 6 or 10))

		local hover = nil

		if inputOpen() then
			hover = hitEntry(mx, my, ui)
		end

		if hover and hover ~= modeState.hoverIdx and hostFn().hover then
			hostFn().hover()
		end

		modeState.hoverIdx = hover

		for i, entry in ipairs(modeState.entries) do
			entry.hover = modeLerp(entry.hover or 0, modeState.hoverIdx == i and 1 or 0, dt * 14)
			entry.press = modeLerp(entry.press or 0, (modeState.pressed == i or phase == "picked" and modeState.picked == i) and 1 or 0, dt * 25)
			entry.lift = modeLerp(entry.lift or 0, modeState.hoverIdx == i and 1 or 0, dt * 10)
		end

		modeState.hint = modeLerp(modeState.hint or 0, modeState.hoverIdx and modeSelect.isLocked(modeSelect.ORDER[modeState.hoverIdx]) and 1 or 0, dt * 14)

		if look == "D" or look == "I" then
			local base = look == "I" and 0.12 or 0.28
			local dimL, dimR = base, base

			if phase == "out" then
				dimL, dimR = 0.65, 0.65
			elseif look == "I" and (phase == "leave" or phase == "parked") then
				dimL, dimR = 0, 0
			elseif modeState.hoverIdx == 1 then
				dimL, dimR = 0, 0.58
			elseif modeState.hoverIdx == 2 then
				dimL, dimR = 0.58, 0
			end

			modeState.dimL = modeLerp(modeState.dimL or 0, dimL, dt * 6)
			modeState.dimR = modeLerp(modeState.dimR or 0, dimR, dt * 6)
		end

		local back = modeState.back
		local backTarget = phase ~= "leave" and phase ~= "parked" and phase ~= "out" and 1 or 0

		if look == "B" and phase == "out" then
			backTarget = 1
		end

		back.alpha = modeLerp(back.alpha or 0, backTarget, dt * 10)

		local backHover = nil

		if inputOpen() then
			backHover = pointInRect2(backRect(), mx, my)
		end

		if backHover and not back.hovered and back.alpha > 0.05 and hostFn().hover then
			hostFn().hover()
		end

		back.hovered = backHover

		local bScale, bRate = 0.9, 10

		if back.pressed then
			bRate, bScale = 20, 0.85
		elseif backHover then
			bRate, bScale = 12, 1
		end

		back.scale = back.scale + (bScale - back.scale) * math.min(1, dt * bRate)
		back.drawScale = back.scale * modeLerp(0.82, 1, back.alpha)

		if phase == "enter" and modeState.t > 0.9 then
			modeState.phase = "idle"
		end

		if phase == "return" and RETURN_DUR <= modeState.t then
			modeState.phase = "idle"
		end

		if phase == "picked" and modeSelect.PICK_HOLD <= modeState.t then
			modeState.t = 0

			if panelHelpers.inPlace(look) then
				modeState.phase = "parked"

				return modeSelect.ORDER[modeState.picked] or "campaign"
			elseif look == "B" then
				modeState.phase = "out"

				return modeSelect.ORDER[modeState.picked] or "campaign"
			end

			modeState.phase = "out"
		elseif phase == "out" then
			if look == "B" then
				if RETURN_DUR <= modeState.t then
					modeState.phase = "parked"
				end
			elseif OUT_DUR <= modeState.t then
				modeState.phase = "parked"

				return modeSelect.ORDER[modeState.picked] or "campaign"
			end
		elseif phase == "leave" then
			if (panelHelpers.inPlace(look) and (modeState.swap or 0) <= 0 and (modeState.plateE or 0) <= 0) or (look == "B" and (modeState.wy or 0) <= -340) or (look == "C" and modeState.t >= 0.28) or modeState.t >= 0.36 then
				modeState.active = false
				modeState.phase = "closed"

				local cb = modeState.onClosed

				modeState.onClosed = nil

				if cb then
					cb()
				end

				return "closed"
			end
		end

		return nil
	end,
	slideState = function()
		if modeState.phase == "out" and modeState.look == "B" then
			local v = modeEaseOutCubic(modeState.t / OUT_DUR)

			return -v, math.max(0, 1 - v * 1.8), 1 - 0.035 * v
		elseif modeState.phase == "return" then
			local v = modeEaseOutCubic(modeState.t / OUT_DUR)

			return -(1 - v), modeClamp((v - 0.08) / 0.72, 0, 1), 0.965 + 0.035 * v
		end

		return 0, 1, 1
	end,
	mousepressed = function(x, y, button)
		if not modeSelect.isOpen() then
			return false
		end

		if button ~= 1 or not inputOpen() then
			return true
		end

		if modeState.back and modeState.back.alpha > 0.3 and pointInRect2(backRect(), x, y) then
			modeState.back.pressed = true

			return true
		end

		local hit = hitEntry(x, y, modeState.ui)

		if hit then
			modeState.pressed = hit
		end

		return true
	end,
	mousereleased = function(x, y, button)
		if not modeSelect.isOpen() then
			return nil
		end

		if button ~= 1 then
			return nil
		end

		local back = modeState.back

		if back and back.pressed then
			back.pressed = false

			if inputOpen() and pointInRect2(backRect(), x, y) then
				return "back"
			end

			return nil
		end

		local pressed = modeState.pressed

		modeState.pressed = nil

		if not pressed or not inputOpen() then
			return nil
		end

		if hitEntry(x, y, modeState.ui) ~= pressed then
			return nil
		end

		if hostFn().click then
			hostFn().click()
		end

		if modeSelect.isLocked(modeSelect.ORDER[pressed]) then
			modeState.entries[pressed].shake = 0.28

			return nil
		end

		modeState.phase = "picked"
		modeState.picked = pressed
		modeState.t = 0

		return nil
	end,
	padTargets = function(emit)
		if not inputOpen() then
			return
		end

		for i = 1, #modeSelect.ORDER do
			local rect = entryRect(i, modeState.ui)

			if rect then
				emit({
					id = "mode" .. i,
					order = i,
					x = rect.x,
					y = rect.y,
					w = rect.w,
					h = rect.h,
					fx = rect.fx,
					fy = rect.fy
				})
			end
		end

		if inputOpen() and modeState.back and modeState.back.alpha > 0.5 then
			local rect = backRect()

			emit({
				order = 9,
				id = "back",
				x = rect.x,
				y = rect.y,
				w = rect.w,
				h = rect.h
			})
		end
	end,
	backRect = function()
		return backRect()
	end,
	oldRowScale = function(i)
		if not modeState.active or not panelHelpers.inPlace(modeState.look) then
			return 1
		end

		local v = modeClamp(((modeState.swap or 0) * 0.36 - (i - 1) * 0.04) / 0.12, 0, 1)

		return 1 - v * v
	end,
	panelSwap = function()
		if not modeState.active or not panelHelpers.inPlace(modeState.look) then
			return 0
		end

		return modeSmooth(modeState.swap or 0)
	end,
	drawPlate = function(img, cx, cy)
		if not img then
			return
		end

		if modeState.active and panelHelpers.drawIn and panelHelpers.drawIn[modeState.look] then
			panelHelpers.fadePlate(img, cx, cy)

			return
		end

		local iw = img:getWidth()
		local ih = img:getHeight()
		local x = cx - math.floor(iw / 2)
		local y = cy - math.floor(ih / 2)
		local bands = modeState.active and modeState.look == "A" and plateBands() or nil
		local e = bands and modeClamp(modeState.plateE or 0, 0, 1) or 0

		if not bands or bands.h ~= ih or bands.cap <= 0 or e <= 0 then
			love.graphics.draw(img, x, y)

			return
		end

		local total = math.min(bands.cap, ih)

		for _, run in ipairs(bands.runs) do
			run.f = 0
		end

		for n = 1, math.min(#bands.order, math.floor(total / 2)) do
			local run = bands.runs[bands.order[n]]

			run.f = run.f + 2
		end

		modeState.plateQuad = modeState.plateQuad or love.graphics.newQuad(0, 0, iw, ih, iw, ih)

		local quad = modeState.plateQuad
		local half = total / 2
		local acc = 0
		local srcY = 0
		local lastY = nil

		for n = 1, #bands.runs + 1 do
			local run = bands.runs[n]
			local edge = run and run.a - 1 or ih - 1
			local dy = math.floor(y + srcY + (half - acc) * e + 0.5)

			if lastY and lastY < dy then
				quad:setViewport(0, bands.runs[n - 1].a, iw, 1, iw, ih)
				love.graphics.draw(img, quad, x, lastY, 0, 1, dy - lastY)
			end

			if srcY <= edge then
				quad:setViewport(0, srcY, iw, edge - srcY + 1, iw, ih)
				love.graphics.draw(img, quad, x, dy)
			end

			lastY = dy + edge - srcY + 1

			if run then
				acc = acc + run.f
				srcY = run.b + 1
			end
		end
	end,
	drawPanel = function(alpha)
		if modeState.active and panelHelpers.drawIn and panelHelpers.drawIn[modeState.look] then
			panelHelpers.drawIn[modeState.look](alpha)

			return
		end

		if not modeState.active or modeState.look ~= "A" or not modeState.panel then
			return
		end

		local panel = modeState.panel
		local g = love.graphics

		for i, entry in ipairs(modeState.entries) do
			local img = modeArt(MODE_DIR .. "word_" .. entry.id .. ".png")
			local cy = panelRowY(i)

			if oldRowVis(i) > 0.01 and img and cy then
				local scale = 2 * (1 + 0.1304347826086958 * (entry.hover or 0)) * (1 - 0.08695652173913038 * (entry.press or 0))
				local a = lockedDim(entry.id, alpha)
				local hw = math.floor(img:getWidth() / 2)
				local hh = math.floor(img:getHeight() / 2)

				g.setColor(1, 1, 1, a)
				g.draw(img, math.floor(panel.cx + shakeOffset(entry) + 0.5), cy, 0, scale, scale * oldRowVis(i), hw, hh) -- [?] y 缩放因子取 oldRowVis
			end
		end

		drawBackButton(modeState.back)

		if modeState.hoverIdx and inputOpen() then
			drawLockedHint(modeState.ui, entryRect(modeState.hoverIdx, modeState.ui), modeState.hint * alpha, hostFn().font and hostFn().font())
		end
	end,
	draw = function(ui)
		modeState.ui = ui

		if not modeState.active or modeState.phase == "parked" then
			return
		end

		love.graphics.push("all")

		if modeState.look == "B" then
			drawCardsB(ui)
		elseif modeState.look == "C" then
			drawWindowC(ui)
		elseif modeState.look == "D" then
			drawSignsD(ui)
		elseif modeState.look == "J" then
			panelHelpers.drawJ(ui)
		end

		love.graphics.pop()
	end
}
end

-- echo_shell: 回响核心的目标选择与特效样式(pips/ghost/badge/rings/counter/ripple/mirror/glow)
local echoShell

local coresModule = require("src.game.cores")
local echoWidgets = require("src.ui.widgets")
local echoLanguage = require("src.data.language")
local GOLD_LIGHT = { 1, 0.835, 0.635 }
local GOLD_DEEP = { 1, 0.569, 0.282 }
local BURGUNDY = { 0.714, 0.263, 0.212 }
local DARK_COL = { 0.18, 0.11, 0.17 }

local function currentStyle()
	for _, s in ipairs(echoShell.STYLES) do
		if s == echoShell.STYLE then
			return s
		end
	end

	return echoShell.STYLES[1]
end

local function markPress(inst)
	if inst then
		inst._uiManualPressT0 = love.timer and love.timer.getTime() or 0
	end
end

local function counterCount(inst, waveId)
	local s = coresModule.echo_shell.counter(inst, waveId)

	return tonumber(s and s:match("^(%d+)")) or 0
end

local function pulse()
	local v = 0.5 + 0.5 * math.sin((love.timer and love.timer.getTime() or 0) * math.pi * 2)

	return v * v * (3 - 2 * v)
end

local function iconOf(rect)
	local def = rect and (rect.def or rect.inst and rect.inst.def)

	return def and coresModule.getIcon(def), def
end

local function drawOutlineIcon(rect, radiusPx, color, alpha)
	if alpha <= 0.003 then
		return
	end

	local img, def = iconOf(rect)

	if not img then
		return
	end

	local oimg, pad = coresModule.getOutlineIcon(def)

	if not oimg or not pad then
		pad = 0
		oimg = img
	end

	local shader = require("src.ui.render").getImageOutlineShader()

	if not shader then
		return
	end

	local g = love.graphics

	g.setShader(shader)
	shader:send("texelStep", {
		1 / (math.max(1, rect.iw + 2 * pad) * rect.sx),
		1 / (math.max(1, rect.ih + 2 * pad) * (rect.sy or rect.sx))
	})
	shader:send("outlineColor", {
		color[1],
		color[2],
		color[3],
		alpha
	})
	shader:send("threshold", 0.01)
	shader:send("radiusPx", radiusPx)
	g.setColor(1, 1, 1, 1)
	g.draw(oimg, rect.cx, rect.cy, 0, rect.sx, rect.sy or rect.sx, (rect.iw + 2 * pad) * 0.5, (rect.ih + 2 * pad) * 0.5)
	g.setShader()
end

local alphaShader = nil

local function drawAlphaIcon(rect, dx, dy, color, alpha)
	local img = iconOf(rect)

	if not img or alpha <= 0.003 then
		return
	end

	local g = love.graphics

	if alphaShader == nil then
		local ok, sh = pcall(g.newShader, [[
      vec4 effect(vec4 c, Image tex, vec2 uv, vec2 sc) {
        return vec4(c.rgb, c.a * Texel(tex, uv).a);
      }
    ]])

		alphaShader = ok and sh or false
	end

	if not alphaShader then
		return
	end

	g.setShader(alphaShader)
	g.setColor(color[1], color[2], color[3], alpha)
	g.draw(img, rect.cx + dx, rect.cy + dy, 0, rect.sx, rect.sy or rect.sx, rect.iw * 0.5, rect.ih * 0.5)
	g.setShader()
end

local function drawShadowIcon(rect)
	local img = iconOf(rect)

	if not img then
		return
	end

	love.graphics.setColor(0.08, 0.06, 0.1, 0.62)
	love.graphics.draw(img, rect.cx, rect.cy, 0, rect.sx, rect.sy or rect.sx, rect.iw * 0.5, rect.ih * 0.5)
end

local function badgeIcon()
	return coresModule.getIcon(coresModule.getById("32"))
end

local function drawPip(cx, cy, filled)
	local g = love.graphics

	local function layer(size, color, alpha)
		g.setColor(color[1], color[2], color[3], alpha)

		for k = 0, size do
			g.rectangle("fill", cx - (size - k), cy - k, 2 * (size - k) + 1, 1)
			g.rectangle("fill", cx - (size - k), cy + k, 2 * (size - k) + 1, 1)
		end
	end

	layer(4, DARK_COL, 0.9)
	layer(3, filled and GOLD_DEEP or BURGUNDY, 1) -- [?] 未填充色
	layer(2, filled and GOLD_LIGHT or DARK_COL, 1) -- [?] 未填充色

	if filled then
		g.setColor(1, 1, 1, 0.55)
		g.rectangle("fill", cx - 1, cy - 1, 1, 1)
	end
end

local rippleTex = nil

local function drawRipple(rect, now, period, alpha)
	local g = love.graphics

	if not rippleTex then
		local data = love.image.newImageData(64, 64)

		data:mapPixel(function(x, y)
			local a = math.max(0, 1 - math.abs(math.sqrt((x + 0.5 - 32) ^ 2 + (y + 0.5 - 32) ^ 2) / 32 - 0.86) / 0.12)

			return 1, 1, 1, a * a * (3 - 2 * a)
		end)

		rippleTex = g.newImage(data)
		rippleTex:setFilter("linear", "linear")
	end

	local phase = now % period / period
	local size = rect.iw * rect.sx * (0.42 + 0.38 * phase)

	g.setColor(GOLD_LIGHT[1], GOLD_LIGHT[2], GOLD_LIGHT[3], alpha * math.sin(math.pi * phase))
	g.draw(rippleTex, rect.cx, rect.cy, 0, size / 27.5, size / 27.5, 32, 32)
end

local mirrorShader = nil

local function drawMirror(rect, alpha)
	local img = iconOf(rect)

	if not img or alpha <= 0.003 then
		return
	end

	local g = love.graphics

	if mirrorShader == nil then
		local ok, sh = pcall(g.newShader, [[
      vec4 effect(vec4 c, Image tex, vec2 uv, vec2 sc) {
        vec4 p = Texel(tex, uv);
        float fade = smoothstep(0.30, 1.0, uv.y);
        vec3 tint = mix(p.rgb, vec3(1.0, 0.835, 0.635), 0.35);
        return vec4(tint, p.a * fade) * c;
      }
    ]])

		mirrorShader = ok and sh or false
	end

	if not mirrorShader then
		return
	end

	local sy = rect.sy or rect.sx

	g.setShader(mirrorShader)
	g.setColor(1, 1, 1, alpha)
	g.draw(img, rect.cx, rect.cy + rect.ih * sy * 0.5 - 2, 0, rect.sx, -sy * 0.5, rect.iw * 0.5, rect.ih)
	g.setShader()
end

local function drawGlow(rect, alpha)
	local img = iconOf(rect)
	local glowInfo = img and require("src.ui.effects").joker_grin.spriteGlow(img)

	if not img or not glowInfo or alpha <= 0.003 then
		return
	end

	local g = love.graphics
	local s = rect.sx * 1.18

	g.setColor(GOLD_DEEP[1], GOLD_DEEP[2], GOLD_DEEP[3], alpha)
	g.draw(glowInfo.glow, rect.cx, rect.cy, 0, s, s, glowInfo.pad + rect.iw * 0.5, glowInfo.pad + rect.ih * 0.5)
	g.setColor(GOLD_LIGHT[1], GOLD_LIGHT[2], GOLD_LIGHT[3], 0.6 * alpha)
	g.draw(glowInfo.glow, rect.cx, rect.cy, 0, rect.sx * 1.04, rect.sx * 1.04, glowInfo.pad + rect.iw * 0.5, glowInfo.pad + rect.ih * 0.5)
end

local function nowSeconds()
	return love.timer and love.timer.getTime() or 0
end

local function pickPulse(battlefield, inst)
	if not battlefield or not battlefield._echoShellChoosing or not inst or not coresModule.echo_shell.isEligible(inst) then
		return nil
	end

	return 0.5 + 0.5 * math.cos(nowSeconds() * math.pi * 2 * echoShell.PICK_HZ)
end

local counterCache = setmetatable({}, {
	__mode = "k"
})

local function drawCounter(battlefield, rect, count, alpha)
	local font = rawget(_G, "Render2") and Render2.getDpsDamageFont and Render2.getDpsDamageFont(battlefield) or battlefield and battlefield.font or love.graphics.getFont()
	local uses = battlefield and battlefield.coreEquipped and battlefield.coreEquipped.mercContractUses or {}

	if not counterCache[rect.inst] then
		counterCache[rect.inst] = {}
	end

	echoWidgets.count_impact.drawCounter(counterCache[rect.inst], count, font, math.floor(rect.cx - rect.iw * rect.sx * 0.5 - (tonumber(uses.offsetX or -1) or -1) + 2 + 0.5), math.floor(rect.cy + rect.ih * (rect.sy or rect.sx) * 0.5 + (tonumber(uses.offsetY or -6) or -6) + 0.5), math.max(0.1, tonumber(uses.scale or 1) or 1), {
		GOLD_DEEP[1],
		GOLD_DEEP[2],
		GOLD_DEEP[3],
		alpha
	})
end

echoShell = {
	STYLE = "counter",
	STYLES = {
		"pips",
		"ghost",
		"badge",
		"rings",
		"counter",
		"ripple",
		"mirror",
		"glow"
	},
	canChange = function(battlefield)
		local st = coresModule.echo_shell.getState(battlefield and battlefield.waveId)

		return battlefield and battlefield.canInteract == true and st and st.canChange and (tonumber(battlefield.waveSpins) or 0) == 0 or false
	end,
	click = function(battlefield, mx, my, button, ui)
		if not battlefield or (button ~= 1 and button ~= 2) then
			return false
		end

		if battlefield._echoShellChoosing then
			if echoShell.canChange(ui) then
				for _, rect in ipairs(battlefield._equippedCoreRects or {}) do
					if echoWidgets.core_inventory_hit.contains(rect, mx, my) and coresModule.echo_shell.isEligible(rect.inst) then
						if coresModule.echo_shell.selectTarget(rect.inst.key, ui.waveId, {
							waveSpins = ui.waveSpins
						}) then
							markPress(rect.inst)
						end

						break
					end
				end
			end

			battlefield._echoShellChoosing = nil

			return true
		end

		if button ~= 2 or not echoShell.canChange(ui) then
			return false
		end

		for _, rect in ipairs(battlefield._equippedCoreRects or {}) do
			if rect.inst and rect.inst.key == "EchoShell" and echoWidgets.core_inventory_hit.contains(rect, mx, my) then
				battlefield._manualCoreTargetingKey = nil
				battlefield._echoShellChoosing = true
				markPress(rect.inst)

				return true
			end
		end

		return false
	end,
	padTargets = function(battlefield, out, _)
		if not battlefield or not battlefield._echoShellChoosing then
			return false
		end

		for i, rect in ipairs(battlefield._equippedCoreRects or {}) do
			local x1, y1, x2, y2 = echoWidgets.core_inventory_hit.getBounds(rect)

			if x1 and rect.inst and (rect.inst.key == "EchoShell" or coresModule.echo_shell.isEligible(rect.inst)) then
				out[#out + 1] = {
					group = "hud",
					id = "core" .. i,
					x = x1,
					y = y1,
					w = x2 - x1,
					h = y2 - y1
				}
			end
		end

		return true
	end,
	drawBehind = function(battlefield, rect, bounds, ui)
		local style = currentStyle()

		if (style ~= "ghost" and style ~= "ripple" and style ~= "mirror" and style ~= "glow") or not battlefield or not rect or not bounds then
			return
		end

		local st = coresModule.echo_shell.getState(ui and ui.waveId)

		if not st then
			return
		end

		local g = love.graphics

		g.push("all")

		local choosingEligible = battlefield._echoShellChoosing and coresModule.echo_shell.isEligible(rect)
		local count = rect == st.target and not battlefield._echoShellChoosing and counterCount(rect, ui.waveId) or 0

		if style == "ghost" then
			if choosingEligible and rect ~= st.target then
				drawAlphaIcon(bounds, 3, -3, GOLD_LIGHT, 0.3 + 0.45 * pulse())
			elseif rect == st.target then
				if counterCount(rect, ui.waveId) >= 2 then
					drawAlphaIcon(bounds, 6, -5, GOLD_DEEP, 0.6)
				end

				if count >= 1 then
					drawAlphaIcon(bounds, 3, -3, GOLD_LIGHT, 0.85)
				end
			end
		elseif style == "ripple" then
			if choosingEligible then
				drawRipple(bounds, nowSeconds(), 1.8, 0.5)
			elseif count > 0 then
				drawRipple(bounds, nowSeconds(), 1.8, 0.7)

				if count >= 2 then
					drawRipple(bounds, nowSeconds() + 0.9, 1.8, 0.7)
				end
			end
		elseif style == "mirror" then
			if choosingEligible then
				drawMirror(bounds, 0.2 + 0.25 * pulse())
			elseif count > 0 then
				drawMirror(bounds, count >= 2 and 0.85 or 0.42)
			end
		elseif style == "glow" then
			local tw = 0.88 + 0.12 * math.sin(nowSeconds() * math.pi * 2 / 2.4)

			if choosingEligible then
				drawGlow(bounds, 0.3 + 0.35 * pulse())
			elseif count > 0 then
				drawGlow(bounds, (count >= 2 and 0.9 or 0.45) * tw)
			end
		end

		g.pop()
	end,
	PICK_HZ = 1,
	iconAlpha = function(battlefield, inst)
		local p = pickPulse(battlefield, inst)

		return p and 0.4 + 0.6 * p or 1
	end,
	iconScale = function(battlefield, inst)
		local p = pickPulse(battlefield, inst)

		return p and 0.94 + 0.1 * p or 1
	end,
	draw = function(battlefield, ui)
		if not battlefield then
			return
		end

		local st = coresModule.echo_shell.getState(ui and ui.waveId)

		if not st then
			battlefield._echoShellChoosing = nil

			return
		end

		if battlefield._echoShellChoosing and not echoShell.canChange(ui) then
			battlefield._echoShellChoosing = nil
		end

		local g = love.graphics
		local style = currentStyle()
		local choosing = battlefield._echoShellChoosing

		g.push("all")
		g.setShader()
		g.setFont(battlefield.font or love.graphics.getFont())

		local minX, minY = nil, nil

		for _, rect in ipairs(battlefield._equippedCoreRects or {}) do
			local x1, y1, x2, y2 = echoWidgets.core_inventory_hit.getBounds(rect)

			if x1 and not rect.hidden and rect.inst then
				minY = math.min(minY or y1, y1)
				minX = math.min(minX or x1, x1)

				local isTarget = rect.inst == st.target
				local eligible = coresModule.echo_shell.isEligible(rect.inst)

				if choosing and style ~= "counter" and eligible then
					local p = pulse()

					if style == "pips" then
						drawOutlineIcon(rect, 2, GOLD_DEEP, 0.45 + 0.45 * p)
					elseif style == "badge" then
						local bimg = badgeIcon()

						if bimg then
							g.setColor(1, 1, 1, 0.35 + 0.4 * p)
							g.draw(bimg, math.floor(x2 - 7 + 0.5), math.floor(y1 - 1 + 0.5), 0, 0.5, 0.5, 8, 8)
						end
					elseif style == "rings" then
						drawOutlineIcon(rect, 1, GOLD_LIGHT, 0.5 + 0.4 * p)
					end
				end

				if isTarget and not choosing then
					local count = counterCount(rect.inst, ui.waveId)

					if style == "pips" then
						drawOutlineIcon(rect, 1, count > 0 and GOLD_DEEP or BURGUNDY, 1)

						local pipCx = math.floor(rect.cx + 0.5)
						local pipY = math.floor(y2 + 1 + 0.5)

						drawPip(pipCx - 5, pipY, count >= 1)
						drawPip(pipCx + 5, pipY, count >= 2)
					elseif style == "badge" then
						local bimg = badgeIcon()

						if bimg then
							local bx = math.floor(x2 - 6 + 0.5)
							local by = math.floor(y1 + 1 + 0.5)

							g.setColor(DARK_COL[1], DARK_COL[2], DARK_COL[3], 0.85 * (count >= 2 and 1 or count == 1 and 0.55 or 0.25))

							for _, off in ipairs({
								{ -1, 0 },
								{ 1, 0 },
								{ 0, -1 },
								{ 0, 1 }
							}) do
								g.draw(bimg, bx + off[1], by + off[2], 0, 0.5, 0.5, 8, 8)
							end

							g.setColor(count > 0 and 1 or 0.6, count > 0 and 1 or 0.6, count > 0 and 1 or 0.6, 1)
							g.draw(bimg, bx, by, 0, 0.5, 0.5, 8, 8)
						end
					elseif style == "rings" then
						if count >= 2 then
							drawOutlineIcon(rect, 3, GOLD_DEEP, 1)
							drawOutlineIcon(rect, 2, DARK_COL, 1)
						end

						drawOutlineIcon(rect, 1, count > 0 and GOLD_LIGHT or BURGUNDY, count > 0 and 1 or 0.7)
					elseif style == "counter" then
						drawCounter(battlefield, rect, count > 0 and count or nil, 1)
					end
				elseif style == "counter" and (not choosing or not eligible) and counterCache[rect.inst] then
					drawCounter(battlefield, rect, nil, 1)
				end
			end
		end

		g.pop()
	end
}

return {
	stove_notice = stoveNotice,
	sandbox_slot = sandboxSlot,
	machine_select = machineSelect,
	mode_select = modeSelect,
	blast_assist = blastAssist,
	awakening = awakening,
	abyss_doors = abyssDoors,
	core_select = coreSelect,
	echo_shell = echoShell,
	edition_notice = editionNotice,
	startup_splash = startupSplash
}
