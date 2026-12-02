-- src/ui/screen.lua (LuaJIT 2.1, stripped, GC64 — reconstructed)
-- 模块作用: 屏幕/画布工具集。layout.compute 按虚拟分辨率与 slot 配置算出
--           各 UI 区域的位置; canvas 负责按 DPI 密度创建/复用画布及边缘
--           抖动/接缝绘制; preview 是显示预览框; shake 查震屏开关;
--           reverse_nudge 给反向 nudge 按钮算命中区。

if jit then
	jit.off(true, true)
end

local EPS = 0.0001

-- 正数校验: 非法 (nil/NaN/<=0/无穷) 时返回 fallback
local function validPositive(value, fallback)
	value = tonumber(value)

	if not value or value ~= value or value <= 0 or value == math.huge then
		return fallback
	end

	return value
end

local function getDPIScale(canvas)
	if not canvas or not canvas.getDPIScale then
		return 1
	end

	local ok, scale = pcall(canvas.getDPIScale, canvas)

	if not ok then
		return 1
	end

	return validPositive(scale, 1)
end

local canvas = {}

local function chooseDensity(value)
	local dpi = validPositive(value, 1)
	local rounded = math.floor(dpi + 0.5)

	if rounded >= 2 and math.abs(dpi - rounded) <= EPS and rounded % 2 == 0 then
		return 2
	end

	return math.max(1, dpi)
end

canvas.chooseDensity = chooseDensity

function canvas.getDensity(canvasObj)
	return getDPIScale(canvasObj)
end

local function canvasMatches(canvasObj, w, h, density)
	if not canvasObj or not canvasObj.getWidth or not canvasObj.getHeight then
		return false
	end

	local okW, actualW = pcall(canvasObj.getWidth, canvasObj)
	local okH, actualH = pcall(canvasObj.getHeight, canvasObj)

	if not okW or not okH or actualW ~= w or actualH ~= h then
		return false
	end

	if canvasObj.getPixelDimensions then
		local okP, pixelW, pixelH = pcall(canvasObj.getPixelDimensions, canvasObj)

		if okP then
			return pixelW == math.floor(w * density + 0.5) and pixelH == math.floor(h * density + 0.5)
		end
	end

	return math.abs(getDPIScale(canvasObj) - density) <= EPS
end

local function createCanvas(w, h, density)
	if not love or not love.graphics or not love.graphics.newCanvas then
		return nil, "love.graphics.newCanvas is unavailable"
	end

	local ok, canvasObj = pcall(love.graphics.newCanvas, w, h, {
		format = "rgba8",
		msaa = 0,
		dpiscale = density
	})

	if not ok or not canvasObj then
		return nil, tostring(canvasObj or "canvas allocation failed")
	end

	canvasObj.setFilter(canvasObj, "nearest", "nearest")

	return canvasObj
end

function canvas.ensure(canvasObj, w, h, dpiValue, force)
	w = math.max(1, math.floor(validPositive(w, 1) + 0.5))
	h = math.max(1, math.floor(validPositive(h, 1) + 0.5))

	local density = canvas.chooseDensity(dpiValue)

	if not force and canvasMatches(canvasObj, w, h, density) then
		return canvasObj, false, getDPIScale(canvasObj), nil
	end

	local newCanvas, err = createCanvas(w, h, density)

	if not newCanvas then
		if canvasObj then
			return canvasObj, false, getDPIScale(canvasObj), err
		end

		if math.abs(density - 1) > EPS then
			newCanvas, err = createCanvas(w, h, 1)
		end
	end

	if not newCanvas then
		return nil, false, 1, err
	end

	if canvasObj and canvasObj ~= newCanvas and canvasObj.release then
		pcall(canvasObj.release, canvasObj)
	end

	return newCanvas, true, getDPIScale(newCanvas), nil
end

local quadCache = {}

local function drawQuadImage(image, keyPrefix, x, y, w, h)
	local imageW, imageH = image.getDimensions(image)
	local key = keyPrefix .. ":" .. imageW .. "x" .. imageH
	local quad = quadCache[key]

	if not quad then
		quad = love.graphics.newQuad(x, y, w, h, imageW, imageH)
		quadCache[key] = quad
	end

	local wrapX, wrapY = image:getWrap()
	local needClamp = wrapX ~= "clamp" or wrapY ~= "clamp"

	if needClamp then
		image.setWrap(image, "clamp", "clamp")
	end

	love.graphics.draw(image, quad, x, y)

	if needClamp then
		image.setWrap(image, wrapX, wrapY)
	end
end

