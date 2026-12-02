-- collection.lua 还原（由 LuaJIT 字节码反编译 + 对照反汇编手工修正）
-- 原文件: Slotbound-iOS/src/ui/collection.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 图鉴（收藏册）界面。一本可以翻页的书，按页签展示
--           单位/敌人/核心/道具/命运石/印记/无尽模式的条目，
--           支持悬停提示、手柄/鼠标翻页、派系筛选与条目显隐编辑。

if jit then
	jit.off(true, true)
end

local lang = require("src.data.language")

local M = {}

-- 全局缩放系数（虚拟分辨率 640x360，图鉴按 2 倍绘制）
local S = 2

-- 书本几何（页宽/页高/书脊/四边叶缘），稍后组装成 BOOK 表
local bookW = 268 * S
local bookH = 154 * S
local bookSpine = 134 * S
local leafL = 15 * S
local leafR = 253 * S
local leafT = 1 * S
local leafB = 147 * S

-- 书页的左右两个内容矩形
local pageRects = {
	{ x = 18 * S, y = 13 * S, w = 100 * S, h = 127 * S },
	{ x = 149 * S, y = 13 * S, w = 100 * S, h = 112 * S },
}

local GAP = 8 * S -- 单元格内缩/间距 16
local BOOK_TOP = 44 -- 书本静止时的顶部 y（也是开/合动画的滑动基准）
local TITLE_PAD = 10
local TITLE_IMG = "src/sprites/mainmenu/collectiontitle.png"
local TAB_Y = 7 * S -- 页签条起始 y 偏移 14
local TAB_STRIDE = 18 * S -- 页签纵向步长 36
local RAIL_R = 256 * S -- 页签轨右界 512
local LEAF_RX = 253 * S -- 右侧叶面 x 506

local function rgb(r, g, b)
	return {
		r / 255,
		g / 255,
		b / 255,
	}
end

local inkDark = rgb(52, 39, 48)
local inkMid = rgb(116, 92, 88)
local inkSoft = rgb(160, 134, 94)
local inkPale = rgb(187, 173, 133)
local inkPaper = rgb(204, 199, 151)
local inkRed = rgb(150, 62, 40)

-- 各稀有度（单位品阶）的墨色
local gradeTones = {
	normal = rgb(110, 98, 88),
	special = rgb(184, 50, 152),
	advanced = rgb(62, 124, 70),
	rare = rgb(58, 90, 168),
	legendary = rgb(194, 108, 26),
	prism = rgb(140, 63, 214),
}

-- 核心/道具/印记的稀有度档位信息
local rarityInfo = {
	C = {
		label = "COMMON",
		tone = gradeTones.normal,
	},
	U = {
		label = "UNCOMMON",
		tone = gradeTones.advanced,
	},
	R = {
		grade = "rare",
		label = "RARE",
		tone = gradeTones.rare,
	},
	L = {
		grade = "legendary",
		label = "LEGEND",
		tone = gradeTones.legendary,
	},
}

local rarityKeyByName = {
	rare = "R",
	common = "C",
	legend = "L",
}

M.state = {
	y = 0,
	time = 0,
	open = false,
	edit = false,
	layout = "A",
	tab = 1,
	alpha = 0,
	v = 0,
	phase = "closed",
	ink = 1,
	pos = {},
	hits = {},
	back = {
		scale = 0.9,
		alpha = 0,
	},
	tabU = {},
	grpU = {},
	lvU = {},
	title = {
		y = -80,
		v = 0,
	},
	reading = {},
	readingViews = {},
}

local state = M.state

local imageCache = {}

-- 带缓存的图片加载（失败记为 false，避免反复重试）
local function loadImage(path)
	if not path then
		return nil
	end

	if imageCache[path] == nil then
		local ok, img = pcall(love.graphics.newImage, path)
		local loaded = ok and img or false

		if loaded then
			loaded:setFilter("nearest", "nearest")
		end

		imageCache[path] = loaded
	end

	return imageCache[path] or nil
end

-- 标题图回到原位时相对于书本顶部的 y（负值，悬在书上方）
local function titleHomeY()
	local img = loadImage(TITLE_IMG)

	return -(TITLE_PAD + (img and img:getHeight() or 40) + 2)
end

local function currentLang()
	return _G.currentGameLang or "ko"
end

-- 取本地化文本；取不到或与键相同则用兜底
local function translate(key, fallback)
	local text = lang.getText(key, currentLang())

	if text == nil or text == key then
		return fallback or key
	end

	return text
end

local function clamp(value, lo, hi)
	if value < lo then
		return lo
	elseif hi < value then
		return hi
	end

	return value
end

local function easeCos(t)
	return 0.5 - 0.5 * math.cos(math.pi * clamp(t, 0, 1))
end

local function widgetsMod()
	return require("src.ui.widgets")
end

local function titleFont()
	return state.ui and (state.ui.fontStageSelectTitle or state.ui.fontTitle) or love.graphics.getFont()
end

local WHITE = { 1, 1, 1 }

local dirs4 = {
	{ -1, 0 },
	{ 1, 0 },
	{ 0, -1 },
	{ 0, 1 },
}

local dirs8 = {
	{ -1, 0 },
	{ 1, 0 },
	{ 0, -1 },
	{ 0, 1 },
	{ -1, -1 },
	{ 1, 1 },
	{ -1, 1 },
	{ 1, -1 },
}

local function bodyFont()
	return state.ui and (state.ui.fontTitle or state.ui.font) or titleFont()
end

-- 职业称号的描边样式：填充色、描边色、描边粗细、描边方向集
local function classTitleStyle()
	local cfg = state.ui and state.ui.classTitleText or {}
	local outline = cfg.outline or {}

	return cfg.color or { 1, 1, 1, 1 }, outline.color or { 0, 0, 0, 1 }, math.max(1, tonumber(outline.thicknessPx) or 1), outline.diagonal and dirs8 or dirs4
end

local function setInk(color, alpha)
	love.graphics.setColor(color[1], color[2], color[3], (alpha or 1) * (state.inkAlpha or 1))
end

-- 整数坐标打印（避免半像素发虚）
local function printCrisp(text, x, y, font, scale, color, alpha)
	love.graphics.setFont(font)
	setInk(color, alpha)
	love.graphics.print(text, math.floor(x + 0.5), math.floor(y + 0.5), 0, scale or 1, scale or 1)
end

local function textW(font, scale, text)
	return math.ceil(font:getWidth(text) * (scale or 1))
end

-- 在给定矩形内自适应字号绘制一行文本（可选标题描边/稀有度流光/扫光）
local function drawFitted(text, x, y, w, h, fill, opts)
	opts = opts or {}

	local tf = widgetsMod().text_fit
	local fit = tf.fit(text, w, opts.font or titleFont(), {
		maxLines = opts.maxLines or 1,
		lang = currentLang(),
		maxH = h,
		scale = opts.scale,
		steps = opts.steps,
		allowSmall = opts.small == true,
	})
	local drawOpts = {
		align = opts.align or "left",
		key = opts.key or text,
		dy = opts.dy,
	}

	if opts.title then
		local titleFill, outlineColor, thickness, offsets = classTitleStyle()

		setInk(outlineColor, (opts.alpha or 1) * (outlineColor[4] or 1))

		for _, off in ipairs(offsets) do
			tf.draw(fit, x + off[1] * thickness, y + off[2] * thickness, w, h, drawOpts)
		end

		fill = opts.fill or titleFill
	end

	setInk(fill, opts.alpha)

	local drawn = false

	if opts.rarity and not fit.scroll and #fit.lines == 1 then
		local font = fit.font
		local scale = fit.scale or 1
		local lineY = y + math.floor((h - math.ceil(font:getHeight() * scale)) * 0.5 + 0.5) + (opts.dy or 0) + (fit.small and 1 or 0)
		local lineW = math.ceil(font:getWidth(fit.lines[1]) * scale)
		local lineX = x

		if drawOpts.align == "center" then
			lineX = x + math.floor((w - lineW) * 0.5 + 0.5)
		elseif drawOpts.align == "right" then
			lineX = x + w - lineW
		end

		drawn = require("src.ui.effects").rarity_text.draw(fit.lines[1], lineX, lineY, opts.rarity, (opts.alpha or 1) * (state.inkAlpha or 1), scale, scale, {
			paper = true,
			font = font,
		})
	end

	if not drawn then
		tf.draw(fit, x, y, w, h, drawOpts)
	end

	if opts.sweep and not fit.scroll and #fit.lines == 1 then
		local font = fit.font
		local scale = fit.scale or 1
		local lineY = y + math.floor((h - math.ceil(font:getHeight() * scale)) * 0.5 + 0.5) + (opts.dy or 0) + (fit.small and 1 or 0)
		local lineW = math.ceil(font:getWidth(fit.lines[1]) * scale)
		local lineX = x

		if drawOpts.align == "center" then
			lineX = x + math.floor((w - lineW) * 0.5 + 0.5)
		elseif drawOpts.align == "right" then
			lineX = x + w - lineW
		end

		widgetsMod().unit_name_sweep.draw(fit.lines[1], lineX, lineY, scale, scale, opts.sweep, (opts.alpha or 1) * (state.inkAlpha or 1), font)
	end

	return fit
end

-- 富文本换行（若外部注入了带属性图标的换行实现则优先用它）
local function wrapRich(text, width, opts)
	local hook = rawget(_G, "__slotWrapRichTextWithStatIcons")

	if hook then
		return hook(text, width, {
			font = opts.font,
			scale = opts.scale,
			assets = state.assets,
		})
	end

	return widgetsMod().text_wrap.wrap(text, width, function (s)
		return math.ceil(opts.font:getWidth(s) * (opts.scale or 1))
	end)
end

-- 传入富文本绘制钩子的 noOutline 取值（原版即此表，按字节码原样保留）
local noOutlineImgs = {
	["middle.png"] = true,
}

-- 绘制一行富文本（无钩子时退化为纯文本打印）
local function drawRichLine(text, x, y, opts)
	local bodyColor = opts.bodyColor or {
		inkDark[1],
		inkDark[2],
		inkDark[3],
		1,
	}
	local hook = rawget(_G, "__slotDrawRichTextWithStatIcons")

	if hook then
		hook(text, x, y, {
			font = opts.font,
			scale = opts.scale or 1,
			bodyColor = bodyColor,
			noOutline = noOutlineImgs,
			numberColor = {
				inkRed[1],
				inkRed[2],
				inkRed[3],
				bodyColor[4] or 1,
			},
			assets = state.assets,
		})
	else
		love.graphics.setColor(bodyColor)
		love.graphics.print(text, x, y, 0, opts.scale or 1, opts.scale or 1)
	end
end

local SYMBOL_WORDS = {
	ko = { "심볼" },
	en = { "symbols", "symbol" },
	ja = { "シンボル" },
	zh = { "符号" },
	["zh-Hant"] = { "符號" },
}

local NUM_COLOR = {
	0.027450980392156862,
	0.37254901960784315,
	0.47843137254901963,
	1,
}

local termColorCache = {}

-- 绘制富文本：给“符号”类术语与高亮词上色后交给钩子；无钩子退化为单行绘制
local function drawRichText(text, x, y, opts, highlights)
	local hook = rawget(_G, "__slotDrawRichTextWithStatIcons")

	if not hook then
		return drawRichLine(text, x, y, opts)
	end

	local langCode = currentLang()

	if not termColorCache[langCode] then
		local terms = {}

		for _, word in ipairs(SYMBOL_WORDS[langCode] or {}) do
			terms[word] = NUM_COLOR
		end

		termColorCache[langCode] = terms
	end

	local termColors = termColorCache[langCode]

	if highlights and highlights[langCode] then
		local copy = {}

		for k, v in pairs(termColors) do
			copy[k] = v
		end

		for _, word in ipairs(highlights[langCode]) do
			copy[word] = highlights.color or NUM_COLOR
		end

		termColors = copy
	end

	local bodyColor = opts.bodyColor or {
		inkDark[1],
		inkDark[2],
		inkDark[3],
		1,
	}

	hook(text, x, y, {
		font = opts.font,
		scale = opts.scale or 1,
		bodyColor = bodyColor,
		termColors = termColors,
		noOutline = noOutlineImgs,
		numberColor = {
			inkRed[1],
			inkRed[2],
			inkRed[3],
			bodyColor[4] or 1,
		},
		assets = state.assets,
	})
end

