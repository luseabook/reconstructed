-- tooltip.lua 还原（由 LuaJIT 字节码反编译 + 对照反汇编清单手工修正）
-- 原文件: Slotbound-iOS/src/ui/tooltip.lua (LuaJIT 2.1, stripped, GC64)
-- 模块作用: 单位/印记/阵营等悬浮提示框。负责悬停目标的探测、属性信息构建、
--           布局计算与绘制 (含描边精灵、箔面着色器、统计说明浮层等)。

if jit then
	jit.off(true, true)
end

local M = {}

local power = require("src.game.power")
local constants = require("src.data.constants")
local imprint = require("src.ui.imprint")
local language = require("src.data.language")
local faction = require("src.data.faction")

-- 把各种写法的品阶字符串归一化为 normal/advanced/rare/legendary/prism/special
local function normalizeGrade(grade)
	if not grade then
		return "normal"
	end

	if grade:lower() == "special" then
		return "special"
	end

	if grade == "rare" or grade == "r" then
		return "rare"
	end

	if grade == "advanced" or grade == "a" then
		return "advanced"
	end

	if grade == "legendary" or grade == "legend" or grade == "l" then
		return "legendary"
	end

	if grade == "prism" or grade == "p" then
		return "prism"
	end

	return "normal"
end

-- M.getImprintDefFromUnit: 转发到 imprint 模块
local function getImprintDefFromUnit(unit)
	if not imprint or not imprint.getImprintFromUnit then
		return nil
	end

	return imprint.getImprintFromUnit(unit)
end

M.getImprintDefFromUnit = getImprintDefFromUnit

-- 单位是否已拥有某个印记 (按 id 比较)
local function unitHasImprint(unit, imp)
	if not unit or not imp or not unit.imprints then
		return false
	end

	for _, owned in pairs(unit.imprints) do
		if owned and owned.id == imp.id then
			return true
		end
	end

	return false
end

local starsGradeCount

-- 按星级/阶位给出稀有度颜色: 2 绿, 3 蓝, 4 橙, >=5 返回 "prism" 标记
local function rankColor(rank)
	local lv = tonumber(rank or 1) or 1

	if lv == 2 then
		return {
			0.6,
			1,
			0.6,
			1
		}
	end

	if lv == 3 then
		return {
			0.6,
			0.75,
			1,
			1
		}
	end

	if lv == 4 then
		return {
			1,
			0.75,
			0.3,
			1
		}
	end

	if lv >= 5 then
		return "prism"
	end

	return nil
end

local alphaShader

-- 只保留源 alpha 的遮罩着色器 (懒加载, 失败缓存 false)
local function getAlphaShader()
	if alphaShader ~= nil then
		return alphaShader or nil
	end

	local ok, shader = pcall(love.graphics.newShader, [[
    vec4 effect(vec4 color, Image texture, vec2 texture_coords, vec2 screen_coords){
      vec4 t = Texel(texture, texture_coords);
      return vec4(color.rgb, t.a * color.a);
    }
  ]])
	alphaShader = ok and shader and shader or false

	return alphaShader or nil
end

local foilShader

-- 图标箔面 (全息) 着色器 (懒加载)
local function getFoilShader()
	if foilShader then
		return foilShader
	end

	foilShader = love.graphics.newShader([[
    extern number u_time;     // seconds
    extern number u_alpha;    // overlay opacity (0..1), masked by sprite alpha
    extern vec2   u_dir;      // normalized drift direction in UV space
    extern number u_cycle;    // seconds per full color cycle (3..5)
    extern number u_scale;    // spatial scale of pattern
    extern number u_grainScale; // grain density (screen-space)
    extern number u_grainAmp; // grain strength (0..1)
    extern number u_filmFreq; // thin-film interference frequency
    extern number u_filmAmp;  // thin-film amplitude
    extern number u_specular; // metallic/specular band strength
    extern number u_fresnelPow; // fresnel shaping power (>=1)
    extern vec4   u_frameUV;  // {minU, minV, sizeU, sizeV}; for full images use {0,0,1,1}
    extern number u_colorGain; // overall color gain (1.0 = neutral)
    extern number u_saturation; // color saturation multiplier (1.0 = neutral)
    extern number u_mixBP;    // mix factor between wide and blue-purple palette (0..1)

    vec3 palette(float x, vec3 a, vec3 b, vec3 c, vec3 d){
      return a + b * cos(6.28318 * (c * x + d));
    }
    float hash(vec2 p){
      return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
    }
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      vec4 base = Texel(tex, tc) * color; // includes source alpha
      if (base.a <= 0.001) return vec4(0.0);
      float alpha = clamp(u_alpha, 0.0, 1.0) * base.a;
      if (alpha <= 0.0) return vec4(0.0);

      vec2 dir = u_dir;
      if (length(dir) < 0.001) dir = vec2(0.94, 0.34);
      else dir = normalize(dir);
      vec2 ortho = vec2(-dir.y, dir.x);
      vec2 tcL = tc;
      if (u_frameUV.z > 0.0 && u_frameUV.w > 0.0){
        tcL = (tc - u_frameUV.xy) / u_frameUV.zw;
        tcL = clamp(tcL, 0.0, 1.0);
      }
      float u = dot(tcL, dir) * u_scale + (u_time / max(u_cycle, 0.001));
      float v = dot(tcL, ortho) * u_scale;
      float grainLine = abs(sin(dot(tcL, ortho) * u_grainScale));
      float grainNoise = hash(tcL * 97.0 + vec2(13.3,7.7));
      float grain = mix(grainLine, grainNoise, 0.25);
      float film = u_filmAmp * (0.5 + 0.5 * sin(6.28318 * (u * u_filmFreq + grainNoise * 0.15)));
      float x = u + film;
      vec3 colBP = palette(x,
        vec3(0.55, 0.50, 0.58),
        vec3(0.25, 0.20, 0.28),
        vec3(1.00, 1.00, 1.00),
        vec3(0.10, 0.43, 0.78)
      );
      vec3 colWide = palette(u, vec3(0.52), vec3(0.12), vec3(1.0), vec3(0.00, 0.33, 0.66));
      vec3 foil = mix(colWide, colBP, clamp(u_mixBP, 0.0, 1.0));
      float band = 0.5 + 0.5 * sin(6.28318 * (u * 0.05 + v * 0.03));
      float fres = pow(0.5 + 0.5 * sin(6.28318 * v * 0.10), max(1.0, u_fresnelPow));
      float spec = u_specular * band * (0.2 + 0.8 * fres) * 0.15;
      float grainMul = 1.0 + u_grainAmp * (grain * 0.15 - 0.03);
      vec3 outRGB = foil * grainMul + spec;
      // Apply saturation boost and color gain (icon-sized legibility)
      float Y = dot(outRGB, vec3(0.2126, 0.7152, 0.0722));
      outRGB = mix(vec3(Y), outRGB, max(0.0, u_saturation));
      outRGB *= max(0.0, u_colorGain);
      return vec4(outRGB, alpha);
    }
  ]])

	return foilShader
end

local foilTextShader

-- 文字版箔面着色器: 输入当作 alpha 遮罩处理 (懒加载)
local function getFoilTextShader()
	if foilTextShader then
		return foilTextShader
	end

	foilTextShader = love.graphics.newShader([[
    extern number u_time;     // seconds
    extern number u_alpha;    // overlay opacity (0..1), masked by sprite alpha
    extern vec2   u_dir;      // normalized drift direction in UV space
    extern number u_cycle;    // seconds per full color cycle (3..5)
    extern number u_scale;    // spatial scale of pattern
    extern number u_grainScale; // grain density (screen-space)
    extern number u_grainAmp; // grain strength (0..1)
    extern number u_filmFreq; // thin-film interference frequency
    extern number u_filmAmp;  // thin-film amplitude
    extern number u_specular; // metallic/specular band strength
    extern number u_fresnelPow; // fresnel shaping power (>=1)
    extern vec4   u_frameUV;  // {minU, minV, sizeU, sizeV}; for full images use {0,0,1,1}
    extern number u_colorGain; // overall color gain (1.0 = neutral)
    extern number u_saturation; // color saturation multiplier (1.0 = neutral)
    extern number u_mixBP;    // mix factor between wide and blue-purple palette (0..1)

    vec3 palette(float x, vec3 a, vec3 b, vec3 c, vec3 d){
      return a + b * cos(6.28318 * (c * x + d));
    }
    float hash(vec2 p){
      return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
    }
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
      // IMPORTANT: treat input as an ALPHA MASK (text canvas). Only alpha matters.
      float maskA = Texel(tex, tc).a;
      if (maskA <= 0.001) return vec4(0.0);
      float alpha = clamp(u_alpha, 0.0, 1.0) * maskA;
      if (alpha <= 0.0) return vec4(0.0);

      vec2 dir = u_dir;
      if (length(dir) < 0.001) dir = vec2(0.94, 0.34);
      else dir = normalize(dir);
      vec2 ortho = vec2(-dir.y, dir.x);
      vec2 tcL = tc;
      if (u_frameUV.z > 0.0 && u_frameUV.w > 0.0){
        tcL = (tc - u_frameUV.xy) / u_frameUV.zw;
        tcL = clamp(tcL, 0.0, 1.0);
      }
      float u = dot(tcL, dir) * u_scale + (u_time / max(u_cycle, 0.001));
      float v = dot(tcL, ortho) * u_scale;
      float grainLine = abs(sin(dot(tcL, ortho) * u_grainScale));
      float grainNoise = hash(tcL * 97.0 + vec2(13.3,7.7));
      float grain = mix(grainLine, grainNoise, 0.25);
      float film = u_filmAmp * (0.5 + 0.5 * sin(6.28318 * (u * u_filmFreq + grainNoise * 0.15)));
      float x = u + film;
      vec3 colBP = palette(x,
        vec3(0.55, 0.50, 0.58),
        vec3(0.25, 0.20, 0.28),
        vec3(1.00, 1.00, 1.00),
        vec3(0.10, 0.43, 0.78)
      );
      vec3 colWide = palette(u, vec3(0.52), vec3(0.12), vec3(1.0), vec3(0.00, 0.33, 0.66));
      vec3 foil = mix(colWide, colBP, clamp(u_mixBP, 0.0, 1.0));
      float band = 0.5 + 0.5 * sin(6.28318 * (u * 0.05 + v * 0.03));
      float fres = pow(0.5 + 0.5 * sin(6.28318 * v * 0.10), max(1.0, u_fresnelPow));
      float spec = u_specular * band * (0.2 + 0.8 * fres) * 0.15;
      float grainMul = 1.0 + u_grainAmp * (grain * 0.15 - 0.03);
      vec3 outRGB = foil * grainMul + spec;
      float Y = dot(outRGB, vec3(0.2126, 0.7152, 0.0722));
      outRGB = mix(vec3(Y), outRGB, max(0.0, u_saturation));
      outRGB *= max(0.0, u_colorGain);
      // Premultiply to guarantee no color outside the mask.
      return vec4(outRGB * alpha, alpha);
    }
  ]])

	return foilTextShader
end

-- 像素对齐用取整
local function pfloor(v)
	return math.floor(v or 0)
end

local ROMAN = {
	"I",
	"II",
	"III",
	"IV",
	"V"
}

local function romanNumeral(n)
	return ROMAN[tonumber(n) or 1] or tostring(n)
end

local function textWidth(font, text, scale)
	if not font then
		return 0
	end

	return font:getWidth(text or "") * (scale or 1)
end

-- 文本里可被特殊着色的标签 (恶作剧/助威, 四种语言)
local TAGS = {
	{
		text = "[장난]",
		color = {
			1,
			0.45,
			0.24,
			1
		}
	},
	{
		text = "[PRANK]",
		color = {
			1,
			0.45,
			0.24,
			1
		}
	},
	{
		text = "[いたずら]",
		color = {
			1,
			0.45,
			0.24,
			1
		}
	},
	{
		text = "[恶作剧]",
		color = {
			1,
			0.45,
			0.24,
			1
		}
	},
	{
		text = "[응원]",
		color = {
			0.35,
			1,
			0.58,
			1
		}
	},
	{
		text = "[CHEER]",
		color = {
			0.35,
			1,
			0.58,
			1
		}
	},
	{
		text = "[応援]",
		color = {
			0.35,
			1,
			0.58,
			1
		}
	},
	{
		text = "[助威]",
		color = {
			0.35,
			1,
			0.58,
			1
		}
	}
}

-- 逐段绘制文本: 命中的标签用标签色, 其余用默认色; drawFn(text,color,x,y),
-- measureFn(text) 返回宽度。返回绘制结束后的 x。
local function drawTaggedText(text, x, color, y, measureFn, drawFn)
	text = tostring(text or "")

	local pos = 1

	while pos <= #text do
		local bestStart, bestEnd, bestColor = nil, nil, nil

		for _, tag in ipairs(TAGS) do
			local s, e = text:find(tag.text, pos, true)

			if s and (not bestStart or s < bestStart) then
				bestStart = s
				bestEnd = e
				bestColor = tag.color
			end
		end

		if not bestStart then
			local seg = text:sub(pos)

			if seg ~= "" then
				drawFn(seg, color, x, y)

				x = x + measureFn(seg)
			end

			break
		end

		if pos < bestStart then
			local seg = text:sub(pos, bestStart - 1)

			drawFn(seg, color, x, y)

			x = x + measureFn(seg)
		end

		local seg = text:sub(bestStart, bestEnd)

		drawFn(seg, bestColor, x, y)

		x = x + measureFn(seg)
		pos = bestEnd + 1
	end

	return x
end

local function fontHeight(font, scale)
	if not font then
		return 0
	end

	return font:getHeight() * (scale or 1)
end

-- 标题文字的遮罩画布 (按尺寸/文本/字体/缩放缓存, 变更时重绘)
local function titleMaskCanvas(self, font, text, scale)
	if not self or not font or not love or not love.graphics or not love.graphics.newCanvas then
		return nil
	end

	text = tostring(text or "")

	if text == "" then
		return nil
	end

	scale = scale or 1

	local w = math.max(1, math.floor(font:getWidth(text) * scale + 0.5))
	local h = math.max(1, math.floor(font:getHeight() * scale + 0.5))

	if not self._titleMaskCache then
		self._titleMaskCache = {}
	end

	local cache = self._titleMaskCache
	local canvas = self._titleMaskCanvas
	local dirty = not canvas or cache.w ~= w or cache.h ~= h or cache.text ~= text or cache.scale ~= scale or cache.font ~= font

	if dirty then
		if not canvas or cache.w ~= w or cache.h ~= h then
			if canvas then
				canvas:release()
			end

			canvas = love.graphics.newCanvas(w, h)
			self._titleMaskCanvas = canvas
		end

		cache.font = font
		cache.scale = scale
		cache.text = text
		cache.h = h
		cache.w = w

		love.graphics.push("all")
		love.graphics.setCanvas(canvas)
		love.graphics.clear(0, 0, 0, 0)
		love.graphics.setFont(font)
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.print(text, 0, 0, 0, scale, scale)
		love.graphics.pop()
	end

	return canvas
end

-- "#RRGGBB" -> r, g, b, 1 (各 0..1)
local function hexToRgb(hex)
	hex = hex:gsub("#", "")

	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, 1
end

local hintColor = (function ()
	local r, g, b = hexToRgb("#EDE6F3")

	return {
		r,
		g,
		b,
		1
	}
end)()

-- 各品阶对属性的倍率
local gradeStatMul = {
	normal = {
		aspd = 1,
		atk = 1,
		hp = 1
	},
	advanced = {
		aspd = 1.08,
		atk = 1.5,
		hp = 1.5
	},
	rare = {
		aspd = 1.15,
		atk = 2,
		hp = 2
	},
	legendary = {
		aspd = 1.3,
		atk = 3,
		hp = 3
	},
	prism = {
		aspd = 1.3,
		atk = 4,
		hp = 4
	}
}

local function clamp01(v)
	if v < 0 then
		return 0
	end

	if v > 1 then
		return 1
	end

	return v
end

-- 颜色插值 (alpha 取 a 的)
local function lerpColor(a, b, t)
	t = clamp01(t or 0)

	return {
		clamp01((a[1] or 1) * (1 - t) + (b[1] or 1) * t),
		clamp01((a[2] or 1) * (1 - t) + (b[2] or 1) * t),
		clamp01((a[3] or 1) * (1 - t) + (b[3] or 1) * t),
		a[4] ~= nil and a[4] or 1
	}
end

-- 精灵 alpha 包围盒缓存 (弱键, 按 ImageData 索引)
local boundsCache = setmetatable({}, {
	__mode = "k"
})

local function getImageData(image)
	if not image or not image.getData then
		return nil
	end

	local ok, data = pcall(image.getData, image)

	if ok then
		return data
	end

	return nil
end

-- 计算 ImageData 在 (x, y, w, h) 区域内 alpha > 0.05 的像素包围盒 (带缓存)。
-- 注: 原版首调用未命中时返回 nil, 但缓存里存的是 false, 之后命中缓存返回 false。
local function alphaBounds(imageData, x, y, w, h)
	if not imageData then
		return nil
	end

	x = math.floor(x or 0)
	y = math.floor(y or 0)
	w = math.floor(w or 0)
	h = math.floor(h or 0)

	if w <= 0 or h <= 0 then
		return nil
	end

	if not boundsCache[imageData] then
		boundsCache[imageData] = {}
	end

	local perImage = boundsCache[imageData]
	local key = table.concat({
		x,
		y,
		w,
		h
	}, ":")

	if perImage[key] ~= nil then
		return perImage[key]
	end

	local iw, ih = imageData:getDimensions()
	local minX = w
	local minY = h
	local maxX = -1
	local maxY = -1

	for dy = 0, h - 1 do
		for dx = 0, w - 1 do
			local px = x + dx
			local py = y + dy

			if px >= 0 and py >= 0 and px < iw and py < ih then
				local _, _, _, a = imageData:getPixel(px, py)

				if a and a > 0.05 then
					if dx < minX then
						minX = dx
					end

					if dy < minY then
						minY = dy
					end

					if maxX < dx then
						maxX = dx
					end

					if maxY < dy then
						maxY = dy
					end
				end
			end
		end
	end

	local result = nil

	if minX <= maxX and minY <= maxY then
		result = {
			x = minX,
			y = minY,
			w = maxX - minX + 1,
			h = maxY - minY + 1
		}
	end

	perImage[key] = result or false

	return result
end

-- 提示框当前锁定/悬停的目标是否就是给定目标 (ref 归一化后比较)
local function isLockedTarget(self, target)
	if not self or not self.locked or not target then
		return false
	end

	local t = target

	if t and t.ref then
		t = t.ref
	end

	local lt = self.lockedTarget or self.target

	if lt and lt.ref then
		lt = lt.ref
	end

	return lt ~= nil and t ~= nil and lt == t
end

-- 单位描边/名字颜色: 按品阶着色; selected/pulse 是原版读取的全局变量 (照原样保留)
local function unitColor(self, unit)
	if not unit then
		return hintColor
	end

	if unit._held and self.battlefield and require("src.game.combat").wooden_watchtower.overlaps(self.battlefield, unit) then
		return {
			0.7,
			0.4,
			1,
			1
		}
	end

	local grade = normalizeGrade(unit.grade)
	local sym = unit.sym or unit.ref and unit.ref.sym

	if sym == "Joker" or sym == "J" then
		grade = "special"
	end

	if unit.jackpot5th == true or grade == "prism" then
		return {
			1,
			1,
			1,
			1,
			prism = true
		}
	end

	if grade == "special" then
		local col = {
			0.9411764705882353,
			0.30980392156862746,
			0.8470588235294118,
			selected and pulse or 1
		}

		if selected then
			col = lerpColor(col, {
				1,
				1,
				1,
				col[4]
			}, 0.2)
		end

		return col
	elseif grade == "advanced" then
		local col = {
			0.45,
			1,
			0.55,
			selected and pulse or 1
		}

		if selected then
			col = lerpColor(col, {
				1,
				1,
				1,
				col[4]
			}, 0.25)
		end

		return col
	elseif grade == "rare" then
		local col = {
			0.35,
			0.75,
			1,
			selected and pulse or 1
		}

		if selected then
			col = lerpColor(col, {
				1,
				1,
				1,
				col[4]
			}, 0.25)
		end

		return col
	elseif grade == "legendary" then
		local col = {
			0.9215686274509803,
			0.5725490196078431,
			0.16862745098039217,
			selected and pulse or 1
		}

		if selected then
			col = lerpColor(col, {
				1,
				1,
				1,
				col[4]
			}, 0.2)
		end

		return col
	end

	if selected then
		return {
			hintColor[1] or 1,
			hintColor[2] or 1,
			hintColor[3] or 1,
			pulse
		}
	end

	return hintColor
end

-- 提示框配色
local COLORS = {
	boxFill = {
		0,
		0,
		0,
		0.8
	},
	boxBorder = (function ()
		local r, g, b = hexToRgb("#333333")

		return {
			r,
			g,
			b,
			1
		}
	end)(),
	label = (function ()
		local r, g, b = hexToRgb("#999999")

		return {
			r,
			g,
			b,
			1
		}
	end)(),
	value = {
		1,
		1,
		1,
		1
	},
	gaugeBg = (function ()
		local r, g, b = hexToRgb("#2A2A2A")

		return {
			r,
			g,
			b,
			1
		}
	end)(),
	gaugeFill = (function ()
		local r, g, b = hexToRgb("#4FC3F7")

		return {
			r,
			g,
			b,
			1
		}
	end)(),
	hint = hintColor
}

local PAD = 3
local TITLE_GAP = 8
local LINE_GAP = 4
local BOTTOM_PAD = 24
local FADE_IN_TIME = 0.12
local FADE_OUT_TIME = 0.25

local function isMac()
	if jit and jit.os == "OSX" then
		return true
	end

	return love and love.system and love.system.getOS and love.system.getOS() == "OS X" or false
end

local HOVER_DELAY = 0.15
local CROSS_TIME = 0.08
local ICON_FADE_TIME = 0.15

-- 无技能单位的"伪技能"说明 (按兵种符号)
local function pseudoSkillInfo(sym)
	local lang = _G.currentGameLang or "ko"

	if sym == "W" then
		return {
			dur = 0,
			cd = 3,
			name = language.getText("pseudo_skill_crush_name", lang),
			trigger = language.getText("pseudo_skill_on_approach", lang),
			effect = language.getText("pseudo_skill_crush_effect", lang)
		}
	elseif sym == "A" then
		return {
			dur = 0,
			cd = 2.5,
			name = language.getText("pseudo_skill_snipe_name", lang),
			trigger = language.getText("pseudo_skill_ranged_shot", lang),
			effect = language.getText("pseudo_skill_snipe_effect", lang)
		}
	elseif sym == "S" then
		return {
			dur = 0,
			cd = 0.8,
			name = language.getText("pseudo_skill_charge_name", lang),
			trigger = language.getText("pseudo_skill_on_approach", lang),
			effect = language.getText("pseudo_skill_charge_effect", lang)
		}
	else
		return {
			dur = 0,
			cd = 0,
			effect = "-",
			trigger = "-",
			name = language.getText("pseudo_skill_basic_name", lang)
		}
	end
end

-- 少数 (符号, 1阶, 品阶) 组合有专属兵种名; 其余情况返回 nil 走 classNameBy。
-- 注: 原版此处引用全局 classNameBy (在本文件后段才赋给 _G), 照原样保留。
local function specialClassName(sym, rank, grade)
	local g = normalizeGrade(grade)
	local r = tonumber(rank or 1) or 1

	if sym == "W" and r == 1 and g == "prism" then
		return "슬레이어"
	end

	if sym == "W" and r == 1 and g == "legendary" then
		return "해골 투사"
	end

	if sym == "W" and r == 1 and g == "rare" then
		return "투사"
	end

	if sym == "W" and r == 1 and g == "advanced" then
		return "철퇴병"
	end

	if sym == "A" and r == 1 and g == "prism" then
		return "명궁"
	end

	if sym == "A" and r == 1 and g == "legendary" then
		return "해골궁수"
	end

	if sym == "S" and r == 1 and g == "prism" then
		return "랜서"
	end

	if sym == "S" and r == 1 and g == "legendary" then
		return "백골 창병"
	end

	if sym == "M" and r == 1 and g == "legendary" then
		return "해골술사"
	end

	if sym == "M" and r == 1 and g == "prism" then
		return "금단술사"
	end

	if sym == "H" and r == 1 and g == "prism" then
		return "환수기병"
	end

	if sym == "H" and r == 1 and g == "legendary" then
		return "사령기병"
	end

	if sym == "D" and r == 1 and g == "prism" then
		return "천사"
	end

	if sym == "D" and r == 1 and g == "legendary" then
		return "셰이드"
	end

	if sym == "H" and r == 1 and g == "advanced" then
		return "철기병"
	end

	return classNameBy(sym, rank, grade)
end

-- 由战场单位构建提示信息 (友军/召唤物等)
local function buildUnitInfo(unit, battlefield, ui)
	if not unit then
		return nil
	end

	local icon = "⚔"

	if unit.role == "archer" then
		icon = "🏹"
	elseif unit.role == "spear" then
		icon = "🔱"
	end

	local sym = unit.sym or unit.role == "archer" and "A" or unit.role == "spear" and "S" or "W"
	local className = specialClassName(sym, unit.rank or unit.star or 1, unit.grade)

	if unit.isShadowMinion then
		className = language.getEnemyName(unit.kind, unit.displayName, _G.currentGameLang or "ko")
	elseif unit.isColossus then
		className = "거신"
	elseif unit.subclassName then
		className = unit.subclassName
	end

	local lang = _G.currentGameLang or "ko"
	local displayName = unit.subclassName and not unit.isShadowMinion and language.translateUnitName(tostring(unit.subclassName), lang) or unit.isShadowMinion and language.translateUnitName(language.normalizeUnitName(className), lang) or unit.name and language.translateUnitName(tostring(unit.name), lang) or language.translateUnitName(language.normalizeUnitName(className), lang)
	local aspd = unit.atkPeriod and unit.atkPeriod > 0 and 1 / unit.atkPeriod or unit.atkTicks and unit.atkTicks > 0 and 60 / unit.atkTicks or 0

	if unit._aspdBuff and unit._aspdBuff > 0 then
		aspd = aspd * (1 + unit._aspdBuff)
	end

	if unit._randomOptionKillHasteASPD and unit._randomOptionKillHasteASPD > 0 then
		aspd = aspd * (1 + unit._randomOptionKillHasteASPD)
	end

	if (unit._victorySignalASPD or 0) > 0 then
		aspd = aspd * (1 + unit._victorySignalASPD)
	end

	if unit._relentlessASPD and unit._relentlessASPD > 0 then
		aspd = aspd * (1 + unit._relentlessASPD)
	end

	local slowMul = require("src.game.combat").slow_effects.attackMultiplier(unit)
	aspd = aspd * slowMul

	local pseudo = pseudoSkillInfo(unit.sym or "W")
	local info = {
		name = (unit.isGuardianGolem or unit.isColossus or unit.isShadowMinion or sym == "Joker" or sym == "J") and displayName or displayName .. "(" .. icon .. ")",
		class = displayName,
		sym = sym,
		star = unit.star or 1,
		rank = unit.rank or unit.star or 1,
		hp = unit.hp or unit.maxhp or 0,
		hpMax = unit.maxhp or unit.hp or 0,
		atk = unit.dmg or 0,
		aspd = aspd,
		isShadowMinion = unit.isShadowMinion,
		isGuardianGolem = unit.isGuardianGolem,
		isColossus = unit.isColossus,
		aspdBuffActive = (unit._aspdBuff and unit._aspdBuff > 0 or unit._randomOptionKillHasteASPD and unit._randomOptionKillHasteASPD > 0 or unit._victorySignalASPD and unit._victorySignalASPD > 0 or unit._relentlessASPD and unit._relentlessASPD > 0) and true or false,
		aspdDebuffActive = slowMul < 1,
		distance = unit.distance or unit.range or 0,
		pseudoSkills = {
			pseudo
		},
		absorbLV = unit.absorbLV or 1
	}
	local rosterUnit = battlefield and battlefield.rosterUnits and unit.rosterIndex and battlefield.rosterUnits[unit.rosterIndex]
	local statsAtk = rosterUnit and rosterUnit.stats and tonumber(rosterUnit.stats.atk)

	if statsAtk ~= nil then
		local atkMul = tonumber(rosterUnit._randomOptionAtkMul) or 1
		info.baseAtk = statsAtk / (atkMul > 0 and atkMul or 1)
	end

	info.atkBuffActive = battlefield and battlefield.mode == "battle" and statsAtk ~= nil and math.floor(statsAtk + 0.5) < math.floor((info.atk or 0) + 0.5) or false

	require("src.game.combat").anchored_stance.applyStatPreview(info, unit)
	require("src.game.combat").tense_string.applyStatPreview(info, unit, battlefield, ui)
	require("src.game.combat").pursuit_wedge.applyStatPreview(info, unit, battlefield)
	require("src.game.combat").rapid_fire_manual.applyStatPreview(info, unit, battlefield)
	require("src.game.combat").faction.applyStatPreview(info, unit, battlefield)

	if unit.isGuardianGolem or unit.isColossus then
		info.absorbLV = nil
		info.pseudoSkills = {}
	end

	info.shadowBaseStats = unit.shadowBaseStats
	info.grade = unit.grade
	info.jackpot5th = unit.jackpot5th == true

	if slowMul >= 1 and not info.tenseStringActive and not info.pursuitWedgeActive and not info.auraOfDeathActive and unit.power then
		info.power = unit.power
	else
		info.power = power.power(info.hpMax or info.hp or 0, info.atk or 0, info.aspd or 0) or 0
	end

	return info
end

-- 由敌人单位构建提示信息
local function buildEnemyInfo(unit)
	if not unit then
		return nil
	end

	local aspd = unit.atkPeriod and unit.atkPeriod > 0 and 1 / unit.atkPeriod or unit.atkTicks and unit.atkTicks > 0 and 60 / unit.atkTicks or 0
	aspd = aspd * require("src.game.combat").slow_effects.attackMultiplier(unit)

	local preset = unit.kind and (rawget(_G, "enemyPresets") or {})[unit.kind] or nil
	local name = language.getEnemyName(unit.kind, unit.displayName or preset and preset.nameKo or unit.kind, _G.currentGameLang or "ko")
	local info = {
		isEnemy = true,
		name = name,
		class = name,
		sym = "ENEMY_" .. (unit.kind or "Goblin"),
		hp = unit.hp or unit.maxhp or 0,
		hpMax = unit.maxhp or unit.hp or 0,
		atk = unit.dmg or 0,
		aspd = aspd,
		distance = unit.distance or 40,
		rank = unit.rank or 1,
		grade = unit.grade or "normal",
		isShadowMinion = unit.isShadowMinion,
		noBasicAttack = unit.noBasicAttack == true
	}
	local pw = nil

	if power and power.combatPower then
		pw = select(1, power.combatPower(unit, {
			hp = info.hpMax or info.hp or 0,
			atk = info.atk or 0,
			aspd = aspd
		}))
	else
		pw = power.power(info.hpMax or info.hp or 0, info.atk or 0, aspd)
	end

	info.power = type(pw) == "table" and (pw[1] or 0) or pw or 0

	return info
end

-- M.getDisplayPower: 敌人直接用其 power, 否则按属性现算
local function getDisplayPower(info, hp, atk, aspd)
	if info and info.isEnemy == true and tonumber(info.power) ~= nil then
		return tonumber(info.power)
	end

	local p = power and power.power and power.power(hp or 0, atk or 0, aspd or 0) or 0

	return type(p) == "table" and (p[1] or 0) or p or 0
end

M.getDisplayPower = getDisplayPower