function canvas.drawShakeEdges(canvasObj, amount)
	amount = math.ceil(tonumber(amount) or 0)

	if not canvasObj or not canvasObj.getDimensions or amount <= 0 then
		return false
	end

	local w, h = canvasObj.getDimensions(canvasObj)

	drawQuadImage(canvasObj, "shake" .. amount, -amount, -amount, w + amount * 2, h + amount * 2)

	return true
end

function canvas.drawEdgeSeams(canvasObj)
	if not canvasObj or not canvasObj.getDimensions then
		return false
	end

	local w, h = canvasObj.getDimensions(canvasObj)

	drawQuadImage(canvasObj, "seamR", w - 1, 0, 2, h + 1)
	drawQuadImage(canvasObj, "seamB", 0, h - 1, w + 1, 2)

	return true
end

local layout = {}

function layout.compute(ctx)
	local virtualW = ctx.virtual.W
	local virtualH = ctx.virtual.H
	local margin = ctx.margin
	local leftX = math.max(0, margin - math.floor(14 * ctx.scale))
	local leftY = margin + math.floor(8 * ctx.scale) + math.floor(10 * ctx.scale)
	local leftW = math.floor(virtualW * 0.35)
	local leftH = virtualH - (margin + math.floor(8 * ctx.scale) + math.floor(8 * ctx.scale)) - math.floor(20 * ctx.scale)
	local rightX = leftX + leftW + margin + -math.floor(24 * ctx.scale)
	local rightY = margin + math.floor(56 * ctx.scale) + -math.floor(30 * ctx.scale)
	local slotCfg = ctx.slot
	local gridW = slotCfg.cols * slotCfg.cellSize + (slotCfg.cols - 1) * math.floor(slotCfg.gutter * 0.25)
	local gridH = slotCfg.rows * slotCfg.cellSize + (slotCfg.rows - 1) * math.floor(slotCfg.gutter * 0.25)
	local panelW = math.max(gridW + slotCfg.panelPad * 2, math.floor(220 * ctx.scale))
	local panelH = math.max(gridH + slotCfg.panelPad * 2 + math.floor(36 * ctx.scale), math.floor(200 * ctx.scale))
	local panelX = leftX + math.floor((leftW - panelW) * 0.5)
	local panelY = leftY + math.floor((leftH - panelH) * 0.5)
	local gridX = panelX + slotCfg.panelPad + math.floor((panelW - slotCfg.panelPad * 2 - gridW) / 2) + (slotCfg.bgOffsetX or 0) + (slotCfg.bgAnimX or 0)
	local gridY = panelY + slotCfg.panelPad + math.floor(40 * ctx.scale * slotCfg.scale) + (slotCfg.bgOffsetY or 0) + (slotCfg.bgAnimY or 0)
	local spinW = math.floor(96 * ctx.scale)
	local spinH = math.floor(28 * ctx.scale)
	local spinX = panelX + math.floor((panelW - spinW) / 2)
	local spinY = panelY + panelH - spinH - math.floor(12 * ctx.scale)

	return {
		screen = {
			W = virtualW,
			H = virtualH
		},
		left = {
			x = leftX,
			y = leftY,
			w = leftW,
			h = leftH
		},
		right = {
			x = rightX,
			y = rightY,
			w = 380,
			h = 260
		},
		slotPanel = {
			x = panelX,
			y = panelY,
			w = panelW,
			h = panelH
		},
		grid = {
			x = gridX,
			y = gridY,
			w = gridW,
			h = gridH
		},
		spinBtn = {
			x = spinX,
			y = spinY,
			w = spinW,
			h = spinH
		},
		nudgeBtns = (function ()
			local buttons = {}
			local unit = math.max(1, math.floor((ctx.scale or 1) + 0.5))
			local cfg = ctx and ctx.nudgeButtons or {}
			local offsetX = (tonumber(cfg.offsetX or 0) or 0) * unit
			local offsetY = (tonumber(cfg.offsetY or 0) or 0) * unit
			local gap = (tonumber(cfg.gapAboveSpin or 3) or 3) * unit
			local btnW = unit * 39
			local btnH = unit * 28
			local colW = gridW / slotCfg.cols

			for i = 1, slotCfg.cols do
				table.insert(buttons, {
					x = math.floor(gridX + (i - 0.5) * colW - btnW / 2 + offsetX),
					y = math.floor(spinY - btnH - gap + offsetY),
					w = btnW,
					h = btnH
				})
			end

			return buttons
		end)(),
		startBtn = (function ()
			local w = math.floor(130 * ctx.scale)

			return {
				x = math.floor((virtualW - w) / 2),
				y = margin + math.floor(8 * ctx.scale),
				w = w,
				h = math.floor(28 * ctx.scale)
			}
		end)()
	}