-- 富文本在给定宽度下的总高度
local function richTextHeight(text, width, lineGap)
	local font = titleFont()
	local lines = wrapRich(text, width, {
		scale = 1,
		font = font,
	})

	return (#lines - 1) * (font:getHeight() + (lineGap or 4)) + font:getHeight() + 8
end

-- 计算精灵首帧的非透明包围盒（结果缓存在 asset._codexBounds）
local function codexBounds(asset)
	if asset._codexBounds ~= nil then
		return asset._codexBounds or nil
	end

	asset._codexBounds = false

	if not (asset.quads and asset.quads.idle and asset.quads.idle[1]) then
		return nil
	end

	local quad = asset.quads.idle[1]
	local vx, vy, vw, vh = quad:getViewport()
	local bounds = {
		l = 0,
		t = 0,
		r = vw - 1,
		b = vh - 1,
	}

	if asset.imageData then
		local minX = vw
		local minY = vh
		local maxX = -1
		local maxY = -1

		for yy = 0, vh - 1 do
			for xx = 0, vw - 1 do
				local _, _, _, a = asset.imageData:getPixel(vx + xx, vy + yy)

				if a > 0 then
					if xx < minX then
						minX = xx
					end

					if maxX < xx then
						maxX = xx
					end

					if yy < minY then
						minY = yy
					end

					if maxY < yy then
						maxY = yy
					end
				end
			end
		end

		if minX <= maxX then
			bounds = {
				l = minX,
				t = minY,
				r = maxX,
				b = maxY,
			}
		end
	end

	bounds.h = bounds.b - bounds.t + 1
	bounds.w = bounds.r - bounds.l + 1
	asset._codexBounds = bounds

	return bounds
end

-- 按动画时间取当前帧的 quad（still 时恒为首帧）
local function currentQuad(asset, still)
	local quads = asset.quads and asset.quads.idle

	if not asset.image or not quads or not quads[1] then
		return nil
	end

	if still then
		return quads[1]
	end

	return quads[1 + math.floor((state.time or 0) / math.max(0.03, tonumber((asset.animations and asset.animations.idle or {}).speed) or 0.15)) % math.max(1, #quads)] or quads[1]
end

local function upgradeOwned(id)
	local ok, upgrade = pcall(require, "src.ui.upgrade")

	return ok and upgrade and upgrade.isOwned and upgrade.isOwned(id) == true or false
end

function M.canEdit()
	return require("src.ui.controller").bindings.available("collection_edit")
end

-- 条目是否已在图鉴中“见过”
local function entrySeen(entry)
	local discovery = require("src.game.discovery")

	if entry.kind == "unit" then
		return discovery.seen("units", discovery.unitKey(entry.sym, entry.grade, entry.rank, entry.id))
	elseif entry.kind == "enemy" then
		return discovery.seen("enemies", entry.id) or discovery.seen("enemies", entry.koName)
	elseif entry.kind == "item" then
		return discovery.seen("items", entry.id)
	elseif entry.kind == "core" then
		return discovery.seen("cores", entry.id)
	end

	return nil
end

function M.isUnseen(entry)
	local discovery = require("src.game.discovery")

	if entry.endless then
		if M.canEdit() then
			local vis = discovery.codexVisibility(entry)

			if vis ~= nil then
				return not vis
			end
		end

		local endless = require("src.game.endless")

		if entry.endless == "tribe" then
			return not endless.seenTribes()[entry.endlessId]
		end

		if entry.endless == "elite" then
			return not endless.seenElites(entry.endlessStage)[entry.endlessId]
		end

		return endless.seenGatekeeper(entry.endlessStage) <= 0
	end

	if M.canEdit() then
		local vis = discovery.codexVisibility(entry)

		if vis ~= nil then
			return not vis
		end
	end

	local seen = entrySeen(entry)

	if seen ~= nil then
		return not seen
	elseif entry.kind == "stone" then
		return not upgradeOwned("fatestone") or entry.unlock ~= nil and not upgradeOwned(entry.unlock)
	end

	return false
end

local function entryUnseen(entry)
	return entry ~= nil and M.isUnseen ~= nil and M.isUnseen(entry) == true or false
end

local inkDarkA = {
	inkDark[1],
	inkDark[2],
	inkDark[3],
	1,
}

local tintShader -- 懒创建的染色着色器（false 表示创建失败）

-- 用着色器把精灵整体染成指定颜色绘制
local function drawTinted(img, quad, x, y, scale, tint)
	if tintShader == nil then
		local ok, shader = pcall(love.graphics.newShader, [[
      extern vec4 tint;
      vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
        return vec4(tint.rgb, tint.a * Texel(tex, uv).a * color.a);
      }
    ]])

		tintShader = ok and shader or false
	end

	if not tintShader then
		return
	end

	love.graphics.push("all")
	love.graphics.setShader(tintShader)
	love.graphics.setColor(1, 1, 1, state.inkAlpha or 1)
	tintShader:send("tint", tint)

	if quad then
		love.graphics.draw(img, quad, x, y, 0, scale, scale)
	else
		love.graphics.draw(img, x, y, 0, scale, scale)
	end

	love.graphics.pop()
end

local shadowShader -- 懒创建的实体阴影着色器

-- 实体阴影：用精灵自身的 alpha 形状投射阴影
local function drawShadowSprite(asset, quad, spriteTLx, spriteTLy, spriteScale, shadowX, shadowY, shadowW, shadowH, drawScale, alpha, power)
	if shadowShader == nil then
		local ok, shader = pcall(love.graphics.newShader, [[
      extern Image u_sprite;
      extern vec4 u_quad;
      extern vec2 u_imgSize;
      extern vec2 u_spriteTL;
      extern number u_spriteScale;
      extern vec2 u_shadowTL;
      extern vec2 u_shadowSize;
      vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
        vec4 p = Texel(tex, tc);
        vec2 lp = (u_shadowTL + tc * u_shadowSize - u_spriteTL) / u_spriteScale;
        if (lp.x >= 0.0 && lp.y >= 0.0 && lp.x < u_quad.z && lp.y < u_quad.w) {
          if (Texel(u_sprite, (u_quad.xy + lp) / u_imgSize).a > 0.01) return vec4(0.0);
        }
        return p * color;
      }
    ]])

		shadowShader = ok and shader or false
	end

	local shadowMod = widgetsMod().shadow

	if not shadowShader then
		shadowMod.draw(shadowX, shadowY, shadowW, shadowH, drawScale, alpha, nil, power)

		return
	end

	local tex, tw, th = shadowMod.get(shadowW, shadowH, power)

	if not tex then
		return
	end

	local qx, qy, qw, qh = quad:getViewport()
	local iw, ih = asset.image:getDimensions()
	local shadowTLx = math.floor(shadowX + 0.5) - tw / 2 * drawScale
	local shadowTLy = math.floor(shadowY + 0.5) - th * drawScale

	love.graphics.push("all")
	love.graphics.setBlendMode("alpha")
	love.graphics.setShader(shadowShader)
	shadowShader:send("u_sprite", asset.image)
	shadowShader:send("u_quad", { qx, qy, qw, qh })
	shadowShader:send("u_imgSize", { iw, ih })
	shadowShader:send("u_spriteTL", { spriteTLx, spriteTLy })
	shadowShader:send("u_spriteScale", spriteScale)
	shadowShader:send("u_shadowTL", { shadowTLx, shadowTLy })
	shadowShader:send("u_shadowSize", { tw * drawScale, th * drawScale })
	love.graphics.setColor(1, 1, 1, math.max(0, math.min(1, alpha or 1)))
	love.graphics.draw(tex, shadowTLx, shadowTLy, 0, drawScale, drawScale)
	love.graphics.pop()
end

-- 在矩形内居中绘制单位/敌人立绘（含脚底阴影、无尽描边、品阶滤镜等）
local function drawPortrait(asset, rect, scale, opts)
	opts = opts or {}

	local bounds = codexBounds(asset)
	local quad = currentQuad(asset, opts.still)

	if not bounds or not quad then
		return
	end

	local anchors = widgetsMod().sprite_anchor
	local anchorSrc = anchors.idleFootX and anchors.idleFootX(asset) or bounds.l + bounds.w * 0.5
	local anchorX = opts.centerX or (anchorSrc + bounds.l + bounds.w * 0.5) * 0.5
	local px = math.floor(rect.x + rect.w * 0.5 - anchorX * scale + (opts.offsetX or 0) + 0.5)
	local py
	local fits = bounds.h * scale <= rect.h - 2

	if fits then
		py = math.floor(math.max(rect.y + rect.h - (opts.floorPad or 3) - (opts.footLift or 0), rect.y + 1 + bounds.h * scale) - (bounds.b + 1) * scale + 0.5)
	else
		py = math.floor(rect.y + rect.h * 0.5 - (bounds.t + bounds.h * 0.5) * scale + 0.5)
	end

	local shadowFn = rawget(_G, "__slotUnitShadowSize")

	if opts.shadow and shadowFn and anchors.classCardShadow then
		local battle = state.ui and state.ui.battle or {}
		local okShadow, shX, shY, shScale = pcall(anchors.classCardShadow, asset, opts.sym, px, py, scale, battle, opts.magnus)
		local okSize, shW, shH = pcall(shadowFn, asset, battle.shadow or {})

		if okShadow and okSize and shX and shW then
			shX = px + anchorSrc * scale

			if opts.ringShadow then
				shW = shW + opts.ringShadow[1]
				shY = shY + opts.ringShadow[2] * scale
			end

			if fits then
				local floorY = rect.y + rect.h - 2

				if floorY < shY then
					local shift = math.max(0, math.min(math.ceil(shY - floorY), math.floor(py + bounds.t * scale - px)))

					py = py - shift
					shY = shY - shift

					local bottomY = py + (bounds.b + 1) * scale

					if floorY < shY then
						shY = math.max(math.min(shY, bottomY + 3 * scale), floorY)
					end
				end
			end

			local strength = (battle.shadow and battle.shadow.strength or 0.9) * (state.inkAlpha or 1)

			if not opts.solid then
				widgetsMod().shadow.draw(shX, shY, shW, shH, shScale, strength, nil, asset.shadowPower)
			else
				drawShadowSprite(asset, quad, px, py, scale, shX, shY, shW, shH, shScale, strength, asset.shadowPower)
			end
		end
	end

	if opts.solid then
		drawTinted(asset.image, quad, px, py, scale, opts.solid)
	elseif opts.effects then
		require("src.ui.effects").grade_filter.drawPortrait(state.ui, opts.effects, asset.image, quad, px, py, scale, scale, state.inkAlpha or 1)
	else
		love.graphics.setColor(1, 1, 1, (state.inkAlpha or 1) * (opts.alpha or 1))
		love.graphics.draw(asset.image, quad, px, py, 0, scale, scale)
	end

	if opts.endless and not opts.solid then
		require("src.ui.endless_look").drawPortrait(opts.endless, opts.endlessSkin, asset.image, quad, px, py, scale)
	end
end

-- 在矩形范围内裁剪绘制（与已有 scissor 取交集）
local function withScissor(rect, fn)
	local x1, y1 = love.graphics.transformPoint(rect.x, rect.y)
	local x2, y2 = love.graphics.transformPoint(rect.x + rect.w, rect.y + rect.h)
	local sx, sy, sw, sh = love.graphics.getScissor()

	love.graphics.intersectScissor(math.floor(x1), math.floor(y1), math.max(0, math.ceil(x2 - x1)), math.max(0, math.ceil(y2 - y1)))
	fn()

	if sx == nil then
		love.graphics.setScissor()
	else
		love.graphics.setScissor(sx, sy, sw, sh)
	end
end

-- 绘制一个图鉴单元格：单位/敌人走立绘路径，其余走图标路径
local function drawCell(entry, rect, opts)
	opts = opts or {}

	local cap = opts.cap or 1
	local solid = entryUnseen(entry) and inkDarkA or nil

	if entry.asset then
		local inner = {
			x = rect.x + S,
			y = rect.y + S,
			w = rect.w - S * 2,
			h = rect.h - S * 2,
		}

		withScissor(inner, function ()
			local endlessArg = not solid and entry.endlessLook or nil
			local fitScale = S
			local footLift = 0
			local ringShadow = nil

			if entry.endlessLook and entry.endlessLook.boss then
				local endlessMod = require("src.game.endless")

				entry.endlessLook.boss.step = math.max(1, endlessMod.bossStepAt(endlessMod.seenGatekeeper(entry.endlessStage)))
			elseif entry.endlessLook then
				local look = require("src.ui.endless_look")

				fitScale = look.portraitFit(S, entry.endlessScale or 1, codexBounds(entry.asset), inner, entry.endlessLook, 8)

				if not solid then
					footLift = look.ringReach(entry.endlessLook) * fitScale

					local rw, rh = look.ringShadowTexels(entry.endlessLook)

					if 0 < rw then
						ringShadow = { rw, rh }
					end
				end
			end

			local effects = false

			if not solid and entry.kind == "unit" then
				effects = entry.effects
			end

			drawPortrait(entry.asset, inner, fitScale, {
				floorPad = 8,
				shadow = true,
				still = opts.still or solid ~= nil,
				footLift = footLift,
				ringShadow = ringShadow,
				solid = solid,
				endless = endlessArg,
				endlessSkin = entry.endlessSkin,
				alpha = not solid and entry.endlessAlpha or nil,
				centerX = entry.portraitCenterX,
				offsetX = entry.portraitOffsetX,
				sym = entry.kind == "unit" and entry.sym or "ENEMY_" .. tostring(entry.id),
				magnus = entry.koName == "마그누스",
				effects = effects,
			})
		end)

		return
	end

	local box = {
		x = rect.x + 4,
		y = rect.y + 4,
		w = rect.w - 8,
		h = rect.h - 8,
	}
	local img = entry.image

	if type(img) == "string" then
		img = loadImage(img)
	end

	if not img then
		return
	end

	local iw, ih = img:getDimensions()
	local step = entry.iconScale or 1
	local scale = step
	local pad = 6

	while (scale + step) * iw <= box.w + pad and (scale + step) * ih <= box.h + pad and scale + step <= cap * step do
		scale = scale + step
	end

	if box.w + pad < scale * iw or box.h + pad < scale * ih then
		scale = math.max(1, math.floor(math.min(box.w / iw, box.h / ih)))
	end

	local dx = math.floor(box.x + (box.w - iw * scale) * 0.5 + 0.5)
	local dy = math.floor(box.y + (box.h - ih * scale) * 0.5 + 0.5)

	if solid then
		drawTinted(img, nil, dx, dy, scale, solid)

		return
	end

	local okRender, renderMod = pcall(require, "src.ui.render")
	local shader = entry.outline and okRender and renderMod.getImageOutlineShader and renderMod.getImageOutlineShader()

	if entry.coreDef and entry.outline then
		love.graphics.push("all")
		require("src.ui.widgets").core_rim.draw(entry.coreDef, dx, dy, scale, scale, 0, 0, {
			entry.outline[1],
			entry.outline[2],
			entry.outline[3],
			(entry.outline[4] or 1) * (state.inkAlpha or 1),
		}, 1)
		love.graphics.pop()
	elseif shader then
		local outline = entry.outline

		love.graphics.push("all")
		love.graphics.setShader(shader)
		shader:send("texelStep", { 1 / (iw * scale), 1 / (ih * scale) })
		shader:send("outlineColor", {
			outline[1],
			outline[2],
			outline[3],
			(outline[4] or 1) * (state.inkAlpha or 1),
		})
		shader:send("threshold", 0.01)
		shader:send("radiusPx", 1)
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(img, dx, dy, 0, scale, scale)
		love.graphics.pop()
	end

	love.graphics.setColor(1, 1, 1, state.inkAlpha or 1)
	love.graphics.draw(img, dx, dy, 0, scale, scale)

	if entry.kind == "stone" then
		require("src.ui.effects").stone_grade.draw(state.stoneFilter, entry.grade, img, dx, dy, scale, state.time or 0, state.inkAlpha or 1, entry.index)
	end
end

-- 绘制觉醒星级（最多 3 颗），返回占位宽 25
local function drawStars(count, x, y, color)
	local star = widgetsMod().awakening_star
	local fx = math.floor(x + 0.5)
	local fy = math.floor(y + 0.5)

	for i = 1, 3 do
		star.draw(fx + (i - 1) * 9, fy, 1, i <= count, false, state.inkAlpha or 1, nil, color)
	end

	return 25
end

-- 矩形描边框（可选填充）：先填充再画四条 2px 边
local function drawFrameRect(rect, lineColor, lineAlpha, fillColor, fillAlpha)
	if fillColor then
		setInk(fillColor, fillAlpha or 1)
		love.graphics.rectangle("fill", rect.x, rect.y, rect.w, rect.h)
	end

	setInk(lineColor, lineAlpha)
	love.graphics.rectangle("fill", rect.x, rect.y, rect.w, 2)
	love.graphics.rectangle("fill", rect.x, rect.y + rect.h - 2, rect.w, 2)
	love.graphics.rectangle("fill", rect.x, rect.y + 2, 2, rect.h - 4)
	love.graphics.rectangle("fill", rect.x + rect.w - 2, rect.y + 2, 2, rect.h - 4)
end

local function drawTopLine(x, y, w, color, alpha)
	setInk(color or inkPale, alpha)
	love.graphics.rectangle("fill", x, y, w, 2)
end

-- 单位符号与职业
local SYMS = { "W", "A", "S", "M", "H", "D", "J" }

local symClass = {
	W = "warrior",
	A = "archer",
	S = "spear",
	M = "mage",
	H = "horse",
	D = "duelist",
	J = "joker",
}

local gradeList = { "normal", "advanced", "rare", "legendary", "prism" }

-- 各单位的韩文名（normal 档第二项为立绘资源键）
local unitNames = {
	W = {
		normal = { "전사", "MiniSwordMan" },
		advanced = { "철퇴병" },
		rare = { "투사" },
		legendary = { "해골 투사" },
		prism = { "슬레이어" },
	},
	A = {
		normal = { "궁수", "MiniArcherMan" },
		advanced = { "정찰병" },
		rare = { "총포수" },
		legendary = { "해골궁수" },
		prism = { "명궁" },
	},
	S = {
		normal = { "창병", "MiniSpearMan" },
		advanced = { "보병" },
		rare = { "창투사" },
		legendary = { "백골 창병" },
		prism = { "랜서" },
	},
	M = {
		normal = { "마법사", "MiniMage" },
		advanced = { "마도사" },
		rare = { "비술사" },
		legendary = { "해골술사" },
		prism = { "금단술사" },
	},
	H = {
		normal = { "기병", "MiniHorseMan" },
		advanced = { "철기병" },
		rare = { "경기병" },
		legendary = { "사령기병" },
		prism = { "환수기병" },
	},
	D = {
		normal = { "결투사", "MiniPrinceMan" },
		advanced = { "드루이드" },
		rare = { "수호자" },
		legendary = { "셰이드" },
		prism = { "천사" },
	},
	J = {
		special = { "광대", "Jester" },
	},
}

-- 6 个关卡的敌人名册（boss 为子表）
local enemyStages = {
	{
		"Goblin",
		"GoblinThief",
		"Orc",
		"Orc Axe Raider",
		"Wolf",
		"Charge Orc",
		"Goblin Rider",
		"Warg Orc",
		"Orc War Chief",
		"Orc Berserker",
		"Orc Veteran",
		boss = { "Grimwolf Orc", "Howl Orc", "Orc Arch Shaman" },
	},
	{
		"Eye Crawler",
		"Observer",
		"Eye Bat",
		"Gazer",
		"Stinger Bat",
		"Deceiver",
		"Bat Matron",
		"Cave Brute",
		"Eye Warlock",
		"Cave Devourer",
		boss = { "Beholder", "Venom Maw", "Cave Basilisk" },
	},
	{
		"Dust Hyena",
		"Gnoll Archer",
		"Shield Gnoll",
		"Wasteland Warrior",
		"Blood Assassin",
		"Gnoll Berserker",
		"Cackle Shaman",
		"Pack Chief",
		boss = { "Dunefang", "Bloodtail", "Wasteland Piper" },
	},
	{
		"Canyon Raptor",
		"Axe Lizard",
		"Lizard Hunter",
		"Lizard Guard",
		"Firebreather",
		"Lizard Brute",
		"Lizard Shaman",
		"Greatsword Rider",
		"Crimson Raptor",
		"Lizard Warlord",
		boss = { "Dragonkin Shaman", "Spine Tyrant", "Razorscale Elder" },
	},
	{
		"Imp",
		"Ember Imp",
		"Rascal Imp",
		"Succubus",
		"Clawed Demon",
		"High Demon",
		"Hell Warden",
		"Hell Witch",
		"Hell Enforcer",
		"Demon Lord",
		boss = { "Dark Lord", "Skeleton Dragon", "Doom Dragon" },
	},
	{
		"Space Assassin",
		"Space Guardian",
		"Space Hunter",
		"Space Knight",
		"Space Cavalry",
		"Space Wizard",
		"Crescent Raider",
		"Crystal Guard",
		"Starlight Paladin",
		"Star Priestess",
		boss = { "Twin Star Lords", "Star Judge", "Cosmic Sovereign" },
	},
}

local enemySpriteAlias = {
	Goblin = "MiniGoblin",
	["Orc War Chief"] = "Orc_War_Chief",
	Orc = "MiniOrc",
	GoblinThief = "MiniGoblinThief",
}

-- 敌人名 -> Boss 技能 id
local bossSkillIds = {
	["Dragonkin Shaman"] = "dragonkin_boiling_marsh",
	["Lizard Warlord"] = "lizard_warlord_roar",
	["Cave Basilisk"] = "cave_basilisk_skills",
	["Venom Maw"] = "venom_maw_skills",
	["Space Wizard"] = "spatial_exchange",
	["Star Judge"] = "star_scales",
	["Twin Star Lords"] = "twin_star_barrier",
	["Star Priestess"] = "hammer_rain",
	["Starlight Paladin"] = "starlight_theft",
	["Crystal Guard"] = "crystal_barrier",
	["Crescent Raider"] = "crescent_flurry",
	["Wasteland Piper"] = "wasteland_piper_melody",
	["Space Cavalry"] = "gravity_leap",
	["Space Knight"] = "formation_breaker",
	["Space Hunter"] = "gravity_arrow",
	["Space Guardian"] = "starlight_guard",
	["Space Assassin"] = "rift_shuriken",
	["Doom Dragon"] = "doom_dragon_burn",
	["Skeleton Dragon"] = "skeleton_dragon_soul_backflow",
	["Dark Lord"] = "dark_lord_fear_strike",
	["Demon Lord"] = "demon_lord_dominion",
	["Hell Enforcer"] = "hell_enforcer_execution",
	["Hell Witch"] = "hell_witch_soul_abduction",
	["Hell Warden"] = "hell_warden_blackout",
	["High Demon"] = "demon_drive",
	["Cave Devourer"] = "void_feast",
	["Razorscale Elder"] = "razorscale_rain",
	["Spine Tyrant"] = "reverse_spine_carapace",
}

-- 页签定义
local tabs = {
	{
		id = "units",
		breakGroups = true,
		key = "collection_tab_units",
	},
	{
		id = "enemies",
		breakGroups = true,
		key = "collection_tab_enemies",
	},
	{
		id = "cores",
		cols = 4,
		key = "collection_tab_cores",
	},
	{
		id = "items",
		cols = 4,
		key = "collection_tab_items",
	},
	{
		id = "stones",
		cols = 4,
		key = "collection_tab_stones",
	},
	{
		id = "options",
		cols = 4,
		hidden = true,
		key = "collection_tab_options",
	},
	{
		id = "endless",
		breakGroups = true,
		key = "collection_tab_endless",
	},
}

-- 第 idx 个页签在“可见页签”中的序号（隐藏页签不计）
local function visibleTabIndex(idx)
	local count = 0

	for i = 1, idx do
		if tabs[i] and not tabs[i].hidden then
			count = count + 1
		end
	end

	return math.max(1, count)
end

-- 在已加载的单位资源里按候选键依次查找
local function findUnitAsset(...)
	local units = state.assets and state.assets.units

	if not units then
		return nil
	end

	for i = 1, select("#", ...) do
		local key = select(i, ...)

		if key and units[key] then
			return units[key]
		end
	end

	return nil
end

-- 把单位数值整理成图鉴展示行（aspd 换算为每秒攻击次数×20 取整）
local function unitStats(stats, aspdScale)
	if not stats then
		return nil
	end

	local aspd = tonumber(stats.aspd) or stats.atkPeriod and 1 / stats.atkPeriod or nil

	return {
		{ "hp", stats.hp },
		{ "atk", stats.atk or stats.dmg },
		{ "aspd", aspd and math.floor(aspd * (aspdScale or 20) + 0.5) or nil },
		{ "dist", stats.distance },
	}
end

-- 取晋升选项：调用前后保存/恢复随机数状态，避免污染全局随机序列
local function promotionOptions(entry, grade)
	local promotion = require("src.game.promotion")
	local savedState = love.math.getRandomState()
	local ok, result = pcall(promotion.getPromotionOptions, entry, grade)

	love.math.setRandomState(savedState)

	if ok and type(result) == "table" then
		return result
	end

	return {}
end

-- 单位条目构造（unitsBuilder 内层）：拼装技能/数值/派系等完整条目
local function unitsBuilder(langCode)
	local subclassStats = require("src.game.promotion_stats").subclassStats or {}
	local okEnemySkills, enemySkills = pcall(require, "src.game.enemy_skills")
	local paladinBase = okEnemySkills and enemySkills.starlight_paladin and enemySkills.starlight_paladin.baseUnitStats or {}
	local skill = require("src.data.skill")
	local faction = require("src.data.faction")
	local groups = {}
	local entries = {}

	for si, sym in ipairs(SYMS) do
		local label

		if sym == "J" then
			label = lang.translateUnitName("광대", langCode)
		else
			label = translate("merc_contract_unit_" .. sym, sym)
		end

		local groupDef = {
			id = sym,
			label = label,
			icon = "src/sprites/icons/" .. symClass[sym] .. "_tooltip.png",
			tab = "class_" .. symClass[sym],
		}

		groups[si] = groupDef

		for _, grade in ipairs(sym == "J" and { "special" } or gradeList) do
			local nameInfo = unitNames[sym][grade]

			-- 单个单位条目（捕获当前 sym/grade 的上下文）
			local function makeEntry(rank, subclass, subclassName, assetKey, parent)
				local stats = subclassStats[subclass] or subclassStats[subclassName] or assetKey and subclassStats[assetKey]

				if not stats and rank == 1 then
					stats = paladinBase[sym]
				end

				local skills = skill.getSkillsForUnit({
					sym = sym,
					rank = rank,
					subclass = subclass,
					subclassKey = assetKey or subclass,
					subclassName = subclassName,
					id = subclass,
					name = subclassName,
				})
				local entry = {
					kind = "unit",
					id = subclass,
					sym = sym,
					grade = grade,
					rank = rank,
					group = si,
					name = lang.translateUnitName(subclassName, langCode),
					koName = subclassName,
					tone = gradeTones[grade] or gradeTones.normal,
					asset = findUnitAsset(assetKey, subclass, subclassName),
					stats = unitStats(stats),
					skill = skills and skills[1],
					parent = parent,
					children = {},
					faction = faction.byClass and (faction.byClass[subclass] or faction.byClass[subclassName] or assetKey and faction.byClass[assetKey]),
					effects = {
						grade = grade,
						sym = sym,
						jackpot5th = grade == "prism",
					},
				}

				if parent then
					parent.children[#parent.children + 1] = entry
				end

				return entry
			end

			local subclass = grade ~= "normal" and grade ~= "special" and nameInfo[1] or nil
			local gradeEntries = {
				makeEntry(1, nameInfo[1], nameInfo[1], nameInfo[2], nil),
			}

			for _, opt2 in ipairs(promotionOptions({
				sym = sym,
				grade = grade,
				subclass = subclass,
				subclassName = subclass,
				subclassKey = subclass,
				jackpot5th = grade == "prism",
			}, 2)) do
				local entry2 = makeEntry(2, opt2.id, opt2.name or opt2.id, opt2.asset, gradeEntries[1])

				gradeEntries[#gradeEntries + 1] = entry2

				local opt3 = promotionOptions({
					sym = sym,
					grade = grade,
					subclass = opt2.id,
					subclassName = opt2.name,
					subclassKey = opt2.asset or opt2.id,
					jackpot5th = grade == "prism",
				}, 3)[1]

				if opt3 then
					gradeEntries[#gradeEntries + 1] = makeEntry(3, opt3.id, opt3.name or opt3.id, opt3.asset, entry2)
				end
			end

			for _, e in ipairs(gradeEntries) do
				entries[#entries + 1] = e
			end
		end
	end

	return groups, entries
end

-- 敌人条目构造（enemiesBuilder 内层）
local function enemiesBuilder(langCode)
	local groups = {}
	local entries = {}

	for stageIdx, stageNames in ipairs(enemyStages) do
		groups[stageIdx] = {
			id = stageIdx,
			label = translate("menu_stage_name_" .. stageIdx, tostring(stageIdx)),
			number = stageIdx,
			tab = "stage" .. stageIdx,
		}

		local function addEnemy(name, boss)
			local skillId = bossSkillIds[name]
			local key = "collection_enemy." .. name
			local koName = (lang.getEnemyName(name, nil, "ko") or name):gsub("%s*%b()%s*$", "")
			local descText = lang.getText(key .. ".desc", langCode)
			local traitText = lang.getText(key .. ".trait", langCode)
			local skillText = lang.getText(key .. ".skill", langCode)
			local entry = {
				kind = "enemy",
				id = name,
				koName = koName,
				group = stageIdx,
				boss = boss,
				name = (lang.getEnemyName(name, nil, langCode) or name):gsub("%s*%b()%s*$", ""),
				tone = boss and gradeTones.legendary or inkMid,
				asset = findUnitAsset(enemySpriteAlias[name], name, koName .. " (" .. name .. ")", name:gsub(" ", "_"), koName),
				portraitCenterX = name == "Spine Tyrant" and 20 or nil,
				portraitOffsetX = name == "Skeleton Dragon" and -12 or name == "Doom Dragon" and -4 or name == "Cosmic Sovereign" and -1 or nil,
				desc = descText ~= key .. ".desc" and descText or nil,
				traitText = traitText ~= key .. ".trait" and traitText or nil,
				skillText = skillText ~= key .. ".skill" and skillText or skillId and lang.getText("enemy.skill." .. skillId .. ".short", langCode) or nil,
			}

			entries[#entries + 1] = entry

			if entry.skillText == "enemy.skill." .. tostring(skillId) .. ".short" then
				entry.skillText = nil
			end
		end

		for _, name in ipairs(stageNames) do
			addEnemy(name, false)
		end

		for _, name in ipairs(stageNames.boss or {}) do
			addEnemy(name, true)
		end
	end

	return groups, entries
end

-- 稀有度分组列表（键 -> {id,label,tone,rarity}）
local function rarityGroups(keys)
	local out = {}

	for i, key in ipairs(keys) do
		out[i] = {
			id = key,
			label = rarityInfo[key].label,
			tone = rarityInfo[key].tone,
			rarity = key,
		}
	end

	return out
end

-- 按 group 排序（组内保持原顺序，用 _order 做稳定键）
local function sortByGroup(list)
	for i, e in ipairs(list) do
		e._order = i
	end

	table.sort(list, function (a, b)
		if a.group ~= b.group then
			return a.group < b.group
		end

		return a._order < b._order
	end)
end

local function coresBuilder(langCode)
	local cores = require("src.game.cores")
	local machines = require("src.game.machines")
	local groups = rarityGroups({ "C", "U", "R", "L" })
	local groupOf = {
		C = 1,
		U = 2,
		R = 3,
		L = 4,
	}
	local entries = {}

	for _, id in ipairs(cores.getIds and cores.getIds() or {}) do
		local def = cores.getById(id)

		if def then
			local trigger = lang.getCoreTrigger and lang.getCoreTrigger(def.key, def.triggerText, langCode) or def.triggerText
			local _, outline = cores.getRarity(def)
			local machine = machines.coreMachine(def)

			entries[#entries + 1] = {
				kind = "core",
				id = def.key or def.id,
				group = groupOf[def.rarity] or 1,
				rarity = def.rarity or "C",
				name = lang.getCoreName(def.key, def.name, langCode),
				tone = (rarityInfo[def.rarity] or rarityInfo.C).tone,
				image = cores.getIcon(def),
				coreDef = def,
				outline = outline,
				rarityInk = outline,
				desc = lang.getCoreDesc(def.key, def.desc, langCode),
				trigger = trigger and trigger ~= "" and trigger or nil,
				descHighlights = def.descHighlights,
				machine = machine,
				machineLabel = machine == "nudge" and lang.getText("collection_core_nudge_only", langCode) or machine == "blast" and lang.getText("collection_core_blast_only", langCode) or nil,
			}
		end
	end

	sortByGroup(entries)

	return groups, entries
end

-- 拆出文本末尾括号中的数字段（如 "공격력 (12)" 且数字与 num 一致时）
local function splitParenthetical(text, num)
	local head, paren = tostring(text or ""):match("^(.-)%s*%(([^()]*%d[^()]*)%)%s*$")

	if head and paren:gsub("%D", "") == tostring(num) then
		return head, paren
	end

	return text
end

local function itemsBuilder(langCode)
	local item = require("src.game.item")
	local groups = rarityGroups({ "C", "U", "R", "L" })
	local groupOf = {
		C = 1,
		U = 2,
		R = 3,
		L = 4,
	}
	local entries = {}
	local levelFormat

	for _, def in ipairs(item.getAll() or {}) do
		local levels = {}
		local same = true
		local maxLv = math.max(1, tonumber(def.maxLevel) or 1)

		for lv = 1, maxLv do
			local effect = def.getEffectDescription and def:getEffectDescription(lv) or def.effect
			local text, paren = splitParenthetical(lang.getItemEffect(def.id, lv, effect, langCode), lv)

			if paren and not levelFormat then
				levelFormat = paren:gsub("%%", "%%%%"):gsub("%d+", "%%d")
			end

			levels[#levels + 1] = text

			if text ~= levels[1] then
				same = false
			end
		end

		local _, rarityInk = item.getRarity(def)

		entries[#entries + 1] = {
			kind = "item",
			id = def.id,
			group = groupOf[def.rarity] or 1,
			rarity = def.rarity or "C",
			name = lang.getItemName(def.id, def.name, langCode),
			tone = (rarityInfo[def.rarity] or rarityInfo.C).tone,
			image = item.getIcon(def),
			levels = levels,
			levelsSame = same,
			rarityInk = rarityInk,
			typeLabel = translate(def.type == "TRAINING" and "item_type_training" or "item_type_battle", def.typeKo),
		}
	end

	levelFormat = levelFormat or "Lv.%d"

	for _, e in ipairs(entries) do
		e.levelLabels = {}

		for lv = 1, #e.levels do
			e.levelLabels[lv] = levelFormat:format(lv)
		end
	end

	sortByGroup(entries)

	return groups, entries
end

local function stonesBuilder(langCode)
	local stone = require("src.game.stone")
	local gradeOrder = { "C", "B", "A" }
	local groupIndex = {}
	local groups = {}

	for i, g in ipairs(gradeOrder) do
		groupIndex[g] = i
		groups[i] = {
			id = g,
			label = g,
			icon = "src/sprites/icons/stoneicon/00" .. g .. "grade.png",
		}
	end

	local entries = {}

	for _, def in ipairs(stone.getAll() or {}) do
		if not groupIndex[def.grade] then
			gradeOrder[#gradeOrder + 1] = def.grade
			groupIndex[def.grade] = #gradeOrder
			groups[#gradeOrder] = {
				id = def.grade,
				label = tostring(def.grade),
			}
		end

		local desc = lang.getStoneDesc(def.key, def.desc, langCode)

		if not desc or desc == "" then
			desc = translate("collection_stone_summon_one", "유닛 1명 소환")
		end

		entries[#entries + 1] = {
			iconScale = 2,
			kind = "stone",
			id = def.key,
			group = groupIndex[def.grade],
			grade = def.grade,
			unlock = def.unlock,
			name = lang.getStoneName(def.key, def.name, langCode),
			tone = inkDark,
			image = def.icon,
			desc = desc and desc ~= "" and desc or nil,
			probs = def.probs,
			special = def.special,
			gradeIcon = "src/sprites/icons/stoneicon/00" .. tostring(def.grade) .. "grade.png",
			outline = require("src.ui.effects").stone_grade.outline(def.grade),
		}
	end

	sortByGroup(entries)

	return groups, entries
end

local function optionsBuilder(langCode)
	local randomoption = require("src.data.randomoption")
	local groups = rarityGroups({ "C", "R", "L" })
	local groupOf = {
		C = 1,
		R = 2,
		L = 3,
	}
	local entries = {}

	for _, opt in ipairs(randomoption.catalog or {}) do
		local rarity = rarityKeyByName[opt.rarity] or "C"

		entries[#entries + 1] = {
			iconScale = 2,
			kind = "option",
			id = opt.id,
			group = groupOf[rarity],
			rarity = rarity,
			name = lang.getImprintName(opt.id, opt.name, langCode),
			tone = rarityInfo[rarity].tone,
			image = randomoption.getIconPath(opt),
			desc = lang.getRandomOptionEffect(opt.id, opt.effect, langCode),
			source = opt.source,
			variants = opt.variants,
		}
	end

	sortByGroup(entries)

	return groups, entries
end

local SAMPLE = require("src.ui.endless_look").SAMPLE

-- 无尽条目的立绘资源：找到敌人资源并按需换上无尽外观图
local function endlessPortrait(name, depth, look)
	local koName = (lang.getEnemyName(name, nil, "ko") or name):gsub("%s*%b()%s*$", "")
	local asset = findUnitAsset(enemySpriteAlias[name], name, koName .. " (" .. name .. ")", name:gsub(" ", "_"), koName)

	if not asset then
		return nil
	end

	local foundKey

	for k, v in pairs(state.assets and state.assets.units or {}) do
		if v == asset then
			foundKey = k

			break
		end
	end

	local img = foundKey and require("src.ui.endless_look").image(foundKey, depth, look)

	if not img then
		return asset, foundKey
	end

	return setmetatable({
		image = img,
	}, {
		__index = asset,
	}), foundKey
end

local function endlessBuilder(langCode)
	local endless = require("src.game.endless")
	local look = require("src.ui.endless_look")
	local groups = {}
	local entries = {}

	groups[1] = {
		id = "tribes",
		number = 1,
		tab = "tribes",
		label = translate("collection_endless_tribes", "Tribes"),
	}

	for i, tribe in ipairs(endless.TRIBES) do
		local asset = endlessPortrait(SAMPLE[(i - 1) % #SAMPLE + 1], i, nil)

		entries[#entries + 1] = {
			endless = "tribe",
			group = 1,
			kind = "enemy",
			endlessId = tribe,
			id = "endless_tribe_" .. tribe,
			name = translate("endless_tribe_" .. tribe .. "_name", tribe),
			tone = inkMid,
			asset = asset,
			desc = translate("endless_tribe_" .. tribe .. "_intro", ""),
			traitText = translate("endless_tribe_" .. tribe .. "_trait", ""),
			endlessTag = translate("collection_endless_tribes", "Tribes"),
		}
	end

	for stage = 1, endless.STAGES do
		local groupIdx = #groups + 1

		groups[groupIdx] = {
			id = "endless" .. stage,
			label = translate("menu_stage_name_" .. stage, tostring(stage)),
			number = stage,
			tab = "stage" .. stage,
		}

		for _, fam in ipairs(endless.ELITE_FAMILY[stage]) do
			local asset, skin = endlessPortrait(SAMPLE[stage], 1, look.KIND[fam] and look.KIND[fam].look or nil)
			local eliteDef = endless.ELITES[fam] or {}

			entries[#entries + 1] = {
				endless = "elite",
				kind = "enemy",
				endlessId = fam,
				endlessStage = stage,
				id = "endless_elite_" .. stage .. "_" .. fam,
				group = groupIdx,
				name = translate("endless_elite_" .. fam .. "_name", fam),
				tone = gradeTones.rare or inkMid,
				asset = asset,
				endlessSkin = skin,
				endlessLook = {
					depth = 1,
					elite = {
						kinds = { fam },
						set = {
							[fam] = true,
						},
						scale = eliteDef.scale or 1,
					},
				},
				endlessScale = eliteDef.scale or 1,
				endlessAlpha = fam == "wraith" and look.KIND.wraith.alpha or nil,
				traitText = translate("endless_elite_" .. fam .. "_desc", ""),
				endlessTag = translate("menu_stage_name_" .. stage, tostring(stage)),
			}
		end

		local bossName = (enemyStages[stage] and enemyStages[stage].boss or {})[3]

		if bossName then
			local asset, skin = endlessPortrait(bossName, 6, nil)

			entries[#entries + 1] = {
				endless = "gatekeeper",
				boss = true,
				kind = "enemy",
				endlessStage = stage,
				id = "endless_gatekeeper_" .. stage,
				group = groupIdx,
				name = (lang.getEnemyName(bossName, nil, langCode) or bossName):gsub("%s*%b()%s*$", ""),
				tone = gradeTones.legendary,
				asset = asset,
				endlessSkin = skin,
				endlessLook = {
					depth = 6,
					boss = {
						step = 1,
					},
				},
				desc = translate("endless_gatekeeper_desc", ""),
				endlessTag = translate("menu_stage_name_" .. stage, tostring(stage)),
			}
		end
	end

	return groups, entries
end

-- 各页签的条目构造函数
local builders = {
	units = unitsBuilder,
	enemies = enemiesBuilder,
	cores = coresBuilder,
	items = itemsBuilder,
	stones = stonesBuilder,
	options = optionsBuilder,
	endless = endlessBuilder,
}

-- 章节缓存：lang/assets 任一变化即整表作废重建
local chapterCache = {}

function M.chapter(tabIdx)
	local langCode = currentLang()

	if chapterCache.lang ~= langCode or chapterCache.assets ~= state.assets then
		chapterCache = {
			lang = langCode,
			assets = state.assets,
		}
	end

	local cached = chapterCache[tabIdx]

	if cached then
		return cached
	end

	local tabDef = tabs[tabIdx]
	local builder = builders[tabDef.id]

	if builder then
		local ok, groups, entries = pcall(builder, langCode)

		if not ok then
			print("[collection] " .. tabDef.id .. " chapter failed: " .. tostring(groups))
			groups, entries = {}, {}
		end

		for i, e in ipairs(entries) do
			e.index = i
		end

		cached = {
			tab = tabDef,
			groups = groups,
			entries = entries,
		}
		chapterCache[tabIdx] = cached
	end

	return cached
end

-- 完成度统计：返回 (未见条目数, 条目总数)，按 kind:id:grade 去重
function M.completion(tabId)
	local builder = builders[tabId]

	if not builder or tabId ~= "units" and tabId ~= "enemies" and tabId ~= "cores" and tabId ~= "items" then
		return nil
	end

	local ok, _, entries = pcall(builder, "ko")

	if not ok or type(entries) ~= "table" or #entries == 0 then
		return nil
	end

	local unseenCount = 0
	local seenSet = {}

	for _, e in ipairs(entries) do
		local key = tostring(e.kind) .. ":" .. tostring(e.id) .. ":" .. tostring(e.grade)

		if not seenSet[key] then
			seenSet[key] = true

			if entryUnseen(e) then
				unseenCount = unseenCount + 1
			end
		end
	end

	local total = 0

	for _ in pairs(seenSet) do
		total = total + 1
	end

	return unseenCount, total
end

-- 把全部条目登记进发现系统（作弊/调试用）
function M.recordAll()
	local discovery = require("src.game.discovery")

	for _, tabId in ipairs({ "units", "enemies", "items", "cores" }) do
		local ok, _, entries = pcall(builders[tabId], "ko")
		local list = ok and type(entries) == "table" and entries or {}

		for _, e in ipairs(list) do
			if e.kind == "unit" then
				discovery.unit({
					sym = e.sym,
					grade = e.grade,
					rank = e.rank,
					subclass = e.id,
				})
			elseif e.kind == "enemy" then
				discovery.enemy(e.id)
			elseif e.kind == "item" then
				discovery.item(tostring(e.id))
			elseif e.kind == "core" then
				discovery.core({
					id = e.id,
				})
			end
		end
	end
end

-- 布局表（A 布局在后面定义）
local layouts = {}

local pageSizes = {
	A = 9,
}

-- 把章节条目分页（结果缓存在 view._pages[layout]，条目回填 _page）
function M._pages(view, layout)
	view._pages = view._pages or {}

	local pages = view._pages[layout]

	if pages then
		return pages
	end

	pages = {}

	local perPage = pageSizes[layout] or 25

	if layout == "A" and view.tab.cols then
		perPage = view.tab.cols * view.tab.cols
	end

	local current

	for _, e in ipairs(view.entries) do
		if not current or perPage <= #current.entries or view.tab.breakGroups and current.group ~= e.group then
			current = {
				entries = {},
				group = e.group,
			}
			pages[#pages + 1] = current
		end

		current.entries[#current.entries + 1] = e
		e._page = e._page or {}
		e._page[layout] = #pages
	end

	view._pages[layout] = pages

	return pages
end

-- 每个页签的浏览位置（选中项/页码），按需创建
local function tabPos(tabIdx)
	if not state.pos[tabIdx] then
		state.pos[tabIdx] = {
			sel = 1,
		}
	end

	return state.pos[tabIdx]
end

-- 当前浏览状态的快照（供派系视图等外部消费者使用）
local function viewSnapshot()
	local pos = tabPos(state.tab)

	return {
		tab = state.tab,
		layout = state.layout,
		sel = pos.sel,
		page = pos.page,
		note = state.note,
		faction = tabs[state.tab] and tabs[state.tab].id == "units" and state.faction or nil,
	}
end

-- 把快照解析成 (章节视图, 分页, 当前页, 选中条目)
local function resolveView(snap)
	if snap.faction and M.Fx and M.Fx.view then
		return M.Fx.view(snap)
	end

	local view = M.chapter(snap.tab)
	local pages = M._pages(view, snap.layout)
	local entry = view.entries[snap.sel] or view.entries[1]
	local page = snap.page or entry and entry._page and entry._page[snap.layout] or 1

	return view, pages, clamp(page, 1, math.max(1, #pages)), entry
end

-- 登记一个可点击区域（同时通知手柄控制器标记焦点）
local function addHit(id, rect, action, keep, isDefault)
	if state.capturing then
		return
	end

	local hit = {
		id = id,
		x = rect.x,
		y = rect.y,
		w = rect.w,
		h = rect.h,
		action = action,
		keep = keep,
	}

	state.hits[#state.hits + 1] = hit

	local ctrl = rawget(_G, "Controller")

	if ctrl and ctrl.mark and not state.fxNoMark then
		ctrl.mark("collection", id, rect.x, rect.y, rect.w, rect.h, isDefault and {
			default = true,
		} or nil)
	end

	return hit
end

local function isHover(id)
	return state.hover == id and not state.capturing
end

local function isPressed(id)
	return state.pressed == id and state.hover == id and not state.capturing
end

local function scrollTo(view, offset, snapTo)
	if snapTo then
		widgetsMod().smooth_scroll.snap(view, "offset", offset, view.overflow or 0)
	else
		widgetsMod().smooth_scroll.to(view, "offset", offset, view.overflow or 0)
	end
end

-- 绘制阅读区滚动条（轨道/滑块/上下箭头，并登记命中区）
local function drawScrollbar(view, key)
	local inset = math.max(0, math.min(8, math.floor((view.h - 8) * 0.5)))

	if inset < 4 then
		inset = 0
	end

	local trackX = view.x + view.w - 4
	local trackY = view.y + inset
	local trackH = view.h - 2 * inset
	local contentH = view.scrollState.contentHeight
	local thumbH = math.min(trackH, math.max(8, math.floor(trackH * (contentH - view.overflow) / contentH)))
	local thumbY = trackY + math.floor((trackH - thumbH) * view.offset / view.overflow + 0.5)

	view.track = {
		x = trackX - 3,
		y = trackY,
		w = 10,
		h = trackH,
	}
	view.thumb = {
		x = trackX - 3,
		y = thumbY,
		w = 10,
		h = thumbH,
	}

	local hoverId = "read:" .. key
	local hovering = state.hover and state.hover:sub(1, #hoverId) == hoverId and not state.capturing or false

	setInk(inkPaper)
	love.graphics.rectangle("fill", trackX + 1, trackY, 2, trackH)
	setInk(hovering and inkRed or inkMid, 0.85)
	love.graphics.rectangle("fill", trackX, thumbY, 4, thumbH)

	for _, dir in ipairs(0 < inset and { -1, 1 } or {}) do
		local edgeY = view.y

		if 0 <= dir then
			edgeY = view.y + view.h - inset
		end

		local active = dir < 0 and 0 < view.offset or 0 < dir and view.offset < view.overflow

		setInk(inkMid, active and 0.9 or 0.35)

		local cy = edgeY + math.floor((inset - 4) * 0.5) + (0 < dir and 2 or 0)

		love.graphics.rectangle("fill", trackX + 1, cy, 2, 2)
		love.graphics.rectangle("fill", trackX - 1, cy - dir * 2, 2, 2)
		love.graphics.rectangle("fill", trackX + 3, cy - dir * 2, 2, 2)
		addHit(hoverId .. (dir < 0 and ":up" or ":down"), {
			x = trackX - 3,
			y = edgeY,
			w = 10,
			h = inset,
		}, {
			kind = "readStep",
			view = view,
			dir = dir,
		})
	end

	addHit(hoverId .. ":track", view.track, {
		kind = "readTrack",
		view = view,
	})
	addHit(hoverId .. ":thumb", view.thumb, {
		kind = "readThumb",
		view = view,
	})
end

-- 绘制可滚动的阅读文本（带滚动视图状态缓存）
local function drawReadingText(text, x, y, w, h, key, lineGap, drawFn)
	local tf = widgetsMod().text_fit
	local font = titleFont()
	local opts = {
		lang = currentLang(),
		lineH = font:getHeight() + (lineGap or 4),
		wrap = wrapRich,
		inkBottomPx = 8,
		allowSmall = false,
	}
	local block = tf.fitBlock(text, w, h, font, opts)
	local drawW = w

	if block.scroll then
		drawW = w - 12
		block = tf.fitBlock(text, drawW, h, font, opts)
	end

	key = key or text

	local view = state.reading[key]

	if not (view and view.text == text and view.font == font) then
		view = {
			text = text,
			font = font,
			offset = 0,
		}
	end

	if state.capturing then
		view = {
			text = text,
			font = font,
			offset = view.offset,
		}
	end

	view.x = x
	view.y = y
	view.w = w
	view.h = h

	setInk(inkDark)

	view.scrollState = tf.drawBlock(block, x, y, drawW, h, {
		key = "codex:" .. key,
		draw = drawFn or drawRichLine,
		offset = view.offset,
		scrollState = view.scrollState,
		manual = true,
		wholeLines = true,
	})

	if view.scrollState then
		view.lineH = block.lineH
		view.overflow = view.scrollState.overflow
		view.offset = clamp(view.offset, 0, view.overflow)

		if not state.capturing then
			state.reading[key] = view
			state.readingViews[#state.readingViews + 1] = view
		end

		drawScrollbar(view, key)
	end
end

local PREFIX = "src/sprites/background/menu/collection_"

local nineCache = setmetatable({}, {
	__mode = "k",
})

-- 九宫格绘制（四角固定、边/中心拉伸），quad 按 (图, 边宽) 缓存
local function nineSlice(img, x, y, w, h, border)
	if not img then
		return
	end

	local iw, ih = img:getDimensions()
	local cache = nineCache[img]

	if not cache then
		cache = {}
		nineCache[img] = cache
	end

	local quads = cache[border]

	if not quads then
		quads = {}

		local xs = { 0, border, iw - border, iw }
		local ys = { 0, border, ih - border, ih }

		for row = 1, 3 do
			for col = 1, 3 do
				local idx = (row - 1) * 3 + col

				quads[idx] = love.graphics.newQuad(xs[col], ys[row], xs[col + 1] - xs[col], ys[row + 1] - ys[row], iw, ih)
			end
		end

		cache[border] = quads
	end

	local cw = border * S
	local cols = { cw, w - 2 * cw, cw }
	local rows = { cw, h - 2 * cw, cw }
	local srcCols = { border, iw - 2 * border, border }
	local srcRows = { border, ih - 2 * border, border }
	local cy = y

	for row = 1, 3 do
		local cx = x

		for col = 1, 3 do
			if 0 < cols[col] and 0 < rows[row] then
				love.graphics.draw(img, quads[(row - 1) * 3 + col], cx, cy, 0, cols[col] / srcCols[col], rows[row] / srcRows[row])
			end

			cx = cx + cols[col]
		end

		cy = cy + rows[row]
	end
end

-- 书页底板（九宫格）
local function drawPlate(x, y, w, h)
	love.graphics.setColor(1, 1, 1, state.inkAlpha or 1)
	nineSlice(loadImage(PREFIX .. "plate.png"), x, y, w, h or 24, S)
end

local muteA = { 0.68, 0.6, 0.58 }
local muteB = { 0.82, 0.76, 0.72 }

-- 稀有度墨色（条目头部标签用）
local rarityInk = {
	U = rgb(110, 138, 111),
	R = rgb(88, 119, 163),
	L = rgb(207, 151, 67),
}

-- 绘制图鉴图标（道具类带稀有度底衬；尺寸与原图不符时用九宫格拉伸）
local function drawIcon(name, cx, cy, color, size, entry)
	local img = loadImage(PREFIX .. name .. ".png")

	if not img then
		return
	end

	local bg = entry and entry.kind == "item" and rarityInk[entry.rarity] or false

	if bg then
		local w = size or img:getWidth() * S

		setInk(bg)
		love.graphics.rectangle("fill", cx + S, cy + S, w - 2 * S, w - 2 * S)
	end

	color = color or WHITE

	love.graphics.setColor(color[1], color[2], color[3], state.inkAlpha or 1)

	if size and size ~= img:getWidth() * S then
		nineSlice(img, cx, cy, size, size, 6)
	else
		love.graphics.draw(img, cx, cy, 0, S, S)
	end
end

-- 翻页箭头（dir<0 时水平翻转绘制）
local function drawArrow(dir, x, y, mode)
	local img = loadImage(PREFIX .. "arrow.png")

	if not img then
		return
	end

	local alpha = state.inkAlpha or 1

	if mode == "hover" then
		love.graphics.setColor(0.332, 0.306, 0.526, alpha)
	elseif mode == "off" then
		love.graphics.setColor(1, 1, 1, alpha * 0.45)
	else
		love.graphics.setColor(0.856, 0.775, 0.707, alpha)
	end

	local w = img:getWidth() * S

	if dir < 0 then
		love.graphics.draw(img, x, y, 0, S, S)
	else
		love.graphics.draw(img, x + w, y, 0, -S, S)
	end
end

-- 纸框：四边 + 四角饰图
local function drawFrame(x, y, w, h)
	setInk(inkPaper)
	love.graphics.rectangle("fill", x, y, w, S)
	love.graphics.rectangle("fill", x, y + h - S, w, S)
	love.graphics.rectangle("fill", x, y, S, h)
	love.graphics.rectangle("fill", x + w - S, y, S, h)

	local corner = loadImage(PREFIX .. "corner.png")

	if corner then
		love.graphics.setColor(1, 1, 1, state.inkAlpha or 1)
		love.graphics.draw(corner, x, y, 0, S, S)
		love.graphics.draw(corner, x + w, y, 0, -S, S)
		love.graphics.draw(corner, x, y + h, 0, S, -S)
		love.graphics.draw(corner, x + w, y + h, 0, -S, -S)
	end
end

-- 条目的标签组（品阶/分组/派系/关卡/Boss/稀有度/类型/等级）
local function entryTags(entry)
	local tags = {}

	if entry.kind == "unit" then
		tags[#tags + 1] = {
			lang.getGradeLabel(entry.grade, nil, currentLang()),
			entry.tone,
			[4] = entry.grade,
		}

		local groupDef = M.chapter(1).groups[entry.group]

		if groupDef then
			tags[#tags + 1] = {
				groupDef.label,
				inkMid,
			}
		end

		if entry.faction then
			tags[#tags + 1] = {
				translate("faction." .. entry.faction, entry.faction),
				inkMid,
				"src/sprites/icons/sloticons/" .. entry.faction .. ".png",
			}
		end
	elseif entry.kind == "enemy" and entry.endless then
		tags[#tags + 1] = {
			entry.endlessTag or "",
			inkMid,
		}

		if entry.endless == "gatekeeper" then
			tags[#tags + 1] = {
				translate("endless_gatekeeper_name", ""),
				gradeTones.legendary,
			}
		end
	elseif entry.kind == "enemy" then
		tags[#tags + 1] = {
			translate("menu_stage_name_" .. entry.group, tostring(entry.group)),
			inkMid,
		}

		if entry.boss then
			tags[#tags + 1] = {
				translate("wave_countdown_boss", "BOSS"),
				gradeTones.legendary,
			}
		end
	elseif entry.kind == "core" or entry.kind == "option" then
		tags[#tags + 1] = {
			rarityInfo[entry.rarity].label,
			entry.tone,
			[4] = rarityInfo[entry.rarity].grade,
		}
	elseif entry.kind == "item" then
		tags[#tags + 1] = {
			rarityInfo[entry.rarity].label,
			entry.tone,
			[4] = rarityInfo[entry.rarity].grade,
		}
		tags[#tags + 1] = {
			entry.typeLabel,
			inkMid,
		}
	elseif entry.kind == "stone" then
		tags[#tags + 1] = {
			tostring(entry.grade),
			inkDark,
			entry.gradeIcon,
		}
	end

	return tags
end

-- 道具等级页签/头部（itemLevel 子表）
local itemLevel = {}

itemLevel.level = function (entry)
	if state.itemLevel and state.itemLevel.id == entry.id and entry.levels and entry.levels[state.itemLevel.level] then
		return state.itemLevel.level or 1
	end

	return 1
end

itemLevel.has = function (entry)
	return entry.kind == "item" and 1 < #(entry.levels or {}) and not entry.levelsSame or false
end

itemLevel.body = function (entry)
	return entry.levels[itemLevel.level(entry)] or ""
end

do
	local paperInk = rgb(216, 211, 175)

local graphics = love.graphics

local function fillRect(color, x, y, w, h)
	setInk(color)
	graphics.rectangle("fill", x, y, w, h)
end

local function lerpColor(a, b, t)
	return {
		a[1] + (b[1] - a[1]) * t,
		a[2] + (b[2] - a[2]) * t,
		a[3] + (b[3] - a[3]) * t,
	}
end

-- 框形填充 A：顶条 + 下方整片
local function frameInsetA(color, x, y, w, h)
	fillRect(color, x + 2, y, w - 2 * 2, 2)
	fillRect(color, x, y + 2, w, h - 2)
end

-- 框形填充 B：顶条 + 左右两条
local function frameInsetB(color, x, y, w, h)
	fillRect(color, x + 2, y, w - 2 * 2, 2)
	fillRect(color, x, y + 2, 2, h - 2)
	fillRect(color, x + w - 2, y + 2, 2, h - 2)
end

-- 等级页签的升起缓动（smoothstep；截图时为 0）
local function easedLv(id)
	if state.capturing then
		return 0
	end

	local t = state.lvU[id] or 0

	return t * t * (3 - 2 * t)
end

-- 拆分等级标签的文字与数字尾（如 "공격력 12" -> "공격력", "12"）
local function splitLabelNum(text)
	local head, num = tostring(text):match("^(.-)%s*(%d+)$")

	return head or "", num or tostring(text)
end

itemLevel.tabs = function (entry, rect)
	if not itemLevel.has(entry) then
		return
	end

	local fontA = bodyFont()
	local fontB = titleFont()
	local cur = itemLevel.level(entry)
	local motion = require("src.ui.effects").codex_tab_motion
	local tabX = rect.x + 12
	local topY = rect.y

	for i, label in ipairs(entry.levelLabels) do
		local id = "itemlv" .. i
		local prefix, num = splitLabelNum(label)
		local preW = textW(fontA, 1, prefix)
		local numW = textW(fontB, 1, num)
		local tabW = preW + 3 + numW + 2 + 12

		if i ~= cur then
			local eased = easedLv(id)
			local _, py = motion.position(tabX, topY - 16 - 3 * eased)
			local color = isHover(id) and inkRed or lerpColor(inkDark, inkRed, eased)

			withScissor({
				x = tabX,
				y = py - 2,
				w = tabW,
				h = topY - py + 2,
			}, function ()
				-- 渐变两端颜色为 paperInk/inkPale（行为测试逐行一致）
				frameInsetA(lerpColor(paperInk, inkPale, 0.45 * eased), tabX, py, tabW, topY - py + 2)
			end)
			drawFitted(prefix, tabX + 6, py + 2, preW, 12, color, {
				key = "itemtabpre:" .. prefix,
			})
			drawFitted(num, tabX + 6 + preW + 3, py + 1, numW, 14, color, {
				font = fontB,
				key = "itemtabnum:" .. num,
			})
		else
			local tabTop = topY - 18

			frameInsetA(paperInk, tabX, tabTop, tabW, topY + 2 - tabTop)
			frameInsetB(inkPaper, tabX, tabTop, tabW, topY + 2 - tabTop)
			drawFitted(prefix, tabX + 6, tabTop + 4, preW, 12, inkDark, {
				key = "itemtabpre:" .. prefix,
			})
			drawFitted(num, tabX + 6 + preW + 3, tabTop + 2, numW, 14, WHITE, {
				title = true,
				font = fontB,
				key = "itemtabnum:" .. num,
			})
		end

		addHit(id, {
			x = tabX,
			y = topY - 18,
			w = tabW,
			h = 18,
		}, {
			kind = "itemLevel",
			id = entry.id,
			level = i,
		}, true)

		tabX = tabX + tabW + 2
	end
end

itemLevel.boxDrop = function (entry)
	return itemLevel.has(entry) and 16 or 0
end

itemLevel.head = function (entry, name, fill, x, y, w)
	drawFitted(name, x, y + 10, w, 18, fill, {
		title = true,
		font = titleFont(),
		fill = fill,
		key = "raritytag:" .. name,
	})
	drawFitted(entry.typeLabel, x, y + 31, w, 12, inkMid, {
		key = "itemtype:" .. entry.typeLabel,
	})
end

end

-- 命运石概率（stoneOdds 子表）
local stoneOdds = {}

do
	local gradeOrder6 = { "normal", "advanced", "special", "rare", "legendary", "prism" }

local HEAD_W = 128

local function formatPct(p)
	return (string.format("%.2f", p * 100):gsub("0+$", ""):gsub("%.$", "")) .. "%"
end


stoneOdds.rows = function (entry)
	local rows = {}
	local probs = require("src.game.stone").effectiveProbs(entry.probs)

	for _, grade in ipairs(gradeOrder6) do
		local p = tonumber(grade == "special" and entry.special or probs and probs[grade]) or 0

		if grade ~= "special" or 0 < p then
			rows[#rows + 1] = {
				key = grade,
				label = lang.getGradeLabel(grade, nil, currentLang()),
				p = p,
				pct = formatPct(p),
				tone = gradeTones[grade] or inkMid,
			}
		end
	end

	return rows
end

local function wrapDesc(entry, width)
	if not entry.desc or entry.desc == "" then
		return {}
	end

	return wrapRich(entry.desc, width, {
		font = bodyFont(),
	})
end

-- 尝试把描述压进头部：逐行检查加宽后是否仍多行
local function fitDesc(entry, width)
	local lines = wrapDesc(entry, width)

	if #lines == 0 or 4 <= #lines then
		return lines
	end

	local top = math.floor((62 - #lines * 13) / 2)

	for i, line in ipairs(lines) do
		local cand = top + i * 13

		if 38 < cand then
			local sub = wrapRich(line, HEAD_W - 34, {
				font = bodyFont(),
			})

			if 1 < #sub then
				return wrapDesc(entry, HEAD_W - 34)
			end
		end
	end

	return lines
end

stoneOdds.descInHead = function (entry)
	return #wrapDesc(entry) <= 4
end

local function drawGradeIcon(entry, x, y)
	local img = loadImage(entry.gradeIcon)

	if not img then
		return
	end

	love.graphics.setColor(1, 1, 1, state.inkAlpha or 1)
	love.graphics.draw(img, x + HEAD_W - 4 - S * 14, y + 62 - S * 14, 0, S, S)
end

stoneOdds.head = function (entry, x, y, w)
	drawGradeIcon(entry, x, y)

	local lines = fitDesc(entry)

	if #lines == 0 or 4 < #lines then
		return 62
	end

	local font = titleFont()

	love.graphics.setFont(font)

	local startY = y + math.floor((62 - #lines * 13) / 2)

	for i, line in ipairs(lines) do
		drawRichLine(line, x, startY + (i - 1) * 13, {
			scale = 1,
			font = font,
			bodyColor = {
				inkDark[1],
				inkDark[2],
				inkDark[3],
				state.inkAlpha or 1,
			},
		})
	end

	return 62
end

end

-- 条目头部：稀有度标签 + 类型/机器副标签（或道具等级头部）
local function drawEntryHead(entry, x, y, w)
	local label = (rarityInfo[entry.rarity] or rarityInfo.C).label
	local tone = entry.rarityInk or WHITE

	if itemLevel.has(entry) then
		itemLevel.head(entry, label, tone, x, y, w)

		return 62
	end

	local sub = entry.kind == "item" and entry.typeLabel or entry.kind == "core" and not entryUnseen(entry) and entry.machineLabel or nil
	local labelY = sub and y + 10 or y + 18

	drawFitted(label, x, labelY, w, 18, tone, {
		title = true,
		font = titleFont(),
		fill = tone,
		key = "raritytag:" .. label,
	})

	if sub then
		local isCore = entry.kind == "core"

		drawFitted(sub, x, labelY + 21, w, isCore and 26 or 12, inkMid, {
			maxLines = isCore and 2 or 1,
			key = (isCore and "coremachine:" or "itemtype:") .. sub,
		})
	end

	return 62
end


-- 标签头部：核心/道具走稀有度头，命运石走概率头，其余逐行画标签
local function drawTagsHead(entry, x, y, w, maxRows)
	if entry.kind == "core" or entry.kind == "item" then
		return drawEntryHead(entry, x, y, w)
	end

	if entry.kind == "stone" then
		return stoneOdds.head(entry, x, y, w)
	end

	local rowH = 13
	local cy = y

	if entry.kind == "unit" then
		drawStars(entry.rank, x, cy + 2, entry.tone)

		cy = cy + 10
	end

	for i, tag in ipairs(entryTags(entry)) do
		if maxRows and maxRows < i then
			break
		end

		local icon = tag[3] and loadImage(tag[3])
		local tx = x

		if icon then
			love.graphics.setColor(1, 1, 1, state.inkAlpha or 1)
			love.graphics.draw(icon, x, cy + math.floor((rowH - icon:getHeight()) * 0.5) - 1)

			tx = x + icon:getWidth() + 3
		end

		drawFitted(tag[1], tx, cy, x + w - tx, rowH - 1, tag[2], {
			key = "tag:" .. tag[1],
			rarity = tag[4],
		})

		cy = cy + rowH
	end

	return cy - y
end

-- 虚线：从两端向中间收拢的点线（horizontal 为真时水平）
local function dottedLine(x, y, len, horizontal, count, alpha)
	local g = love.graphics

	alpha = alpha or 1
	count = math.min(count or 0, math.floor(len / 2))

	local dx = horizontal and 1 or 0
	local dy = horizontal and 0 or 1

	for i = 1, count do
		setInk(inkPale, alpha * i / (count + 1))
		g.rectangle("fill", x + (i - 1) * dx, y + (i - 1) * dy, 1, 1)
		g.rectangle("fill", x + (len - i) * dx, y + (len - i) * dy, 1, 1)
	end

	setInk(inkPale, alpha)

	local rest = len - 2 * count

	if 0 < rest then
		g.rectangle("fill", x + count * dx, y + count * dy, horizontal and rest or 1, horizontal and 1 or rest)
	end
end

-- 单个属性格：图标（带职业标题描边）+ 数值
local function drawStatCell(cell, icon, x, y, font, gap, centerW)
	local cy = y + 2

	if icon then
		local _, outlineColor, thickness, offsets = classTitleStyle()

		love.graphics.setColor(outlineColor[1], outlineColor[2], outlineColor[3], (outlineColor[4] or 1) * (state.inkAlpha or 1))

		for _, off in ipairs(offsets) do
			love.graphics.draw(icon, x + off[1] * thickness, cy + off[2] * thickness)
		end

		love.graphics.setColor(1, 1, 1, state.inkAlpha or 1)
		love.graphics.draw(icon, x, cy)

		x = x + icon:getWidth() + gap
		cy = y + math.floor((icon:getHeight() - font:getHeight()) * 0.5 + 0.5) - 1
	end

	local text = cell[2] and tostring(math.floor(cell[2] + 0.5)) or "-"

	if centerW then
		x = x + math.floor((centerW - textW(font, 1, text)) / 2)
	end

	printCrisp(text, x, cy, font, 1, inkDark)
end

-- 2x2 居中属性网格（带十字虚线）
local statGridGuides = true

local function drawStatGridCentered(stats, x, y, w, h)
	local font = titleFont()
	local getIcon = require("src.data.assets").getTooltipStatIcon
	local valW = 10 + 5 + textW(font, 1, "000")
	local cx = x + math.floor(w / 2)
	local cy = y + math.floor(h / 2)
	local colX = {
		x + math.floor((cx - x - valW) / 2),
		cx + 1 + math.floor((x + w - cx - 1 - valW) / 2),
	}
	local rowOff = cy - y - 10 - 1
	local rowY = {
		cy - 10 - rowOff,
		cy + 1 + rowOff,
	}

	if statGridGuides then
		dottedLine(x, cy, w, true, 8, 0.7)
		dottedLine(cx, y, h, false, 5, 0.7)
	end

	for i, cell in ipairs(stats) do
		if 4 < i then
			break
		end

		drawStatCell(cell, getIcon(state.assets, cell[1]), colX[(i - 1) % 2 + 1], rowY[math.floor((i - 1) / 2) + 1], font, 5, textW(font, 1, "000"))
	end
end

-- 属性流式排布（列数/行高可省）；centeredH 给定时走居中网格
local function drawStatsFlow(stats, x, y, w, cols, rowH, centeredH)
	if centeredH then
		return drawStatGridCentered(stats, x, y, w, centeredH)
	end

	local font = bodyFont()

	cols = cols or 4

	local gap = 6

	rowH = rowH or 18

	local colW = math.floor((w - (cols - 1) * 12) / cols)
	local xs = nil

	if cols >= #stats then
		local widths = {}
		local totalW = 0

		for i, cell in ipairs(stats) do
			local icon = require("src.data.assets").getTooltipStatIcon(state.assets, cell[1])

			widths[i] = (icon and icon:getWidth() + gap or 0) + textW(font, 1, cell[2] and tostring(math.floor(cell[2] + 0.5)) or "-")
			totalW = totalW + widths[i]
		end

		local spacing = math.max(4, math.floor((w - totalW) / math.max(1, #stats - 1)))

		xs = {}

		local runX = x

		for i = 1, #stats do
			xs[i] = runX
			runX = runX + widths[i] + spacing
		end
	end

	for i, cell in ipairs(stats) do
		drawStatCell(cell, require("src.data.assets").getTooltipStatIcon(state.assets, cell[1]), xs and xs[i] or x + (i - 1) % cols * (colW + 12), y + math.floor((i - 1) / cols) * rowH, font, gap)
	end

	return math.ceil(#stats / cols) * rowH
end

local function statRowHeight()
	return math.ceil(bodyFont():getHeight()) + 6
end

-- 触发条件行：文字 + 右侧横线
local function drawTriggerLine(text, x, y, w)
	local font = bodyFont()

	printCrisp(text, x, y, font, 1, inkMid)

	local tw = textW(font, 1, text)

	setInk(inkPaper)
	love.graphics.rectangle("fill", x + tw + 4, y + math.floor(font:getHeight() * 0.5), math.max(0, w - tw - 4), 2)

	return statRowHeight()
end

local function columnsFor(rows)
	return #rows > 3 and 2 or 1
end

-- 键值行（带点状下划线）
local function drawStatRows(rows, x, y, w)
	local font = bodyFont()
	local rowH = font:getHeight() + 3
	local cols = columnsFor(rows)
	local rowsPerCol = math.ceil(#rows / cols)
	local colW = math.floor((w - (cols - 1) * 10) / cols)

	for i, row in ipairs(rows) do
		local rx = x + math.floor((i - 1) / rowsPerCol) * (colW + 10)
		local ry = y + (i - 1) % rowsPerCol * rowH
		local valW = textW(font, 1, row[2])

		drawFitted(row[1], rx, ry, colW - valW - 6, rowH - 1, row[3] or inkDark, {
			key = "row:" .. row[1],
		})
		printCrisp(row[2], rx + colW - valW, ry, font, 1, inkDark)
		setInk(inkPale)

		for dx = rx + math.min(textW(font, 1, row[1]), colW - valW - 6) + 4, rx + colW - valW - 6, 4 do
			love.graphics.rectangle("fill", dx, ry + rowH - 5, 2, 2)
		end
	end

	return rowsPerCol * rowH
end

local function slotLockImg()
	local ui = state.assets and state.assets.ui

	return ui and ui.slotLock or nil
end

local function drawOddsValue(row, x, y, w, align)
	if 0 < row.p then
		local img = slotLockImg()

		if img then
			local drawX = x

			if align == "right" then
				drawX = x + w - img:getWidth()
			elseif align == "center" then
				drawX = x + math.floor((w - img:getWidth()) / 2)
			end

			love.graphics.setColor(1, 1, 1, state.inkAlpha or 1)
			love.graphics.draw(img, drawX, y + math.floor((img:getHeight() - 12) / 2))

			return
		end
	end

	drawFitted(row.pct, x, y, w, 12, inkDark, {
		align = align,
		key = "odds:" .. row.pct,
	})
end

local function oddsValueWidth(font, row)
	if 0 < row.p then
		local img = slotLockImg()

		if img then
			return img:getWidth()
		end
	end

	return textW(font, 1, row.pct)
end

-- 概率条 + 图例行
local function drawOdds(rows, x, y, w)
	local font = bodyFont()

	setInk(inkPaper)
	love.graphics.rectangle("fill", x, y, w, 6 + 2 * 2)

	local innerW = w - 2 * 2
	local segs = {}
	local total = 0

	for _, row in ipairs(rows) do
		if 0 < row.p then
			segs[#segs + 1] = row
			total = total + row.p
		end
	end

	local widths = {}
	local used = 0
	local widest = 1

	for i, seg in ipairs(segs) do
		widths[i] = math.max(2, math.floor(innerW * seg.p / total / 2 + 0.5) * 2)
		used = used + widths[i]

		if widths[widest] < widths[i] then
			widest = i
		end
	end

	if 0 < #segs then
		widths[widest] = widths[widest] + innerW - used
	end

	local barX = x + 2

	for i, seg in ipairs(segs) do
		setInk(seg.tone)
		love.graphics.rectangle("fill", barX, y + 2, widths[i], 6)

		barX = barX + widths[i]
	end

	local rowY = y + 6 + 2 * 2 + 3

	for i, row in ipairs(rows) do
		local ly = rowY + (i - 1) * 12
		local valW = oddsValueWidth(font, row)

		setInk(0 < row.p and row.tone or inkPale)
		love.graphics.rectangle("fill", x, ly + 3, 6, 6)
		drawFitted(row.label, x + 10, ly, w - 10 - valW - 4, 12, 0 < row.p and row.tone or inkMid, {
			key = "oddsl:" .. row.label,
			rarity = 0 < row.p and row.key or nil,
		})
		drawOddsValue(row, x + w - valW, ly, valW, "right")
	end
end

stoneOdds.height = function (view)
	return 6 + 2 * 2 + 3 + #view.rows * 12
end

stoneOdds.draw = function (view, x, y, w)
	drawOdds(view.rows, x, y, w)
end

-- 晋升谱系（lineage 子表）：祖先链 + 子代的横向排布
local lineage = {}

lineage.area = function (view, entry)
	local rect = {
		h = 32,
		x = view.x + 12,
		y = view.y + S * 128 - 8 - 32,
		w = S * 86 - 12 - 8,
	}

	rect.top = rect.y

	if entry and lineage.tight(entry, rect.w) then
		rect.h = rect.h + 5
		rect.y = rect.y - 2
	end

	return rect
end

local function measureEntries(entries)
	local font = titleFont()
	local nameW = {}
	local sepW = {}

	for i, item in ipairs(entries) do
		nameW[i] = textW(font, 1, entryUnseen(item.entry) and "???" or item.entry.name)
		sepW[i] = 1 < i and textW(font, 1, item.separator) + 6 or 0
	end

	return nameW, sepW
end

lineage.rows = function (entries, width, label)
	local nameW, sepW = measureEntries(entries)

	local function rangeWidth(first, last)
		local sum = 0

		for i = first, last do
			sum = sum + nameW[i] + sepW[i]
		end

		return sum
	end

	if rangeWidth(1, #entries) <= width - 1 then
		return {
			{
				1,
				#entries,
				1,
				0,
			},
		}
	end

	local labelW = textW(titleFont(), 1, label or "") + 8
	local bestSplit = 0
	local bestCost = rangeWidth(1, #entries) - (width - 1)

	for split = #entries - 1, 1, -1 do
		local cost = math.max(0, labelW + rangeWidth(1, split) - (width - 1)) + math.max(0, rangeWidth(split + 1, #entries) - (width - 1))

		if cost < bestCost then
			bestCost = cost
			bestSplit = split
		end

		if cost == 0 then
			break
		end
	end

	if 0 < bestCost then
		local s1, s2, best3 = nil, nil, nil

		for a = #entries - 2, 0, -1 do
			for b = #entries - 1, a + 1, -1 do
				local cost3 = math.max(0, labelW + rangeWidth(1, a) - (width - 1)) + math.max(0, rangeWidth(a + 1, b) - (width - 1)) + math.max(0, rangeWidth(b + 1, #entries) - (width - 1))

				if not best3 or cost3 < best3 then
					best3 = cost3
					s2 = b
					s1 = a
				end
			end
		end

		if best3 and best3 < bestCost then
			local out = {}

			if 0 < s1 then
				out[1] = {
					1,
					s1,
					0,
					labelW,
					tight = true,
				}
			end

			out[#out + 1] = {
				s1 + 1,
				s2,
				1,
				0,
				tight = true,
			}
			out[#out + 1] = {
				s2 + 1,
				#entries,
				2,
				0,
				tight = true,
			}

			return out
		end
	end

	if bestSplit == 0 then
		return {
			{
				1,
				#entries,
				1,
				0,
			},
		}
	end

	return {
		{
			1,
			bestSplit,
			0,
			labelW,
		},
		{
			bestSplit + 1,
			#entries,
			1,
			0,
		},
	}
end

lineage.tight = function (entry, width)
	local rows = lineage.rows(lineage.entries(entry), width, translate("collection_lineage", "Lineage"))

	return rows[#rows].tight == true
end

lineage.entries = function (entry)
	local list = {}
	local node = entry

	while node do
		table.insert(list, 1, {
			separator = ">",
			entry = node,
		})

		node = node.parent
	end

	for i, child in ipairs(entry.children or {}) do
		list[#list + 1] = {
			entry = child,
			separator = i == 1 and ">" or "/",
		}
	end

	return list
end

lineage.draw = function (view, selected, x, y, w)
	local entries = view.entries

	drawFitted(view.label, x, y, w, 12, inkMid, {
		key = "lineage-label",
	})

	local nameW, sepW = measureEntries(entries)

	for _, range in ipairs(lineage.rows(entries, w, view.label)) do
		local xOff = range[4]
		local widths = {}
		local totalSep = 0
		local totalName = 0

		for j = range[1], range[2] do
			widths[j] = nameW[j]
			totalSep = totalSep + sepW[j]
			totalName = totalName + nameW[j]
		end

		local count = range[2] - range[1] + 1
		local flex = {}

		if w - 1 - xOff - totalSep < totalName then
			local budget = w - 1 - xOff - totalSep

			for _pass = range[1], range[2] do
				local share = math.floor(budget / math.max(1, count))

				for j = range[1], range[2] do
					if not flex[j] and widths[j] <= share then
						count = count - 1
						budget = budget - widths[j]
						flex[j] = true
					end
				end
			end

			for j = range[1], range[2] do
				if not flex[j] then
					widths[j] = math.floor(budget / count)
					count = count - 1
					budget = budget - widths[j]
				end
			end
		end

		local cx = x + xOff
		local cy = range[3] == 0 and y - 2 or y + 14
		local rowH = 16

		if range.tight then
			rowH = 12
			cy = y + 12 * range[3]
		end

		for j = range[1], range[2] do
			local item = entries[j]

			if 1 < j then
				drawFitted(item.separator, cx, cy, sepW[j], rowH, inkMid, {
					align = "center",
				})

				cx = cx + sepW[j]
			end

			local chipW = widths[j]
			local key = "lineage" .. item.entry.index
			local color = (isPressed(key) or isHover(key)) and inkRed or item.entry == selected and inkDark or gradeTones.rare

			drawFitted(entryUnseen(item.entry) and "???" or item.entry.name, cx, cy, chipW, rowH, color, {
				key = key,
			})
			addHit(key, {
				x = cx,
				y = cy,
				w = chipW,
				h = range.tight and rowH - 2 or rowH,
			}, {
				kind = "select",
				entry = item.entry,
			}, false)

			cx = cx + chipW
		end
	end
end

-- 条目详情分节（按 kind 构造）
function M._sections(entry)
	local sections = {}

	if entry.kind == "unit" then
		if entry.skill then
			local skill = entry.skill

			sections[#sections + 1] = {
				kind = "skill",
				icon = skill.icon,
				passive = skill.activationType ~= "active",
				cooldown = skill.cooldown or skill.runtime and skill.runtime.cooldown,
				name = lang.getSkillName(skill.id, skill.name, currentLang()),
				body = lang.getSkillDesc(skill.id, skill.description, currentLang()),
			}
		else
			sections[#sections + 1] = {
				kind = "noskill",
				label = translate("collection_no_skill", "No skill"),
			}
		end

		sections[#sections + 1] = {
			footer = true,
			kind = "lineage",
			label = translate("collection_lineage", "Lineage"),
			entries = lineage.entries(entry),
		}
	elseif entry.kind == "enemy" then
		if entry.desc then
			sections[#sections + 1] = {
				short = true,
				kind = "text",
				body = entry.desc,
			}
		end

		local parts = {}
		local labels = {}

		for _, pair in ipairs({
			{
				translate("skill_label", "Skill"),
				entry.skillText,
			},
			{
				translate("collection_tab_options", "Traits"),
				entry.traitText,
			},
		}) do
			if pair[2] then
				labels[pair[1]] = true
				parts[#parts + 1] = pair[1] .. "\n" .. pair[2]
			end
		end

		if 0 < #parts then
			sections[#sections + 1] = {
				kind = "abilities",
				body = table.concat(parts, "\n\n"),
				labels = labels,
				gapBefore = entry.desc and 9 or 0,
			}
		end
	elseif entry.kind == "core" then
		local drawFn = drawRichText

		if entry.descHighlights then
			drawFn = function (line, lx, ly, opts)
				return drawRichText(line, lx, ly, opts, entry.descHighlights)
			end
		end

		sections[#sections + 1] = {
			lineGap = 6,
			kind = "text",
			body = entry.desc or "",
			draw = drawFn,
		}

		if entry.trigger then
			sections[#sections + 1] = {
				atBottom = true,
				kind = "trigger",
				label = translate("core_trigger_label", ""),
				body = entry.trigger,
			}
		end
	elseif entry.kind == "item" then
		sections[#sections + 1] = {
			lineGap = 6,
			kind = "text",
			body = itemLevel.body(entry),
		}
	elseif entry.kind == "stone" then
		if entry.desc and entry.desc ~= "" and not stoneOdds.descInHead(entry) then
			sections[#sections + 1] = {
				short = true,
				kind = "text",
				body = entry.desc,
			}
		end

		sections[#sections + 1] = {
			kind = "odds",
			title = translate("rarity_title", "Rarity"),
			rows = stoneOdds.rows(entry),
		}
	elseif entry.kind == "option" then
		sections[#sections + 1] = {
			kind = "text",
			body = entry.desc or "",
		}
		sections[#sections + 1] = {
			kind = "inline",
			label = translate("collection_source", "Source"),
			body = translate(({
				Promotion = "collection_source_promotion",
				Spawn = "collection_source_spawn",
			})[entry.source] or "collection_source_both", entry.source or ""),
		}

		if entry.variants and 1 < #entry.variants then
			local rows = {}

			for _, variant in ipairs(entry.variants) do
				rows[#rows + 1] = {
					tostring(variant.value or ""),
					string.format("%d%%", math.floor((tonumber(variant.chance) or 0) * 100 + 0.5)),
				}
			end

			sections[#sections + 1] = {
				kind = "rows",
				title = translate("collection_odds", "Odds"),
				rows = rows,
			}
		end
	end

	return sections
end

-- 冷却标签拆分：前缀/数字/后缀（被动技能直接返回 "Passive"）
local function cooldownLabel(skill)
	if skill.passive then
		return translate("passive_label", "Passive")
	end

	local cd = tonumber(skill.cooldown)

	if not cd or cd <= 0 then
		return nil
	end

	local num = cd == math.floor(cd) and string.format("%d", cd) or string.format("%.1f", cd)
	local fmt = translate("cooldown_fmt", "Cooldown: %ds")
	local pre, suf = fmt:match("^(.-)%%d(.*)$")

	if not pre then
		return fmt
	end

	return pre, num, suf
end

local function drawCooldown(skill, x, y)
	local font = titleFont()
	local pre, num, suf = cooldownLabel(skill)

	if not pre then
		return
	end

	printCrisp(pre, x, y, font, 1, inkMid)

	if num then
		local nx = x + textW(font, 1, pre)

		printCrisp(num, nx, y, font, 1, inkRed)
		printCrisp(suf or "", nx + textW(font, 1, num), y, font, 1, inkMid)
	end
end

-- 技能槽图标 + 槽框
local function drawSlotIcon(icon, x, y, hover)
	local img = loadImage(icon)
	local ix = x + 4
	local iy = y + 4

	if img then
		love.graphics.setColor(1, 1, 1, state.inkAlpha or 1)
		love.graphics.draw(img, ix, iy)
	end

	love.graphics.setColor(1, 1, 1, state.inkAlpha or 1)
	nineSlice(loadImage(PREFIX .. (hover and "slot_hover.png" or "slot.png")), ix - 1, iy - 1, 34, 34, 2)
end

-- 技能头：图标 + 名称 + 冷却行
local function drawMachineHead(section, x, y, w, key)
	y = y - 6

	love.graphics.setColor(1, 1, 1, state.inkAlpha or 1)
	drawSlotIcon(section.icon, x, y)
	drawFitted(section.name or "", x + 48, y + 1, w - 48, 18, WHITE, {
		title = true,
		font = titleFont(),
		key = key,
	})
	setInk(inkPale)
	love.graphics.rectangle("fill", x + 48, y + 21, w - 48, 1)
	drawCooldown(section, x + 48, y + 26)
end

local function measureTrigger(section, w)
	local font = titleFont()
	local labelW = textW(font, 1, section.label or "")

	return labelW, widgetsMod().text_fit.fit(section.body or "", w - labelW, font, {
		allowSmall = false,
		maxLines = 2,
		lang = currentLang(),
	})
end

local function sectionHeight(section, w)
	local titleH = section.title and statRowHeight() or 0

	if section.kind == "trigger" then
		local _, fit = measureTrigger(section, w)

		return 8 + math.max(1, #fit.lines) * 13
	elseif section.kind == "rows" then
		return titleH + math.ceil(#section.rows / columnsFor(section.rows)) * (bodyFont():getHeight() + 3)
	elseif section.kind == "odds" then
		return titleH + stoneOdds.height(section, w)
	elseif section.kind == "lineage" then
		return titleH + 30
	elseif section.kind == "inline" then
		return titleH + 16
	elseif section.kind == "skill" then
		return titleH + 40 + richTextHeight(section.body or "", w)
	elseif section.kind == "noskill" then
		return titleH + 40
	end

	return titleH + richTextHeight(section.body or "", w, section.lineGap)
end

-- 分节绘制（含贴底触发行、溢出诊断）
local function drawSections(entry, x, y, w, bottom, footer, reserved)
	local list = {}

	for _, sec in ipairs(M._sections(entry)) do
		if (sec.footer == true) == (footer == true) then
			list[#list + 1] = sec
		end
	end

	local last = list[#list]

	if last and last.atBottom then
		list[#list] = nil

		local trigY = bottom - sectionHeight(last, w) + 4

		setInk(inkPale)
		love.graphics.rectangle("fill", x, trigY, w, 1)

		local labelW, fit = measureTrigger(last, w)

		drawFitted(last.label or "", x, trigY + 7, labelW, 13, inkMid, {
			key = "triggerlabel:" .. (last.label or ""),
		})

		if fit.scroll then
			setInk(inkDark)
			widgetsMod().text_fit.draw(fit, x + labelW, trigY + 7, w - labelW, 13, {
				key = "trigger:" .. tostring(entry.id),
			})
		else
			for i, line in ipairs(fit.lines) do
				drawFitted(line, x + labelW, trigY + 7 + (i - 1) * 13, w - labelW, 13, inkDark, {
					key = "trigger:" .. line,
				})
			end
		end

		reserved = nil
		bottom = trigY - 6
	end

	local heights = {}
	local firstText = nil

	for i, sec in ipairs(list) do
		heights[i] = sectionHeight(sec, w)

		if sec.kind == "text" and not sec.short or sec.kind == "skill" or sec.kind == "abilities" then
			firstText = firstText or i
		end
	end

	local lastSec = list[#list]

	if reserved and lastSec and (lastSec.kind == "text" or lastSec.kind == "abilities" or lastSec.kind == "skill") then
		bottom = math.max(bottom, reserved)
	end

	local total = 0

	for i, sec in ipairs(list) do
		total = total + (sec.gapBefore or 0) + heights[i] + (i < #list and 3 or 0)
	end

	if firstText and bottom - y < total then
		heights[firstText] = math.max(24, heights[firstText] - (total - (bottom - y)))
	end

	for i, sec in ipairs(list) do
		y = y + (sec.gapBefore or 0)

		local secY = y

		if sec.title then
			secY = secY + drawTriggerLine(sec.title, x, y, w)
		end

		local avail = math.max(8, math.min(heights[i] + y, bottom) - secY)

		if i == #list and (sec.kind == "text" or sec.kind == "abilities" or sec.kind == "skill") then
			avail = math.max(8, bottom - secY)
		end

		if sec.kind == "text" then
			local gap = sec.lineGap

			if gap and 4 < gap then
				for _, cand in ipairs({
					gap,
					4,
					2,
				}) do
					gap = cand

					if richTextHeight(sec.body or "", w, cand) <= avail then
						break
					end
				end
			end

			drawReadingText(sec.body or "", x, secY, w, avail, entry.kind .. ":" .. tostring(entry.id) .. ":" .. i, gap, sec.draw)
		elseif sec.kind == "abilities" then
			drawReadingText(sec.body, x, secY, w, avail, "abilities:" .. tostring(entry.id), nil, function (line, lx, ly, opts)
				if not sec.labels[line] then
					drawRichLine(line, lx, ly, opts)
				else
					love.graphics.setFont(opts.font)
					love.graphics.setColor(inkDark[1], inkDark[2], inkDark[3], opts.bodyColor[4])
					love.graphics.print(line, lx, ly)

					local tw = textW(opts.font, opts.scale, line)

					love.graphics.setColor(inkPaper[1], inkPaper[2], inkPaper[3], opts.bodyColor[4])
					love.graphics.rectangle("fill", lx + tw + 6, ly + math.floor(opts.font:getHeight() * 0.5), math.max(0, opts.width - tw - 6), 2)
				end
			end)
		elseif sec.kind == "rows" then
			drawStatRows(sec.rows, x, secY, w)
		elseif sec.kind == "odds" then
			stoneOdds.draw(sec, x, secY, w, avail)
		elseif sec.kind == "inline" then
			local font = bodyFont()

			drawFitted(sec.label or "", x, secY + 1, textW(font, 1, sec.label or ""), 14, inkMid, {
				key = "label:" .. (sec.label or ""),
			})

			local bodyX = x + textW(font, 1, sec.label or "") + 8

			drawFitted(sec.body or "", bodyX, secY + 1, x + w - bodyX, 14, inkDark, {
				key = "inline:" .. tostring(entry.id),
			})
		elseif sec.kind == "lineage" then
			lineage.draw(sec, entry, x, secY, w)
		elseif sec.kind == "skill" then
			drawMachineHead(sec, x, secY + 4, w, "skill:" .. tostring(entry.id))
			drawReadingText(sec.body or "", x, secY + 40 + 4, w, math.max(10, avail - 40 - 4), "skilldesc:" .. tostring(entry.id))
		elseif sec.kind == "noskill" then
			drawFitted(sec.label or "", x, secY, w, math.max(12, bottom - secY), inkMid, {
				align = "center",
				dy = -1,
				key = "noskill",
				font = bodyFont(),
			})
		end

		if sec.kind ~= "text" and sec.kind ~= "abilities" and bottom + 1 < y + heights[i] then
			M.overflows = (M.overflows or 0) + 1
			M.overflowAt = M.overflowAt or entry.kind .. " " .. tostring(entry.id) .. " " .. sec.kind .. " " .. currentLang()
		end

		y = y + heights[i] + 3

		if bottom <= y then
			break
		end
	end
end

-- 闪箔颜色（全息稀有度）
local foilGrade = {
	special = {
		0.9411764705882353,
		0.30980392156862746,
		0.8470588235294118,
	},
	advanced = {
		0.6,
		1,
		0.6,
	},
	rare = {
		0.6,
		0.75,
		1,
	},
	legendary = {
		0.9215686274509803,
		0.5725490196078431,
		0.16862745098039217,
	},
}

local foilRarity = {
	U = {
		0.5568627450980392,
		0.8509803921568627,
		0.6274509803921569,
	},
	R = {
		0.5529411764705883,
		0.7333333333333333,
		1,
	},
	L = {
		0.9647058823529412,
		0.7411764705882353,
		0.40784313725490196,
	},
}

local function foilColor(entry)
	if entry.kind == "unit" then
		if entry.grade == "prism" then
			local ui = state.ui
			local cfg = ui and ui.tooltipCfg and ui.tooltipCfg.iconFoil or ui and ui.tooltip and ui.tooltip.iconFoil or ui and ui.battle and (ui.battle.jackpotFoil or ui.battle.jackpotRainbow) or {}
			local phase = love.timer.getTime() / (cfg.cycleSec or 4) * 2 * math.pi

			return {
				0.6 + 0.4 * math.sin(phase),
				0.45 + 0.3 * math.sin(phase + 2.1),
				0.8 + 0.2 * math.sin(phase + 4.2),
			}, "prism"
		end

		return foilGrade[entry.grade], entry.grade == "legendary" and "legendary" or nil
	elseif entry.kind == "core" or entry.kind == "item" or entry.kind == "option" then
		return foilRarity[entry.rarity], entry.rarity == "L" and "legendary" or nil
	end
end

-- 页签标签的垂直偏移：按字体+语言缓存，用离屏画布扫描像素测得
local dyCache = setmetatable({}, {
	__mode = "k",
})

local function tabLabelDy(font)
	local langKey = currentLang()
	local perFont = dyCache[font]

	if not perFont then
		perFont = {}
		dyCache[font] = perFont
	end

	local cached = perFont[langKey]

	if cached then
		return cached
	end

	local dy = 0

	pcall(function ()
		local text = translate("collection_tab_units", "Units")
		local fontH = math.ceil(font:getHeight())
		local canvasW = math.max(1, math.ceil(font:getWidth(text)) + 4)
		local canvasH = fontH * 3
		local canvas = love.graphics.newCanvas(canvasW, canvasH, {
			dpiscale = 1,
		})

		love.graphics.push("all")
		love.graphics.origin()
		love.graphics.setScissor()
		love.graphics.setShader()
		love.graphics.setCanvas(canvas)
		love.graphics.clear(0, 0, 0, 0)
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.setFont(font)
		love.graphics.print(text, 2, fontH)
		love.graphics.pop()

		local data = canvas:newImageData()
		local minY, maxY = nil, nil

		for row = 0, canvasH - 1 do
			for col = 0, canvasW - 1 do
				local _, _, _, a = data:getPixel(col, row)

				if 0 < a then
					minY = minY or row
					maxY = row

					break
				end
			end
		end

		canvas:release()

		if minY then
			dy = math.floor(font:getHeight() * 0.5 - ((minY - fontH) + (maxY - fontH) + 1) * 0.5 + 1)
		end
	end)

	perFont[langKey] = dy

	return dy
end

local function drawTabLabel(text, x, y, w, key, foilEntry)
	drawPlate(x, y, w, 24)

	local fill, sweep = nil, nil

	if foilEntry then
		fill, sweep = foilColor(foilEntry)
	end

	drawFitted(text or "", x + 6 * S, y, w - 12 * S, 24, WHITE, {
		title = true,
		align = "center",
		font = bodyFont(),
		key = key or text,
		dy = tabLabelDy(bodyFont()),
		fill = fill,
		sweep = sweep,
	})
end

-- 单位的签名印记（由 battlefield 模块提供，结果缓存在条目上）
local function entryImprint(entry)
	if entry._imprint ~= nil then
		return entry._imprint or nil
	end

	entry._imprint = false

	local bf = package.loaded["src.game.battlefield"]

	if bf and bf.signatureImprint then
		local ok, result = pcall(bf.signatureImprint, {
			sym = entry.sym,
			grade = entry.grade,
		})

		if ok and result then
			entry._imprint = result
		end
	end

	return entry._imprint or nil
end

-- 未记录条目的详情页（剪影 + "尚未记录"）
local function drawRecordUnseen(entry, rect, opts)
	local savedAlpha = state.inkAlpha

	if opts.fade and not state.capturing then
		state.inkAlpha = 0.25 + 0.75 * easeCos(state.ink or 1)
	end

	local cy = rect.y

	drawTabLabel("???", rect.x, cy, rect.w, "rec:unseen")

	cy = cy + 30

	drawIcon("slot", rect.x, cy, nil, nil, entry)
	drawCell(entry, {
		x = rect.x,
		y = cy,
		w = 64,
		h = 64,
	}, {
		shadow = true,
		cap = 2,
	})

	if entry.kind == "unit" then
		local starsX = rect.x + 76
		local labelX = starsX + drawStars(entry.rank, starsX, cy + 3, entry.tone) + 6

		drawFitted(lang.getGradeLabel(entry.grade, nil, currentLang()), labelX, cy, rect.x + rect.w - labelX, 12, entry.tone, {
			key = "grade:" .. entry.grade,
			rarity = entry.grade,
		})
	elseif entry.kind == "enemy" or entry.kind == "stone" or entry.kind == "core" then
		drawTagsHead(entry, rect.x + 72, cy + 2, rect.w - 72)
	elseif entry.kind == "item" then
		local label = (rarityInfo[entry.rarity] or rarityInfo.C).label
		local tone = entry.rarityInk or WHITE

		drawFitted(label, rect.x + 72, cy + 18, rect.w - 72, 18, tone, {
			title = true,
			font = titleFont(),
			fill = tone,
			key = "raritytag:" .. label,
		})
	end

	cy = cy + (entry.kind == "unit" and 76 or 70)

	local area = entry.kind == "unit" and lineage.area(rect, entry) or nil
	local box = {
		x = rect.x,
		y = cy,
		w = rect.w,
		h = (area and area.top - 8 or rect.y + rect.h) - cy,
	}

	if not state.capturing then
		state.readingBox = box
	end

	drawFrame(box.x, box.y, box.w, box.h)
	drawFitted(translate("collection_unseen", "Not yet recorded."), box.x + 12, box.y, box.w - 24, box.h, inkMid, {
		key = "unseen",
		align = "center",
	})

	if area then
		drawSections(entry, area.x, area.y, area.w, area.y + area.h, true)
	end

	state.inkAlpha = savedAlpha
end

-- 条目详情页（右侧书页）
local function drawRecord(entry, rect, opts)
	if not entry then
		return
	end

	opts = opts or {}

	if entryUnseen(entry) then
		return drawRecordUnseen(entry, rect, opts)
	end

	if not state.capturing then
		local readingKey = currentLang() .. ":" .. entry.kind .. ":" .. tostring(entry.id)

		if state.readingKey ~= readingKey then
			state.scrollDrag = nil
			state.reading = {}
			state.readingKey = readingKey
		end
	end

	local savedAlpha = state.inkAlpha

	if opts.fade and not state.capturing then
		state.inkAlpha = 0.25 + 0.75 * easeCos(state.ink or 1)
	end

	local cy = rect.y

	if not opts.noHead then
		local imprint = entry.kind == "unit" and entryImprint(entry) or nil

		drawTabLabel(entry.name, rect.x, cy, imprint and rect.w - 44 or rect.w, "rec:" .. entry.kind .. tostring(entry.id), entry)

		if imprint then
			local badge = {
				x = rect.x + rect.w - 40,
				y = cy - 8,
				w = 40,
				h = 40,
			}

			love.graphics.setColor(1, 1, 1, state.inkAlpha or 1)
			drawSlotIcon(imprint.icon, badge.x, badge.y, isHover("imprint"))
			addHit("imprint", badge, {
				kind = "imprintTip",
			}, true)

			if not state.capturing then
				state.imprintTip = {
					anchor = badge,
					title = lang.getImprintName(imprint.id, imprint.name, currentLang()),
					desc = lang.getImprintDesc(imprint.id, 1, imprint.desc, currentLang()),
				}
			end
		end

		cy = cy + 30

		drawIcon("slot", rect.x, cy, nil, nil, entry)
		drawCell(entry, {
			x = rect.x,
			y = cy,
			w = 64,
			h = 64,
		}, {
			shadow = true,
			cap = 2,
		})

		if entry.kind == "unit" then
			local starsX = rect.x + 76
			local labelX = starsX + drawStars(entry.rank, starsX, cy + 3, entry.tone) + 6

			drawFitted(lang.getGradeLabel(entry.grade, nil, currentLang()), labelX, cy, rect.x + rect.w - labelX, 12, entry.tone, {
				key = "grade:" .. entry.grade,
				rarity = entry.grade,
			})

			if entry.faction then
				local fx = starsX
				local badgeImg = loadImage("src/sprites/icons/sloticons/" .. entry.faction .. ".png")

				if badgeImg then
					widgetsMod().faction_badge.drawIcon(badgeImg, starsX, cy + 16, 1, state.inkAlpha or 1, inkMid)

					fx = starsX + badgeImg:getWidth() + 6

					local factionRect = {
						x = starsX,
						y = cy + 16,
						w = badgeImg:getWidth(),
						h = badgeImg:getHeight(),
					}

					addHit("faction", factionRect, {
						kind = "factionTip",
					}, true)

					if not state.capturing then
						state.factionTip = {
							id = entry.faction,
							anchor = factionRect,
						}
					end
				end

				drawFitted(translate("faction." .. entry.faction, entry.faction), fx, cy + 18, labelX - fx, 12, inkMid, {
					key = "faction:" .. entry.faction,
				})
			else
				drawFitted(translate("collection_no_faction", "No faction"), starsX, cy + 18, labelX - starsX, 12, inkMid, {
					key = "faction:none",
				})
			end

			if entry.stats then
				drawStatsFlow(entry.stats, starsX, cy + 39, rect.x + rect.w - 3 - starsX, 2, nil, 29)
			end

			cy = cy + 76
		else
			drawTagsHead(entry, rect.x + 72, cy + 2, rect.w - 72)

			cy = cy + 70 + itemLevel.boxDrop(entry)
		end
	elseif entry.stats then
		drawStatsFlow(entry.stats, rect.x + 2, cy, rect.w - 2, 4)

		cy = cy + 26
	end

	local area = entry.kind == "unit" and lineage.area(rect, entry) or nil
	local box = {
		x = rect.x,
		y = cy,
		w = rect.w,
		h = (area and area.top - 8 or rect.y + rect.h) - cy,
	}

	if not state.capturing then
		state.readingBox = box
	end

	drawFrame(box.x, box.y, box.w, box.h)
	itemLevel.tabs(entry, box)

	withScissor({
		x = box.x + S,
		y = box.y + S,
		w = box.w - 2 * S,
		h = box.h - 2 * S,
	}, function ()
		drawSections(entry, box.x + 12, box.y + 12, box.w - 24, box.y + box.h - 12, nil, box.y + box.h - (area and 6 or 8))
	end)

	if area then
		drawSections(entry, area.x, area.y, area.w, area.y + area.h, true)
	end

	state.inkAlpha = savedAlpha
end

-- 分组页签条（书页左上）
local function drawGroupTabs(view, groupIdx, rect)
	local items = {}
	local totalW = 0

	for gi, g in ipairs(view.groups) do
		local closed = loadImage(PREFIX .. tostring(g.tab) .. "_dark.png")

		items[gi] = {
			gi = gi,
			g = g,
			closed = closed,
			w = closed and closed:getWidth() or 12 * S,
		}
		totalW = totalW + items[gi].w
	end

	local startX = rect.x - 16 + 3 * S
	local availW = 192 + 2 * S
	local gap = 2 * S

	local function span(g)
		return totalW + (#items - 1) * g
	end

	while S < gap and (availW - 16 < span(gap) or (availW - span(gap)) % (2 * S) ~= 0) do
		gap = gap - S
	end

	local x = startX + math.floor((availW - span(gap)) / (2 * S)) * S
	local baseY = rect.y + 20
	local alpha = state.inkAlpha or 1
	local open = nil

	for _, item in ipairs(items) do
		item.x = x
		x = x + item.w + gap

		local id = "grp" .. item.gi

		if item.gi == groupIdx then
			open = item
		elseif item.closed then
			local px, py = require("src.ui.effects").codex_tab_motion.position(item.x, rect.y - 4 - (state.capturing and 0 or (state.grpU[id] or 0) * 2))

			withScissor({
				x = item.x,
				y = rect.y - 6 - S,
				w = item.w,
				h = baseY - (rect.y - 6 - S),
			}, function ()
				love.graphics.setColor(1, 1, 1, alpha)
				love.graphics.draw(item.closed, px, py)
			end)
		end

		local hitRect = {
			x = item.x,
			y = rect.y - 6,
			w = item.w,
			h = 20 - -6,
		}

		addHit(id, hitRect, {
			kind = "group",
			group = item.gi,
		}, true)

		if not state.capturing then
			state.groupTips = state.groupTips or {}
			state.groupTips[id] = {
				x = hitRect.x,
				y = hitRect.y,
				w = hitRect.w,
				label = item.g.label,
				grade = item.g.rarity and rarityInfo[item.g.rarity] and rarityInfo[item.g.rarity].grade or nil,
			}
		end
	end

	setInk(inkPale)
	love.graphics.rectangle("fill", startX, baseY, availW, S)

	if open then
		local img = loadImage(PREFIX .. tostring(open.g.tab) .. ".png")

		if img then
			love.graphics.setColor(1, 1, 1, alpha)
			love.graphics.draw(img, open.x + math.floor((open.w - img:getWidth()) / (2 * S)) * S, rect.y - 6)
		end
	end

	if not state.capturing then
		state.groupOpen = "grp" .. tostring(groupIdx)
	end
end

local function drawGroupHeader(view, pageGroupIdx, rect)
	if view.tab.breakGroups and 1 < #view.groups then
		drawGroupTabs(view, pageGroupIdx, rect)

		return 30
	end

	local title = translate(view.tab.key, view.tab.id)

	drawPlate(rect.x, rect.y, rect.w, 24)

	local pad = 6 * S

	drawFitted(title, rect.x + pad, rect.y, rect.w - 2 * pad, 24, inkMid, {
		title = true,
		align = "center",
		font = bodyFont(),
		key = "group:" .. title,
		dy = tabLabelDy(bodyFont()),
	})

	return 30
end

-- 分页器（左右箭头 + 页码）
local PAGER_H = 10 * S
local ARROW_W = 20 * S

local function drawPager(rect, page, pages, label, hotDir, boxesOnly, canPrev, canNext)
	if canPrev == nil then
		canPrev = 1 < page
	end

	if canNext == nil then
		canNext = page < pages
	end

	local y = rect.y + rect.h - PAGER_H - 4
	local cx = rect.x + math.floor(rect.w * 0.5)
	local text = (label and label .. " " or "") .. page .. "/" .. pages
	local textW2 = math.min(rect.w - 2 * ARROW_W - 16, textW(bodyFont(), 1, text))
	local prevX = cx - math.floor(textW2 * 0.5) - 8 - ARROW_W
	local nextX = cx + math.ceil(textW2 * 0.5) + 8

	if boxesOnly then
		return prevX, nextX, y
	end

	if not state.capturing then
		state.pagerAt = {
			prevX = prevX,
			nextX = nextX,
			y = y,
			canPrev = canPrev,
			canNext = canNext,
		}
	end

	drawFitted(text, cx - math.floor(textW2 * 0.5), y, textW2, PAGER_H, WHITE, {
		dy = -1,
		title = true,
		align = "center",
		font = bodyFont(),
		key = "pager:" .. text,
	})

	for _, dir in ipairs({
		-1,
		1,
	}) do
		local enabled = dir < 0 and canPrev or 0 < dir and canNext
		local arrowX = dir < 0 and prevX or nextX

		drawArrow(dir, arrowX, y, not enabled and "off" or (isHover(dir < 0 and "pagerprev" or "pagernext") or hotDir == dir) and "hover" or nil)

		if enabled then
			addHit(dir < 0 and "pagerprev" or "pagernext", {
				x = arrowX - 2,
				y = y - 2,
				w = ARROW_W + 4,
				h = PAGER_H + 4,
			}, {
				kind = "page",
				dir = dir,
			}, true, 0 < dir and state.layout == "B")
		end
	end
end

local function groupIndexOf(pages, idx)
	local g = pages[idx] and pages[idx].group
	local first = idx
	local count = 0

	for i, p in ipairs(pages) do
		if p.group == g then
			count = count + 1

			if i < first then
				first = i
			end
		end
	end

	return idx - first + 1, count
end

local function pageGroup(page, entry, layout, pageIdx)
	if entry and entry._page and entry._page[layout] == pageIdx then
		return entry.group
	end

	return page and page.group or 1
end

-- 阵营筛选（M.Fx 子表）
M.Fx = {
	ids = {
		"empire",
		"outlaw",
		"forest",
		"tribe",
		"abyss",
		"celestial",
		"arcane",
		"undead",
		"holy",
		"engineer",
	},
	paper = rgb(216, 211, 175),
	hoverTint = {
		0.75,
		0.68,
		0.65,
	},
}

local Fx = M.Fx

Fx.icon = function (faction)
	return loadImage("src/sprites/icons/sloticons/" .. faction .. ".png")
end

Fx.book = function (view, faction)
	view._fx = view._fx or {}

	if view._fx[faction] then
		return view._fx[faction]
	end

	local filtered = {}
	local pages = {}
	local pageOf = {}

	for _, e in ipairs(view.entries) do
		if e.faction == faction then
			filtered[#filtered + 1] = e

			local pageIdx = math.floor((#filtered - 1) / 9) + 1

			pages[pageIdx] = pages[pageIdx] or {
				group = 1,
				entries = {},
			}
			pages[pageIdx].entries[#pages[pageIdx].entries + 1] = e
			pageOf[e] = pageIdx
		end
	end

	local book = {
		ch = {
			tab = {
				id = view.tab.id,
				key = view.tab.key,
				faction = faction,
			},
			groups = view.groups,
			entries = filtered,
		},
		list = pages,
		pageOf = pageOf,
		entries = filtered,
	}

	view._fx[faction] = book

	return book
end

Fx.view = function (snap)
	local view = M.chapter(snap.tab)
	local book = Fx.book(view, snap.faction)
	local entry = view.entries[snap.sel]

	if not entry or entry.faction ~= snap.faction then
		entry = book.entries[1]
	end

	return book.ch, book.list, clamp(entry and book.pageOf[entry] or 1, 1, math.max(1, #book.list)), entry
end

Fx.pageOf = function (tabIdx, faction, entry)
	return Fx.book(M.chapter(tabIdx), faction).pageOf[entry]
end

Fx.plate = function (faction, rect)
	local x = rect.x + 3 * S + 14
	local w = 168

	drawPlate(x, rect.y, w, 24)

	local font = titleFont()
	local text = translate("faction." .. faction, faction)
	local tw = math.min(w - 42 - 22, textW(font, 1, text))
	local iconX = x + math.floor((w - (22 + tw)) / 2)
	local icon = Fx.icon(faction)

	if icon then
		widgetsMod().faction_badge.drawIcon(icon, iconX, rect.y + 3, 1, state.inkAlpha or 1, inkMid)
	end

	drawFitted(text, iconX + 22, rect.y, tw, 24, inkDark, {
		title = true,
		font = font,
		key = "fxplate:" .. text,
		dy = tabLabelDy(font),
	})

	local closeImg = loadImage(PREFIX .. "close.png")

	if closeImg then
		local size = 2 * S + 3
		local cx = x + w - size - closeImg:getWidth() * S
		local cy = rect.y + size
		local alpha = state.inkAlpha or 1

		if isHover("fxclear") then
			love.graphics.setColor(0.332, 0.306, 0.526, alpha)
		else
			love.graphics.setColor(0.856, 0.775, 0.707, alpha)
		end

		love.graphics.draw(closeImg, cx, cy, 0, S, S)
		addHit("fxclear", {
			x = cx - 4,
			y = cy - 4,
			w = closeImg:getWidth() * S + 8,
			h = closeImg:getWidth() * S + 8,
		}, {
			kind = "fxClear",
		})

		if not state.capturing then
			state.fxClearAt = {
				x = x + w,
				y = rect.y + 12,
			}
		end
	end

	return 30
end

Fx.button = function (rect, snap, page, pages)
	local prevX, _, pagerY = drawPager(rect, page, pages, nil, nil, true)
	local btn = {
		x = prevX - 9 - 24,
		y = pagerY - 2,
		w = 24,
		h = 24,
	}
	local tint = {
		1,
		1,
		1,
	}

	if snap.faction then
		tint = Fx.paper
	elseif (isHover("fxbutton") or state.fxPicker) and not state.capturing then
		tint = Fx.hoverTint
	end

	love.graphics.setColor(tint[1], tint[2], tint[3], state.inkAlpha or 1)
	nineSlice(loadImage(PREFIX .. "slot.png"), btn.x, btn.y, btn.w, btn.h, 6)

	local icon = snap.faction and Fx.icon(snap.faction)

	if not icon then
		local banner = loadImage(PREFIX .. "banner.png")

		if banner then
			love.graphics.setColor(1, 1, 1, state.inkAlpha or 1)
			love.graphics.draw(banner, btn.x + 5, btn.y + 4, 0, S, S)
		end
	else
		widgetsMod().faction_badge.drawIcon(icon, btn.x + 3, btn.y + 3, 1, state.inkAlpha or 1, inkMid)
	end

	addHit("fxbutton", btn, {
		kind = "fxButton",
	})

	if not state.capturing then
		state.fxL = rect
	end
end

Fx.drawPicker = function ()
	state.fxNoMark = false

	local layout = state.fxL

	if not state.fxPicker or not layout or state.tab ~= 1 or state.flip or state.flipReq then
		return
	end

	state.hits[#state.hits + 1] = {
		id = "fxveil",
		x = 0,
		y = 0,
		w = state.ui and state.ui.virtual and state.ui.virtual.W or 640,
		h = state.ui and state.ui.virtual and state.ui.virtual.H or 360,
		action = {
			kind = "fxClose",
		},
	}

	local px = layout.x + 3 * S
	local pw = 196
	local ph = 88
	local py = layout.y + 26 + 196 - ph

	setInk(Fx.paper)
	love.graphics.rectangle("fill", px, py, pw, ph)
	drawFrame(px, py, pw, ph)

	state.groupTips = state.groupTips or {}

	for i, faction in ipairs(Fx.ids) do
		local cell = {
			x = px + 10 + (i - 1) % 5 * 36,
			y = py + 10 + math.floor((i - 1) / 5) * 36,
			w = 32,
			h = 32,
		}
		local id = "fxpick" .. i
		local frame = "slot"
		local tint = {
			1,
			1,
			1,
		}

		if faction == state.faction then
			tint = Fx.paper
			frame = "slot_hover"
		elseif isHover(id) then
			tint = Fx.hoverTint
			frame = "slot_hover"
		end

		love.graphics.setColor(tint[1], tint[2], tint[3], 1)
		nineSlice(loadImage(PREFIX .. frame .. ".png"), cell.x, cell.y, cell.w, cell.h, 6)

		local icon = Fx.icon(faction)

		if icon then
			widgetsMod().faction_badge.drawIcon(icon, cell.x + 7, cell.y + 7, 1, 1, inkMid)
		end

		addHit(id, cell, {
			kind = "fxPick",
			faction = faction,
			-- [?] 第 5 参（默认标记）原始表达式含一处无法确定的局部量，按“已选中或（未选阵营且为首项）”推定
		}, false, faction == state.faction or not state.faction and i == 1)

		state.groupTips[id] = {
			x = cell.x,
			y = cell.y,
			w = cell.w,
			label = translate("faction." .. faction, faction),
		}
	end
end

-- 布局 A：左页分组网格 + 右页详情
layouts.A = function (snap)
	local view, pages, pageIdx, entry = resolveView(snap)
	local left = snap.rects[1]
	local right = snap.rects[2]
	local page = pages[pageIdx]
	local gridY = left.y + (snap.faction and Fx.plate(snap.faction, left) or drawGroupHeader(view, pageGroup(page, entry, "A", pageIdx), {
		x = left.x + 16,
		y = left.y,
		w = left.w - 2 * 16,
		h = left.h,
	})) - 4

	for i, e in ipairs(page and page.entries or {}) do
		local cols = view.tab.cols or 3
		local cellSize = cols == 4 and 48 or 64
		local cell = {
			x = left.x + 3 * S + (i - 1) % cols * (cellSize + S),
			y = gridY + math.floor((i - 1) / cols) * (cellSize + S),
			w = cellSize,
			h = cellSize,
		}
		local hover = isHover("cell" .. i)
		local selected = e == entry
		local frame = "slot"
		local tint = nil

		if selected then
			tint = muteA
			frame = "slot_selected"
		elseif hover then
			tint = muteB
			frame = "slot_hover"
		end

		drawIcon(frame, cell.x, cell.y, tint, cellSize, e)
		drawCell(e, cell, {
			cap = 2,
			still = not selected and not hover,
		})

		if state.edit and M.canEdit() and e.kind == "item" then
			local idText = tostring(e.id)
			local font = widgetsMod().text_fit.smallFont(currentLang(), bodyFont()) or bodyFont()
			local bw = math.min(cell.w - 8, textW(font, 1, idText) + 8)
			local bh = font:getHeight() + 8
			local bx = cell.x + cell.w - bw - 4
			local by = cell.y + cell.h - bh - 4

			drawFrameRect({
				x = bx,
				y = by,
				w = bw,
				h = bh,
			}, inkPale, 1, inkPaper)
			drawFitted(idText, bx + 4, by + 4, bw - 8, bh - 8, inkDark, {
				align = "center",
				font = font,
				key = "itemid:" .. idText,
			})
		end

		addHit("cell" .. i, cell, {
			kind = "select",
			entry = e,
		}, false, selected)
	end

	local grpIdx, grpCount = pageIdx, #pages

	if view.tab.breakGroups then
		grpIdx, grpCount = groupIndexOf(pages, pageIdx)
	end

	drawPager(left, grpIdx, grpCount, nil, nil, nil, 1 < pageIdx, pageIdx < #pages)

	if tabs[snap.tab] and tabs[snap.tab].id == "units" then
		Fx.button(left, snap, grpIdx, grpCount)
	end

	drawRecord(entry, right, {
		fade = true,
	})
end

-- 书本在屏幕上的原点（水平居中，纵向为 state.y 的滑动偏移）
local function bookOrigin()
	local vw = state.ui and state.ui.virtual and state.ui.virtual.W or 640

	return math.floor((vw - bookW) * 0.5), BOOK_TOP + math.floor(state.y + 0.5)
end

local function offsetRects(ox, oy)
	local out = {}

	for i, r in ipairs(pageRects) do
		out[i] = {
			x = ox + r.x,
			y = oy + r.y,
			w = r.w,
			h = r.h,
		}
	end

	return out
end

local function drawBook(snap, ox, oy, skipLayout)
	local img = loadImage("src/sprites/background/menu/collection.png")

	if img then
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(img, ox, oy, 0, S, S)
	end

	if skipLayout or not snap then
		return
	end

	snap.rects = offsetRects(ox, oy)

	local ok, err = pcall(layouts[snap.layout] or layouts.A, snap)

	if not ok then
		print("[collection] layout " .. tostring(snap.layout) .. " failed: " .. tostring(err))
	end
end

-- 翻页截图画布缓存
local canvasCache = {}

local function getCanvas(key, scale)
	local w = math.ceil(bookW * scale)
	local h = math.ceil(bookH * scale)
	local canvas = canvasCache[key]

	if not canvas or canvas:getWidth() ~= w or canvas:getHeight() ~= h then
		canvas = love.graphics.newCanvas(w, h)
		canvas:setFilter("linear", "linear")
		canvasCache[key] = canvas
	end

	return canvas
end

local function deviceScale()
	return math.max(1, love.graphics.transformPoint(1, 0) - love.graphics.transformPoint(0, 0))
end

local function capturePage(key, view, scale, skip)
	local canvas = getCanvas(key, scale)

	love.graphics.push("all")
	love.graphics.setCanvas(canvas)
	love.graphics.clear(0, 0, 0, 0)
	love.graphics.origin()
	love.graphics.scale(scale, scale)

	state.capturing = true

	local ok, err = pcall(drawBook, view, 0, 0, skip)

	state.capturing = false

	love.graphics.pop()

	if not ok then
		print("[collection] capture failed: " .. tostring(err))
	end

	return canvas
end

-- 纸页音效（克隆源音频以便重叠播放）
local soundCache = {}

local function cloneSound(key, src)
	local cached = soundCache[key]

	if not cached or cached.src ~= src then
		local ok, clone = pcall(function ()
			return src:clone()
		end)

		soundCache[key] = {
			src = src,
			s = ok and clone or src,
		}
	end

	return soundCache[key].s
end

local function playPaper(pitch, kind)
	if not (state.assets and state.assets.audio and state.assets.audio.paperHover) then
		return
	end

	local snd = cloneSound(kind or "turn", state.assets.audio.paperHover)

	if snd.setPitch then
		snd:setPitch(pitch or 1)
	end

	if snd:isPlaying() then
		snd:stop()
	end

	snd:play()
end

local lastPlay = -math.huge

local function throttle(fn)
	local now = love.timer.getTime()

	if now - lastPlay < 0.25 then
		return
	end

	lastPlay = now
	fn()
end

local pitches = {
	0.92,
	1,
	0.96,
	1.04,
}

local pitchIdx = 0

local BOOK = {
	bookW = bookW,
	bookH = bookH,
	spine = bookSpine,
	leafL = leafL,
	leafR = leafR,
	leafT = leafT,
	leafB = leafB,
}

local function startFlip(oldSnap, newSnap, dir, leaves, blank)
	local scale = deviceScale()

	local oldCanvas = capturePage("old", oldSnap, scale, blank)
	local newCanvas = capturePage("new", newSnap, scale, false)
	local blankCanvas = capturePage("blank", nil, scale, true)

	state.flip = require("src.ui.effects").page_turn.begin(state, oldCanvas, newCanvas, blankCanvas, dir, leaves, scale)

	pitchIdx = pitchIdx % #pitches + 1

	playPaper(pitches[pitchIdx])
end

local function drawFlip(flip, ox, oy)
	require("src.ui.effects").page_turn.draw(flip, ox, oy)
end

-- 书页底色（用于斑点扫描的比对色，0-255）
local paperRGB = {
	216,
	211,
	175,
}

local specksCache = nil

local function paperSpecks()
	if specksCache == nil then
		specksCache = {}

		local ok, data = pcall(love.image.newImageData, "src/sprites/background/menu/collection.png")

		if ok and data then
			for row = 0, data:getHeight() - 1 do
				for col = LEAF_RX / S, RAIL_R / S - 1 do
					local r, g, b, a = data:getPixel(col, row)

					if 0 < a and (math.abs(r * 255 - paperRGB[1]) > 1 or math.abs(g * 255 - paperRGB[2]) > 1 or math.abs(b * 255 - paperRGB[3]) > 1) then
						specksCache[#specksCache + 1] = {
							col,
							row,
						}
					end
				end
			end
		end
	end

	return specksCache
end

local function clipToLeaf(railX, ox, oy)
	local x1, y1 = love.graphics.transformPoint(railX, oy - 4)
	local x2, y2 = love.graphics.transformPoint(ox + bookW + 64, oy + bookH + 4)

	love.graphics.intersectScissor(math.floor(x1), math.floor(y1), math.ceil(x2 - x1), math.ceil(y2 - y1))
end

local tabQuad = nil

-- 右侧页签条（未激活页签带纸纹斑点裁剪效果）
local function drawTabs(ox, oy)
	local railX = ox + RAIL_R

	tabQuad = tabQuad or love.graphics.newQuad(0, 0, S, S, S, S)

	for i, tab in ipairs(tabs) do
		if not tab.hidden then
			local active = i == state.tab

			state.tabU[i] = state.tabU[i] or 0

			local img = loadImage(PREFIX .. tab.id .. (active and "" or "_dark") .. ".png")
			local px, py = require("src.ui.effects").codex_tab_motion.position(ox + (active and LEAF_RX or RAIL_R) - (active and 0 or state.tabU[i] * 2 * S), oy + TAB_Y + (visibleTabIndex(i) - 1) * TAB_STRIDE)
			local tabW = img and img:getWidth() or 40

			if img then
				love.graphics.push("all")
				love.graphics.setColor(1, 1, 1, 1)

				if not active then
					local sy = (py - oy) / S
					local sh = img:getHeight() / S

					for _, speck in ipairs(paperSpecks()) do
						if sy <= speck[2] and speck[2] < sy + sh then
							local sx = ox + speck[1] * S

							tabQuad:setViewport(math.max(0, sx - px), (speck[2] - sy) * S, S, S, img:getDimensions())
							love.graphics.draw(img, tabQuad, sx, oy + speck[2] * S)
						end
					end

					clipToLeaf(railX, ox, oy)
				end

				love.graphics.draw(img, px, py)
				love.graphics.pop()
			end

			local hitX = active and px or railX

			addHit("tab" .. i, {
				x = hitX,
				y = py,
				w = math.max(8, px + tabW - hitX),
				h = 32,
			}, {
				kind = "tab",
				tab = i,
			}, true)
		end
	end
end

-- 页签/分组悬停提示
local function drawTabTip(ox, oy)
	local hoverId = state.hover
	local tabIdx = hoverId and tonumber(hoverId:match("^tab(%d+)$"))
	local groupTip = hoverId and state.groupTips and state.groupTips[hoverId]

	if not groupTip and (not tabIdx or not tabs[tabIdx] or tabs[tabIdx].hidden) then
		state.tip = nil

		return
	end

	local now = love.timer.getTime()

	if not state.tip or state.tip.id ~= hoverId then
		state.tip = {
			id = hoverId,
			t0 = now,
		}
	end

	local ui = state.ui
	local cfg = ui and ui.synergyWindow and ui.synergyWindow.tooltip or {}
	-- 提示不透明度 = 渐显进度（行为测试逐行一致）
	local fade = clamp((now - state.tip.t0) / math.max(0.001, tonumber(cfg.fadeTime) or 0.15), 0, 1)
	local rise = (1 - fade) ^ 3 * (tonumber(cfg.risePx) or 2)
	local font = ui and ui.font or bodyFont()
	local padX, padY = 4, 4
	local label = groupTip and groupTip.label or translate(tabs[tabIdx].key, tabs[tabIdx].id)
	local tipW = math.floor(font:getWidth(label) + padX * 2 + 0.5)
	local tipH = math.floor(font:getHeight() + padY * 2 + 0.5)
	local tipX, tipY

	if groupTip then
		tipX = math.floor(groupTip.x + (groupTip.w - tipW) * 0.5 + 0.5)
		tipY = math.floor(groupTip.y - padY - tipH + rise + 0.5)
	else
		tipX = math.floor(ox + (state.tab == tabIdx and LEAF_RX or RAIL_R) - padX - tipW + 0.5)
		tipY = math.floor(oy + TAB_Y + (visibleTabIndex(tabIdx) - 1) * TAB_STRIDE + (32 - tipH) * 0.5 + rise + 0.5)
	end

	if not ui or not ui.tooltip or not ui.tooltip.drawPixelRoundedRect then
		love.graphics.setColor(0, 0, 0, 0.95 * fade)
		love.graphics.rectangle("fill", tipX, tipY, tipW, tipH)
	else
		ui.tooltip:drawPixelRoundedRect(tipX, tipY, tipW, tipH, {
			0,
			0,
			0,
			0.95 * fade,
		}, nil)
	end

	love.graphics.setFont(font)
	love.graphics.setColor(1, 1, 1, fade)

	if not (groupTip and groupTip.grade and require("src.ui.effects").rarity_text.draw(label, tipX + padX, tipY + padX - 1, groupTip.grade, fade)) then
		love.graphics.print(label, tipX + padX, tipY + padX - 1)
	end

	love.graphics.setColor(1, 1, 1, 1)
end

local function drawBackButton()
	local img = loadImage("src/sprites/mainmenu/backbutton.png")
	local a = clamp(state.back.alpha or 0, 0, 1)

	if not img or a <= 0.001 then
		return
	end

	local w, h = img:getDimensions()
	local scale = (state.back.scale or 0.9) * (0.82 + 0.18 * a)
	local cx, cy = 26, 38

	love.graphics.setColor(1, 1, 1, a)
	love.graphics.draw(img, cx, cy, 0, scale, scale, w / 2, h / 2)

	local hitW = w * 0.9
	local hitH = h * 0.9

	addHit("back", {
		x = cx - hitW / 2,
		y = cy - hitH / 2,
		w = hitW,
		h = hitH,
	}, {
		kind = "back",
	}, true)
end

function M.drawPadButtons(ox, oy)
	local ctrl = rawget(_G, "Controller")

	if not ctrl or not ctrl.padBadge or not ctrl.isPad or not ctrl.isPad() or state.phase == "leave" then
		return
	end

	if state.pagerAt and (state.pagerAt.canPrev or state.pagerAt.canNext) then
		local midY = state.pagerAt.y + PAGER_H * 0.5

		ctrl.padBadge("collection", "leftshoulder", state.pagerAt.prevX - 10, midY, {
			dim = not state.pagerAt.canPrev,
		})
		ctrl.padBadge("collection", "rightshoulder", state.pagerAt.nextX + ARROW_W + 10, midY, {
			dim = not state.pagerAt.canNext,
		})
	end

	local firstVis, lastVis = nil, nil

	for i, tab in ipairs(tabs) do
		if not tab.hidden then
			firstVis = firstVis or i
			lastVis = i
		end
	end

	if firstVis and firstVis ~= lastVis then
		local bx = ox + RAIL_R + 32

		ctrl.padBadge("collection", "triggerleft", bx, oy + TAB_Y + (visibleTabIndex(firstVis) - 1) * TAB_STRIDE - 9)
		ctrl.padBadge("collection", "triggerright", bx, oy + TAB_Y + (visibleTabIndex(lastVis) - 1) * TAB_STRIDE + 32 + 9)
	end

	local backAlpha = clamp(state.back.alpha or 0, 0, 1)
	local fxAt = state.fxClearAt

	if 0.5 < backAlpha and fxAt and Fx.isOpen() and not state.fxPicker and not state.note and not state.flip then
		ctrl.padBadge("collection", "back", fxAt.x + 9, fxAt.y, {
			alpha = backAlpha,
		})
	elseif 0.5 < backAlpha then
		ctrl.padBadge("collection", "back", 44, 55, {
			alpha = backAlpha,
		})
	end
end

function M.draw(ui, alpha)
	if not state.open then
		return
	end

	state.ui = ui or state.ui

	love.graphics.push("all")
	love.graphics.setStencilTest()
	love.graphics.setShader()

	local vw = ui and ui.virtual and ui.virtual.W or 640
	local vh = ui and ui.virtual and ui.virtual.H or 360
	local prevHits = state.hits or {}

	state.hits = {}
	state.readingViews = {}
	state.groupOpen = nil
	state.groupTips = {}
	state.fxClearAt = nil
	state.fxNoMark = state.fxPicker and state.tab == 1 and not state.flip and not state.flipReq or nil

	if state.flip or state.flipReq then
		for _, hit in ipairs(prevHits) do
			if hit.keep and hit.id ~= "back" and not hit.id:match("^tab") then
				state.hits[#state.hits + 1] = hit
			end
		end
	end

	love.graphics.setColor(0, 0, 0, 0.65 * clamp(alpha or 1, 0, 1) * clamp(state.back.alpha or 0, 0, 1))
	love.graphics.rectangle("fill", 0, 0, vw, vh)

	local ox, oy = bookOrigin()

	if state.flipReq then
		local req = state.flipReq

		state.flipReq = nil

		local ok, err = pcall(startFlip, req.old, viewSnapshot(), req.dir, req.leaves, req.blank)

		if not ok then
			print("[collection] flip failed: " .. tostring(err))

			state.flip = nil
		end
	end

	drawBackButton()

	local titleImg = loadImage(TITLE_IMG)

	if titleImg then
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(titleImg, math.floor((vw - titleImg:getWidth()) * 0.5), TITLE_PAD + math.floor(state.title.y + 0.5))
	end

	if state.flip then
		drawFlip(state.flip, ox, oy)
	elseif state.phase == "enter" and not state.revealed then
		drawBook(nil, ox, oy, true)
	else
		state.inkAlpha = 1

		drawBook(viewSnapshot(), ox, oy, false)
	end

	state.inkAlpha = 1

	drawTabs(ox, oy)
	Fx.drawPicker()
	M.drawPadButtons(ox, oy)
	drawTabTip(ox, oy)

	local tooltip = ui and ui.tooltip

	if isHover("faction") and state.factionTip and tooltip and tooltip.drawCollectionFactionTip then
		local anchor = state.factionTip.anchor

		tooltip:drawCollectionFactionTip(state.factionTip.id, {
			source = "collection",
			x = anchor.x,
			y = anchor.y,
			w = anchor.w,
			h = anchor.h,
		})
	end

	if isHover("imprint") and state.imprintTip and tooltip and tooltip.drawCollectionTip then
		local anchor = state.imprintTip.anchor

		tooltip:drawCollectionTip(state.imprintTip.title, state.imprintTip.desc, {
			w = 160,
			source = "collection",
			x = anchor.x + anchor.w - 160,
			y = anchor.y,
			h = anchor.h,
		})
	end

	love.graphics.pop()
end

-- 请求翻页（实际翻页在下一帧 draw 时执行截图）
local function requestFlip(oldSnap, dir, leaves, blank)
	state.scrollDrag = nil
	state.readingViews = {}
	state.fxPicker = false

	if state.flip then
		state.flip = nil
	end

	state.flipReq = {
		old = oldSnap,
		dir = dir,
		leaves = leaves or 1,
		blank = blank,
	}
end

function Fx.isOpen()
	return state.faction ~= nil and tabs[state.tab] ~= nil and tabs[state.tab].id == "units"
end

function Fx.leave()
	state.fxPicker = false
	state.faction = nil
	state.scrollDrag = nil
	state.readingViews = {}
	state.note = nil
	state.ink = 0

	requestFlip(viewSnapshot(), -1, 2)
end

local function selectEntry(entry)
	local pos = tabPos(state.tab)

	if pos.sel == entry.index then
		return
	end

	local snap = viewSnapshot()
	local _, pages, curPage = resolveView(snap)

	pos.page = nil
	pos.sel = entry.index
	state.scrollDrag = nil
	state.readingViews = {}
	state.ink = 0

	if snap.faction and entry.faction ~= snap.faction then
		state.faction = nil
		state.note = nil

		requestFlip(snap, 1, 2)

		return
	end

	local target = (not snap.faction and entry._page and entry._page[state.layout]) or Fx.pageOf(snap.tab, snap.faction, entry)

	if target and target ~= curPage then
		state.note = nil

		requestFlip(snap, curPage < target and 1 or -1, 1 < math.abs(target - curPage) and 2 or 1)
	end
end

function M.turnPage(dir)
	if not state.open or state.phase == "leave" then
		return false
	end

	local snap = viewSnapshot()
	local _, pages, curPage = resolveView(snap)
	local target = curPage + dir

	if target < 1 or #pages < target then
		return false
	end

	local pos = tabPos(state.tab)
	local first = pages[target].entries[1]

	pos.sel = first and first.index or pos.sel
	pos.page = nil
	state.note = nil

	requestFlip(snap, dir, 1)

	return true
end

local function gotoPage(pageIdx)
	local snap = viewSnapshot()
	local _, pages, curPage = resolveView(snap)

	if pageIdx == curPage or not pages[pageIdx] then
		return
	end

	local pos = tabPos(state.tab)

	pos.sel = pages[pageIdx].entries[1].index
	pos.page = nil
	state.note = nil

	requestFlip(snap, curPage < pageIdx and 1 or -1, 1 < math.abs(pageIdx - curPage) and 2 or 1)
end

local function switchTab(tabIdx)
	if tabIdx == state.tab or not tabs[tabIdx] or tabs[tabIdx].hidden then
		return
	end

	state.fxPicker = false

	local dir = state.tab < tabIdx and 1 or -1
	local snap = viewSnapshot()

	state.tab = tabIdx
	state.note = nil

	requestFlip(snap, dir, 3)
end

function M.turnTab(dir)
	if not state.open or state.phase == "leave" then
		return false
	end

	local start = state.tab
	local nxt = start

	for _ = 1, #tabs do
		nxt = (nxt - 1 + dir) % #tabs + 1

		if not tabs[nxt].hidden then
			break
		end
	end

	if nxt == start then
		return false
	end

	if state.host and state.host.click then
		state.host.click()
	end

	switchTab(nxt)

	return true
end

function M.isTurning()
	return state.flip ~= nil or state.flipReq ~= nil
end

function M.getLayout()
	return state.layout
end

function M.isOpen()
	return state.open == true
end

function M.isInteractive()
	return state.open == true and state.phase ~= "leave"
end

function M.open(ui, assets, host)
	for _, tab in ipairs(tabs) do
		if tab.id == "endless" then
			tab.hidden = require("src.game.endless").isEditionLocked()
		end
	end

	state.host = host
	state.assets = assets
	state.ui = ui

	for i, tab in ipairs(tabs) do
		if tab.id == "cores" then
			chapterCache[i] = nil
		end
	end

	if not tabs[state.tab] or tabs[state.tab].hidden then
		state.tab = 1
	end

	state.edit = false
	state.phase = "enter"
	state.open = true
	state.fxPicker = false
	state.v = 0
	state.y = (ui and ui.virtual and ui.virtual.H or 360) - BOOK_TOP + 8
	state.note = nil
	state.flipReq = nil
	state.flip = nil
	state.revealed = false
	state.back.scale = 0.9
	state.back.alpha = 0
	state.title.v = 0
	state.title.y = titleHomeY()
	state.pressed = nil
	state.hover = nil
	state.lvU = {}
	state.grpU = {}
	state.tabU = {}
	state.hits = {}
	state.scrollDrag = nil
	state.readingBox = nil
	state.readingKey = nil
	state.readingViews = {}
	state.reading = {}
end

function M.close()
	if not state.open or state.phase == "leave" then
		return
	end

	state.edit = false
	state.phase = "leave"
	state.note = nil

	if state.host and state.host.click then
		state.host.click()
	end
end

function M.reset()
	state.edit = false
	state.note = nil
	state.flipReq = nil
	state.flip = nil
	state.phase = "closed"
	state.open = false
	state.hits = {}
	state.scrollDrag = nil
	state.readingBox = nil
	state.readingKey = nil
	state.readingViews = {}
	state.reading = {}
end

function M.update(dt, mx, my)
	if not state.open then
		return nil
	end

	if not state.flip and not state.flipReq then
		for _, view in ipairs(state.readingViews) do
			widgetsMod().smooth_scroll.update(view, "offset", dt, view.overflow)
		end
	end

	if state.scrollDrag and my and not state.flip and not state.flipReq then
		local drag = state.scrollDrag
		local view = drag.view
		local span = view.track.h - view.thumb.h

		if 0 < span then
			scrollTo(view, (my - drag.grab - view.track.y) / span * view.overflow, true)
		end
	end

	state.time = (state.time or 0) + dt

	local targetY = state.phase == "leave" and (state.ui and state.ui.virtual and state.ui.virtual.H or 360) - BOOK_TOP + 16 or 0
	local springK = 90
	local damp = 14
	local maxV = 2000

	if state.phase == "leave" then
		maxV = maxV * 1.5
		springK = springK * 1.35
	end

	local dy = targetY - state.y

	state.v = clamp((state.v + dy * springK * dt) * math.exp(-damp * dt), -maxV, maxV)
	state.y = state.y + state.v * dt

	state.back.alpha = state.back.alpha + ((state.phase == "leave" and 0 or 1) - state.back.alpha) * math.min(1, dt * 10)

	local title = state.title
	local titleDelta = (state.phase == "leave" and titleHomeY() or 0) - title.y

	title.v = clamp((title.v + titleDelta * springK * dt) * math.exp(-damp * dt), -maxV, maxV)
	title.y = title.y + title.v * dt

	if math.abs(titleDelta) <= 0.5 and math.abs(title.v) <= 10 then
		title.v = 0
		title.y = title.y + titleDelta
	end

	if state.phase == "enter" and not state.revealed and math.abs(dy) < 40 then
		state.revealed = true

		requestFlip(nil, 1, 3, true)
	end

	if math.abs(dy) <= (state.phase == "leave" and 2 or 0.5) and math.abs(state.v) <= (state.phase == "leave" and 35 or 10) then
		state.v = 0
		state.y = targetY

		if state.phase == "leave" then
			state.flip = nil
			state.phase = "closed"
			state.open = false

			return "closed"
		elseif state.phase == "enter" then
			state.phase = "idle"
		end
	end

	if state.flip then
		state.flip.t = state.flip.t + dt

		if state.flip.dur <= state.flip.t then
			state.flip = nil
		end
	end

	state.ink = math.min(1, (state.ink or 1) + dt / 0.18)

	local hoverId = nil

	if state.phase ~= "leave" then
		for i = #state.hits, 1, -1 do
			local hit = state.hits[i]

			if mx and hit.x <= mx and mx < hit.x + hit.w and hit.y <= my and my < hit.y + hit.h then
				hoverId = hit.id

				break
			end
		end
	end

	if hoverId ~= state.hover then
		local ctrl = rawget(_G, "Controller")
		local muted = ctrl and ctrl.muteHover and ctrl.muteHover()

		if hoverId and not muted then
			local playHover = function ()
				playPaper(1, "hover")
			end

			local tabIdx = tonumber(hoverId:match("^tab(%d+)$"))

			if tabIdx and tabIdx ~= state.tab then
				throttle(playHover)
			elseif hoverId:match("^grp%d+$") then
				if hoverId ~= state.groupOpen then
					throttle(playHover)
				end
			elseif (hoverId == "back" or hoverId:match("^pager") or hoverId == "fxbutton" or hoverId:match("^fxpick")) and state.host and state.host.hover then
				throttle(state.host.hover)
			end
		end

		state.hover = hoverId
	end

	local motion = require("src.ui.effects").codex_tab_motion

	for i = 1, #tabs do
		state.tabU[i] = motion.step(state.tabU[i], state.hover == "tab" .. i and 1 or 0, dt)
	end

	if state.hover and state.hover:match("^grp%d+$") then
		state.grpU[state.hover] = state.grpU[state.hover] or 0
	end

	for k, v in pairs(state.grpU) do
		state.grpU[k] = motion.step(v, state.hover == k and 1 or 0, dt)
	end

	if state.hover and state.hover:match("^itemlv%d+$") then
		state.lvU[state.hover] = state.lvU[state.hover] or 0
	end

	for k, v in pairs(state.lvU) do
		local target = state.hover == k and 1 or 0
		local nv = v + (target - v) * (1 - math.exp(-10 * math.max(0, dt or 0)))

		state.lvU[k] = math.abs(nv - target) < 0.002 and target or nv
	end

	state.back.scale = state.back.scale + ((state.pressed == "back" and state.hover == "back" and 0.85 or state.hover == "back" and 1 or 0.9) - state.back.scale) * math.min(1, dt * 14)

	return nil
end

local function hitTest(x, y)
	for i = #state.hits, 1, -1 do
		local hit = state.hits[i]

		if (not state.flip or hit.keep) and hit.x <= x and x < hit.x + hit.w and hit.y <= y and y < hit.y + hit.h then
			return hit
		end
	end

	return nil
end

function M.toggleEdit()
	if not M.isInteractive() or not M.canEdit() or not state.revealed or state.flip or state.flipReq then
		return false
	end

	state.edit = not state.edit
	state.scrollDrag = nil
	state.pressed = nil
	state.note = nil

	if state.host and state.host.click then
		state.host.click()
	end

	return true
end

function M.toggleEntry(entry)
	if not state.edit or not M.isInteractive() or not M.canEdit() or state.flip or state.flipReq then
		return false
	end

	if not require("src.game.discovery").setCodexVisibility(entry, M.isUnseen(entry)) then
		return false
	end

	state.scrollDrag = nil
	state.readingBox = nil
	state.readingKey = nil
	state.readingViews = {}
	state.reading = {}
	state.note = nil

	if state.host and state.host.changed then
		state.host.changed()
	end

	return true
end

function M.mousepressed(x, y, button)
	if not M.isInteractive() then
		return true
	end

	if button ~= 1 then
		return true
	end

	local hit = hitTest(x, y)

	state.pressed = hit and hit.id or nil

	local action = hit and hit.action or {}

	if action.kind == "readThumb" then
		widgetsMod().smooth_scroll.stop(action.view, "offset")

		state.scrollDrag = {
			view = action.view,
			grab = y - action.view.thumb.y,
		}
	elseif action.kind == "readTrack" then
		widgetsMod().smooth_scroll.shift(action.view, "offset", (y < action.view.thumb.y and -1 or 1) * math.max(1, (action.view.scrollState and action.view.scrollState.lineCount or 2) - 1) * action.view.lineH, action.view.overflow, action.view.lineH)
	end

	return true
end

function M.mousereleased(x, y, button)
	if not M.isInteractive() then
		return true
	end

	if button ~= 1 then
		return true
	end

	if state.scrollDrag then
		local view = state.scrollDrag.view

		if view.lineH and 0 < view.lineH then
			scrollTo(view, math.floor(view.offset / view.lineH + 0.5) * view.lineH)
		end

		state.pressed = nil
		state.scrollDrag = nil

		return true
	end

	local pressedId = state.pressed

	state.pressed = nil

	local hit = hitTest(x, y)

	if not hit then
		if state.note then
			state.note = nil
		end

		return true
	end

	if hit.id ~= pressedId then
		return true
	end

	local host = state.host or {}
	local action = hit.action or {}

	if action.kind == "back" then
		M.close()
	elseif action.kind == "tab" then
		if action.tab ~= state.tab then
			if host.click then
				host.click()
			end

			switchTab(action.tab)
		end
	elseif action.kind == "page" then
		M.turnPage(action.dir)
	elseif action.kind == "group" then
		local _, pages, curPage = resolveView(viewSnapshot())
		local target = nil

		for i, p in ipairs(pages) do
			if p.group == action.group then
				target = i

				break
			end
		end

		if target and target ~= curPage then
			if host.click then
				host.click()
			end

			gotoPage(target)
		end
	elseif action.kind == "goto" then
		gotoPage(action.page)
	elseif action.kind == "select" then
		if host.click then
			host.click()
		end

		if state.edit and hit.id:match("^cell%d+$") then
			M.toggleEntry(action.entry)
		end

		selectEntry(action.entry)
	elseif action.kind == "itemLevel" then
		if action.level ~= (state.itemLevel and state.itemLevel.id == action.id and state.itemLevel.level or 1) then
			if host.click then
				host.click()
			end

			state.itemLevel = {
				id = action.id,
				level = action.level,
			}
		end
	elseif action.kind == "readStep" then
		widgetsMod().smooth_scroll.shift(action.view, "offset", action.dir * action.view.lineH, action.view.overflow, action.view.lineH)
	elseif action.kind == "note" then
		if host.click then
			host.click()
		end

		if state.note ~= action.entry then
			state.noteSide = action.side
			state.note = action.entry
		else
			state.note = nil
		end
	elseif action.kind == "fxButton" then
		if host.click then
			host.click()
		end

		state.fxPicker = not state.fxPicker
	elseif action.kind == "fxPick" then
		if host.click then
			host.click()
		end

		if state.faction ~= action.faction then
			state.fxPicker = false
			state.faction = action.faction
			state.scrollDrag = nil
			state.readingViews = {}
			state.note = nil
			state.ink = 0

			requestFlip(viewSnapshot(), 1, 2)
		else
			Fx.leave()
		end
	elseif action.kind == "fxClear" then
		if host.click then
			host.click()
		end

		Fx.leave()
	elseif action.kind == "fxClose" then
		state.fxPicker = false
	end

	return true
end

function M.wheelmoved(dx, dy, mx, my)
	if not M.isInteractive() then
		return M.isOpen()
	end

	if state.flip or state.flipReq or not dy or dy == 0 then
		return true
	end

	if mx == nil then
		mx, my = love.mouse.getPosition()

		if _G.toVirtual then
			mx, my = _G.toVirtual(mx, my)
		end
	end

	local view = nil

	for _, v in ipairs(state.readingViews) do
		if v.x <= mx and mx < v.x + v.w + 3 and v.y <= my and my < v.y + v.h then
			view = v

			break
		end
	end

	local box = state.readingBox

	if not view and box and box.x <= mx and mx < box.x + box.w and box.y <= my and my < box.y + box.h then
		view = state.readingViews[1]
	end

	local ctrl = rawget(_G, "Controller")

	if not view and ctrl and ctrl.isPad and ctrl.isPad() then
		for _, v in ipairs(state.readingViews) do
			if 0 < (v.overflow or 0) then
				view = v

				break
			end
		end
	end

	if view then
		widgetsMod().smooth_scroll.shift(view, "offset", -dy * view.lineH, view.overflow, view.lineH)
	end

	return true
end

function M.keypressed(key)
	if not state.open then
		return false
	end

	if require("src.ui.controller").keyAction(key) == "collection_edit" then
		M.toggleEdit()

		return true
	end

	if type(key) ~= "string" or key:match("^f%d+$") then
		return false
	end

	if key == "escape" or key == "backspace" then
		if state.fxPicker then
			state.fxPicker = false
		elseif state.note then
			state.note = nil
		elseif Fx.isOpen() then
			if state.host and state.host.click then
				state.host.click()
			end

			Fx.leave()
		else
			M.close()
		end
	elseif key == "left" or key == "pageup" then
		M.turnPage(-1)
	elseif key == "right" or key == "pagedown" then
		M.turnPage(1)
	end

	return true
end

-- 在截图模式下调用绘制函数（供纸面分页器使用）
local function withCapture(ui, fn, ...)
	local savedAlpha = state.inkAlpha
	local savedCapturing = state.capturing
	local savedUi = state.ui

	state.inkAlpha = 1
	state.capturing = true
	state.ui = ui or state.ui

	local ok, a, b, c = pcall(fn, ...)

	state.inkAlpha = savedAlpha
	state.capturing = savedCapturing
	state.ui = savedUi

	if not ok then
		print("[collection] paper pager failed: " .. tostring(a))

		return nil
	end

	return a, b, c
end

function M.pagerBoxes(rect, page, pages, ui)
	local prevX, nextX, y = withCapture(ui, drawPager, rect, page, pages, nil, nil, true)

	if not y then
		return nil
	end

	return {
		dir = -1,
		x = prevX,
		y = y,
		w = ARROW_W + 4,
		h = PAGER_H + 4,
	}, {
		dir = 1,
		x = nextX,
		y = y,
		w = ARROW_W + 4,
		h = PAGER_H + 4,
	}
end

function M.paperPager(rect, page, pages, ui, hotDir)
	withCapture(ui, drawPager, rect, page, pages, nil, hotDir)
end

M._layouts = layouts
M._tabs = tabs
M._lineage = lineage

return M