-- 把基础训练 (道具) 加成应用到提示信息上
local function applyBasicTraining(info, battlefield, uiOverride, targetUnit)
	if not info then
		return
	end

	local ui = uiOverride or battlefield and battlefield.ui or rawget(_G, "ui")
	local purchased = ui and ui._itemPurchased
	local target = targetUnit or info

	for _, bonus in ipairs(require("src.game.item").getBasicTrainingBonuses(target, purchased)) do
		local hpMul = bonus.hp
		local atkMul = bonus.atk
		local aspdMul = bonus.aspd

		if hpMul > 0 then
			local base = math.max(1, tonumber(info.hpMax or info.hp or 1) or 1)
			info.hpMax = base + math.max(1, math.floor(base * hpMul + 0.5))
			info.hp = info.hpMax
			info.trainingHpBuffActive = true
		end

		if atkMul > 0 then
			info.atk = math.max(0, (tonumber(info.atk) or 0) * (1 + atkMul))
			info.trainingAtkBuffActive = true
		end

		if aspdMul > 0 then
			info.aspd = math.max(0.05, (tonumber(info.aspd) or 0.05) * (1 + aspdMul))
			info.trainingAspdBuffActive = true
		end
	end
end

local buildRosterInfo

-- 按兵种符号给出的默认提示信息 (无 stats 的名册单位用)
local function buildDefaultInfo(sym)
	local icon = "⚔"
	local atk = 9
	local hp = 70
	local aspd = 1.5
	local dist = 50

	if sym == "A" then
		icon = "🏹"
		atk = 8
		hp = 40
		aspd = 1.3
		dist = 150
	elseif sym == "S" then
		icon = "🔱"
		atk = 12
		hp = 65
		aspd = 1.25
		dist = 55
	elseif sym == "M" then
		icon = "✨"
		atk = 17
		hp = 55
		aspd = 1.135
		dist = 140
	elseif sym == "H" then
		icon = "🐎"
		atk = 17
		hp = 90
		aspd = 1.135
		dist = 55
	elseif sym == "D" then
		icon = "🗡"
		atk = 23
		hp = 120
		aspd = 1.2
		dist = 60
	elseif sym == "Joker" or sym == "J" then
		atk = 32
		hp = 90
		aspd = 1
		dist = 140
	elseif type(sym) == "string" and sym:find("ENEMY_") then
		icon = "🌘"
		atk = 10
		hp = 50
		aspd = 1
		dist = 40
	end

	local name = classNameBy(sym, 1)
	local info = {
		absorbLV = 1,
		star = 1,
		rank = 1,
		name = (sym == "Joker" or sym == "J") and name or name .. "(" .. icon .. ")",
		class = name,
		sym = sym,
		hp = hp,
		hpMax = hp,
		atk = atk,
		aspd = aspd,
		distance = dist,
		pseudoSkills = {
			pseudoSkillInfo(sym)
		},
		jackpot5th = false
	}
	info.power = power.power(info.hpMax or info.hp or 0, info.atk or 0, aspd) or 0

	return info
end

-- 由名册单位构建提示信息 (会按随机词条倍率反推基础属性再正推展示属性)
buildRosterInfo = function (unit, battlefield, ui)
	if not unit then
		return nil
	end

	if unit.isGuardianGolem then
		return buildUnitInfo(unit, battlefield, ui)
	end

	local icon = unit.sym == "A" and "🏹" or unit.sym == "S" and "🔱" or unit.sym == "M" and "✨" or unit.sym == "H" and "🐎" or unit.sym == "D" and "🗡" or "⚔"
	local className = specialClassName(unit.sym, unit.rank or unit.star or 1, unit.grade)

	if unit.isShadowMinion then
		className = language.getEnemyName(unit.kind, unit.displayName, _G.currentGameLang or "ko")
	elseif unit.subclassName then
		className = unit.subclassName
	end

	local lang = _G.currentGameLang or "ko"
	local displayName = unit.subclassName and not unit.isShadowMinion and language.translateUnitName(tostring(unit.subclassName), lang) or language.translateUnitName(language.normalizeUnitName(className), lang)
	local baseHp = 0
	local baseAtk = 0
	local baseAspd = 0
	local baseDist = 0

	if unit.stats then
		baseHp = unit.stats.hp or 0
		baseAtk = unit.stats.atk or 0
		baseAspd = unit.stats.aspd or 0
		baseDist = unit.stats.distance or 0
	else
		local def = buildDefaultInfo(unit.sym)
		baseHp = def.hp or 0
		baseAtk = def.atk or 0
		baseAspd = def.aspd or 0
		baseDist = def.distance or 0
	end

	local info = {
		name = (unit.isShadowMinion or unit.sym == "Joker" or unit.sym == "J") and displayName or displayName .. "(" .. icon .. ")",
		class = displayName,
		sym = unit.sym,
		star = unit.star or 1,
		rank = unit.rank or unit.star or 1,
		isShadowMinion = unit.isShadowMinion,
		hp = baseHp,
		hpMax = baseHp,
		atk = baseAtk,
		baseAtk = baseAtk,
		aspd = baseAspd,
		distance = baseDist,
		absorbLV = unit.absorbLV or 1,
		shadowBaseStats = unit.shadowBaseStats,
		grade = unit.grade,
		jackpot5th = unit.jackpot5th == true
	}

	if battlefield and battlefield.computeRandomOptionAtkMul and battlefield.computeRandomOptionHpMul and battlefield.computeRandomOptionAspdMul and battlefield.computeRandomOptionRangeMul and unit and unit.stats then
		local jungsu = battlefield.ui and battlefield.ui.jungsuBalance or 0
		local uniqueFamily = true

		if battlefield.rosterUnits then
			for _, other in ipairs(battlefield.rosterUnits) do
				if other and other ~= unit and other.sym == unit.sym then
					uniqueFamily = false

					break
				end
			end
		end

		local ctx1 = {
			randomOptions = unit.randomOptions,
			sym = unit.sym,
			firstHitUsed = unit.firstHitUsed
		}
		local atkMul1 = tonumber(battlefield.computeRandomOptionAtkMul(ctx1, {
			currentHp = 1,
			enemyCount = 0,
			isBattleMode = false,
			isBossWave = false,
			isJudgementWave = false,
			deadAllyCount = 0,
			maxHp = 1,
			uniqueFamily = uniqueFamily
		})) or 1
		local hpMul1 = tonumber(battlefield.computeRandomOptionHpMul(ctx1)) or 1
		local aspdMul1 = tonumber(battlefield.computeRandomOptionAspdMul(ctx1, jungsu)) or 1
		local rangeMul1 = tonumber(battlefield.computeRandomOptionRangeMul(ctx1, unit.sym)) or 1

		if atkMul1 <= 0 then
			atkMul1 = 1
		end

		if hpMul1 <= 0 then
			hpMul1 = 1
		end

		if aspdMul1 <= 0 then
			aspdMul1 = 1
		end

		if rangeMul1 <= 0 then
			rangeMul1 = 1
		end

		local pureAtk = (tonumber(unit.stats.atk) or 0) / atkMul1
		local pureHp = (tonumber(unit.stats.hp) or 0) / hpMul1
		local pureAspd = (tonumber(unit.stats.aspd) or 0.05) / aspdMul1
		local pureDist = (tonumber(unit.stats.distance) or 0) / rangeMul1
		local ctx2 = {
			randomOptions = unit.randomOptions,
			sym = unit.sym,
			firstHitUsed = battlefield.mode ~= "battle" or unit.firstHitUsed
		}
		local atkMul2 = tonumber(battlefield.computeRandomOptionAtkMul(ctx2, {
			enemyCount = 2,
			isBattleMode = true,
			isBossWave = false,
			isJudgementWave = false,
			deadAllyCount = 0,
			currentHp = pureHp,
			maxHp = pureHp,
			uniqueFamily = uniqueFamily
		})) or 1
		local hpMul2 = tonumber(battlefield.computeRandomOptionHpMul(ctx2)) or 1
		local aspdMul2 = tonumber(battlefield.computeRandomOptionAspdMul(ctx2, jungsu)) or 1
		local rangeMul2 = tonumber(battlefield.computeRandomOptionRangeMul(ctx2, unit.sym)) or 1

		if atkMul2 <= 0 then
			atkMul2 = 1
		end

		if hpMul2 <= 0 then
			hpMul2 = 1
		end

		if aspdMul2 <= 0 then
			aspdMul2 = 1
		end

		if rangeMul2 <= 0 then
			rangeMul2 = 1
		end

		info.atk = math.max(0, pureAtk * atkMul2)
		info.baseAtk = pureAtk
		info.hpMax = math.max(0, math.floor(pureHp * hpMul2 + 0.5))
		info.hp = info.hpMax
		info.aspd = math.max(0, pureAspd * aspdMul2)
		info.distance = math.max(0, pureDist * rangeMul2)
	end

	local function applyAll()
		applyBasicTraining(info, battlefield, ui, unit)
		require("src.game.combat").tense_string.applyStatPreview(info, unit, battlefield, ui)
		require("src.game.combat").wooden_watchtower.applyStatPreview(info, unit, battlefield)
		require("src.game.combat").wasteland_camel.applyStatPreview(info, unit, battlefield)
		require("src.game.combat").anchored_stance.applyStatPreview(info, unit)
		require("src.game.combat").burning_heart.applyStatPreview(info, unit, battlefield, ui)
	end

	if not battlefield or battlefield.mode == "battle" then
		applyAll()
	else
		local gear, gearBonus = require("src.game.combat").faction.gearOf(battlefield)

		require("src.game.item").withGearBonus(gear, gearBonus, applyAll)
	end

	local pw = power.power(info.hpMax or info.hp or 0, info.atk or 0, info.aspd or baseAspd)
	info.power = type(pw) == "table" and (pw[1] or 0) or pw or 0

	return info
end

-- 按字体宽度截断文本并加省略号 (优先按 UTF-8 字符二分)
local function truncateToWidth(font, text, maxWidth, scale)
	scale = scale or 1

	if textWidth(font, text, scale) <= maxWidth then
		return text
	end

	local ellipsisW = textWidth(font, "...", scale)
	local utf8mod = rawget(_G, "utf8")

	if not utf8mod then
		local ok, mod = pcall(require, "utf8")

		if ok then
			utf8mod = mod
		end
	end

	if not utf8mod or not utf8mod.len or not utf8mod.offset then
		local lo = 0
		local hi = #text

		while lo < hi do
			local mid = math.floor((lo + hi + 1) / 2)

			if maxWidth >= textWidth(font, text:sub(1, mid), scale) + ellipsisW then
				lo = mid
			else
				hi = mid - 1
			end
		end

		return text:sub(1, lo) .. "..."
	end

	local charCount = utf8mod.len(text)

	if not charCount then
		return text
	end

	local function utf8Prefix(s, n)
		if n <= 0 then
			return ""
		end

		local off = utf8mod.offset(s, n + 1)

		if off then
			return s:sub(1, off - 1)
		else
			return s
		end
	end

	local lo = 0
	local hi = charCount

	while lo < hi do
		local mid = math.floor((lo + hi + 1) / 2)

		if maxWidth < textWidth(font, utf8Prefix(text, mid), scale) + ellipsisW then
			hi = mid - 1
		else
			lo = mid
		end
	end

	return utf8Prefix(text, lo) .. "..."
end