end

local previewEnabled = false
local previewFont = nil
local PREVIEW_REF_W = 3000
local PREVIEW_REF_H = 2000

local preview = {}

function preview.toggle()
	previewEnabled = not previewEnabled

	return previewEnabled
end

function preview.layout(w, h, gameW, gameH)
	if not previewEnabled or w <= 0 or h <= 0 then
		return nil
	end

	local fit = math.min(w / PREVIEW_REF_W, h / PREVIEW_REF_H)
	local viewW = PREVIEW_REF_W * fit
	local viewH = PREVIEW_REF_H * fit
	local x = (w - viewW) * 0.5
	local y = (h - viewH) * 0.5
	local gameScale = math.min(PREVIEW_REF_W / gameW, PREVIEW_REF_H / gameH)

	return {
		x = x,
		y = y,
		w = viewW,
		h = viewH,
		scale = gameScale * fit,
		gameX = x + math.floor((PREVIEW_REF_W - gameW * gameScale) * 0.5 + 0.5) * fit,
		gameY = y + math.floor((PREVIEW_REF_H - gameH * gameScale) * 0.5 + 0.5) * fit
	}
end

function preview.draw()
	if not previewEnabled then
		return
	end

	local graphics = love.graphics
	local screenW = graphics.getWidth()
	local screenH = graphics.getHeight()
	local rect = preview.layout(screenW, screenH, 640, 360)

	if not rect then
		return
	end

	if not previewFont then
		previewFont = graphics.newFont(14)
	end

	graphics.push("all")
	graphics.origin()
	graphics.setShader()
	graphics.setScissor()
	graphics.setStencilTest()
	graphics.setBlendMode("alpha", "alphamultiply")
	graphics.setColor(0.12, 0.14, 0.18, 1)
	graphics.rectangle("fill", 0, 0, rect.x, screenH)
	graphics.rectangle("fill", rect.x + rect.w, 0, screenW - rect.x - rect.w, screenH)
	graphics.rectangle("fill", rect.x, 0, rect.w, rect.y)
	graphics.rectangle("fill", rect.x, rect.y + rect.h, rect.w, screenH - rect.y - rect.h)
	graphics.setColor(0.5, 0.7, 0.9, 1)
	graphics.setLineWidth(1)
	graphics.setLineStyle("rough")
	graphics.rectangle("line", rect.x + 0.5, rect.y + 0.5, rect.w - 1, rect.h - 1)
	graphics.setFont(require("src.data.font_resolver").developerFont(_G.ui and _G.ui.font or previewFont))
	graphics.printf(require("src.data.language").getText("display_preview_hint", "ko"), rect.x + 8, rect.y + 8, rect.w - 16, "center")
	graphics.pop()
end

local shake = {}

function shake.enabled()
	local ui = rawget(_G, "ui")
	local settings = type(ui) == "table" and ui.menuSettings or false

	return type(settings) ~= "table" or settings.screenShake ~= false
end

-- reverse_nudge 用: 把 rect 的左上角按 (dx, dy) 偏移并取整
local function offsetPoint(rect, dx, dy)
	return math.floor(rect.x + dx + 0.5), math.floor(rect.y + dy + 0.5)
end

local reverse_nudge = {
	SPLIT_Y = 13,
	DRAW_Y = -1,
}

function reverse_nudge.halfAt(rect, dx, dy, px, py)
	local _, oy = offsetPoint(rect, dx, dy)

	return py < oy + reverse_nudge.SPLIT_Y and "up" or "down"
end

function reverse_nudge.extraHit(rect, dx, dy, px, py)
	local ox, oy = offsetPoint(rect, dx, dy)

	return px >= ox + 2 and px < ox + 37 and py >= oy + 1 and py < oy + 27
end

function reverse_nudge.padTargets(id, rect, dx, dy, addTarget)
	local ox, oy = offsetPoint(rect, dx, dy)

	addTarget({
		id = "nudge" .. id .. "u",
		x = ox + 2,
		y = oy + 1,
		w = 35,
		h = reverse_nudge.SPLIT_Y - 1
	})
	addTarget({
		id = "nudge" .. id .. "d",
		x = ox + 2,
		y = oy + reverse_nudge.SPLIT_Y,
		w = 35,
		h = 27 - reverse_nudge.SPLIT_Y
	})
end

return {
	layout = layout,
	canvas = canvas,
	preview = preview,
	shake = shake,
	reverse_nudge = reverse_nudge
}