-- 道具带来的攻击倍率 (原力碎片/森林碎片/战吼/孤誓)
local function itemAtkMul(battlefieldOrSelf, unit)
	local bf = battlefieldOrSelf

	if battlefieldOrSelf and battlefieldOrSelf.battlefield then
		bf = battlefieldOrSelf.battlefield
	end

	if not bf then
		return 1
	end

	local mul = 1
	local globalBuffs = bf.itemBuffs and bf.itemBuffs.global

	if globalBuffs then
		local prime = globalBuffs.primeStrength

		if prime and prime.active and love.timer.getTime() - (prime.t0 or 0) < (prime.dur or 0) then
			mul = mul * (prime.atkMul or 1)
		end

		local forest = globalBuffs.forestFragment

		if forest and forest.active and unit and love.timer.getTime() - (forest.t0 or 0) < (forest.dur or 0) then
			local role = unit.role
			local dist = unit.distance or 0

			if role == "archer" or role == "mage" or dist >= 100 then
				mul = mul * (forest.atkMul or 1.15)
			end
		end
	end

	local allies = 0

	for _, ally in ipairs(bf.allies or {}) do
		if ally and ally.alive and not ally.dying and (tonumber(ally.hp) or 0) > 0 then
			allies = allies + 1
		end
	end

	local purchased = bf.ui and bf.ui._itemPurchased or bf._itemPurchased or battlefieldOrSelf and battlefieldOrSelf._itemPurchased

	if type(purchased) == "table" then
		for _, item in ipairs(purchased) do
			if item and item.key == "BattleCryItem" and allies >= (tonumber(item.requiredAllies) or 5) then
				local bonus = item.atkBonus
				local lvl = math.max(1, math.floor(tonumber(item.level or 1) or 1))
				local add = 0

				if type(bonus) == "table" then
					add = tonumber(bonus[math.min(lvl, #bonus)] or bonus[#bonus]) or 0
				end

				mul = mul * (1 + add)
			elseif item and item.key == "SolitaryOath" and allies <= (tonumber(item.maxAllies) or 3) then
				local bonus = item.atkBonus
				local lvl = math.max(1, math.floor(tonumber(item.level or 1) or 1))
				local add = 0

				if type(bonus) == "table" then
					add = tonumber(bonus[math.min(lvl, #bonus)] or bonus[#bonus]) or 0
				end

				mul = mul * (1 + add)
			end
		end
	end

	return mul
end

-- 砖块护盾是否对该单位生效
local function brickShieldActive(battlefield, unit)
	if not battlefield or not battlefield.brickShield then
		return false
	end

	local shield = battlefield.brickShield

	if not shield.active then
		return false
	end

	if shield.expiresAt and love.timer.getTime() >= shield.expiresAt then
		return false
	end

	if unit and shield.target and unit ~= shield.target then
		return false
	end

	return true
end

local STAT_KEY = {
	PWR = "pwr",
	DIST = "dist",
	ASPD = "aspd",
	ATK = "atk",
	HP = "hp"
}
local STAT_TEXT_KEY = {
	hp = "stat_tooltip_hp",
	pwr = "stat_tooltip_pwr",
	aspd = "stat_tooltip_aspd",
	atk = "stat_tooltip_atk",
	dist = "stat_tooltip_dist"
}

local function statKeyOf(key)
	if not key then
		return nil
	end

	if STAT_KEY[key] then
		return STAT_KEY[key]
	end

	return STAT_KEY[string.upper(tostring(key))]
end

local function getStatIcon(assets, key)
	if not key then
		return nil
	end

	return require("src.data.assets").getTooltipStatIcon(assets, key)
end

-- 一行属性标签占用的宽度 (有图标时按图标算)
local function labelWidth(assets, line, font, scale)
	local icon = getStatIcon(assets, line.labelIcon or statKeyOf(line.label))

	if icon then
		return math.floor(icon:getWidth() * (scale or 1) + 4 + 0.5)
	end

	if line.label then
		return textWidth(font, line.label .. ": ", scale)
	end

	return 0
end

local function statIconColumnWidth(assets, lines, font, scale, wantLabel)
	local colW = 0

	for _, line in ipairs(lines or {}) do
		if line.labelIcon or wantLabel and line.label then
			colW = math.max(colW, labelWidth(assets, line, font, line.scale or scale or 1))
		end
	end

	return math.ceil(colW)
end

-- 绘制一行属性的标签部分 (图标或 "名称: "), 返回结束 x
local function drawStatLabel(self, assets, line, x, y, scale, font, alpha, globalAlpha, color)
	local iconKey = line.labelIcon or statKeyOf(line.label)
	local icon = getStatIcon(assets, iconKey)

	if icon then
		local textH = fontHeight(font, scale)
		local drawY = math.floor((textH - icon:getHeight() * scale) * 0.5 + y + 0.5) + 1

		if type(color) == "table" and color[1] then
			love.graphics.setColor(color[1], color[2], color[3], (color[4] or 1) * (alpha or 1) * (globalAlpha or 1))
		else
			love.graphics.setColor(1, 1, 1, (alpha or 1) * (globalAlpha or 1))
		end

		love.graphics.draw(icon, x, drawY, 0, scale, scale)

		local mx = self and self.mouseX
		local my = self and self.mouseY
		local iconW = icon:getWidth() * scale
		local iconH = icon:getHeight() * scale
		local hoverCfg = STAT_TEXT_KEY[iconKey]

		if hoverCfg and mx and my and (alpha or 1) * (globalAlpha or 1) > 0.05 and mx >= x and mx <= x + iconW and my >= drawY and my <= drawY + iconH then
			self._statIconHover = {
				key = iconKey,
				x = x,
				y = drawY,
				w = iconW,
				h = iconH
			}
		end

		local rows = self and self._statRowsCollect

		if rows and STAT_TEXT_KEY[iconKey] then
			rows[#rows + 1] = {
				key = iconKey,
				x = x,
				y = drawY,
				w = iconW,
				h = iconH,
				rowY = y,
				rowH = textH
			}
		end

		return x + icon:getWidth() * scale + 4
	end

	if not line.label then
		return x
	end

	local labelColor = line.labelColor or COLORS.label

	if labelColor == "prism" then
		local cfg = self.ui and self.ui.tooltipCfg and self.ui.tooltipCfg.iconFoil or self.ui and self.ui.tooltip and self.ui.tooltip.iconFoil or self.ui and self.ui.battle and self.ui.battle.jackpotFoil or self.ui and self.ui.battle and self.ui.battle.jackpotRainbow or {}
		local cycle = cfg.cycleSec or 4
		local t = love.timer.getTime() / cycle * 2 * math.pi
		local r = math.sin(t) * 0.4 + 0.6
		local g = math.sin(t + 2.1) * 0.3 + 0.45
		local b = math.sin(t + 4.2) * 0.2 + 0.8

		love.graphics.setColor(r, g, b, (alpha or 1) * (globalAlpha or 1))
	else
		love.graphics.setColor(labelColor[1], labelColor[2], labelColor[3], (labelColor[4] or 1) * (alpha or 1) * (globalAlpha or 1))
	end

	love.graphics.print(line.label .. ": ", x, y, 0, scale, scale)

	return x + textWidth(font, line.label .. ": ", scale)
end

-- 计算提示框布局: 标题行 + HP/ATK/ASPD/DIST(/PWR) 属性行 (+技能说明行),
-- 返回 { lines, width, height, ... } (starsScale 等三个字段读的是全局变量, 照原样保留)
local function buildLayout(self, info, _unused, assets, targetUnit, _unused2, _unused3, battlefield)
	local font = self.font
	local titleScale = 1
	local statScale = 1
	local lineSpacing = 5
	local titleSpacing = 4
	local titleLeftNudge = 0
	local iconAdvance = 0
	local sym = info and info.sym
	local iconImg = nil

	if assets and assets.iconsSmall and sym and assets.iconsSmall[sym] then
		iconImg = assets.iconsSmall[sym]
	elseif assets and assets.icons and sym and assets.icons[sym] then
		iconImg = assets.icons[sym]
	end

	if iconImg then
		iconAdvance = iconImg:getWidth() + 2
	else
		iconAdvance = 12
	end

	local lines = {}
	local sandbox = battlefield and battlefield.sandboxMode == true
	local buffColor = {
		0.6,
		1,
		0.6,
		1
	}
	local grade = (info and info.grade) or (targetUnit and targetUnit.grade)
	local titleColor = {
		1,
		1,
		1,
		1
	}

	if grade == "special" then
		titleColor = {
			0.9411764705882353,
			0.30980392156862746,
			0.8470588235294118,
			1
		}
	elseif grade == "advanced" then
		titleColor = {
			0.6,
			1,
			0.6,
			1
		}
	elseif grade == "rare" then
		titleColor = {
			0.6,
			0.75,
			1,
			1
		}
	elseif grade == "legendary" then
		titleColor = {
			0.9215686274509803,
			0.5725490196078431,
			0.16862745098039217,
			1
		}
	end

	local isJoker = info.sym == "Joker" or info.sym == "J"
	local titleLine = {
		isTitle = true,
		value = tostring(info.class or ""),
		scale = titleScale,
		icon = isJoker and "Joker" or info.sym,
		titleColor = titleColor,
		iconColor = titleColor,
		nameSweepGrade = (grade == "legendary" or grade == "prism") and grade or nil,
		iconOriginalColor = isJoker
	}

	if (info and info.jackpot5th) or (targetUnit and targetUnit.jackpot5th) then
		titleLine.iconFoil = true
		titleLine.nameSweepGrade = "prism"
	end

	table.insert(lines, titleLine)
	table.insert(lines, {
		padAfter = 1,
		padBefore = 1,
		kind = "thinSep"
	})

	local baseStats = nil

	if info and info.sym then
		baseStats = buildDefaultInfo(info.sym)
	end

	local statMul = gradeStatMul[info.grade or "normal"] or gradeStatMul.normal
	local hpShown = math.floor((info.hp or 0) + 0.5)
	local hpMaxShown = math.floor((info.hpMax or info.hp or 0) + 0.5)
	local atkMul = itemAtkMul(battlefield or self, info)
	local atkShown = math.floor((info.atk or 0) * atkMul + 0.5)
	local hpBase = 0

	if baseStats then
		hpBase = math.floor((baseStats.hp or baseStats.hpMax or 0) * statMul.hp + 0.5) or 0
	end

	local atkBase = 0

	if info.baseAtk ~= nil then
		atkBase = math.floor(info.baseAtk + 0.5) or 0
	elseif baseStats then
		atkBase = math.floor((baseStats.atk or 0) * statMul.atk + 0.5) or 0
	end

	local hpColor = nil

	if brickShieldActive(battlefield or self) then
		hpColor = buffColor
	elseif hpBase < hpShown then
		hpColor = buffColor
	else
		hpColor = COLORS.value
	end

	local atkColor = nil

	if info.atkBuffActive or info.tenseStringActive or (atkMul and atkMul > 1) then
		atkColor = buffColor
	elseif atkBase < atkShown then
		atkColor = buffColor
	else
		atkColor = COLORS.value
	end

	if info.isShadowMinion or info.isColossus then
		if info.shadowBaseStats then
			local shadowHp = math.floor((info.shadowBaseStats.hp or 0) + 0.5)
			local shadowAtk = math.floor((info.shadowBaseStats.atk or 0) + 0.5)

			if shadowHp < hpShown then
				hpColor = buffColor
			else
				hpColor = COLORS.value
			end

			if info.atkBuffActive or shadowAtk < atkShown then
				atkColor = buffColor
			else
				atkColor = COLORS.value
			end
		else
			hpColor = COLORS.value
			atkColor = info.atkBuffActive and buffColor or COLORS.value
		end
	end

	local hpText = tostring(hpShown)

	if battlefield and battlefield.mode == "battle" and hpMaxShown > 0 then
		hpText = string.format("%d/%d", hpShown, hpMaxShown)
	end

	local hpLine = {
		labelIcon = "hp",
		value = hpText,
		scale = statScale,
		valueColor = hpColor
	}
	local atkLine = {
		labelIcon = "atk",
		value = tostring(atkShown),
		scale = statScale,
		valueColor = atkColor
	}
	local aspdCfg = constants and constants.ui and constants.ui.aspd or nil
	local aspdScale = aspdCfg and aspdCfg.displayScale or 10

	if aspdScale <= 0 then
		aspdScale = 10
	end

	local aspdShown = math.floor((info.aspd or 0) * aspdScale + 0.5)
	local aspdBaseShown = math.floor((baseStats and (baseStats.aspd or 0) or 0) * statMul.aspd * aspdScale + 0.5)
	local aspdColor = nil

	if aspdBaseShown < aspdShown then
		aspdColor = buffColor
	else
		aspdColor = COLORS.value
	end

	if info.aspdBuffActive then
		aspdColor = buffColor
	end

	if info.isShadowMinion or info.isColossus then
		if info.shadowBaseStats then
			local shadowAspdShown = math.floor((info.shadowBaseStats.aspd or 0) * aspdScale + 0.5)

			if shadowAspdShown < aspdShown then
				aspdColor = buffColor
			else
				aspdColor = COLORS.value
			end
		else
			aspdColor = COLORS.value
		end
	end

	if info.aspdDebuffActive then
		aspdColor = {
			1,
			0.35,
			0.25,
			1
		}
	end

	local aspdLine = {
		labelIcon = "aspd",
		value = tostring(aspdShown),
		scale = statScale,
		valueColor = aspdColor
	}
	local distShown = math.floor(info.distance or 0)
	local distBase = baseStats and math.floor(baseStats.distance or 0) or 0
	local distColor = nil

	if distShown > distBase and not info.isColossus then
		distColor = buffColor
	else
		distColor = COLORS.value
	end

	local distLine = {
		labelIcon = "dist",
		value = tostring(distShown),
		scale = statScale,
		valueColor = distColor
	}

	table.insert(lines, hpLine)
	table.insert(lines, atkLine)
	table.insert(lines, aspdLine)
	table.insert(lines, distLine)

	if sandbox then
		table.insert(lines, {
			labelIcon = "pwr",
			value = tostring(math.floor((getDisplayPower(info, info.hpMax or info.hp or 0, (info.atk or 0) * atkMul, info.aspd or 0) or 0) + 0.5)),
			scale = statScale
		})
	end

	if info.skillDesc and info.skillDesc ~= "" then
		table.insert(lines, {
			label = language.getText("skill_label", _G.currentGameLang or "ko"),
			value = tostring(info.skillDesc),
			scale = statScale
		})
	end

	local statIconColumnW = statIconColumnWidth(assets, lines, font, statScale, false)
	local contentW = 0
	local scaledPad = math.max(0, math.floor(TITLE_GAP * 0.75 + 0.5) - 1)
	local totalH = scaledPad

	for _, line in ipairs(lines) do
		local lineW = 0
		local lineScale = line.scale or statScale

		if line.kind ~= "thinSep" then
			if line.icon then
				lineW = lineW + iconAdvance
			end

			if line.labelIcon then
				lineW = lineW + statIconColumnW
			elseif line.label then
				lineW = lineW + labelWidth(assets, line, font, lineScale)
			end

			if line.parts then
				lineW = lineW + textWidth(font, line.parts.cur or "", lineScale) + textWidth(font, " → ", lineScale) + textWidth(font, line.parts.nxt or "", lineScale) + textWidth(font, "  ", lineScale) + textWidth(font, line.parts.delta or "", lineScale)
			else
				lineW = lineW + textWidth(font, line.value or "", lineScale)
			end
		end

		if contentW < lineW then
			contentW = lineW
		end

		local lineH = line.isTitle and titleSpacing or lineSpacing

		if line.kind == "thinSep" then
			totalH = totalH + (line.padBefore or 1) + 1 + (line.padAfter or 2) + (line.sepTailSpacing or 1)
		else
			totalH = totalH + fontHeight(font, lineScale) + lineH
		end
	end

	local bottomExtra = 0

	if not info or not (info.isShadowMinion or info.isGuardianGolem or info.isColossus) then
		bottomExtra = 1
		totalH = totalH + 3 + 7 * bottomExtra
	end

	totalH = totalH + scaledPad + 1

	if contentW < 40 then
		contentW = 40
	end

	contentW = contentW + scaledPad * 2

	return {
		lines = lines,
		width = pfloor(contentW),
		height = pfloor(totalH),
		starsScale = starsScale,
		starsGapY = starsGapY,
		starPx = starPx,
		bottomExtra = bottomExtra,
		lineSpacing = lineSpacing,
		scaledPad = scaledPad,
		titleScale = titleScale,
		statScale = statScale,
		iconAdvance = iconAdvance,
		statIconColumnW = statIconColumnW,
		titleLeftNudge = titleLeftNudge,
		titleSpacing = titleSpacing
	}
end

-- 星级对应的星数上限 (3 阶及以上都按 3 颗星画)
starsGradeCount = function (rank)
	local lv = tonumber(rank or 1) or 1

	if lv >= 3 then
		return 3
	elseif lv >= 2 then
		return 2
	else
		return 1
	end
end

-- 全局函数: 由兵种符号/角色名 + 阶位 + 品阶得到兵种显示名 (韩文, 经 translateUnitName 本地化)
_G.classNameBy = function (sym, rank, grade)
	if sym == "archer" or sym == "MiniArcherMan" then
		sym = "A"
	elseif sym == "spear" or sym == "MiniSpearMan" then
		sym = "S"
	elseif sym == "warrior" or sym == "MiniSwordMan" then
		sym = "W"
	elseif sym == "mage" or sym == "MiniMage" then
		sym = "M"
	elseif sym == "cavalry" or sym == "MiniHorseMan" then
		sym = "H"
	elseif sym == "duelist" or sym == "MiniPrinceMan" then
		sym = "D"
	elseif sym == "jester" or sym == "Jester" or sym == "J" then
		sym = "Joker"
	end

	if type(sym) == "string" and sym:find("ENEMY_") then
		return language.translateUnitName("그림자 " .. sym:sub(7), _G.currentGameLang or "ko")
	end

	if sym ~= "A" and sym ~= "S" and sym ~= "M" and sym ~= "H" and sym ~= "D" and sym ~= "Joker" then
		sym = "W"
	end

	local tier = starsGradeCount(rank)
	local g = normalizeGrade(grade)
	local name = nil

	if sym == "Joker" then
		local r = tonumber(rank or 1) or 1

		if r >= 3 then
			name = "환술사"
		elseif r >= 2 then
			name = "트릭스터"
		else
			name = "광대"
		end
	elseif sym == "A" then
		if tier == 1 and g == "prism" then
			name = "명궁"
		elseif tier == 1 and g == "legendary" then
			name = "해골궁수"
		elseif tier == 1 then
			name = "궁수"
		elseif tier == 2 then
			name = "석궁수"
		else
			name = "명궁"
		end
	elseif sym == "S" then
		if tier == 1 and g == "prism" then
			name = "랜서"
		elseif tier == 1 and g == "legendary" then
			name = "백골 창병"
		elseif tier == 1 then
			name = "창병"
		elseif tier == 2 then
			name = "창위병"
		else
			name = "근위병"
		end
	elseif sym == "D" then
		local r = tonumber(rank or 1) or 1

		if r >= 3 then
			name = "현자 엘프"
		elseif r >= 2 then
			name = "황제"
		elseif tier == 1 and g == "prism" then
			name = "천사"
		elseif tier == 1 and g == "legendary" then
			name = "셰이드"
		elseif tier == 1 and g == "rare" then
			name = "수호자"
		elseif tier == 1 and g == "advanced" then
			name = "드루이드"
		else
			name = "결투사"
		end
	elseif sym == "H" then
		local r = tonumber(rank or 1) or 1

		if r == 3 and g == "prism" then
			name = "숲의 심장"
		elseif r >= 3 then
			name = "중기병"
		elseif r == 2 and g == "prism" then
			name = "실반"
		elseif r >= 2 then
			name = "돌격병"
		elseif tier == 1 and g == "prism" then
			name = "환수기병"
		elseif tier == 1 and g == "legendary" then
			name = "사령기병"
		elseif tier == 1 and g == "advanced" then
			name = "철기병"
		else
			name = "기병"
		end
	elseif sym == "M" then
		local r = tonumber(rank or 1) or 1

		if r == 3 and g == "prism" then
			name = "예언자"
		elseif r == 2 and g == "prism" then
			name = "예지술사"
		elseif r >= 3 then
			name = "대마법사"
		elseif r >= 2 then
			name = "주술사"
		elseif tier == 1 and g == "prism" then
			name = "금단술사"
		elseif tier == 1 and g == "legendary" then
			name = "해골술사"
		elseif tier == 1 and g == "advanced" then
			name = "마도사"
		else
			name = "마법사"
		end
	else
		if tier == 1 and g == "prism" then
			name = "슬레이어"
		elseif tier == 1 and g == "legendary" then
			name = "해골 투사"
		elseif tier == 1 and g == "rare" then
			name = "투사"
		elseif tier == 1 and g == "advanced" then
			name = "철퇴병"
		elseif tier == 1 then
			name = "전사"
		elseif tier == 2 then
			name = "병사"
		else
			name = "기사"
		end
	end

	return language.translateUnitName(name, _G.currentGameLang or "ko")
end

-- 属性说明浮层的动画参数
local EXPLAIN_DELAY = 0.35
local EXPLAIN_REVEAL_TIME = 0.25
local EXPLAIN_FADE_TIME = 0.4
local EXPLAIN_ROW_SECONDS = 1
local EXPLAIN_ROW_TIME = 0.18
local statFrameColor = {
	1,
	0.85,
	0.35
}

local function easeOutCubic(t)
	if t <= 0 then
		return 0
	end

	if t >= 1 then
		return 1
	end

	return 1 - (1 - t) ^ 3
end

-- 在目标左右两侧找能放下 boxW 宽盒子的位置; 返回 (x, 实际可用宽, 是否在右侧)
local function placeBox(target, boxW, gap, screenW)
	local rightSpace = screenW - 2 - (target.x + target.w + gap)
	local leftSpace = target.x - gap - 2
	local prefRight = target.right ~= false

	for _, side in ipairs({
		prefRight,
		not prefRight
	}) do
		local space = side and rightSpace or leftSpace

		if boxW <= space then
			local x = side and (target.x + target.w + gap) or (target.x - gap - boxW)

			return x, boxW, side
		end
	end

	local side = leftSpace <= rightSpace
	local space = math.max(0, side and rightSpace or leftSpace)
	local x = side and (target.x + target.w + gap) or (target.x - gap - space)

	return x, space, side
end

-- 描金色四角边框 (由四条 1px 矩形拼出)
local function drawCornerFrame(rect, alpha)
	if alpha <= 0 then
		return
	end

	love.graphics.setColor(statFrameColor[1], statFrameColor[2], statFrameColor[3], alpha * 0.9)

	local x = pfloor(rect.x) - 2
	local y = pfloor(rect.y) - 2
	local w = pfloor(rect.w + 0.5) + 4
	local h = pfloor(rect.h + 0.5) + 4

	love.graphics.rectangle("fill", x + 1, y, w - 2, 1)
	love.graphics.rectangle("fill", x + 1, y + h - 1, w - 2, 1)
	love.graphics.rectangle("fill", x, y + 1, 1, h - 2)
	love.graphics.rectangle("fill", x + w - 1, y + 1, 1, h - 2)
end

-- 绘制属性说明浮层的当前行 (从上一行位置/宽度平滑过渡)
local function drawStatExplainRow(ctx, box, rows, texts, idx, reveal, alphaMul, drawBoxFn, lang)
	local font = ctx.ui.font
	local padX = 4
	local padY = 5
	local tail = 3
	local textW = font:getWidth(texts[idx])
	local fontH = font:getHeight()
	local rowH = padX * 2 + fontH

	local function rowCenter(row)
		return row.rowY + row.rowH * 0.5
	end

	local centerY = rowCenter(rows[idx])

	if idx > 1 and reveal < 1 then
		local prevCenter = rowCenter(rows[idx - 1])
		local e = easeOutCubic(reveal)
		centerY = prevCenter + (centerY - prevCenter) * e

		local prevW = font:getWidth(texts[idx - 1])
		textW = pfloor((textW - prevW) * e + prevW + 0.5)
	end

	local x, w, side = placeBox(box, textW + padX * 2, padY + tail, ctx.ui.virtual.W)
	local innerW = math.max(1, w - padX * 2)
	local y = pfloor(centerY - rowH * 0.5 + 0.5)
	y = math.max(0, math.min(y, ctx.ui.virtual.H - rowH))
	local color = {
		0,
		0,
		0,
		alphaMul * 0.95 * box.alpha
	}

	drawBoxFn(ctx, x, y, w, rowH, color, nil)

	local centerPx = pfloor(centerY + 0.5)

	love.graphics.setColor(color[1], color[2], color[3], color[4])

	for i = 1, tail do
		local d = tail - i
		local tx = nil

		if side then
			tx = x - i
		else
			tx = x + w + i - 1
		end

		love.graphics.rectangle("fill", tx, centerPx - d, 1, d * 2 + 1)
	end

	local valueColor = COLORS.value

	love.graphics.setFont(font)
	love.graphics.setColor(valueColor[1], valueColor[2], valueColor[3], alphaMul * box.alpha)

	local textFit = require("src.ui.widgets").text_fit
	local fitted = textFit.fit(texts[idx], innerW, font, {
		maxLines = 1,
		lang = lang
	})

	textFit.draw(fitted, x + padX, y + padX - 1, innerW, fontH, {
		key = "statn_" .. rows[idx].key
	})
end

-- 属性说明浮层: 悬停属性图标一段时间后逐行滚出说明文字 (教程悬停步骤专用)
local stat_explain = {}

stat_explain.draw = function (ctx, box, drawBoxFn)
	if not (ctx.ui and ctx.ui.font and ctx.ui.virtual) or not box or box.kind ~= "roster" or not box.rows or #box.rows == 0 or (box.alpha or 0) <= 0 then
		ctx._statExplain = nil

		return
	end

	local now = love.timer.getTime()
	local state = ctx._statExplain

	if not (state and state.ref == box.ref) then
		local tut = package.loaded["src.ui.tutorial"]

		if not (tut and tut.isUnitHoverStep and tut.isUnitHoverStep()) then
			ctx._statExplain = nil

			return
		end

		state = {
			ref = box.ref,
			t0 = now
		}
		ctx._statExplain = state
	end

	local elapsed = now - state.t0 - EXPLAIN_DELAY

	if elapsed < 0 then
		return
	end

	local rows = box.rows
	local count = #rows
	local reveal = easeOutCubic(elapsed / EXPLAIN_REVEAL_TIME)
	local alpha = reveal * (1 - easeOutCubic((elapsed - count * EXPLAIN_ROW_SECONDS + EXPLAIN_FADE_TIME) / EXPLAIN_FADE_TIME))

	if alpha <= 0 then
		return
	end

	local lang = _G.currentGameLang or "ko"
	local texts = {}

	for i, row in ipairs(rows) do
		texts[i] = language.getText(STAT_TEXT_KEY[row.key], lang)
	end

	local visible = math.min(count, math.floor(elapsed / EXPLAIN_ROW_SECONDS) + 1)

	drawStatExplainRow(ctx, box, rows, texts, visible, (elapsed - (visible - 1) * EXPLAIN_ROW_SECONDS) / EXPLAIN_ROW_TIME, alpha, drawBoxFn, lang)
	drawCornerFrame(rows[visible], alpha * box.alpha)
	love.graphics.setColor(1, 1, 1, 1)
end

M.stat_explain = stat_explain

-- 创建一个提示框实例 (ui 为上层 UI 对象)
M.new = function (ui)
	-- 当前是否处于主菜单/升级阶段 (这两个阶段不显示战场提示)
	local function isMenuPhase()
		local phase = rawget(_G, "phase")

		return phase == "menu" or phase == "upgrade"
	end

	-- 悬停目标是否仍然有效 (还活着/还在名单里)
	local function isTargetValid(battlefield, target)
		if not battlefield or not target then
			return false
		end

		if target.ref and target.ref.spawnHold then
			return false
		end

		if battlefield.gameOver and target.kind == "ally" and target.ref then
			return target.ref.alive ~= false
		end

		if battlefield.mode == "battle" then
			if target.kind == "enemy" and target.ref and battlefield.sandboxMode == true then
				for _, enemy in ipairs(battlefield.enemies or {}) do
					if enemy == target.ref and enemy.alive and not enemy.dying then
						return true
					end
				end

				return false
			end

			if target.kind ~= "ally" or not target.ref then
				return false
			end

			for _, ally in ipairs(battlefield.allies or {}) do
				if ally == target.ref and ally.alive and not ally._miracleHidden then
					return true
				end
			end

			return false
		else
			if target.kind ~= "roster" or not target.ref then
				return false
			end

			if target.ref.isGuardianGolem then
				return require("src.game.combat").guardian_golem.owned(battlefield) and target.ref == battlefield._guardianGolemPreview
			end

			for _, unit in ipairs(battlefield.rosterUnits or {}) do
				if unit == target.ref then
					return true
				end
			end

			return false
		end
	end

	-- 两个目标是否指向同一个单位
	local function sameRef(a, b)
		return a and b and a.ref == b.ref
	end

	-- 按当前 target 重建缓存的 info 与 layout
	local function refreshCache(self)
		if not self.target then
			self.cache = nil

			return
		end

		local battlefield = self.battlefield
		local info = nil

		if self.target.kind == "ally" then
			info = buildUnitInfo(self.target.ref, battlefield, self.ui)
		elseif self.target.kind == "enemy" then
			info = buildEnemyInfo(self.target.ref)
		elseif self.target.ref and self.target.ref.stats then
			info = buildRosterInfo(self.target.ref, battlefield, self.ui)
		else
			info = buildDefaultInfo(self.target.sym)

			require("src.game.combat").tense_string.applyStatPreview(info, self.target.ref or {
				sym = self.target.sym
			}, battlefield, self.ui)
		end

		if info and self.target.kind ~= "enemy" and self.target.ref then
			local awakening = require("src.game.awakening")

			awakening.applyStatPreview(info, self.target.ref, battlefield)
			info.awakeningStage = awakening.stage(battlefield)
			info.awakeningMaxRank = awakening.maxRank(battlefield)

			if self.target.kind == "ally" and battlefield.stats then
				info.rank = battlefield.stats.rank or battlefield.stats.star or info.rank
			end
		end

		if self.cache and self.cache.info then
			self.cache.info = info
		else
			self.cache = {
				info = info
			}
		end

		local layoutTarget = nil

		if self._predActive and self._predTarget then
			layoutTarget = self._predTarget
		elseif self.target and self.target.kind == "roster" then
			layoutTarget = self.target.ref
		else
			layoutTarget = self.cache
		end

		self.cache.layout = buildLayout(self.ui, info, 120, battlefield and battlefield.assets, layoutTarget, self._heldRef, self._predSrcSym, battlefield)
	end

	local self

	-- 在战场上按鼠标位置探测最合适的悬停单位；返回候选 {ref, kind, sym, x, y} 或 nil
	local function probeUnitCore(battlefield, mx, my, highlightTarget)
		if not battlefield or type(battlefield.area) ~= "table" or type(battlefield.area.x) ~= "number" or type(battlefield.area.y) ~= "number" or type(battlefield.area.w) ~= "number" or type(battlefield.area.h) ~= "number" then
			return nil
		end

		local function isMagnus(unit, ref, assets)
			if unit and (unit.subclass == "마그누스" or unit.subclassName == "마그누스" or unit.subclassKey == "마그누스") then
				return true
			end

			if assets and assets.units and assets.units["마그누스"] and ref == assets.units["마그누스"] then
				return true
			end

			return false
		end

		local function isChaos(unit, ref, assets)
			if unit and (unit.subclass == "카오스" or unit.subclassName == "카오스" or unit.subclassKey == "카오스") then
				return true
			end

			if assets and assets.units and assets.units["카오스"] and ref == assets.units["카오스"] then
				return true
			end

			return false
		end

		local function isCrusher(unit, ref, assets)
			if unit and (unit.subclass == "크러셔" or unit.subclassName == "크러셔" or unit.subclassKey == "크러셔") then
				return true
			end

			if assets and assets.units and assets.units["크러셔"] and ref == assets.units["크러셔"] then
				return true
			end

			return false
		end

		local function frameCenterX(sprite, state, frameIdx, scale)
			if not sprite or not sprite.bounds then
				return 0
			end

			local frame = sprite.bounds[state] and sprite.bounds[state][frameIdx] or sprite.bounds.idle and sprite.bounds.idle[1]

			if not frame then
				return 0
			end

			return (frame.x + frame.w * 0.5 - (sprite.frameW or 0) * 0.5) * (scale or 1)
		end

		local function idleCenterX(sprite, scale)
			if not sprite or not sprite.bounds or not sprite.bounds.idle or not sprite.bounds.idle[1] then
				return 0
			end

			local frame = sprite.bounds.idle[1]

			return (frame.x + frame.w * 0.5 - (sprite.frameW or 0) * 0.5) * (scale or 1)
		end

		local function idleBottomY(sprite, scale)
			if not sprite or not sprite.bounds or not sprite.bounds.idle or not sprite.bounds.idle[1] then
				return nil
			end

			local frame = sprite.bounds.idle[1]

			return ((frame.y + frame.h) or 0) * (scale or 1)
		end

		local function magnusOffset(_, scale)
			local off = ui.ui and self.ui.battle and self.ui.battle.magnusSpriteOffset
			local s = scale or 1

			return math.floor((off and off.x or -3) * s + 0.5), math.floor((off and off.y or -1) * s + 0.5)
		end

		local best, bestDist, bestY = nil, nil, nil

		local function probeOne(unit, kind, sym, x, y)
			if unit and (unit.isUndyingSoul or unit.spawnHold) then
				return
			end

			local px = x
			local py = require("src.game.combat").wooden_watchtower.visualY(unit, y)

			if unit and unit.hitShake and unit.hitShake.t and unit.hitShake.dur then
				local shakeAmp = math.floor((unit.hitShake.amp or 2) * (1 - math.max(0, math.min(1, (unit.hitShake.t or 0) / (unit.hitShake.dur or 0.11)))) + 0.5)

				if shakeAmp > 0 then
					px = px + shakeAmp * (math.floor((unit.hitShake.t or 0) * 60) % 2 == 0 and -1 or 1)
				end
			end

			local dx = mx - px
			local dy = my - py
			local dist2 = dx * dx + dy * dy
			local radius = 24

			if isMagnus(unit, nil, battlefield.assets) or isChaos(unit, nil, battlefield.assets) or isCrusher(unit, nil, battlefield.assets) then
				radius = radius * 2.5
			elseif unit and (unit.sym == "M" or unit.sym == "D" or unit.isColossus) then
				radius = radius * 2
			end

			local units = battlefield.assets and battlefield.assets.units
			local radiusSprite = unit and units and units[unit.subclassKey or unit.subclassName or unit.subclass]

			if radiusSprite and radiusSprite.pixelScaleBase then
				radius = math.max(radius, math.max(radiusSprite.frameW, radiusSprite.frameH) * require("src.ui.widgets").sprite_anchor.uniformScale(radiusSprite, self.ui.battle and self.ui.battle.allySize32 or 64))
			end

			if highlightTarget and highlightTarget.ref == unit then
				radius = radius * 1.8
			end

			local inRect = false

			if kind == "enemy" and battlefield.sandboxMode == true and unit and unit.colX and unit.colY and unit.colW and unit.colH then
				local pad = 0

				inRect = mx >= unit.colX - pad and mx <= unit.colX + unit.colW + pad and my >= unit.colY - pad and my <= unit.colY + unit.colH + pad
			end

			if not inRect and dist2 > radius * radius then
				return
			end

			local assets = battlefield.assets
			local sprite, animName, animFrame, frameW, frameH = nil, nil, nil, nil, nil

			if battlefield.mode == "battle" and kind == "ally" and unit then
				if unit.sym == "Joker" or unit.sym == "J" then
					local rank = tonumber(unit.rank or unit.star or 1) or 1

					sprite = assets and assets.units and (unit.subclassKey and assets.units[unit.subclassKey] or unit.subclassName and assets.units[unit.subclassName] or unit.subclass and assets.units[unit.subclass] or rank >= 3 and assets.units.Illusionist or rank >= 2 and assets.units.Trickster or assets.units.Jester or assets.units.Joker or assets.units.J)
				elseif unit.sym == "W" then
					if assets and assets.units then
						local rank = unit.rank or unit.star or 1

						if unit.subclassKey and assets.units[unit.subclassKey] then
							sprite = assets.units[unit.subclassKey]
						elseif unit.subclassName and assets.units[unit.subclassName] then
							sprite = assets.units[unit.subclassName]
						elseif rank >= 3 and assets.units.MiniSwordMan03 then
							sprite = assets.units.MiniSwordMan03
						elseif rank >= 2 and assets.units.MiniSwordMan02 then
							sprite = assets.units.MiniSwordMan02
						else
							sprite = assets.units.MiniSwordMan
						end
					end
				elseif unit.sym == "A" then
					if assets and assets.units then
						local rank = unit.rank or unit.star or 1

						if unit.subclassKey and assets.units[unit.subclassKey] then
							sprite = assets.units[unit.subclassKey]
						elseif unit.subclassName and assets.units[unit.subclassName] then
							sprite = assets.units[unit.subclassName]
						elseif rank >= 3 and assets.units.MiniArcherMan03 then
							sprite = assets.units.MiniArcherMan03
						elseif rank >= 2 and assets.units.MiniArcherMan02 then
							sprite = assets.units.MiniArcherMan02
						else
							sprite = assets.units.MiniArcherMan
						end
					end
				elseif unit.sym == "S" then
					if assets and assets.units then
						local rank = unit.rank or unit.star or 1

						if unit.subclassKey and assets.units[unit.subclassKey] then
							sprite = assets.units[unit.subclassKey]
						elseif unit.subclassName and assets.units[unit.subclassName] then
							sprite = assets.units[unit.subclassName]
						elseif unit.subclass and assets.units[unit.subclass] then
							sprite = assets.units[unit.subclass]
						elseif rank >= 3 and assets.units.MiniSpearMan03 then
							sprite = assets.units.MiniSpearMan03
						elseif rank >= 2 and assets.units.MiniSpearMan02 then
							sprite = assets.units.MiniSpearMan02
						else
							sprite = assets.units.MiniSpearMan
						end
					end
				elseif unit.sym == "M" then
					if assets and assets.units then
						local rank = unit.rank or unit.star or 1

						if unit.subclassKey and assets.units[unit.subclassKey] then
							sprite = assets.units[unit.subclassKey]
						elseif unit.subclassName and assets.units[unit.subclassName] then
							sprite = assets.units[unit.subclassName]
						elseif unit.subclass and assets.units[unit.subclass] then
							sprite = assets.units[unit.subclass]
						else
							local grade = normalizeGrade(unit.grade)

							if rank >= 3 and assets.units["현자 엘프"] then
								sprite = assets.units["현자 엘프"]
							elseif rank >= 2 and assets.units["주술사"] then
								sprite = assets.units["주술사"]
							elseif rank <= 1 and grade == "advanced" and assets.units["마도사"] then
								sprite = assets.units["마도사"]
							else
								sprite = assets.units.MiniMage
							end
						end
					end
				elseif unit.sym == "H" then
					if assets and assets.units then
						local rank = unit.rank or unit.star or 1

						if unit.subclassKey and assets.units[unit.subclassKey] then
							sprite = assets.units[unit.subclassKey]
						elseif unit.subclassName and assets.units[unit.subclassName] then
							sprite = assets.units[unit.subclassName]
						elseif unit.subclass and assets.units[unit.subclass] then
							sprite = assets.units[unit.subclass]
						else
							local grade = normalizeGrade(unit.grade)

							if rank == 3 and (grade == "prism" or unit.jackpot5th == true) and assets.units["숲의 심장"] then
								sprite = assets.units["숲의 심장"]
							elseif rank == 2 and (grade == "prism" or unit.jackpot5th == true) and assets.units["실반"] then
								sprite = assets.units["실반"]
							elseif rank <= 1 and (grade == "prism" or unit.jackpot5th == true) and assets.units["환수기병"] then
								sprite = assets.units["환수기병"]
							elseif rank <= 1 and grade == "advanced" and assets.units["철기병"] then
								sprite = assets.units["철기병"]
							elseif rank >= 3 and assets.units.MiniHorseMan03 then
								sprite = assets.units.MiniHorseMan03
							elseif rank >= 2 and assets.units["돌격병"] then
								sprite = assets.units["돌격병"]
							else
								sprite = assets.units["기병"]
							end
						end
					end
				elseif unit.sym == "D" then
					if assets and assets.units then
						local rank = unit.rank or unit.star or 1

						if unit.subclassKey and assets.units[unit.subclassKey] then
							sprite = assets.units[unit.subclassKey]
						elseif unit.subclassName and assets.units[unit.subclassName] then
							sprite = assets.units[unit.subclassName]
						elseif unit.subclass and assets.units[unit.subclass] then
							sprite = assets.units[unit.subclass]
						else
							local grade = normalizeGrade(unit.grade)

							if rank <= 1 and grade == "prism" and assets.units["천사"] then
								sprite = assets.units["천사"]
							elseif rank <= 1 and grade == "legendary" and assets.units["셰이드"] then
								sprite = assets.units["셰이드"]
							elseif rank <= 1 and grade == "rare" and assets.units["수호자"] then
								sprite = assets.units["수호자"]
							elseif rank <= 1 and grade == "advanced" and assets.units["드루이드"] then
								sprite = assets.units["드루이드"]
							elseif rank >= 3 and assets.units["현자 엘프"] then
								sprite = assets.units["현자 엘프"]
							elseif rank >= 2 and assets.units["황제"] then
								sprite = assets.units["황제"]
							else
								sprite = assets.units["결투사"]
							end
						end
					end
				elseif type(unit.sym) == "string" and unit.sym:find("ENEMY_") then
					local subKey = unit.sym:sub(7)

					if assets and assets.units then
						if assets.units[subKey] then
							sprite = assets.units[subKey]
						elseif unit.skin and assets.units[unit.skin] then
							sprite = assets.units[unit.skin]
						elseif assets.units["Mini" .. subKey] then
							sprite = assets.units["Mini" .. subKey]
						end
					end
				end

				animName = unit.anim and unit.anim.name or "idle"
				animFrame = unit.anim and unit.anim.frame or 1
			else
				if sym == "Joker" or sym == "J" then
					local rank = tonumber(unit and (unit.rank or unit.star) or 1) or 1

					sprite = assets and assets.units and (unit and unit.subclassKey and assets.units[unit.subclassKey] or unit and unit.subclassName and assets.units[unit.subclassName] or unit and unit.subclass and assets.units[unit.subclass] or rank >= 3 and assets.units.Illusionist or rank >= 2 and assets.units.Trickster or assets.units.Jester or assets.units.Joker or assets.units.J)
				elseif sym == "W" then
					if assets and assets.units then
						local rank = unit and (unit.rank or unit.star) or 1

						if unit and unit.subclassKey and assets.units[unit.subclassKey] then
							sprite = assets.units[unit.subclassKey]
						elseif unit and unit.subclassName and assets.units[unit.subclassName] then
							sprite = assets.units[unit.subclassName]
						elseif rank >= 3 and assets.units.MiniSwordMan03 then
							sprite = assets.units.MiniSwordMan03
						elseif rank >= 2 and assets.units.MiniSwordMan02 then
							sprite = assets.units.MiniSwordMan02
						else
							sprite = assets.units.MiniSwordMan
						end
					end
				elseif sym == "A" then
					if assets and assets.units then
						local rank = unit and (unit.rank or unit.star) or 1

						if unit and unit.subclassKey and assets.units[unit.subclassKey] then
							sprite = assets.units[unit.subclassKey]
						elseif unit and unit.subclassName and assets.units[unit.subclassName] then
							sprite = assets.units[unit.subclassName]
						elseif rank >= 3 and assets.units.MiniArcherMan03 then
							sprite = assets.units.MiniArcherMan03
						elseif rank >= 2 and assets.units.MiniArcherMan02 then
							sprite = assets.units.MiniArcherMan02
						else
							sprite = assets.units.MiniArcherMan
						end
					end
				elseif sym == "S" then
					if assets and assets.units then
						local rank = unit and (unit.rank or unit.star) or 1

						if unit and unit.subclassKey and assets.units[unit.subclassKey] then
							sprite = assets.units[unit.subclassKey]
						elseif unit and unit.subclassName and assets.units[unit.subclassName] then
							sprite = assets.units[unit.subclassName]
						elseif unit and unit.subclass and assets.units[unit.subclass] then
							sprite = assets.units[unit.subclass]
						elseif rank >= 3 and assets.units.MiniSpearMan03 then
							sprite = assets.units.MiniSpearMan03
						elseif rank >= 2 and assets.units.MiniSpearMan02 then
							sprite = assets.units.MiniSpearMan02
						else
							sprite = assets.units.MiniSpearMan
						end
					end
				elseif sym == "M" then
					if assets and assets.units then
						local rank = unit and (unit.rank or unit.star) or 1

						if unit and unit.subclassKey and assets.units[unit.subclassKey] then
							sprite = assets.units[unit.subclassKey]
						elseif unit and unit.subclassName and assets.units[unit.subclassName] then
							sprite = assets.units[unit.subclassName]
						elseif unit and unit.subclass and assets.units[unit.subclass] then
							sprite = assets.units[unit.subclass]
						else
							local grade = unit and normalizeGrade(unit.grade) or "normal"

							if rank >= 3 and assets.units["현자 엘프"] then
								sprite = assets.units["현자 엘프"]
							elseif rank >= 2 and assets.units["주술사"] then
								sprite = assets.units["주술사"]
							elseif rank <= 1 and grade == "advanced" and assets.units["마도사"] then
								sprite = assets.units["마도사"]
							else
								sprite = assets.units.MiniMage
							end
						end
					end
				elseif sym == "H" then
					if assets and assets.units then
						local rank = unit and (unit.rank or unit.star) or 1

						if unit and unit.subclassKey and assets.units[unit.subclassKey] then
							sprite = assets.units[unit.subclassKey]
						elseif unit and unit.subclassName and assets.units[unit.subclassName] then
							sprite = assets.units[unit.subclassName]
						elseif unit and unit.subclass and assets.units[unit.subclass] then
							sprite = assets.units[unit.subclass]
						else
							local grade = unit and normalizeGrade(unit.grade) or "normal"

							if rank == 3 and (grade == "prism" or unit and unit.jackpot5th == true) and assets.units["숲의 심장"] then
								sprite = assets.units["숲의 심장"]
							elseif rank == 2 and (grade == "prism" or unit and unit.jackpot5th == true) and assets.units["실반"] then
								sprite = assets.units["실반"]
							elseif rank <= 1 and (grade == "prism" or unit and unit.jackpot5th == true) and assets.units["환수기병"] then
								sprite = assets.units["환수기병"]
							elseif rank <= 1 and grade == "advanced" and assets.units["철기병"] then
								sprite = assets.units["철기병"]
							elseif rank >= 3 and assets.units.MiniHorseMan03 then
								sprite = assets.units.MiniHorseMan03
							elseif rank >= 2 and assets.units["돌격병"] then
								sprite = assets.units["돌격병"]
							else
								sprite = assets.units["기병"]
							end
						end
					end
				elseif sym == "D" then
					if assets and assets.units then
						local rank = unit and (unit.rank or unit.star) or 1

						if unit and unit.subclassKey and assets.units[unit.subclassKey] then
							sprite = assets.units[unit.subclassKey]
						elseif unit and unit.subclassName and assets.units[unit.subclassName] then
							sprite = assets.units[unit.subclassName]
						elseif unit and unit.subclass and assets.units[unit.subclass] then
							sprite = assets.units[unit.subclass]
						else
							local grade = normalizeGrade(unit and unit.grade)

							if rank <= 1 and grade == "prism" and assets.units["천사"] then
								sprite = assets.units["천사"]
							elseif rank <= 1 and grade == "legendary" and assets.units["셰이드"] then
								sprite = assets.units["셰이드"]
							elseif rank <= 1 and grade == "rare" and assets.units["수호자"] then
								sprite = assets.units["수호자"]
							elseif rank <= 1 and grade == "advanced" and assets.units["드루이드"] then
								sprite = assets.units["드루이드"]
							elseif rank >= 3 and assets.units["현자 엘프"] then
								sprite = assets.units["현자 엘프"]
							elseif rank >= 2 and assets.units["황제"] then
								sprite = assets.units["황제"]
							else
								sprite = assets.units["결투사"]
							end
						end
					end
				elseif type(sym) == "string" and sym:find("ENEMY_") then
					local subKey = sym:sub(7)

					if assets and assets.units then
						if assets.units[subKey] then
							sprite = assets.units[subKey]
						elseif unit and unit.skin and assets.units[unit.skin] then
							sprite = assets.units[unit.skin]
						elseif assets.units["Mini" .. subKey] then
							sprite = assets.units["Mini" .. subKey]
						end
					end
				end

				animName = unit and unit.anim and unit.anim.name or "idle"
				animFrame = unit and unit.anim and unit.anim.frame or 1
			end

			local hit = false

			if unit and unit.isGuardianGolem then
				sprite = assets and assets.units and assets.units.GuardianGolem
				animName = unit.anim and unit.anim.name or "idle"
				animFrame = unit.anim and unit.anim.frame or 1
				frameH = 32
				frameW = 32
			end

			if unit and unit.isColossus then
				sprite = assets and assets.units and (assets.units["거신 (Colossus)"] or assets.units.MiniColossus)
				animName = unit.anim and unit.anim.name or "idle"
				animFrame = unit.anim and unit.anim.frame or 1
			end

			if sprite and sprite.imageData and sprite.quads and sprite.quads[animName] and sprite.quads[animName][animFrame] then
				frameW = sprite.frameW
				frameH = sprite.frameH

				local area = battlefield.area
				local inset = math.floor(12 * self.ui.scale)
				local areaX = area.x + inset
				local areaY = area.y + inset + math.floor(28 * self.ui.scale)
				local areaW = area.w - inset * 2
				local areaH = area.h - inset * 2 - math.floor(28 * self.ui.scale)
				local base = 32
				local size = nil

				if battlefield.mode ~= "battle" then
					if self.ui.battle and self.ui.battle.allySize32 and self.ui.battle.allySize32 > 0 then
						size = math.max(base, math.floor(self.ui.battle.allySize32 / base) * base)
					else
						size = base * math.max(1, math.ceil(math.floor(math.min(areaW, areaH) * 0.12 * (self.ui.battle and self.ui.battle.rosterScale or 1)) / base))
					end
				else
					if self.ui.battle and self.ui.battle.allySize32 and self.ui.battle.allySize32 > 0 then
						size = math.max(base, math.floor(self.ui.battle.allySize32 / base) * base)
					else
						size = base * math.max(1, math.ceil(math.floor(math.min(areaW, areaH) * 0.12 * (self.ui.battle and self.ui.battle.unitScale or 1)) / base))
					end
				end

				local scale = size / math.max(1, frameH or 32)
				local drawX, drawY = nil, nil

				if sprite.pixelScaleBase and kind ~= "enemy" then
					drawX, drawY, scale = require("src.ui.widgets").sprite_anchor.allyTransform({
						x = x,
						y = y,
						sym = unit and unit.sym
					}, sprite, size, self.ui.battle)
				elseif frameW and frameW >= 40 or frameH and frameH >= 40 then
					scale = size / math.max(1, frameH or 32)

					local drawW = frameW * scale
					local drawH = frameH * scale

					if isMagnus(unit, sprite, assets) then
						local magnusSize = size
						local bottomY = idleBottomY(sprite, scale)
						local mox, moy = magnusOffset(ui.ui, math.abs(scale))

						drawX = math.floor(x - magnusSize / 2) + math.floor((magnusSize - drawW) / 2 + 0.5) - idleCenterX(sprite, scale) + mox
						drawY = (bottomY and math.floor(math.floor(y - magnusSize / 2) + magnusSize - bottomY + 0.5) or math.floor(y - magnusSize / 2)) + moy
					elseif isCrusher(unit, sprite, assets) then
						if battlefield.mode == "battle" and kind == "ally" then
							drawX = math.floor(x - drawW * 0.5)
							drawY = math.floor(y - size / 2)
						else
							local crusherSize = size

							drawX = math.floor(x - crusherSize / 2) + math.floor((crusherSize - drawW) / 2 + 0.5)
							drawY = math.floor(y - crusherSize / 2)
						end
					elseif isChaos(unit, sprite, assets) then
						local widthScale = size / math.max(1, frameW or 32)

						if frameW and frameW >= 48 or frameH and frameH >= 48 then
							scale = math.max(1, math.ceil(widthScale - 1e-06))
						else
							scale = math.max(1, math.floor(widthScale + 0.5))
						end

						drawW = frameW * scale
						drawH = frameH * scale

						if battlefield.mode == "battle" and kind == "ally" then
							drawX = math.floor(x - drawW / 2)
							drawY = math.floor(y - size / 2) + size - drawH
						else
							local chaosSize = size

							drawX = math.floor(x - chaosSize / 2) + math.floor((chaosSize - drawW) / 2 + 0.5)
							drawY = math.floor(y - chaosSize / 2) + chaosSize - drawH
						end
					else
						drawX = math.floor(x - drawW / 2 + 0.5)
						drawY = math.floor(y + size / 2 - drawH + 0.5)
					end
				else
					drawX = pfloor(x - (frameW or 32) * scale / 2 - (isMagnus(unit, sprite, assets) and frameCenterX(sprite, animName, animFrame, scale) or 0))
					drawY = pfloor(y - size / 2)
				end

				if unit and unit.hitShake and unit.hitShake.t and unit.hitShake.dur then
					local shakeAmp = math.floor((unit.hitShake.amp or 2) * (1 - math.max(0, math.min(1, (unit.hitShake.t or 0) / (unit.hitShake.dur or 0.11)))) + 0.5)

					if shakeAmp > 0 then
						drawX = drawX + shakeAmp * (math.floor((unit.hitShake.t or 0) * 60) % 2 == 0 and -1 or 1)
					end
				end

				if kind ~= "enemy" and unit then
					drawX = drawX + require("src.ui.widgets").sprite_anchor.turnShift(unit, sprite, scale)
				end

				if kind == "enemy" then
					scale = math.max(1, math.floor(size / 32 + 0.5))

					local drawW = (frameW or 32) * scale
					local drawH = (frameH or 32) * scale

					drawX = math.floor(x + 0.5) - math.floor(drawW / 2) + (unit and tonumber(unit._enemyTurnX) or 0)
					drawY = math.floor(y + 0.5) - math.floor(drawH / 2)

					if unit and unit.hitShake and unit.hitShake.t and unit.hitShake.dur then
						local shakeAmp = math.floor((unit.hitShake.amp or 2) * (1 - math.max(0, math.min(1, (unit.hitShake.t or 0) / (unit.hitShake.dur or 0.11)))) + 0.5)

						if shakeAmp > 0 then
							drawX = math.floor(x + 0.5) + shakeAmp * (math.floor((unit.hitShake.t or 0) * 60) % 2 == 0 and -1 or 1) - math.floor(drawW / 2)
						end
					end
				end

				local scaleX = scale
				local scaleY = scale
				local localX = (mx - drawX) / scaleX

				if kind == "ally" and unit and unit.facing == -1 then
					localX = frameW - 1 - localX
				elseif kind == "enemy" and unit and (unit.facing or -1) < 0 then
					localX = frameW - 1 - localX
				end

				local localY = (my - drawY) / scaleY

				if localX < 0 or localY < 0 or frameW <= localX or frameH <= localY then
					hit = false
				else
					local imgW, imgH = sprite.image:getDimensions()
					local vx, vy = sprite.quads[animName][animFrame]:getViewport()
					local pixelX = math.floor(vx + localX)
					local pixelY = math.floor(vy + localY)

					if pixelX < 0 or pixelY < 0 or imgW <= pixelX or imgH <= pixelY then
						hit = false
					else
						local _, _, _, alpha = sprite.imageData:getPixel(pixelX, pixelY)

						hit = (alpha or 0) > 0.01
					end
				end

				if not hit and kind == "enemy" and battlefield.sandboxMode == true and unit and unit.colX and unit.colY and unit.colW and unit.colH and not (sprite and sprite.imageData and sprite.quads and sprite.quads[animName] and sprite.quads[animName][animFrame]) then
					local pad = 0

					hit = mx >= unit.colX - pad and mx <= unit.colX + unit.colW + pad and my >= unit.colY - pad and my <= unit.colY + unit.colH + pad
				end

				if not hit and inRect and not (sprite and sprite.imageData and sprite.quads and sprite.quads[animName] and sprite.quads[animName][animFrame]) then
					hit = true
				end
			end

			if hit then
				if not bestDist or dist2 < bestDist or dist2 == bestDist and y > (bestY or -1000000000) or dist2 == bestDist and y == bestY and unit == self.lastSelectedRef then
					best = {
						ref = unit,
						kind = kind,
						sym = sym,
						x = x,
						y = y
					}
					bestDist = dist2
					bestY = y
				end
			end
		end

		if battlefield.mode ~= "battle" then
			local heldUnit, heldSym = nil, nil

			if battlefield.rosterUnits and battlefield.rosterSymbols then
				for idx, u in ipairs(battlefield.rosterUnits) do
					if u and u._held then
						heldUnit = u
						heldSym = battlefield.rosterSymbols[idx]

						break
					end
				end
			end

			if battlefield._guardianGolemPreview and battlefield._guardianGolemPreview._held then
				heldUnit = battlefield._guardianGolemPreview
				heldSym = heldUnit.sym
			end

			if heldUnit and heldUnit.x and heldUnit.y then
				probeOne(heldUnit, "roster", heldSym or "W", heldUnit.x, heldUnit.y)

				return best
			end
		end

		if battlefield.mode == "battle" then
			for _, ally in ipairs(battlefield.allies or {}) do
				if ally.alive and not ally._miracleHidden then
					probeOne(ally, "ally", ally.sym, ally.x, ally.y)
				end
			end

			if battlefield.sandboxMode == true then
				for _, enemy in ipairs(battlefield.enemies or {}) do
					if enemy.alive and not enemy.dying then
						probeOne(enemy, "enemy", enemy.sym or "ENEMY_" .. tostring(enemy.kind or "Goblin"), enemy.x, enemy.y)
					end
				end
			end
		else
			local prep = require("src.game.combat").guardian_golem.preparation(battlefield, 0, battlefield.area)

			if prep then
				probeOne(prep, "roster", prep.sym, prep.x, prep.y)
			end

			for idx, sym in ipairs(battlefield.rosterSymbols or {}) do
				local unit = battlefield.rosterUnits and battlefield.rosterUnits[idx]

				if unit then
					probeOne(unit, "roster", sym, unit.x, unit.y)
				end
			end

			if battlefield.sandboxMode == true then
				for _, enemy in ipairs(battlefield.enemies or {}) do
					if enemy.alive and not enemy.dying then
						probeOne(enemy, "enemy", enemy.sym or "ENEMY_" .. tostring(enemy.kind or "Goblin"), enemy.x, enemy.y)
					end
				end
			end
		end

		return best
	end

	local function pulseA()
		local s = 0.5 + 0.5 * math.sin((love.timer and love.timer.getTime and love.timer.getTime() or 0) * 8)

		return 0.68 + 0.32 * s * s
	end

	local function pulseB()
		local s = 0.5 + 0.5 * math.sin((love.timer and love.timer.getTime and love.timer.getTime() or 0) * 8)

		return s * s
	end

	local function getOutlineShader(inst)
		if inst._outlineShader then
			return inst._outlineShader
		end

		inst._outlineShader = love.graphics.newShader([[
 
      extern vec2 texelSize;
      extern vec4 outlineColor;
      extern float threshold;
      extern number u_usePrism; 
      extern number u_time;     
      extern number u_targetDpi;
      // UV rect for atlas clamping: x, y, width, height (0..1)
      extern vec4 u_frameUV;     
      // Radial mask (optional)
      extern number u_useRadMask; 
      extern vec2 u_center;       
      extern float u_innerRadius; 
      // Outer-only gating (optional)
      extern number u_useOuterOnly; 
      extern float u_step;          
      // Ring exclusion mask in SCREEN space
      extern number u_useRingMask;  
      extern vec2   u_ringCenter;   
      extern float  u_ringInner;    
      extern float  u_ringOuter;    
      extern number u_selectedSweep;
      extern vec2 u_sweepCenter;

      vec4 safeTexel(Image tex, vec2 tc) {
        // Use a small epsilon to avoid floating point precision issues at bounds
        float eps = 0.00001;
        vec4 color = Texel(tex, clamp(tc, u_frameUV.xy, u_frameUV.xy + u_frameUV.zw));
        vec2 mask = step(u_frameUV.xy - eps, tc) * step(tc, u_frameUV.xy + u_frameUV.zw + eps);
        return color * (mask.x * mask.y);
      }

      vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
        vec2 logicalSc = sc / max(1.0, u_targetDpi);
        float a0 = safeTexel(tex, tc).a;
        if (a0 <= threshold) {
          float a1 = safeTexel(tex, tc + vec2(texelSize.x, 0.0)).a;
          float a2 = safeTexel(tex, tc + vec2(-texelSize.x, 0.0)).a;
          float a3 = safeTexel(tex, tc + vec2(0.0, texelSize.y)).a;
          float a4 = safeTexel(tex, tc + vec2(0.0, -texelSize.y)).a;
          float a5 = safeTexel(tex, tc + vec2(texelSize.x, texelSize.y)).a;
          float a6 = safeTexel(tex, tc + vec2(-texelSize.x, texelSize.y)).a;
          float a7 = safeTexel(tex, tc + vec2(texelSize.x, -texelSize.y)).a;
          float a8 = safeTexel(tex, tc + vec2(-texelSize.x, -texelSize.y)).a;
          float neighbor = max(max(max(a1,a2),max(a3,a4)), max(max(a5,a6),max(a7,a8)));
          if (neighbor > threshold) {
            if (u_useRadMask > 0.5) {
              float r = length(tc - u_center);
              if (r < u_innerRadius) return vec4(0.0);
            }
            if (u_useOuterOnly > 0.5) {
              vec2 dir = tc - u_center;
              float len = length(dir);
              if (len > 0.0001) {
                vec2 stepv = dir * (u_step / len);
                float aOut = safeTexel(tex, tc + stepv).a;
                if (aOut > threshold) return vec4(0.0);
              }
            }
            if (u_useRingMask > 0.5) {
              float d = length(logicalSc - u_ringCenter);
              if (d >= u_ringInner && d <= u_ringOuter) return vec4(0.0);
            }
            if (u_usePrism > 0.5) {
              float p = (logicalSc.x * 0.06 + logicalSc.y * 0.04) + u_time * 1.5;
              float pr = 0.70 + 0.30 * sin(p + 0.0);
              float pg = 0.65 + 0.35 * sin(p + 2.1);
              float pb = 0.75 + 0.25 * sin(p + 4.2);
              vec3 rgb = clamp(vec3(pr, pg, pb), 0.0, 1.0);
              if (u_selectedSweep > 0.5) {
                vec2 d = tc - u_sweepCenter;
                float angle = atan(d.y, d.x) / 6.2831853 + 0.5;
                float sweepPos = fract(angle - u_time * 0.55);
                float sweep = 1.0 - smoothstep(0.0, 0.16, abs(sweepPos - 0.5));
                rgb = mix(rgb, vec3(1.0, 0.95, 0.72), sweep * 0.75);
              }
              return vec4(rgb, outlineColor.a);
            }
            if (u_selectedSweep > 0.5) {
              vec2 d = tc - u_sweepCenter;
              float angle = atan(d.y, d.x) / 6.2831853 + 0.5;
              float sweepPos = fract(angle - u_time * 0.55);
              float sweep = 1.0 - smoothstep(0.0, 0.16, abs(sweepPos - 0.5));
              vec3 rgb = mix(outlineColor.rgb, vec3(1.0, 0.92, 0.58), sweep * 0.85);
              float alpha = min(1.0, outlineColor.a + sweep * 0.25);
              return vec4(rgb, alpha);
            }
            return outlineColor;
          }
        }
        return vec4(0.0,0.0,0.0,0.0);
      }
    ]])

		return inst._outlineShader
	end

	local function getInnerOutlineShader(inst)
		if inst._innerOutlineShader then
			return inst._innerOutlineShader
		end

		inst._innerOutlineShader = love.graphics.newShader([[
 
      extern vec2 texelSize;
      extern vec4 outlineColor;
      extern float threshold;
      // Optional radial mask to suppress inner-hole edges
      extern number u_useRadMask; // 0 or 1
      extern vec2 u_center;       // texture coords 0..1
      extern float u_innerRadius; // texture coord units
      vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc){
        float a0 = Texel(tex, tc).a;
        if (a0 > threshold) {
          float a1 = Texel(tex, tc + vec2(texelSize.x, 0.0)).a;
          float a2 = Texel(tex, tc + vec2(-texelSize.x, 0.0)).a;
          float a3 = Texel(tex, tc + vec2(0.0, texelSize.y)).a;
          float a4 = Texel(tex, tc + vec2(0.0, -texelSize.y)).a;
          float a5 = Texel(tex, tc + vec2(texelSize.x, texelSize.y)).a;
          float a6 = Texel(tex, tc + vec2(-texelSize.x, texelSize.y)).a;
          float a7 = Texel(tex, tc + vec2(texelSize.x, -texelSize.y)).a;
          float a8 = Texel(tex, tc + vec2(-texelSize.x, -texelSize.y)).a;
          float neighborMin = min(min(min(a1,a2),min(a3,a4)), min(min(a5,a6),min(a7,a8)));
          if (neighborMin <= threshold) {
            if (u_useRadMask > 0.5) {
              float r = length(tc - u_center);
              if (r < u_innerRadius) return vec4(0.0);
            }
            return outlineColor;
          }
        }
        return vec4(0.0,0.0,0.0,0.0);
      }
    ]])

		return inst._innerOutlineShader
	end

	local function unitIconScale(inst)
		local bf = inst.battlefield
		local area = bf and bf.area

		if not inst.ui or not area or not bf or not bf.assets or not bf.assets.units then
			return 1
		end

		local base = 32
		local inset = math.floor(10 * inst.ui.scale)
		local refSprite = bf.assets.units.MiniSwordMan or bf.assets.units.MiniArcherMan or bf.assets.units.MiniSpearMan
		local size

		if inst.ui.battle and inst.ui.battle.allySize32 and inst.ui.battle.allySize32 > 0 then
			size = math.max(base, math.floor(inst.ui.battle.allySize32 / base) * base)
		else
			size = base * math.max(1, math.ceil(math.floor(math.min(area.w - inset * 2, area.h - inset * 2 - math.floor(22 * inst.ui.scale)) * 0.12 * (inst.ui.battle and inst.ui.battle.unitScale or 1)) / base))
		end

		return math.max(1, math.floor(size / math.max(1, refSprite and refSprite.frameW or base) + 0.5))
	end

	-- The standard tooltip box: pixel-stepped rounded rect, also used as the
	-- generic drawBox for every tooltip panel in this module.
	local function drawBox(inst, x, y, w, h, fillColor, borderColor)
		local seg = unitIconScale(inst)
		local steps = math.max(1, math.floor(3 / seg + 0.5))
		local maxSteps = math.min(math.floor(w / (2 * seg)), math.floor(h / (2 * seg)))

		if maxSteps < 1 then
			maxSteps = 1
		end

		if steps > maxSteps then
			steps = maxSteps
		end

		local stepPx = steps * seg

		if fillColor then
			love.graphics.setColor(fillColor[1], fillColor[2], fillColor[3], fillColor[4] or 1)

			if h - 2 * stepPx > 0 then
				love.graphics.rectangle("fill", pfloor(x + stepPx), pfloor(y + stepPx), pfloor(w - 2 * stepPx), pfloor(h - 2 * stepPx))
			end

			if h - 2 * stepPx > 0 then
				love.graphics.rectangle("fill", pfloor(x), pfloor(y + stepPx), pfloor(stepPx), pfloor(h - 2 * stepPx))
				love.graphics.rectangle("fill", pfloor(x + w - stepPx), pfloor(y + stepPx), pfloor(stepPx), pfloor(h - 2 * stepPx))
			end

			for i = 0, steps - 1 do
				local inset = stepPx - (i + 1) * seg

				if inset < 0 then
					inset = 0
				end

				local rowW = w - 2 * inset

				if rowW > 0 then
					love.graphics.rectangle("fill", pfloor(x + inset), pfloor(y + i * seg), pfloor(rowW), pfloor(seg))
					love.graphics.rectangle("fill", pfloor(x + inset), pfloor(y + h - (i + 1) * seg), pfloor(rowW), pfloor(seg))
				end
			end
		end

		if borderColor then
			love.graphics.setColor(borderColor[1], borderColor[2], borderColor[3], borderColor[4] or 1)

			local borderSeg = seg

			for i = 0, steps - 1 do
				local inset = stepPx - (i + 1) * seg

				if inset < 0 then
					inset = 0
				end

				local rowW = w - 2 * inset

				if rowW > 0 then
					love.graphics.rectangle("fill", pfloor(x + inset), pfloor(y + i * seg), pfloor(rowW), pfloor(borderSeg))
					love.graphics.rectangle("fill", pfloor(x + inset), pfloor(y + h - (i + 1) * seg), pfloor(rowW), pfloor(borderSeg))
				end
			end

			if h - 2 * stepPx > 0 then
				local innerH = h - 2 * stepPx

				love.graphics.rectangle("fill", pfloor(x), pfloor(y + stepPx), pfloor(borderSeg), pfloor(innerH))
				love.graphics.rectangle("fill", pfloor(x + w - borderSeg), pfloor(y + stepPx), pfloor(borderSeg), pfloor(innerH))
			end
		end
	end

	local function drawStatIconTip(inst)
		if inst then
			M.stat_explain.draw(inst, inst._statBox, drawBox)
		end

		local hover = inst and inst._statIconHover
		local ui = inst and inst.ui
		local font = ui and ui.font

		if not hover or not STAT_TEXT_KEY[hover.key] or not ui or not ui.virtual or not font then
			return
		end

		local reveal, rise = inst:iconTooltipReveal("stat", hover.key)

		if reveal <= 0 then
			return
		end

		local text = language.getText(STAT_TEXT_KEY[hover.key], _G.currentGameLang or "ko")
		local pad = 4
		local textW = math.floor(font:getWidth(text) + pad * 2 + 0.5)
		local boxH = math.floor(font:getHeight() + pad * 2 + 0.5)
		local boxX = math.floor(hover.x + hover.w + 4 + 0.5)

		if ui.virtual.W < boxX + textW then
			boxX = math.floor(hover.x - textW - 4 + 0.5)
		end

		boxX = math.max(0, math.min(boxX, ui.virtual.W - textW))

		local boxY = math.max(0, math.min(math.floor(hover.y + (hover.h - boxH) * 0.5 + rise + 0.5), ui.virtual.H - boxH))

		drawBox(inst, boxX, boxY, textW, boxH, {
			0,
			0,
			0,
			0.95 * reveal
		}, nil)
		love.graphics.setFont(font)
		love.graphics.setColor(1, 1, 1, reveal)
		love.graphics.print(text, boxX + pad, boxY + pad - 1)
		love.graphics.setColor(1, 1, 1, 1)
	end

	local function isMagnusUnit(unit)
		return unit and (unit.subclass == "마그누스" or unit.subclassName == "마그누스" or unit.subclassKey == "마그누스")
	end

	local function isCrusherUnit(unit)
		return unit and (unit.subclass == "크러셔" or unit.subclassName == "크러셔" or unit.subclassKey == "크러셔")
	end

	local function drawStatBonusBox(inst, stats, anchor)
		if not stats then
			return
		end

		local font = inst.ui.font

		if font then
			love.graphics.setFont(font)
		end

		local function formatPct(v)
			if v ~= math.floor(v) then
				return string.format("+%.1f%%", v)
			else
				return string.format("+%d%%", v)
			end
		end

		local pad = 6
		local lineGap = 4
		local drawFont = type(rawget(_G, "getChineseLatinFallbackFont")) == "function" and _G.getChineseLatinFallbackFont(font) or font
		local lineH = drawFont and drawFont:getHeight() or font and font:getHeight() or 12
		local assets = inst.battlefield and inst.battlefield.assets
		local lines = {
			{
				labelIcon = "hp",
				value = formatPct(stats.hp)
			},
			{
				labelIcon = "atk",
				value = formatPct(stats.atk)
			},
			{
				labelIcon = "aspd",
				value = formatPct(stats.aspd)
			}
		}
		local colW = statIconColumnWidth(assets, lines, font, 1, true)
		local maxTextW = 0
		local iconTextGap = 8

		for _, line in ipairs(lines) do
			local w = drawFont and drawFont:getWidth(line.value) or 0

			if maxTextW < w then
				maxTextW = w
			end
		end

		local boxW = colW + iconTextGap + maxTextW + pad * 2
		local boxH = #lines * lineH + (#lines - 1) * lineGap + pad * 2
		local boxX = anchor.x
		local boxY = anchor.y - boxH - 6

		if inst.ui.virtual.W < anchor.x + boxW then
			boxX = anchor.x + anchor.w - boxW
		end

		if boxX < 0 then
			boxX = 0
		end

		if boxY < 0 then
			boxY = anchor.y + anchor.h + 6
		end

		if inst.ui.virtual.H < boxY + boxH then
			boxY = inst.ui.virtual.H - boxH
		end

		boxY = math.floor(boxY)

		drawBox(inst, math.floor(boxX), boxY, boxW, boxH, {
			COLORS.boxFill[1],
			COLORS.boxFill[2],
			COLORS.boxFill[3],
			0.95
		}, nil)

		local curY = boxY + pad - 1

		for _, line in ipairs(lines) do
			drawStatLabel(inst, assets, line, boxX + pad, curY, 1, font, 1, 1)
			love.graphics.setColor(0.6, 1, 0.6, 1)
			love.graphics.print(line.value, boxX + pad + colW + iconTextGap, curY)

			curY = curY + lineH + lineGap
		end

		love.graphics.setColor(1, 1, 1, 1)
	end

	local function drawTargetOutline(battlefield, target)
		if not target then
			return
		end

		if not battlefield.area then
			return
		end

		local area = battlefield.area
		local inset = math.floor(12 * self.ui.scale)
		local areaW = area.w - inset * 2
		local areaH = area.h - inset * 2 - math.floor(28 * self.ui.scale)
		local base = 32
		local size

		if self.ui.battle and self.ui.battle.allySize32 and self.ui.battle.allySize32 > 0 then
			size = math.max(base, math.floor(self.ui.battle.allySize32 / base) * base)
		elseif battlefield.mode ~= "battle" then
			size = base * math.max(1, math.ceil(math.floor(math.min(areaW, areaH) * 0.12 * (self.ui.battle and self.ui.battle.rosterScale or 1)) / base))
		else
			size = base * math.max(1, math.ceil(math.floor(math.min(areaW, areaH) * 0.12 * (self.ui.battle and self.ui.battle.unitScale or 1)) / base))
		end

		local assets = battlefield.assets
		local units = assets and assets.units
		local sprite = nil
		local animName = "idle"
		local animFrame = 1

		if (battlefield.mode == "battle" or battlefield.gameOver) and target.kind == "ally" and target.ref then
			local ref = target.ref

			if ref.sym == "Joker" or ref.sym == "J" then
				local rank = tonumber(ref.rank or ref.star or 1) or 1

				sprite = units and (ref.subclassKey and units[ref.subclassKey] or ref.subclassName and units[ref.subclassName] or ref.subclass and units[ref.subclass] or rank >= 3 and units.Illusionist or rank >= 2 and units.Trickster or units.Jester or units.Joker or units.J)
			elseif ref.sym == "W" then
				if units then
					local rank = ref.rank or ref.star or 1

					if ref.subclassKey and units[ref.subclassKey] then
						sprite = units[ref.subclassKey]
					elseif ref.subclassName and units[ref.subclassName] then
						sprite = units[ref.subclassName]
					elseif rank >= 3 and units.MiniSwordMan03 then
						sprite = units.MiniSwordMan03
					elseif rank >= 2 and units.MiniSwordMan02 then
						sprite = units.MiniSwordMan02
					else
						sprite = units.MiniSwordMan
					end
				end
			elseif ref.sym == "A" then
				if units then
					local rank = ref.rank or ref.star or 1

					if rank >= 3 and units.MiniArcherMan03 then
						sprite = units.MiniArcherMan03
					elseif rank >= 2 and units.MiniArcherMan02 then
						sprite = units.MiniArcherMan02
					else
						sprite = units.MiniArcherMan
					end
				end
			elseif ref.sym == "S" then
				if units then
					local rank = ref.rank or ref.star or 1

					if rank >= 3 and units.MiniSpearMan03 then
						sprite = units.MiniSpearMan03
					elseif rank >= 2 and units.MiniSpearMan02 then
						sprite = units.MiniSpearMan02
					else
						sprite = units.MiniSpearMan
					end
				end
			elseif ref.sym == "H" and units then
				if ref.subclassKey and units[ref.subclassKey] then
					sprite = units[ref.subclassKey]
				elseif ref.subclassName and units[ref.subclassName] then
					sprite = units[ref.subclassName]
				elseif ref.subclass and units[ref.subclass] then
					sprite = units[ref.subclass]
				else
					local rank = ref.rank or ref.star or 1
					local grade = normalizeGrade(ref.grade)

					if rank <= 1 and grade == "advanced" and units["철기병"] then
						sprite = units["철기병"]
					elseif rank >= 3 and units.MiniHorseMan03 then
						sprite = units.MiniHorseMan03
					elseif rank >= 2 and units["돌격병"] then
						sprite = units["돌격병"]
					else
						sprite = units["기병"]
					end
				end
			end

			if ref.anim then
				animName = ref.anim.name or "idle"
				animFrame = ref.anim.frame or 1
			end
		elseif battlefield.mode == "battle" and target.kind == "enemy" and target.ref then
			local ref = target.ref

			if units then
				local kindStr = tostring(ref.kind or "")

				sprite = ref.skin and units[ref.skin] or kindStr ~= "" and units[kindStr] or kindStr ~= "" and units["Mini" .. kindStr] or nil
			end

			if ref.anim then
				animName = ref.anim.name or "idle"
				animFrame = ref.anim.frame or 1
			end
		else
			local sym = target.sym
			local ref = target.ref
			local rank = ref and (ref.rank or ref.star) or 1

			if sym == "Joker" or sym == "J" then
				local jrank = tonumber(ref and (ref.rank or ref.star) or 1) or 1

				sprite = units and (ref and ref.subclassKey and units[ref.subclassKey] or ref and ref.subclassName and units[ref.subclassName] or ref and ref.subclass and units[ref.subclass] or jrank >= 3 and units.Illusionist or jrank >= 2 and units.Trickster or units.Jester or units.Joker or units.J)
			elseif sym == "W" then
				if units then
					if ref and ref.subclassKey and units[ref.subclassKey] then
						sprite = units[ref.subclassKey]
					elseif ref and ref.subclassName and units[ref.subclassName] then
						sprite = units[ref.subclassName]
					elseif (ref and (ref.rank or ref.star) or 1) >= 3 and units.MiniSwordMan03 then
						sprite = units.MiniSwordMan03
					elseif rank >= 2 and units.MiniSwordMan02 then
						sprite = units.MiniSwordMan02
					else
						sprite = units.MiniSwordMan
					end
				end
			elseif sym == "A" then
				if units then
					if (ref and (ref.rank or ref.star) or 1) >= 3 and units.MiniArcherMan03 then
						sprite = units.MiniArcherMan03
					elseif rank >= 2 and units.MiniArcherMan02 then
						sprite = units.MiniArcherMan02
					else
						sprite = units.MiniArcherMan
					end
				end
			elseif sym == "S" then
				if units then
					if (ref and (ref.rank or ref.star) or 1) >= 3 and units.MiniSpearMan03 then
						sprite = units.MiniSpearMan03
					elseif rank >= 2 and units.MiniSpearMan02 then
						sprite = units.MiniSpearMan02
					else
						sprite = units.MiniSpearMan
					end
				end
			elseif sym == "H" then
				if units then
					if ref and ref.subclassKey and units[ref.subclassKey] then
						sprite = units[ref.subclassKey]
					elseif ref and ref.subclassName and units[ref.subclassName] then
						sprite = units[ref.subclassName]
					elseif ref and ref.subclass and units[ref.subclass] then
						sprite = units[ref.subclass]
					else
						local grade = ref and normalizeGrade(ref.grade) or "normal"

						if (ref and (ref.rank or ref.star) or 1) <= 1 and grade == "advanced" and units["철기병"] then
							sprite = units["철기병"]
						elseif rank >= 3 and units.MiniHorseMan03 then
							sprite = units.MiniHorseMan03
						elseif rank >= 2 and units["돌격병"] then
							sprite = units["돌격병"]
						else
							sprite = units["기병"]
						end
					end
				end
			elseif sym == "M" then
				if units then
					local grade = ref and normalizeGrade(ref.grade) or "normal"

					if (ref and (ref.rank or ref.star) or 1) >= 3 then
						sprite = units.MiniMage03 or units["현자 엘프"] or units.MiniMage
					elseif rank >= 2 then
						sprite = units.MiniMage02 or units["암흑술사"] or units.MiniMage
					elseif rank <= 1 and grade == "advanced" and units["마도사"] then
						sprite = units["마도사"]
					else
						sprite = units.MiniMage or units["마법사"]
					end
				end
			elseif sym == "D" and units then
				local grade = ref and normalizeGrade(ref.grade) or "normal"
				local r = ref and (ref.rank or ref.star) or 1

				if r >= 3 then
					sprite = units.MiniPrinceMan03 or units["검황"] or units.MiniPrinceMan
				elseif rank >= 2 then
					sprite = units.MiniPrinceMan02 or units["황제"] or units.MiniPrinceMan
				elseif r <= 1 and grade == "prism" and units["천사"] then
					sprite = units["천사"]
				elseif r <= 1 and grade == "legendary" and units["셰이드"] then
					sprite = units["셰이드"]
				elseif r <= 1 and grade == "rare" and units["수호자"] then
					sprite = units["수호자"]
				elseif r <= 1 and grade == "advanced" and units["드루이드"] then
					sprite = units["드루이드"]
				else
					sprite = units.MiniPrinceMan or units["결투사"]
				end
			end

			if ref and ref.anim then
				animName = ref.anim.name or "idle"
				animFrame = ref.anim.frame or 1
			end
		end

		if target.ref and target.ref.isGuardianGolem then
			sprite = units and units.GuardianGolem
			animName = target.ref.anim and target.ref.anim.name or "idle"
			animFrame = target.ref.anim and target.ref.anim.frame or 1
		end

		if target.ref and target.ref.isColossus then
			sprite = units and (units["거신 (Colossus)"] or units.MiniColossus)
			animName = target.ref.anim and target.ref.anim.name or "idle"
			animFrame = target.ref.anim and target.ref.anim.frame or 1
		end

		local drawn = false

		if sprite and sprite.image and sprite.quads and sprite.quads[animName] and sprite.quads[animName][math.max(1, math.min(animFrame, (sprite.animations and sprite.animations[animName] or sprite.animations and sprite.animations.idle or {
			frames = 1
		}).frames or animFrame))] and target and target.x and target.y then
			local drawX = pfloor(target.x - size / 2)
			local drawY = pfloor(target.y - size / 2)
			local scaleX = size / sprite.frameW
			local scaleY = size / sprite.frameH

			if sprite.pixelScaleBase then
				drawX, drawY, scaleX, scaleY = require("src.ui.widgets").sprite_anchor.allyTransform({
					x = target.x,
					y = target.y,
					sym = target.ref and target.ref.sym
				}, sprite, size, self.ui.battle)
			end

			local colorOverride = nil

			if (target.ref and target.ref.sym or target.sym) == "Joker" or (target.ref and target.ref.sym or target.sym) == "J" then
				colorOverride = {
					0.9411764705882353,
					0.30980392156862746,
					0.8470588235294118,
					1
				}
			end

			self:drawOutlineSprite(sprite, animName, animFrame, drawX, drawY, scaleX, scaleY, colorOverride, nil, target.ref)

			drawn = true
		end

		if not drawn then
			if (target.ref and target.ref.sym or target.sym) == "Joker" or (target.ref and target.ref.sym or target.sym) == "J" then
				love.graphics.setColor(0.9411764705882353, 0.30980392156862746, 0.8470588235294118, 1)
			else
				love.graphics.setColor(COLORS.hint)
			end

			love.graphics.setLineWidth(1)
			love.graphics.setLineStyle("rough")
			love.graphics.rectangle("line", pfloor(target.x - size / 2), pfloor(target.y - size / 2), size, size)
			love.graphics.setColor(1, 1, 1, 1)
		end
	end

	local function drawMainBox(inst, mx, my)
		if not inst.target or not inst.cache or not inst.cache.layout then
			return
		end

		local layout = inst.cache.layout
		local boxW = layout.width
		local boxH = layout.height
		local screenW = inst.ui.virtual.W
		local screenH = inst.ui.virtual.H
		local anchorX = mx or inst.mouseX
		local anchorY = my or inst.mouseY
		local gap = 10

		if not inst.pinSide then
			inst.pinSide = {
				right = screenW >= anchorX + boxW + gap,
				above = anchorY - boxH - gap >= 0
			}
		end

		local boxX = inst.pinSide.right and anchorX + gap or anchorX - gap - boxW
		local boxY = inst.pinSide.above and anchorY - gap - boxH or anchorY + gap

		if boxX < 0 then
			boxX = 0
		end

		if screenW < boxX + boxW then
			boxX = screenW - boxW
		end

		if boxY < 0 then
			boxY = 0
		end

		if screenH < boxY + boxH then
			boxY = screenH - boxH
		end

		boxY = pfloor(boxY)
		boxX = pfloor(boxX)

		local alpha = inst.locked and 1 or inst.fade
		local cross = 1

		if inst.crossPrevLayout then
			cross = math.min(1, (inst.crossT or 0) / 0.08)
		end

		local function drawLayout(lay, info, alphaMul)
			drawBox(inst, boxX, boxY, lay.width, lay.height, {
				COLORS.boxFill[1],
				COLORS.boxFill[2],
				COLORS.boxFill[3],
				(COLORS.boxFill[4] or 0.75) * alpha * alphaMul
			}, nil)
			love.graphics.setFont(inst.ui.font)

			local lineSpacing = lay.lineSpacing or 3
			local titleSpacing = lay.titleSpacing or 8
			local titleLeftNudge = lay.titleLeftNudge or 0
			local iconAdvance = lay.iconAdvance or 12
			local scaledPad = lay.scaledPad or 3 * 0.5
			local curY = pfloor(boxY + scaledPad)
			local assets = inst.battlefield and inst.battlefield.assets
			local font = inst.ui.font

			for _, line in ipairs(lay.lines) do
				local lineScale = line.scale or lay.statScale or 1
				local lineX = pfloor(boxX + scaledPad - (line.isTitle and titleLeftNudge or 0))

				if line.kind ~= "thinSep" then
					if line.icon and assets and (assets.iconsSmall and assets.iconsSmall[line.icon] or assets.icons and assets.icons[line.icon]) then
						local img = assets.iconsSmall and assets.iconsSmall[line.icon] or assets.icons[line.icon]
						local drawY = pfloor(curY)
						local isFoil = line.iconFoil or info and info.jackpot5th

						if line.iconOriginalColor then
							love.graphics.setShader()
							love.graphics.setColor(1, 1, 1, alpha * alphaMul)
							love.graphics.draw(img, lineX, drawY)
						elseif isFoil then
							local shader = getFoilTextShader()

							if getFoilShader() then
								love.graphics.setShader(shader)
							end

							local iconColor = line.iconColor or {
								1,
								1,
								1,
								1
							}

							love.graphics.setColor(iconColor[1] or 1, iconColor[2] or 1, iconColor[3] or 1, (iconColor[4] or 1) * alpha * alphaMul)
							love.graphics.draw(img, lineX, drawY)

							if shader then
								love.graphics.setShader()
							end

							local cfg = inst.ui and inst.ui.tooltipCfg and inst.ui.tooltipCfg.iconFoil or inst.ui and inst.ui.tooltip and inst.ui.tooltip.iconFoil or inst.ui and inst.ui.battle and (inst.ui.battle.jackpotFoil or inst.ui.battle.jackpotRainbow) or {}

							if (cfg.alpha ~= nil and cfg.alpha or 0.32) > 0 then
								local foilShader = getFoilShader()

								love.graphics.setShader(foilShader)

								local angle = (cfg.angleDeg or 20) * math.pi / 180

								foilShader:send("u_time", love.timer.getTime() % 10000)
								foilShader:send("u_alpha", (cfg.alpha ~= nil and cfg.alpha or 0.32) * alpha * alphaMul)
								foilShader:send("u_dir", {
									math.cos(angle),
									math.sin(angle)
								})
								foilShader:send("u_cycle", cfg.cycleSec or 4)
								foilShader:send("u_scale", cfg.scale or 2.5)

								local grain = cfg.grain or {}
								local film = cfg.film or {}

								foilShader:send("u_grainScale", grain.scale or 3)
								foilShader:send("u_grainAmp", grain.amp or 0.2)
								foilShader:send("u_filmFreq", film.freq or 2)
								foilShader:send("u_filmAmp", film.amp or 0.25)
								foilShader:send("u_specular", cfg.specular or 0.35)
								foilShader:send("u_fresnelPow", cfg.fresnelPow or 2.5)
								foilShader:send("u_frameUV", {
									0,
									0,
									1,
									1
								})
								foilShader:send("u_colorGain", cfg.colorGain or 1.85)
								foilShader:send("u_saturation", cfg.saturation or 1.5)
								foilShader:send("u_mixBP", cfg.mixBP or 0.32)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.setBlendMode("alpha", "alphamultiply")
								love.graphics.draw(img, lineX, drawY)
								love.graphics.setBlendMode(love.graphics.getBlendMode())
								love.graphics.setShader()
							end
						else
							local shader = getFoilTextShader()

							if getFoilShader() then
								love.graphics.setShader(shader)
							end

							local iconColor = line.iconColor or {
								1,
								1,
								1,
								1
							}

							love.graphics.setColor(iconColor[1] or 1, iconColor[2] or 1, iconColor[3] or 1, (iconColor[4] or 1) * alpha * alphaMul)
							love.graphics.draw(img, lineX, drawY)

							if shader then
								love.graphics.setShader()
							end
						end

						lineX = lineX + iconAdvance
					end

					if not line.label and not line.labelIcon then
						if line and line.isTitle and (line.iconFoil or info and info.jackpot5th) and line.value and line.value ~= "" then
							local cfg = inst.ui and inst.ui.tooltipCfg and inst.ui.tooltipCfg.iconFoil or inst.ui and inst.ui.tooltip and inst.ui.tooltip.iconFoil or inst.ui and inst.ui.battle and (inst.ui.battle.jackpotFoil or inst.ui.battle.jackpotRainbow) or {}
							local t = love.timer.getTime() / (cfg.cycleSec or 4) * 2 * math.pi

							love.graphics.setColor(0.6 + 0.4 * math.sin(t + 0), 0.45 + 0.3 * math.sin(t + 2.1), 0.8 + 0.2 * math.sin(t + 4.2), alpha * alphaMul)
							love.graphics.print(line.value, lineX, curY, 0, lineScale, lineScale)
						else
							local col = line.isTitle and line.titleColor or line.isTitle and COLORS.value or COLORS.label

							love.graphics.setColor(col[1], col[2], col[3], (col[4] or 1) * alpha * alphaMul)
							love.graphics.print(line.value, lineX, curY, 0, lineScale, lineScale)
						end

						if line.nameSweepGrade then
							require("src.ui.widgets").unit_name_sweep.draw(line.value, lineX, curY, lineScale, lineScale, line.nameSweepGrade, alpha * alphaMul, font)
						end
					else
						local nextX = drawStatLabel(inst, assets, line, lineX, curY, lineScale, font, alpha, alphaMul)
						local valueX = line.labelIcon and lineX + (lay.statIconColumnW or nextX - lineX) or nextX

						if line.parts then
							local cur = line.parts.cur or ""
							local nxt = line.parts.nxt or ""
							local nxtColor = line.parts.nxtColor or COLORS.value
							local deltaColor = line.parts.deltaColor or nxtColor
							local curColor = line.parts.curColor or COLORS.value

							love.graphics.setColor(curColor[1], curColor[2], curColor[3], (curColor[4] or 1) * alpha * alphaMul)
							love.graphics.print(cur, pfloor(valueX), curY, 0, lineScale, lineScale)

							local x2 = valueX + textWidth(font, cur, lineScale)
							local arrow = " → "

							love.graphics.print(arrow, pfloor(x2), curY, 0, lineScale, lineScale)

							x2 = x2 + textWidth(font, arrow, lineScale)

							love.graphics.setColor(nxtColor[1], nxtColor[2], nxtColor[3], (nxtColor[4] or 1) * alpha * alphaMul)
							love.graphics.print(nxt, pfloor(x2), curY, 0, lineScale, lineScale)

							x2 = x2 + textWidth(font, nxt, lineScale)

							local two = "  "

							love.graphics.setColor(COLORS.value[1], COLORS.value[2], COLORS.value[3], (COLORS.value[4] or 1) * alpha * alphaMul)
							love.graphics.print(two, pfloor(x2), curY, 0, lineScale, lineScale)
							love.graphics.setColor(deltaColor[1], deltaColor[2], deltaColor[3], (deltaColor[4] or 1) * alpha * alphaMul)
							love.graphics.print(line.parts.delta or "", pfloor(x2 + textWidth(font, two, lineScale)), curY, 0, lineScale, lineScale)
						else
							drawTaggedText(line.value, pfloor(valueX), line.valueColor or COLORS.value, alpha * alphaMul, function (s)
								return textWidth(font, s, lineScale)
							end, function (seg, col, px, a)
								love.graphics.setColor(col[1], col[2], col[3], (col[4] or 1) * a)
								love.graphics.print(seg, pfloor(px), curY, 0, lineScale, lineScale)
							end)
						end
					end

					curY = pfloor(curY + fontHeight(font, lineScale) + (line.isTitle and titleSpacing or lineSpacing))
				else
					curY = curY + (line.padBefore or 1)

					love.graphics.setColor(0.35, 0.35, 0.35, 0.8 * alpha * alphaMul)
					love.graphics.rectangle("fill", boxX + scaledPad, curY, lay.width - scaledPad * 2, 1)
					love.graphics.setColor(1, 1, 1, 1)

					curY = pfloor(curY + 1 + (line.padAfter or 2) + (line.sepTailSpacing ~= nil and line.sepTailSpacing or 2))
				end
			end

			if not info or not info.isShadowMinion and not info.isGuardianGolem and not info.isColossus then
				local maxRank = 3

				if info and info.grade == "normal" then
					maxRank = 3
				elseif info and info.grade == "advanced" then
					maxRank = 3
				elseif info and info.grade == "rare" then
					maxRank = 3
				elseif info and info.grade == "legendary" then
					maxRank = 3
				elseif info and info.grade == "prism" then
					maxRank = 3
				elseif info then
					-- [?] the awakening module handle here is an upvalue whose
					-- exact source could not be confirmed.
					local awMod = package.loaded["src.game.awakening"]

					maxRank = ((awMod and awMod.evolution or {}).maxRankByGrade or {})[info.grade or "normal"] or 3
				end

				if info and info.awakeningMaxRank then
					maxRank = info.awakeningMaxRank
				end

				local shown = tonumber(info and info.rank or 1) or 1

				if shown < 1 then
					shown = 1
				elseif maxRank < shown then
					shown = maxRank
				end

				local starScale = math.max(1, math.floor((lay.starsScale or 1) + 0.5))
				local starPx = lay.starPx or 7
				local startX = math.floor(boxX + (lay.width - (maxRank * starPx * starScale + (maxRank - 1) * 2 * starScale)) / 2 + 0.5)
				local starsY = math.floor(curY + (lay.starsGapY or 3) + 0.5)
				local starAlpha = alpha * alphaMul

				for i = 1, maxRank do
					require("src.ui.widgets").awakening_star.draw(startX + (i - 1) * (starPx * starScale + 2 * starScale), starsY, starScale, i <= shown, i <= (info and info.awakeningStage or 0), starAlpha)
				end

				love.graphics.setColor(1, 1, 1, 1)
			end

			love.graphics.setColor(1, 1, 1, 1)
		end

		local rows = {}

		if not inst.crossPrevLayout then
			inst._statRowsCollect = rows

			drawLayout(layout, inst.cache and inst.cache.info, 1)
		else
			drawLayout(inst.crossPrevLayout, inst.crossPrevInfo, 1 - cross)

			inst._statRowsCollect = rows

			drawLayout(layout, inst.cache and inst.cache.info, cross)
		end

		inst._statRowsCollect = nil
		inst._statBox = {
			x = boxX,
			y = boxY,
			w = layout.width,
			h = layout.height,
			alpha = alpha * cross,
			rows = rows,
			ref = inst.target.ref,
			kind = inst.target.kind,
			right = inst.pinSide.right
		}
	end

	-- [?] This renderer (imprint / class-skill custom tooltip) is transcribed
	-- from the ljd draft with its lost locals reconstructed from context; the
	-- draft was heavily garbled here, so minor layout details may differ.
	local function drawCustomTip(inst, item, anchor)
		if not item then
			return
		end

		local assets = inst.battlefield and inst.battlefield.assets
		local font = inst.ui.font

		if font then
			love.graphics.setFont(font)
		end

		local function clamp01(v)
			if v < 0 then
				return 0
			end

			if v > 1 then
				return 1
			end

			return v
		end

		local function easeOut(t)
			local u = 1 - clamp01(t)

			return 1 - u * u * u
		end

		local function now()
			if love and love.timer and love.timer.getTime then
				return love.timer.getTime()
			end

			return os.clock()
		end

		inst._imprintSlotTipAnim = inst._imprintSlotTipAnim or {}

		local appearT, risePx = require("src.ui.widgets").panel_hover_motion.appear(inst._imprintSlotTipAnim, tostring(anchor and anchor.index or "") .. "|" .. tostring(item.id or item.name or ""), now())
		local desc = item.desc or ""
		local level = item.level or 1
		local lang = _G.currentGameLang or "ko"

		if anchor.previewUpgrade then
			local nextLevel = level + 1

			require("src.game.combat").soul_split.migrate(item)

			local def = M.imprint and M.imprint.definitions and M.imprint.definitions[item.id]

			if def and def.levels and def.levels[nextLevel] then
				desc = def.levels[nextLevel].desc or def.desc or desc
				level = nextLevel
			end
		end

		local sanitizeUtf8

		local pad = 5
		local topPad = 5
		local bottomPad = 6
		local drawFont = type(rawget(_G, "getChineseLatinFallbackFont")) == "function" and _G.getChineseLatinFallbackFont(font) or font
		local lineH = drawFont and drawFont:getHeight() or font and font:getHeight() or 12
		local lineGap = 5
		local idStr = item.id or ""
		local isClassSkill = idStr:sub(1, 11) == "classSkill_"
		local isRandomOption = idStr:sub(1, 13) == "randomOption_"
		local boxW = math.floor(anchor.w) - 2

		local function measureText(f, text)
			if type(rawget(_G, "measureChineseMixedTextWidth")) == "function" then
				local ok, w = pcall(_G.measureChineseMixedTextWidth, text, f)

				if ok and type(w) == "number" then
					return w
				end
			end

			local ok, w = pcall(f.getWidth, f, text)

			if ok and type(w) == "number" then
				return w
			end

			local ok2, w2 = pcall(f.getWidth, f, sanitizeUtf8(text))

			if ok2 and type(w2) == "number" then
				return w2
			end

			return 0
		end

		local function firstChar(s)
			return tostring(s or ""):match("[%z\1-\127\194-\244][\128-\191]*")
		end

		local function lastChar(s)
			local last = nil

			for ch in tostring(s or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
				last = ch
			end

			return last
		end

		local function charClass(ch)
			if type(ch) ~= "string" or ch == "" then
				return nil
			end

			if #ch ~= 1 or ch:byte() > 127 then
				return "nonAscii"
			end

			if ch:match("%s") then
				return "space"
			end

			if ch:match("%a") then
				return "letter"
			end

			if ch:match("%d") or ch == "+" or ch == "-" or ch == "%" then
				return "number"
			end

			return "punct"
		end

		local function chineseTracking(prevClass, class, ch)
			if not require("src.data.font_resolver").isChinese() then
				return 0
			end

			if not prevClass or not class or class == "space" then
				return 0
			end

			if (prevClass ~= "nonAscii") ~= (class ~= "nonAscii") then
				return 2
			end

			if ch == "%" then
				return 2
			end

			return 0
		end

		local function iconOf(token)
			local iconName = tostring(token or ""):match("^%{([%w_]+)%.png%}$")

			if not iconName then
				return nil
			end

			return getStatIcon(assets, iconName), iconName
		end

		local function iconAdvance(icon, iconName)
			if not icon then
				return 0
			end

			local trim = ICON_TRIM[iconName] or {
				r = 0,
				l = 0
			}

			return math.max(1, icon:getWidth() - (trim.l or 0) - (trim.r or 0)) + (iconName == "fire" and 2 or 4)
		end

		local function richWidth(f, text)
			text = tostring(text or "")

			local w = 0
			local pos = 1

			for s, token, e in text:gmatch("()(%{[%w_]+%.png%})()") do
				if pos < s then
					w = w + measureText(f, text:sub(pos, s - 1))
				end

				local icon, iconName = iconOf(token)

				w = w + (icon and iconAdvance(icon, iconName) or measureText(f, token))
				pos = e
			end

			if pos <= #text then
				w = w + measureText(f, text:sub(pos))
			end

			return w
		end

		local NO_BREAK_BEFORE = {
			["」"] = true,
			["…"] = true,
			["、"] = true,
			["。"] = true,
			["；"] = true,
			["："] = true,
			["？"] = true,
			["！"] = true,
			["．"] = true,
			["，"] = true,
			["〛"] = true,
			["〙"] = true,
			["〗"] = true,
			["〕"] = true,
			["』"] = true,
			["?"] = true,
			["》"] = true,
			["〉"] = true,
			["】"] = true,
			["｝"] = true,
			["］"] = true,
			["）"] = true,
			[";"] = true,
			["!"] = true,
			["."] = true,
			[","] = true,
			["}"] = true,
			["]"] = true,
			[":"] = true,
			[")"] = true
		}

		local function wrapRawText(f, text, maxW, emit)
			local utf8lib = nil

			if type(rawget(_G, "utf8")) == "table" and _G.utf8.codes and _G.utf8.char then
				utf8lib = _G.utf8
			else
				local ok, mod = pcall(require, "utf8")

				if ok and type(mod) == "table" then
					utf8lib = mod
				end
			end

			local hasUtf8 = type(utf8lib) == "table" and utf8lib.codes and utf8lib.char
			local cur = ""
			local lastWord = nil

			local function tryAdd(ch)
				local isSpace = ch:match("^%s+$") ~= nil

				if cur == "" and isSpace then
					return
				end

				if measureText(f, cur .. ch) <= maxW then
					cur = cur .. ch
				elseif cur ~= "" then
					if NO_BREAK_BEFORE[ch] then
						if not lastWord or lastWord:match("^%s+$") or cur:sub(1, #cur - #lastWord) == "" or not text:find("%S") then
							cur = cur .. ch
						else
							emit(cur:sub(1, #cur - #lastWord))

							cur = lastWord .. ch
						end
					else
						emit(cur)

						cur = isSpace and "" or ch
					end
				else
					emit(ch)

					cur = ""
				end

				lastWord = cur ~= "" and ch or nil
			end

			local function feed(str)
				if str == "" then
					return
				end

				if hasUtf8 then
					for _, code in utf8lib.codes(str) do
						tryAdd(utf8lib.char(code))
					end
				else
					for i = 1, #str do
						tryAdd(str:sub(i, i))
					end
				end
			end

			local pos = 1

			while pos <= #text do
				local s, e = text:find("%{[%w_]+%.png%}", pos)

				if s ~= pos then
					local stop = s and s - 1 or #text

					feed(text:sub(pos, stop))

					pos = stop + 1
				else
					local tail = text:sub(e + 1)
					local _, numEnd = tail:find("^%s*[%+%-]?%d[%d,%.]*")

					if numEnd then
						tryAdd(text:sub(s, e) .. tail:sub(1, numEnd))

						pos = e + numEnd + 1
					else
						tryAdd(text:sub(s, e))

						pos = e + 1
					end
				end
			end

			if cur ~= "" then
				emit(cur)
			end
		end

		local function wrapText(f, text, maxW)
			local lines = {}

			if not f or maxW <= 0 then
				lines[1] = tostring(text or "")

				return lines
			end

			if (text or "") == "" then
				lines[1] = ""

				return lines
			end

			text = tostring(text)

			local paragraphs = {}

			for para in (text .. "\n"):gmatch("(.-)\n") do
				paragraphs[#paragraphs + 1] = para
			end

			if #paragraphs == 0 then
				paragraphs = {
					text
				}
			end

			local function emit(line)
				lines[#lines + 1] = (line or ""):gsub("%s+$", "")
			end

			local function isIconToken(s)
				return tostring(s or ""):match("^%{[%w_]+%.png%}$") ~= nil
			end

			local function endsWithIcon(s)
				return tostring(s or ""):match("%{[%w_]+%.png%}$") ~= nil
			end

			local function startsWithNumber(s)
				return tostring(s or ""):match("^[%+%-]?%d") ~= nil or tostring(s or ""):match("^%d+%+$") ~= nil
			end

			local function isGluedPhrase(a, b, c)
				if not a or not b or not c or (c or "") == "" then
					return false
				end

				local joined = tostring(a) .. " " .. tostring(b)

				return joined == "받는 피해" or c == "Damage Taken" or c == "First attack" or c == "Last enemy" or c == "per fallen" or c == "wave end"
			end

			for _, para in ipairs(paragraphs) do
				if (para or "") == "" then
					emit("")
				elseif richWidth(f, para) <= maxW then
					emit(para)
				elseif para:find("%s") then
					local words = {}

					for word in para:gmatch("%S+") do
						words[#words + 1] = word
					end

					local curLine = ""
					local wi = 1

					while wi <= #words do
						local word = words[wi]

						if isGluedPhrase(words[wi], words[wi + 1], words[wi + 2]) then
							word = word .. " " .. words[wi + 1] .. " " .. words[wi + 2]
							wi = wi + 2
						elseif words[wi + 1] and (endsWithIcon(word) and startsWithNumber(words[wi + 1]) or startsWithNumber(word) and isIconToken(words[wi + 1])) then
							word = word .. " " .. words[wi + 1]
							wi = wi + 1
						end

						if curLine == "" then
							if richWidth(f, word) > maxW then
								wrapRawText(f, word, maxW, emit)

								curLine = ""
							else
								curLine = word
							end
						elseif richWidth(f, curLine .. " " .. word) > maxW then
							emit(curLine)

							if richWidth(f, word) > maxW then
								wrapRawText(f, word, maxW, emit)

								curLine = ""
							else
								curLine = word
							end
						else
							curLine = curLine .. " " .. word
						end

						wi = wi + 1
					end

					if curLine ~= "" then
						emit(curLine)
					end
				else
					wrapRawText(f, para, maxW, emit)
				end
			end

			-- Post-pass: pull leading no-break characters up to the previous line.
			local li = 2

			while li <= #lines do
				local ch = firstChar(lines[li] or "")

				while ch and NO_BREAK_BEFORE[ch] do
					lines[li - 1] = (lines[li - 1] or "") .. ch
					lines[li] = (lines[li] or ""):sub(#ch + 1)
					ch = firstChar(lines[li] or "")
				end

				if lines[li] == "" then
					table.remove(lines, li)
				else
					li = li + 1
				end
			end

			local mi = 1

			while mi < #lines do
				local curLine = lines[mi] or ""
				local nxt = lines[mi + 1] or ""
				local iconTok = curLine:match("(%{[%w_]+%.png%})%s*$")

				if not iconTok or not nxt:match("^[%+%-]?%d") then
					mi = mi + 1
				else
					local merged = curLine .. " " .. nxt:gsub("^%s+", "")
					local head = curLine:gsub("%s*%{[%w_]+%.png%}%s*$", "")

					if head ~= "" then
						lines[mi] = curLine
						lines[mi + 1] = merged
						mi = mi + 1
					else
						lines[mi + 1] = merged

						table.remove(lines, mi)
					end
				end
			end

			while #lines > 1 and lines[#lines] == "" do
				table.remove(lines)
			end

			if #lines == 0 then
				lines[1] = ""
			end

			return lines
		end

		sanitizeUtf8 = function (s)
			if tostring(s or "") == "" then
				return ""
			end

			s = tostring(s)

			local out = {}
			local i = 1
			local n = #s

			while i <= n do
				local b = s:byte(i)

				if not b then
					break
				end

				if b < 128 then
					out[#out + 1] = string.char(b)
					i = i + 1
				elseif b >= 194 and b <= 223 then
					local b2 = s:byte(i + 1)

					if b2 and b2 >= 128 and b2 <= 191 then
						out[#out + 1] = s:sub(i, i + 1)
						i = i + 2
					else
						out[#out + 1] = "?"
						i = i + 1
					end
				elseif b >= 224 and b <= 239 then
					local b2 = s:byte(i + 1)
					local b3 = s:byte(i + 2)
					local valid = b2 and b3 and b2 >= 128 and b2 <= 191 and b3 >= 128 and b3 <= 191

					if valid then
						if b == 224 and b2 < 160 then
							valid = false
						end

						if b == 237 and b2 > 159 then
							valid = false
						end
					end

					if not valid then
						out[#out + 1] = "?"
						i = i + 1
					else
						out[#out + 1] = s:sub(i, i + 2)
						i = i + 3
					end
				elseif b >= 240 and b <= 244 then
					local b2 = s:byte(i + 1)
					local b3 = s:byte(i + 2)
					local b4 = s:byte(i + 3)
					local valid = b2 and b3 and b4 and b2 >= 128 and b2 <= 191 and b3 >= 128 and b3 <= 191 and b4 >= 128 and b4 <= 191

					if valid then
						if b == 240 and b2 < 144 then
							valid = false
						end

						if b == 244 and b2 > 143 then
							valid = false
						end
					end

					if not valid then
						out[#out + 1] = "?"
						i = i + 1
					else
						out[#out + 1] = s:sub(i, i + 3)
						i = i + 4
					end
				else
					out[#out + 1] = "?"
					i = i + 1
				end
			end

			return table.concat(out)
		end

		local fullDesc = sanitizeUtf8(tostring(language.getImprintDesc(item.id, level, desc, lang) or ""):gsub("(%{[%w_]+%.png%})%s+([%+%-]?%d)", "%1%2"))
		local titleLines = nil

		if isRandomOption or isClassSkill then
			local maxTipW

			if isClassSkill then
				maxTipW = tonumber(inst.ui and inst.ui.classCard and inst.ui.classCard.classSkillTooltipWidth) or 160
			else
				maxTipW = tonumber(inst.ui and inst.ui.classCard and inst.ui.classCard.randomOptionTooltipWidth) or 120

				if lang == "ja" then
					maxTipW = maxTipW + 10
				end
			end

			local titleW

			titleLines, titleW = require("src.ui.widgets").text_fit.titleLines(fullDesc:match("^[^\n]*"), math.max(40, math.floor(maxTipW)) - pad * 2, function (s)
				return measureText(drawFont, s)
			end, {
				lang = lang
			})

			local naturalW = titleW or 0

			for para in (fullDesc:sub(#(fullDesc:match("^[^\n]*") or "") + 2) .. "\n"):gmatch("(.-)\n") do
				local w = richWidth(drawFont, para)

				if naturalW < w then
					naturalW = w
				end
			end

			local contentW = math.ceil(naturalW + pad * 2 + 2)

			if contentW < 40 then
				contentW = 40
			end

			if maxTipW < contentW then
				contentW = maxTipW
			end

			boxW = math.max(contentW, math.ceil((titleW or 0) + pad * 2))
		end

		local lines

		if titleLines then
			lines = {}

			for _, l in ipairs(titleLines) do
				lines[#lines + 1] = l
			end

			local rest = fullDesc:match("^[^\n]*\n(.*)$")

			if rest and rest:find("%S") then
				for _, l in ipairs(wrapText(drawFont, rest, boxW - pad * 2)) do
					lines[#lines + 1] = l
				end
			end
		else
			lines = wrapText(drawFont, fullDesc, boxW - pad * 2)
		end

		local lineStyles = {}
		local sepLine = nil

		if item.paragraphStyles then
			lines = {}

			local pIdx = 0

			for para in (fullDesc .. "\n"):gmatch("(.-)\n") do
				pIdx = pIdx + 1

				if item.paragraphStyles[pIdx] and item.paragraphStyles[pIdx].separator then
					sepLine = #lines + 1
				end

				local wrapped = pIdx == 1 and titleLines or wrapText(drawFont, para, boxW - pad * 2)

				for _, l in ipairs(wrapped) do
					lines[#lines + 1] = l
					lineStyles[#lines] = item.paragraphStyles[pIdx]
				end
			end
		end

		local titleCount = titleLines and #titleLines or 0
		local cooldown = item.cooldown and tonumber(item.cooldown)
		local cooldownLabel = item.cooldownLabel
		local textH = #lines * lineH + math.max(0, #lines - 1) * lineGap
		local titleSepExtra = titleCount > 0 and titleCount < #lines and lineGap + 1 or 0
		local sepExtra = sepLine and 7 + 1 + 4 - lineGap or 0
		local boxH = math.ceil(textH + topPad + bottomPad + 2 + ((cooldown or cooldownLabel) and 2 * lineGap + 1 + lineH or 0) + titleSepExtra + sepExtra)
		local gapY = 8
		local boxX = anchor.x + (anchor.previewUpgrade and 1 or 2)
		local boxY = anchor.y + anchor.h + 4
		local yOff = 0

		if isRandomOption or isClassSkill then
			boxX = anchor.x + anchor.w / 2 - boxW / 2
			yOff = isRandomOption and anchor and anchor.source == "imprint" and (tonumber(inst.ui and inst.ui.imprintPanel and inst.ui.imprintPanel.randomOption and inst.ui.imprintPanel.randomOption.tooltipOffsetY) or 0) or isRandomOption and (tonumber(inst.ui and inst.ui.classCard and inst.ui.classCard.randomOptionTooltipOffsetY) or 0) or anchor and anchor.source == "imprintSkill" and (tonumber(inst.ui and inst.ui.imprintPanel and inst.ui.imprintPanel.skillFrame and inst.ui.imprintPanel.skillFrame.tooltipOffsetY) or 0) or tonumber(inst.ui and inst.ui.classCard and inst.ui.classCard.classSkillTooltipOffsetY) or 0
		end

		if inst.ui.virtual.W < boxX + boxW then
			boxX = inst.ui.virtual.W - boxW
		end

		if boxX < 0 then
			boxX = 0
		end

		if inst.ui.virtual.H < boxY + boxH then
			boxY = anchor.y - boxH - 4
		end

		boxY = boxY - gapY

		if (isRandomOption or isClassSkill) and yOff ~= 0 then
			boxY = boxY + yOff
		end

		if inst.ui.virtual.H < boxY + boxH then
			boxY = inst.ui.virtual.H - boxH
		end

		if boxY < 0 then
			boxY = 0
		end

		local boxColor = {
			COLORS.boxFill[1],
			COLORS.boxFill[2],
			COLORS.boxFill[3],
			1
		}

		drawBox(inst, math.floor(boxX), math.floor(boxY) + risePx, boxW, boxH, boxColor, boxColor)

		local bodyColor = {
			0.9,
			0.9,
			0.9,
			1 * appearT
		}

		local function printSafe(text, x, y)
			if pcall(love.graphics.print, tostring(text or ""), x, y) then
				return true
			end

			return pcall(love.graphics.print, sanitizeUtf8(tostring(text or "")), x, y)
		end

		local function drawRichLine19(text, x, y, baseColor)
			local cursor = x

			local function drawSeg(seg, col)
				if seg == "" then
					return
				end

				local p = 1

				for s, e in seg:gmatch("()[%d%.%%]+()") do
					if p < s then
						local plain = seg:sub(p, s - 1)

						drawTaggedText(plain, cursor, col, appearT, function (t)
							return measureText(drawFont, t)
						end, function (t2, c2, px, a2)
							love.graphics.setColor(c2[1], c2[2], c2[3], (c2[4] or 1) * a2)
							love.graphics.print(t2, px, y)
						end)

						cursor = cursor + measureText(drawFont, plain)
					end

					local num = seg:sub(s, e - 1)
					local numColor = {
						0.35,
						0.85,
						1,
						appearT
					}

					drawTaggedText(num, cursor, numColor, appearT, function (t)
						return measureText(drawFont, t)
					end, function (t2, c2, px, a2)
						love.graphics.setColor(c2[1], c2[2], c2[3], (c2[4] or 1) * a2)
						love.graphics.print(t2, px, y)
					end)

					cursor = cursor + measureText(drawFont, num)
					p = e
				end

				if p <= #seg then
					local plain = seg:sub(p)

					drawTaggedText(plain, cursor, col, appearT, function (t)
						return measureText(drawFont, t)
					end, function (t2, c2, px, a2)
						love.graphics.setColor(c2[1], c2[2], c2[3], (c2[4] or 1) * a2)
						love.graphics.print(t2, px, y)
					end)

					cursor = cursor + measureText(drawFont, plain)
				end
			end

			local pos = 1

			for s, token, e in text:gmatch("()(%{[%w_]+%.png%})()") do
				if pos < s then
					drawSeg(text:sub(pos, s - 1), baseColor)
				end

				local icon, iconName = iconOf(token)

				if icon then
					love.graphics.setColor(1, 1, 1, appearT)
					love.graphics.draw(icon, cursor - ((ICON_TRIM[iconName] or {
						r = 0,
						l = 0
					}).l or 0), math.floor(y + (lineH - icon:getHeight()) * 0.5 + 0.5) + 1)

					cursor = cursor + iconAdvance(icon, iconName)
				else
					drawSeg(token, baseColor)
				end

				pos = e
			end

			if pos <= #text then
				drawSeg(text:sub(pos), baseColor)
			end
		end

		for i, lineText in ipairs(lines) do
			local lx = boxX + pad
			local extraY = titleLines and titleCount < i and titleSepExtra or 0

			if sepLine and sepLine <= i then
				extraY = extraY + sepExtra
			end

			local ly = boxY + topPad + (i - 1) * (lineH + lineGap) + extraY

			if i == sepLine then
				love.graphics.setColor(0.35, 0.35, 0.35, 0.8 * appearT)
				love.graphics.rectangle("fill", boxX + pad, ly - lineGap - 1, boxW - pad * 2, 1)
			end

			local lineColor = bodyColor

			if lineStyles[i] then
				local st = lineStyles[i]

				lineColor = {
					st.text[1],
					st.text[2],
					st.text[3],
					appearT
				}
			end

			if i <= titleCount then
				lineColor = {
					1,
					0.9,
					0.5,
					1 * appearT
				}
			end

			drawRichLine19(lineText, lx, ly, lineColor)
		end

		love.graphics.setColor(1, 1, 1, 1)

		if titleLines then
			love.graphics.setColor(0.35, 0.35, 0.35, 0.8 * appearT)
			love.graphics.rectangle("fill", boxX + pad, boxY + topPad + titleCount * (lineH + lineGap) + 1, boxW - pad * 2, 1)
		end

		if cooldownLabel then
			local rowY = boxY + topPad + textH + titleSepExtra + sepExtra + lineGap + 1

			love.graphics.setColor(0.35, 0.35, 0.35, 0.8 * appearT)
			love.graphics.rectangle("fill", boxX + pad, rowY, boxW - pad * 2, 1)
			love.graphics.setColor(0.89, 0.776, 0.353, 1 * appearT)
			printSafe(cooldownLabel, boxX + pad, rowY + lineGap)
			love.graphics.setColor(1, 1, 1, 1)
		elseif cooldown then
			local rowY = boxY + topPad + textH + titleSepExtra + sepExtra + lineGap + 1
			local rowY2 = rowY + lineGap

			love.graphics.setColor(0.35, 0.35, 0.35, 0.8 * appearT)
			love.graphics.rectangle("fill", boxX + pad, rowY, boxW - pad * 2, 1)

			local fmt = language.getText("cooldown_fmt", lang)

			if type(fmt) ~= "string" or fmt == "" or fmt == "cooldown_fmt" then
				fmt = "쿨타임 %d초"
			end

			local numStr = tostring(cooldown)
			local pre, post = fmt:match("^(.-)%%d(.*)$")

			if not pre then
				post = fmt
				pre = ""
			end

			local cx = boxX + pad

			love.graphics.setColor(0.55, 0.55, 0.55, 1 * appearT)
			printSafe(pre, cx, rowY2)

			cx = cx + measureText(drawFont, pre)

			love.graphics.setColor(0.35, 0.85, 1, 1 * appearT)
			printSafe(numStr, cx, rowY2)
			love.graphics.setColor(0.55, 0.55, 0.55, 1 * appearT)
			printSafe(post, cx + measureText(drawFont, numStr), rowY2)
			love.graphics.setColor(1, 1, 1, 1)
		end
	end

	local ICON_TRIM = {
		hp = {
			r = 1,
			l = 1
		},
		atk = {
			r = 1,
			l = 1
		},
		aspd = {
			r = 1,
			l = 2
		},
		dist = {
			r = 1,
			l = 1
		},
		spd = {
			r = 0,
			l = 1
		},
		essence = {
			r = 2,
			l = 2
		},
		gold = {
			r = 1,
			l = 1
		}
	}

	local function drawCollectionFactionTipProper(inst, factionId, anchor, count, lockedFlag)
		if not faction.isEnabled() then
			return
		end

		if not inst or not inst.ui or not factionId or not anchor then
			return
		end

		local lang = _G.currentGameLang or "ko"
		local name = faction.getName(factionId, lang)

		if not name or name == "" then
			return
		end

		local cfg = inst.ui.synergyWindow and inst.ui.synergyWindow.tooltip or {}
		local reveal, rise = inst:iconTooltipReveal("faction", tostring(anchor.source) .. "|" .. tostring(factionId) .. "|effects", lockedFlag and 0 or math.max(0, tonumber(cfg.hoverDelay) or 0.15))

		if reveal <= 0 then
			return
		end

		local isCollection = anchor.source == "collection"
		local synergy = faction.getSynergyTooltip(factionId, count)
		local thresholds = faction.getThresholds(factionId) or {
			2,
			4,
			6
		}
		local maxThreshold = thresholds[#thresholds]
		local cur = math.max(0, math.min(maxThreshold, math.floor(tonumber(count) or 0)))
		local activeTier, nextTier = nil, nil

		for _, t in ipairs(thresholds) do
			if t <= cur then
				activeTier = t
			else
				nextTier = nextTier or t
			end
		end

		local function fmtText(key, ...)
			local first = ...

			local ok, res = pcall(string.format, language.getText(key, lang), ...)

			if ok then
				return res
			end

			return tostring(first)
		end

		local countText = fmtText("synergy.tooltip.count_fmt", string.format("%d/%d", cur, nextTier or maxThreshold))
		local font = inst.ui.font or love.graphics.getFont()
		local prevFont = love.graphics.getFont()
		local fallbackFont = type(rawget(_G, "getChineseLatinFallbackFont")) == "function" and _G.getChineseLatinFallbackFont(font) or nil

		if font then
			love.graphics.setFont(font)
		end

		local lineH = math.max(font and font:getHeight() or 12, fallbackFont and fallbackFont:getHeight() or 0)
		local padX = 7
		local padY = 6
		local descGap = math.max(0, tonumber(cfg.descriptionLineGap) or 3)
		local effectGap = math.max(0, tonumber(cfg.effectDescriptionGap) or 6)
		local factionColor = (cfg.factionTextColors or {})[factionId] or {
			1,
			0.86,
			0.42,
			1
		}
		local rows = {
			{
				text = name,
				color = {
					1,
					0.9,
					0.5,
					1
				}
			},
			{
				separator = true,
				gap = math.max(0, tonumber(cfg.headerSeparatorGap) or 5)
			},
			{
				gap = 4,
				text = countText,
				color = {
					1,
					1,
					1,
					1
				}
			}
		}

		if isCollection then
			table.remove(rows, 3)
		end

		if synergy then
			rows[#rows + 1] = {
				gap = 8,
				text = synergy.effectName,
				color = {
					1,
					0.94,
					0.78,
					1
				}
			}
			rows[#rows + 1] = {
				text = synergy.condition,
				color = {
					0.76,
					0.76,
					0.76,
					1
				},
				highlightText = name,
				highlightColor = factionColor,
				gap = effectGap
			}

			for i, tier in ipairs(synergy.tiers or {}) do
				local tierColor = {
					0.43,
					0.43,
					0.43,
					1
				}

				if isCollection then
					tierColor = {
						1,
						1,
						1,
						1
					}
				end

				if tier.required == activeTier then
					tierColor = {
						1,
						0.82,
						0.3,
						1
					}
				elseif tier.required == nextTier then
					tierColor = {
						1,
						1,
						1,
						1
					}
				end

				rows[#rows + 1] = {
					columnLabel = fmtText("synergy.tooltip.count_fmt", tostring(tier.required)),
					columnValue = tier.value,
					color = tierColor,
					gap = i == 1 and 8 or 3
				}
			end

			if synergy.footer and synergy.footer ~= "" then
				rows[#rows + 1] = {
					gap = 7,
					text = synergy.footer,
					color = {
						0.65,
						0.65,
						0.65,
						1
					}
				}
			end
		end

		local assets = inst.battlefield and inst.battlefield.assets

		local function measure(text)
			text = tostring(text or "")

			if type(rawget(_G, "measureChineseMixedTextWidth")) == "function" then
				local ok, w = pcall(_G.measureChineseMixedTextWidth, text, font)

				if ok and type(w) == "number" then
					return w
				end
			end

			if not font then
				return 0
			end

			local ok, w = pcall(font.getWidth, font, text)

			return ok and tonumber(w) or 0
		end

		local function iconOf(token)
			local iconName = tostring(token or ""):match("^%{([%w_]+)%.png%}$")

			if not iconName then
				return nil
			end

			return getStatIcon(assets, iconName), iconName
		end

		local function iconAdvance(icon, iconName)
			if not icon then
				return 0
			end

			local trim = ICON_TRIM[iconName] or {
				r = 0,
				l = 0
			}

			-- [?] trailing advance for non-fire icons (4 assumed).
			return math.max(1, icon:getWidth() - (trim.l or 0) - (trim.r or 0)) + (iconName == "fire" and 2 or 4)
		end

		local function splitLines(text)
			local lines = {}

			for line in (tostring(text or "") .. "\n"):gmatch("(.-)\n") do
				lines[#lines + 1] = line
			end

			if #lines == 0 then
				lines[1] = ""
			end

			return lines
		end

		local function richWidth(text)
			text = tostring(text or "")

			local w = 0
			local pos = 1

			for s, token, e in text:gmatch("()(%{[%w_]+%.png%})()") do
				if pos < s then
					w = w + measure(text:sub(pos, s - 1))
				end

				local icon, iconName = iconOf(token)

				w = w + (icon and iconAdvance(icon, iconName) or measure(token))
				pos = e
			end

			if pos <= #text then
				w = w + measure(text:sub(pos))
			end

			return w
		end

		local function maxRichWidth(text)
			local m = 0

			for _, line in ipairs(splitLines(text)) do
				m = math.max(m, richWidth(line))
			end

			return m
		end

		local function drawRichLine(text, x, y, color, highlightText, highlightColor)
			text = tostring(text or "")
			color = color or {
				1,
				1,
				1,
				1
			}

			local cursor = x
			local pos = 1

			local function drawSeg(seg, col)
				if seg == "" then
					return
				end

				col = col or color

				love.graphics.setColor(col[1], col[2], col[3], col[4] or 1)
				love.graphics.print(seg, cursor, y)

				cursor = cursor + measure(seg)
			end

			local function drawSegHL(seg)
				if seg == "" then
					return
				end

				if not highlightText or highlightText == "" or not highlightColor then
					drawSeg(seg, color)

					return
				end

				local p = 1

				while p <= #seg do
					local s, e = seg:find(highlightText, p, true)

					if not s then
						drawSeg(seg:sub(p), color)

						break
					end

					if p < s then
						drawSeg(seg:sub(p, s - 1), color)
					end

					drawSeg(seg:sub(s, e), highlightColor)

					p = e + 1
				end
			end

			for s, token, e in text:gmatch("()(%{[%w_]+%.png%})()") do
				if pos < s then
					drawSegHL(text:sub(pos, s - 1))
				end

				local icon, iconName = iconOf(token)

				if not icon then
					drawSegHL(token)
				else
					love.graphics.setColor(1, 1, 1, color[4] or 1)
					love.graphics.draw(icon, cursor - ((ICON_TRIM[iconName] or {
						r = 0,
						l = 0
					}).l or 0), math.floor(y + (lineH - icon:getHeight()) * 0.5 + 0.5) + 1)

					cursor = cursor + iconAdvance(icon, iconName)
				end

				pos = e
			end

			if pos <= #text then
				drawSegHL(text:sub(pos))
			end
		end

		local colLabelW = 0
		local totalW = 0
		local colGap = 8

		for _, row in ipairs(rows) do
			if row.columnLabel then
				colLabelW = math.max(colLabelW, maxRichWidth(row.columnLabel))
			end
		end

		local curY = padY

		for _, row in ipairs(rows) do
			curY = curY + (row.gap or 0)
			row.drawY = curY

			if row.separator then
				curY = curY + 1
			elseif row.columnLabel then
				totalW = math.max(totalW, colLabelW + colGap + maxRichWidth(row.columnValue))
				curY = curY + lineH
			else
				row.textLines = splitLines(row.text)
				totalW = math.max(totalW, maxRichWidth(row.text))
				curY = curY + #row.textLines * lineH + math.max(0, #row.textLines - 1) * descGap
			end
		end

		local boxW = math.ceil(totalW + padX * 2)
		local boxH = math.ceil(curY + padY)
		local sideGap = 4
		local boxX = anchor.x - boxW - sideGap

		if boxX < 0 then
			boxX = anchor.x + anchor.w + sideGap
		end

		boxX = math.floor(math.max(0, math.min(boxX, inst.ui.virtual.W - boxW)))

		local boxY = math.floor(math.max(0, math.min(anchor.y + anchor.h * 0.5 - boxH * 0.5 + rise, inst.ui.virtual.H - boxH)))

		drawBox(inst, boxX, boxY, boxW, boxH, {
			COLORS.boxFill[1],
			COLORS.boxFill[2],
			COLORS.boxFill[3],
			0.98 * reveal
		}, nil)

		for _, row in ipairs(rows) do
			if not row.separator then
				local rowColor = row.color or {
					1,
					1,
					1,
					1
				}
				local colorA = {
					rowColor[1],
					rowColor[2],
					rowColor[3],
					(rowColor[4] or 1) * reveal
				}

				if row.columnLabel then
					drawRichLine(row.columnLabel, boxX + padX + colLabelW - maxRichWidth(row.columnLabel), boxY + row.drawY - 1, colorA)
					drawRichLine(row.columnValue, boxX + padX + colLabelW + colGap, boxY + row.drawY - 1, colorA)
				else
					local hlColor = row.highlightColor and {
						row.highlightColor[1],
						row.highlightColor[2],
						row.highlightColor[3],
						(row.highlightColor[4] or 1) * reveal
					} or nil

					for i, line in ipairs(row.textLines or {
						row.text
					}) do
						drawRichLine(line, boxX + padX, boxY + row.drawY - 1 + (i - 1) * (lineH + descGap), colorA, row.highlightText, hlColor)
					end
				end
			else
				love.graphics.setColor(0.35, 0.35, 0.35, 0.9 * reveal)
				love.graphics.rectangle("fill", boxX + padX, boxY + row.drawY, boxW - padX * 2, 1)
			end
		end

		if prevFont then
			love.graphics.setFont(prevFont)
		end

		love.graphics.setColor(1, 1, 1, 1)
	end

	local function drawCollectionTipImpl(inst, factionId, anchor, count, lockedFlag)
		if not faction.isEnabled() then
			return
		end

		if not inst or not inst.ui or not factionId or not anchor then
			return
		end

		if anchor.source == "synergyFaction" then
			return drawCollectionFactionTipProper(inst, factionId, anchor, count)
		end

		local expanded = inst._expandedFactionTooltip

		if not lockedFlag and expanded and expanded.factionId == factionId and expanded.anchor.source == anchor.source then
			expanded.anchor = anchor

			return drawCollectionFactionTipProper(inst, factionId, anchor, faction.countUniqueTypes(expanded.battlefield and expanded.battlefield.rosterUnits or {})[factionId], true)
		end

		local lang = _G.currentGameLang or "ko"
		local nameKey = "faction." .. tostring(factionId)
		local name = language.getText(nameKey, lang)

		if not name or name == nameKey or name == "" then
			return
		end

		local reveal, rise = inst:iconTooltipReveal("faction", tostring(anchor.source) .. "|" .. tostring(factionId) .. (lockedFlag and "|locked" or "|name"))

		if reveal <= 0 then
			return
		end

		local font = inst.ui.font or love.graphics.getFont()
		local prevFont = love.graphics.getFont()
		local fallbackFont = type(rawget(_G, "getChineseLatinFallbackFont")) == "function" and _G.getChineseLatinFallbackFont(font) or nil

		if font then
			love.graphics.setFont(font)
		end

		local measureGlobal = rawget(_G, "measureChineseMixedTextWidth")

		local function measure(text)
			local w = 0

			if type(measureGlobal) == "function" then
				local ok, v = pcall(measureGlobal, text, font)

				if ok and type(v) == "number" then
					w = v
				end
			end

			if w == 0 and font then
				local ok, v = pcall(font.getWidth, font, text)

				if ok and type(v) == "number" then
					w = v
				end
			end

			return w
		end

		local hint = lockedFlag and language.getText("faction_locked_upgrade_hint", lang) or nil
		local padX = 6
		local topPad = 4
		local fontH = math.max(font and font:getHeight() or 12, fallbackFont and fallbackFont:getHeight() or 0)
		local boxW = math.ceil(math.max(measure(name), hint and measure(hint) or 0) + padX * 2)
		local boxH = math.ceil(fontH + (hint and fontH + 1 + 4 or 0) + topPad * 2)
		local boxX = anchor.x + anchor.w * 0.5 - boxW * 0.5
		local boxY = anchor.y - boxH

		if inst.ui.virtual.W < boxX + boxW then
			boxX = inst.ui.virtual.W - boxW
		end

		if boxX < 0 then
			boxX = 0
		end

		if boxY < 0 then
			boxY = anchor.y + anchor.h + 4
		end

		if inst.ui.virtual.H < boxY + rise + boxH then
			boxY = inst.ui.virtual.H - boxH
		end

		boxY = math.floor(boxY)
		boxX = math.floor(boxX)

		drawBox(inst, boxX, boxY, boxW, boxH, {
			COLORS.boxFill[1],
			COLORS.boxFill[2],
			COLORS.boxFill[3],
			0.98 * reveal
		}, nil)
		love.graphics.setColor(1, 0.9, 0.5, reveal)
		love.graphics.print(name, boxX + padX, boxY + topPad - 1)

		if hint then
			love.graphics.setColor(0.95, 0.9, 0.78, reveal)
			love.graphics.print(hint, boxX + padX, boxY + topPad - 1 + fontH + 4)
		end

		if prevFont then
			love.graphics.setFont(prevFont)
		end

		love.graphics.setColor(1, 1, 1, 1)
	end

	local function drawRandomOptionTip(inst, option, anchor, sym)
		if not option or not anchor then
			return
		end

		local lang = _G.currentGameLang or "ko"
		local effect = language.getRandomOptionEffect(option.id, option.effect or option.desc or "", lang, option)

		if option.variant then
			effect = language.applyRandomOptionVariant(effect, option.variant)
		end

		local name = language.getImprintName(option.id, option.name or "Random Option", lang)

		drawCustomTip(inst, {
			level = 1,
			id = "randomOption_" .. tostring(option.id or option.name or ""),
			name = name,
			desc = effect ~= "" and name .. "\n" .. effect or name,
			paragraphStyles = tostring(option.id) == "24" and {
				[3] = {
					separator = true,
					text = {
						0.72,
						0.84,
						0.65
					}
				},
				[4] = {
					text = {
						0.62,
						0.7,
						0.78
					}
				}
			} or nil
		}, {
			previewUpgrade = false,
			x = anchor.x,
			y = anchor.y,
			w = anchor.w,
			h = anchor.h,
			index = anchor.index,
			source = anchor.source
		})
	end

	local function drawClassSkillTip(inst, skill, anchor)
		if not skill or not anchor then
			return
		end

		local lang = _G.currentGameLang or "ko"
		local desc = tostring(language.getSkillDesc(skill.id, skill.desc, lang) or "")
		local name = tostring(language.getSkillName(skill.id, skill.name, lang) or "")

		if name == "" and desc == "" then
			return
		end

		if name == "" then
			name = language.getText("skill_label", lang)
		end

		local cooldown = skill.cooldown and tonumber(skill.cooldown)

		if cooldown and cooldown <= 0 then
			cooldown = nil
		end

		drawCustomTip(inst, {
			level = 1,
			id = "classSkill_" .. name,
			name = name,
			desc = desc == "" and name or name .. "\n" .. desc,
			cooldown = cooldown,
			cooldownLabel = skill.cooldown == "passive" and language.getText("passive_label", lang) or nil
		}, {
			previewUpgrade = false,
			x = anchor.x,
			y = anchor.y,
			w = anchor.w,
			h = anchor.h,
			index = anchor.index,
			source = anchor.source or "classSkill"
		})
	end

	self = {
		mouseY = 0,
		mouseX = 0,
		time = 0,
		_outlineDrawnThisFrame = false,
		crossT = 0,
		locked = false,
		fade = 0,
		hideT = 0,
		hoverT = 0,
		state = "IDLE",
		ui = ui,

		-- 释放缓存的画布与着色器
		releaseResources = function (self)
			if self._titleMaskCanvas then
				pcall(self._titleMaskCanvas.release, self._titleMaskCanvas)
			end

			if self._outlineShader then
				pcall(self._outlineShader.release, self._outlineShader)
			end

			if self._innerOutlineShader then
				pcall(self._innerOutlineShader.release, self._innerOutlineShader)
			end

			self._titleMaskCanvas = nil
			self._titleMaskCache = nil
			self._outlineShader = nil
			self._innerOutlineShader = nil
			self.cache = nil
			self.crossPrevLayout = nil
			self.crossPrevInfo = nil
		end,

		-- 右键点击阵营图标时展开阵营提示；命中返回 true
		factionMousepressed = function (self, x, y, button, bfOverride)
			local ui = self.ui or _G.ui
			local bf = bfOverride or self.battlefield

			if button ~= 2 or not bf or not faction.isEnabled() or ui and ui.pauseOverlayState and ui.pauseOverlayState.active then
				return false
			end

			local selection = bf.classSelect
			local hovered = selection and selection._hoveredFaction or (imprint and imprint._hoveredFaction)
			local anchor = hovered and (hovered.locked and false or hovered.anchor)

			if not anchor then
				return false
			end

			if x < anchor.x or x > anchor.x + anchor.w or y < anchor.y or y > anchor.y + anchor.h then
				return false
			end

			self._expandedFactionTooltip = {
				factionId = hovered.factionId,
				anchor = anchor,
				battlefield = bf,
				selection = selection
			}

			return true
		end,

		-- 把当前悬停单位钉住为锁定目标
		pinHoveredUnit = function (self, uiArg, candArg)
			local cand = candArg or self.candidate

			if uiArg.absorbMode and cand and cand.ref then
				local def = getImprintDefFromUnit(cand.ref)

				if def then
					imprint.showBattlefieldPreview(def)
				else
					imprint.hideBattlefieldPreview()
				end
			end

			if self.locked and self.target and cand and cand.ref and self.target.ref and cand.ref == self.target.ref then
				return true
			end

			if cand and cand.ref then
				self.locked = true
				self.target = cand
				self.lockedTarget = cand
				self.state = "VISIBLE"
				self.fade = 1
				self.pinSide = nil

				return true
			end

			return self.locked == true
		end,

		mousereleased = function (self, x, y, button)
			if button ~= 2 then
				return false
			end

			if isMenuPhase() then
				self._macRightPress = nil

				return false
			end

			local press = self._macRightPress

			self._macRightPress = nil

			if not press then
				return false
			end

			local battlefield = self.battlefield

			if not battlefield then
				return false
			end

			local ui = self.ui or _G.ui

			if ui and ui.pauseOverlayState and ui.pauseOverlayState.active then
				return false
			end

			if battlefield.imprintModal and battlefield.imprintModal.active then
				return true
			end

			if self._heldRef or love.mouse and love.mouse.isDown and love.mouse.isDown(1) then
				return true
			end

			if math.abs(x - press.x) + math.abs(y - press.y) > 6 then
				return true
			end

			if press.cand and press.cand.ref and press.mode == battlefield.mode then
				if press.cand.ref.alive == false or press.cand.ref.dying == true then
					return true
				end

				return self:pinHoveredUnit(battlefield, press.cand)
			end

			if press.ref and (not self.candidate or self.candidate.ref ~= press.ref) then
				return true
			end

			return self:pinHoveredUnit(battlefield)
		end,

		mousepressed = function (self, x, y, button)
			if isMenuPhase() then
				return false
			end

			local ui = self.ui or _G.ui

			if ui and ui.pauseOverlayState and ui.pauseOverlayState.active then
				return false
			end

			local battlefield = self.battlefield

			if not battlefield then
				return false
			end

			if self:factionMousepressed(x, y, button, battlefield) then
				return true
			end

			if button == 2 then
				if battlefield.imprintModal and battlefield.imprintModal.active then
					return true
				end

				if imprint and imprint.isPanelHovered and imprint.isPanelHovered(x, y) then
					return true
				end

				local controller = rawget(_G, "Controller")

				if isMac() and (not controller or not controller.isSynthesizing or not controller.isSynthesizing()) then
					self._macRightPress = nil

					if not self.candidate or not self.candidate.ref then
						return self:pinHoveredUnit(battlefield)
					end

					if controller and controller.rightClickPin == false and (type(package.loaded["src.ui.tutorial"]) ~= "table" or not package.loaded["src.ui.tutorial"].isImprintInspectStep or not package.loaded["src.ui.tutorial"].isImprintInspectStep()) then
						return true
					end

					if self._heldRef or love.mouse and love.mouse.isDown and love.mouse.isDown(1) then
						return true
					end

					self._macRightPress = {
						x = x,
						y = y,
						ref = self.candidate and self.candidate.ref or nil,
						cand = self.candidate,
						mode = battlefield.mode
					}

					return true
				end

				return self:pinHoveredUnit(battlefield)
			end

			if button ~= 1 then
				return false
			end

			local lockHitUnit = not (battlefield.imprintModal and battlefield.imprintModal.active) and imprint and imprint.absorbLockHitTest and imprint.absorbLockHitTest(x, y)

			if lockHitUnit then
				lockHitUnit.absorbLocked = lockHitUnit.absorbLocked ~= true

				if imprint._absorbLockDisplayUnit and imprint._absorbLockDisplayUnit ~= lockHitUnit then
					imprint._absorbLockDisplayUnit.absorbLocked = lockHitUnit.absorbLocked
				end

				return true
			end

			if imprint and imprint.isHoldActive and imprint.isHoldActive() and not (battlefield.imprintModal and battlefield.imprintModal.active) and imprint.cancelHold then
				imprint.cancelHold()
			end

			if self.locked and self.target and not (battlefield.imprintModal and battlefield.imprintModal.active) then
				local sameTarget = self.candidate and self.candidate.ref and self.target.ref and self.candidate.ref == self.target.ref
				local hitPanel = false

				if not sameTarget and imprint then
					if imprint.hitTest and imprint.hitTest(x, y) then
						hitPanel = true
					elseif imprint.absorbLvHitTest and imprint.absorbLvHitTest(x, y) then
						hitPanel = true
					elseif imprint.absorbLockHitTest and imprint.absorbLockHitTest(x, y) then
						hitPanel = true
					elseif imprint.isPanelHovered and imprint.isPanelHovered(x, y) then
						hitPanel = true
					end
				end

				if not sameTarget and not hitPanel then
					self:toggleLock()
				end
			end

			if battlefield.imprintModal and battlefield.imprintModal.active then
				if ui and ui.pauseOverlayState and ui.pauseOverlayState.active then
					return false
				end

				local hudHit = imprint and imprint.hudHitTest and imprint.hudHitTest(x, y)

				if hudHit and hudHit.kind == "cancel" then
					local tutorial = rawget(_G, "Tutorial")

					if tutorial and tutorial.requiresAbsorbConfirmOnly and tutorial.requiresAbsorbConfirmOnly() then
						return true
					end

					if imprint.triggerCancel then
						imprint.triggerCancel()
					else
						battlefield._imprintModalResolve = nil
						battlefield.imprintModal = nil
					end

					return true
				end

				local modalHit = imprint and imprint.modalHitTest and imprint.modalHitTest(x, y)

				if modalHit then
					local tutorial = rawget(_G, "Tutorial")

					if tutorial and tutorial.requiresAbsorbConfirmOnly and tutorial.requiresAbsorbConfirmOnly() and modalHit.kind ~= "confirm" and modalHit.kind ~= "insert" then
						return true
					end

					local modal = battlefield.imprintModal
					local absorber = modal and modal.absorber
					local victim = modal and modal.victim
					local maxSlots = tonumber(modal and modal.maxSlots) or 1

					if modalHit.kind == "confirm" then
						battlefield._imprintModalResolve = {
							action = "confirm",
							absorber = absorber,
							victim = victim
						}
						battlefield.imprintModal = nil

						if victim and battlefield.dropRoster then
							battlefield.dropRoster(battlefield, victim)
						end

						return true
					elseif modalHit.kind == "upgrade" then
						if imprint and imprint.triggerUpgrade then
							imprint.triggerUpgrade(modalHit.slot)
						else
							battlefield._imprintModalResolve = {
								action = "confirm",
								absorber = absorber,
								victim = victim,
								slot = tonumber(modalHit.slot) or 1
							}
							battlefield.imprintModal = nil

							if victim and battlefield.dropRoster then
								battlefield.dropRoster(battlefield, victim)
							end
						end

						return true
					elseif modalHit.kind == "absorbAll" then
						require("src.game.combat").mass_absorb.press(battlefield)

						return true
					elseif modalHit.kind == "convert" then
						if imprint and imprint.triggerConvert then
							imprint.triggerConvert()
						else
							battlefield._imprintModalResolve = {
								action = "convert",
								absorber = absorber,
								victim = victim
							}
							battlefield.imprintModal = nil

							if victim and battlefield.dropRoster then
								battlefield.dropRoster(battlefield, victim)
							end
						end

						return true
					elseif modalHit.kind == "replace" or modalHit.kind == "insert" then
						if imprint and imprint.triggerConfirm and modalHit.kind == "insert" then
							imprint.triggerConfirm(modalHit.slot, modalHit.kind)
						elseif imprint and imprint.triggerChange and modalHit.kind == "replace" then
							imprint.triggerChange(modalHit.slot)
						else
							local slotIdx = tonumber(modalHit.slot) or 1

							if slotIdx < 1 then
								slotIdx = 1
							end

							if maxSlots < slotIdx then
								slotIdx = maxSlots
							end

							battlefield._imprintModalResolve = {
								absorber = absorber,
								victim = victim,
								action = modalHit.kind,
								slot = slotIdx
							}
							battlefield.imprintModal = nil

							if victim and battlefield.dropRoster then
								battlefield.dropRoster(battlefield, victim)
							end
						end

						return true
					end
				end

				return true
			end

			return false
		end,

		-- 切换锁定状态
		toggleLock = function (self)
			self.locked = not self.locked

			if self.locked and self.candidate then
				if self.target == nil then
					self.target = self.candidate
				end

				self.lockedTarget = self.target
				self.state = "VISIBLE"
				self.fade = 1
				self.pinSide = nil
			elseif not self.locked then
				self.lockedTarget = nil
				self.state = "IDLE"
				self.fade = 0
				self.target = nil
				self.pinSide = nil
			end
		end,

		probeUnit = function (_, battlefield, mx, my)
			return probeUnitCore(battlefield, mx, my, nil)
		end,

		update = function (self, dt, mx, my, battlefield)
			self.time = self.time + dt
			self.mouseX = pfloor(mx)
			self.mouseY = pfloor(my)
			self.battlefield = battlefield

			if battlefield and battlefield.awakeningModal then
				self.locked = false
				self.state = "IDLE"
				self.fade = 0
				self.hoverT = 0
				self.hideT = 0
				self.target = nil
				self.lockedTarget = nil
				self.candidate = nil
				self.cache = nil
				self._predActive = false
				self._predSrcSym = nil
				self._predTarget = nil
				self._predTargetSym = nil
				self._heldRef = nil
				self._heldSym = nil
				self.crossPrevLayout = nil
				self.crossPrevInfo = nil
				self.crossT = 0
				self._expandedFactionTooltip = nil

				return
			end

			if self._expandedFactionTooltip then
				local expanded = self._expandedFactionTooltip
				local anchor = expanded.anchor
				local hovered = nil

				if battlefield and battlefield.classSelect then
					hovered = battlefield.classSelect._hoveredFaction
				elseif imprint then
					hovered = imprint._hoveredFaction
				end

				if battlefield ~= expanded.battlefield or (battlefield and battlefield.classSelect) ~= expanded.selection or not hovered or hovered.factionId ~= expanded.factionId or mx < anchor.x or mx > anchor.x + anchor.w or my < anchor.y or my > anchor.y + anchor.h then
					self._expandedFactionTooltip = nil
				end
			end

			local heldRef, heldSym = nil, nil

			if battlefield and battlefield.rosterUnits and battlefield.rosterSymbols then
				for idx, u in ipairs(battlefield.rosterUnits) do
					if u and u._held then
						heldRef = u
						heldSym = battlefield.rosterSymbols[idx]

						break
					end
				end
			end

			if battlefield and battlefield._guardianGolemPreview and battlefield._guardianGolemPreview._held then
				heldRef = battlefield._guardianGolemPreview
				heldSym = heldRef.sym
			end

			self._heldRef = heldRef
			self._heldSym = heldSym

			if battlefield and battlefield.imprintModal and battlefield.imprintModal.active then
				if imprint and imprint._cancelTriggered then
					imprint._cancelTriggered = false
					battlefield._imprintModalResolve = nil
					battlefield.imprintModal = nil
				end

				if battlefield._absorbHold then
					local rect = imprint and imprint._absorbAllRect
					local held = love.mouse.isDown(1) and rect and rect.x <= mx and mx <= rect.x + rect.w and rect.y <= my and my <= rect.y + rect.h

					if battlefield._absorbHold.byPad then
						held = _G.Controller and _G.Controller.padHeld("absorb")
					end

					if battlefield._absorbHold.byKey then
						held = love.keyboard and love.keyboard.isDown(battlefield._absorbHold.byKey) or false
					end

					require("src.game.combat").mass_absorb.update(battlefield, dt, held)
				end

				if battlefield.imprintModal and (battlefield._absorbHold or battlefield.imprintModal.veilLift) then
					require("src.game.combat").mass_absorb.easeVeil(battlefield, dt)
				end

				if imprint and imprint._convertTriggered then
					local modal = battlefield.imprintModal
					local absorber = modal and modal.absorber
					local victim = modal and modal.victim

					imprint._convertTriggered = false
					battlefield._imprintModalResolve = {
						action = "convert",
						absorber = absorber,
						victim = victim
					}
					battlefield.imprintModal = nil

					if victim and battlefield.dropRoster then
						battlefield.dropRoster(battlefield, victim)
					end
				end

				if imprint and imprint._upgradeTriggered then
					local slot = imprint._upgradeSlot or 1
					local modal = battlefield.imprintModal
					local absorber = modal and modal.absorber
					local victim = modal and modal.victim

					imprint._upgradeTriggered = false
					imprint._upgradeSlot = nil
					battlefield._imprintModalResolve = {
						action = "confirm",
						absorber = absorber,
						victim = victim,
						slot = slot
					}
					battlefield.imprintModal = nil

					if victim and battlefield.dropRoster then
						battlefield.dropRoster(battlefield, victim)
					end
				end

				if imprint and imprint._confirmTriggered then
					local slot = imprint._confirmSlot or 1
					local action = imprint._confirmAction or "insert"
					local modal = battlefield.imprintModal
					local absorber = modal and modal.absorber
					local victim = modal and modal.victim

					imprint._confirmTriggered = false
					imprint._confirmSlot = nil
					imprint._confirmAction = nil
					battlefield._imprintModalResolve = {
						absorber = absorber,
						victim = victim,
						action = action,
						slot = slot
					}
					battlefield.imprintModal = nil

					if victim and battlefield.dropRoster then
						battlefield.dropRoster(battlefield, victim)
					end
				end

				if imprint and imprint._changeTriggered then
					local slot = imprint._changeSlot or 1
					local modal = battlefield.imprintModal
					local absorber = modal and modal.absorber
					local victim = modal and modal.victim

					imprint._changeTriggered = false
					imprint._changeSlot = nil
					battlefield._imprintModalResolve = {
						action = "replace",
						absorber = absorber,
						victim = victim,
						slot = slot
					}
					battlefield.imprintModal = nil

					if victim and battlefield.dropRoster then
						battlefield.dropRoster(battlefield, victim)
					end
				end
			end

			local newMode = battlefield and battlefield.mode or nil

			if self._lastMode ~= newMode then
				local oldMode = self._lastMode

				self._lastMode = newMode

				local kept = false

				if self.locked and self.target and self.target.ref then
					if oldMode ~= "battle" and newMode == "battle" then
						if self.target.kind == "roster" then
							local ally = self.target.ref.allyRef

							if not ally and battlefield.allies then
								local rosterIdx = nil

								if battlefield.rosterUnits then
									for idx, u in ipairs(battlefield.rosterUnits) do
										if u == self.target.ref then
											rosterIdx = idx

											break
										end
									end
								end

								if rosterIdx then
									for _, a in ipairs(battlefield.allies) do
										if a.rosterIndex == rosterIdx then
											ally = a

											break
										end
									end
								end
							end

							if ally then
								self.target = {
									kind = "ally",
									ref = ally,
									sym = self.target.sym,
									x = ally.x,
									y = ally.y
								}
								self.lockedTarget = self.target
								kept = true
							end
						end
					elseif oldMode == "battle" and newMode ~= "battle" then
						kept = false
					end
				end

				if not kept then
					self.locked = false
					self.target = nil
					self.lockedTarget = nil
					self.state = "IDLE"
					self.fade = 0
				end

				self.candidate = nil
				self._predActive = false
				self._predTarget = nil
				self._predTargetSym = nil
				self._heldRef = nil
				self._heldSym = nil
				self.crossPrevLayout = nil
				self.crossPrevInfo = nil
				self.crossT = 0
			end

			if self.crossT and self.crossPrevLayout then
				self.crossT = self.crossT + dt

				if 0.08 <= self.crossT then
					self.crossPrevLayout = nil
					self.crossPrevInfo = nil
					self.crossT = 0
				end
			end

			if battlefield and (battlefield.gameOver or battlefield.victoryPending and battlefield.victoryPending.active or battlefield.imprintModal and battlefield.imprintModal.active) or ui and ui.pauseOverlayState and ui.pauseOverlayState.active then
				local dpsTarget = battlefield and battlefield.gameOver and ui and ui._dpsHoverTarget

				if dpsTarget and require("src.game.combat").battle_results.isRosterUnit(dpsTarget.ref) then
					local ref = dpsTarget.ref
					local newTarget = {
						kind = dpsTarget.kind or "roster",
						ref = ref,
						sym = dpsTarget.sym or ref.sym,
						x = dpsTarget.x or self.mouseX,
						y = dpsTarget.y or self.mouseY
					}

					if not self.target or self.target.ref ~= ref or self.target.kind ~= newTarget.kind then
						self.target = newTarget
						self.pinSide = nil
					else
						self.target.x = newTarget.x
						self.target.y = newTarget.y
						self.target.sym = newTarget.sym
					end

					self.locked = false
					self.candidate = newTarget
					self.state = "VISIBLE"
					self.fade = 1
					self.hoverT = 0
					self.hideT = 0

					refreshCache(self)

					return
				end

				local bestRect = battlefield and battlefield.gameOver and ui and ui._gameOverBestUnitRect

				if bestRect then
					local mx2 = self.mouseX
					local my2 = self.mouseY

					if require("src.game.combat").battle_results.isRosterUnit(bestRect.unit) and bestRect.x <= mx2 and mx2 <= bestRect.x + bestRect.w and bestRect.y <= my2 and my2 <= bestRect.y + bestRect.h then
						local hit = true

						if bestRect.imageData and bestRect.quad and bestRect.sx and bestRect.sy then
							local localPx = math.floor((mx2 - bestRect.x) / bestRect.sx)
							local localPy = math.floor((my2 - bestRect.y) / bestRect.sy)
							local vx, vy, vw, vh = bestRect.quad:getViewport()
							local px = vx + localPx
							local py = vy + localPy

							if px < 0 or py < 0 or px >= vx + vw or py >= vy + vh then
								hit = false
							else
								local ok, _, _, _, alpha = pcall(function ()
									return bestRect.imageData:getPixel(px, py)
								end)

								if ok then
									hit = (alpha or 0) > 0.05
								end
							end
						end

						if not hit then
							self.locked = false
							self.state = "IDLE"
							self.fade = 0
							self.target = nil
							self.candidate = nil
						else
							local unit = bestRect.unit
							local newTarget = {
								kind = "roster",
								ref = unit,
								sym = unit.sym,
								x = bestRect.x + bestRect.w * 0.5,
								y = bestRect.y + bestRect.h * 0.5
							}

							if not self.target or self.target.ref ~= unit then
								self.target = newTarget
								self.pinSide = nil

								refreshCache(self)
							end

							self.state = "VISIBLE"
							self.fade = 1

							return
						end
					end
				end

				self.locked = false
				self.state = "IDLE"
				self.fade = 0
				self.hoverT = 0
				self.hideT = 0
				self.pinSide = nil
				self.target = nil
				self.candidate = nil
				self._predActive = false
				self._predSrcSym = nil
				self._predTarget = nil
				self._predTargetSym = nil
				self._heldRef = nil
				self._heldSym = nil
				self.crossPrevLayout = nil
				self.crossPrevInfo = nil
				self.crossT = 0
			else
				if self.locked then
					if self.target and (self.target.kind == "ally" or self.target.kind == "enemy") and self.target.ref and (self.target.ref.alive == false or self.target.ref.dying == true) then
						self.locked = false
						self.target = nil

						if self.state ~= "IDLE" then
							self.state = "PENDING_HIDE"
							self.hideT = 0
						end
					end

					if self.locked and self.target then
						refreshCache(self)

						if self.target.ref and self.target.ref.x and self.target.ref.y then
							self.target.x = self.target.ref.x
							self.target.y = require("src.game.combat").wooden_watchtower.visualY(self.target.ref)
						end
					end

					if battlefield and battlefield.classSelect and battlefield.classSelect.resolving then
						self.candidate = nil
						self.hoverT = 0
						self._predActive = false
						self._predSrcSym = nil
						self._predTarget = nil
						self._predTargetSym = nil
					else
						self.candidate = probeUnitCore(battlefield, self.mouseX, self.mouseY, self.target)
					end
				else
					if battlefield and battlefield.classSelect and not battlefield.classSelect.resolving then
						self.locked = false
						self.state = "IDLE"
						self.fade = 0
						self.hoverT = 0
						self.hideT = 0
						self.pinSide = nil
						self.target = nil
						self.candidate = nil
						self._predActive = false
						self._predSrcSym = nil
						self._predTarget = nil
						self._predTargetSym = nil
						self._heldRef = nil
						self._heldSym = nil
						self.crossPrevLayout = nil
						self.crossPrevInfo = nil
						self.crossT = 0
					elseif self.ui and (self.ui._shopMode or self.ui._stoneMode) then
						self.locked = false
						self.state = "IDLE"
						self.fade = 0
						self.hoverT = 0
						self.hideT = 0
						self.pinSide = nil
						self.target = nil
						self.candidate = nil
						self._predActive = false
						self._predSrcSym = nil
						self._predTarget = nil
						self._predTargetSym = nil
						self._heldRef = nil
						self._heldSym = nil
						self.crossPrevLayout = nil
						self.crossPrevInfo = nil
						self.crossT = 0
					else
						self.candidate = probeUnitCore(battlefield, self.mouseX, self.mouseY, self.target)
					end
				end

			end
			if not self.locked and self.ui and self.ui._dpsHoverTarget and self.ui._dpsHoverTarget.ref then
				local dps = self.ui._dpsHoverTarget

				self.candidate = {
					kind = dps.kind or "roster",
					ref = dps.ref,
					sym = dps.sym or dps.ref.sym,
					x = dps.ref.x or dps.x or self.mouseX,
					y = dps.ref.y or dps.y or self.mouseY
				}
			end

			if not battlefield or battlefield.mode == "battle" then
				self._predActive = false
				self._showConfirm = false
				self._predSrcSym = nil
				self._predTarget = nil
				self._predTargetSym = nil
			elseif battlefield.absorbMode == false then
				self._predActive = false
				self._predSrcSym = nil
				self._predTarget = nil
				self._predTargetSym = nil
			else
				local aimTarget, aimSym = nil, nil

				if self._heldRef and self._showConfirm then
					self._showConfirm = false
					self._confirmT = 0
					self.state = "IDLE"
					self.target = nil
					self.fade = 0
				end

				if self._heldRef and not self._heldRef.isGuardianGolem and not self._heldRef.isShadowMinion and self._heldRef.absorbLocked ~= true and not self._heldRef._camelCarry then
					local aim = require("src.game.combat").absorb_target.aim(battlefield, self._heldRef, self._heldSym, self.mouseX, self.mouseY)

					if aim then
						aimTarget = aim.ref
						aimSym = aim.sym
					end
				end

				local heldRef2 = self._heldRef
				local heldSym2 = self._heldSym

				self._predOver = self._predOver or 0
				self._predOut = self._predOut or 0
				self._predActive = self._predActive or false

				if aimTarget and heldRef2 then
					if self._predTarget and self._predTarget ~= aimTarget then
						self._predOver = 0
					end

					self._predTarget = aimTarget
					self._predTargetSym = aimSym
					self._predOver = self._predOver + dt
					self._predOut = 0

					if not self._predActive and self._predOver >= 0.2 then
						self._predActive = true
						self._predSrcSym = heldSym2
						self.crossPrevLayout = self.cache and self.cache.layout or nil
						self.crossPrevInfo = self.cache and self.cache.info or nil
						self.crossT = 0
						self.target = {
							kind = "roster",
							ref = aimTarget,
							sym = aimSym,
							x = aimTarget.x,
							y = aimTarget.y
						}

						refreshCache(self)
					end
				else
					if self._predActive then
						local fallback = nil

						if self._heldRef then
							fallback = {
								kind = "roster",
								ref = self._heldRef,
								sym = self._heldSym,
								x = self._heldRef.x,
								y = self._heldRef.y
							}
						elseif self.locked then
							fallback = self.lockedTarget
						end

						if fallback and self.target and self.target.ref == fallback.ref then
							self.crossPrevLayout = self.cache and self.cache.layout or nil
							self.crossPrevInfo = self.cache and self.cache.info or nil
							self.crossT = 0
							self.target = fallback

							refreshCache(self)
						end

						self._predOut = self._predOut + dt

						if self._predOut >= 0.1 then
							self._predActive = false
							self._predSrcSym = nil

							local fallback2 = nil

							if self._heldRef then
								fallback2 = {
									kind = "roster",
									ref = self._heldRef,
									sym = self._heldSym,
									x = self._heldRef.x,
									y = self._heldRef.y
								}
							elseif self.locked then
								fallback2 = self.lockedTarget
							end

							if fallback2 and (not self.target or self.target.ref ~= fallback2.ref) then
								self.crossPrevLayout = nil
								self.crossPrevInfo = nil
								self.crossT = 0
								self.target = fallback2

								refreshCache(self)
							end
						end
					end

					self._predOver = 0
					self._predTarget = nil
					self._predTargetSym = nil
				end

				if self._predActive and self._predTarget then
					self.candidate = {
						kind = "roster",
						ref = self._predTarget,
						sym = self._predTargetSym,
						x = self._predTarget.x,
						y = self._predTarget.y
					}
				end

				if self._predActive and not (self._heldRef and self._heldRef._held) then
					self._predActive = false
					self._predSrcSym = nil

					if not self.locked and not self.lockedTarget then
						self.state = "IDLE"
						self.target = nil
						self.fade = 0
					else
						self.target = self.lockedTarget
						self.state = "VISIBLE"
						self.fade = 1

						refreshCache(self)
					end
				end
			end

			require("src.ui.effects").wasteland_camel.hover(self, battlefield)

			if self.candidate and self.candidate.ref then
				self.lastSelectedRef = self.candidate.ref
			end

			local cand = self.candidate
			local lastRef = self._lastHoverRef
			local lastKind = self._lastHoverKind

			if not ((self._heldRef and self._heldRef._held) or self._heldRef ~= nil) then
				if cand and cand.ref and (cand.ref ~= lastRef or cand.kind ~= lastKind) then
					local src = battlefield and battlefield.assets and battlefield.assets.audio and battlefield.assets.audio.unitHover

					if src then
						local vol = self.ui and self.ui.menuSettings and self.ui.menuSettings.sfxVolume or 1
						local gain = battlefield.assets and battlefield.assets.audioBaseGain and battlefield.assets.audioBaseGain.unitHover or 1

						if src.setVolume then
							src.setVolume(src, vol * gain)
						end

						if src.isPlaying and src.isPlaying(src) then
							src.stop(src)
						end

						src.play(src)
					end
				end
			end

			if cand and cand.ref then
				self._lastHoverRef = cand.ref
				self._lastHoverKind = cand.kind
			else
				self._lastHoverRef = nil
				self._lastHoverKind = nil
			end

			if self.target and self.target.ref then
				local isBattle = battlefield and battlefield.mode == "battle"
				local gameOverAlly = battlefield and battlefield.gameOver and self.target.kind == "ally"
				local sandboxEnemy = battlefield and battlefield.sandboxMode == true and self.target.kind == "enemy"
				local clearTarget = false

				if isBattle then
					if self.target.kind == "roster" then
						clearTarget = true
					end
				elseif gameOverAlly then
					clearTarget = false
				elseif self.target.kind == "ally" then
					clearTarget = true
				elseif self.target.kind ~= "enemy" then
					clearTarget = false
				elseif sandboxEnemy then
					clearTarget = false
				else
					clearTarget = true
				end

				if clearTarget then
					self.locked = false
					self.target = nil
					self.lockedTarget = nil
					self.state = "IDLE"
					self.fade = 0
				end
			end

			if self.locked then
				if self.state == "IDLE" then
					self.state = "VISIBLE"
					self.fade = 1
				end

				if self.fade < 1 then
					self.fade = math.min(1, self.fade + dt / 0.15)
				end

				if not self._predActive then
					if self.lockedTarget then
						if not self.target or self.target.ref ~= self.lockedTarget.ref then
							self.target = self.lockedTarget
							self.pinSide = nil

							refreshCache(self)
						end
					end

					if self.target and self.target.ref then
						self.target.x = self.target.ref.x
						self.target.y = require("src.game.combat").wooden_watchtower.visualY(self.target.ref)
					end
				end

				refreshCache(self)
			elseif self.state == "IDLE" then
				self.state = "HOVERING"
				self.hoverT = 0
			elseif self.state == "HOVERING" then
				if not self.candidate then
					self.state = "IDLE"
					self.hoverT = 0
				elseif self.target and sameRef(self.candidate, self.target) then
					-- 保持当前目标
				else
					self.hoverT = self.hoverT + dt

					if self.hoverT >= 0.12 then
						self.target = self.candidate
						self.state = "VISIBLE"
						self.fade = 0
						self.pinSide = nil

						refreshCache(self)
					end
				end
			elseif self.state == "VISIBLE" then
				if self.fade < 1 then
					self.fade = math.min(1, self.fade + dt / 0.15)
				end

				if not self.candidate then
					self.state = "PENDING_HIDE"
					self.hideT = 0
				elseif not sameRef(self.candidate, self.target) then
					self.crossPrevLayout = self.cache and self.cache.layout or nil
					self.crossPrevInfo = self.cache and self.cache.info or nil
					self.crossT = 0
					self.target = self.candidate
					self.pinSide = nil

					refreshCache(self)
				else
					refreshCache(self)
				end
			elseif self.state == "PENDING_HIDE" then
				self.hideT = self.hideT + dt

				if self.candidate and sameRef(self.candidate, self.target) then
					self.state = "VISIBLE"
					self.fade = 1
				elseif self.candidate and not sameRef(self.candidate, self.target) then
					self.crossPrevLayout = self.cache and self.cache.layout or nil
					self.crossPrevInfo = self.cache and self.cache.info or nil
					self.crossT = 0
					self.target = self.candidate
					self.state = "VISIBLE"
					self.pinSide = nil

					refreshCache(self)
				elseif self.hideT >= 0.25 then
					if self.fade > 0 then
						self.fade = math.max(0, self.fade - dt / 0.15)

						if self.fade <= 0 then
							self.state = "IDLE"
							self.target = nil
							self.pinSide = nil
						end
					else
						self.state = "IDLE"
						self.target = nil
						self.pinSide = nil
					end
				else
					self.fade = 1
				end
			end
		end,

		beginFrame = function (self)
			self._iconTooltipFrame = (self._iconTooltipFrame or 0) + 1
			self._outlineDrawnThisFrame = false
			self._selectedOutlineDrawnThisFrame = false
			self._statIconHover = nil
			self._statBox = nil
		end,

		iconTooltipReveal = function (self, key, subkey, delay)
			local cfg = self.ui and self.ui.synergyWindow and self.ui.synergyWindow.tooltip or {}
			local now = love.timer and love.timer.getTime and love.timer.getTime() or os.clock()
			local frame = self._iconTooltipFrame or 0
			local owner = self.battlefield and self.battlefield.classSelect or self.target and self.target.ref

			self._iconTooltipAnim = self._iconTooltipAnim or {}

			local anim = self._iconTooltipAnim[key]

			if not anim or anim.key ~= subkey or anim.owner ~= owner or anim.frame < frame - 1 then
				self._iconTooltipAnim[key] = {
					key = subkey,
					owner = owner,
					t0 = now
				}
				anim = self._iconTooltipAnim[key]
			end

			anim.frame = frame

			local reveal = 1 - (1 - math.max(0, math.min(1, (now - anim.t0 - (delay or 0)) / math.max(0.001, tonumber(cfg.fadeTime) or 0.15)))) ^ 3

			return reveal, (1 - reveal) * (tonumber(cfg.risePx) or 2)
		end,

		isHighlighted = function (self, kind, unit)
			if unit and unit.spawnHold then
				return false
			end

			if self.battlefield and self.battlefield.imprintModal and self.battlefield.imprintModal.active then
				return false
			end

			if self.ui and self.ui.pauseOverlayState and self.ui.pauseOverlayState.active then
				return false
			end

			return self.target and self.target.kind == kind and self.target.ref == unit or self.candidate and self.candidate.kind == kind and self.candidate.ref == unit or kind == "roster" and self._heldRef == unit or kind == "roster" and self._predTarget == unit
		end,

		drawOutlineSprite = function (self, sprite, animName, frameIdx, x, y, sx, sy, texelScale, colorOverride, unit)
			if unit and unit.spawnHold then
				return
			end

			if not sprite or not sprite.image or not sprite.quads or not sprite.quads[animName] then
				return
			end

			if self.battlefield and self.battlefield.imprintModal and self.battlefield.imprintModal.active then
				return
			end

			if self.ui and self.ui.pauseOverlayState and self.ui.pauseOverlayState.active then
				return
			end

			if not sprite.quads[animName][frameIdx] then
				return
			end

			local quad = sprite.quads[animName][frameIdx]
			local drawX, drawY, drawSx, drawSy = x, y, sx, sy

			if unit and unit.facing == -1 then
				local vx, vy, vw, vh = quad:getViewport()

				drawSx = -drawSx
				drawX = x + vw * math.abs(drawSx)
			end

			local subj = unit or sprite
			local selected = isLockedTarget(self, subj)
			local color = colorOverride or unitColor(self, subj)
			local sweep = 0

			if selected and color then
				sweep = 0.5 + 0.5 * math.sin((love.timer and love.timer.getTime and love.timer.getTime() or 0) * 7)
				sweep = sweep * sweep

				local isSpecial = normalizeGrade(subj and subj.grade) == "special" or (subj and subj.sym) == "Joker" or (subj and subj.sym) == "J"
				local mixAmt = isSpecial and 0.08 + 0.1 * pulseB() or 0.22 + 0.26 * pulseB()
				local tr, tg, tb = 1, 1, 1

				if isSpecial then
					tr, tg, tb = 1, 0.84, 0.42
				end

				color = {
					math.min(1, (color[1] or 1) * (1 - mixAmt) + tr * mixAmt),
					math.min(1, (color[2] or 1) * (1 - mixAmt) + tg * mixAmt),
					math.min(1, (color[3] or 1) * (1 - mixAmt) + tb * mixAmt),
					prism = color.prism,
					math.min(1, (color[4] or 1) * pulseA())
				}
			end

			local shader = getOutlineShader(self)

			self._outlineShader = shader

			local imgW = sprite.image:getWidth()
			local imgH = sprite.image:getHeight()
			local outlineScale = texelScale ~= nil and texelScale or 1
			local vx, vy, vw, vh = quad:getViewport()

			shader:send("threshold", 0.01)
			shader:send("u_useRadMask", 0)
			shader:send("u_innerRadius", 0)
			shader:send("u_frameUV", {
				vx / imgW,
				vy / imgH,
				vw / imgW,
				vh / imgH
			})
			shader:send("u_center", {
				(vx + vw / 2) / math.max(1, imgW),
				(vy + vh / 2) / math.max(1, imgH)
			})

			local bounds = sprite.bounds and sprite.bounds[animName] and sprite.bounds[animName][frameIdx] or alphaBounds(sprite.imageData, vx, vy, vw, vh)
			local sweepCenter

			if bounds and bounds.w and bounds.h and bounds.w > 0 and bounds.h > 0 then
				sweepCenter = {
					(vx + (bounds.x or 0) + bounds.w * 0.5) / math.max(1, imgW),
					(vy + (bounds.y or 0) + bounds.h * 0.5) / math.max(1, imgH)
				}
			else
				sweepCenter = {
					(vx + vw * 0.5) / math.max(1, imgW),
					(vy + vh * 0.5) / math.max(1, imgH)
				}
			end

			shader:send("u_sweepCenter", sweepCenter)
			shader:send("u_useOuterOnly", 0)
			shader:send("u_step", math.max(1 / imgW, 1 / imgH) * 1.5)
			shader:send("u_useRingMask", 0)
			shader:send("u_ringCenter", {
				0,
				0
			})
			shader:send("u_ringInner", 0)
			shader:send("u_ringOuter", 0)
			shader:send("u_selectedSweep", 0)
			shader:send("u_usePrism", color and color.prism and 1 or 0)
			shader:send("u_time", love.timer.getTime() % 10000)
			shader:send("u_targetDpi", _G.Render2 and _G.Render2.getCurrentTargetDPIScale and _G.Render2.getCurrentTargetDPIScale() or 1)
			shader:send("texelSize", {
				outlineScale / imgW,
				outlineScale / imgH
			})
			love.graphics.setShader(shader)
			love.graphics.setColor(1, 1, 1, 1)

			if selected then
				shader:send("u_selectedSweep", 0)
				shader:send("outlineColor", {
					0,
					0,
					0,
					0.8
				})
				shader:send("u_usePrism", 0)
				love.graphics.draw(sprite.image, quad, pfloor(drawX), pfloor(drawY), 0, drawSx, drawSy)
			end

			shader:send("u_selectedSweep", selected and 1 or 0)
			shader:send("outlineColor", {
				color[1] or 1,
				color[2] or 1,
				color[3] or 1,
				color[4] or 1
			})
			shader:send("u_usePrism", color and color.prism and 1 or 0)
			shader:send("u_time", love.timer.getTime() % 10000)
			love.graphics.draw(sprite.image, quad, pfloor(drawX), pfloor(drawY), 0, drawSx, drawSy)

			if selected and color then
				local bm, am = love.graphics.getBlendMode()

				love.graphics.setBlendMode("add")
				shader:send("u_selectedSweep", 1)
				shader:send("outlineColor", {
					color[1] or 1,
					color[2] or 1,
					color[3] or 1,
					(color[4] or 1) * 0.24
				})
				love.graphics.draw(sprite.image, quad, pfloor(drawX), pfloor(drawY), 0, drawSx, drawSy)

				if getFoilShader() then
					love.graphics.setShader(getFoilShader())
					love.graphics.setColor(1, 1, 1, (unit and unit.isGuardianGolem and 0.12 or 0.4) * sweep)
					love.graphics.draw(sprite.image, quad, pfloor(drawX), pfloor(drawY), 0, drawSx, drawSy)
				end

				love.graphics.setBlendMode(bm, am)
			end

			love.graphics.setShader()

			self._outlineDrawnThisFrame = true

			if selected then
				self._selectedOutlineDrawnThisFrame = true
			end
		end,

		drawInnerOutlineSprite = function (self, sprite, animName, frameIdx, x, y, sx, sy, color, texelScale, innerRadius)
			if not sprite or not sprite.image or not sprite.quads or not sprite.quads[animName] then
				return
			end

			if not sprite.quads[animName][frameIdx] then
				return
			end

			local quad = sprite.quads[animName][frameIdx]
			local shader = getInnerOutlineShader(self)

			self._innerOutlineShader = shader

			local scale = texelScale ~= nil and texelScale or 1

			shader:send("texelSize", {
				scale / sprite.image:getWidth(),
				scale / sprite.image:getHeight()
			})

			local col = color or {
				0,
				0,
				0,
				1
			}

			shader:send("outlineColor", {
				col[1] or 0,
				col[2] or 0,
				col[3] or 0,
				col[4] or 1
			})
			shader:send("threshold", 0.01)

			if not innerRadius or innerRadius <= 0 then
				shader:send("u_useRadMask", 0)
				shader:send("u_center", {
					0.5,
					0.5
				})
				shader:send("u_innerRadius", 0)
			else
				shader:send("u_useRadMask", 1)
				shader:send("u_center", {
					0.5,
					0.5
				})
				shader:send("u_innerRadius", innerRadius)
			end

			love.graphics.setShader(shader)
			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(sprite.image, quad, pfloor(x), pfloor(y), 0, sx, sy)
			love.graphics.setShader()

			self._outlineDrawnThisFrame = true
		end,

		drawOutlineImage = function (self, image, x, y, sx, sy, ox, oy, color, useOuterOnly, ringCx, ringCy, ringInner, ringOuter, dpiScale, quad, unit, sprite)
			if not image then
				return
			end

			local col = color or COLORS.hint
			local sweep = 0
			local selected = isLockedTarget(self, unit)

			if selected and col then
				sweep = 0.5 + 0.5 * math.sin((love.timer and love.timer.getTime and love.timer.getTime() or 0) * 7)
				sweep = sweep * sweep

				local mixAmt = 0.22 + 0.26 * pulseB()

				col = {
					math.min(1, (col[1] or 1) * (1 - mixAmt) + 1 * mixAmt),
					math.min(1, (col[2] or 1) * (1 - mixAmt) + 0.84 * mixAmt),
					math.min(1, (col[3] or 1) * (1 - mixAmt) + 0.42 * mixAmt),
					prism = col.prism,
					math.min(1, (col[4] or 1) * pulseA())
				}
			end

			local shader = getOutlineShader(self)

			self._outlineShader = shader

			local imgW = image:getWidth()
			local imgH = image:getHeight()
			local scale = dpiScale ~= nil and dpiScale or 1

			shader:send("texelSize", {
				scale / imgW,
				scale / imgH
			})
			shader:send("u_usePrism", col and col.prism and 1 or 0)
			shader:send("u_time", love.timer.getTime() % 10000)
			shader:send("u_targetDpi", _G.Render2 and _G.Render2.getCurrentTargetDPIScale and _G.Render2.getCurrentTargetDPIScale() or 1)
			shader:send("threshold", 0.01)
			shader:send("u_useOuterOnly", useOuterOnly and 1 or 0)

			if quad then
				local vx, vy, vw, vh = quad:getViewport()

				shader:send("u_frameUV", {
					vx / imgW,
					vy / imgH,
					vw / imgW,
					vh / imgH
				})
			else
				shader:send("u_frameUV", {
					0,
					0,
					1,
					1
				})
			end

			local centerX = (ox or 0) / math.max(1, imgW)
			local centerY = (oy or 0) / math.max(1, imgH)

			if quad then
				local vx, vy = quad:getViewport()

				centerX = (vx + (ox or 0)) / math.max(1, imgW)
				centerY = (vy + (oy or 0)) / math.max(1, imgH)
			end

			shader:send("u_center", {
				centerX,
				centerY
			})

			local sweepCx, sweepCy = 0.5, 0.5

			if quad then
				local vx, vy, vw, vh = quad:getViewport()
				local bounds = nil

				if sprite and sprite.bounds and sprite.quads then
					for animName2, quads in pairs(sprite.quads) do
						for i, q in ipairs(quads) do
							if q == quad then
								bounds = sprite.bounds[animName2] and sprite.bounds[animName2][i]

								break
							end
						end

						if bounds then
							break
						end
					end
				end

				if not bounds then
					bounds = alphaBounds(sprite and sprite.imageData or getImageData(image), vx, vy, vw, vh)
				end

				if not bounds or not bounds.w or not bounds.h or bounds.w <= 0 or bounds.h <= 0 then
					sweepCx = (vx + vw * 0.5) / math.max(1, imgW)
					sweepCy = (vy + vh * 0.5) / math.max(1, imgH)
				else
					sweepCx = (vx + (bounds.x or 0) + bounds.w * 0.5) / math.max(1, imgW)
					sweepCy = (vy + (bounds.y or 0) + bounds.h * 0.5) / math.max(1, imgH)
				end
			else
				local bounds = alphaBounds(getImageData(image), 0, 0, imgW, imgH)

				if bounds and bounds.w and bounds.h and bounds.w > 0 and bounds.h > 0 then
					sweepCx = ((bounds.x or 0) + bounds.w * 0.5) / math.max(1, imgW)
					sweepCy = ((bounds.y or 0) + bounds.h * 0.5) / math.max(1, imgH)
				end
			end

			shader:send("u_sweepCenter", {
				sweepCx,
				sweepCy
			})
			shader:send("u_step", math.max(1 / imgW, 1 / imgH) * 1.5)
			shader:send("u_selectedSweep", 0)
			shader:send("u_useRadMask", 0)
			shader:send("u_innerRadius", 0)

			if not ringCx or not ringCy or not ringInner or not ringOuter then
				shader:send("u_useRingMask", 0)
			else
				shader:send("u_useRingMask", 1)
				shader:send("u_ringCenter", {
					ringCx,
					ringCy
				})
				shader:send("u_ringInner", ringInner)
				shader:send("u_ringOuter", ringOuter)
			end

			love.graphics.setShader(shader)
			love.graphics.setColor(1, 1, 1, 1)

			local function drawImg()
				if not quad then
					love.graphics.draw(image, pfloor(x), pfloor(y), 0, sx or 1, sy or 1, ox or 0, oy or 0)
				else
					love.graphics.draw(image, quad, pfloor(x), pfloor(y), 0, sx or 1, sy or 1, ox or 0, oy or 0)
				end
			end

			if selected then
				shader:send("u_selectedSweep", 0)
				shader:send("outlineColor", {
					0,
					0,
					0,
					0.8
				})
				shader:send("u_usePrism", 0)
				drawImg()
			end

			shader:send("u_selectedSweep", selected and 1 or 0)
			shader:send("outlineColor", {
				col[1] or 1,
				col[2] or 1,
				col[3] or 1,
				col[4] or 1
			})
			shader:send("u_usePrism", col and col.prism and 1 or 0)
			shader:send("u_time", love.timer.getTime() % 10000)
			drawImg()

			if selected then
				local bm, am = love.graphics.getBlendMode()

				love.graphics.setBlendMode("add")
				shader:send("u_selectedSweep", 1)
				shader:send("outlineColor", {
					col[1] or 1,
					col[2] or 1,
					col[3] or 1,
					(col[4] or 1) * 0.24
				})
				drawImg()

				if getFoilShader() then
					love.graphics.setShader(getFoilShader())
					love.graphics.setColor(1, 1, 1, 0.4 * sweep)
					drawImg()
				end

				love.graphics.setBlendMode(bm, am)
			end

			love.graphics.setShader()

			self._outlineDrawnThisFrame = true

			if selected then
				self._selectedOutlineDrawnThisFrame = true
			end
		end,

		hitTestImageAlpha = function (self, imageData, x, y, sx, sy, ox, oy, px, py, threshold)
			if not imageData then
				return false
			end

			sx = sx or 1
			sy = sy or 1

			local localX = (px - (x - (ox or 0) * sx)) / math.max(1e-09, sx)
			local localY = (py - (y - (oy or 0) * sy)) / math.max(1e-09, sy)
			local w, h = imageData:getDimensions()

			if localX < 0 or localY < 0 or w <= localX or h <= localY then
				return false
			end

			local pixelX = math.floor(localX)
			local pixelY = math.floor(localY)

			if pixelX < 0 or pixelY < 0 or w <= pixelX or h <= pixelY then
				return false
			end

			local _, _, _, a = imageData:getPixel(pixelX, pixelY)

			return (threshold ~= nil and threshold or 0.05) < (a or 0)
		end,

		drawSkillStyleBox = function (self, x, y, w, h)
			local color = {
				COLORS.boxFill[1],
				COLORS.boxFill[2],
				COLORS.boxFill[3],
				1
			}

			drawBox(self, x, y, w, h, color, color)
		end,

		drawCollectionFactionTip = function (self, factionId, anchor)
			local oldIsEnabled = faction.isEnabled

			faction.isEnabled = function ()
				return true
			end

			local ok, err = pcall(drawCollectionFactionTipProper, self, factionId, anchor, 0)

			faction.isEnabled = oldIsEnabled

			if not ok then
				error(err, 0)
			end
		end,

		drawCollectionTip = function (self, name, desc, anchor)
			local nameStr = tostring(name or "")
			local descStr = tostring(desc or "")

			if nameStr == "" and descStr == "" then
				return
			end

			drawClassSkillTip(self, {
				level = 1,
				id = "classSkill_" .. nameStr,
				name = nameStr,
				desc = descStr == "" and nameStr or nameStr .. "\n" .. descStr
			}, anchor)
		end,

		draw = function (self, battlefield)
			local mx = self.mouseX
			local my = self.mouseY
			local ui = self.ui or battlefield and battlefield.ui or _G.ui

			if ui and ui.pauseOverlayState and ui.pauseOverlayState.active then
				my = -9999
				mx = -9999
			end

			if battlefield and battlefield.classSelect and battlefield.classSelect.mode == "merc_contract" then
				if not imprint or not imprint.hidePanelImmediately then
					if imprint and imprint.cancelHold then
						imprint.cancelHold()
					end

					if imprint and imprint.hideBattlefieldPreview then
						imprint.hideBattlefieldPreview()
					end
				else
					imprint.hidePanelImmediately()
				end

				if battlefield.classSelect._hoveredRandomOption then
					local hov = battlefield.classSelect._hoveredRandomOption

					drawRandomOptionTip(self, hov.option, hov.anchor, hov.sym)
				end

				drawStatIconTip(self)

				return
			end

			if battlefield and battlefield.gameOver then
				if ui then
					local hoverRef = ui._dpsHoverTarget and ui._dpsHoverTarget.ref
					local unit = require("src.game.combat").battle_results.isRosterUnit(hoverRef) and hoverRef or require("src.game.combat").battle_results.bestUnit(battlefield)

					if unit and imprint and imprint.draw then
						imprint.draw(ui, unit, {
							active = true,
							mx = mx,
							my = my
						})

						local hovSlot = imprint.getHoveredSlot and imprint.getHoveredSlot()

						if hovSlot and hovSlot.imprint then
							drawCustomTip(self, hovSlot.imprint, hovSlot)
						elseif imprint and imprint._hoveredRandomOption then
							local hov = imprint._hoveredRandomOption

							drawRandomOptionTip(self, hov.option, hov.anchor, hov.sym)
						elseif imprint and imprint._hoveredSkill then
							local hov = imprint._hoveredSkill

							drawClassSkillTip(self, hov.skill, hov.anchor)
						end

						if imprint and imprint._hoveredAbsorbIcon then
							local hov = imprint._hoveredAbsorbIcon

							drawStatBonusBox(self, hov.stats, hov.anchor)
						end

						if imprint and imprint._hoveredFaction then
							local hov = imprint._hoveredFaction

							drawCollectionTipImpl(self, hov.factionId, hov.anchor, nil, hov.locked)
						end
					elseif imprint and imprint.hidePanelImmediately then
						imprint.hidePanelImmediately()
					end
				end

				if self.target and self.cache and self.cache.layout and self.state == "VISIBLE" and self.fade > 0 then
					drawMainBox(self)
				end

				drawStatIconTip(self)

				return
			end

			if battlefield and battlefield.imprintModal and battlefield.imprintModal.active then
				if ui and ui.virtual then
					love.graphics.setColor(0, 0, 0, (ui.pauseOverlayState and ui.pauseOverlayState.active and 0.45 or 0.65) * require("src.game.combat").mass_absorb.veil(battlefield))
					love.graphics.rectangle("fill", 0, 0, ui.virtual.W, ui.virtual.H)

					local modal = battlefield.imprintModal
					local def = modal.pending or modal.victim and getImprintDefFromUnit(modal.victim)

					if def and imprint and imprint.showBattlefieldPreview then
						imprint.showBattlefieldPreview(def)
					end

					if modal and modal.absorber and imprint and imprint.draw then
						imprint.draw(ui, modal.absorber, {
							active = true,
							modal = modal,
							mx = mx,
							my = my
						})
					end

					if imprint and imprint._hoveredAbsorbIcon then
						local hov = imprint._hoveredAbsorbIcon

						drawStatBonusBox(self, hov.stats, hov.anchor)
					end

					if imprint and imprint.drawBattlefieldPreview then
						imprint.drawBattlefieldPreview(ui, math.max(0.001, love.timer.getDelta()), true, mx, my)
					end

					local hovSlot = imprint.getHoveredSlot and imprint.getHoveredSlot()

					if hovSlot and hovSlot.imprint then
						drawCustomTip(self, hovSlot.imprint, hovSlot)
					elseif imprint and imprint._hoveredRandomOption then
						local hov = imprint._hoveredRandomOption

						drawRandomOptionTip(self, hov.option, hov.anchor, hov.sym)
					end

					if imprint and imprint._hoveredFaction then
						local hov = imprint._hoveredFaction

						drawCollectionTipImpl(self, hov.factionId, hov.anchor, nil, hov.locked)
					end
				end

				drawStatIconTip(self)

				return
			end

			local cand = self.locked and self.target or self.candidate or self.target

			if not self._outlineDrawnThisFrame and isTargetValid(battlefield, cand) then
				drawTargetOutline(battlefield, cand)

				if self.locked and self.target and cand and cand.ref and cand.ref == self.target.ref then
					self._selectedOutlineDrawnThisFrame = true
				end
			end

			if self.locked and self.target and not self._selectedOutlineDrawnThisFrame and isTargetValid(battlefield, self.target) then
				drawTargetOutline(battlefield, self.target)

				self._selectedOutlineDrawnThisFrame = true
			end

			if self.ui or battlefield and battlefield.ui then
				local ui2 = self.ui or battlefield and battlefield.ui
				local active = battlefield and battlefield.mode == "battle" and ((self.locked and self.target) ~= nil or self.state == "VISIBLE" or self.state == "PENDING_HIDE") or (self.locked and self.target) ~= nil or self.candidate ~= nil
				local cand2 = self.locked and self.target or self.candidate or self.target
				local unit = cand2 and isTargetValid(battlefield, cand2) and (cand2.ref or cand2) or nil

				if battlefield and battlefield.awakeningModal then
					unit = battlefield.awakeningModal.unit
					active = true
				elseif not unit and battlefield and battlefield.classSelect and battlefield.classSelect.ru then
					unit = battlefield.classSelect.ru
					active = true
				end

				if not unit then
					imprint.draw(ui2, nil, {
						active = false,
						mx = mx,
						my = my
					})

					local heldUnit = nil

					if battlefield and battlefield.absorbMode and self._heldRef then
						heldUnit = self._heldRef
					end

					if heldUnit and not heldUnit.isShadowMinion then
						local def = getImprintDefFromUnit(heldUnit)

						if def then
							imprint.showBattlefieldPreview(def)
						else
							imprint.hideBattlefieldPreview()
						end
					elseif not battlefield or not battlefield.imprintModal or not battlefield.imprintModal.active then
						imprint.hideBattlefieldPreview()
					end
				else
					local panelActive = active

					if unit.isShadowMinion or unit.isGuardianGolem or unit.isColossus then
						panelActive = false
					end

					if _G.slot and _G.slot.spin and _G.slot.spin.active then
						panelActive = false
					end

					local absorbLockUnit = unit

					if battlefield and battlefield.mode == "battle" and unit.rosterIndex and battlefield.rosterUnits then
						absorbLockUnit = battlefield.rosterUnits[unit.rosterIndex] or unit
					end

					imprint.draw(ui2, unit, {
						active = panelActive,
						mx = mx,
						my = my,
						absorbLockUnit = absorbLockUnit,
						battlefield = battlefield
					})

					local previewUnit = nil

					if battlefield and battlefield.absorbMode then
						if self._heldRef then
							previewUnit = self._heldRef
						elseif self.locked and self.target then
							previewUnit = self.target.ref or self.target
						end
					end

					if not previewUnit or previewUnit.isShadowMinion then
						if not battlefield or not battlefield.imprintModal or not battlefield.imprintModal.active then
							imprint.hideBattlefieldPreview()
						end
					else
						local def = getImprintDefFromUnit(previewUnit)

						if def then
							imprint.showBattlefieldPreview(def)
						else
							imprint.hideBattlefieldPreview()
						end
					end

					if imprint and imprint._hoveredAbsorbIcon then
						local hov = imprint._hoveredAbsorbIcon

						drawStatBonusBox(self, hov.stats, hov.anchor)
					end
				end
			end

			if (self.locked and self.target) or self.state == "VISIBLE" or self.state == "PENDING_HIDE" then
				local boxX, boxY = nil, nil
				local cand3 = self.locked and self.target or self.candidate or self.target

				if cand3 then
					if cand3.ref and cand3.ref.x and cand3.ref.y then
						boxX = pfloor(cand3.ref.x)
						boxY = pfloor(cand3.ref.y)
					elseif cand3.x and cand3.y then
						boxX = pfloor(cand3.x)
						boxY = pfloor(cand3.y)
					end
				end

				if cand3 and isMagnusUnit(cand3.ref) then
					local off = self.ui and self.ui.tooltipCfg and self.ui.tooltipCfg.magnusOffsetY or self.ui and self.ui.battle and self.ui.battle.magnusTooltipOffsetY

					boxY = (boxY or 0) + math.floor((off ~= nil and off or -10) + 0.5)
				end

				if cand3 and cand3.ref and (cand3.ref.subclass == "우르간" or cand3.ref.subclassName == "우르간" or cand3.ref.subclassKey == "우르간" or cand3.ref.subclass == "Urgan" or cand3.ref.subclassName == "Urgan" or cand3.ref.subclassKey == "Urgan") then
					local off = self.ui and self.ui.tooltipCfg and self.ui.tooltipCfg.urganOffsetY or self.ui and self.ui.battle and self.ui.battle.urganTooltipOffsetY

					boxY = (boxY or 0) + math.floor((off ~= nil and off or -14) + 0.5)
				end

				if cand3 and (isCrusherUnit(cand3.ref) or cand3.ref and (cand3.ref.subclass == "젠" or cand3.ref.subclassName == "젠" or cand3.ref.subclassKey == "젠")) then
					boxY = (boxY or 0) - 6
				end

				if cand3 and cand3.ref and (cand3.ref.subclass == "안틀러" or cand3.ref.subclassName == "안틀러" or cand3.ref.subclassKey == "안틀러") then
					boxY = (boxY or 0) - 10
				end

				if cand3 and cand3.ref and (cand3.ref.subclass == "데스 로드" or cand3.ref.subclassName == "데스 로드" or cand3.ref.subclassKey == "데스 로드" or cand3.ref.subclass == "Death Lord" or cand3.ref.subclassKey == "Death Lord") then
					boxY = (boxY or 0) - 14
				end

				if cand3 and cand3.ref and cand3.ref.sym == "D" then
					boxY = (boxY or 0) - 16
				end

				if cand3 and cand3.ref and cand3.ref.isColossus then
					boxY = (boxY or 0) - 22
				end

				drawMainBox(self, boxX, boxY)
			end

			local ui3 = self.ui or battlefield and battlefield.ui

			if ui3 and imprint and imprint.drawBattlefieldPreview then
				imprint.drawBattlefieldPreview(ui3, love.timer.getDelta(), battlefield and battlefield.imprintModal and battlefield.imprintModal.active, mx, my)
			end

			if imprint and imprint.getHoveredSlot then
				local hovSlot = imprint.getHoveredSlot()

				if hovSlot and hovSlot.imprint then
					drawCustomTip(self, hovSlot.imprint, hovSlot)
				elseif imprint and imprint._hoveredRandomOption then
					local hov = imprint._hoveredRandomOption

					drawRandomOptionTip(self, hov.option, hov.anchor, hov.sym)
				elseif imprint and imprint._hoveredSkill then
					local hov = imprint._hoveredSkill

					drawClassSkillTip(self, hov.skill, hov.anchor)
				elseif battlefield and battlefield.classSelect and battlefield.classSelect._hoveredSkill then
					local hov = battlefield.classSelect._hoveredSkill

					drawClassSkillTip(self, hov.skill, hov.anchor)
				elseif battlefield and battlefield.classSelect and battlefield.classSelect._hoveredRandomOption then
					local hov = battlefield.classSelect._hoveredRandomOption

					drawRandomOptionTip(self, hov.option, hov.anchor, hov.sym)
				end
			elseif battlefield and battlefield.classSelect and battlefield.classSelect._hoveredSkill then
				local hov = battlefield.classSelect._hoveredSkill

				drawClassSkillTip(self, hov.skill, hov.anchor)
			elseif battlefield and battlefield.classSelect and battlefield.classSelect._hoveredRandomOption then
				local hov = battlefield.classSelect._hoveredRandomOption

				drawRandomOptionTip(self, hov.option, hov.anchor, hov.sym)
			end

			local hovF = battlefield and battlefield.classSelect and battlefield.classSelect._hoveredFaction or imprint and imprint._hoveredFaction or self.ui and self.ui._synergyHoveredFaction

			if hovF then
				drawCollectionTipImpl(self, hovF.factionId, hovF.anchor, hovF.unitCount, hovF.locked)
			end

			drawStatIconTip(self)

			if battlefield then
				require("src.ui.flow").awakening.drawInfo(self.ui, battlefield, self)
			end
		end,

		drawClassSelectRandomOptionOverlay = function (self, battlefield)
			if battlefield and battlefield.classSelect and battlefield.classSelect._hoveredFaction then
				local hov = battlefield.classSelect._hoveredFaction

				drawCollectionTipImpl(self, hov.factionId, hov.anchor, nil, hov.locked)

				return
			end

			if not battlefield or not battlefield.classSelect or not battlefield.classSelect._hoveredRandomOption then
				return
			end

			local hov = battlefield.classSelect._hoveredRandomOption

			drawRandomOptionTip(self, hov.option, hov.anchor, hov.sym)
		end,

		drawImprintRandomOptionOverlay = function (self)
			local hov = imprint and imprint._hoveredRandomOption

			if not hov or not hov.option then
				return
			end

			drawRandomOptionTip(self, hov.option, hov.anchor, hov.sym)
		end,

		drawPixelRoundedRect = function (self, x, y, w, h, fillColor, borderColor)
			return drawBox(self, x, y, w, h, fillColor, borderColor)
		end,

		drawCustom = function (self, title, sym, rows, x, y, opts)
			if not self.ui then
				return
			end

			local statIconTint = opts and opts.statIconTint
			local font = self.ui.font
			local titleScale = 1
			local statScale = 1
			local lineSpacing = 5
			local titleSpacing = 8
			local scaledPad = math.floor(8 * 0.75 + 0.5)
			local assets = (opts and opts.assets) or (self.battlefield and self.battlefield.assets)
			local iconImg = nil

			if assets and assets.iconsSmall and sym and assets.iconsSmall[sym] then
				iconImg = assets.iconsSmall[sym]
			elseif assets and assets.icons and sym and assets.icons[sym] then
				iconImg = assets.icons[sym]
			end

			local iconAdvance = iconImg and iconImg:getWidth() + 2 or 12
			local lines = {
				{
					isTitle = true,
					value = tostring(title or ""),
					icon = sym,
					scale = titleScale,
					titleColor = COLORS.value
				}
			}

			local function formatNum(v, precision)
				if not precision or precision <= 0 then
					return tostring(math.floor((v or 0) + 0.5))
				end

				local mult = 10 ^ math.max(0, math.floor(precision + 0.5))

				return string.format("%." .. tostring(precision) .. "f", math.floor((v or 0) * mult + 0.5) / mult)
			end

			for _, row in ipairs(rows or {}) do
				local delta = (row.nxt or 0) - (row.cur or 0)
				local deltaColor = delta > 0 and {
					0.6,
					1,
					0.6,
					1
				} or delta < 0 and {
					1,
					0.55,
					0.55,
					1
				} or {
					0.7,
					0.7,
					0.7,
					1
				}

				lines[#lines + 1] = {
					labelIcon = statKeyOf(row.label),
					label = row.label,
					parts = {
						cur = formatNum(row.cur, row.precision),
						nxt = formatNum(row.nxt, row.precision),
						delta = delta == 0 and " -" or string.format("(%s%s) %s", delta > 0 and "+" or delta < 0 and "-" or "", formatNum(math.abs(delta), row.precision), (row.nxt or 0) - (row.cur or 0) > 0 and "▲" or delta < 0 and "▼" or "—"),
						nxtColor = deltaColor,
						deltaColor = deltaColor
					},
					scale = statScale
				}
			end

			local colW = statIconColumnWidth(assets, lines, font, statScale, true)
			local contentW = 0
			local totalH = scaledPad

			for _, line in ipairs(lines) do
				local lineScale = line.scale or statScale
				local lineW = 0

				if line.isTitle and line.icon then
					lineW = lineW + iconAdvance
				end

				if line.label or line.labelIcon then
					lineW = lineW + colW
				end

				if line.parts then
					lineW = lineW + textWidth(font, line.parts.cur or "", lineScale) + textWidth(font, " → ", lineScale) + textWidth(font, line.parts.nxt or "", lineScale) + textWidth(font, "  ", lineScale) + textWidth(font, line.parts.delta or "", lineScale)
				else
					lineW = lineW + textWidth(font, line.value or "", lineScale)
				end

				if contentW < lineW then
					contentW = lineW
				end

				totalH = totalH + fontHeight(font, lineScale) + (line.isTitle and titleSpacing or lineSpacing)
			end

			totalH = totalH + math.floor(2.5) + scaledPad
			contentW = contentW + scaledPad * 2

			local screenW = self.ui.virtual.W
			local screenH = self.ui.virtual.H
			local anchorX = x or self.mouseX
			local anchorY = y or self.mouseY
			local gap = opts and opts.gap or (self.ui and self.ui.classCard and self.ui.classCard.tooltip and self.ui.classCard.tooltip.gap) or 10
			local cursorW = self.ui and self.ui.cursor and self.ui.cursor.spriteW or 16
			local cursorH = self.ui and self.ui.cursor and self.ui.cursor.spriteH or 16
			local hotspotX, hotspotY

			if (self.ui and self.ui.cursor and self.ui.cursor.hotspotX) == nil then
				hotspotX = (self.ui and self.ui.cursor and self.ui.cursor.autoCenter) == true and math.floor(cursorW / 2) or 0
			else
				hotspotX = self.ui.cursor.hotspotX
			end

			if (self.ui and self.ui.cursor and self.ui.cursor.hotspotY) == nil then
				hotspotY = (self.ui and self.ui.cursor and self.ui.cursor.autoCenter) == true and math.floor(cursorH / 2) or 0
			else
				hotspotY = self.ui.cursor.hotspotY
			end

			local cursorLeft = anchorX - hotspotX
			local cursorRight = cursorLeft + cursorW
			local cursorTop = anchorY - hotspotY
			local boxX = screenW >= cursorRight + gap + contentW and cursorRight + gap or cursorLeft - gap - contentW

			if boxX < 0 then
				boxX = 0
			end

			if screenW < boxX + contentW then
				boxX = screenW - contentW
			end

			local boxY = cursorTop - gap - totalH >= 0 and cursorTop - gap - totalH or cursorTop + cursorH + gap

			if boxY < 0 then
				boxY = 0
			end

			if screenH < boxY + totalH then
				boxY = screenH - totalH
			end

			boxY = pfloor(boxY)

			drawBox(self, pfloor(boxX), boxY, contentW, totalH, {
				COLORS.boxFill[1],
				COLORS.boxFill[2],
				COLORS.boxFill[3],
				COLORS.boxFill[4] or 0.8
			}, nil)
			love.graphics.setFont(font)

			local curY = pfloor(boxY + scaledPad)

			for _, line in ipairs(lines) do
				local lineScale = line.scale or statScale
				local lineX = pfloor(boxX + scaledPad)

				if not line.isTitle then
					drawStatLabel(self, assets, line, lineX, curY, lineScale, font, 1, 1, statIconTint)

					local valueX = lineX + colW

					if line.parts then
						local cur = line.parts.cur or ""
						local nxt = line.parts.nxt or ""
						local nxtColor = line.parts.nxtColor or COLORS.value
						local deltaColor = line.parts.deltaColor or nxtColor

						love.graphics.setColor(COLORS.value[1], COLORS.value[2], COLORS.value[3], COLORS.value[4] or 1)
						love.graphics.print(cur, pfloor(valueX), curY, 0, lineScale, lineScale)

						local x2 = valueX + textWidth(font, cur, lineScale)
						local arrow = " → "

						love.graphics.print(arrow, pfloor(x2), curY, 0, lineScale, lineScale)

						x2 = x2 + textWidth(font, arrow, lineScale)

						love.graphics.setColor(nxtColor[1], nxtColor[2], nxtColor[3], nxtColor[4] or 1)
						love.graphics.print(nxt, pfloor(x2), curY, 0, lineScale, lineScale)

						x2 = x2 + textWidth(font, nxt, lineScale)

						local two = "  "

						love.graphics.setColor(COLORS.value[1], COLORS.value[2], COLORS.value[3], COLORS.value[4] or 1)
						love.graphics.print(two, pfloor(x2), curY, 0, lineScale, lineScale)
						love.graphics.setColor(deltaColor[1], deltaColor[2], deltaColor[3], deltaColor[4] or 1)
						love.graphics.print(line.parts.delta or "", pfloor(x2 + textWidth(font, two, lineScale)), curY, 0, lineScale, lineScale)
					end
				else
					if line.icon and assets and (assets.iconsSmall and assets.iconsSmall[line.icon] or assets.icons and assets.icons[line.icon]) then
						local img = assets.iconsSmall and assets.iconsSmall[line.icon] or assets.icons[line.icon]
						local jackpot = (self.target and self.target.ref and self.target.ref.jackpot5th) or (self.candidate and self.candidate.ref and self.candidate.ref.jackpot5th) or false
						local shader = getFoilTextShader()

						if getFoilShader() then
							love.graphics.setShader(shader)
						end

						love.graphics.setColor(1, 1, 1, 1)
						love.graphics.draw(img, lineX, curY)

						if shader then
							love.graphics.setShader()
						end

						if jackpot then
							local cfg = self.ui and self.ui.tooltipCfg and self.ui.tooltipCfg.iconFoil or self.ui and self.ui.tooltip and self.ui.tooltip.iconFoil or self.ui and self.ui.battle and (self.ui.battle.jackpotFoil or self.ui.battle.jackpotRainbow) or {}

							if (cfg.alpha ~= nil and cfg.alpha or 0.32) > 0 then
								local foilShader = getFoilShader()

								love.graphics.setShader(foilShader)

								local angle = (cfg.angleDeg or 20) * math.pi / 180

								foilShader:send("u_time", love.timer.getTime() % 10000)
								foilShader:send("u_alpha", 1)
								foilShader:send("u_dir", {
									math.cos(angle),
									math.sin(angle)
								})
								foilShader:send("u_cycle", cfg.cycleSec or 4)
								foilShader:send("u_scale", cfg.scale or 2.5)

								local grain = cfg.grain or {}
								local film = cfg.film or {}

								foilShader:send("u_grainScale", grain.scale or 3)
								foilShader:send("u_grainAmp", grain.amp or 0.2)
								foilShader:send("u_filmFreq", film.freq or 2)
								foilShader:send("u_filmAmp", film.amp or 0.25)
								foilShader:send("u_specular", cfg.specular or 0.35)
								foilShader:send("u_fresnelPow", cfg.fresnelPow or 2.5)
								foilShader:send("u_frameUV", {
									0,
									0,
									1,
									1
								})
								foilShader:send("u_colorGain", cfg.colorGain or 1.85)
								foilShader:send("u_saturation", cfg.saturation or 1.5)
								foilShader:send("u_mixBP", cfg.mixBP or 0.32)
								love.graphics.setColor(1, 1, 1, 1)
								love.graphics.setBlendMode("alpha", "alphamultiply")
								love.graphics.draw(img, lineX, curY)
								love.graphics.setBlendMode(love.graphics.getBlendMode())
								love.graphics.setShader()
							end
						end

						lineX = lineX + iconAdvance
					end

					local titleColor = line.titleColor or COLORS.value

					love.graphics.setColor(titleColor[1], titleColor[2], titleColor[3], titleColor[4] or 1)
					love.graphics.print(line.value or "", lineX, curY, 0, lineScale, lineScale)
				end

				curY = pfloor(curY + fontHeight(font, lineScale) + (line.isTitle and titleSpacing or lineSpacing))
			end

			love.graphics.setColor(1, 1, 1, 1)
		end
	}

	return self
end

M.drawInlineText = function (assets, text, x, y, maxWidth, scale, color, measureOnly, opts)
	scale = scale or 1
	opts = opts or {}

	local font = love.graphics.getFont()
	local lineH = math.floor(font:getHeight() * scale + (opts.lineGapPx or 3) + 0.5)
	local ctx = {
		font = font,
		scale = scale,
		assets = assets,
		bodyColor = color or {
			1,
			1,
			1,
			1
		},
		numberColor = opts.numberColor or color or {
			1,
			1,
			1,
			1
		},
		outline = opts.outline or false,
		numberFilter = opts.numberFilter
	}

	if _G.__slotWrapRichTextWithStatIcons and _G.__slotDrawRichTextWithStatIcons then
		local lines = __slotWrapRichTextWithStatIcons(tostring(text or ""), maxWidth, ctx)

		if not measureOnly then
			for i, line in ipairs(lines) do
				__slotDrawRichTextWithStatIcons(line, x, y + (i - 1) * lineH, ctx)
			end
		end

		return #lines * lineH
	end

	local function drawLine(line, startX, lineY, doDraw)
		local cursor = startX
		local pos = 1

		while pos <= #line do
			local s, e, name = line:find("%{([%w_]+)%.png%}", pos)
			local seg = line:sub(pos, s and s - 1 or #line)

			if doDraw then
				love.graphics.print(seg, math.floor(cursor), math.floor(lineY), 0, scale, scale)
			end

			cursor = cursor + font:getWidth(seg) * scale

			if not s then
				break
			end

			local icon = getStatIcon(assets, name)

			if icon then
				if doDraw then
					love.graphics.draw(icon, math.floor(cursor), math.floor(lineY), 0, scale, scale)
				end

				cursor = cursor + (icon:getWidth() + 2) * scale
			else
				local tag = line:sub(s, e)

				if doDraw then
					love.graphics.print(tag, cursor, lineY, 0, scale, scale)
				end

				cursor = cursor + font:getWidth(tag) * scale
			end

			pos = e + 1

			if icon then
				while line:sub(pos, pos):match("%s") do
					pos = pos + 1
				end
			end
		end

		return cursor - startX
	end

	local lines = require("src.ui.widgets").text_wrap.wrap(tostring(text or ""), maxWidth, function (s)
		return drawLine(s, 0, 0, false)
	end, true)

	if not measureOnly then
		love.graphics.setColor(unpack(color or {
			1,
			1,
			1,
			1
		}))

		for i, line in ipairs(lines) do
			drawLine(line, x, y + (i - 1) * lineH, true)
		end
	end

	return #lines * lineH
end

return M
